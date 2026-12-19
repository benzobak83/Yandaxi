-- VISE, build 1.0.2.1. Called on the script thread only.
-- Adapted from Ober Driver 0daacc6 (MIT, see media/yandaxi/Ober-LICENSE.txt).
local Game = {}
local STOP_RADIUS = 16
local CURVE_STEPS, MAX_LENGTH, MAX_GAP = 48, 30000, 50
local SLOT, NO_ENTITY = 3, string.rep("\0", 16)
local BANK, WALLET, LIMIT = 0x545AA73A, 0x96F2DE61, 999999999
local required = {
    "VISE::_CREATE_PED", "PED::GET_CLOSEST_PED", "CAMERA::IS_SPHERE_VISIBLE",
    "STREAMING::REQUEST_MODEL", "STREAMING::HAS_MODEL_LOADED", "STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED",
    "PATH::NAVMESH_REQUEST_PATH", "PATH::_NAVMESH_REQUESTED_PATH_QUERY_STATUS",
    "PATH::_NAVMESH_REQUESTED_PATH_WAYPOINTS_FOUND", "PATH::_NAVMESH_REQUESTED_PATH_NUM_WAYPOINTS",
    "PATH::_NAVMESH_REQUESTED_PATH_WAYPOINT_BY_INDEX", "PATH::_NAVMESH_CLEAR_REQUESTED_PATH",
    "ENTITY::DOES_ENTITY_EXIST", "ENTITY::IS_ENTITY_DEAD", "ENTITY::GET_ENTITY_SPEED",
    "ENTITY::GET_ENTITY_COORDS", "ENTITY::GET_ENTITY_FORWARD_VECTOR", "ENTITY::GET_ENTITY_MODEL",
    "ENTITY::IS_ENTITY_A_MISSION_ENTITY", "ENTITY::IS_ENTITY_VISIBLE", "ENTITY::IS_ENTITY_A_PED",
    "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "ENTITY::SET_PED_AS_NO_LONGER_NEEDED",
    "PLAYER::GET_PLAYER_WANTED_LEVEL", "PED::IS_PED_DEAD_OR_DYING", "PED::GET_VEHICLE_PED_IS_USING",
    "PED::IS_PED_IN_ANY_VEHICLE", "PED::IS_PED_A_PLAYER", "PED::IS_PED_HUMAN", "PED::IS_PED_ON_FOOT",
    "PED::IS_PED_IN_VEHICLE", "PED::IS_PED_SITTING_IN_VEHICLE", "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",
    "VEHICLE::GET_PED_IN_VEHICLE_SEAT", "VEHICLE::IS_THIS_MODEL_A_CAR", "VEHICLE::IS_VEHICLE_DRIVEABLE",
    "VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS",
    "VEHICLE::IS_VEHICLE_SEAT_FREE", "VEHICLE::IS_SEAT_WARP_ONLY",
    "PATH::_SIMULATED_ROUTE_CREATE", "PATH::_SIMULATED_ROUTE_DELETE", "PATH::SIMULATED_ROUTE_IS_LOADED",
    "PATH::_SIMULATED_ROUTE_GET_COORD_AND_DIRECTION",
    "VISE::_START_GPS_ROUTE", "PATH::_STOP_ROUTE_IN_GPS_SLOT",
    "ITEMSETS::CREATE_ITEMSET", "ITEMSETS::DESTROY_ITEMSET", "ITEMSETS::GET_ITEMSET_SIZE",
    "ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "ENTITY::_GET_ENTITIES_NEAR_POINT",
    "MISC::_GET_PED_FROM_INDEXED_ITEM", "PATH::IS_POINT_ON_ROAD", "PATH::GET_SAFE_COORD_FOR_PED",
    "TASK::TASK_STAND_STILL", "TASK::CLEAR_PED_TASKS", "TASK::TASK_ENTER_VEHICLE",
    "TASK::TASK_LEAVE_VEHICLE", "TASK::TASK_FOLLOW_NAV_MESH_TO_COORD",
}

local function distance(a, b)
    return math.sqrt((a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2)
end

-- Compare the names shown on the phone, even for different branches of
-- one chain. Going back between the same two places is also a repeat.
local function samePair(route, a, b)
    return (route.from==a and route.to==b) or (route.from==b and route.to==a)
end

function Game.dispatch(places)
    return function(here, offers, completed, rejected, far)
        local recent = {}
        local function avoid(route, priority)
            recent[route.from] = math.max(recent[route.from] or 0,priority)
            recent[route.to] = math.max(recent[route.to] or 0,priority)
        end
        for i,route in offers do avoid(route,i) end
        if rejected then avoid(rejected,5) end

        local function blocked(a,b)
            if rejected and samePair(rejected,a,b) then return true end
            for _,route in offers do
                if samePair(route,a,b) then return true end
            end
            for _,route in completed do
                if samePair(route,a,b) then return true end
            end
            return false
        end

        -- Prefer fresh endpoints, then the least recent. Only the complete
        -- pair is forbidden, so a street with a single kerb still works.
        local function ranked(origin, trip, distant)
            local choices = {}
            for _,p in places do
                if rejected and rejected.avoid and rejected.avoid[p] then continue end
                local d = distance(origin,p)
                local inRange = if distant then d>1800 and d<=4000 else d>=400 and d<=1800
                if not trip or (inRange and p.label~=origin.label
                    and (origin.area==3)==(p.area==3) and not blocked(origin.label,p.label)) then
                    local score = d + (if trip and origin.area~=p.area then 450 else 0)
                    table.insert(choices,{point=p,score=score,age=recent[p.label] or 0})
                end
            end
            table.sort(choices,function(a,b) return a.score<b.score end)
            return choices
        end

        local function sample(choices,limit,span)
            local pool,age = {},math.huge
            for i,choice in choices do
                if span and choice.score>choices[1].score+span then break end
                if choice.age<age then
                    table.clear(pool)
                    age = choice.age
                end
                if choice.age==age and #pool<limit then table.insert(pool,i) end
                if age==0 and #pool==limit then break end
            end
            return pool[math.random(1,#pool)]
        end

        -- Expand past the local radius only if every closer pickup has
        -- exhausted its eligible destinations. No native probes here.
        local pickups = ranked(here,false,false)
        while #pickups>0 do
            local i = sample(pickups,6,850)
            local start = pickups[i].point
            local ends = ranked(start,true,false)
            if #ends>0 then
                -- A long trip can only replace the destination of a viable
                -- ordinary pair. Never chase a distant pickup to fill a quota.
                if far and not rejected then
                    local distant = ranked(start,true,true)
                    if #distant>0 then ends = distant end
                end
                return start,ends[sample(ends,10,nil)].point
            end
            table.remove(pickups,i)
        end
        return nil,nil
    end
end

function Game.new(host, dispatch)
    local native = host.native
    local call = native.call
    local world = {radius=STOP_RADIUS, entryTimeout=15, experimental=false}
    local probes: {{id:number?,name:string,origin:any,goal:any,target:any,start:any?,onRoad:boolean,
        goalNode:boolean,status:string?,length:number?,gap:number?,badStart:boolean?,badEnd:boolean?,
        estimate:boolean?,retried:boolean?}} = {}
    local gps = false
    local cab, fare, bucket
    local comfort, demand
    local searches = 0
    local capacity, frontFirst = 0, false
    local pickup, destination, pendingSpawn
    local seenWalkers = {}
    local missed = {}
    local offers, completed = {}, {}

    -- Record actual offers and completed trips separately. Skipping several
    -- offers cannot push the last completed ride out of its own window.
    function world.remember(finished)
        local history = if finished then completed else offers
        table.insert(history,{from=world.from,to=world.to})
        if #history>4 then table.remove(history,1) end
    end

    local function exists(h)
        return h ~= nil and native.handle_valid(h) and call("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true
    end

    local function position(h)
        local x,y,z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
        return {x=x, y=y, z=z}
    end

    local function free(seat)
        -- Missing seats can report as free. Seat 0 is the front passenger.
        return seat>=0 and seat<capacity
            and call("VEHICLE::IS_VEHICLE_SEAT_FREE", "h,i32->b", cab, seat) == true
            and call("VEHICLE::IS_SEAT_WARP_ONLY", "h,i32->b", cab, seat) == false
    end

    local function balance(key)
        return call("VISE::_ADD_CASH", "u32,i64->i64", key, 0)
    end

    local function fits(funds, amount)
        return type(funds)=="number" and funds>=0 and type(amount)=="number"
            and amount>=0 and amount%1==0 and funds+amount<=LIMIT
    end

    -- Check the final quote (including room for the tip) against the
    -- channel selected by prepare. A zero delta only reads the balance.
    function world.capacity(amount)
        if not bucket then return false end
        local ok, funds = pcall(balance,bucket)
        return ok and fits(funds,amount)
    end

    function world.credit(amount)
        local before = balance(bucket)
        if not fits(before,amount) then return "unknown" end
        local after = call("VISE::_ADD_CASH", "u32,i64->i64", bucket, amount)
        if after == before + amount and balance(bucket) == after then
            return if bucket == BANK then "bank" else "wallet"
        end
        return "unknown"
    end

    local function optional(name,signature,...)
        if native.resolve then
            local resolved, available = pcall(native.resolve,name)
            if not resolved or not available then return nil end
        end
        local ok, value = pcall(call,name,signature,...)
        if ok and type(value)=="number" then return value end
        return nil
    end

    -- Experimental performance bands in m/s. Keep the driver's preference
    -- for missing data and the middle band until models can be calibrated.
    local function classify(model)
        if type(model)~="string" or #model~=18 or not model:match("^0x[0-9A-F]+$")
            or model=="0x0000000000000000" then return nil end
        local speed = optional("VEHICLE::GET_VEHICLE_MODEL_ESTIMATED_MAX_SPEED","u64->f32",model)
            or optional("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED","h->f32",cab)
        if speed and speed>=10 and speed<=35 then return false end
        if speed and speed>=45 and speed<=120 then return true end
        return nil
    end

    function world.comfortAllowed()
        return comfort
    end

    -- Rotate the busy districts every two game hours. Without a clock,
    -- advance once per three searches, never on a retry or a UI refresh.
    function world.demand()
        if demand then return demand end
        if not pickup or type(pickup.area)~="number" then return 1 end
        local hour = optional("CLOCK::GET_CLOCK_HOURS","->i32")
        local rain = optional("MISC::GET_RAIN_LEVEL","->f32")
        local period = math.floor((searches-1)/3)
        local score = 0
        if hour and hour>=0 and hour<24 and hour%1==0 then
            period = math.floor(hour/2)
            if (hour>=7 and hour<10) or (hour>=17 and hour<20) then score+=1 end
        end
        if (pickup.area+period)%4==0 then score+=1 end
        if rain and rain>=0.2 and rain<=1 then score+=1 end
        demand = ({1,1.5,2,3})[score+1]
        return demand
    end

    -- Optional on this build. A missing or invalid channel invalidates the
    -- sample, so it can never look like a pristine car or a collision.
    function world.health()
        local okBody, body = pcall(call,"VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",cab)
        local okEngine, engine = pcall(call,"VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",cab)
        if okBody and type(body) == "number" and body >= 0 and body <= 1
            and okEngine and type(engine) == "number" and engine >= 0 and engine <= 1 then
            return {body=body, engine=engine}
        end
        return nil
    end

    -- Root velocity, not bone 0. Optional on unsupported builds.
    function world.motion()
        local ok,x,y = pcall(call,"ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",cab,-1)
        if ok and type(x)=="number" and type(y)=="number" and x*x+y*y<150^2 then
            local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",cab)
            return x,y,math.abs(x*fy-y*fx)
        end
        return nil
    end

    -- Ober speech contexts. Try a related line when this voice lacks one.
    local lines = {
        hello={0xDA68DAB1,0x01C388B2},
        bye={0x697B520F,0x6BAB3DDF},
        curt={0x3844C3A7,0x697B520F},
        grumble={0x26EE6CFC,0xE49E566B,0xD24FF087},
    }
    function world.say(line)
        local b = buffer.create(0x80)
        buffer.writeu32(b,0x18,0xFFFFFFFF)
        buffer.writeu32(b,0x1C,0xA7D938A5)
        buffer.writeu32(b,0x24,4)
        for _,offset in {0x28,0x3C,0x40} do buffer.writeu32(b,offset,2) end
        for offset=0x44,0x46 do buffer.writeu8(b,offset,1) end
        for _,context in lines[line] do
            buffer.writeu32(b,0x10,context)
            if call("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE","h,sbuf->b",fare,b)==true then return true end
        end
        return false
    end

    function world.hasFreeSeat()
        return free(1) or free(2) or free(0)
    end

    function world.check(player, requireSeat)
        if not exists(player) or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", player, true) ~= false then return "driver" end
        if call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player) ~= 0 then return "wanted" end
        local current = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", player, false)
        if not exists(current) or (cab and cab ~= current)
            or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", current, -1) ~= player then return "driver" end
        if call("ENTITY::IS_ENTITY_DEAD", "h->b", current) ~= false
            or call("VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", current, false, false) ~= true then return "damage" end
        if not cab then
            local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", current)
            if call("VEHICLE::IS_THIS_MODEL_A_CAR", "u64->b", model) ~= true then return "vehicle" end
            local count:any = call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", current)
            if type(count)~="number" or count<1 then return "vehicle" end
            capacity = math.min(count,3)
            -- Door counts include the bonnet and boot. Treat this only as
            -- a preference: some coupes advertise hard-to-reach rear seats.
            local ok,doors = pcall(call,"VEHICLE::GET_NUMBER_OF_VEHICLE_DOORS","h->i32",current)
            frontFirst = capacity==1 or (ok and type(doors)=="number" and doors<=4)
            cab = current
            comfort = if world.experimental then classify(model) else nil
        end
        if requireSeat and not world.hasFreeSeat() then return "full" end
        return nil
    end

    -- As in Ober, start the simulation on a road, not at a parked car.
    -- Keep the real GPS targets and arrival radii at the original kerbs.
    local function node(p, radius)
        local pos, heading = buffer.create(16), buffer.create(4)
        local best, gap = nil, math.huge
        for i=0,(if radius == 0 then 0 else 7) do
            local angle = i*math.pi/4
            local ok, found = pcall(call,"PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",
                p.x+radius*math.cos(angle),p.y+radius*math.sin(angle),p.z,pos,heading,1)
            if not ok then break end
            if found then
                local q = {x=buffer.readf32(pos,0), y=buffer.readf32(pos,4), z=buffer.readf32(pos,8)}
                local d = distance(p,q)
                if d < gap and d <= radius+26 and math.abs(q.z-p.z) < 12 and (radius==0 or d >= 10) then
                    best, gap = q, d
                end
            end
        end
        return best
    end

    local function deleteProbe(p)
        if p.id then
            pcall(call,"PATH::_SIMULATED_ROUTE_DELETE","i32->",p.id)
            p.id = nil
        end
    end

    local function start(p, origin)
        deleteProbe(p)
        p.start = origin
        local b = p.target
        local id = call("PATH::_SIMULATED_ROUTE_CREATE", "v3,v3->i32", origin.x,origin.y,origin.z,b.x,b.y,b.z)
        if type(id) == "number" and id ~= -1 then p.id = id end
        p.status = if p.id then "loading" else "no-id"
    end

    local function probe(name, a, b, nearA, nearB)
        local p = {name=name, origin=a, goal=b, target=nearB or b, onRoad=nearA~=nil, goalNode=nearB~=nil}
        table.insert(probes,p)
        if name == "pickup" and distance(a,b) <= STOP_RADIUS then
            p.length = 0
            return
        end
        start(p,nearA or a)
    end

    function world.prepare(player, amount)
        for _, name in required do
            if not native.resolve(name) then
                host.log("[Yandaxi] missing ride native " .. name)
                return "offline"
            end
        end
        local reason = world.check(player, true)
        if reason then return reason end
        if not native.resolve("VISE::_ADD_CASH") then return "money" end
        bucket = BANK
        local funds = balance(bucket)
        if funds == -1 then
            bucket = WALLET
            funds = balance(bucket)
        end
        if not fits(funds,amount) then return "money" end
        if not world.plan(position(cab)) then return "road" end
        return nil
    end

    local function failedPair()
        for _,p in probes do
            if p.length then continue end
            -- A bad start on the pickup leg is the car, not a catalog kerb.
            if p.badStart and p.name=="destination" then missed[p.origin] = true end
            if p.badEnd then missed[p.goal] = true end
        end
        return {from=world.from,to=world.to,avoid=missed}
    end

    local function selectKerbs(here, rejected)
        local far = world.experimental and not rejected and math.random(1,10)==1
        local fromPoint,toPoint = dispatch(here,offers,completed,rejected,far)
        -- Only relax history when even the wider search found no pair.
        if not fromPoint and #completed>0 then
            fromPoint,toPoint = dispatch(here,offers,{},rejected,far)
        end
        if not fromPoint and #offers>0 then
            fromPoint,toPoint = dispatch(here,{},{},rejected,far)
        end
        if not fromPoint or not toPoint then return false end
        if rejected and (samePair(rejected,fromPoint.label,toPoint.label)
            or missed[fromPoint] or missed[toPoint]
            or (world.experimental and distance(fromPoint,toPoint)>1800)) then return false end
        world.clearRoutes()
        pickup,destination = fromPoint,toPoint
        demand = nil
        if not rejected then searches+=1 end
        world.from,world.to = pickup.label,destination.label
        return true
    end

    function world.plan(here)
        if here then table.clear(missed) end
        local rejected = if here==nil then failedPair() else nil
        here = here or position(cab)
        if not selectKerbs(here,rejected) then return false end
        local first = node(here,0) or node(here,40)
        local from,to = node(pickup,0),node(destination,0)
        probe("pickup",here,pickup,first,from)
        probe("destination",pickup,destination,from,to)
        return true
    end

    local function longTrip()
        return world.experimental and distance(pickup,destination)>1800
    end

    -- Simulation can be empty in a parked cab even when GPS works.
    -- Prefer a fresh pair over any path known to end at the wrong kerb.
    function world.fallbackPickup()
        local here = position(cab)
        local meters, estimate = probes[1].length, probes[1].estimate
        local trip = probes[2].length
        local rejected = failedPair()
        local distant = longTrip()
        if missed[pickup] or missed[destination] or distant then
            if selectKerbs(here,rejected) then
                meters,trip = nil,nil
            elseif distant then
                world.clearRoutes()
                return false
            end
        end
        world.clearRoutes()
        if not meters then
            host.log("[Yandaxi] catalog estimate "..world.from.."->"..world.to)
            meters,estimate = distance(here,pickup),true
        end
        return meters,estimate,trip,if trip then true else nil,if trip then "curve" else nil
    end

    local pos,dir = buffer.create(16),buffer.create(16)
    local function point(id, t)
        -- All-ones float bits are NaN. Reject even a partially written vector.
        buffer.fill(pos,0,255)
        local ok = pcall(call,"PATH::_SIMULATED_ROUTE_GET_COORD_AND_DIRECTION", "i32,f32,buf,buf->", id,t,pos,dir)
        if not ok then return nil end
        local x,y,z = buffer.readf32(pos,0),buffer.readf32(pos,4),buffer.readf32(pos,8)
        if (x~=0 or y~=0) and math.abs(x)+math.abs(y)+math.abs(z)<math.huge then
            return {x=x,y=y,z=z}
        end
        return nil
    end

    local function curve(id,a,b,offset)
        local length,largest = 0,0
        for i=1,CURVE_STEPS do
            local q = if i==CURVE_STEPS then b else point(id,i/CURVE_STEPS)
            if not q then return nil end
            local step = distance(a,q)
            largest = math.max(largest,step)
            length += step
            if length+offset>MAX_LENGTH then return nil end
            a = q
        end
        -- Reject isolated jumps even on routes whose total is below the cap.
        -- Allow short curves some slack for unevenly spaced samples.
        if largest>math.max(100,4*length/CURVE_STEPS) then return nil end
        return length+offset
    end

    local function deviation(endpoint,nodePoint,kerb)
        return math.max(distance(endpoint,nodePoint),distance(endpoint,kerb))
    end

    local function measure(p)
        if not p.id or not call("PATH::SIMULATED_ROUTE_IS_LOADED","i32->b",p.id) then return end
        local a,b = point(p.id,0),point(p.id,1)
        if not a or not b or distance(a,b)<0.1 then
            p.status = "empty"
            return
        end
        local startA,startB = deviation(a,p.start,p.origin),deviation(b,p.start,p.origin)
        local endA,endB = deviation(a,p.target,p.goal),deviation(b,p.target,p.goal)
        local forward,reverse = math.max(startA,endB),math.max(startB,endA)
        local gap = math.min(forward,reverse)
        if gap > MAX_GAP or forward==reverse then
            p.status = "off-target"
            p.gap = gap
            p.badStart = math.min(startA,startB)>MAX_GAP
            p.badEnd = math.min(endA,endB)>MAX_GAP
            return
        end
        p.gap,p.badStart,p.badEnd = nil,nil,nil
        -- Sample in native order. Connect each kerb to the actual curve end
        -- exactly once, including when the planner returned a reversed path.
        local first,last = a,b
        if reverse<forward then first,last = b,a end
        local offset = distance(p.origin,first)+distance(last,p.goal)
        p.length = curve(p.id,a,b,offset)
        if p.length then p.estimate = true else p.status = "incomplete" end
        deleteProbe(p)
    end

    function world.roads(elapsed)
        local pending, rejected = false,false
        for _, p in probes do
            if not p.length then
                measure(p)
                if not p.length and not p.retried and elapsed >= 1.5 and elapsed < 3 then
                    p.retried = true
                    local alt = node(p.origin,40)
                    if alt and distance(alt,p.start)>8 then
                        host.log("[Yandaxi] "..p.name.." "..p.status.." -> alternate road")
                        p.onRoad = true
                        start(p,alt)
                    end
                end
                if not p.length and elapsed >= 3 then
                    -- A silent planner is not a GPS failure. Only use the
                    -- selected kerbs with independent road evidence.
                    local fallback = not p.gap and p.onRoad and p.goalNode and not longTrip()
                    host.log(string.format("[Yandaxi] %s %s originNode=%s goalNode=%s gap=%.0f %s",
                        p.name,p.status,tostring(p.onRoad),tostring(p.goalNode),p.gap or -1,
                        if not fallback then "rejected" elseif p.name=="pickup" then "estimate" else "unknown"))
                    if not fallback then
                        rejected = true
                    elseif p.name=="pickup" then
                        p.length = distance(p.origin,p.goal)
                        p.estimate = true
                    end
                elseif not p.length then
                    pending = true
                end
            end
        end
        if rejected then return false end
        if pending then return nil end
        local meters, estimate = assert(probes[1].length), probes[1].estimate
        local trip,tripEstimate = probes[2].length,probes[2].estimate
        host.log("[Yandaxi] route "..world.from.."->"..world.to.." pickup="..
            tostring(math.round(meters)).."m trip="..(if trip then "~"..math.round(trip).."m" else "unknown"))
        world.clearRoutes()
        return meters,estimate,trip,tripEstimate,if trip then "curve" else nil
    end

    function world.clearRoutes()
        for _, p in probes do
            deleteProbe(p)
        end
        table.clear(probes)
        if gps then
            pcall(call, "PATH::_STOP_ROUTE_IN_GPS_SLOT", "i32->", SLOT)
            gps = false
        end
    end

    function world.route(toDestination)
        world.clearRoutes()
        local p = if toDestination then destination else pickup
        gps = call("VISE::_START_GPS_ROUTE", "i32,u32,u32,v3,h->i32", SLOT,0x0490DEB3,0,p.x,p.y,p.z,NO_ENTITY) == 1
        if not gps then host.log("[Yandaxi] GPS start failed: "..(if toDestination then "destination" else "pickup")) end
        return gps
    end

    function world.stopped()
        local speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", cab)
        return speed >= 0 and speed < 0.3
    end

    function world.range(toDestination)
        return distance(position(cab), if toDestination then destination else pickup)
    end

    -- Project on the game thread. The HUD receives only normalized points.
    local bx,by = buffer.create(8),buffer.create(8)
    local function project(x,y,z)
        if call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD","v3,buf,buf->b",x,y,z,bx,by)==true then
            local sx,sy = buffer.readf32(bx,0),buffer.readf32(by,0)
            if sx>=0 and sx<=1 and sy>=0 and sy<=1 then return {x=sx,y=sy} end
        end
        return false
    end

    function world.passengerMarker(range)
        if fare and range<=world.radius then
            local p = position(fare)
            return project(p.x,p.y,p.z+2.2)
        end
        return nil
    end

    local function safePoint(p, sidewalk)
        local b = buffer.create(16)
        -- Keep the outdoor and dry-ground flags even on roads without sidewalks.
        if call("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", p.x,p.y,p.z,true,b,if sidewalk then 13 else 12) ~= true then return false end
        local q = {x=buffer.readf32(b,0), y=buffer.readf32(b,4), z=buffer.readf32(b,8)}
        if call("PATH::IS_POINT_ON_ROAD", "v3->b", q.x,q.y,q.z) == false then return q end
        return false
    end

    local function walk(p)
        local b = buffer.create(0x80)
        buffer.writef32(b,0x08,p.x)
        buffer.writef32(b,0x0C,p.y)
        buffer.writef32(b,0x10,p.z)
        buffer.writef32(b,0x18,1)
        buffer.writei32(b,0x20,15000)
        buffer.writef32(b,0x24,0.6)
        buffer.writef32(b,0x2C,40000)
        buffer.writef32(b,0x58,40000)
        call("TASK::CLEAR_PED_TASKS", "h,b->", fare,false)
        call("TASK::TASK_FOLLOW_NAV_MESH_TO_COORD", "h,sbuf->", fare,b)
    end

    -- Ordinary civilian models from the 1.0.2.1 catalog. Keep casting
    -- independent of offer, chat and tip rolls.
    local models = {
        "0x05FE32FB3876D61D", -- vise-validate: model-hash (a_f_m_aa_corporate_formal_mixed_high_00)
        "0x68C7E4E2F56CE1FC", -- vise-validate: model-hash (a_m_y_aa_hipsterarty_casual_mixed_mid_00)
        "0x99EA21C3B0BE2844", -- vise-validate: model-hash (a_f_o_aa_genpopretireecasual_mixed_mixed_mid_00)
        "0xFD8BE3600D59CC8B", -- vise-validate: model-hash (a_m_m_aa_touristhigh_mixed_mixed_high_00)
        "0x8C3E134C5C6799EE", -- vise-validate: model-hash (a_f_y_aa_hipsterarty_casual_mixed_mid_00)
        "0xBA0D6ADB776DB4E3", -- vise-validate: model-hash (a_m_o_aa_genpopretireecasual_mixed_mixed_mid_00)
        "0x7CA631FEDD1F9B70", -- vise-validate: model-hash (a_f_m_aa_touristhigh_mixed_mixed_high_00)
        "0x37E46824DE0001A9", -- vise-validate: model-hash (a_m_m_aa_corporate_formal_mixed_high_00)
    }
    local cast, stage = 0, nil
    local function unload()
        if stage and stage.loaded then
            pcall(call,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",stage.model)
            stage.loaded = false
        end
    end

    local function clearPath()
        if stage and stage.path then
            pcall(call,"PATH::_NAVMESH_CLEAR_REQUESTED_PATH","i32->b",stage.path)
            stage.path = nil
        end
    end

    local function nextModel(now)
        unload()
        cast = cast%#models+1
        stage.model,stage.requested = models[cast],now
        stage.loaded = pcall(call,"STREAMING::REQUEST_MODEL","u64->",stage.model)
    end

    function world.preparePassenger(replacements)
        stage = {offset=if replacements>0 then replacements+2 else 1, replacing=replacements>0, retry=0}
        nextModel(0)
    end

    local function concealed(q)
        return call("CAMERA::IS_SPHERE_VISIBLE","v3,f32->b",q.x,q.y,q.z+0.9,1.6)==false
    end

    local function pavement(p,strict)
        local q = safePoint(p,strict)
        if q and distance(q,p)<=4 and math.abs(q.z-pickup.z)<=1.5 then return q end
        return nil
    end

    -- The catalog hint points out of the street towards the entrance.
    -- Search along the kerb if the driver can see the waiting spot.
    local offsets = {0,6,-6,11,-11,16,-16}
    local function location(car)
        local hint = stage.hint
        local dx,dy = (hint.x-pickup.x)/3.5,(hint.y-pickup.y)/3.5
        for pass=1,2 do
            for i=1,#offsets do
                local index = (stage.offset+i-2)%#offsets+1
                local t = offsets[index]
                local q = pavement({x=hint.x-dy*t,y=hint.y+dx*t,z=hint.z},pass==1)
                if q and distance(q,pickup)<=19 and distance(q,car)>=5 and concealed(q) then
                    stage.offset = index%#offsets+1
                    return q
                end
            end
        end
        return nil
    end

    -- Navigation is asynchronous. Reject detours around fences, paths
    -- ending on a different level and incomplete waypoint lists.
    local function reachable(id,a,b)
        if not call("PATH::_NAVMESH_REQUESTED_PATH_WAYPOINTS_FOUND","i32->b",id) then return false end
        local n = call("PATH::_NAVMESH_REQUESTED_PATH_NUM_WAYPOINTS","i32->i32",id)
        if n<1 or n>64 then return false end
        local last,length = a,0
        for i=0,n-1 do
            local x,y,z = call("PATH::_NAVMESH_REQUESTED_PATH_WAYPOINT_BY_INDEX","i32,i32->v3",id,i)
            local p = {x=x,y=y,z=z}
            if math.abs(z-a.z)>2 or (i==0 and distance(p,a)>4) then return false end
            length += distance(last,p)
            last = p
        end
        return distance(last,b)<=2 and length<=distance(a,b)+9
    end

    local function plan(player,range,now)
        if range>150 then clearPath() end
        if range>200 or now<stage.retry then return nil end
        if not stage.hint then
            local hint = {x=pickup.wx or pickup.x+3.5,y=pickup.wy or pickup.y,z=pickup.z}
            stage.hint = hint
            stage.wait = pavement(hint,true) or pavement(hint,false)
        end
        if range>150 then return nil end
        local car = position(cab)
        if not stage.path then
            local q = location(car)
            if not q then
                stage.retry=now+0.4
                return nil
            end
            -- Validate the actual walk from a hidden side spot to the waiting
            -- point. If it is unavailable, wait at the reachable side spot.
            local waiting = range>42 and stage.wait and distance(q,stage.wait)>2
            stage.toCab = range<=STOP_RADIUS
            local goal = if waiting then stage.wait elseif stage.toCab then car else pickup
            stage.goal,stage.walking = goal,waiting
            local id = call("PATH::NAVMESH_REQUEST_PATH","h,v3,v3,i32->i32",player,
                q.x,q.y,q.z,goal.x,goal.y,goal.z,1)
            if type(id)~="number" or id<0 then
                stage.retry=now+1.1
                return nil
            end
            stage.path,stage.since,stage.point = id,now,q
        end
        local q,id = stage.point,stage.path
        local status = call("PATH::_NAVMESH_REQUESTED_PATH_QUERY_STATUS","i32->i32",id)
        if status==2 and now-stage.since<5 then return nil end
        local ok = status==1 and reachable(id,q,stage.goal)
        if stage.toCab and distance(stage.goal,car)>3 then ok=false end
        if not stage.toCab and range<=STOP_RADIUS then ok=false end
        clearPath()
        stage.retry=stage.since+1.1
        if ok and concealed(q) and distance(q,car)>=5 then
            stage.wait = if stage.walking then stage.goal else q
            return q
        end
        if not ok then stage.wait=nil end
        return nil
    end

    -- A partial snapshot could make an existing pedestrian look new.
    local function readHandles(set,q,radius)
        call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",q.x,q.y,q.z,radius,set,1)
        local count = call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)
        if type(count)~="number" or count<0 or count>=96 then return nil end
        local handles = {}
        for i=0,count-1 do
            local item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->i32",i,set)
            local ped = call("MISC::_GET_PED_FROM_INDEXED_ITEM","i32->h",item)
            if not ped or ped==NO_ENTITY or not native.handle_valid(ped) then return nil end
            handles[ped]=true
        end
        return handles
    end

    local function closest(q)
        local out = buffer.create(16)
        local found = call("PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",
            q.x,q.y,q.z,3,true,true,out,false,false,false,false)
        if found==false then return nil end
        local ped = buffer.readstring(out,0,16)
        assert(found==true and ped~=NO_ENTITY and native.handle_valid(ped),"invalid closest result")
        return ped
    end

    local function nearbyHandles(q,radius)
        local set = call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
        if type(set)~="number" or set==-1 then return nil end
        local ok,handles = pcall(readHandles,set,q,radius)
        call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
        if not ok or not handles then return nil end
        local found,near = pcall(closest,q)
        if not found then return nil end
        if near then handles[near]=true end
        return handles
    end

    local function queuePassenger(player,range,now)
        if not native.resolve("VISE::_CREATE_PED") then return end
        if not stage.loaded or not call("STREAMING::HAS_MODEL_LOADED","u64->b",stage.model) then
            if now-stage.requested>=5 then nextModel(now) end
            return
        end
        local q = plan(player,range,now)
        if not q then return end
        local before = nearbyHandles(q,24)
        if not before then return end
        for ped in before do
            seenWalkers[ped]=true
            if exists(ped) and distance(position(ped),q)<1.5 then return end
        end
        local heading = math.atan2(q.x-pickup.x,pickup.y-q.y)
        if call("VISE::_CREATE_PED","u64,v3,f32->i32",stage.model,q.x,q.y,q.z,heading)==1 then
            pendingSpawn,q.queued = q,now
            host.log(string.format("[Yandaxi] pickup %d queued %s at %.1f %.1f %.1f range=%.1f replacement=%s",
                world.from,stage.model,q.x,q.y,q.z,range,tostring(stage.replacing)))
        else
            stage.retry=now+2
            nextModel(now)
        end
    end

    local function optionalFlag(name,ped)
        local ok,value = pcall(call,name,"h->b",ped)
        return ok and value==true
    end

    local function eligible(ped,player)
        return ped ~= player and exists(ped)
            and call("ENTITY::IS_ENTITY_A_PED", "h->b", ped) == true
            and call("PED::IS_PED_HUMAN", "h->b", ped) == true
            and call("PED::IS_PED_A_PLAYER", "h->b", ped) == false
            and call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", ped) == false
            and call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped,true) == false
            and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)==false
            and not optionalFlag("PED::IS_PED_RAGDOLL",ped)
            and not optionalFlag("PED::IS_PED_SWIMMING",ped)
    end

    -- The script API returns a queue acknowledgement, never a ped handle.
    -- Only a unique new arrival at our request point may become a fare.
    local function arrival(player)
        local q = pendingSpawn
        if q.ambiguous then return nil end
        local after = nearbyHandles(q,24)
        if not after then return nil end
        local match
        for ped in after do
            if seenWalkers[ped] then continue end
            if not exists(ped) then return nil end
            local p = position(ped)
            if distance(p,q)>1.5 or not eligible(ped,player)
                or not call("PED::IS_PED_ON_FOOT","h->b",ped)
                or string.upper((call("ENTITY::GET_ENTITY_MODEL","h->u64",ped)))~=string.upper(stage.model) then
                seenWalkers[ped]=true
                continue
            end
            if math.abs(p.z-pickup.z)>1.8 or call("PATH::IS_POINT_ON_ROAD","v3->b",p.x,p.y,p.z)~=false then continue end
            if match or (q.match and q.match~=ped) then
                q.ambiguous=true
                host.log("[Yandaxi] ambiguous spawn at pickup "..world.from)
                return nil
            end
            match,q.match=ped,ped
        end
        return match
    end

    local function pollPassenger(player,range,now)
        if not pendingSpawn then queuePassenger(player,range,now) end
        if not pendingSpawn then return false end
        local ped = arrival(player)
        if not ped then return false end
        if call("ENTITY::IS_ENTITY_VISIBLE","h->b",ped)~=true then
            if not concealed(position(ped)) then return false end
            call("ENTITY::SET_ENTITY_VISIBLE","h,b->",ped,true)
            if not call("ENTITY::IS_ENTITY_VISIBLE","h->b",ped) then return false end
        end
        -- Track the handle through setup so an exception cannot orphan it.
        fare=ped
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",ped,true,false)
        if call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",ped)~=true then
            fare=nil
            return false
        end
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", fare,true)
        seenWalkers[ped]=true
        pendingSpawn=nil
        unload()
        host.log("[Yandaxi] passenger confirmed at pickup "..world.from)
        return true
    end

    function world.stagePassenger(player,range,now)
        if fare then return true,false end
        -- A late unrelated pedestrian must not satisfy a stale request.
        if pendingSpawn and (now-pendingSpawn.queued>10 or range>200) then
            host.log("[Yandaxi] unconfirmed passenger at pickup "..world.from)
            return false,true
        end
        local ok,result = pcall(pollPassenger,player,range,now)
        if not ok then
            if fare then
                host.log("[Yandaxi] passenger setup failed: "..tostring(result))
                return false,true
            end
            clearPath()
            stage.retry=now+2
            if not stage.logged then
                host.log("[Yandaxi] passenger preparation failed: "..tostring(result))
                stage.logged=true
            end
        end
        return fare~=nil,false
    end

    function world.waitForCab(player,range)
        if range<=42 then
            if stage.activity=="face" then return end
            if stage.activity then call("TASK::CLEAR_PED_TASKS","h,b->",fare,false) end
            stage.activity="face"
            local turned = pcall(call,"TASK::TASK_TURN_PED_TO_FACE_ENTITY","h,h,i32,f32,f32,f32->",
                fare,player,-1,-1.0,-1.0,-1.0)
            if not turned then call("TASK::TASK_STAND_STILL","h,i32->",fare,-1) end
        elseif stage.activity~="idle" and stage.activity~="face" then
            if distance(position(fare),stage.wait)>2 then
                if not stage.activity then
                    stage.activity="walk"
                    walk(stage.wait)
                end
                return
            end
            stage.activity="idle"
            local scenario = if cast%2==0 then 0xC6315488 else 0xA98783F1
            if not pcall(call,"TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",
                fare,scenario,-1,true,0,0.0,false) then
                call("TASK::TASK_STAND_STILL","h,i32->",fare,-1)
            end
        end
    end

    function world.boardEvent(event,elapsed,seat)
        host.log(string.format("[Yandaxi] pickup %d %s elapsed=%.2f seat=%s",
            world.from,event,elapsed,tostring(seat)))
    end

    function world.alive()
        return exists(fare) and call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", fare,true) == false
    end

    function world.passengerSeat(preferred)
        if preferred==nil or call("PED::IS_PED_SITTING_IN_VEHICLE", "h,h->b", fare,cab) ~= true then return nil end
        -- A delayed entry may finish in a different passenger seat.
        if call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", cab,preferred) == fare then return preferred end
        for seat=0,capacity-1 do
            if seat~=preferred and call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", cab,seat) == fare then
                return seat
            end
        end
        return nil
    end

    function world.entering()
        return optionalFlag("PED::IS_PED_GETTING_INTO_A_VEHICLE",fare)
    end

    function world.clearOfVehicles()
        return call("PED::IS_PED_IN_VEHICLE", "h,h,b->b", fare,cab,false) == false
            and call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", fare,false,false,false) == false
    end

    function world.outside()
        return world.clearOfVehicles() and call("PED::IS_PED_ON_FOOT", "h->b", fare) == true
    end

    local function side()
        local a,b = position(cab), position(fare)
        local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", cab)
        return if (b.x-a.x)*fy - (b.y-a.y)*fx < 0 then 1 else 2
    end

    function world.choose(previous)
        local near = side()
        local order = if frontFirst then {0,near,3-near} else {near,3-near,0}
        for _,seat in order do
            if seat~=previous and free(seat) then return seat end
        end
        if previous~=nil and free(previous) then return previous end
        return nil
    end

    -- Approach the chosen passenger door on foot (including a change of side).
    -- The VISE sbuf layout is the one used by ober_walk.nav on 1.0.2.1.
    local function door(seat)
        local c = position(cab)
        local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", cab)
        local k = if seat == 1 then -1.9 else 1.9
        local offset = if seat==0 then 0.6 else -0.7
        return {x=c.x+fy*k+fx*offset, y=c.y-fx*k+fy*offset, z=c.z}
    end

    function world.approach(seat)
        walk(door(seat))
    end

    function world.gap(seat)
        return distance(position(fare),door(seat))
    end

    function world.enter(seat)
        -- Never start front entry from the driver's side.
        local entrySide = if seat==0 then 2 else seat
        if not free(seat) or side()~=entrySide then return false end
        call("TASK::CLEAR_PED_TASKS", "h,b->", fare,false)
        call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", fare,cab,world.entryTimeout*1000,seat,1.0,0)
        return true
    end

    function world.leave()
        if exists(cab) and world.stopped() and call("PED::IS_PED_IN_VEHICLE", "h,h,b->b", fare,cab,false) == true then
            call("TASK::TASK_LEAVE_VEHICLE", "h,h,i32,u64,u64,u64,i32->", fare,cab,0,0,0,0,0)
            return true
        end
        return false
    end

    function world.inCab()
        return exists(cab) and world.alive() and not world.outside()
    end

    function world.releasePassenger()
        clearPath()
        unload()
        local waiting = stage and stage.activity=="idle"
        stage=nil
        local ped = fare
        fare, pendingSpawn = nil,nil
        if ped and exists(ped) then
            local ok, walking = pcall(call, "PED::IS_PED_ON_FOOT", "h->b", ped)
            if waiting or (ok and walking == true) then
                pcall(call, "TASK::CLEAR_PED_TASKS", "h,b->", ped,false)
            end
            pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped,false)
            local h = buffer.create(16)
            buffer.writestring(h,0,ped)
            local released, err = pcall(call, "ENTITY::SET_PED_AS_NO_LONGER_NEEDED", "buf->", h)
            if not released then host.log("[Yandaxi] release: " .. tostring(err)) end
        end
    end

    function world.release()
        table.clear(seenWalkers)
        cab, bucket = nil, nil
        pickup, destination, comfort, demand = nil,nil,nil,nil
        world.clearRoutes()
        world.releasePassenger()
    end

    -- Once a save has changed, handles (including simulated path IDs) may have
    -- been reassigned. Only our reserved GPS slot is independent of the world.
    function world.forget()
        unload()
        stage=nil
        table.clear(seenWalkers)
        table.clear(probes)
        cab, fare, bucket, pendingSpawn = nil, nil, nil, nil
        pickup, destination, comfort, demand = nil,nil,nil,nil
        searches = 0
        world.clearRoutes()
    end
    return world
end

return Game
