-- Vice Business V3 | Stable save slots, independent of Market display order.
local E = {version="3.0.0-beta.8",period=60,cap=999999999}
-- See FIELD-GUIDE.txt for CC BY 4.0 sources. Surveyed exterior doors, never for sale.
local DROPOFFS={
    {id="door1",type="hotel",verified=true,payout_bonus=0,ambush_chance=0,name="Grand Majestic",area="Tequesta",x=-1077.47,y=-1303.59,z=2.74}, -- L240
    {id="door2",type="hotel",verified=true,payout_bonus=125,ambush_chance=0,name="The Atoll",area="Ocean Beach",x=1941.14,y=1154.59,z=4.14}, -- L21
    {id="door3",type="hotel",verified=true,payout_bonus=250,ambush_chance=0,name="Sunlite Motel",area="Ocean Beach",x=1914.60,y=414.80,z=6.14}, -- L46
    {id="door4",type="hotel",verified=true,payout_bonus=375,ambush_chance=0,name="Plaza Island",area="Watson Bay",x=-5141.28,y=-3120.52,z=2.78}, -- L3587
    {id="door5",type="hotel",verified=true,payout_bonus=500,ambush_chance=0,name="X Hotel",area="Vice City",x=-1778.33,y=-512.96,z=2.99} -- L565
    ,{id="local_store",type="store",name="Store entrance",area="Saved stop",payout_bonus=250,ambush_chance=30,verified=false}
    ,{id="local_home",type="leonida_house",name="House entrance",area="Leonida",payout_bonus=500,ambush_chance=30,verified=false}
}
-- First sign confirmed by the player. L1669 only guides you to the shopping area.
-- A P record binds one verified pickup per store per save. Never target a scenery prop.
local function listing(id,label,category,price,base,rival,area,landmark,x,y,radius,verified,canCheck)
    local p={name=label,area=area,x=x,y=y,radius=radius}
    return {id=id,display_name=label,name=label,kind=category,category=category,
        price=price,base=base,rival=rival,site=p,landmark=landmark,
        enabled=verified,verified_interior=verified,unverified_in_build=not verified,
        canCheck=canCheck,interior_pos=nil,pickup_pos=nil,pickup=2.2,dropoff_pool={5,2,1,3,4},
        payout_base=3500,ambush_chance=30}
end
local BUSINESSES={
    -- Original Beta 3 waypoint restored.
    listing("drip_drops","Drip Drops","Clothing store",15000,450,"Boardwalk Apparel","Jules Shopping","L1669 area",-411.1,1639.7,48,true,true),
    listing("vetiver","Vetiver Minimarket","Convenience store",30000,850,"Jetty Mart","La Perle","L2400",-1007.1,1496.9,20,false,true),
    listing("legacy_3","Rideout Customs","Legacy holding",65000,1600,"Bayside Suds","Crosstown · Service desk","L2375",-870.0,972.5,28,false,true),
    listing("legacy_4","Burger Shot","Legacy holding",120000,3000,"Harbor Lunch","Hamlet","L363",-2551.0,-3380.0,24,false,true),
    listing("legacy_5","Marlin Motors","Legacy holding",250000,6500,"Vice Auto","Southside","L1599",-1631.7,-1750.6,30,false,true),
    listing("legacy_6","Ocean View Hotel","Legacy holding",500000,12000,"Coral House","Ocean Beach","L36",1945.8,649.1,35,false,true),
    listing("legacy_7","Vice City Shopping Plaza","Legacy holding",1500000,35000,"Sunrise Mall","Crosstown","L1646",-424.0,1593.3,34,false,true),
    listing("legacy_8","Heath Tower","Legacy holding",5000000,100000,"Bay Offices","Downtown","L221",-801.1,-433.7,32,false,true),
    listing("legacy_9","24/7 Supermarket","Legacy holding",95000,2500,"Seaview Market","Key Lento","L341",-1992.7,-5344.9,25,false,true),
    listing("legacy_10","Ajax Gym","Legacy holding",45000,1250,"Iron Coast","Vice Beach","L1869",1420.2,1766.1,24,false,true),
    listing("legacy_11","A1 Fashions","Legacy holding",58000,1550,"South Threads","Southside","L2361",-1679.7,-2092.4,19,false,true),
    listing("legacy_12","Wholesale Furniture Outlet","Legacy holding",360000,8900,"Bay Couriers","Southside · Dispatch office","L1043",-1558.5,-1630.9,32,false,true),
    listing("legacy_13","Ocean Beach Offices","Legacy holding",775000,18500,"Dune Builders","Ocean Beach · Project office","L1221",1649.8,1280.1,28,false,true),
    listing("phil_s_ammu_nation","Phil's Ammu-Nation","Retail",40000,1070,"North Pier Supply","Leonida (unspecified)","L1074",-1812.0,-2462.6,22,false,true),
    listing("black_eagle","Black Eagle","Retail",45000,1190,"Red Pine Outfitters","",nil,nil,nil,nil,false,false),
    listing("prestige_firearms","Prestige Firearms","Retail",50000,1310,"Metro Trading","",nil,nil,nil,nil,false,false),
    listing("pawn_gun","Pawn & Gun","Pawn shop",55000,1430,"Bayfront Pawn","Port Gellhorn","L298",-6345.0,3366.5,22,false,true),
    listing("zenon_s_pawn_shop","Zenon's Pawn Shop","Pawn shop",60000,1550,"Lucky Key Pawn","La Perle","L2397",-1119.1,1320.3,22,false,true),
    listing("suburban","Suburban","Clothing store",65000,1670,"Canal Street","",nil,nil,nil,nil,false,false),
    listing("urban_legendz","Urban Legendz","Clothing store",70000,1790,"Palm District","",nil,nil,nil,nil,false,false),
    listing("stock_305","Stock 305","Clothing store",75000,1910,"Sundown 305","Stockyard","L1488",-343.3,1770.6,22,false,true),
    listing("aline_s_thrift","Aline's Thrift","Thrift store",80000,2030,"Second Tide","La Perle","L703",-1012.5,1421.7,22,false,true),
    listing("slinger","Slinger","Clothing store",85000,2150,"Alta Avenue","Tequesta","L3324",-886.6,-1033.8,22,false,true),
    listing("quick_picks","Quick Picks","Convenience store",90000,2270,"Night Owl Mart","",nil,nil,nil,nil,false,false),
    listing("ron_stop_n_snack","Ron Stop'N'Snack","Convenience store",95000,2390,"Pit Lane Snacks","",nil,nil,nil,nil,false,false),
    listing("xero_food","Xero Food","Convenience store",100000,2510,"Coast Stop","",nil,nil,nil,nil,false,false),
    listing("delgado_sons","Delgado & Sons","Grocery",105000,2630,"Little Havana Foods","",nil,nil,nil,nil,false,false),
    listing("black_spot_tattoo","Black Spot Tattoo","Tattoo studio",110000,2750,"Tiger Lily Ink","",nil,nil,nil,nil,false,false),
    listing("electric_fang","Electric Fang","Tattoo studio",115000,2870,"Anchor Point Ink","Stockyard","L1482",-378.6,1839.6,22,false,true),
    listing("inkomplete_tattoo","Inkomplete Tattoo","Tattoo studio",120000,2990,"Tidal Tattoo","",nil,nil,nil,nil,false,false),
    listing("vice_vinyl","Vice Vinyl","Record shop",125000,3110,"Stereo Beach","",nil,nil,nil,nil,false,false),
    listing("lowballers_customs","Lowballers Customs","Auto shop",130000,3230,"Bayline Garage","Balsero","L2396",-2243.9,287.8,22,false,true),
}
E.list,E.BUSINESSES,E.doors=BUSINESSES,BUSINESSES,DROPOFFS
function E.active(s,id)
    local q=BUSINESSES[id]
    return q~=nil and q.canCheck and q.site.x~=nil
end
function E.purchasable(id)
    return BUSINESSES[id]~=nil
end
-- Saved exact pickup points are optional; ignore obsolete pins far from the restored map.
function E.pickupPin(s,id)
    local c=BUSINESSES[id]
    local p=s.pins and s.pins[id]
    if not c or not E.active(s,id) or not E.validPos(p) then return nil end
    if (p.x-c.site.x)^2+(p.y-c.site.y)^2>c.site.radius^2 then return nil end
    return p
end
function E.pickupDistance(s,id,pos)
    if not E.active(s,id) or not E.validPos(pos) then return nil end
    local cfg=BUSINESSES[id]
    local exact=E.pickupPin(s,id)
    local p=exact or cfg.site
    local d=(p.x-pos.x)^2+(p.y-pos.y)^2
    -- Exact points refine the area, but moving through a shop is allowed.
    if d<=(exact and math.max(12,cfg.pickup) or cfg.site.radius)^2
        and (not exact or math.abs(exact.z-pos.z)<=4) then return d end
    -- The public landmark is approximate; an old optional pickup must not lock you out.
    d=(cfg.site.x-pos.x)^2+(cfg.site.y-pos.y)^2
    if d<=cfg.site.radius^2 then return d end
    return nil
end
function E.validPos(p)
    local function valid(n) return type(n)=="number" and n==n and math.abs(n)<100000 end
    return p and valid(p.x) and valid(p.y) and valid(p.z) and math.abs(p.x)+math.abs(p.y)>1
end
function E.destinations(s,id,origin)
    local c=BUSINESSES[id]
    local start=origin or E.pickupPin(s,id)
    local out={}
    if not E.validPos(start) or not E.active(s,id) then return out end
    local function offer(key,pos)
        local d=DROPOFFS[key]
        if d and d.id~=c.id and E.validPos(pos) and (start.x-pos.x)^2+(start.y-pos.y)^2>=100^2 then
            table.insert(out,{id=d.id,name=d.name,type=d.type,area=d.area,x=pos.x,y=pos.y,z=pos.z,
                bonus=c.payout_base+d.payout_bonus,chance=math.min(c.ambush_chance,d.ambush_chance)})
        end
    end
    for i=1,2 do
        if s.stops and s.stops[i] then offer(i+5,s.stops[i]) end
    end
    -- Without custom addresses, include previously confirmed shops first.
    -- Stable numeric iteration makes the immutable choice reproducible at payment.
    if #out==0 then
        for other,to in ipairs(BUSINESSES) do
            local pin=E.pickupPin(s,other)
            if other~=id and to.id~=c.id and E.active(s,other) and E.validPos(pin)
                and (pin.x-start.x)^2+(pin.y-start.y)^2>=100^2 then
                table.insert(out,{id=to.id,type="store",name=to.name,area=to.site.area,
                    shop=other,x=pin.x,y=pin.y,z=pin.z,bonus=c.payout_base+250,chance=0})
            end
        end
        for _,k in ipairs(c.dropoff_pool) do
            local d=DROPOFFS[k]
            if d and d.verified then offer(k,d) end
        end
    end
    return out
end
local floor=math.floor
local function limit(n,a,b) return math.max(a,math.min(b,n)) end
local function push(t,v,n)
    table.insert(t,1,v)
    if #t>n then table.remove(t) end
end
function E.fresh()
    return {rev=0,day=0,revenue=0,costs=0,sites={},journal={},name="Vice Business",series={}}
end
function E.upgrade(s)
    s.name=s.name or "Vice Business"
    s.series=s.series or {}
    for _,x in pairs(s.sites) do
        for _,k in ipairs({"manager","wage","training","branches","license","sub","supply"}) do
            x[k]=x[k] or 0
        end
    end
    return s
end
-- Market conditions are predictable for a given closing cycle. No rerolls on refresh.
local function market(day)
    local season=math.floor(day/6)%4+1
    return ({ "Spring","Summer","Autumn","Winter" })[season],
        ({0,12,-4,8})[season],math.min(12,floor(day/8)),day%32>=28
end
-- A stock block is a fixed-cost game action tied to one current holding.
-- Calculate each discount from the opening price so rounding never compounds.
local function rivalTerms(c,x,day)
    local n=x.blocks or 0
    local start=floor(c.price*60/100)
    local function price(b) return floor(start*(100-15*b)/100) end
    return {rivalStart=start,rivalWorth=price(n),stockCost=floor(c.price*5/100),
        stockNext=price(math.min(4,n+1)),blocks=n,
        stockReady=x.sub==0 and n<4 and x.rivalDay~=day}
end
-- Eight competing groups. An existing save keeps its usual economics until
-- the player appoints at least one executive. No timers or native calls.
E.groups={}
for i,name in ipairs({"Glassline","Mesa Retail","Forge Works","Banyan Foods","Vela Auto","Bell Coast","Wren Leisure","Slate Offices"}) do
    E.groups[i]={name=name,verified=false,virtual=true,base=48000+i*i*92000}
end
local divisions={1,2,3,4,5,6,2,8,2,7,1,3,8,2,2,2,2,2,1,1,1,1,1,2,2,2,2,7,7,7,7,5}
local function marketDesk(s,k,day)
    local group=E.groups[k]
    if not group or group.virtual~=true then return 0,0 end
    local strength=0
    for id,x in pairs(s.sites) do
        if divisions[id]==k then
            strength=strength+1+x.level+x.branches+x.sub*3+(x.blocks or 0)
        end
    end
    local swing=((day*(k+3)+k*13+floor(day/6)*5)%23)-11
    local index=math.max(35,100+math.min(40,floor(day/3))+swing-strength*2)
    return floor(group.base*index/100),limit(floor((index-85)/10),0,3)
end

local function corporate(s)
    if not s.corp then s.corp={badges=0,board={0,0,0,0}} end
    return s.corp
end
local function grade(candidate,role)
    if not candidate or candidate==0 then return 0 end
    return 3+(candidate*7+role*5+math.floor(candidate/4)*role)%4
end
-- Roster assignments follow the phone directory in store order.
local function team(s)
    local roles,skip={},{}
    if s.corp then for _,id in ipairs(s.corp.board) do skip[id]=true end end
    local n=1
    for i=1,#E.list do
        local x=s.sites[i]
        if x then
            local slots=x.staff*(1+x.branches)+x.manager+2*x.sub
            while slots>0 and n<=100 do
                if not skip[n] and s.office.staff[n]<384 then roles[n]=i;slots=slots-1 end
                n=n+1
            end
        end
    end
    return roles
end
local function perks(s,id)
    local pay,bonus=0,0
    if s and s.office then
        for who,site in pairs(team(s)) do
            if site==id then
                local v=s.office.staff[who]
                local grade,raised=floor(v/64)%3,floor(v/192)%2
                pay=pay+6*grade+5*raised
                bonus=bonus+grade*2+raised
            end
        end
    end
    return pay,math.min(10,bonus)
end

function E.metrics(id,x,s)
    local c=E.list[id]
    local day=s and s.day or 0
    local _,season,inflation,slump=market(day)
    local supplier=(id==12 and 13 or 12)
    if id==1 or id==4 then supplier=9 end
    local source=s and s.sites[supplier]
    local linked=x.supply==1 and source~=nil and source.damage==0
    local competition=x.sub==1 and 0 or math.max(0,3+(day*3+id*7)%7-(x.blocks or 0))
    local board=s and s.corp and s.corp.board
    local finance,ops,people,sales=0,0,0,0
    local directors=0
    if board then
        finance,ops,people,sales=grade(board[1],1),grade(board[2],2),grade(board[3],3),grade(board[4],4)
        for i=1,4 do if board[i]>0 then directors=directors+1 end end
    end
    local sector=divisions[id]
    local pressure=0
    if directors>0 and x.sub==0 and sector then
        local _,points=marketDesk(s,sector,day)
        pressure=points
        competition=competition+points
    end
    local premium,skill=perks(s,id)
    local morale=limit(67+skill+people*2+x.wage*11+x.manager*9+x.training*4-floor(x.damage/2),10,100)
    local productivity=limit(95+ops+floor((morale-60)/3)+x.training*6+x.manager*6,60,135)
    local demand=limit(105+sales+season+x.wave+(x.rep-60)/2-competition-(slump and 24 or 0),45,150)
    local output=math.min(demand,70+15*x.staff)*productivity/100
    local units=1+x.branches
    local gross=floor(c.base*output/100*(100+18*x.level)/100*(100-x.damage)/100)
    local royalty=floor(gross*x.license*0.16)
    -- The acquired competitor has its own operating statement and shares the parent reserve.
    local subSales=floor(gross*x.sub*0.72)
    local subCost=floor(c.base*x.sub*(0.39+inflation/300))
    local revenue=gross*units+royalty+subSales
    local wages=floor(c.base*(0.095*x.staff*(1+x.wage*0.12)*units+0.07*x.manager))
    local directorPay=floor(c.base*2/100)*directors
    wages=wages+directorPay+premium
    local maintenance=floor(c.base*units*(0.035+x.level*0.01))
    local inputs=floor(c.base*units*(linked and 0.095 or 0.18)*(1+inflation/100))
    local overhead=floor(c.base*units*(0.155+x.level*0.025))+maintenance+inputs+subCost
    local savings=floor(overhead*finance/100)
    overhead=overhead-savings
    local value=floor(c.price*(80+10*x.level+floor((x.rep-60)/5)-x.damage
        +35*x.branches+10*x.license+40*x.sub)/100)
    return {sector=sector,pressure=pressure,directorPay=directorPay,savings=savings,revenue=revenue,wages=wages,overhead=overhead,net=revenue-wages-overhead,
        value=value,demand=floor(demand),repair=floor(c.price*x.damage/1000),
        upgrade=floor(c.price*(16+4*x.level)/100),morale=morale,productivity=productivity,
        competition=competition,maintenance=maintenance,inputs=inputs,supplier=supplier,linked=linked,
        subSales=subSales,subCost=subCost,royalty=royalty,people=units*x.staff+x.manager+2*x.sub}
end
local function nextMarket(s,random)
    s.day=s.day+1
    -- First update all sites, then evaluate supply links, independent of listing order.
    for id=1,#E.list do
        local x=s.sites[id]
        if x then
            x.cool=math.max(0,x.cool-1)
            x.wave=random(-8,8)
            if x.damage==0 and x.cool==0 then
                local dice=random(1,100)
                if dice<=(x.manager==1 and 4 or 8) then x.damage=35
                elseif dice<=21 then x.wave=25; x.cool=3 end
            end
            x.rep=limit(x.rep+(x.damage>0 and -2 or (x.staff==1 and -1 or x.staff-1))+x.wage,25,100)
        end
    end
end

-- A close still spans five minutes. Partition integer dollars by cumulative
-- differences so that e.g. $157 is paid as 31, 31, 32, 31, 32, never $155.
local function portion(value,phase)
    local n=math.abs(value)
    local slice=floor(n*(phase+1)/5)-floor(n*phase/5)
    return value<0 and -slice or slice
end
-- Each opted-in business runs a separate local courier service. It never
-- takes a player route, spawns entities or calls the bank.
local courierSales,courierCost=500,350
local courierProfit=courierSales-courierCost
local function courierState(x)
    if x.manager~=1 then return "Hire a manager" end
    if x.staff<2 then return "Need 2 staff per site" end
    if x.damage~=0 then return "Repair damage" end
    if x.cash>E.cap-courierProfit then return "Withdraw reserves" end
    return ""
end
local function projected(x,m,phase)
    local base=limit(x.cash+portion(m.net,phase),0,E.cap)
    local reason=courierState(x)
    if base>E.cap-courierProfit and reason=="" then reason="Withdraw reserves" end
    local ready=x.dispatchMinutes~=nil and reason==""
    local due=ready and x.dispatchMinutes==4
    return base-x.cash+(due and courierProfit or 0),ready,due,reason
end
-- Indexed separately from stores. Property prices and eligibility live here.
E.properties={
    {name="Seaside Warehouse",district="Port Gellhorn",price=95000,rent=620,owner=6},
    {name="Palm Court Apartments",district="Vice Beach",price=185000,rent=1250,owner=3},
    {name="Cypress Arcade",district="La Perle",price=260000,rent=1760,owner=4},
    {name="Bayfront Offices",district="Downtown",price=420000,rent=2950,owner=1},
    {name="Marina Suites",district="Ocean Beach",price=710000,rent=5100,owner=2},
    {name="Sunset Plaza",district="Crosstown",price=1250000,rent=9300,owner=5}
}
-- These entries have financial data only. No native locations or route IDs.
local newRentals={
    {"Harbor Lofts","Port Gellhorn",138000,940},
    {"Daybreak Court","Downtown",215000,1400},
    {"Coconut Row","Vice Beach",295000,2120},
    {"Orchid Gardens","La Perle",345000,2290},
    {"Magnolia Market","Crosstown",78000,490},
    {"Concourse Plaza","Southside",172000,1150},
    {"Vista Shops","Ocean Beach",490000,3260},
    {"Poinciana Walk","Vice Beach",910000,6500},
    {"Canal Arcade","La Perle",255000,1900},
    {"Bayline Homes","Ocean Beach",535000,3970},
    {"Alba Residences","Southside",598000,3950},
    {"Marina Court","Downtown",695000,4710},
    {"Florence Terrace","Crosstown",820000,5560},
    {"Palm Key Residences","Vice Beach",980000,7050},
    {"Pier Nine Storage","Port Gellhorn",62000,380},
    {"Gulf Freight Depot","Southside",119000,810},
    {"Beacon Works","Crosstown",320000,2140},
    {"Dawn Distribution","Port Gellhorn",450000,3100},
    {"Union Logistics","Southside",615000,4480},
    {"Solstice Tower","Downtown",1850000,13700},
    {"Reef Point","Ocean Beach",2400000,18100},
    {"Atlantic Crown","Vice Beach",3500000,25100},
    {"Meridian One","Downtown",4900000,36200},
    {"Azure Heights","Ocean Beach",7200000,54400}
}
for i,p in ipairs(newRentals) do
    E.properties[i+6]={name=p[1],district=p[2],price=p[3],rent=p[4],owner=(i-1)%6+1,verified=false,virtual=true}
end
function E.worldPoint(entry)
    if type(entry)~="table" or entry.virtual or entry.verified~=true then return nil end
    return E.validPos(entry.point) and entry.point or nil
end

E.contracts={
    {name="Retail supply",client="Tideway Supply",owner=4,minutes=10,pay=1650,need=2},
    {name="Hotel partnership",client="Marina Group",owner=2,minutes=20,pay=5200,need=4},
    {name="Office maintenance",client="Bayfront Partners",owner=1,minutes=15,pay=3500,need=3},
    {name="Regional distribution",client="Sunset Logistics",owner=5,minutes=25,pay=9500,need=6}
}
local function expansion()
    return {due=0,leased={},active={},rentTotal=0,dealTotal=0,completed=0}
end
function E.operating(s)
    return next(s.sites)~=nil or (s.extra~=nil and next(s.extra.leased)~=nil)
end
local function workforce(s)
    local n=0
    for _,x in pairs(s.sites) do
        if x.damage==0 then n=n+x.staff*(1+x.branches) end
    end
    return n
end
local function resale(p) return floor(p.price*95/100) end
local function capacity(t)
    local n=0
    for id in pairs(t.active) do n=n+E.contracts[id].need end
    return n
end
local function extraAction(s,id,op,value)
    assert(value==nil and type(id)=="number" and id%1==0,"Invalid expansion request")
    local t=s.extra or expansion()
    local delta=0
    if op=="purchase" or op=="resell" then
        local p=assert(E.properties[id],"Unknown property")
        if op=="purchase" then
            assert(t.leased[id]==nil,"Already owned")
            assert(id<=6 or (p.virtual==true and p.verified==false and E.worldPoint(p)==nil),"Unknown rental type")
            if id>6 then corporate(s) end
            t.leased[id]=0
            delta=-p.price
        else
            assert(t.leased[id]~=nil,"Property not owned")
            t.leased[id]=nil
            delta=resale(p)
        end
    elseif op=="sign" or op=="cancel" then
        local d=assert(E.contracts[id],"Unknown contract")
        if op=="sign" then
            assert(t.active[id]==nil,"Already signed")
            assert(workforce(s)>=capacity(t)+d.need,"Need more available staff")
            t.active[id]=0
        else
            assert(t.active[id]~=nil,"No active contract")
            t.active[id]=nil
        end
    else
        assert(op=="claim" and id==1 and t.due>0,"No pending income")
        delta=t.due
        t.due=0
    end
    s.extra=t
    if delta~=0 then push(s.journal,{s.day,id,op,delta},12) end
    s.rev=s.rev+1
    return delta
end

-- Trigger exactly once inside the regular minute commit. Preserve partial
-- progress on reload. Never send a background bank payment.
local function tickExtra(s)
    local t=s.extra
    if not t then return 0 end
    local before=t.due
    for i,p in ipairs(E.properties) do
        local m=t.leased[i]
        if m~=nil then
            if m<4 then t.leased[i]=m+1
            elseif t.due<=E.cap-p.rent then
                t.leased[i]=0
                t.due=t.due+p.rent
                t.rentTotal=t.rentTotal+p.rent
            end
        end
    end
    local free=workforce(s)
    for i,d in ipairs(E.contracts) do
        local m=t.active[i]
        if m~=nil and free>=d.need then
            free=free-d.need
            if m+1<d.minutes then t.active[i]=m+1
            elseif t.due<=E.cap-d.pay then
                t.active[i]=nil
                t.due=t.due+d.pay
                t.dealTotal=t.dealTotal+d.pay
                t.completed=t.completed+1
            end
        end
    end
    return t.due-before
end
local function propertyValue(t)
    local value=0
    for i in pairs(t.leased) do value=value+resale(E.properties[i]) end
    return value
end
local function expansionReport(s,r)
    local t=s.extra or expansion()
    r.estates,r.deals={},{}
    r.pending,r.rentTotal,r.dealTotal,r.completed=t.due,t.rentTotal,t.dealTotal,t.completed
    r.propertyValue=propertyValue(t)
    r.workers,r.assigned=workforce(s),capacity(t)
    local free=r.workers
    for i,p in ipairs(E.properties) do
        r.estates[i]={virtual=p.virtual or false,name=p.name,district=p.district,price=p.price,rent=p.rent,owner=p.owner,
            resale=resale(p),progress=t.leased[i] or -1}
    end
    for i,d in ipairs(E.contracts) do
        local m=t.active[i]
        local paused=""
        if m~=nil then
            if free<d.need then paused="Staff shortage"
            else
                free=free-d.need
                if m+1==d.minutes and t.due>E.cap-d.pay then paused="Collect income" end
            end
        end
        r.deals[i]={name=d.name,client=d.client,owner=d.owner,minutes=d.minutes,pay=d.pay,
            need=d.need,progress=m or -1,paused=paused}
    end
end

-- Sample once per committed minute. Achievements never trigger money transfers.
local function milestones(s,worth)
    local count,staff,subs,leases,leaders=0,0,0,0,0
    for _,x in pairs(s.sites) do
        count=count+1
        staff=staff+x.staff*(1+x.branches)+x.manager+2*x.sub
        subs=subs+x.sub
    end
    if s.extra then for _ in pairs(s.extra.leased) do leases=leases+1 end end
    if s.corp then for _,n in ipairs(s.corp.board) do if n>0 then leaders=leaders+1 end end end
    local flags={count>0,count>=5,count>=13,staff>=10,staff>=50,subs>0,leases>0,
        s.extra~=nil and s.extra.completed>0,(s.staffRuns or 0)>=5,leaders==4,worth>=1000000,worth>=10000000}
    for i,yes in ipairs(flags) do
        if yes then
            local c=corporate(s)
            local bit=2^(i-1)
            if floor(c.badges/bit)%2==0 then c.badges=c.badges+bit end
        end
    end
end
local function assets(s)
    local stores,cash=0,0
    for id,x in pairs(s.sites) do stores=stores+E.metrics(id,x,s).value; cash=cash+x.cash end
    return stores,cash,s.extra and propertyValue(s.extra) or 0,s.extra and s.extra.due or 0
end
-- First tracked close, opening value, revenue and cost baselines, three purchase counts and spend.
local function year(s)
    local a,b,c,d=assets(s)
    return {s.day,a+b+c+d,s.revenue,s.costs,0,0,0,0}
end
local function office(s)
    if not s.office then
        local o={year=year(s),mail={},staff={}}
        for i=1,100 do o.staff[i]=0 end
        s.office=o
    end
    return s.office
end
local names={"Victor Costa","Leona Boyd","Martin Moreno","Elena Hart","Malik Klein","Irene Reed","Marcus Park","Alba Rossi","Jonas Gray","Jane Wells","Evan Diaz","Nora Lin","Daniel Brooks","Amira Miles","Cole Clark","Julia Lim","Theo Chen","Isabel Green","Sam Silva","Ken Ali","Aya Wells","Owen Diaz","Mei Lin","Ravi Brooks","Erin Miles","Luca Clark","Ana Lim","Peter Chen","Grace Green","Eric Silva","Alex Ali","Cara Costa","Stuart Boyd","Elena Moreno","Alan Hart","Ida Klein","Andre Reed","Gloria Park","Martin Rossi","Tess Gray","June Silva","Darius Ali","Olive Costa","Tom Boyd","Nina Moreno","Miguel Hart","Lena Klein","Omar Reed","Ruth Park","Ethan Rossi","Ray Gray","Ava Wells","Miles Diaz","Emma Lin","Patrick Brooks","Kelly Miles","Leo Clark","Sasha Lim","Chris Chen","Hana Green","Layla Rossi","Ben Gray","Kim Wells","Dev Diaz","Martha Lin","Cyrus Brooks","Ivy Miles","Paul Clark","Rina Lim","Jin Chen","Matt Green","Yuna Silva","Louise Ali","Grant Costa","Sofia Boyd","Holly Moreno","Liam Hart","Luis Klein","Ruby Reed","Diego Park","Arjun Chen","Lara Green","Will Silva","Amy Ali","Aaron Costa","Simone Boyd","Noel Moreno","Jeanne Hart","Isaac Klein","Leah Reed","Mia Park","Ron Rossi","Ann Gray","Felix Wells","Elise Diaz","Louis Lin","Priya Brooks","Joel Miles","Maya Clark","Quinn Lim"}
local messages={
    "Boss, can we talk about a raise? I've been putting in the hours.",
    "Hey boss, our manager keeps changing our shifts. Could you replace them?",
    "Someone just threatened to sabotage the shop. Can you check on us?",
    "I can't stay on this pay. I'm handing in my notice.",
    "We're stretched thin. Can we get more training or another pair of hands?"
}
function E.text(m)
    return names[m[2]],E.list[m[3]].name.." - "..messages[m[4]]
end
local function closeOffice(s)
    local o=s.office
    local roles=team(s)
    for i=1,100 do
        local v=o.staff[i]
        if v>=384 then o.staff[i]=v-384
        elseif roles[i] and v%64<63 then o.staff[i]=v+1 end
    end
    local y=o.year
    local age=s.day-y[1]
    if age%3==0 then
        local prior=o.mail[1]
        local function send(who,site,kind)
            local m={s.day,who,site,kind}
            push(o.mail,m,5)
            s.newMessage=m
        end
        if prior and prior[4]==1 and prior[1]==s.day-3 and roles[prior[2]]==prior[3] and o.staff[prior[2]]<192
            and E.metrics(prior[3],s.sites[prior[3]],s).morale<65 then
            o.staff[prior[2]]=o.staff[prior[2]]+384*8
            send(prior[2],prior[3],4)
        else
            local kind=1+(age/3-1)%3
            for pass=1,2 do
                for n=1,100 do
                    local who=(n-1+floor(s.day/9))%100+1
                    local site=roles[who]
                    if site and (kind==5 or kind==3 or (kind==1 and o.staff[who]<192)
                       or (kind==2 and s.sites[site].manager==1)) then
                        send(who,site,kind)
                        break
                    end
                end
                if s.newMessage then break end
                kind=5
            end
        end
    end
    if age==24 then
        o.last={y[1],y[2],s.revenue-y[3],s.costs-y[4],y[5],y[6],y[7],y[8],assets(s)}
        o.year=year(s)
    end
end

function E.minute(s,random)
    s.newMessage=nil
    office(s)
    local a=s.accrual or {minutes=0,sales=0,cost=0,flow=0}
    local worth=0
    for id=1,#E.list do
        local x=s.sites[id]
        if x then
            local m=E.metrics(id,x,s)
            local sales=portion(m.revenue,a.minutes)
            local cost=sales-portion(m.net,a.minutes)
            local flow,ready,due=projected(x,m,a.minutes)
            if due then
                sales,cost=sales+courierSales,cost+courierCost
                x.dispatchMinutes=0
                s.staffRuns=(s.staffRuns or 0)+1
            elseif ready then
                x.dispatchMinutes=x.dispatchMinutes+1
            end
            x.cash=x.cash+flow
            s.revenue=s.revenue+sales
            s.costs=s.costs+cost
            a.sales,a.cost,a.flow=a.sales+sales,a.cost+cost,a.flow+flow
            worth=worth+x.cash+m.value
            if a.minutes==4 then push(x.graph,m.value,7) end
        end
    end
    if s.extra then
        local income=tickExtra(s)
        a.sales,a.flow=a.sales+income,a.flow+income
        s.revenue=s.revenue+income
        worth=worth+propertyValue(s.extra)+s.extra.due
    end
    milestones(s,worth)
    a.minutes=a.minutes+1
    if a.minutes==5 then
        push(s.series,{a.sales,a.cost,a.flow,worth},8)
        s.accrual=nil
        nextMarket(s,random)
        closeOffice(s)
    else
        s.accrual=a
    end
    s.rev=s.rev+1
end
-- Batch helper used by deterministic accounting tests, never for offline pay.
function E.advance(s,random)
    for i=1,5 do E.minute(s,random) end
end
function E.plan(s,id,op,amount,recovery)
    if op=="rename" then
        assert(id==0 and type(amount)=="string" and #amount<=22 and amount:match("^[A-Za-z0-9][A-Za-z0-9 %-]*$")
            and not amount:match(" $"),"Use 1-22 letters, numbers, spaces or hyphens")
        assert(amount~=s.name,"Name unchanged")
        s.name=amount
        s.rev=s.rev+1
        return 0
    end
    local c=assert(E.list[id],"Unknown listing")
    local x=s.sites[id]
    local m=x and E.metrics(id,x,s)
    local delta=0
    if op=="buy" then
        assert(E.purchasable(id),"Unknown business")
        local count=0
        for _ in pairs(s.sites) do count=count+1 end
        assert(count<13,"Portfolio full")
        assert(not x,"Already owned")
        delta=-c.price
        x={staff=2,level=0,rep=60,damage=0,cash=0,cool=4,wave=0,graph={}}
        s.sites[id]=x
        E.upgrade(s)
        x.graph[1]=E.metrics(id,x,s).value
    else
        assert(x,"No longer owned")
        if op=="sell" then
            delta=m.value+x.cash
            s.sites[id]=nil
        elseif op=="deposit" then
            assert(type(amount)=="number" and
                (amount==100 or amount==500 or amount==1000 or amount==5000 or amount==10000),
                "Choose a listed deposit amount")
            assert(x.cash+amount<=E.cap,"Reserve limit")
            x.cash=x.cash+amount
            delta=-amount
        elseif op=="collect" then
            assert(x.cash>0,"No reserves to collect")
            delta=amount or x.cash
            assert((amount==nil or type(amount)=="number") and delta%1==0 and delta>0 and delta<=x.cash,"Invalid withdrawal")
            x.cash=x.cash-delta
        elseif op=="repair" then
            assert(x.damage>0,"No repairs due")
            delta=-m.repair
            x.damage,x.cool=0,5
        elseif op=="upgrade" then
            assert(x.level<3,"Maximum level")
            delta=-m.upgrade
            x.level=x.level+1
        elseif op=="dispatch" then
            if x.dispatchMinutes~=nil then
                x.dispatchMinutes=nil
            else
                local reason=courierState(x)
                assert(reason=="",reason)
                x.dispatchMinutes=0
                s.staffRuns=s.staffRuns or 0
            end
        elseif op=="hire" then
            assert(x.staff<4,"Team full")
            x.staff=x.staff+1
        elseif op=="reduce" then
            assert(x.staff>1,"One employee required")
            x.staff=x.staff-1
        elseif op=="manager" then x.manager=1-x.manager
        elseif op=="raise" or op=="lower" then
            local wage=x.wage+(op=="raise" and 1 or -1)
            assert(wage>=-1 and wage<=2,"Pay band limit")
            x.wage=wage
        elseif op=="train" then
            assert(x.training<3,"Fully trained")
            x.training=x.training+1
            delta=-floor(c.price*0.03)
        elseif op=="branch" then
            assert(x.branches<2,"Branch limit")
            x.branches=x.branches+1
            delta=-floor(c.price*0.5)
        elseif op=="franchise" then
            assert(x.license==0,"Already franchised")
            x.license=1
            delta=-floor(c.price*0.2)
        elseif op=="stock" or op=="acquire" then
            assert(amount==nil,"Use the listed rival price")
            assert(x.sub==0,"Rival already acquired")
            local t=rivalTerms(c,x,s.day)
            if op=="stock" then
                assert(t.blocks<4,"Maximum stock purchased")
                assert(t.stockReady,"Wait for the next cycle")
                x.blocks,x.rivalDay=t.blocks+1,s.day
                s.rivalry=true
                delta=-t.stockCost
            else
                x.sub=1
                delta=-t.rivalWorth
            end
        elseif op=="supply" then
            assert(x.supply==1 or s.sites[m.supplier],"Buy the supplier first")
            x.supply=1-x.supply
        else error("Unknown operation") end
        if op~="sell" then x.graph[1]=E.metrics(id,x,s).value end
    end
    assert(math.abs(delta)<=E.cap,"Withdraw some reserves first")
    if delta~=0 then push(s.journal,{s.day,id,op,delta},12) end
    s.rev=s.rev+1
    return delta
end
local function apply(s,id,action,value,recovery)
    if action=="appoint" then
        assert(type(id)=="number" and id%1==0 and id>=1 and id<=4,"Unknown position")
        assert(type(value)=="number" and value%1==0 and value>=0 and value<=100,"Unknown director")
        local directors=s.corp and s.corp.board or {0,0,0,0}
        assert(directors[id]~=value,"No change")
        if value>0 then
            assert(not s.office or s.office.staff[value]<384,"Employee left")
            assert(next(s.sites),"Buy a business before appointing directors")
            for _,n in ipairs(directors) do assert(n~=value,"Already on the board") end
        end
        corporate(s).board[id]=value
        s.rev=s.rev+1
        return 0
    end
    if action=="purchase" or action=="resell" or action=="sign" or action=="cancel" or action=="claim" then
        return extraAction(s,id,action,value)
    end
    if action~="withdrawAll" then return E.plan(s,id,action,value,recovery) end
    assert(id==0 and value==nil,"Invalid batch")
    local first,total=nil,0
    for i=1,#E.list do
        local x=s.sites[i]
        if x and x.cash>0 then
            first=first or i
            total=total+x.cash
        end
    end
    assert(total>0 and total<=E.cap,"Withdraw from one business at a time")
    for i=1,#E.list do
        if s.sites[i] and s.sites[i].cash>0 then
            if recovery then E.plan(s,i,"collect") else s.sites[i].cash=0 end
        end
    end
    if not recovery then
        push(s.journal,{s.day,first,"withdrawAll",total},12)
        s.rev=s.rev+1
    end
    return total
end
function E.transfer(s,id,action,value,recovery)
    if action=="merit" or action=="promote" then
        local o=office(s)
        assert(s.sites[id] and team(s)[value]==id,"Employee moved")
        local v=o.staff[value]
        if action=="merit" then
            assert(v<192,"Already raised")
            o.staff[value]=v+192
        else
            local tier=floor(v/64)%3
            assert(tier<2 and v%64>=4*(tier+1),"More experience required")
            o.staff[value]=v+64
        end
        s.rev=s.rev+1
        return 0
    end
    local field=({buy=5,acquire=6,purchase=7})[action]
    local y
    if not recovery and (field or action=="sell" or action=="resell") then y=office(s).year end
    local delta=apply(s,id,action,value,recovery)
    if y and field then
        y[field]=y[field]+1
        y[8]=y[8]-delta
    end
    return delta
end
function E.settle(s,job)
    local id=job.id
    local site=s.sites[id]
    assert(site and E.active(s,id) and job.number==(s.runs or 0)+1,"Expired delivery")
    local stops=E.destinations(s,id,job.origin)
    assert(#stops>0,"Delivery address missing")
    local dest=stops[(job.number-1)%#stops+1]
    assert(dest.id==job.door.id and dest.bonus==job.bonus and dest.x==job.door.x and
        dest.y==job.door.y and dest.z==job.door.z,"Delivery changed")
    assert(site.cash<=E.cap-job.bonus,"Reserve full. Withdraw first.")
    site.cash=site.cash+job.bonus
    s.runs,s.earned=job.number,(s.earned or 0)+job.bonus
    push(s.journal,{s.day,id,"delivery",job.bonus},12)
    s.rev=s.rev+1
end
function E.report(s)
    local season,boost,inflation,slump=market(s.day)
    local result={day=s.day,rev=s.rev,revenue=s.revenue,costs=s.costs,items={},history=s.journal,
        company=s.name,series={},season=season,boost=boost,inflation=inflation,slump=slump}
    expansionReport(s,result)
    if s.office then
        result.careers=s.office.staff
        result.year=s.office.year
        result.lastYear=s.office.last
        result.mail={}
        for i,m in ipairs(s.office.mail) do
            result.mail[i]={cycle=m[1],who=m[2],site=m[3],kind=m[4],body=messages[m[4]]}
        end
    end
    result.groups={}
    for i,group in ipairs(E.groups) do
        local value,pressure=marketDesk(s,i,s.day)
        local before=marketDesk(s,i,math.max(0,s.day-1))
        result.groups[i]={name=group.name,value=value,change=value-before,pressure=pressure}
    end
    result.board=s.corp and s.corp.board or {0,0,0,0}
    result.badges=s.corp and s.corp.badges or 0
    result.staffRuns=s.staffRuns or 0
    result.deliveryRuns,result.deliveryEarned=s.runs or 0,s.earned or 0
    result.courierSales,result.courierCost=courierSales,courierCost
    result.openSales=s.accrual and s.accrual.sales or 0
    result.openCost=s.accrual and s.accrual.cost or 0
    result.minute=s.accrual and s.accrual.minutes or 0
    result.flow=s.accrual and s.accrual.flow or 0
    for i,v in ipairs(s.series) do
        result.series[i]={sales=v[1],cost=v[2],flow=v[3],worth=v[4]}
    end
    for id,c in ipairs(E.list) do
        local x=s.sites[id]
        local row={division=divisions[id],name=c.name,kind=c.kind,price=c.price,base=c.base,rival=c.rival}
        if x then
            local info=E.metrics(id,x,s)
            for k,v in pairs(rivalTerms(c,x,s.day)) do info[k]=v end
            if x.sub==0 then
                local combined={}
                for k,v in pairs(x) do combined[k]=v end
                combined.sub=1
                info.takeoverNet=E.metrics(id,combined,s).net-info.net
            end
            local flow,ready,due,reason=projected(x,info,result.minute)
            info.nextNet,info.dispatchStatus,info.dispatchDue=flow,reason,due
            for k,v in pairs(x) do info[k]=v end
            row.info=info
        end
        result.items[id]=row
    end
    return result
end
return E
