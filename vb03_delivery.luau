-- Only this module owns a delivery. Phone and HUD are views, never clocks.
local Delivery={version="3.0.0-beta.8"}
function Delivery.new(c)
    local E,nav=c.E,c.nav.new()
    local d,job,gen,ped,record={},nil,nil,nil,nil
    local msg,last,lastError,phase="","","","IDLE"
    local warned=false -- once for the lifetime of this loaded script
    local promptId,promptText=nil,nil
    local busy,off,held,wait,poll,since=false,false,true,0,0,0
    local key=c.key==69 and "E" or ("VK "..c.key)
    local box,npcs,cast,risk=nil,nil,nil,false
    if c.box and vise.mm3_64 then
        local ok,b=pcall(c.box.new,c.trace)
        if ok then box=b end
    end
    local function valid(h)
        return type(h)=="string" and #h==16 and h~=string.rep("\0",16) and vise.native.handle_valid(h)
    end
    local function hidePrompt()
        if promptId then pcall(vise.gameui.prompt_hide,promptId) end
        promptId,promptText=nil,nil
    end
    local function show(text)
        text=text or ""
        if text~=msg then
            hidePrompt()
            if text:sub(1,1)=="[" and type(vise.gameui.prompt)=="function" then
                local ok,id=pcall(vise.gameui.prompt,text)
                if ok and type(id)=="number" and id~=0 then promptId,promptText=id,text end
            end
            if text~="" and not c.overlay and not promptId then c.tip(text) end
        end
        msg=text
    end
    local function removeBox()
        if box and box.stage~="idle" then pcall(box.clear,job and job.pos) end
    end
    local function release(settling)
        phase="SETTLING"
        held,wait=true,1
        show()
        removeBox()
        job=nil
        pcall(nav.clear)
        if cast then pcall(cast.cleanup,cast,"delete") end
        if not settling then phase="IDLE" end
    end
    function d.active() return job~=nil or busy end
    function d.prompt() return msg end
    function d.setOverlay(value) c.overlay=value end
    function d.cancel(reason)
        if job then
            release()
            last=reason
            c.trace(reason)
        else show() end
    end
    function d.suspend()
        record=nil
        d.cancel("Payment needs review")
    end
    function d.remove(reason)
        off=true
        record=nil
        if reason=="shutdown" then job=nil; msg=""; promptId=nil; return end -- no calls into a tearing-down engine
        release()
        if box then pcall(box.sweep,0) end
    end
    function d.fault(msgText)
        busy=false
        d.cancel("Route stopped. Check reserves.")
        last=tostring(msgText):gsub("^.-:%d+: ",""):sub(1,110)
        if lastError~=msgText then c.log("Dispatch: "..msgText); lastError=msgText end
        poll=2
    end
    function d.sync(g,s,pl)
        if gen~=g or pl~=ped then
            d.cancel("Player changed")
            last,gen,ped,held,poll,risk="",g,pl,true,0,false
        end
        record=s
        if job and (not s.sites[job.id] or (s.runs or 0)+1~=job.number) then d.cancel("Account changed") end
    end
    function d.report()
        return {active=job~=nil,phase=phase,site=job and job.id or 0,completed=record and record.runs or 0,
            earned=record and record.earned or 0,destination=job and job.door.name or "",area=job and job.door.area or "",indoor=job~=nil and job.door.shop~=nil,
            bonus=job and job.bonus or 0,last=last,key=key,challenge=risk,
            store=record~=nil and record.stops~=nil and record.stops[1]~=nil,house=record~=nil and record.stops~=nil and record.stops[2]~=nil}
    end
    function d.toggle()
        assert(not job,"Finish the current route")
        if not cast then
            local ok,n=pcall(require,"npc_director")
            assert(ok and n and n.Director and n.set_combat_target,"Install VISE 0.9.10 NPC support")
            npcs=n
            cast=n.Director.new()
        end
        risk=not risk
    end
    local function safe()
        if off or not c.available() then return false end
        local player=vise.native.call("PLAYER::PLAYER_PED_ID","->h")
        return player==ped and valid(player)
            and vise.native.call("PED::IS_PED_DEAD_OR_DYING","h,b->b",ped,true)==false
            
    end
    local function challenge(distance,dt)
        if not risk or not cast or not job then return end
        local j=job
        if not j.rolled and distance>=60 and distance<=100 then
            j.rolled=true
            if j.door.chance>0 and math.random(100)<=j.door.chance then
                -- Asynchronous VISE npc_director. Check the spot is vacant first.
                local p=j.door
                local function nearby(x,y,z,r)
                    local buf=buffer.create(16)
                    local ok,found=pcall(vise.native.call,"PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",
                        x,y,z,r,true,true,buf,false,false,false,false)
                    if not ok or found==nil then return nil end
                    local h=buffer.readstring(buf,0,16)
                    if found and valid(h) and h~=ped then return h end
                    return false
                end
                if nearby(p.x,p.y,p.z,5)==false then
                    j.ambush_spawned=true
                    cast:spawn_async({model="a_m_y_skater_01",x=p.x,y=p.y,z=p.z,
                        search_radius=2.5,snap_ground=false,timeout_ms=3500,tag="vb03_courier",
                        async_candidates=function(x,y,z,r)
                            local h=nearby(x,y,z,r)
                            return h and {h} or {}
                        end},function(h)
                            if job==j and valid(h) and safe() and h~=ped then npcs.set_combat_target(h,ped) end
                        end)
                end
            end
        end
        if j.ambush_spawned then cast:tick(dt) end
    end
    local function pick(id,pos)
        local g,_,s,pl=c.account()
        assert(g==gen and pl==ped and s.sites[id] and not job and E.active(s,id),"Ownership changed")
        assert(E.pickupDistance(s,id,pos)~=nil,"Pickup changed")
        assert(box,"Physical parcel support unavailable. Check VISE.")
        local choices=E.destinations(s,id,pos)
        assert(#choices>0,"No safe destination")
        local door=choices[(s.runs or 0)%#choices+1]
        assert(s.sites[id].cash<=E.cap-door.bonus,"Withdraw reserves before collecting a parcel")
        job={id=id,number=(s.runs or 0)+1,gen=g,player=pl,seconds=0,door=door,bonus=door.bonus,pos=pos,origin=pos}
        phase="LOADING"
        c.trace("Delivery #"..job.number.." collecting physical parcel")
        box.step(0,ped,pos)
        show("Collecting parcel… stand still")
    end
    local function settle()
        local j=job
        assert(phase=="DROP_READY" and j and j.ready,"Route changed")
        phase="SETTLING"
        release(true) -- disarm before writing, even if a save fails
        local ok,updated=pcall(c.credit,j)
        phase="IDLE"
        if ok then
            record=updated
            last=j.door.name.."  +$"..j.bonus
            c.tip("+$"..j.bonus.." to "..E.list[j.id].name.." reserves")
        else
            last="Save interrupted. Check reserves."
            c.log("Delivery settlement: "..tostring(updated))
            c.tip(last)
        end
    end
    local function press(edge,text,action)
        if not edge or (msg~="" and msg~=text) or busy or wait>0 then show(text);return end
        c.trace("Use "..text)
        busy,wait=true,.8
        show()
        local ok,why=pcall(action)
        busy=false
        if not ok then
            d.fault(tostring(why))
            if not warned then
                warned=true
                c.tip("Action stopped. Check Routes and reserves.")
            end
        end
    end
    local function inspect(blocked,edge,dt)
        if not safe() then d.cancel("Player unavailable");return end
        local call=vise.native.call
        local foot=call("PED::IS_PED_ON_FOOT","h->b",ped)==true
        if job then
            local g,_,why=vise.gameui.save_get("vb01_main")
            if why or g~=gen or job.seconds>900 then d.cancel("Route expired");return end
            if not foot then
                if phase=="LOADING" then d.cancel("Pickup interrupted");return end
                if box and box.stage~="idle" then
                    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",ped,true)
                    local newPos={x=x,y=y,z=z}
                    if E.validPos(newPos) then job.pos=newPos end
                    removeBox()
                end
            end
        end
        if blocked or not vise.gameui.phone or vise.gameui.phone.is_open()~=false then show();return end
        if not foot and not job then show();return end
        local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",ped,true)
        local pos={x=x,y=y,z=z}
        assert(E.validPos(pos),"Position unavailable")
        if job then
            local dest=job.door
            job.pos=pos
            local dist=math.sqrt((x-dest.x)^2+(y-dest.y)^2)
            if foot then
                local ok,err=pcall(box.step,dt,ped,pos)
                if not ok or box.stage=="failed" then
                    local reason=box.error or tostring(err)
                    d.cancel("Parcel could not be collected")
                    c.log("Parcel: "..reason)
                    c.tip("Parcel unavailable: "..reason)
                    return
                end
            end
            if phase=="LOADING" then
                if not foot or (pos.x-job.origin.x)^2+(pos.y-job.origin.y)^2>8^2 then
                    d.cancel("Pickup interrupted");return
                end
                if box.stage~="hands" then show("Collecting parcel… stand still");return end
                assert(nav.start(dest),"Waypoint rejected")
                phase="CARRYING"
                show("Setting delivery waypoint…")
                return
            end
            if not job.ready then
                local ready=nav.check(dt)
                if ready==false then
                    d.cancel("Waypoint unavailable")
                    c.tip("No waypoint confirmed. Pickup cancelled.")
                    return
                end
                if not ready then return end
                job.ready=true
                c.tip("Deliver to "..dest.name.." · "..dest.area.."   +$"..job.bonus)
            end
            local success=pcall(challenge,dist,dt)
            if not success then
                risk=false
                if cast then pcall(cast.cleanup,cast,"delete") end
            end
            local within=foot and box.stage=="hands" and dist<=4 and math.abs(z-dest.z)<=3
            if within and dest.shop then
                within=dist<=math.max(4,E.list[dest.shop].pickup) and math.abs(z-dest.z)<=3
            end
            if within then
                phase="DROP_READY"
                press(edge,"["..key.."]  Deliver to "..dest.name.."  +$"..job.bonus,settle)
            else
                phase="CARRYING"
                if c.overlay then show((dest.shop and "Inside  /  " or "Parcel  /  ")..dest.name.."   "..math.ceil(dist).." m") else show() end
            end
            return
        end
        local closest,score
        for id in ipairs(E.list) do
            if record.sites[id] then
                local dist=E.pickupDistance(record,id,pos)
                if dist and (not score or dist<score) then closest,score=id,dist end
            end
        end
        if closest then
            if not box then show("Physical parcel unavailable. Check VISE.");return end
            local ok,carrying=pcall(call,"ENTITY::_GET_IS_CARRYING_SOMETHING","h->b",ped)
            if ok and carrying==true then show("Put down the other item first");return end
            local cfg=E.list[closest]
            press(edge,"["..key.."]  Collect parcel / "..cfg.name,function() pick(closest,pos) end)
            return
        end
        show()
    end
    function d.tick(dt,blocked)
        if off then return end
        wait=math.max(0,wait-dt)
        if job then job.seconds=job.seconds+dt end
        local down=vise.input.is_key_down(c.key)==true
        local nativeEdge=false
        if promptId and not blocked and type(vise.gameui.prompt_pressed)=="function" then
            local ok,pressed=pcall(vise.gameui.prompt_pressed,promptId)
            nativeEdge=ok and pressed==true
        end
        local edge=(nativeEdge or (down and not held)) and not blocked and wait<=0
        held=down
        if blocked then show() end
        since=since+dt
        poll=poll-dt
        if poll>0 and not edge then return end
        local elapsed=since
        since,poll=0,job and .25 or .4
        if box then pcall(box.sweep,elapsed) end
        if not record or (not job and not next(record.sites)) then show();return end
        inspect(blocked,edge,elapsed)
    end
    return d
end
return Delivery
