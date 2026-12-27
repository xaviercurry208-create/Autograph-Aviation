-- AUTOGRAPH AVIATION   |   VISE 1.1   |   Story mode   |   v1.0
-- All four locations come from in-game surveys. Stand markers are at
-- boarding doors, not vehicle origins. Headings are in radians.
local DESK = {x=-2694.347, y=-71.113, z=4.427}
local PICKUP = {x=-2676.412, y=-95.989, z=4.274}
local STANDS = {
    {x=-2679.472, y=-104.240, z=4.270, label="A1"},
    {x=-2652.200, y=-106.434, z=4.261, label="A2"}
}
local TYPES = {
    {id="shamal", name="Shamal", hire=12500, price=1250000},
    {id="nimbus", name="Nimbus", hire=25000, price=1950000}
}
local WINDOW, HOLD, CASH = 180, 1.0, 0x96F2DE61
local actors = {[0x072B3FF4]="Jason",[0xD058819F]="Lucia"}
local UI = require("ui_kit")
local Prompt = require("prompt_helpers")
local Nav = require("world_nav")
local I,D,N = UI.input, UI.draw, vise.native.call
local map = Nav.BlipTracker.new()
local page = {active=false,blur=false}
local current,prompt,service,job,deskBlip
local clock,poll,renew,verify,monitor,closeUntil,mapCheck = 0,0,0,0,0,0,0
local function log(s) vise.log("[Autograph] "..tostring(s)) end
local function tell(s)
    log(s)
    pcall(UI.notify,s,{title="Autograph Aviation",seconds=5})
end
local function call(name,sig,...)
    local ok,a,b,c = pcall(N,name,sig,...)
    if ok then return a,b,c end
    return nil
end
local function valid(h)
    return type(h)=="string" and #h==16 and vise.native.handle_valid(h)
end
local function pos(h)
    local x,y,z=call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
    if type(x)=="number" and type(y)=="number" and type(z)=="number" then
        return {x=x,y=y,z=z}
    end
end
local function dist(a,b)
    if not a or not b then return math.huge end
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)
end
local function money(n)
    if type(n)~="number" or n<0 then return "Unavailable" end
    local s=string.format("%.0f",n)
    return "$"..(s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
local function hashKey(s)
    return tostring(s):lower():gsub("^0x",""):gsub("^0+","")
end
local function modelOf(h)
    local m=call("ENTITY::GET_ENTITY_MODEL","h->u64",h)
    if not m then return end
    for _,t in ipairs(TYPES) do
        if hashKey(m)==hashKey(t.hash) then return t end
    end
end
local function flyable(t)
    return t and call("STREAMING::IS_MODEL_VALID","u64->b",t.hash)==true
        and call("STREAMING::IS_MODEL_A_VEHICLE","u64->b",t.hash)==true
        and call("VEHICLE::IS_THIS_MODEL_A_PLANE","u64->b",t.hash)==true
end
local function context()
    local ped=call("PLAYER::PLAYER_PED_ID","->h")
    if not valid(ped) or call("ENTITY::IS_ENTITY_DEAD","h->b",ped)~=false
        or call("CAMERA::IS_SCREEN_FADED_OUT","->b")
        or call("ANIMSCENE::_IS_CUTSCENE_PLAYING","->b") then return end
    local actor=actors[call("PLAYER::_GET_PLAYER_CHARACTER_HASH","i32->u32",0)]
    local p=pos(ped)
    if not actor or not p then return end
    p.actor,p.ped=actor,ped
    p.inVehicle=call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,true,false,false)
    p.near=dist(p,DESK)<=2.65 and math.abs(p.z-DESK.z)<=1.4
    p.ready=p.near and p.inVehicle==false and not call("PED::IS_PED_RAGDOLL","h->b",ped)
        and not call("PED::IS_PED_SWIMMING","h->b",ped)
        and not call("PED::IS_PED_CLIMBING","h->b",ped)
        and not call("WEAPON::IS_PED_ARMED","h,i32->b",ped,7)
    return p
end
local function same(c,f)
    return c and c.actor==f.actor and c.ped==f.ped
end
local function matches(f)
    return f and valid(f.h) and call("ENTITY::DOES_ENTITY_EXIST","h->b",f.h)==true
        and call("ENTITY::IS_ENTITY_A_VEHICLE","h->b",f.h)==true and modelOf(f.h)==f.t
end
local function idle(h)
    local v=call("ENTITY::GET_ENTITY_SPEED","h->f32",h)
    local driver=call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",h,-1)
    return type(v)=="number" and v>=0 and v<0.65
        and call("ENTITY::IS_ENTITY_IN_AIR","h->b",h)==false
        and type(driver)=="string" and not valid(driver)
        and call("VEHICLE::GET_VEHICLE_NUMBER_OF_PASSENGERS","h->i32",h)==0
end
local function operational(h)
    return call("ENTITY::IS_ENTITY_DEAD","h->b",h)==false
        and call("VEHICLE::IS_VEHICLE_DRIVEABLE","h,b,b->b",h,false,false)==true
end
local function route(p,what)
    if not p then return end
    if pcall(N,"HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",p.x,p.y,p.z,0) then
        tell("Route set  /  "..what)
    else tell("Waypoint unavailable") end
end
local function removeBlip(id)
    if id then pcall(map.remove_blip,map,id) end
end
local function mark(f)
    if f.blip then return end
    f.blip=map:add_entity_blip(f.h,{color=Nav.COLORS.YELLOW,scale=0.95})
    f.markUntil=clock+45
end

-- Each protagonist has a separate hangar. Use one checked write per
-- transition. A pending receipt blocks repeat payment after interruption.
local function read(key)
    local ok,v=pcall(vise.storage.get,key)
    if ok then return v,true end
    return nil,false
end
local function write(key,v)
    local ok,done=pcall(vise.storage.set,key,v)
    local got,seen=read(key)
    return ok and done~=false and seen and got==v
end
local function titleKey(who,t) return "owned."..who.."."..t.id end
local function owned(who,t)
    local v,ok=read(titleKey(who,t))
    if ok and (v==nil or v==true or v==false) then return v==true end
    return nil
end
local function balance(method)
    local b
    if method==1 then b=call("VISE::_GET_BANK_BALANCE","u32->i64",0)
    else b=call("VISE::_ADD_CASH","u32,i64->i64",CASH,0) end
    if type(b)=="number" and b>=0 then return b end
end
local function refund(method,n)
    if method==1 then return call("VISE::_BANK_CREDIT","i64->i64",n)==n end
    local b=balance(2)
    return b~=nil and call("VISE::_ADD_CASH","u32,i64->i64",CASH,n)==b+n
end
local function paymentKey(f)
    if f.rental then return "rental."..f.actor end
    return titleKey(f.actor,f.t)
end
local function funds(f)
    local v,ok=read(paymentKey(f))
    if not ok then return nil,"Storage unavailable" end
    if not f.rental and v==true then return nil,"Already in your hangar" end
    if v~=nil and v~=false and not (f.rental and v==true) then
        return nil,"Check pending payment in the log"
    end
    local b=balance(f.method)
    if not b then return nil,"Payment unavailable" end
    if b<f.cost then return nil,"Insufficient funds" end
    return b
end
local function charge(f)
    local before,why=funds(f)
    if not before then return false,why end
    local key=paymentKey(f)
    local pending=table.concat({"pending",f.t.id,f.method,f.cost,before},"/")
    if not write(key,pending) then return false,"Cannot save receipt" end
    local amount
    if f.method==1 then amount=call("VISE::_BANK_DEBIT","i64->i64",f.cost)
    else
        local after=call("VISE::_ADD_CASH","u32,i64->i64",CASH,-f.cost)
        if type(after)=="number" and after>=0 then amount=before-after end
    end
    if type(amount)~="number" or amount<0 then
        local after=balance(f.method)
        if after==before then amount=0
        elseif after==before-f.cost then amount=f.cost end
    end
    if amount==0 then write(key,false) return false,"Payment declined" end
    if amount==f.cost then
        local saved=write(key,true)
        local v,ok=read(key)
        if saved or (ok and v==true) then
            log(key.." / "..f.t.id.." / "..money(f.cost))
            return true
        end
        if not ok or v~=pending then
            log("Uncertain receipt / "..key.." / "..pending)
            return false,"Check receipt before retrying"
        end
    end
    if type(amount)=="number" and amount>0 and amount<=f.cost and refund(f.method,amount) then
        write(key,false)
        return false,"Payment returned"
    end
    log("Check balance / "..key.." / "..pending.." / debit "..tostring(amount))
    return false,"Check balance and receipt"
end

-- Rentals use live aircraft only. The model, livery, position and registration
-- are left as the game supplied them. Never spawn, move or delete a rental.
local ZERO=string.rep("\0",16)
local function dockJet(site,h)
    if not valid(h) or (service and service.h==h) or (job and job.h==h) then return end
    local p=pos(h)
    if dist(p,site)>12.5 or math.abs(p.z-site.z)>4 then return end
    local t=modelOf(h)
    if not t or not flyable(t) then return end
    return {h=h,t=t,site=site,range=dist(site,p),rental=true}
end
local function scan(site)
    local h=call("VISE::_POOL_FIND_NEAREST","i32,f32,f32,f32,f32,h->h",
        1,site.x,site.y,site.z,12.5,ZERO)
    local best=dockJet(site,h)
    -- A baggage cart can be closer to the boarding door than the jet's origin.
    if not best and valid(h) then
        local n=call("VISE::_POOL_SNAPSHOT","i32->i32",1)
        if type(n)=="number" then
            for i=0,math.min(n,512)-1 do
                local v=call("VISE::_POOL_SNAPSHOT_AT","i32,i32->h",1,i)
                local f=dockJet(site,v)
                if f and (not best or f.range<best.range) then best=f end
            end
        end
    end
    return best
end
local function rentalCheck(f)
    if not matches(f) or dist(pos(f.h),f.site)>12.5 then return "Stand empty" end
    if call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",f.h)~=false then return "Reserved" end
    if not idle(f.h) then return "In use" end
    if not operational(f.h) then return "Out of service" end
end
local function setLock(h,state)
    return pcall(N,"VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",h,state)
end
-- Flight history is isolated from title and payment keys. Never retry a payment
-- if an optional log entry cannot be written.
local Trips={}
do
    local function key(actor) return "flights.v1."..actor end
    function Trips.history(actor)
        local data=read(key(actor))
        return type(data)=="string" and string.sub(data,1,1320) or ""
    end
    local function record(f,action,amount)
        local h=call("CLOCK::GET_CLOCK_HOURS","->i32")
        local m=call("CLOCK::GET_CLOCK_MINUTES","->i32")
        local stamp=h and m and string.format("%02d:%02d",h,m) or "--:--"
        local row=table.concat({stamp,action,f.t.id,f.site and f.site.label or "-",f.minutes or 0,
            f.guests or 0,amount or 0, f.method or 1, f.start and math.max(0,math.floor(clock-f.start)) or 0},",")
        local lines={row}
        for old in string.gmatch(Trips.history(f.actor),"[^;]+") do
            if #lines>=24 or #old>52 then break end
            table.insert(lines,old)
        end
        return write(key(f.actor),table.concat(lines,";"))
    end
    function Trips.add(f,action,amount)
        local ok,saved=pcall(record,f,action,amount)
        if not ok or not saved then log("Flight log unavailable / "..action) end
    end
    function Trips.schedule(f,minutes,guests)
        f.minutes,f.guests=minutes,guests
        f.due=f.start and minutes>0 and f.start+minutes*60 or nil
        f.warned,f.overdue=nil,nil
    end
    function Trips.canBook(c)
        return c and dist(c,DESK)<125 and math.abs(c.z-DESK.z)<6 and c.inVehicle==false
            and call("WEAPON::IS_PED_ARMED","h,i32->b",c.ped,7)==false
            and call("PED::IS_PED_RAGDOLL","h->b",c.ped)==false
            and call("PED::IS_PED_SWIMMING","h->b",c.ped)==false
            and call("PED::IS_PED_CLIMBING","h->b",c.ped)==false
    end
    function Trips.inPhone()
        local ph=vise.gameui and vise.gameui.phone
        if not ph or not ph.is_open then return false end
        local ok,v=pcall(ph.is_open)
        return ok and v==true
    end
end

local function endService(msg,event)
    local f=service
    service=nil
    if not f then return end
    Trips.add(f,event or (f.storing and "stored" or "closed"))
    removeBlip(f.blip)
    if f.rental and f.lock and matches(f) and idle(f.h)
        and call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",f.h)==false then
        setLock(f.h,f.lock)
    end
    if msg then tell(msg) end
end
local function reserve(f)
    local reason=rentalCheck(f)
    if reason then return false,reason end
    local before,why=funds(f)
    if not before then return false,why end
    local old=call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",f.h)
    if type(old)~="number" or old<0 or old>20 then return false,"Access unavailable" end
    if not setLock(f.h,1) then return false,"Unable to unlock jet" end
    local now=call("VEHICLE::GET_VEHICLE_DOOR_LOCK_STATUS","h->i32",f.h)
    if now~=0 and now~=1 then setLock(f.h,old) return false,"Jet is still locked" end
    pcall(N,"VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",f.h,false)
    f.lock,f.expires,f.booked=old,clock+WINDOW,true
    service=f
    Trips.add(f,"reserved")
    mark(f)
    tell(f.site.label.."  /  Boarding doors unlocked. Take the pilot seat within 3 min.")
    return true
end
local function boarding(f,c)
    if not same(c,f) or clock>=f.expires then
        endService("Reservation released. No charge.","released")
        return
    end
    if not c.inVehicle then return end
    if call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",c.ped,false)~=f.h
        or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",f.h,-1)~=c.ped then return end
    if dist(pos(f.h),f.site)>17 or not operational(f.h) then
        endService("Board at your assigned stand. No charge.")
        return
    end
    f.booked=false
    local ok,why=charge(f)
    if not ok then endService(why) return end
    f.paid=true
    f.start=clock
    Trips.schedule(f,f.minutes or 0,f.guests or 0)
    Trips.add(f,"rented",f.cost)
    tell(f.t.name.." rental  /  "..money(f.cost).." paid. Return to Autograph.")
end

-- Only owned aircraft are created by this mod. Check multiple points across
-- the footprint, then the local vehicle, pedestrian and prop pools.
local function count(kind,p,r)
    return call("VISE::_POOL_COUNT_IN_RADIUS","i32,f32,f32,f32,f32->i32",kind,p.x,p.y,p.z,r)
end
local function ground(x,y)
    local z,exact=Nav.resolve_ground_z(x,y,PICKUP.z,PICKUP.z,{
        probe_offsets={10,3},fallback_heights={},use_approx_fallback=false})
    if exact and math.abs(z-PICKUP.z)<1.7 then return z end
end
local function clearSpace(p,selfCount)
    return count(1,p,22)==selfCount and count(0,p,13)==0 and count(2,p,8)==0
end
local function parking()
    -- The direct pickup point is close to A1. Try open pavement farther
    -- out on the same apron when company traffic occupies the first pad.
    for index,delta in ipairs({{0,0},{0,-33},{30,-34},{-29,-29}}) do
        local p={x=PICKUP.x+delta[1],y=PICKUP.y+delta[2],z=PICKUP.z}
        if clearSpace(p,0) then
            local z=ground(p.x,p.y)
            if z then
                local level=true
                for _,v in ipairs({{-10,0},{10,0},{0,-11},{0,11},{-7,-6},{7,-6},{7,6},{-7,6}}) do
                    local h=ground(p.x+v[1],p.y+v[2])
                    if not h or math.abs(h-z)>0.65 then level=false break end
                end
                if level then
                    p.z,p.label=z,"P"..index
                    return p
                end
            end
        end
    end
end
local function releaseRequest(j)
    if j.id then
        pcall(N,"VISE::_CREATE_RELEASE","u32->",j.id)
        j.id=nil
    end
end
local function handleBuf(h)
    local b=buffer.create(16)
    buffer.writestring(b,0,h,16)
    return b
end
local function relinquish(f)
    if f.created and matches(f) then
        pcall(N,"ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED","buf->",handleBuf(f.h))
    end
end
local function removeOwned(f)
    -- Never delete a nearby look-alike, passengers or an airborne aircraft.
    if not f.created or f.rental or not matches(f) or not idle(f.h) then return false end
    local p=pos(f.h)
    if dist(p,PICKUP)>95 or count(0,p,10)~=0 then return false end
    pcall(N,"ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",f.h,true,true)
    return pcall(N,"ENTITY::DELETE_ENTITY","buf->",handleBuf(f.h))
end
local function dispatch(f)
    if not flyable(f.t) then return false,"Aircraft not available" end
    if f.buy then
        local before,why=funds(f)
        if not before then return false,why end
    elseif not owned(f.actor,f.t) then return false,"No title found" end
    local p=parking()
    if not p then return false,"Apron blocked. Try again later." end
    local heading=Nav.heading_between(DESK.x,DESK.y,PICKUP.x,PICKUP.y)
    local id=call("VISE::_CREATE_VEHICLE_TRACKED","u64,v3,f32->u32",f.t.hash,p.x,p.y,p.z+1.65,heading)
    if type(id)~="number" or id<=0 then return false,"Dispatch unavailable" end
    f.id,f.site,f.started=id,p,clock
    job=f
    log("Dispatch "..p.label.." / "..f.t.id.." / "..id)
    return true
end
local function cancelJob(why)
    local j=job
    if not j then return end
    releaseRequest(j)
    job=nil
    if j.created and not removeOwned(j) then relinquish(j) end
    tell(why)
end
local function finishDelivery(j)
    if j.buy then
        local ok,why=charge(j)
        if not ok then cancelJob(why) return end
    elseif not owned(j.actor,j.t) then cancelJob("Check hangar title") return end
    job,service=nil,j
    Trips.add(j,j.buy and "bought" or "pickup",j.buy and j.cost or 0)
    mark(j)
    tell(j.t.name..(j.buy and " purchased" or " retrieved").."  /  Ready at "..j.site.label)
end
local function processJob(c)
    local j=job
    if not same(c,j) or not (c.ready or (j.mobile and Trips.canBook(c))) then j.cancelled=true end
    if j.id then
        local state,h=call("VISE::_CREATE_RESULT","u32->i32,h",j.id)
        if state==1 and clock-j.started<20 then return end
        releaseRequest(j)
        if state~=2 or not valid(h) then cancelJob("Dispatch failed. No charge.") return end
        j.h=h
        if not matches(j) or dist(pos(h),j.site)>7 then
            cancelJob("Aircraft mismatch. No charge.") return
        end
        j.created=true
        pcall(N,"ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,true)
        pcall(N,"VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY","h,b,i32,b->b",h,true,0,true)
        setLock(h,1)
        pcall(N,"VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED","h,b->",h,false)
        pcall(N,"VEHICLE::_SET_MIN_PETROL_LEVEL_FRACTION","h,f32->",h,1)
        j.settle=clock
        return
    end
    if clock-j.settle<0.6 then return end
    if j.cancelled then cancelJob("Dispatch cancelled. No charge.") return end
    if not matches(j) or dist(pos(j.h),j.site)>6 or not clearSpace(j.site,1) then
        cancelJob("Stand obstructed. No charge.") return
    end
    if not idle(j.h) or not operational(j.h) then
        if clock-j.settle>=5 then cancelJob("Jet not ready. No charge.") end
        return
    end
    finishDelivery(j)
end

local function returnService(f)
    if f~=service or not same(current,f) then return false,"Switch to the customer" end
    if not matches(f) then return false,"Checking aircraft status" end
    if not idle(f.h) then return false,"Park and empty the aircraft" end
    if f.booked then endService("Reservation cancelled. No charge.","cancelled") return true end
    local p=pos(f.h)
    if dist(p,PICKUP)>95 or math.abs(p.z-PICKUP.z)>6 then
        return false,"Park at Autograph first"
    end
    if f.rental then
        endService("Rental returned. Thank you for flying Autograph.","returned")
    else
        if not owned(f.actor,f.t) then return false,"Check your title" end
        if not removeOwned(f) then return false,"Clear the area around the jet" end
        f.storing=clock
    end
    return true
end
local function watchAircraft(c)
    local f=service
    if not f then return end
    if f.storing then
        if call("ENTITY::DOES_ENTITY_EXIST","h->b",f.h)==false then
            endService(f.t.name.." stored at Autograph")
        elseif clock-f.storing>3 then
            f.storing=nil
            tell("Storage not confirmed. Check your aircraft.")
        end
        return
    end
    if not matches(f) or call("ENTITY::IS_ENTITY_DEAD","h->b",f.h)==true then
        f.missing=f.missing or clock
        if clock-f.missing>1 then
            if f.created then relinquish(f) end
            endService(f.rental and "Company jet unavailable. Reservation closed."
                or "Aircraft returned to your hangar")
        end
        return
    end
    f.missing=nil
    f.distance=dist(c,pos(f.h))
    if f.booked then boarding(f,c) end
    if service and c and f.actor~=c.actor and idle(f.h) then
        if f.created then relinquish(f) end
        endService()
    end
end

local function permit(c)
    -- Titles, including their built-in hangar, persist while the jet is stored.
    -- A pending receipt or an old rental payment is never an access pass.
    for _,model in ipairs(TYPES) do
        if owned(c.actor,model)==true then return true,true,"owner" end
    end
    local f=service
    if f and f.rental and same(c,f) and not f.missing and matches(f) and operational(f.h) then
        if f.booked then
            -- The desk reserves the jet before charging at the pilot seat.
            if clock<f.expires then return true,false,"boarding" end
        elseif f.paid then return true,true,"renter" end
    end
    return false,false,"visitor"
end

-- Autograph airside access. These are fixed map IDs, not aircraft doors.
-- The street entrance and the separate perimeter foot gate stay under game control.
local Access = {}
do
    local ok,Door=pcall(require,"door_helpers")
    if not ok then
        log("World door helpers unavailable. Desk services remain available.")
        function Access.tick() end
    else
        local left="0x4699AAC005AF41F5"
        local right="0xAC62DBE9154C7815"
        local gate="0x812EE3D0A8A62C90"
        local centre={x=-2709.954,y=-82.848,z=4.30}
        local nextCheck,reportAt,working=0,0,false
        local lastAccess,lastState,opening=nil,nil,false
        local function state(id)
            local a=Door.get_info(id)
            if a and not a.broken and not a.permanently_locked and
                call("OBJECT::DOOR_SYSTEM_GET_IS_PHYSICS_LOADED","u64->b",id)==true then return a end
        end
        -- The airside panels start at 01370001. Removing only the lock
        -- leaves the stuck flag set. Use the swing configuration of the matching
        -- public pair (01870000), changing only the four differing bits.
        local panelMask,staff,public=0x00B00001,0x00300001,0x00800000
        local threshold={x=-2691.86,y=-85.15,z=4.427}
        local function leaf(id,granted,c)
            local a=state(id)
            if not a then return "-" end
            local flags=bit32.band(a.flags,panelMask)
            local desired=granted and public or staff
            local range=dist(c,threshold)
            if not granted and math.abs(a.open_ratio)>0.035 then
                if range>1.8 and math.abs(a.target_ratio)>.01 then Door.set_open_ratio(id,0,false,2) end
                return "closing"
            end
            if flags~=desired then
                call("OBJECT::_REQUEST_SET_DOOR_FLAGS","u64,b,i32,i32,i32->",id,true,panelMask,desired,0)
                return granted and "releasing" or "securing"
            end
            if not granted then return "locked" end
            if range<3.1 and c and not c.inVehicle and math.abs(a.open_ratio)<.12 and math.abs(a.target_ratio)<.12 then
                call("OBJECT::_START_DOOR_SWING_AWAY_FROM_PLAYER","u64,f32,b->",id,2.2,true)
            end
            return math.abs(a.open_ratio)>.8 and "open" or "unlocked"
        end

        local function drive(c,granted)
            local range=dist(c,centre)
            local approach=c and c.inVehicle and 20 or 8
            local clearance=c and c.inVehicle and 26 or 12
            opening=granted and c~=nil and math.abs(c.z-centre.z)<4 and
                range<=(opening and clearance or approach)
            local a=state(gate)
            if not a then opening=false return "-" end
            if opening then
                if a.locked then Door.unlock(gate)
                elseif a.target_ratio<0.99 then Door.set_open_ratio(gate,1,false,2) end
            elseif math.abs(a.open_ratio)>0.012 or math.abs(a.target_ratio)>0.012 then
                -- Don't close across the current driver if their rental ends in the lane.
                if range<5 and a.open_ratio>0.35 and not granted then
                    if a.target_ratio>a.open_ratio+0.03 then Door.set_open_ratio(gate,a.open_ratio,false,2) end
                elseif a.locked then Door.unlock(gate)
                elseif math.abs(a.target_ratio)>0.001 then Door.set_open_ratio(gate,0,false,2) end
            elseif not a.locked then Door.lock(gate) end
            if a.locked then return "locked" end
            if a.open_ratio>0.97 then return "open" end
            return a.target_ratio>0.5 and "opening" or "closing"
        end
        local function manage(c)
            local near=c and dist(c,DESK)<75
            if not near and not working then return end
            local walk,vehicle,kind=false,false,"away"
            if near then walk,vehicle,kind=permit(c) end
            local a,b=leaf(left,walk,c),leaf(right,walk,c)
            local gateState=drive(c,vehicle)
            local key=(c and c.actor or "-").." / "..kind
            local status=a.." + "..b.." / vehicle gate "..gateState
            if key~=lastAccess or status~=lastState then
                if clock>=reportAt or key~=lastAccess then
                    log("Airside / "..key.." / double doors "..status)
                    lastAccess,lastState=key,status
                    reportAt=clock+0.7
                end
            end
            working=near or (a~="locked" and a~="-") or (b~="locked" and b~="-") or (gateState~="locked" and gateState~="-")
        end
        local warned=false
        function Access.tick(c)
            if clock<nextCheck then return end
            nextCheck=clock+0.18
            local success,why=pcall(manage,c)
            if not success then
                if not warned then log("Airside check unavailable / "..tostring(why)) end
                warned=true
                nextCheck=clock+2
            end
        end
    end
end

-- Only Autograph's airside entry, apron and ground taxi operations.
-- Do not change wanted level, score, dispatch, police factions or global caps.
local Clearance={}
do
    local police="PLAYER::SET_POLICE_IGNORE_PLAYER"
    local guards="PLAYER::SET_EVERYONE_IGNORE_PLAYER"
    local active,blockedUntil,retry,check=nil,0,0,0
    local function switch(native,ped,value)
        local ok,result=pcall(N,native,"h,b->",ped,value)
        return ok and result~=false
    end
    function Clearance.clear(reason)
        local old=active
        if not old then return end
        if valid(old.ped) then
            if old.guards and switch(guards,old.ped,false) then old.guards=false end
            if old.police and switch(police,old.ped,false) then old.police=false end
            if old.guards or old.police then old.retry=true return end
        end
        active=nil
        log("Clearance off / "..old.actor.." / "..(reason or "unload"))
    end
    local function zone(c)
        if not c or c.z<1.5 or c.z>13 or c.x< -2950 or c.x> -2270 or c.y> -73 or c.y< -1050 then return end
        local x,y=c.x,c.y
        local face=0.667*(x+2691.86)-0.745*(y+85.15)
        local gx,gy=x+2709.95,y+82.85
        local depth=0.447*gx-0.894*gy
        -- Arm just before the two thresholds so the first step is covered.
        if depth>=-3 and depth<26 and math.abs(.894*gx+.447*gy)<7+math.max(0,depth)*.56 then return "gate" end
        if x>=-2701 and x<=-2632 and y>=-126 and y<=-80 and face>=-2.3 then return "boarding" end
        if x>=-2726 and x<=-2550 and y>=-230 and (face>=0 or y<=-94) and y<=-80 then return "apron" end
        -- Outside the private stands require BOTH the live Autograph jet and a restricted area.
        if y< -105 and c.inVehicle and service and same(c,service) and not service.booked
            and matches(service) and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",c.ped,false)==service.h
            and call("LAW::_IS_TRESPASSING_IN_ANY_AREA","h,i32->b",c.ped,7)==true then return "taxi" end
    end
    local function checkAccess(c)
        if active and (active.retry or not same(c,active)) then
            Clearance.clear("pilot changed")
            if active then return end
        end
        if clock<retry then return end
        local area=zone(c)
        if not area then Clearance.clear("left apron") return end
        local walk,full,kind=permit(c)
        if not walk or (not full and area~="boarding") then Clearance.clear("pass ended") return end
        local ped=c.ped
        if call("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",ped)~=0
           or call("LAW::GET_WANTED_SCORE","h->i32",ped)~=0 then
            Clearance.clear("police activity") return
        end
        if call("WEAPON::IS_PED_ARMED","h,i32->b",ped,7)~=false
            or call("PED::IS_PED_SHOOTING","h->b",ped)~=false
            or call("PED::IS_PED_IN_MELEE_COMBAT","h->b",ped)~=false
            or call("PED::IS_PED_JACKING","h->b",ped)~=false
            or call("PLAYER::IS_PLAYER_FREE_AIMING","i32->b",0)~=false then
            blockedUntil=clock+8
            Clearance.clear("weapon or combat") return
        end
        if clock<blockedUntil or active then return end
        active={ped=ped,actor=c.actor,police=switch(police,ped,true)}
        active.guards=active.police and switch(guards,ped,true)
        if not active.guards then
            retry=clock+10
            Clearance.clear("game function unavailable")
            return
        end
        log("Clearance on / "..c.actor.." / "..kind.." / "..area)
    end
    function Clearance.tick(c)
        if clock<check and not (active and not same(c,active)) then return end
        check=clock+(active and .07 or .13)
        local ok,why=pcall(checkAccess,c)
        if not ok then
            pcall(Clearance.clear,"check interrupted")
            retry=clock+10
            log("Clearance unavailable / "..tostring(why))
        end
    end
end

-- Timed hires start on the existing, successful pilot-seat payment.
-- A due rental remains controllable until the aircraft is parked and empty.
function Trips.tick()
    local f=service
    if not f or not f.rental or not f.paid or not f.due or f.missing then return end
    local left=f.due-clock
    if left<=0 then
        if not f.overdue then
            f.overdue=true
            tell("Rental due. Park and exit to finish. No extra charge.")
        end
        if matches(f) and idle(f.h) then endService("Rental ended. No extra charge.","expired") end
    elseif left<=120 and not f.warned then
        f.warned=true
        tell("Two minutes remaining. Extend in Autograph at no cost.")
    end
end

-- Autograph Phone Kit adapter. No game calls in event handlers and no prices,
-- titles, entity handles or payment decisions are taken from the web page.
local Mobile={}
do
    local queue,review,serial,lastView={},nil,0,-30
    local allowed={[0]=true,[15]=true,[30]=true,[60]=true,[120]=true}
    local function summary(c)
        local who=c.actor
        local s={actor=who,near=dist(c,DESK)<125,ready=Trips.canBook(c)==true,
            distance=math.floor(dist(c,DESK)+0.5),desk=page.active,bank=balance(1) or -1,cash=balance(2) or -1}
        for i,t in ipairs(TYPES) do
            local title=owned(who,t)
            s["title"..i]=title==nil and "check" or (title and "owned" or "sale")
            s["hire"..i],s["price"..i]=t.hire,t.price
        end
        if service or job then
            local f=service or job
            if not same(c,f) then s.status="busy" return s end
            s.status=job and "dispatch" or (f.storing and "storing" or (f.booked and "boarding" or (f.rental and "rented" or "owned")))
            s.jet,s.stand,s.guests,s.minutes=f.t.id,f.site.label,f.guests or 0,f.minutes or 0
            s.method,s.cost=f.method or 1,(f.rental or f.buy) and f.cost or 0
            s.elapsed=f.start and math.max(0,math.floor(clock-f.start)) or 0
            local untilTime=f.booked and f.expires or f.due
            s.seconds=untilTime and math.max(0,math.ceil(untilTime-clock)) or -1
            s.due=f.overdue==true
        else
            s.status="idle"
            for i,site in ipairs(STANDS) do
                local f=s.near and scan(site)
                s["jet"..i]=f and f.t.id or ""
                s["block"..i]=f and (rentalCheck(f) or "") or (s.near and "Stand empty" or "Off site")
            end
        end
        if clock-lastView>5 then
            log("Phone / "..who.." / "..s.status.." / "..(s.jet or (s.jet1.." + "..s.jet2)))
        end
        lastView=clock
        return s
    end
    local function checks(c,op,idx,model,method,minutes,guests)
        if not allowed[minutes] or type(guests)~="number" or guests%1~=0 or guests<0 or guests>8
            or (method~=1 and method~=2) or (idx~=1 and idx~=2) then return nil,"Check your options" end
        if page.active or job then return nil,"Finish the current request first" end
        if op=="manage" or op=="update" then
            local f=service
            if not f or f.storing or not same(c,f) or f.t.id~=model or not matches(f) then return nil,"Flight changed" end
            if op=="update" and not f.rental then return nil,"Choose a rental" end
            if op=="update" and f.start and minutes>0 and clock-f.start>=minutes*60 then
                return nil,"Choose a longer duration"
            end
            return f
        end
        if service then return nil,"Finish your flight first" end
        if not Trips.canBook(c) then return nil,"Visit the terminal on foot, unarmed" end
        local f
        if op=="rent" then
            f=scan(STANDS[idx])
            if not f then return nil,"Stand empty" end
            local reason=rentalCheck(f)
            if reason then return nil,reason end
            f.cost=f.t.hire
        elseif op=="buy" or op=="collect" then
            local t=TYPES[idx]
            if not flyable(t) then return nil,"Aircraft unavailable" end
            local title=owned(c.actor,t)
            if title==nil or title~=(op=="collect") then return nil,"Check your hangar" end
            f={t=t,buy=op=="buy",cost=op=="buy" and t.price or 0}
        else return nil,"Unknown request" end
        if f.t.id~=model then return nil,"Aircraft changed. Refresh." end
        f.actor,f.ped,f.method,f.mobile=c.actor,c.ped,method,true
        if f.rental then Trips.schedule(f,minutes,guests) end
        if f.cost>0 then
            local amount,why=funds(f)
            if not amount then return nil,why end
        end
        return f
    end
    local function request(fn,args)
        local c=context()
        if not c or not Trips.inPhone() then return nil,"Open the phone in free roam" end
        if fn=="av.state" then return summary(c) end
        if args[1]~=c.actor then return nil,"Pilot changed. Reopen Autograph." end
        if fn=="av.history" then return Trips.history(c.actor) end
        if fn=="av.route" then
            local f=service
            if args[2]=="jet" and f and same(c,f) and matches(f) then
                local dest=pos(f.h)
                if dest and call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",c.ped,false)~=f.h then
                    route(dest,"Your "..f.t.name) return "Aircraft marked"
                end
            end
            route(DESK,"Autograph Aviation") return "Terminal marked"
        end
        if fn=="av.review" then
            review=nil
            local _,op,idx,model,method,minutes,guests=table.unpack(args)
            local f,why=checks(c,op,idx,model,method,minutes,guests)
            if not f then return nil,why end
            serial=serial+1
            review={token=serial,expires=clock+45,ped=c.ped,actor=c.actor,op=op,idx=idx,model=model,
                h=f.h,method=method,minutes=minutes,guests=guests,flight=service,booked=f.booked}
            return {token=serial,price=(op=="rent" or op=="buy") and f.cost or 0,model=model}
        end
        if fn~="av.confirm" then return nil,"Unsupported action" end
        local r=review
        if not r or args[2]~=r.token then return nil,"Review this flight again" end
        review=nil
        if not same(c,r) or r.expires<clock or r.flight~=service then return nil,"Review expired" end
        local f,why=checks(c,r.op,r.idx,r.model,r.method,r.minutes,r.guests)
        if not f then return nil,why end
        if f.h~=r.h or f.booked~=r.booked then return nil,"Flight changed" end
        current=c
        local ok,err
        if r.op=="manage" then
            ok,err=returnService(f)
        elseif r.op=="update" then
            Trips.schedule(f,r.minutes,r.guests)
            Trips.add(f,"updated")
            return "Booking updated"
        elseif r.op=="rent" then
            ok,err=reserve(f)
        else
            ok,err=dispatch(f)
        end
        if not ok then return nil,err or "Please try again" end
        return job and "Dispatch requested" or (r.op=="rent" and "Board within 3 minutes" or "Request accepted")
    end
    function Mobile.tick()
        if review and (clock>review.expires or not Trips.inPhone()) then review=nil end
        if #queue==0 then return end
        local pending=queue
        queue={}
        for _,item in ipairs(pending) do
            local ok,v,why=pcall(request,item.fn,item.args)
            if not ok then log("Phone request / "..tostring(v)) end
            pcall(vise.events.emit,"phone_kit.reply",{id=item.id,ok=ok and v~=nil,
                v=ok and (v or why or "Unavailable") or "Check your booking before retrying"})
        end
    end
    if vise.events and vise.events.on then
        local ok=pcall(vise.events.on,"phone_kit.call",function(item)
            if type(item)=="table" and item.app=="autograph" and type(item.id)=="number"
                and type(item.fn)=="string" and item.fn:sub(1,3)=="av." and #queue<12 then
                table.insert(queue,{id=item.id,fn=item.fn,args=type(item.args)=="table" and item.args or {}})
            end
        end)
        if ok then log("Phone service ready") end
    end
end

-- Custom UI kit page. All native work is done on the game tick.
local function clearPrompt()
    if prompt and (Prompt.remove(prompt) or not Prompt.exists(prompt)) then prompt=nil end
end
local function resetReview(self)
    self.review,self.hold,self.armed,self.message=nil,0,false,nil
    I.settle()
end
function page:_closed()
    if self.waiting and job then job.cancelled=true end
    self.waiting=nil
    self.active=false
    self.review=nil
    closeUntil=clock+0.6
end
function page:refresh()
    self.refreshAt=clock+1
    self.balance=balance(self.method)
    self.rows={}
    self.flight=service
    if service then
        local f=service
        local action=f.booked and "Cancel reservation" or (f.rental and "Return rental" or "Store aircraft")
        self.rows[1]={name=action,status=f.t.name,action="return",flight=f}
        self.rows[2]={name="Locate aircraft",status=f.site.label,action="find",flight=f}
    elseif self.tab==1 then
        for i,site in ipairs(STANDS) do
            local f=scan(site)
            local reason
            if f then reason=rentalCheck(f) else reason="Stand empty" end
            self.rows[i]={name=site.label.."    "..(f and f.t.name or "Autograph"),
                status=reason or money(f.t.hire),block=reason,action="rent",flight=f,site=site}
        end
    else
        for _,t in ipairs(TYPES) do
            local has=owned(self.actor,t)
            if self.tab==2 or has or has==nil then
                local reason
                if has==nil then reason="Check receipt"
                elseif self.tab==2 and has then reason="Owned"
                elseif not flyable(t) then reason="Unavailable" end
                self.rows[#self.rows+1]={name=t.name,status=reason or (has and "Retrieve" or money(t.price)),
                    block=reason,action=self.tab==2 and "buy" or "collect",flight={t=t}}
            end
        end
    end
    self.index=math.max(1,math.min(#self.rows,self.index))
end
function page:open(c)
    if self.active or job or not c or not c.ready or (service and service.storing) then return end
    self.waiting=nil
    current=c
    clearPrompt()
    self.actor,self.ped=c.actor,c.ped
    self.method,self.tab,self.index=1,1,1
    self.review,self.hold,self.armed,self.message=nil,0,false,nil
    self:refresh()
    if not service then
        for _,row in ipairs(self.rows) do
            log(row.name.." / "..row.status)
        end
    end
    self.active=true
    UI.focus(self)
end
local function enquire()
    if page.active or Trips.inPhone() then return end
    local c=context()
    if not c then return end
    if job then tell("Preparing your aircraft. Stay at the desk.") return end
    if c.ready then page:open(c) return end
    if c.near then tell("Stand on foot and put weapons away") return end
    if service and matches(service) and service.actor==c.actor then
        if call("PED::GET_VEHICLE_PED_IS_USING","h,b->h",c.ped,false)==service.h then
            route(service.site,"Autograph return")
        else route(pos(service.h),"Your "..service.t.name) end
    else route(DESK,"Autograph Aviation") end
end
local function cycle(i,step,n) return (i+step-1)%n+1 end
local function submit(self,f)
    local c=context()
    if not same(c,self) or not c.ready or job or service then return false end
    f.method=self.method
    local ok,why
    if f.rental then ok,why=reserve(f)
    else ok,why=dispatch(f) end
    if not ok then
        resetReview(self)
        self.message=why or "Try again"
        self:refresh()
        return true
    end
    if job then
        self.waiting=true
        self.review=nil
        I.settle()
        return true
    end
    return false
end
function page:update(dt)
    if not same(current,self) or not current.ready then return false end
    if self.waiting then
        if not job then self.waiting=nil return false end
        if I.pressed("back") then job.cancelled=true return false end
        return true
    end
    if self.flight~=service then return false end
    if I.pressed("back") then
        if self.review then resetReview(self) return true end
        return false
    end
    local horizontal=(I.pressed("left") or I.pressed("tab_left")) and -1
        or ((I.pressed("right") or I.pressed("tab_right")) and 1 or 0)
    local vertical=I.pressed("up") and -1 or (I.pressed("down") and 1 or 0)
    if self.review then
        if horizontal~=0 then
            self.method=3-self.method
            self.balance=balance(self.method)
            self.armed,self.hold=false,0
            self.message=nil
        end
        if not I.held("accept") then self.armed,self.hold=true,0
        elseif self.armed then
            self.hold=self.hold+math.min(dt,0.08)
            if self.hold>=HOLD then
                self.armed,self.hold=false,0
                return submit(self,self.review)
            end
        end
        return true
    end
    if clock>=self.refreshAt then self:refresh() end
    if horizontal~=0 and not service then
        self.tab=cycle(self.tab,horizontal,3)
        self.index,self.message=1,nil
        self:refresh()
        return true
    end
    if vertical~=0 and #self.rows>0 then
        self.index=cycle(self.index,vertical,#self.rows)
        self.message=nil
    end
    local r=self.rows[self.index]
    if not r then return true end
    if I.pressed("extra") and r.site then route(r.site,"Stand "..r.site.label) return false end
    if not I.pressed("accept") then return true end
    if r.block then
        self.message=r.block=="Owned" and "Open My hangar for free pickup" or r.block
        return true
    end
    local f=r.flight
    if r.action=="find" then
        if matches(f) then route(pos(f.h),f.t.name) return false end
        self.message="Jet unavailable"
    elseif r.action=="return" then
        local ok,why=returnService(f)
        if ok then return false end
        self.message=why
    else
        f.actor,f.ped,f.buy=self.actor,self.ped,r.action=="buy"
        if r.action=="collect" then return submit(self,f) end
        f.cost=f.rental and f.t.hire or f.t.price
        resetReview(self)
        self.review=f
        self.balance=balance(self.method)
    end
    return true
end

-- Terminal display, in the UI kit's 1080-high coordinate system.
local navy={8,21,33,0.98}
local ocean={14,39,53}
local line={53,76,86}
local pale={242,239,222}
local muted={164,188,196}
local gold={235,191,117}
local mint={118,219,190}
local red={255,154,130}
local function plane(x,y)
    D.line(x,y,x,y+95,8,gold)
    D.line(x,y-4,x,y+16,4,gold)
    for side=-1,1,2 do
        D.line(x,y+26,x+48*side,y+55,6,gold)
        D.line(x,y+34,x+34*side,y+47,6,gold)
        D.line(x,y+72,x+20*side,y+86,5,gold)
        D.line(x+9*side,y+54,x+9*side,y+69,5,gold)
    end
end
local tabs={"RENT","BUY","MY HANGAR"}
function page:draw()
    local x=math.max(18,D.width()-671)
    local L,R=x+36,x+574
    local function txt(s,at,y,size,c,width,font,align,tracking)
        D.text(s,at,y,{size=size,face=font or "plain",color=c or pale,
            max_width=width or 538,align=align or "left",tracking=tracking or 0,capline=true})
    end
    local function left(s,y,sz,c,w,font) txt(s,L,y,sz,c,w,font) end
    local function right(s,y,sz,c,w) txt(s,R,y,sz,c,w or 210,"bold","right") end
    local function rule(y) D.rect(L,y,538,1.5,line) end
    local function heading(s,y) txt(s,L,y,18,gold,530,"bold","left",1.6) end
    local function hint(a,b)
        rule(837)
        left(a,870,21,pale,334,"bold")
        right(I.name("back").."   "..b,870,18,muted,195)
    end
    D.rect(x,113,610,821,navy)
    D.rect(x,113,610,170,ocean)
    D.rect(x,113,610,4,gold)
    D.line(x+402,281,x+495,119,1.5,line)
    D.line(x+417,281,x+510,119,1.5,line)
    plane(x+521,151)
    txt("AUTOGRAPH",L,159,52,pale,380,"condensed","left",2)
    txt("A V I A T I O N",L,223,23,gold,380,"bold","left",2)
    left("VICE CITY    /    PRIVATE TERMINAL",316,18,muted,395,"bold")
    right(self.actor:upper(),316,18,mint,133)
    rule(359)
    if self.waiting then
        heading("GROUND CREW",414)
        left("Preparing your jet",471,40,pale,538,"condensed")
        left("Stay at the counter until your jet is ready.",565,23,muted)
        if job then
            D.rect(L,660,538,4,line)
            D.rect(L+420*((clock-job.started)%2)/2,660,118,4,gold)
        end
        hint("Dispatch in progress","Cancel")
        return
    end
    local f=self.review
    if f then
        heading(f.rental and "RENTAL    /    STAND "..f.site.label or "AIRCRAFT PURCHASE",399)
        left(f.t.name,451,43,pale,285,"condensed")
        right(money(f.cost),459,29,gold,249)
        left(f.rental and "Reservation unlocks the boarding doors." or "Includes hangar and airfield access.",528,22,muted)
        left(f.rental and "Pilot seat payment opens gate access." or "Pay once when the jet is ready for pickup.",565,22,muted)
        rule(620)
        left("Pay with",656,22,muted,230)
        right(self.method==1 and "<   BuckMe   >" or "<   Cash   >",656,22,pale,255)
        left("Available",701,22,muted,230)
        right(money(self.balance),701,22,self.balance and self.balance>=f.cost and mint or red,298)
        local action=f.rental and " to reserve for 3 minutes" or " to purchase"
        left("Hold "..I.name("accept")..action,764,22,gold,530,"bold")
        D.rect(L,807,538,5,line)
        if self.hold>0 then D.rect(L,807,538*math.min(1,self.hold/HOLD),5,gold) end
        hint("Left / Right    Payment","Cancel")
        return
    end
    f=self.flight
    if f then
        heading(f.booked and "RESERVATION" or (f.rental and "RENTAL IN USE" or "PRIVATE AIRCRAFT"),400)
        right(f.site.label.."   /   "..f.actor,400,19,pale)
    else
        for n,label in ipairs(tabs) do
            local at=L+({0,157,313})[n]
            local w=n==3 and 225 or 141
            txt(label,at+w/2,399,21,n==self.tab and gold or muted,w,"bold","center",1)
            D.rect(at,441,w,3,n==self.tab and gold or line)
        end
    end
    for n,r in ipairs(self.rows) do
        local selected=self.index==n
        local y=477+(n-1)*87
        D.rect(L,y,538,76,selected and pale or ocean)
        if selected then D.rect(L,y,6,76,gold) end
        txt(r.name,L+22,y+27,24,selected and navy or pale,300,"bold")
        txt(r.status,R-20,y+29,20,selected and ocean or (r.block and muted or mint),195,"bold","right")
    end
    if #self.rows==0 then
        left("Your hangar is empty",513,35,pale,530,"condensed")
        left("Choose Buy to add your first jet.",580,23,muted)
    end
    rule(674)
    local a,b
    if f then
        if f.booked then
            a=string.format("Stand %s    /    %d seconds left",f.site.label,math.max(0,math.ceil(f.expires-clock)))
            b="Check the logo, then take the pilot seat."
        else
            a=f.rental and "Return to Autograph" or "Storage included"
            b="Park on this apron, exit and use the desk."
        end
    elseif self.tab==1 then
        a="Self-fly rental    /    Pay on boarding"
        b=I.name("extra").."   Locate stand     "..I.name("accept").."   Review rental"
    elseif self.tab==2 then
        a="One-time purchase    /    Free pickup"
        b=I.name("accept").."   Review price and payment"
    else
        a="Autograph hangar    /    "..#self.rows.." of "..#TYPES.." jets"
        b=#self.rows>0 and I.name("accept").."   Retrieve at no charge" or "Purchased aircraft appear here."
    end
    left(self.message or a,719,23,self.message and red or gold,538,"bold")
    left(b,778,21,muted)
    hint(f and I.name("accept").."    Select" or "Left / Right    Services","Exit")
end

-- Short pickup strip on foot. The entity marker follows the assigned jet.
UI.hud(function()
    local f=service
    if not f or page.active or Trips.inPhone() or f.storing or not current or current.inVehicle
        or current.actor~=f.actor or not f.distance or f.distance>160
        or (not f.booked and (f.rental or clock>(f.markUntil or 0))) then return end
    local x=D.width()-510
    local secs=math.max(0,math.ceil((f.expires or clock)-clock))
    local hint=f.booked and string.format("Verify Autograph paint     %d:%02d",math.floor(secs/60),secs%60)
        or "Your jet is ready"
    D.rect(x,169,450,106,navy)
    D.rect(x,169,5,106,gold)
    D.text(f.site.label.."   /   "..f.t.name,x+25,192,{face="bold",size=24,color=pale,capline=true,max_width=290})
    D.text(string.format("%.0f m",f.distance),x+421,192,{align="right",face="bold",size=22,color=mint,capline=true})
    D.text(hint,x+25,236,{size=20,color=gold,capline=true,max_width=407})
end)
local function interact(c)
    if Trips.inPhone() or not c or not c.ready or job or page.active or clock<closeUntil or UI.busy() then
        clearPrompt()
        return
    end
    if prompt and clock>=verify then
        verify=clock+0.7
        if not Prompt.exists(prompt) then prompt=nil end
    end
    if not prompt and clock>=renew then
        renew=clock+1
        prompt=Prompt.at(DESK.x,DESK.y,DESK.z,"AUTOGRAPH AVIATION")
    end
    if prompt and Prompt.pressed(prompt) then enquire() end
end
UI.open_with(enquire,{key="F10",pad={"LB","DPAD_LEFT"}})
UI.register("Autograph Aviation",enquire,{desc="Private jets at Vice City airport"})
local function tick(dt)
    if not vise.native.available() then return end
    dt=math.min(0.25,math.max(0,dt or 0.016))
    clock=clock+dt
    if clock>=poll or page.active or job then
        current=context()
        poll=clock+((current and current.near) and 0.08 or 0.23)
    end
    if job then processJob(current) end
    if clock>=monitor then
        monitor=clock+0.3
        if service then watchAircraft(current) end
        if service then Trips.tick() end
        map:tick()
    end
    if current and clock>=mapCheck then
        mapCheck=clock+4
        if deskBlip and call("MAP::DOES_BLIP_EXIST","i32->b",deskBlip)==false then
            local x,y,z=call("MAP::GET_BLIP_COORDS","i32->v3",deskBlip)
            if x==0 and y==0 and z==0 then
                removeBlip(deskBlip)
                deskBlip=nil
            end
        end
        if not deskBlip then
            deskBlip=map:add_coord_blip(DESK.x,DESK.y,DESK.z,{color=Nav.COLORS.WHITE,scale=0.8})
        end
    end
    Mobile.tick()
    Access.tick(current)
    Clearance.tick(current)
    interact(current)
    UI.tick(dt)
end
local function cleanup(why)
    pcall(Clearance.clear,why)
    if why=="shutdown" then return end
    pcall(clearPrompt)
    pcall(UI.close_all)
    if job then
        pcall(releaseRequest,job)
        if job.created then pcall(relinquish,job) end
    end
    if service then
        if service.created then pcall(relinquish,service) end
        pcall(endService)
    end
    pcall(map.cleanup,map)
end
local stopped=false
for _,t in ipairs(TYPES) do t.hash=vise.mm3_64(t.id) end
vise.on_tick(function(dt)
    if stopped then return end
    local ok,why=pcall(tick,dt)
    if not ok then
        stopped=true
        log("Stopped safely / "..tostring(why))
        cleanup("error")
    end
end)
vise.on_unload(cleanup)
log("Ready / Autograph Mobile + airside v4 / F10 / counter -2694.347 -71.113 4.427 / stands A1 and A2")
