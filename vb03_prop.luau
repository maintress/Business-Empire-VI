-- Only one requested parcel per active route. Native model, no streamed assets.
-- VISE cookbook: tracked spawns (when available), otherwise asynchronous static
-- creation at an empty, exact point. A returned status is NOT an object handle.
local Box={version="3.0.0-beta.8"}
local MODEL="prop_am_box_cardboard_sahara_02a_carry"
local CONFIG=0xDB25C84A
local ZERO=string.rep("\0",16)
local function call(...)
    local ok,a,b,c=pcall(vise.native.call,...)
    if ok then return a,b,c end
end
local function valid(h)
    return type(h)=="string" and #h==16 and h~=ZERO and vise.native.handle_valid(h)
end
local function coords(x,y,z)
    if type(x)=="number" and type(y)=="number" and type(z)=="number" and
        math.abs(x)<32768 and math.abs(y)<32768 and math.abs(z)<2700 then return {x=x,y=y,z=z} end
end
local function dist(a,b)
    return (a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2
end
function Box.new(trace)
    local hash=assert(vise.mm3_64(MODEL))
    local b={stage="idle"}
    local age,point,object,owner,req,late,method,carryReady=0,nil,nil,nil,nil,nil,nil,false
    local function matching(h)
        if not valid(h) or call("ENTITY::DOES_ENTITY_EXIST","h->b",h)~=true then return false end
        local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
        return model~=nil and tostring(model):upper()==tostring(hash):upper()
    end
    local function attached(h,ped)
        return matching(h) and valid(ped) and call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY","h,h->b",h,ped)==true
    end
    local function lookup(p,r,host)
        return call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE","v3,f32,u64,b,b,b->h",p.x,p.y,p.z,r,hash,false,host,false)
    end
    local function findExact(p)
        if not p then return nil end
        for _,host in ipairs({true,false}) do
            local h=lookup(p,.35,host)
            if matching(h) then
                local at=coords(call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true))
                if at and dist(at,p)<=.15^2 and call("ENTITY::GET_ENTITY_ATTACHED_TO","h->h",h)==ZERO then return h end
            end
        end
    end
    local function erase(h,ped)
        if not matching(h) then return end
        local parent=call("ENTITY::GET_ENTITY_ATTACHED_TO","h->h",h)
        if parent~=ZERO and (not ped or parent~=ped) then return end
        if ped and parent==ped and valid(ped) then
            if method=="task" and h==object then call("TASK::_REMOVE_TASK_CARRIABLE","h->",h) end
            call("ENTITY::DETACH_ENTITY","h,b,b->",h,true,true)
        end
        call("OBJECT::DELETE_OBJECT","buf->",buffer.fromstring(h))
    end
    local function releaseRequest(id)
        if id then call("VISE::_CREATE_RELEASE","u32->",id) end
    end
    function b.sweep(dt)
        if not late or not vise.native.available() then return end
        late.time=late.time-dt
        if late.req then
            local state,h=call("VISE::_CREATE_RESULT","u32->i32,h",late.req)
            if state==2 then erase(h); releaseRequest(late.req); late=nil
            elseif state==0 or state==3 or late.time<=0 then releaseRequest(late.req); late=nil end
        else
            local h=findExact(late.point)
            if h then erase(h); late=nil elseif late.time<=0 then late=nil end
        end
    end
    function b.clear()
        if object and vise.native.available() then erase(object,owner) end
        if req or (not object and b.stage=="spawn") then
            -- A model can arrive late. Keep the one pending request rather than
            -- spawning repeatedly. Only clean up a tracked/exact-position parcel.
            late={req=req,point=point,time=60}
        end
        age,point,object,owner,req,method,carryReady,b.stage,b.error=0,nil,nil,nil,nil,nil,false,"idle",nil
    end
    local function fail(message)
        b.clear()
        b.stage,b.error="failed",message
        trace(message)
    end
    local function canTrack()
        if type(vise.native.resolve)~="function" then return false end
        local ok,a=pcall(vise.native.resolve,"VISE::_CREATE_OBJECT_TRACKED")
        local ok2,c=pcall(vise.native.resolve,"VISE::_CREATE_RESULT")
        local ok3,d=pcall(vise.native.resolve,"VISE::_CREATE_RELEASE")
        return ok and a~=nil and a~=false and a~=0 and ok2 and c~=nil and c~=false and c~=0 and ok3 and d~=nil and d~=false and d~=0
    end
    local function attachHand()
        if not matching(object) or not valid(owner) or type(vise.joaat)~="function" then return false end
        local ok,h=pcall(vise.joaat,"SKEL_R_Hand")
        if not ok or type(h)~="number" then return false end
        local bone=call("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME","h,u32->i32",owner,h)
        if type(bone)~="number" or bone<1 then return false end
        -- GTA VI has a different signature from GTA V. Use the actual hand
        -- bone and verified 10-parameter native, with collision disabled.
        local success=pcall(vise.native.call,"ENTITY::ATTACH_ENTITY_TO_ENTITY","h,h,i32,v3,v3,b,b,b,b,i32->",
            object,owner,bone,0.06,0.03,0.02,0,0,0,false,false,false,true,0)
        if success then b.stage,age,method="pin",0,"pin";trace("Fallback: right-hand parcel attachment requested") end
        return success
    end
    function b.step(dt,ped,pos)
        if b.stage=="failed" then return end
        if not valid(ped) or not pos then return fail("Player unavailable") end
        if b.stage=="idle" then
            if late then
                -- Wait for the previous queued spawn to resolve; do not make duplicates.
                return fail("Previous parcel still streaming; try again shortly")
            end
            if call("STREAMING::IS_MODEL_VALID","u64->b",hash)==false then return fail("Game does not recognize parcel model") end
            if call("ENTITY::_GET_IS_CARRYING_SOMETHING","h->b",ped)==true then return fail("Put down your other item") end
            owner,b.stage,age=ped,"config",0
            call("TASK::_REQUEST_CARRIABLE_CONFIG","u32,h->",CONFIG,ped)
            return
        end
        age=age+dt
        if owner~=ped then return fail("Character changed") end
        if b.stage=="config" then
            carryReady=call("TASK::_HAS_REQUESTED_CARRIABLE_CONFIG_LOADED","u32,h->b",CONFIG,ped)==true
            if not carryReady and age<3 then return end
            point=coords(call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS","h,v3->v3",ped,0,.65,.65))
            if not point or dist(point,pos)>4 then return fail("Invalid parcel spawn position") end
            if canTrack() then
                local n=call("VISE::_CREATE_OBJECT_TRACKED","u64,v3,b->u32",hash,point.x,point.y,point.z,true)
                if type(n)~="number" or n<=0 then return fail("Tracked parcel spawn refused") end
                req=n
            else
                -- Older VISE: static origin is deterministic, unlike a falling
                -- physics object. Reject ambiguous results before creating it.
                for _,host in ipairs({true,false}) do
                    if lookup(point,.45,host)~=ZERO then return fail("Parcel spawn area obstructed or lookup unavailable") end
                end
                local n=call("VISE::_CREATE_OBJECT","u64,v3,b->i32",hash,point.x,point.y,point.z,false)
                if type(n)~="number" or n<=0 then return fail("Parcel spawn refused by VISE") end
            end
            b.stage,age="spawn",0
            trace("Parcel spawn accepted")
            return
        end
        if b.stage=="spawn" then
            if age>15 then return fail("Parcel model did not stream") end
            if req then
                local state,h=call("VISE::_CREATE_RESULT","u32->i32,h",req)
                if state==3 or state==0 then releaseRequest(req);req=nil;b.stage="idle";return fail("Parcel creation failed") end
                if state~=2 then return end
                releaseRequest(req)
                req=nil
                if not matching(h) then b.stage="idle";return fail("Spawned parcel handle invalid") end
                object=h
            else
                object=findExact(point)
                if not object then return end
            end
            local at=coords(call("ENTITY::GET_ENTITY_COORDS","h,b->v3",object,true))
            if not at or dist(at,pos)>9 then return fail("Moved away while parcel was loading") end
            if call("ENTITY::_GET_IS_CARRYING_SOMETHING","h->b",ped)==true then return fail("Already carrying an item") end
            b.stage,age="attach",0
            if carryReady then
                method="task"
                call("TASK::TASK_CARRIABLE","h,u32,h,i32,i32->",object,CONFIG,ped,0,0)
            elseif not attachHand() then return fail("No usable carry configuration or hand bone") end
            return
        end
        if attached(object,ped) then
            if b.stage~="hands" then trace("Physical parcel attached to player") end
            b.stage,age="hands",0
        elseif b.stage=="hands" and age>1 then
            return fail("Parcel no longer attached")
        elseif b.stage=="attach" and age>5 then
            if call("ENTITY::_GET_IS_CARRYING_SOMETHING","h->b",ped)==true or not attachHand() then return fail("Game did not attach the parcel") end
        elseif b.stage=="pin" and age>2 then
            return fail("Right-hand attachment was not confirmed")
        end
    end
    return b
end
return Box
