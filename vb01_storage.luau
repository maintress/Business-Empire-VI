-- Compact playthrough record. Checksum detects accidental damage only.
local S={version="3.0.0-beta.8"}
local active,backup="vb01_main","vb01_backup"
local function sum(text)
    local n=17
    for i=1,#text do n=(n*31+string.byte(text,i))%2147483647 end
    return string.format("%.0f",n)
end
local function number(v,lo,hi)
    local n=tonumber(v)
    assert(n and n%1==0 and n>=lo and n<=hi,"Invalid record field")
    return n
end
local function whole(n) return string.format("%.0f",n) end

-- Each complete record stays below 4 KiB. Keep a canonical V1 reader for older slots.
-- V8 uses the same slot, staged transaction and checksum as V7.
local abc="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_."
local alphabet={}
for i=1,64 do alphabet[abc:sub(i,i)]=i-1 end
local function pack(n)
    local out=""
    local v=math.abs(number(n,-1e15,1e15))
    repeat
        local k=v%64+1
        out=abc:sub(k,k)..out
        v=math.floor(v/64)
    until v==0
    return n<0 and "-"..out or out
end
local function expand(str)
    local minus=str:sub(1,1)=="-"
    local n=0
    assert(#str>0 and #str<=10,"Bad compact field")
    for i=minus and 2 or 1,#str do n=n*64+assert(alphabet[str:sub(i,i)],"Bad digit") end
    return minus and -n or n
end
local function compact(row,reading)
    local tag=row:sub(1,1)
    if tag=="V" or tag=="K" then return row end
    local out={tag}
    for v in row:sub(3):gmatch("[^,]+") do
        if tag=="T" and #out==3 then out[#out+1]=v
        elseif reading then out[#out+1]=whole(expand(v))
        else out[#out+1]=pack(tonumber(v)) end
    end
    return table.concat(out,",")
end
local function saveOffice(o)
    local staff={}
    for i=1,100 do
        local v=pack(number(o.staff[i],0,3455))
        staff[i]=#v==1 and "0"..v or v
    end
    local t={table.concat(staff)}
    local function add(row) for _,v in ipairs(row) do t[#t+1]=pack(v) end end
    add(o.year)
    add({o.last and 1 or 0})
    if o.last then add(o.last) end
    for _,m in ipairs(o.mail) do add(m) end
    return table.concat(t,",")
end
local function readOffice(raw)
    local t={}
    for v in raw:gmatch("[^,]+") do t[#t+1]=v end
    local o={staff={},mail={}}
    assert(#t[1]==200,"Invalid employee data")
    for i=1,100 do o.staff[i]=number(expand(t[1]:sub(2*i-1,2*i)),0,3455) end
    local k=1
    local function read(lo,hi)
        k=k+1
        return number(expand(t[k]),lo,hi)
    end
    local function row(n)
        local a={}
        for i=1,n do a[i]=read(0,1e15) end
        return a
    end
    o.year=row(8)
    if read(0,1)==1 then o.last=row(12) end
    while k<#t do
        assert(#o.mail<5,"Inbox limit")
        local m={}
        m[1]=read(1,1e8)
        m[2]=read(1,100)
        m[3]=read(1,32)
        m[4]=read(1,5)
        table.insert(o.mail,m)
    end
    return o
end

function S.encode(s,legacy)
    -- Preserve exact older snapshots until the first purchase of rival stock.
    local corporate=s.corp~=nil
    assert(not corporate or not legacy,"Cannot downgrade corporate record")
    local expanded=s.extra~=nil
    local rivals=expanded or s.rivalry==true
    local service=s.staffRuns~=nil
    for _,x in pairs(s.sites) do if x.dispatchMinutes~=nil then service=true end end
    assert(not legacy or not (service or rivals),"Cannot downgrade extended records")
    local header=table.concat({legacy and "V1" or (expanded and "V6" or rivals and "V5" or service and "V4" or s.accrual and "V3" or "V2"),whole(s.rev),whole(s.day),whole(s.revenue),whole(s.costs)},",")
    local rows={legacy and header or header..","..s.name}
    for id=1,(legacy and 8 or 32) do
        local x=s.sites[id]
        if x then
            local site={"B",id,x.staff,x.level,x.rep,x.damage,x.cash,x.cool,x.wave}
            if not legacy then
                for _,k in ipairs({"manager","wage","training","branches","license","sub","supply"}) do
                    site[#site+1]=x[k]
                end
            end
            rows[#rows+1]=table.concat(site,",")..","..table.concat(x.graph,",")
        end
    end
    for _,v in ipairs(s.journal) do rows[#rows+1]="T,"..table.concat(v,",") end
    if not legacy then
        local function spots(kind,t,n)
            if not t then return end
            for i=1,n do
                local point=t[i]
                if point then rows[#rows+1]=table.concat({kind,i,whole(point.x*100),whole(point.y*100),whole(point.z*100)},",") end
            end
        end
        spots("P",s.pins,32)
        spots("L",s.stops,2)
        if s.runs then rows[#rows+1]="D,"..whole(s.runs)..","..whole(s.earned) end
        if service then
            rows[#rows+1]="R,"..whole(s.staffRuns or 0)
            for i=1,32 do
                local x=s.sites[i]
                if x and x.dispatchMinutes~=nil then
                    rows[#rows+1]="F,"..i..","..whole(x.dispatchMinutes)
                end
            end
        end
        for i=1,32 do
            local x=s.sites[i]
            if x and (x.blocks~=nil or x.rivalDay~=nil) then
                assert(rivals,"Rival record requires V5")
                local n=number(x.blocks,1,4)
                rows[#rows+1]=table.concat({"H",i,n,whole(number(x.rivalDay,n-1,s.day))},",")
            end
        end
        if expanded then
            local t=s.extra
            local a={"X",whole(t.due),whole(t.completed),whole(t.rentTotal),whole(t.dealTotal)}
            for i=1,6 do a[#a+1]=whole(t.leased[i] or -1) end
            for i=1,4 do a[#a+1]=whole(t.active[i] or -1) end
            rows[#rows+1]=table.concat(a,",")
        end
        -- One open five-minute accounting period. Completed minutes survive a reload.
        if s.accrual then
            local a=s.accrual
            rows[#rows+1]=table.concat({"M",whole(a.minutes),whole(a.sales),whole(a.cost),whole(a.flow)},",")
        end
        for _,v in ipairs(s.series) do
            rows[#rows+1]=table.concat({"C",whole(v[1]),whole(v[2]),whole(v[3]),whole(v[4])},",")
        end
    end
    if corporate then
        local c=s.corp
        local row={"K",whole(c.badges)}
        for i=1,4 do row[#row+1]=whole(c.board[i]) end
        local leases={}
        for i=7,30 do leases[#leases+1]=whole((expanded and s.extra.leased[i] or -1)+1) end
        row[#row+1]=table.concat(leases)
        rows[#rows+1]=table.concat(row,",")
    elseif expanded then
        for id in pairs(s.extra.leased) do assert(id<=6,"Expansion record missing") end
    end
    if s.office then
        assert(not legacy,"Cannot downgrade")
        for i=2,#rows do rows[i]=compact(rows[i],false) end
    end
    local body=(corporate and "V7;" or "")..table.concat(rows,";")
    if s.office then body="V8;"..body..";Y,"..saveOffice(s.office) end
    local record=body.."#"..sum(body)
    assert(#record<=4096,"Save too large. No payment sent.")
    return record
end
function S.decode(raw)
    assert(type(raw)=="string" and #raw<=4096,"Invalid record size")
    local body,hash=raw:match("^([^#]+)#(%d+)$")
    assert(body and sum(body)==hash,"Damaged record. Restore a matching save.")
    local officeData
    if body:sub(1,3)=="V8;" then
        local core,extra=body:match("^V8;(.+);Y,([^;]+)$")
        assert(core and extra,"Missing office data")
        officeData=readOffice(extra)
        body=core:gsub("[^;]+",function(line) return compact(line,true) end)
    end
    local corporate=body:sub(1,3)=="V7;"
    if corporate then body=body:sub(4) end
    local state
    local legacy=body:sub(1,3)=="V1,"
    local expanded=body:sub(1,3)=="V6,"
    local rivals=expanded or body:sub(1,3)=="V5,"
    local service=rivals or body:sub(1,3)=="V4,"
    local partial=service or body:sub(1,3)=="V3,"
    local maxId=legacy and 8 or 32
    for line in body:gmatch("[^;]+") do
        local a={}
        for field in line:gmatch("[^,]+") do a[#a+1]=field end
        if not state then
            assert((legacy and #a==5) or ((a[1]=="V2" or partial) and #a==6),"Unsupported record version")
            local name=a[6] or "Vice Business"
            assert(#name<=22 and name:match("^[A-Za-z0-9][A-Za-z0-9 %-]*$") and not name:match(" $"),"Invalid name")
            state={rev=number(a[2],0,2e9),day=number(a[3],0,1e8),revenue=number(a[4],0,1e15),
                costs=number(a[5],0,1e15),sites={},journal={},name=name,series={}}
            if rivals then state.rivalry=true end
        elseif a[1]=="B" then
            local id=number(a[2],1,maxId)
            local first=legacy and 10 or 17
            assert(not state.sites[id] and #a>=first and #a<=first+6,"Invalid business")
            local damage=number(a[6],0,35)
            assert(damage==0 or damage==35,"Invalid condition")
            local x={staff=number(a[3],1,4),level=number(a[4],0,3),rep=number(a[5],25,100),
                damage=damage,cash=number(a[7],0,999999999),cool=number(a[8],0,5),wave=number(a[9],-8,25),graph={}}
            x.manager=number(not legacy and a[10] or 0,0,1)
            x.wage=number(not legacy and a[11] or 0,-1,2)
            x.training=number(not legacy and a[12] or 0,0,3)
            x.branches=number(not legacy and a[13] or 0,0,2)
            x.license=number(not legacy and a[14] or 0,0,1)
            x.sub=number(not legacy and a[15] or 0,0,1)
            x.supply=number(not legacy and a[16] or 0,0,1)
            for i=first,#a do x.graph[#x.graph+1]=number(a[i],1,20000000) end
            state.sites[id]=x
        elseif a[1]=="P" or a[1]=="L" then
            assert(not legacy and #a==5,"Invalid route point")
            local k=a[1]=="P" and "pins" or "stops"
            local i=number(a[2],1,k=="pins" and maxId or 2)
            state[k]=state[k] or {}
            local function coord(j) return number(a[j],-9999999,9999999)/100 end
            local point={x=coord(3),y=coord(4),z=coord(5)}
            assert(not state[k][i] and math.abs(point.x)+math.abs(point.y)>1,"Invalid coordinates")
            state[k][i]=point
        elseif a[1]=="D" then
            assert(not legacy and not state.runs and #a==3,"Invalid totals")
            state.runs=number(a[2],1,2e9)
            state.earned=number(a[3],3500,1e15)
        elseif a[1]=="R" then
            assert(service and state.staffRuns==nil and #a==2,"Invalid staff total")
            state.staffRuns=number(a[2],0,2e9)
        elseif a[1]=="F" then
            local site=state.sites[number(a[2],1,32)]
            assert(service and site and site.dispatchMinutes==nil and #a==3,"Invalid staff route")
            site.dispatchMinutes=number(a[3],0,4)
        elseif a[1]=="H" then
            local site=state.sites[number(a[2],1,32)]
            assert(rivals and site and site.blocks==nil and #a==4,"Invalid rival record")
            site.blocks=number(a[3],1,4)
            site.rivalDay=number(a[4],site.blocks-1,state.day)
        elseif a[1]=="X" then
            assert(expanded and not state.extra and #a==15,"Invalid expansion record")
            local t={due=number(a[2],0,999999999),completed=number(a[3],0,2e9),
                rentTotal=number(a[4],0,1e15),dealTotal=number(a[5],0,1e15),leased={},active={}}
            assert(t.due<=t.rentTotal+t.dealTotal and t.rentTotal+t.dealTotal<=state.revenue,"Invalid expansion totals")
            for i=1,6 do
                local m=number(a[5+i],-1,4)
                if m>=0 then t.leased[i]=m end
            end
            for i,duration in ipairs({10,20,15,25}) do
                local m=number(a[11+i],-1,duration-1)
                if m>=0 then t.active[i]=m end
            end
            state.extra=t
        elseif a[1]=="K" then
            assert(corporate and not legacy and not state.corp and #a==7,"Invalid corporate data")
            local c={badges=number(a[2],0,4095),board={}}
            local used={}
            for i=1,4 do
                local id=number(a[i+2],0,100)
                assert(id==0 or not used[id],"Duplicate executive")
                used[id]=true
                c.board[i]=id
            end
            assert(#a[7]==24 and not a[7]:find("[^0-5]"),"Invalid market record")
            for i=1,24 do
                local n=tonumber(a[7]:sub(i,i))
                if n>0 then
                    assert(state.extra,"Missing rent data")
                    state.extra.leased[i+6]=n-1
                end
            end
            state.corp=c
        elseif a[1]=="M" then
            assert(partial and not state.accrual and #a==5,"Invalid open period")
            state.accrual={minutes=number(a[2],1,4),sales=number(a[3],0,1e9),
                cost=number(a[4],0,1e9),flow=number(a[5],-1e9,1e9)}
        elseif a[1]=="C" then
            assert(not legacy and #a==5 and #state.series<math.min(8,state.day),"Invalid close")
            table.insert(state.series,{number(a[2],0,1e9),number(a[3],0,1e9),number(a[4],-1e9,1e9),number(a[5],0,2e10)})
        else
            assert(a[1]=="T" and #a==5 and #state.journal<12 and
                ({delivery=true,withdrawAll=true,deposit=true,buy=true,sell=true,collect=true,upgrade=true,repair=true,
                    train=true,branch=true,franchise=true,acquire=true,stock=rivals,purchase=expanded,resell=expanded,claim=expanded})[a[4]],"Invalid ledger")
            if a[4]=="purchase" or a[4]=="resell" then
                number(a[3],1,corporate and 30 or 6)
                if a[4]=="purchase" then number(a[5],-999999999,-1) else number(a[5],1,999999999) end
            elseif a[4]=="claim" then
                number(a[3],1,1)
                number(a[5],1,999999999)
            elseif a[4]=="stock" then
                number(a[5],-999999999,-1)
            end
            table.insert(state.journal,{number(a[2],0,state.day),number(a[3],1,maxId),a[4],number(a[5],-999999999,999999999)})
        end
    end
    if officeData then
        local y=officeData.year
        assert(y[1]<=state.day and state.day-y[1]<24 and y[3]<=state.revenue and y[4]<=state.costs,"Invalid year")
        if officeData.last then assert(officeData.last[1]+24==y[1],"Invalid previous year") end
        local latest=state.day+1
        for _,m in ipairs(officeData.mail) do
            assert(m[1]<latest,"Invalid message date")
            latest=m[1]
        end
        state.office=officeData
    end
    assert(state and S.encode(state,legacy)==raw,"Record did not round-trip")
    return state
end
function S.open(ui,E)
    local db={}
    local function get(k)
        local g,t,err=ui.save_get(k)
        assert(type(g)=="number" and not err and (t==nil or type(t)=="string"),"Save unavailable")
        return g,t or ""
    end
    local afterKey="vb025_after"
    local function write(k,g,t)
        assert(#t<=4096,"Save size exceeded")
        local ok,why=ui.save_set(k,g,t)
        if ok~=true then
            error("Save refused ("..k.."). Check BuckMe, then restart VISE and load your save. "..tostring(why or ""):sub(1,34))
        end
        local current,raw=get(k)
        assert(current==g and raw==t,"Save verification failed")
    end
    local function expect(g,t)
        local gen,raw=get(active)
        assert(gen==g and raw==t,"Save changed. Refresh first.")
    end

    local mirror,seal="vb05_mirror","vb05_seal"
    -- Register before a story save loads. Never use a default value as proof of a successful read.
    function db.prime()
        local complete=true
        for _,k in ipairs({active,backup,afterKey,mirror,seal,"vb05_original"}) do
            local ok,gen,_,why=pcall(ui.save_get,k)
            if not ok or why or type(gen)~="number" then complete=false end
        end
        return complete
    end
    local function same(k,g)
        local generation,raw=get(k)
        assert(generation==g,"Save changed. Refresh first.")
        return raw
    end
    local function signature(raw) return "R"..sum(raw) end
    -- A pending seal wins over both snapshots. Never use a pre-payment backup
    -- as an automatic rollback, even when the primary is truncated.
    function db.read(inspect)
        local g,t=get(active)
        local proof=same(seal,g)
        if proof:sub(1,1)=="!" then
            assert(proof:match("^!%d+:%-?%d+:%d+:%d+:%d+:%d+$") and
                sum(proof:match("^(.*):%d+$"))==proof:match(":(%d+)$"),"Damaged payment marker")
            -- A power loss can leave a valid pre- or post-payment primary.
            -- Leave the evidence intact until an explicit restore.
            t=proof
        elseif proof~="" then
            assert(proof:match("^R%d+$"),"Invalid save seal. Restore matching backups.")
            if signature(t)~=proof then
                local copy=same(mirror,g)
                assert(signature(copy)==proof,"No matching backup. Restore game and VISE together.")
                S.decode(copy)
                expect(g,t)
                write(active,g,copy)
                t=copy
            end
        else
            assert(same(mirror,g)=="","Missing save seal. Restore matching backups.")
            if t=="" then
                assert(same(backup,g)=="" and same(afterKey,g)=="","Missing primary. Restore matching backups.")
                return g,t,E.fresh()
            end
            assert(t:sub(1,3)=="V1," or t:sub(1,1)=="!","Unexpected record without seal")
        end
        if t:sub(1,1)=="!" then
            if inspect then return g,t,nil end
            error("Review unfinished payment in Vice Business")
        end
        local state=S.decode(t)
        if proof~="" and same(mirror,g)~=t then
            expect(g,t)
            write(mirror,g,t)
        end
        return g,t,state
    end
    -- Finalize the committed snapshot. Failure to refresh the replica is safe
    -- after a verified primary and seal; read() repairs it on the next access.
    local function finalize(g,raw)
        write(active,g,raw)
        write(seal,g,signature(raw))
        pcall(write,mirror,g,raw)
    end
    -- Recovery only writes a verified business record. Never invoke a bank transfer here.
    local function pendingPrimary(g,marker)
        local proof=same(seal,g)
        local primary=same(active,g)
        assert(proof==marker or (proof=="" and primary==marker),"Payment changed. Reopen review.")
        return primary
    end
    function db.options(g,marker,current)
        local primary=pendingPrimary(g,marker)
        local a,b,c=marker:match("^!(%d+):(%-?%d+):(%d+)$")
        local modern=not a
        local oldHash,newHash,stamp
        if modern then
            a,b,c,oldHash,newHash,stamp=marker:match("^!(%d+):(%-?%d+):(%d+):(%d+):(%d+):(%d+)$")
            assert(stamp and sum(marker:match("^(.*):%d+$"))==stamp,"Invalid payment record. Restore matching backups.")
        end
        local before,delta,rev=number(a,0,E.cap),number(b,-E.cap,E.cap),number(c,1,2e9)
        local target=before+delta
        assert(delta~=0 and target>=0 and target<=E.cap,"Invalid payment amounts")
        local old=same(backup,g)
        if modern then
            -- Only use a replica bound to this exact pending marker.
            if sum(old)~=oldHash then old=same(mirror,g) end
            if sum(old)~=oldHash then old=primary end
            if sum(old)~=oldHash and rev==1 and delta<0 then old=S.encode(E.fresh(),true) end
            assert(sum(old)==oldHash,"Previous record unavailable. Restore matching backups.")
        elseif old=="" and rev==1 and delta<0 then
            old=S.encode(E.fresh(),true)
        end
        local prior=S.decode(old)
        local drift=current~=before and current~=target
        local choices,records,unique={},{},{}
        local action
        local function add(label,raw)
            if unique[raw] then return end
            unique[raw]=true
            table.insert(choices,label)
            table.insert(records,raw)
        end
        local function consider(raw,label)
            local state=S.decode(raw)
            if state.rev~=rev or state.day~=prior.day or state.rev<=prior.rev then return end
            if not action then action=label elseif action~=label then action="Multiple possible actions" end
            -- A later, unrelated BuckMe transaction can invalidate both comparisons.
            -- Never infer settlement from the direction of drift or replay a transfer.
            if drift or current==before then add("Payment did not go through",old) end
            if drift or current==target then add(label,raw) end
        end
        if modern then
            local nextRaw=same(afterKey,g)
            if sum(nextRaw)~=newHash then nextRaw=primary end
            assert(sum(nextRaw)==newHash,"Payment snapshot mismatch. Restore matching backups.")
            local state=S.decode(nextRaw)
            local entry=state.journal[1]
            local steps=state.rev-prior.rev
            assert(steps>0 and steps<=13 and entry and entry[1]==prior.day and entry[3]~="delivery","Invalid payment snapshot")
            if steps==1 then
                assert(entry[4]==delta,"Payment amount mismatch")
            else
                -- Older batches wrote one collect per business, with only 12 journal slots.
                local copy=S.decode(old)
                local total=E.transfer(copy,0,"withdrawAll",nil,true)
                assert(total==delta and S.encode(copy)==nextRaw,"Batch snapshot mismatch")
            end
            local label=(entry[3]=="withdrawAll" or steps>1) and "Withdraw all" or entry[3].." / "..E.list[entry[2]].name
            if entry[3]=="purchase" or entry[3]=="resell" or entry[3]=="claim" then
                local copy=S.decode(old)
                assert(steps==1 and E.transfer(copy,entry[2],entry[3],nil,not state.office)==delta and S.encode(copy)==nextRaw,
                    "Expansion payment mismatch")
                if entry[3]=="claim" then label="Collect rent and contracts"
                else label=entry[3].." / "..E.properties[entry[2]].name end
            end
            consider(nextRaw,label)
        else
            -- Early markers have no hashes. Rebuild only matching operations on a validated record.
            local v1=old:sub(1,3)=="V1,"
            local function candidate(id,op,value,label)
                local copy=S.decode(old)
                local ok,d=pcall(E.transfer,copy,id,op,value,true)
                if ok and d==delta and copy.rev==rev then consider(S.encode(copy,v1),label) end
            end
            local count=v1 and 8 or #E.list
            for id=1,count do
                local site=E.list[id]
                if delta<0 then
                    for _,op in ipairs({"buy","upgrade","repair","deposit"}) do
                        candidate(id,op,op=="deposit" and -delta or nil,op.." / "..site.name)
                    end
                else
                    candidate(id,"sell",nil,"sell / "..site.name)
                    candidate(id,"collect",delta,"withdraw / "..site.name)
                end
            end
            if delta>0 then candidate(0,"withdrawAll",nil,"Withdraw all") end
        end
        return {before=before,target=target,change=delta,current=current,choices=choices,action=action,
            drift=drift,beforeIndex=records[1]==old and 1 or 0,previous=E.report(prior).items,legacy=not modern},records,primary
    end
    function db.finish(g,marker,raw,primary)
        S.decode(raw)
        assert(pendingPrimary(g,marker)==primary,"Save changed. Reopen review.")
        finalize(g,raw)
    end
    function db.commit(g,old,s,delta,balance,bank)
        local nextRaw=S.encode(s)
        S.decode(nextRaw)
        expect(g,old)
        local prior=old~="" and old or S.encode(E.fresh(),true)
        if old:sub(1,3)=="V1," and same("vb05_original",g)=="" then
            write("vb05_original",g,old)
        end
        -- Initialize the old side before the first payment, even on a fresh playthrough.
        if same(seal,g)=="" then
            if old=="" then write(active,g,prior) end
            write(seal,g,signature(prior))
            write(mirror,g,prior)
        end
        assert(same(seal,g)==signature(prior) and same(mirror,g)==prior,"Backup changed. Refresh first.")
        expect(g,prior)
        write(backup,g,prior)
        if delta~=0 then
            local target=balance+delta
            assert(target>=0 and target<=E.cap,"Bank limit")
            assert(bank(0)==balance,"Balance changed")
            write(afterKey,g,nextRaw)
            expect(g,prior)
            local prefix="!"..whole(balance)..":"..whole(delta)..":"..whole(s.rev)..":"..sum(prior)..":"..sum(nextRaw)
            local pending=prefix..":"..sum(prefix)
            write(seal,g,pending)
            write(active,g,pending)
            -- Both pending writes must survive readback before anything is debited.
            assert(same(seal,g)==pending and same(afterKey,g)==nextRaw and same(backup,g)==prior,
                "Payment staging changed. Review first.")
            expect(g,pending)
            local ok,returned=pcall(bank,delta,balance)
            local actual=bank(0)
            assert(ok,"Bank response unavailable. Open payment review.")
            expect(g,pending)
            assert(same(seal,g)==pending,"Payment marker changed. Open payment review.")
            if returned==balance and actual==balance then
                finalize(g,prior)
                error("Bank refused transfer")
            end
            assert(returned==target and actual==target,"Payment uncertain. Open payment review.")
        end
        finalize(g,nextRaw)
        return nextRaw
    end
    return db
end
return S
