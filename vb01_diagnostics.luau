local D={}
function D.check(v)
    for name,group in pairs({events={"on","emit"},native={"call","available","handle_valid"},time={"clock"},gameui={"save_get","save_set","available"}}) do
        for _,field in ipairs(group) do
            assert(v[name] and type(v[name][field])=="function","Missing vise."..name.."."..field)
        end
    end
    assert(type(v.on_tick)=="function","VISE tick support required")
end
function D.message(err)
    local text=tostring(err):gsub("^.-:%d+: ",""):sub(1,145)
    return text
end
D.version="3.0.0-beta.7"
-- Keep Phone Kit replies shallow. A full holding, ledger or recovery
-- snapshot crosses the event bus as bounded UTF-8 strings. The page
-- unpacks identical fields. No VISE or Phone Kit settings are changed.
local escapes={['"']='\\"',['\\']='\\\\'}
local function quote(v)
    return '"'..v:gsub('[%z\1-\31\\"]',function(ch)
        return escapes[ch] or string.format("\\u%04x",string.byte(ch))
    end)..'"'
end
local function encode(v)
    local k=type(v)
    if k=="nil" then return "null" end
    if k=="boolean" then return v and "true" or "false" end
    if k=="string" then return quote(v) end
    if k=="number" then
        assert(v==v and math.abs(v)<math.huge,"Invalid display number")
        return tostring(v)
    end
    assert(k=="table","Bad display data")
    local pieces={}
    if #v>0 or not next(v) then
        for i,value in ipairs(v) do pieces[i]=encode(value) end
        return "["..table.concat(pieces,",").."]"
    end
    for key,value in pairs(v) do
        assert(type(key)=="string","Invalid field")
        pieces[#pieces+1]=quote(key)..":"..encode(value)
    end
    return "{"..table.concat(pieces,",").."}"
end
local function columns(rows)
    local names,seen={},{}
    for _,row in ipairs(rows) do
        for k in pairs(row) do
            if k~="info" and not seen[k] then
                names[#names+1]=k
                seen[k]=true
            end
        end
    end
    table.sort(names)
    local encoded={encode(names)}
    for _,row in ipairs(rows) do
        -- Dormant slots only need a display name for old receipts and suppliers.
        if row.name and not row.info and not row.enabled and not row.checkable then
            encoded[#encoded+1]=quote(row.name)
        else
            local data={}
            for i,name in ipairs(names) do data[i]=encode(row[name]) end
            encoded[#encoded+1]="["..table.concat(data,",").."]"
        end
    end
    return "["..table.concat(encoded,",").."]"
end
function D.packet(result)
    if not result.items and not result.recovery then return result end
    local source=result.items or result.recovery.previous
    local details={}
    for i,c in ipairs(source) do
        if c.info then
            local row={slot=i}
            for k,v in pairs(c.info) do row[k]=v end
            details[#details+1]=row
        end
    end
    local general={}
    for k,v in pairs(result.recovery or result) do
        if k~="previous" and k~="items" then general[k]=v end
    end
    local text="["..encode(general)..","..columns(source)..","..columns(details).."]"
    local packet={vb3=result.recovery and "review" or "home",n=0}
    local pos=1
    while pos<=#text do
        local stop=math.min(#text,pos+1199)
        while stop<#text and string.byte(text,stop+1)>=128 and string.byte(text,stop+1)<192 do stop=stop-1 end
        assert(packet.n<24,"Phone report too large")
        packet.n=packet.n+1
        packet["p"..packet.n]=text:sub(pos,stop)
        pos=stop+1
    end
    return packet
end

-- Host registration diagnostics have no authority over save data or bank calls.
function D.watch(vise,discovery,app,log,tip,available,onGone)
    local ui=vise.gameui
    -- The host lists apps before the shared runtime attempts app_add. A list alone
    -- cannot confirm that a tile was accepted. Never add, remove or poll a tile here.
    vise.events.on("phone_kit.host",function(m)
        if type(m)~="table" then return end
        if m.t=="gone" then
            onGone()
            discovery.inside=false
            if not discovery.finished then discovery.listed,discovery.count,discovery.checked=false,nil,nil end
            return
        end
        if discovery.finished or m.t~="apps" or type(m.list)~="table" then return end
        local count,found=0,false
        local ids={}
        for _,entry in pairs(m.list) do
            if type(entry)=="table" and type(entry.id)=="string" and not ids[entry.id] then
                ids[entry.id]=true
                count=count+1
                if entry.id==app then found=true end
            end
        end
        if discovery.count==count and discovery.listed==found then return end
        discovery.checked=nil
        discovery.listed,discovery.count=found,count
        if found then
            log("Host listed vicebusiness. Check [phone-kit] app vicebusiness on the home screen for registration.")
        else
            log("Host list missing vicebusiness ("..count.." unique IDs). Check scripts/phone_kit/apps/vicebusiness/app.json and index.html.")
        end
        if count>8 or (count==8 and not found) then
            log("Check the Phone Kit tile limit. Look for no room for vicebusiness in vise.log.")
        end
    end)
    local function onHome()
        local phone=ui.phone
        if not phone or type(phone.home_apps)~="function" then return nil end
        local ok,rows=pcall(phone.home_apps)
        if not ok or type(rows)~="table" then return false end
        for _,row in pairs(rows) do
            if type(row)=="table" and row.custom and row.display_name=="Vice Business" then return true end
        end
        -- The app may be on another page or its display name may be unavailable.
        return false
    end
    local function runtimeUnseen()
        -- A missing entry is only a clue. Some versions omit names or statistics.
        if discovery.runtimeSeen or not vise.perf or type(vise.perf.stats)~="function" then return false end
        local ok,s=pcall(vise.perf.stats)
        if not ok or type(s)~="table" or type(s.scripts)~="table" then return false end
        local selfSeen=false
        for _,v in pairs(s.scripts) do
            if type(v)=="table" and type(v.name)=="string" then
                local n=string.lower(v.name)
                if n:find("phone_kit_runtime",1,true) then return false end
                if n:find("vicebusiness",1,true) then selfSeen=true end
            end
        end
        return selfSeen
    end
    -- VISE's phone example documents that registration can be unavailable
    -- with the phone closed. Reserve the listed-app retry for the home grid.
    local function gridOpen()
        if not ui.phone or type(ui.phone.is_open)~="function" then return nil end
        local ok,shown=pcall(ui.phone.is_open)
        if ok and type(shown)=="boolean" then return shown end
        return nil
    end
    local function discoveryTick(dt)
        local d=discovery
        if d.finished or d.inside then return end
        local step=math.max(0,math.min(dt,0.25))
        d.elapsed=d.elapsed+step
        -- Check for the first open at most twice a second. Avoid native calls
        -- on every frame, and stop entirely after confirmation or timeout.
        local grid=nil
        if d.listed and not d.retried and ui.phone and type(ui.phone.is_open)=="function" then
            d.poll=(d.poll or 0)+step
            if d.poll<0.5 then return end
            d.poll=0
            grid=gridOpen()
            if grid==false and d.checked and d.elapsed<120 then return end
        end
        if grid~=true and d.elapsed<12 then return end
        local ok,ready=pcall(available)
        if not ok or not ready then
            d.elapsed=0
            return
        end
        local seenTile=onHome()
        if seenTile then
            d.finished=true
            log("Confirmed Vice Business in phone.home_apps.")
            return
        end
        if grid==false and d.elapsed<120 and seenTile==false and not runtimeUnseen() then
            d.checked=true
            log("Waiting to retry on the phone home screen.")
            return
        end
        d.elapsed=0
        -- One bounded refresh, including a listed app whose first registration may
        -- have failed. Phone Kit skips every id it has already registered.
        if not discovery.retried and (not discovery.listed or seenTile==false or grid==true) then
            discovery.retried=true
            log("Requesting one Phone Kit app list retry.")
            local sent=pcall(vise.events.emit,"phone_kit.to_host",{t="hello"})
            if not sent then log("Phone Kit app list request failed.") end
            return
        end
        discovery.finished=true
        if runtimeUnseen() then
            log("Runtime not seen in VISE script stats. Check phone_kit_runtime.luau and lib/ui_kit_draw.luau.")
            tip("Enable phone_kit_runtime.luau in Mods. Check the Phone Kit files.")
        elseif not discovery.count then
            log("No app list after retry. Check phone-kit.asi, phone_kit_runtime.luau and plugins/PhoneKit/phone-kit-host.exe.")
            tip("No Phone Kit reply. Run Check-Installation.html.")
        elseif not discovery.listed then
            log("App not listed after retry. Check the vicebusiness folder and app.json.")
            tip("App folder not listed. Run Check-Installation.html.")
        else
            log("Tile unconfirmed. Check other phone pages and the [phone-kit] registration line in vise.log.")
        end
    end
    return discoveryTick,gridOpen
end

function D.draw(vise,CEO,open,discovery,dispatch,E)
    local ui=vise.ui
    if not ui then return end
    local prompt=dispatch and dispatch.prompt() or ""
    local show=not open and not discovery.inside and not CEO.hidden and CEO.site>0 and CEO.mode>0 and (CEO.mode==2 or CEO.remaining>0)
    if not show and prompt=="" then return end
    local w,h=ui.viewport_size()
    if not w or w<400 or h<300 then return end
    local k=math.max(.82,math.min(1.75,h/900))
    local function text(x,y,value,size,r,g,b,a,bold)
        if ui.draw_text_px and ui.draw_text_px(x,y,value,size*k,r,g,b,a,bold,0)==true then return end
        ui.draw_text(x,y,value,r,g,b,a)
    end
    if show then
        local alpha=CEO.mode==2 and 1 or math.min(1,CEO.remaining)
        local x,y=w*.966-273*k,h*.212
        ui.draw_rect(x,y,273*k,61*k,.047,.052,.079,alpha*.91,8*k)
        ui.draw_rect(x+9*k,y+11*k,3*k,39*k,.57,.92,.78,alpha,1)
        text(x+24*k,y+9*k,"CURRENTLY CEO OF",12,.60,.90,.81,alpha,1)
        text(x+24*k,y+26*k,E.list[CEO.site].name,19,1,1,1,alpha,2)
    end
    if prompt~="" then
        local width=math.min(w-32,421*k)
        local x,y=(w-width)/2,h*.824
        ui.draw_rect(x,y,width,39*k,.047,.052,.079,.94,7*k)
        text(x+13*k,y+10*k,prompt,15,.88,1,.95,1,1)
    end
end

return D
