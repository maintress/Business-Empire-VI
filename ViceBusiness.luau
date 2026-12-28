-- Vice Business Beta 8 | Beta 8 protocol | Phone Kit 0.3.0
-- A single active entry point. Register save names early. Modify game state only on tick.
local DEBUG = false
local PICKUP_KEY = 0x45 -- E
local BOX_VISIBLE = true
local function log(s) vise.log("[ViceBusiness] "..tostring(s):sub(1,210)) end
local function trace(s) if DEBUG then log(s) end end
local function start()
    local D=require("vb01_diagnostics")
    D.check(vise)
    local E=require("vb01_economy")
    local S=require("vb01_storage")
    assert(D.version==E.version and E.version=="3.0.0-beta.8" and S.version=="3.0.0-beta.8","Need vb01_economy 3.0.0-beta.8 and vb01_storage 3.0.0-beta.8")
    local db=S.open(vise.gameui,E)
    db.prime()
    local primes,primeWait=0,0
    local app="vicebusiness"
    local open,request,quote,seen=false,nil,nil,nil
    local timer,probe,lastGen,serial=0,0,nil,0
    local lastError=nil
    local payTime,payPaused,paidCount=0,false,0
    local PAY_PERIOD,PAY_AMOUNT=120,100
    local function available()
        return vise.native.available() and vise.gameui.available()
            and vise.native.call("VISE::_IS_MISSION_ACTIVE","->b")==false
    end
    -- Fail independently after the minute is saved. No duplicate retries on app open.
    local contacts,count,bridge={},0,nil
    local function staffText(m)
        local sender,body=E.text(m)
        local ok,sent=pcall(function()
            local phone=vise.gameui.phone
            if not phone or type(phone.contact_add)~="function" then return false end
            if bridge==nil then
                local loaded,mod=pcall(require,"phone_comms")
                bridge=loaded and mod or false
            end
            local k=m[2]
            if not contacts[k] and count>=5 then k=0 end
            local who=k==0 and "Staff desk" or sender
            if not contacts[k] then
                if not bridge then return false end
                local h=bridge.contact({id="vb8_staff_"..k,name=who,subtitle="Business Empire",callable=true,textable=true})
                if not h then return false end
                contacts[k]=h
                count=count+1
            end
            local h=contacts[k]
            if not h.native_id then return false end
            return h:send_text(k==0 and sender.." / "..body or body)~=false
        end)
        if not ok or not sent then pcall(vise.gameui.notice,"tip",sender,body,nil,5) end
    end
    local function amount(n)
        if type(n)=="string" and n:match("^0[xX]%x+$") then n=tonumber(n:sub(3),16) end
        assert(type(n)=="number" and n>=0 and n%1==0,"Currency unavailable")
        return n
    end
    local function balance(key)
        local n=amount(vise.native.call("VISE::_ADD_CASH","u32,i64->i64",key,0))
        assert(n<=E.cap,"Currency limit")
        return n
    end
    local function checkRoom(delta)
        if delta>0 then
            assert(amount(vise.native.call("VISE::_BANK_ROOM","->i64"))>=delta,"BuckMe has insufficient room")
        end
    end
    local function bank(delta,expected)
        local before=balance(0x545AA73A)
        if delta==0 then return before end
        assert(before==expected,"Balance changed before payment")
        -- BuckMe transactions return the amount moved, not the new balance.
        local native=delta<0 and "VISE::_BANK_DEBIT" or "VISE::_BANK_CREDIT"
        local moved=amount(vise.native.call(native,"i64->i64",math.abs(delta)))
        if moved==0 then return before end
        assert(moved==math.abs(delta),"Partial bank transfer. Restore your matching backup.")
        return before+delta
    end
    local discovery={elapsed=0,retried=false,listed=false,inside=false,finished=false}
    local function payday()
        local wallet=0x96F2DE61
        local before=balance(wallet)
        if before>E.cap-PAY_AMOUNT then log("Cash limit. Skipped this payment.") return end
        -- Never repeat an uncertain credit.
        payPaused=true
        local after=amount(vise.native.call("VISE::_ADD_CASH","u32,i64->i64",wallet,PAY_AMOUNT))
        assert(after==before+PAY_AMOUNT and balance(wallet)==after,"Wallet payment unverified. Check cash before reloading.")
        payPaused=false
        paidCount=paidCount+1
        -- One tip on the first successful credit. Later credits update only this page.
        if paidCount==1 and not discovery.inside then pcall(vise.gameui.notice,"tip","Vice Business","+$100 cash",nil,3) end
        if open then pcall(vise.events.emit,"phone_kit.to_page",{name="vb_cash_paid",v=PAY_AMOUNT}) end
    end
    local dispatch,reviewNeeded
    local function account(inspect)
        assert(available(),"Open in free roam after loading a save.")
        local player=vise.native.call("PLAYER::PLAYER_PED_ID","->h")
        assert(type(player)=="string" and #player==16 and player~=string.rep("\0",16) and vise.native.handle_valid(player),"Waiting for active character")
        local g,raw,s=db.read(true)
        reviewNeeded=s==nil
        if reviewNeeded then
            if dispatch then dispatch.suspend() end
            assert(inspect,"Review unfinished payment in Vice Business")
        end
        if g~=lastGen then
            if lastGen then probe=0 end
            timer,payTime,payPaused,lastGen,paidCount=0,0,false,g,0
        end
        return g,raw,s,player
    end
    -- Approximate 2D landmark points from gtadb.org via Kerosene (CC BY 4.0).
    -- See FIELD-GUIDE.txt for source, attribution and landmark limitations.
    -- Do not use a player's position, old user pins, or a zero vector as a destination.
    local places={}
    for i,c in ipairs(E.list) do places[i]=c.site end
    local is_withdrawing=false
    -- Derived from the current save. Choosing the featured site and HUD is session-only.
    local CEO={site=0,mode=1,remaining=0,gen=nil,hidden=false}
    local function lead(g,s,which)
        if CEO.gen~=g then CEO.gen,CEO.site=g,0 end
        local id=which or CEO.site
        if not s.sites[id] then
            id=0
            for i=1,#E.list do if s.sites[i] then id=i; break end end
        end
        if id~=CEO.site or which then
            CEO.site,CEO.remaining=id,6
            trace("CEO focus #"..id)
        end
    end
    local hudOK=false
    if vise.ui and vise.ui.on_hud and vise.ui.viewport_size and vise.ui.draw_rect and vise.ui.draw_text then
        local usable,enabled=pcall(vise.ui.available)
        if not usable or enabled then
            hudOK=pcall(vise.ui.on_hud,function()
                if hudOK then
                    local ok=pcall(D.draw,vise,CEO,open,discovery,dispatch,E)
                    if not ok then hudOK=false end
                end
            end)
        end
    end
    assert(#places==#E.list,"Incomplete business addresses")
    local function view(g,raw,s,b,player)
        seen={gen=g,raw=raw,player=player}
        local r=E.report(s)
        r.recordBytes=#raw
        -- Transmit plain fields rather than nested mixed-type event arrays.
        r.history=nil
        lead(g,s)
        r.ceo,r.hud,r.overlay=CEO.site,CEO.mode,hudOK
        for id,p in ipairs(places) do
            local item,conf=r.items[id],E.list[id]
            item.bonus=conf.payout_base
            item.address=p.name
            item.district=p.area
            item.enabled=E.purchasable(id)
            item.checkable=E.active(s,id)
            item.bound=E.pickupPin(s,id)~=nil
        end
        if dispatch then dispatch.sync(g,s,player); r.job=dispatch.report() end
        r.payments={}
        for i,v in ipairs(s.journal) do
            r.payments[i]={cycle=v[1],site=v[2],action=v[3],amount=v[4]}
        end
        r.version="3.0.0-beta.8"
        r.cashSeconds=math.ceil(math.max(0,PAY_PERIOD-payTime-probe))
        r.cashPaused=payPaused
        r.period=E.period
        r.walletRate=next(s.sites) and not payPaused and PAY_AMOUNT*60/PAY_PERIOD or 0
        r.bank=b
        local okWallet,wallet=pcall(balance,0x96F2DE61)
        if okWallet then r.wallet=wallet end
        r.seconds=math.ceil(math.max(0,E.period-timer-probe))
        return r
    end
    local function distance(p,x,y)
        assert(type(x)=="number" and type(y)=="number" and math.abs(x)<100000 and
            math.abs(y)<100000 and (math.abs(x)+math.abs(y)>1),"Position unavailable")
        return math.sqrt((x-p.x)^2+(y-p.y)^2)
    end
    local function range(p,player)
        local x,y=vise.native.call("ENTITY::GET_ENTITY_COORDS","h,b->v3",player,true)
        return distance(p,x,y)
    end
    local function inside(p,player)
        if range(p,player)>p.radius then return nil end
        if vise.native.call("PED::IS_PED_ON_FOOT","h->b",player)~=true then return nil end
        local interior=vise.native.call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",player)
        if type(interior)=="number" and interior>0 and
            vise.native.call("INTERIOR::IS_VALID_INTERIOR","i32->b",interior)==true then return interior end
        return nil
    end
    local function livePos(player)
        local fn=vise.native.call
        assert(fn("PED::IS_PED_ON_FOOT","h->b",player)==true and
            fn("PED::IS_PED_DEAD_OR_DYING","h,b->b",player,true)==false and
            fn("PLAYER::IS_PLAYER_BEING_ARRESTED","h,b->b",player,true)==false,"Stand on foot in free roam")
        local x,y,z=fn("ENTITY::GET_ENTITY_COORDS","h,b->v3",player,true)
        local point={x=x,y=y,z=z}
        assert(E.validPos(point),"No position available")
        local function cm(n) return math.floor(n*100+.5)/100 end
        return {x=cm(x),y=cm(y),z=cm(z)}
    end
    local function bind(s,id,pos)
        for i,v in pairs(s.pins or {}) do
            assert(i==id or not E.pickupPin(s,i) or (v.x-pos.x)^2+(v.y-pos.y)^2>8^2,"Already marked for another store")
        end
        for _,v in pairs(s.stops or {}) do
            assert((v.x-pos.x)^2+(v.y-pos.y)^2>=100^2,"Clear nearby delivery stops in Routes")
        end
        s.pins=s.pins or {}
        s.pins[id]=pos
    end
    local function gpsMatches(p)
        local active=vise.native.call("MAP::IS_WAYPOINT_ACTIVE","->b")
        if not active then return false end
        local x,y=vise.native.call("MAP::_GET_WAYPOINT_COORDS","->v3")
        return distance(p,x,y)<=12
    end
    local ui=vise.gameui
    local function canMeet()
        if not ui.phone or type(ui.phone.is_open)~="function" then return false end
        for _,k in ipairs({"prompt","prompt_pressed","prompt_hide","page","page_poll","page_close"}) do
            if type(ui[k])~="function" then return false end
        end
        return type(vise.on_unload)=="function"
    end
    local meeting=nil
    local function clearInteraction(m)
        if m.prompt then pcall(ui.prompt_hide,m.prompt); m.prompt=nil end
        if m.page then pcall(ui.page_close,m.page); m.page=nil end
        m.offer=nil
    end
    local function stopMeeting()
        local m=meeting
        meeting=nil
        if m then clearInteraction(m) end
    end
    local function tip(message)
        pcall(ui.notice,"tip","Vice Business",message,nil,5)
    end
    local function credit(job)
        local g,raw,s,player=account()
        assert(g==job.gen and player==job.player,"Different save or character")
        E.settle(s,job)
        db.commit(g,raw,s,0)
        seen,quote=nil,nil
        trace("Delivery paid to reserve #"..job.id.." +"..job.bonus)
        return s
    end
    local function setupDispatch()
        local module=require("vb03_delivery")
        local nav=require("vb03_nav")
        assert(module.version==E.version and nav.version==E.version,"Mixed dispatch libraries. Replace all Beta 8 files.")
        local box
        if BOX_VISIBLE then
            local ok,mod=pcall(require,"vb03_prop")
            if ok and mod.version==E.version then box=mod else log("Parcel visual unavailable. "..D.message(mod)) end
        end
        return module.new({overlay=hudOK,E=E,nav=nav,box=box,key=PICKUP_KEY,
            log=log,trace=trace,account=account,credit=credit,inside=inside,available=available,tip=tip})
    end
    if vise.input and vise.input.is_key_down and vise.on_unload then
        local ok,mod=pcall(setupDispatch)
        if ok then dispatch=mod else log("Dispatch unavailable. "..D.message(mod)) end
    end
    local function visit(op,id,g,raw,s,player,b)
        assert(type(id)=="number" and id%1==0 and E.list[id] and (s.sites[id] or op=="route" or op=="location"),"Select an owned business")
        assert(E.active(s,id),"No mapped location for this business. Phone management is available.")
        assert(not dispatch or not dispatch.active() or op=="location","Finish or cancel the delivery first")
        local p=places[id]
        -- GPS always returns the restored catalog landmark; optional pickup markers do not relocate it.
        local meters=range(p,player)
        local near=meters<=p.radius
        if op=="onsite" then
            assert(near and vise.native.call("PED::IS_PED_ON_FOOT","h->b",player)==true,"Walk to the business first")
            local site=s.sites[id]
            assert(site.damage>0,"No repairs due")
            site.damage,site.cool=0,5
            site.graph[1]=E.metrics(id,site,s).value
            s.rev=s.rev+1
            local updated=db.commit(g,raw,s,0)
            return view(g,updated,s,b,player)
        end
        if op=="cancelMeeting" and meeting and meeting.id==id then stopMeeting() end
        if op=="meet" and dispatch then assert(not dispatch.active(),"Finish or cancel the delivery first.") end
        if op=="meet" then assert(canMeet(),"World prompts unavailable. Sell through Portfolio.") end
        local requested=false
        if op=="route" or (op=="meet" and not near) then
            -- VISE 1.0.2.1 unpacks the three floats. Only the map needs XY.
            vise.native.call("HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",p.x,p.y,p.z or 0,0)
            requested=true
        end
        if op=="meet" then
            stopMeeting()
            meeting={id=id,place=p,gen=g,player=player,at=vise.time.clock(),check=0}
        end
        local ok,matched=pcall(gpsMatches,p)
        local read,interior=pcall(inside,p,player)
        return {name=p.name,area=p.area,meters=math.ceil(meters),near=near,
            indoor=read and interior~=nil,routeSet=ok and matched==true,requested=requested,
            canMeet=canMeet(),meeting=meeting~=nil and meeting.id==id and meeting.gen==g and meeting.player==player}
    end
    -- The in-world prompt is opt-in. It can only create a quote. A separate
    -- native page requires a fresh Sell press before any bank operation.
    local function meetingAccount(m,room)
        local g,raw,s,player=account()
        assert(g==m.gen and player==m.player and s.sites[m.id],"Meeting no longer valid")
        assert(inside(m.place,player)==room,"Leave the sale open only inside this business")
        local b=bank(0)
        local delta=E.transfer(s,m.id,"sell")
        assert(delta>0 and b+delta<=E.cap,"BuckMe balance limit")
        checkRoom(delta)
        return g,raw,s,b,delta
    end
    local function worldTick(dt)
        local m=meeting
        if not m then return end
        local now=vise.time.clock()
        if now<m.at or now-m.at>900 then stopMeeting(); return end
        if open or discovery.inside or request or ui.phone.is_open() then
            if m.page or m.prompt then clearInteraction(m) end
            return
        end
        m.check=m.check-dt
        if m.check<=0 then
            if not available() or vise.native.call("PLAYER::PLAYER_PED_ID","->h")~=m.player or
                not vise.native.handle_valid(m.player) then stopMeeting(); return end
            local generation,_,why=ui.save_get("vb01_main")
            if why or generation~=m.gen then stopMeeting(); return end
            local room=inside(m.place,m.player)
            m.check=room and 0.2 or 0.65
            if not room or (m.room and m.room~=room) then
                clearInteraction(m); m.room=nil; return
            end
            m.room=room
            if not m.page and not m.prompt then
                local pid=ui.prompt("Review sale - "..E.list[m.id].name)
                assert(type(pid)=="number","World prompt unavailable")
                m.prompt=pid
                return
            end
        end
        if m.prompt then
            local pressed,err=ui.prompt_pressed(m.prompt)
            assert(not err,"World prompt expired")
            if pressed~=true then return end
            clearInteraction(m)
            local _,raw,s,b,delta=meetingAccount(m,m.room)
            local body="Sell "..E.list[m.id].name.." for $"..tostring(delta).."? Includes reserves and all expansions. Paid to BuckMe."
            local page=ui.page("BUSINESS SALE",body,{"SELL","CANCEL"},0,6)
            assert(type(page)=="string","Sale review unavailable")
            m.page=page
            m.offer={at=now,raw=raw,bank=b,delta=delta,after=S.encode(s),room=m.room}
        elseif m.page then
            local q=m.offer
            local slot,why=ui.page_poll(m.page)
            if slot==false or why or now-q.at>15 then stopMeeting(); return end
            if type(slot)~="number" or slot<=0 then return end
            stopMeeting()
            if slot~=1 or now-q.at<0.45 then return end
            local g,raw,s,b,delta=meetingAccount(m,q.room)
            if raw~=q.raw or b~=q.bank or delta~=q.delta or S.encode(s)~=q.after then
                tip("Figures changed. Review the sale again."); return
            end
            db.commit(g,raw,s,delta,b,bank)
            lead(g,s)
            if dispatch then dispatch.sync(g,s,m.player) end
            if not E.operating(s) then timer,probe=0,0 end
            if not next(s.sites) then payTime=0 end
            seen,quote=nil,nil
            tip("Sold "..E.list[m.id].name.." for $"..tostring(delta).." to BuckMe.")
        end
    end
    if type(vise.on_unload)=="function" then
        vise.on_unload(function(reason)
            hudOK=false
            if dispatch then dispatch.remove(reason) end
            if reason~="shutdown" then stopMeeting() end
        end)
    end
    local recovery
    local function handle(a)
        local op=a[1]
        local prev=quote
        quote=nil
        local previous=recovery
        recovery=nil
        local g,raw,s,player=account(true)
        local b=bank(0)
        if not s then
            CEO.site=0
            stopMeeting()
            seen=nil
            local info,records,primary=db.options(g,raw,b)
            if op=="recover" then
                local index=a[3]
                -- A recheck issues a new, single-use token. Reject stale input before
                -- writing anything and tell the page what needs to be checked.
                local now=vise.time.clock()
                assert(previous and previous.token==a[2],"Review refreshed. Check the payment again.")
                assert(previous.gen==g and previous.player==player,"Save or character changed. Check the active save.")
                assert(now>=previous.at and now-previous.at<=90,"Review expired. Check the payment again.")
                assert(previous.marker==raw and previous.primary==primary and type(index)=="number"
                    and records[index] and records[index]==previous.records[index]
                    and previous.balance==b,"Balance or records changed. Review the new figures.")
                assert(not info.drift or a[4]=="verified","Check the original payment in BuckMe first.")
                assert(bank(0)==b,"BuckMe changed. Review the new balance.")
                db.finish(g,raw,records[index],primary)
                reviewNeeded=false
                timer,probe,payTime=0,0,0
                return view(g,records[index],S.decode(records[index]),b,player)
            end
            serial=serial+1
            recovery={token=serial,gen=g,player=player,marker=raw,primary=primary,balance=b,records=records,at=vise.time.clock()}
            info.token,info.version=serial,E.version
            return {recovery=info}
        end
        if op=="status" then return view(g,raw,s,b,player) end
        -- Fresh portfolios can open without writing to the save. The first
        -- confirmed change uses the same verified write path as every update.
        if op=="cancelJob" and dispatch then
            dispatch.cancel("Cancelled by phone")
            return view(g,raw,s,b,player)
        end
        assert(seen and seen.gen==g and seen.player==player and seen.raw==raw,"Account changed. Refresh first.")
        if op=="mark" or op=="stop" or op=="resetStops" or op=="risk" or op=="scout" then
            assert(not meeting and (not dispatch or not dispatch.active()),"Finish or cancel the current visit or delivery first")
            local id=a[2]
            if op=="risk" then
                assert(dispatch,"No dispatch module")
                dispatch.toggle()
                return view(g,raw,s,b,player)
            elseif op=="mark" or op=="scout" then
                local cfg=E.list[id]
                assert(cfg and cfg.canCheck and cfg.site.x,"No landmark available")
                if op=="scout" then
                    vise.native.call("HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",cfg.site.x,cfg.site.y,0,0)
                    return {requested=true}
                end
                assert(s.sites[id],"Buy the business first")
                local pos=livePos(player)
                assert(distance(cfg.site,pos.x,pos.y)<=cfg.site.radius,"Stand near the named store")
                bind(s,id,pos)
            elseif op=="stop" then
                assert((id==1 or id==2) and next(s.sites),"Choose a store or house stop")
                local pos=livePos(player)
                assert(vise.native.call("INTERIOR::GET_INTERIOR_FROM_ENTITY","h->i32",player)==0,"Stand outside at the entrance")
                for i in pairs(s.sites) do
                    local v=E.pickupPin(s,i) or (E.active(s,i) and E.list[i].site)
                    assert(not v or (v.x-pos.x)^2+(v.y-pos.y)^2>=100^2,"Move at least 100 m from all pickups")
                end
                s.stops=s.stops or {}
                local other=s.stops[3-id]
                assert(not other or (other.x-pos.x)^2+(other.y-pos.y)^2>=30^2,"Choose a different door")
                s.stops[id]=pos
            else
                s.stops=nil
            end
            s.rev=s.rev+1
            return view(g,db.commit(g,raw,s,0),s,b,player)
        end
        if op=="ceo" then
            local id=a[2]
            assert(type(id)=="number" and s.sites[id],"Select your own business")
            lead(g,s,id)
            return view(g,raw,s,b,player)
        end
        if op=="hud" then
            CEO.mode=(CEO.mode+1)%3
            CEO.remaining=6
            return view(g,raw,s,b,player)
        end
        if op=="location" or op=="route" or op=="onsite" or op=="meet" or op=="cancelMeeting" then
            return visit(op,a[2],g,raw,s,player,b)
        end
        if op=="review" then
            local action,id=a[2],a[3]
            assert(a[4]==s.rev and type(id)=="number" and id%1==0 and (E.list[id] or (id==0 and (action=="withdrawAll" or action=="rename"))),"Refresh listing")
            local delta=E.transfer(s,id,action,a[5])
            local boardNet=0
            if action=="appoint" then
                for slot,v in pairs(s.sites) do boardNet=boardNet+E.metrics(slot,v,s).net end
            end
            assert(b+delta>=0 and b+delta<=E.cap,"Insufficient funds or bank limit")
            checkRoom(delta)
            serial=serial+1
            quote={amount=a[5],token=serial,gen=g,raw=raw,bank=b,action=action,id=id,delta=delta,
                player=player,proposed=S.encode(s),at=vise.time.clock()}
            local site=s.sites[id]
            return {boardNet=boardNet,reserve=site and site.cash or 0,token=serial,delta=delta,bank=b,net=site and E.metrics(id,site,s).net or 0}
        end
        assert(op=="confirm" and prev and prev.token==a[2] and prev.gen==g and prev.raw==raw
            and prev.player==player and prev.bank==b and vise.time.clock()-prev.at>=0 and vise.time.clock()-prev.at<=30,"Quote expired. Refresh first.")
        local first=not E.operating(s)
        local delta=E.transfer(s,prev.id,prev.action,prev.amount)
        assert(delta==prev.delta and S.encode(s)==prev.proposed,"Quote changed")
        checkRoom(delta)
        assert(not is_withdrawing,"Withdrawal already in progress")
        is_withdrawing=prev.action=="claim" or prev.action=="collect" or prev.action=="withdrawAll"
        -- Snapshot with reserves deducted is verified before BuckMe is called.
        local success,newRaw=pcall(db.commit,g,raw,s,delta,b,bank)
        is_withdrawing=false
        if not success then error(newRaw) end
        if prev.action=="buy" then lead(g,s,prev.id) end
        trace("Confirmed "..prev.action.." #"..prev.id.." rev "..s.rev)
        if meeting and (meeting.gen~=g or not s.sites[meeting.id]) then stopMeeting() end
        if not E.operating(s) or first then timer,probe,payTime=0,0,0 end
        if not next(s.sites) then payTime=0 end
        return view(g,newRaw,s,b+delta,player)
    end
    local function reply(id,r)
        local ok,value=pcall(D.packet,r)
        if ok then
            local sent,why=pcall(vise.events.emit,"phone_kit.reply",{id=id,ok=true,v=value})
            if sent then return end
            value=why
        end
        log("Phone reply failed. "..D.message(value))
        -- A display problem must never replay the action.
        pcall(vise.events.emit,"phone_kit.reply",{id=id,ok=true,v={error="Reply unavailable. Reconnect to see the latest balances.",retryRead=true}})
    end
    local discoveryTick,gridOpen=D.watch(vise,discovery,app,log,tip,available,function()
        open,request,quote,seen,recovery=false,nil,nil,nil,nil
    end)
    vise.events.on("phone_kit.to_host",function(m)
        if type(m)~="table" then return end
        if m.t=="hello" and not discovery.retried then discovery.runtimeSeen=true end
        -- A duplicate host notification must not discard an in-flight call.
        if m.t=="open" and m.app==app and open then return end
        if m.t=="close" or m.t=="open" then
            discovery.runtimeSeen=true
            discovery.inside=m.t=="open"
            open=discovery.inside and m.app==app
            if open then
                discovery.finished=true
                log("Phone Kit requested opening vicebusiness.")
            end
            request,quote,seen,recovery=nil,nil,nil,nil
        end
    end)
    vise.events.on("phone_kit.call",function(m)
        if type(m)~="table" or m.app~=app or m.fn~=app or type(m.id)~="number" then return end
        if type(m.args)~="table" then reply(m.id,{error="Invalid request"}); return end
        if not open then
            -- Phone Kit validates the caller against its active page before
            -- emitting phone_kit.call. Only a read may reattach after reload.
            if m.args[1]~="status" or discovery.inside then return end
            open,discovery.inside,discovery.finished=true,true,true
            request,quote,seen,recovery=nil,nil,nil,nil
            log("Reconnected from a Vice Business status request.")
        end
        if request then reply(m.id,{error="Busy. Refresh figures.",retryRead=true}); return end
        if not discovery.page then
            discovery.page=true
            log("Vice Business page contacted Luau.")
        end
        request={id=m.id,args=m.args,at=vise.time.clock()}
    end)
    local function settle(step)
        local previousGen=lastGen
        local g,raw,s,who=account()
        lead(g,s)
        if dispatch then dispatch.sync(g,s,who) end
        if previousGen and previousGen~=g then return end
        -- Reuse the ten-second clock, only an open Legacy page requests a read.
        if open and (not E.operating(s) or timer+step+0.000001<E.period) then
            pcall(vise.events.emit,"phone_kit.to_page",{name="vb06_legacy",v=s.rev})
        end
        if not E.operating(s) then timer,payTime=0,0 return end
        if next(s.sites) and not payPaused then
            payTime=payTime+step
            if payTime+0.000001>=PAY_PERIOD then
                payTime=math.max(0,payTime-PAY_PERIOD)
                local paid,reason=pcall(payday)
                if not paid then
                    log(D.message(reason))
                    if payPaused then pcall(vise.gameui.notice,"tip","Vice Business","Cash payout paused. Check your wallet.",nil,4) end
                end
            end
        end
        timer=timer+step
        if timer+0.000001<E.period then return end
        E.minute(s,math.random)
        db.commit(g,raw,s,0)
        if s.newMessage then pcall(staffText,s.newMessage) end
        timer=math.max(0,timer-E.period)
        if meeting and meeting.page then
            clearInteraction(meeting)
            tip("Reserves updated. Review the new price.")
        end
        if open then pcall(vise.events.emit,"phone_kit.to_page",{name="vb01_settled",v=s.day}) end
    end
    vise.on_tick(function(dt)
        if primes<12 then
            primeWait=primeWait-dt
            if primeWait<=0 then
                primes=primes+1
                primeWait=1
                if db.prime() then primes=12 end
            end
        end
        if not discovery.finished then
            local ok,err=pcall(discoveryTick,dt)
            if not ok then discovery.finished=true; log(D.message(err)) end
        end
        if meeting then
            local ok,why=pcall(worldTick,math.max(0,math.min(dt,0.25)))
            if not ok then
                stopMeeting()
                log(D.message(why))
                tip("Visit stopped. Check Portfolio and BuckMe before retrying.")
            end
        end
        if CEO.site>0 and not open and not discovery.inside and (CEO.mode==2 or CEO.remaining>0) then
            if CEO.mode~=2 and not CEO.hidden then CEO.remaining=math.max(0,CEO.remaining-math.max(0,dt)) end
            CEO.check=(CEO.check or 0)-dt
            if CEO.check<=0 then
                CEO.check=.4
                local ok,ready=pcall(available)
                CEO.hidden=not ok or not ready or gridOpen()==true
            end
        end
        if dispatch then
            dispatch.setOverlay(hudOK)
            local ok,err=pcall(dispatch.tick,math.max(0,math.min(dt,0.25)),
                request~=nil or meeting~=nil or open or discovery.inside or reviewNeeded==true)
            if not ok then dispatch.fault(D.message(err)) end
        end
        -- Cheap clock samples. No offline catch-up or bank retry.
        probe=probe+math.max(0,math.min(dt,0.25))
        if request then
            local q=request
            request=nil
            if not open then return end
            if vise.time.clock()-q.at>2 then quote=nil; reply(q.id,{error="Request expired. Refresh."}); return end
            local ok,r=pcall(handle,q.args)
            if not ok then
                quote,seen=nil,nil
                log(D.message(r))
                r={error=D.message(r)}
                if q.args[1]=="confirm" then
                    local reviewed,status=pcall(handle,{"status"})
                    if reviewed and status.recovery then r=status end
                end
            end
            reply(q.id,r)
        elseif probe>=10 or timer+probe+0.000001>=E.period or
            (not payPaused and payTime+probe+0.000001>=PAY_PERIOD) then
            local step=math.min(10.5,probe)
            probe=0
            local previousTimer=timer
            local ok,err=pcall(settle,step)
            if not ok then
                -- Restore elapsed time only when the minute failed before it was committed.
                if timer+0.000001>=E.period then timer=previousTimer end
                local text=D.message(err)
                if text~=lastError then log(text); lastError=text end
            else lastError=nil end
        end
    end)
    log("3.0.0-beta.8 loaded. Waiting for Phone Kit discovery.")
end
local ok,why=pcall(start)
if not ok then
    log("Disabled: "..tostring(why))
    -- If a required module is missing, tell just our page which one.
    local text=tostring(why)
    local lib=text:match("vb0[13]_[%w_]+")
    local hint=lib and ("Check scripts/lib/"..lib..".luau and update all Beta 8 files.") or "Enable ViceBusiness.luau and check the first [ViceBusiness] line in vise.log."
    if vise.events and vise.events.on then
        pcall(vise.events.on,"phone_kit.call",function(m)
            if type(m)=="table" and m.app=="vicebusiness" and m.fn=="vicebusiness" and type(m.id)=="number" then
                pcall(vise.events.emit,"phone_kit.reply",{id=m.id,ok=true,v={error=hint,unavailable=true}})
            end
        end)
    end
end
