-- Only the regular player waypoint. VISE 0.9.10 world_nav lines 492-522, 647-664, 704-737.
-- No route slots. Only clear a waypoint whose readback matches our request.
local Nav={version="3.0.0-beta.8"}
local function invoke(...)
    local ok,a,b,c=pcall(vise.native.call,...)
    if ok then return a,b,c end
end
function Nav.new()
    local aim,age,confirmed,previous
    local n={}
    local function matches(pos)
        if not pos or invoke("MAP::IS_WAYPOINT_ACTIVE","->b")~=true then return false end
        local x,y=invoke("MAP::_GET_WAYPOINT_COORDS","->v3")
        return type(x)=="number" and type(y)=="number" and (x-pos.x)^2+(y-pos.y)^2<=12^2
    end
    function n.clear()
        if aim and vise.native.available() and not previous and matches(aim) then invoke("MAP::SET_WAYPOINT_OFF","->") end
        aim,confirmed,previous=nil,false,false
    end
    function n.check(dt)
        if not aim then return false end
        if confirmed then return true end -- Never fight a player-edited waypoint.
        age=age+dt
        if matches(aim) then
            confirmed=true
            return true
        end
        if age>=2 then return false end
        return nil
    end
    function n.start(point)
        n.clear()
        previous=matches(point)
        local ok,result=pcall(vise.native.call,"HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",point.x,point.y,point.z,0)
        if not ok or result==false then return false end
        aim,age=point,0
        return true
    end
    return n
end
return Nav
