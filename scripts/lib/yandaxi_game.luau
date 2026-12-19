-- VISE, build 1.0.2.1. Called on the script thread only.
-- Adapted from Ober Driver 0daacc6 (MIT, see media/yandaxi/Ober-LICENSE.txt).
local Game = {}
local STOP_RADIUS = 16
local CURVE_STEPS, MAX_LENGTH, MAX_GAP = 48, 30000, 50
local SLOT, NO_ENTITY = 3, string.rep("\0", 16)
local BANK, WALLET, LIMIT = 0x545AA73A, 0x96F2DE61, 999999999
local required = {
    "PED::IS_PED_READY_TO_RENDER", "VISE::_REQUEST_MODEL_OUTFIT", "MISC::_RELEASE_OUTFIT_REQUEST", "MISC::_HAS_OUTFIT_REQUEST_LOADED",
    "INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "ENTITY::RESET_ENTITY_ALPHA",
    "ENTITY::SET_ENTITY_VISIBLE",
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
    local call: (...any) -> ...any = native.call
    local world = {radius=STOP_RADIUS, entryTimeout=15, experimental=false}
    local probes: {{id:number?,name:string,origin:any,goal:any,target:any,start:any?,onRoad:boolean,
        goalNode:boolean,status:string?,length:number?,gap:number?,badStart:boolean?,badEnd:boolean?,
        estimate:boolean?,retried:boolean?}} = {}
    local gps = false
    local cab, fare, bucket
    local comfort, demand
    local searches = 0
    local capacity, bike, single = 0, false, false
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

    local function occupantAt(seat)
        local ped = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",cab,seat)
        if ped and ped~=NO_ENTITY and native.handle_valid(ped) then return ped end
        return nil
    end

    function world.takenByOther(seat)
        local ped = occupantAt(seat)
        return ped~=nil and ped~=fare
    end

    local function free(seat)
        if seat<0 or seat>=capacity then return false end
        -- Only with exactly one passenger can "any passenger" (-2) identify seat 0.
        local vacant = call("VEHICLE::IS_VEHICLE_SEAT_FREE", "h,i32->b", cab, seat)
        if vacant~=true and not (single and vacant==false
            and call("VEHICLE::IS_VEHICLE_SEAT_FREE", "h,i32->b", cab, -2)==true) then return false end
        local direct = call("VEHICLE::IS_SEAT_WARP_ONLY", "h,i32->b", cab, seat)
        if occupantAt(seat) then return false end
        if direct==false then return true end
        if direct==true and seat==0 and single and native.resolve("TASK::TASK_WARP_PED_INTO_VEHICLE") then
            return true,true
        end
        return false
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
        -- Use only existing ambient contexts. A voice may lack any of these.
        impact={0xE49E566B,0x26EE6CFC},
        waiting={0xD24FF087},
        protest={0x26EE6CFC,0xE49E566B},
        thanks={0x697B520F},
        goodbye={0x9AE2B3FC},
    }
    function world.say(line)
        if line~="hello" then
            local playing = optional("AUDIO::_GET_PLAYING_SPEECH_CONTEXT","h->u32",fare)
            if playing and playing~=0 then return false end
        end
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

    function world.hasFreeSeat(seat)
        if seat~=nil then return free(seat) end
        return free(0) or free(1) or free(2)
    end

    function world.check(player, requireSeat, allowWalk)
        if not exists(player) or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", player, true) ~= false then return "driver" end
        if call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player) ~= 0 then return "wanted" end
        local current = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", player, false)
        local away = false
        if allowWalk and cab then
            if not exists(cab) then return "damage" end
            if current~=cab and current~=NO_ENTITY and exists(current) then return "driver" end
            local driver = occupantAt(-1)
            if driver and driver~=player then return "driver" end
            away = current~=cab or driver~=player
            current = cab
        elseif not exists(current) or (cab and cab ~= current)
            or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", current, -1) ~= player then return "driver" end
        if call("ENTITY::IS_ENTITY_DEAD", "h->b", current) ~= false
            or call("VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", current, false, false) ~= true then return "damage" end
        if not cab then
            local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", current)
            bike = call("VEHICLE::IS_THIS_MODEL_A_CAR", "u64->b", model) ~= true
            if bike and (not native.resolve("VEHICLE::IS_THIS_MODEL_A_BIKE")
                or not native.resolve("VEHICLE::IS_THIS_MODEL_A_BICYCLE")
                or call("VEHICLE::IS_THIS_MODEL_A_BIKE","u64->b",model)~=true
                or call("VEHICLE::IS_THIS_MODEL_A_BICYCLE","u64->b",model)~=false) then return "vehicle" end
            local count:any = call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", current)
            if type(count)~="number" or count<1 then return "vehicle" end
            single = count==1
            capacity = if bike then 1 else math.min(count,3)
            cab = current
            comfort = if world.experimental then classify(model) else nil
        end
        if requireSeat and not world.hasFreeSeat() then return "full" end
        if away then return "away" end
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

    -- Sample only on transitions. A changed save can reuse old cab handles.
    function world.rideEvent(event,phase,seat,details,unsafe)
        local posText, speedText = "?", "?"
        local checked, valid = false, false
        if not unsafe then checked, valid = pcall(exists,cab) end
        if checked and valid then
            local ok, coords = pcall(function()
                local p = position(cab)
                return string.format("%.1f,%.1f,%.1f",p.x,p.y,p.z)
            end)
            if ok then posText = coords end
            local got, speed = pcall(call,"ENTITY::GET_ENTITY_SPEED","h->f32",cab)
            if got and type(speed)=="number" then speedText = string.format("%.2f",speed) end
        end
        if checked and valid and fare and (event=="seat_missing" or event=="seat_found" or event=="cancel") then
            local ok, state = pcall(function()
                if not exists(fare) then return "gone" end
                return string.format("inCab=%s onFoot=%s occupant=%s owned=%s",
                    tostring(call("PED::IS_PED_IN_VEHICLE","h,h,b->b",fare,cab,false)),
                    tostring(call("PED::IS_PED_ON_FOOT","h->b",fare)),
                    tostring(seat~=nil and occupantAt(seat)==fare),
                    tostring(call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",fare)))
            end)
            if ok then details ..= " "..state end
        end
        host.log(string.format("[Yandaxi] ride %s %s phase=%s route=%s->%s seat=%s pos=%s mps=%s",
            event,details,phase,tostring(world.from),tostring(world.to),tostring(seat),posText,speedText))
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
        -- The boolean also enforces a sidewalk on 1.0.2.1, even with flag 12.
        -- Keep the outdoor and dry-ground flags even on roads without sidewalks.
        if call("PATH::GET_SAFE_COORD_FOR_PED", "v3,b,buf,i32->b", p.x,p.y,p.z,sidewalk,b,if sidewalk then 13 else 12) ~= true then return false end
        local q = {x=buffer.readf32(b,0), y=buffer.readf32(b,4), z=buffer.readf32(b,8)}
        if call("PATH::IS_POINT_ON_ROAD", "v3->b", q.x,q.y,q.z) == false then return q end
        return false
    end

    -- Keep cosmetic choices out of the dispatch, cast and payment RNG.
    local manner, approachSpeed = 0, nil
    local function nextManner()
        manner=optional("MISC::GET_GAME_TIMER","->i32") or (manner+1)
        return manner
    end
    local function pace()
        local rain = optional("MISC::GET_RAIN_LEVEL","->f32")
        if not rain or not (rain>=0 and rain<=1) then return 1 end
        local roll = math.floor(nextManner()/3)%10
        if roll < (if rain>=0.2 then 7 else 2) then return 1.45 end
        return if roll<8 then 1.15 else 1
    end

    local function walk(p, purpose)
        -- Only the walk to the door varies. Keep its speed through a reroute.
        if not purpose and not approachSpeed then approachSpeed=pace() end
        local b = buffer.create(0x80)
        buffer.writef32(b,0x08,p.x)
        buffer.writef32(b,0x0C,p.y)
        buffer.writef32(b,0x10,p.z)
        buffer.writef32(b,0x18,if purpose then 1 else approachSpeed)
        buffer.writei32(b,0x20,if purpose=="depart" then 6000 else 15000)
        buffer.writef32(b,0x24,0.6)
        buffer.writef32(b,0x2C,40000)
        buffer.writef32(b,0x58,40000)
        if purpose~="depart" then call("TASK::CLEAR_PED_TASKS", "h,b->", fare,false) end
        call("TASK::TASK_FOLLOW_NAV_MESH_TO_COORD", "h,sbuf->", fare,b)
    end

    -- VISE 0.7.1 creates a hidden ped without clothes. Only submit
    -- requests for a model whose matching outfit is already available.
    -- City.5 STYLE samples (1.0.2.1): GET_ENTITY_MODEL and
    -- _GET_EQUIPPED_OUTFIT_FOR_PED on the same visible, non-mission human.
    -- Names checked against VISE 0.7.1 ped_catalog_data.hpp. Outfit IDs can
    -- be shared across models, but the clothes they load are model-specific.
    local models = {
        {"0x1D63DA0DCFA98A51", 0xEA5E0F7A}, -- vise-validate: model-hash (a_f_x_aa_trailerpark_mixed_mixed_low_00)
        {"0x6F4A92E77592F563", 0xD19CE11C, "office"}, -- vise-validate: model-hash (a_m_x_aa_genpop_casual_mixed_mid_00)
        {"0x359C45C3DC9C9E9C", 0x6B1A931D, "office"}, -- vise-validate: model-hash (a_f_x_aa_genpop_casual_mixed_mid_00)
        {"0xBC385C3D47EC9E43", 0xE7640CAA}, -- vise-validate: model-hash (a_m_x_aa_genpoprural_mixed_mixed_mid_00)
        {"0x3586DA97ECCB1157", 0x3F4D392B}, -- vise-validate: model-hash (a_f_x_aa_genpoprural_mixed_mixed_mid_00)
        {"0xD224E0DA84676162", 0x8CBF576E}, -- vise-validate: model-hash (a_m_x_aa_urbanredneck_mixed_mixed_mid_00)
        {"0x2C78F1C4056EE13E", 0xC6E0CD20}, -- vise-validate: model-hash (a_f_o_aa_genpopruralretiree_mixed_mixed_mid_00)
        {"0x964E50D3F75B1144", 0x3EBC3B59}, -- vise-validate: model-hash (a_m_x_aa_trailerpark_mixed_mixed_low_00)
        {"0xAC9A0A25B567AAB7", 0xCE8DD7BA}, -- vise-validate: model-hash (a_f_x_aa_genpopbasic_mixed_mixed_low_00)
        {"0x7A6604249727B63F", 0x6B1A931D, "coast"}, -- vise-validate: model-hash (a_m_x_aa_tourist_casual_mixed_low_00)
        {"0x41888B07BD8B3031", 0x3EBC3B59, "coast"}, -- vise-validate: model-hash (a_f_x_aa_activewearmature_sexy_mixed_high_00)
        {"0x508FB07AF4A65DF1", 0xEA5E0F7A}, -- vise-validate: model-hash (a_m_o_aa_genpopruralretiree_mixed_mixed_mid_00)
        {"0x26C09D3DBE732A9C", 0xCE8DD7BA, "office"}, -- vise-validate: model-hash (a_f_x_aa_wealthymansion_casual_mixed_mid_00)
        {"0xA408011B02B9EB48", 0xAA168298}, -- vise-validate: model-hash (a_m_x_aa_genpoprural_mixed_mixed_low_00)
        {"0xBD1DF3B1DC9F99DF", 0x1B387452}, -- vise-validate: model-hash (a_f_x_aa_urbanredneck_mixed_mixed_mid_00)
        {"0x32F1634AE46FB05C", 0x4A2A516D}, -- vise-validate: model-hash (a_m_x_aa_partyredneck_mixed_mixed_mid_00)
        {"0x64F175AFDB0E25AD", 0xAB2E90FC}, -- vise-validate: model-hash (a_f_x_aa_partyredneck_mixed_mixed_mid_00)
        {"0x571CB5EC54825BA3", 0x1B387452}, -- vise-validate: model-hash (a_m_x_aa_genpopbasic_mixed_mixed_low_00)
        {"0x71AC77A32783D779", 0x5B4BF3B0}, -- vise-validate: model-hash (a_f_x_aa_genpoppoorrural_mixed_mixed_low_00)
        {"0x0A9C6CB85D6DCE81", 0xE6B50A84, "industrial"}, -- vise-validate: model-hash (s_m_x_aa_warehouseworker_00)
        {"0x1C05EF405FEA8E1E", 0xC3CF4581}, -- vise-validate: model-hash (s_f_x_aa_shopkeepershoestafflow_00)
        {"0x562F1C8B273BBE42", 0x30799ED4, "industrial"}, -- vise-validate: model-hash (s_m_x_aa_contractor_00)
        {"0x2F792E16FB6D07AE", 0xC3CF4581}, -- vise-validate: model-hash (s_f_x_aa_shopliquorlow_00)
        {"0xE6903E92ED64AC62", 0xAB2E90FC, "industrial"}, -- vise-validate: model-hash (s_m_x_aa_deliverydriverindependent_00)
    }
    -- Pickup labels from yandaxi_places. Prefer tourist/active wear by
    -- the water, casual daywear at offices and workwear around warehouses.
    local pickupStyle = {
        [2]="coast", [39]="coast", [123]="coast", [230]="coast", [244]="coast", [307]="coast",
        [18]="office", [22]="office", [91]="office", [152]="office", [164]="office",
        [246]="office", [262]="office",
        [4]="industrial", [69]="industrial", [74]="industrial", [212]="industrial", [304]="industrial",
    }
    local cast, rotation = 0, 0
    local recentCast = {}
    local castOrder, preferred, choice
    local stage: any

    local function startCast()
        castOrder,choice={},0
        local last, matches = {}, {}
        for i,index in recentCast do last[index]=i end
        local style = pickupStyle[pickup.label]
        for offset=1,#models do
            local index=(rotation+offset-1)%#models+1
            if last[index] then continue end
            local matching=style and models[index][3]==style
            table.insert(if matching then matches else castOrder,index)
        end
        -- Give one matching look first try, then use the regular rotation.
        -- Further matches still outrank everyone who boarded recently.
        preferred=matches[1]
        if preferred then table.insert(castOrder,1,preferred) end
        for i=2,#matches do table.insert(castOrder,matches[i]) end
        -- If the pool shrinks, relax oldest first, using the last occurrence
        -- of a face that already had to repeat.
        for i,index in recentCast do
            if last[index]==i then table.insert(castOrder,index) end
        end
    end

    local function unload()
        if stage and stage.loaded then
            pcall(call,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",stage.model)
            stage.loaded = false
        end
    end

    local function releaseLook()
        if stage and stage.outfit then
            pcall(call,"MISC::_RELEASE_OUTFIT_REQUEST","h->",stage.outfit)
            stage.outfit=nil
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
        releaseLook()
        -- A zero handle is a definitive refusal. Try the next pair in
        -- this tick, bounded by one pass even if the whole catalog fails.
        for _=1,#castOrder do
            choice=choice%#castOrder+1
            cast=castOrder[choice]
            if cast~=preferred then rotation=cast end
            local model,outfit=unpack(models[cast])
            stage.model,stage.requested=model,now
            stage.loaded=pcall(call,"STREAMING::REQUEST_MODEL","u64->",model)
            local ok,h=pcall(call,"VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",model,outfit)
            if ok and h and h~=NO_ENTITY and native.handle_valid(h) then
                stage.outfit=h
                return
            end
            unload()
            if not ok and cast~=preferred then return end
        end
    end

    local function status(reason)
        if stage.reason~=reason then
            stage.reason=reason
            if not stage.reported[reason] then
                stage.reported[reason]=true
                host.log("[Yandaxi] pickup "..world.from.." waiting: "..reason)
            end
        end
        return nil
    end

    local function concealed(q)
        return call("CAMERA::IS_SPHERE_VISIBLE","v3,f32->b",q.x,q.y,q.z+0.9,1.6)==false
    end

    local function pavement(p,strict)
        local q = safePoint(p,strict)
        if q and distance(q,p)<=5 and math.abs(q.z-pickup.z)<=1.5 then return q end
        return nil
    end

    -- First try the entrance side, then both directions along the kerb.
    -- If the entire frontage is in shot, check the opposite pavement too.
    local offsets = {0,6,-6,11,-11,16,-16,21,-21}
    local function location(car,early)
        local hint = stage.hint
        local dx,dy = (hint.x-pickup.x)/3.5,(hint.y-pickup.y)/3.5
        local reason = "no outdoor ground"
        for pass=1,if early then 1 else 2 do
            for i=1,#offsets do
                local index = (stage.offset+i-2)%#offsets+1
                local t = offsets[index]
                local side = if stage.opposite then -6 else 3.5
                local q = pavement({x=pickup.x+dx*side-dy*t,y=pickup.y+dy*side+dx*t,z=hint.z},pass==1)
                if q and distance(q,pickup)<=24 and distance(q,car)>=4 then
                    if concealed(q) then
                        stage.offset = index%#offsets+1
                        return q
                    end
                    reason="camera"
                end
            end
        end
        stage.opposite=not stage.opposite
        return status(reason)
    end

    -- The solver can omit the origin, including a one-point direct walk.
    -- Count the omitted leg in full instead of rejecting its first waypoint.
    local function reachable(id,a,b)
        if not call("PATH::_NAVMESH_REQUESTED_PATH_WAYPOINTS_FOUND","i32->b",id) then return status("no footpath") end
        local n = call("PATH::_NAVMESH_REQUESTED_PATH_NUM_WAYPOINTS","i32->i32",id)
        if n<1 or n>64 then return status("invalid waypoint count") end
        local last,length = a,0
        for i=0,n-1 do
            local x,y,z = call("PATH::_NAVMESH_REQUESTED_PATH_WAYPOINT_BY_INDEX","i32,i32->v3",id,i)
            local p = {x=x,y=y,z=z}
            if math.abs(z-pickup.z)>2 then return status("different level") end
            length += distance(last,p)
            last = p
        end
        if not (math.abs(last.z-b.z)<=1.5 and distance(last,b)<=3 and length+distance(last,b)<=distance(a,b)+9) then
            return status("walk detour or endpoint")
        end
        return true
    end

    local function sideOf(b)
        local a = position(cab)
        local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", cab)
        return if (b.x-a.x)*fy - (b.y-a.y)*fx < 0 then 1 else 2
    end

    local function choose(near,previous,failed)
        -- A van can report a free rear seat with no usable door on that side.
        for _,seat in {0,near,3-near} do
            if seat~=previous and seat~=failed and free(seat) then return seat end
        end
        if previous~=nil and previous~=failed and free(previous) then return previous end
        return nil
    end

    -- Approach the chosen passenger door on foot (including a change of side).
    -- The VISE sbuf layout is the one used by ober_walk.nav on 1.0.2.1.
    local function door(seat,from)
        local c = position(cab)
        local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", cab)
        local k = if seat==1 then -1.9 else 1.9
        if bike then k = if (from.x-c.x)*fy - (from.y-c.y)*fx < 0 then -1.1 else 1.1 end
        local offset = if bike then -0.55 elseif seat==0 then 0.6 else -0.7
        return {x=c.x+fy*k+fx*offset, y=c.y-fx*k+fy*offset, z=c.z}
    end

    -- Early termination needs a nearby dry, off-road place on the exit side.
    -- Normal destination stops continue to use the catalog's validated kerb.
    function world.earlyKerb(seat)
        if seat==nil or not world.stopped() then return false end
        local p = door(seat,position(fare))
        local q = safePoint(p,true) or safePoint(p,false)
        if not q or distance(q,p)>3.5 or math.abs(q.z-p.z)>1.25 then return false end
        local c = position(cab)
        if (q.x-c.x)*(p.x-c.x)+(q.y-c.y)*(p.y-c.y)>0 then return c end
        return false
    end

    function world.atKerb(point)
        return world.stopped() and distance(position(cab),point)<=2
    end

    -- A request for collision doesn't move the streaming focus or pin a region.
    -- Outside the original radius wait for a loaded mesh and a verified path.
    local EARLY_RADIUS = 280
    local function meshReady(p,radius)
        local ok,ready = pcall(call,"PATH::IS_NAVMESH_LOADED_IN_AREA","v3,v3->b",
            p.x-radius,p.y-radius,p.z-3,p.x+radius,p.y+radius,p.z+3)
        return ok and ready==true
    end

    local function plan(player,range,now)
        local early = range>150
        if range>(if stage.distant then EARLY_RADIUS else 200) then
            clearPath()
            return status("approaching")
        end
        -- Don't carry a distant probe's backoff or failed pavement hint into
        -- the original pickup window when the driver closes the gap quickly.
        if stage.early~=nil and stage.early~=early then
            clearPath()
            stage.hint,stage.retry,stage.opposite=nil,0,false
            if stage.distant then stage.offset=1 end
        end
        stage.early=early
        if now<stage.retry then return nil end
        if early and stage.distant and now>=stage.collision then
            stage.collision=now+1
            pcall(call,"STREAMING::REQUEST_COLLISION_AT_COORD","v3->",pickup.x,pickup.y,pickup.z)
        end
        local loaded = not early or (stage.distant and meshReady(pickup,24))
        -- Keep the original 200 m kerb probe. Farther out even sampling
        -- ground must wait for the streaming acknowledgement.
        if not stage.hint and (loaded or range<=200) then
            local hint = {x=pickup.wx or pickup.x+3.5,y=pickup.wy or pickup.y,z=pickup.z}
            stage.hint = hint
            stage.wait = pavement(hint,true)
            if not stage.wait and not early then stage.wait=pavement(hint,false) end
        end
        if not loaded then
            clearPath()
            stage.retry=now+0.4
            return status("navmesh streaming")
        end
        local car = position(cab)
        if not stage.path then
            local q = location(car,early)
            if not q then
                stage.retry=now+0.4
                return nil
            end
            local waiting = range>42 and stage.wait and distance(q,stage.wait)>2 and not stage.opposite
            stage.toCab = range<=STOP_RADIUS
            stage.car = car
            local target = if waiting then stage.wait else pickup
            if stage.toCab then
                local seat = choose(sideOf(q),stage.blockedDoor,nil)
                if seat==nil then return status("no free door") end
                stage.pathSeat=seat
                target=door(seat,q)
            else
                stage.pathSeat,stage.blockedDoor=nil,nil
            end
            stage.target,stage.walking = target,waiting
            local id = call("PATH::NAVMESH_REQUEST_PATH","h,v3,v3,i32->i32",player,
                q.x,q.y,q.z,target.x,target.y,target.z,1)
            if type(id)~="number" or id<0 then
                stage.retry=now+1.1
                return status("path request refused")
            end
            stage.path,stage.since,stage.point = id,now,q
        end
        local q,id = stage.point,stage.path
        local state = call("PATH::_NAVMESH_REQUESTED_PATH_QUERY_STATUS","i32->i32",id)
        if state==2 and now-stage.since<2 then return status("path pending") end
        local ok = state==1 and reachable(id,q,stage.target)
        clearPath()
        stage.retry=stage.since+1.1
        if not ok then
            stage.blockedDoor=stage.pathSeat
            if state~=1 then status("path unavailable") end
            stage.wait=nil
            stage.opposite=not stage.opposite
            return nil
        end
        if stage.toCab~=(range<=STOP_RADIUS) or (stage.toCab and distance(stage.car,car)>3) then return status("cab moved") end
        if not concealed(q) or distance(q,car)<4 then return status("camera or cab moved") end
        stage.wait = if stage.walking then stage.target else q
        return q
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
            if not ped or ped==NO_ENTITY or not native.handle_valid(ped) then
                return nil
            end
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

    local function optionalFlag(name,ped)
        local ok,value = pcall(call,name,"h->b",ped)
        return ok and value==true
    end

    local function eligible(ped,player)
        return ped ~= player and exists(ped)
            and call("ENTITY::IS_ENTITY_A_PED", "h->b", ped) == true
            and call("PED::IS_PED_HUMAN", "h->b", ped) == true
            and call("PED::IS_PED_A_PLAYER", "h->b", ped) == false
            and call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", ped) == true
            and call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped,true) == false
            and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)==false
            and not optionalFlag("PED::IS_PED_RAGDOLL",ped)
            and not optionalFlag("PED::IS_PED_SWIMMING",ped)
    end

    function world.preparePassenger(replacements)
        local range = world.range(false)
        approachSpeed=nil
        stage = {offset=if replacements>0 then replacements+2 else 1, replacing=replacements>0,
            distant=replacements==0 and range>150,collision=0,retry=0,reported={}}
        if replacements==0 or not castOrder then startCast() end
        nextModel(0)
        host.log(string.format("[Yandaxi] pickup %d preparing %s outfit=%s range=%.1f",world.from,
            stage.model,tostring(stage.outfit~=nil),range))
    end

    local function outfitReady()
        if not stage.outfit then return false end
        -- A failed poll must still let the streaming timeout advance.
        local ok,ready=pcall(call,"MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",stage.outfit)
        return ok and ready==true
    end

    local function queuePassenger(player,range,now)
        if not native.resolve("VISE::_CREATE_PED") then return status("create unavailable") end
        if not outfitReady() then
            local reason=if stage.outfit then "outfit streaming" else "outfit unavailable"
            -- A location preference gets the same one-second grace as
            -- nearby model streaming, never a second full streaming wait.
            local timeout=if not stage.outfit then 0.5 elseif cast==preferred then 1 else 5
            if now-stage.requested>=timeout then nextModel(now) end
            return status(reason)
        end
        if not stage.loaded or not call("STREAMING::HAS_MODEL_LOADED","u64->b",stage.model) then
            -- VISE also requests the model itself. Do not lose the entire
            -- pickup waiting for a streaming acknowledgement near the kerb.
            if range>150 or now-stage.requested<1 then
                if now-stage.requested>=5 then nextModel(now) end
                return status("model streaming")
            end
        end
        local q = plan(player,range,now)
        if not q then return nil end
        local before = nearbyHandles(q,24)
        if not before then return status("incomplete snapshot") end
        for ped in before do
            seenWalkers[ped]=true
            if exists(ped) and distance(position(ped),q)<1.5 then return status("spot occupied") end
        end
        local heading = math.atan2(q.x-pickup.x,pickup.y-q.y)
        if call("VISE::_CREATE_PED","u64,v3,f32->i32",stage.model,q.x,q.y,q.z,heading)==1 then
            pendingSpawn,q.queued,q.model = q,now,stage.model
            host.log(string.format("[Yandaxi] pickup %d queued %s at %.1f %.1f %.1f range=%.1f replacement=%s",
                world.from,stage.model,q.x,q.y,q.z,range,tostring(stage.replacing)))
        else
            stage.retry=now+2
            nextModel(now)
            return status("create refused")
        end
        return nil
    end

    -- Identify first, then wait for the ped to finish streaming. A new
    -- invisible ped can temporarily fail the human and on-foot checks.
    local function arrival(player)
        local q = pendingSpawn
        if q.ambiguous then return nil end
        local after = nearbyHandles(q,24)
        if not after then return status("incomplete arrival snapshot") end
        local match
        for ped in after do
            if seenWalkers[ped] or ped==player or not exists(ped) then continue end
            local p = position(ped)
            -- VISE 0.7.1 produces an invisible mission ped at the requested
            -- coordinates. Never acquire a visible passer-by with the same model.
            if (p.x-q.x)^2+(p.y-q.y)^2>1 or math.abs(p.z-q.z)>1.5
                or call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)~=false
                or call("PED::IS_PED_A_PLAYER","h->b",ped)~=false
                or call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",ped)~=true
                or (stage.dressed~=ped and call("ENTITY::IS_ENTITY_VISIBLE","h->b",ped)~=false) then
                seenWalkers[ped]=true
                continue
            end
            local model = call("ENTITY::GET_ENTITY_MODEL","h->u64",ped)
            if type(model)~="string" or #model~=18 or not string.match(model,"^0[xX]%x+$")
                or string.upper(model)=="0X0000000000000000" then
                q.unknown=q.unknown or {}
                q.unknown[ped]=true
                continue
            end
            if q.unknown then q.unknown[ped]=nil end
            if string.upper(model)~=string.upper(stage.model) then
                seenWalkers[ped]=true
                continue
            end
            if match or (q.match and q.match~=ped) then
                q.ambiguous=true
                return status("ambiguous spawn")
            end
            match=ped
        end
        if q.unknown and next(q.unknown) then return status("unresolved model") end
        q.match=match or q.match
        if not match then return status("no new matching model") end
        if not eligible(match,player) then return status("ped not ready") end
        local p=position(match)
        if call("PATH::IS_POINT_ON_ROAD","v3->b",p.x,p.y,p.z)~=false then return status("ped on road") end
        return match
    end

    local function dress(ped)
        local visible = call("ENTITY::IS_ENTITY_VISIBLE","h->b",ped)==true
        if not stage.dressed then
            if visible then return status("unexpected visible ped") end
            if not outfitReady() then return status("outfit streaming") end
            if not concealed(position(ped)) then return status("camera at reveal") end
            if not call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","h,h,b->b",ped,stage.outfit,false) then
                return status("outfit refused")
            end
            stage.dressed=ped
        end
        if call("PED::IS_PED_READY_TO_RENDER","h->b",ped)~=true then return status("render pending") end
        if not visible then
            if not concealed(position(ped)) then return status("camera at reveal") end
            call("ENTITY::RESET_ENTITY_ALPHA","h->",ped)
            call("ENTITY::SET_ENTITY_VISIBLE","h,b->",ped,true)
        end
        if call("ENTITY::IS_ENTITY_VISIBLE","h->b",ped)~=true then return status("still invisible") end
        if call("PED::IS_PED_ON_FOOT","h->b",ped)~=true then return status("waiting for feet") end
        return true
    end

    local function pollPassenger(player,range,now)
        if not pendingSpawn then queuePassenger(player,range,now) end
        if not pendingSpawn then return false end
        local ped = arrival(player)
        if not ped then return false end
        pendingSpawn.owned=ped
        if not dress(ped) then return false end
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
        releaseLook()
        unload()
        host.log("[Yandaxi] passenger confirmed at pickup "..world.from)
        return true
    end

    function world.stagePassenger(player,range,now)
        if fare then return true,false end
        -- A late unrelated pedestrian must not satisfy a stale request.
        local limit = if stage.reason=="outfit refused" then 2 else 10
        local maxRange = if stage.early then EARLY_RADIUS+40 else 200
        if pendingSpawn and (now-pendingSpawn.queued>limit or range>maxRange) then
            host.log("[Yandaxi] unconfirmed passenger at pickup "..world.from)
            return false,true
        end
        if pendingSpawn and stage.early and range>150 and not meshReady(pickup,24) then
            status("navmesh streaming")
            return false,false
        end
        local ok,result = pcall(pollPassenger,player,range,now)
        if ok and result then
            host.log(string.format("[Yandaxi] pickup %d ready range=%.1f",world.from,range))
        end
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
        if not stage.screenChecked then
            local ok,shown=pcall(call,"ENTITY::IS_ENTITY_ON_SCREEN","h->b",fare)
            stage.screenChecked=not ok or shown~=false
            if ok and shown==true then
                host.log(string.format("[Yandaxi] pickup %d on screen range=%.1f",world.from,range))
            end
        end
        if stage.activity=="face" or (stage.activity=="idle" and range>42) then return end
        if world.entering() or not world.clearOfVehicles() then return end
        if range<=42 then
            if stage.activity then call("TASK::CLEAR_PED_TASKS","h,b->",fare,false) end
            stage.activity="face"
            local turned = pcall(call,"TASK::TASK_TURN_PED_TO_FACE_ENTITY","h,h,i32,f32,f32,f32->",
                fare,player,-1,-1.0,-1.0,-1.0)
            if not turned then call("TASK::TASK_STAND_STILL","h,i32->",fare,-1) end
        else
            if distance(position(fare),stage.wait)>2 then
                if not stage.activity then
                    stage.activity="walk"
                    walk(stage.wait,"wait")
                end
                return
            end
            stage.activity="idle"
            local choice = nextManner()%3
            local scenario = if choice==0 then 0xC6315488 elseif choice==1 then 0xA98783F1 else nil
            local name = "TASK::TASK_START_SCENARIO_IN_PLACE_HASH"
            local ok,started=pcall(function()
                if not scenario or not native.resolve(name) then return false end
                return call(name,"h,u32,i32,b,u32,f32,b->",fare,scenario,-1,true,0,0.0,false)~=false
            end)
            if not ok or not started then
                call("TASK::TASK_STAND_STILL","h,i32->",fare,-1)
            end
        end
    end

    function world.boardEvent(event,elapsed,seat)
        if event=="seated" and fare and stage and not stage.seated then
            stage.seated=true
            table.insert(recentCast,cast)
            if #recentCast>5 then table.remove(recentCast,1) end
        end
        if stage and not fare and stage.reason then event ..= " reason="..stage.reason end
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

    -- The sitting animation can briefly disappear near scripted transitions.
    -- Keep only the original fare and seat. Never reseat a pedestrian or
    -- trigger a drop-off while the animation is unconfirmed.
    function world.stillSeated(seat)
        return seat~=nil and occupantAt(seat)==fare
            and call("PED::IS_PED_IN_VEHICLE","h,h,b->b",fare,cab,false)==true
            and call("PED::IS_PED_ON_FOOT","h->b",fare)==false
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

    function world.choose(previous,failed)
        local near=sideOf(position(fare))
        local blocked=stage and stage.blockedDoor
        if stage then stage.blockedDoor=nil end
        return choose(near,previous or blocked,failed)
    end

    -- A refused direct entry can fall through to approach in the same tick.
    -- Neither task may interrupt a passenger already getting into a vehicle.
    function world.readyToBoard()
        local ok,entering=pcall(call,"PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",fare)
        return ok and entering==false and world.outside()
    end

    function world.approach(seat)
        if not world.readyToBoard() then return end
        walk(door(seat,if bike then position(fare) else nil))
    end

    function world.gap(seat)
        local p=position(fare)
        return distance(p,door(seat,p))
    end

    function world.enter(seat)
        -- Never start front entry from the driver's side.
        local entrySide = if seat==0 then 2 else seat
        local available,direct=free(seat)
        if not available or (not bike and sideOf(position(fare))~=entrySide) then return false end
        if not world.readyToBoard() or (direct and world.gap(seat)>0.95) then return false end
        call("TASK::CLEAR_PED_TASKS", "h,b->", fare,false)
        if direct then
            call("TASK::TASK_WARP_PED_INTO_VEHICLE","h,h,i32->",fare,cab,seat)
            return true
        end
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

    local function pendingPassenger()
        local q=pendingSpawn
        if not q or q.ambiguous or not q.owned or (q.unknown and next(q.unknown)) then return nil end
        local ped=q.owned
        if not exists(ped) then return nil end
        local model=call("ENTITY::GET_ENTITY_MODEL","h->u64",ped)
        if type(model)=="string" and string.upper(model)==string.upper(q.model)
            and call("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",ped)==true
            and call("PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)==false then
            return ped
        end
        return nil
    end

    -- Only Ride's confirmed drop-off invokes this hook. Cancellation, loss and
    -- replacement also release a ped, but must never dispatch a new walk.
    function world.departPassenger()
        if not stage or stage.departing or not world.alive() or not exists(cab)
            or not world.stopped() or not world.outside() then return end
        stage.departing=true
        if not eligible(fare,nil) or call("PED::IS_PED_GETTING_INTO_A_VEHICLE","h->b",fare)~=false then return end
        local car,p=position(cab),position(fare)
        if math.abs(p.z-car.z)>1.5 or distance(p,car)>4.5
            or not meshReady(p,6) or not native.resolve("PED::SET_PED_KEEP_TASK") then return end
        -- Stay on the exit side. Reject a sidewalk snapped across the road,
        -- around the cab or onto another level. Never force a straight line.
        local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",cab)
        local side = (p.x-car.x)*fy-(p.y-car.y)*fx
        if math.abs(side)<0.75 then return end
        local k = if side<0 then -3.5 else 3.5
        local target={x=p.x+fy*k,y=p.y-fx*k,z=p.z}
        local q=safePoint(target,true)
        if not q or not (distance(q,target)<=1.5 and math.abs(q.z-p.z)<=0.75)
            or call("PATH::IS_POINT_ON_ROAD","v3->b",(p.x+q.x)/2,(p.y+q.y)/2,(p.z+q.z)/2)~=false then return end
        walk(q,"depart")
        call("PED::SET_PED_KEEP_TASK","h,b->",fare,true)
    end

    function world.releasePassenger()
        clearPath()
        releaseLook()
        unload()
        local waiting = stage and stage.activity=="idle"
        local departing = stage and stage.departing
        stage=nil
        local ped = fare
        local pendingOnly = not ped
        if pendingOnly then
            local ok,candidate=pcall(pendingPassenger)
            if ok then ped=candidate end
        end
        fare, pendingSpawn = nil,nil
        if ped and exists(ped) then
            if not pendingOnly and not departing then
                -- A direct stop may have skipped the turn-to-face task, so
                -- the last waiting activity can still say idle after entry.
                local ok, walking = pcall(call, "PED::IS_PED_ON_FOOT", "h->b", ped)
                local checked,inside=pcall(call,"PED::IS_PED_IN_ANY_VEHICLE","h,b,b,b->b",ped,false,false,false)
                if checked and inside==false and (waiting or (ok and walking==true)) then
                    pcall(call, "TASK::CLEAR_PED_TASKS", "h,b->", ped,false)
                end
            end
            if not pendingOnly then pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped,false) end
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
        -- Outfit handles belong to the previous save too.
        unload()
        stage=nil
        table.clear(recentCast)
        cast,rotation,castOrder=0,0,nil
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
