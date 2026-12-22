-- Owns the selected cab, its doors and telemetry. Never chooses a passenger.
export type DriverStatus = "ready" | "unavailable" | "dead" | "wanted" | "absent" | "differentCab" | "notDriving"

local lower = {economy="economy", comfort="economy", comfort_plus="comfort", business="comfort_plus"}
-- MM3 identities from VISE v0.9.0 vehicle_catalog.hpp, not the u32 preset ids.
-- Taxi presets share their model with civilian variants. Be conservative for
-- both. Yandaxi grants higher tariffs only with a usable rear row.
local careerRules = {
    models={
        ["0xBF0A70C52349C98F"]="economy",      -- Stanier G2
        ["0xAFB9906D03F76A66"]="economy",      -- Sojourn
        ["0xE72C86983FEF4C16"]="economy",      -- Lowline (compact)
        ["0xD955DFF62D34D472"]="comfort",      -- Impaler
        ["0xFC18BB001EEEAB2F"]="comfort_plus", -- Schafter S
        ["0x503D4B6178ED53FF"]="comfort_plus", -- Schafter V12
        ["0x40992EE4E6B8203D"]="comfort_plus", -- Baller ST-D
        ["0xDFEDAFE6AF0544CA"]="business",     -- Jubilee
    },
    classes={[1]="comfort",[2]="comfort",[8]="economy",[17]="economy"},
}
local function modelKey(model)
    if type(model)=="string" and #model==18 and model:match("^0x%x+$")
        and model~="0x0000000000000000" then return "0x"..model:sub(3):upper() end
    return nil
end

local function normalized(value)
    return if type(value)=="number" and value>=0 and value<=1 then value else nil
end

local function baseClass(rules, model, class, kind, rear)
    if kind=="bike" then return "economy", "bike" end
    if kind~="car" then return "economy", "unknown" end
    local tier = model and type(rules.models)=="table" and rules.models[model]
    local source = "model"
    if not lower[tier] then
        tier = class and type(rules.classes)=="table" and rules.classes[class]
        if tier~="comfort" and tier~="economy" then return "economy", "unknown" end
        source = "class"
    end
    if not rear and tier~="economy" then return "economy", "no_rear" end
    return tier, source
end

return function(world, api)
    local native, call, position = api.native, api.native.call, api.position
    local exists, optional, NO_ENTITY = api.exists, api.optional, api.noEntity
    -- host.vehicleRules is optional. Only verified u64 model keys can grant
    -- higher tiers. Numeric class codes map to economy or comfort at most.
    local rules = if api.host and type(api.host.vehicleRules)=="table" then api.host.vehicleRules else careerRules
    local lastCab, lastModel, dirty, damaged
    local cab, comfort, selectedModel
    local capacity, bike, single = 0, false, false
    local function occupantAt(seat)
        local ped = call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",cab,seat)
        if ped and ped~=NO_ENTITY and native.handle_valid(ped) then return ped end
        return nil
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

    -- City.15 compatibility only. Career never uses speed as class evidence.
    local function classify(model)
        if not modelKey(model) then return nil end
        local speed = optional("VEHICLE::GET_VEHICLE_MODEL_ESTIMATED_MAX_SPEED","u64->f32",model)
            or optional("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED","h->f32",cab)
        if speed and speed>=10 and speed<=35 then return false end
        if speed and speed>=45 and speed<=120 then return true end
        return nil
    end

    function world.comfortAllowed()
        return comfort
    end

    -- Optional on this build. A missing or invalid channel invalidates the
    -- sample, so it can never look like a pristine car or a collision.
    function world.health()
        local okBody, body = pcall(call,"VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",cab)
        local okEngine, engine = pcall(call,"VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",cab)
        if okBody and normalized(body) and okEngine and normalized(engine) then
            return {body=body, engine=engine}
        end
        return nil
    end

    -- Root velocity, not bone 0. Optional on unsupported builds.
    function world.motion()
        local ok,x,y = pcall(call,"ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",cab,-1)
        if ok and type(x)=="number" and type(y)=="number" and x*x+y*y<150^2 then
            local fx,fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR","h->v3",cab)
            -- Signed sideways speed so opposite slides count separately.
            return x,y,x*fy-y*fx
        end
        return nil
    end

    function world.hasFreeSeat(seat)
        if seat~=nil then return free(seat) end
        return free(0) or free(1) or free(2)
    end

    -- Keep observations separate even when current policy cancels them alike.
    function world.driverStatus(player): (DriverStatus, string?)
        if not exists(player) then return "unavailable", nil end
        if call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", player, true) ~= false then return "dead", nil end
        if call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player) ~= 0 then return "wanted", nil end
        local current = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", player, false)
        if current==NO_ENTITY or not exists(current) then return "absent", nil end
        if cab and cab ~= current then return "differentCab", nil end
        if call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", current, -1) ~= player then
            return "notDriving", nil
        end
        return "ready", current
    end

    local function driveable(current)
        local dead = call("ENTITY::IS_ENTITY_DEAD", "h->b", current)
        if dead==true then return false end
        if dead~=false then return nil end
        local ready = call("VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", current, false, false)
        return if type(ready)=="boolean" then ready else nil
    end

    local function vehicleKind(model)
        if call("VEHICLE::IS_THIS_MODEL_A_CAR","u64->b",model)==true then return "car" end
        if native.resolve("VEHICLE::IS_THIS_MODEL_A_BIKE")
            and native.resolve("VEHICLE::IS_THIS_MODEL_A_BICYCLE")
            and call("VEHICLE::IS_THIS_MODEL_A_BIKE","u64->b",model)==true
            and call("VEHICLE::IS_THIS_MODEL_A_BICYCLE","u64->b",model)==false then return "bike" end
        return "unsupported"
    end

    local function preview(current)
        local model = modelKey(call("ENTITY::GET_ENTITY_MODEL","h->u64",current))
        if not model then return nil,nil end
        return model,vehicleKind(model)
    end

    -- Rear access is structural. A current occupant does not remove a row.
    local function rearRow(current, count)
        if not count or count%1~=0 then return false end
        for seat=1,math.min(count-1,2) do
            local ok, warp = pcall(call,"VEHICLE::IS_SEAT_WARP_ONLY","h,i32->b",current,seat)
            if ok and warp==false then return true end
        end
        return false
    end

    local function condition(current,model,reasons)
        -- VISE 0.9.0 documents normalized body and engine health. Never
        -- infer a dirt scale from one observation or assume a wash exists.
        local body = normalized(optional("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",current))
        local engine = normalized(optional("VEHICLE::GET_VEHICLE_ENGINE_HEALTH","h->f32",current))
        local dirtRaw = optional("VEHICLE::GET_VEHICLE_DIRT_LEVEL","h->f32",current)
        local dirtMax = rules.dirtMax
        local calibrated = type(dirtMax)=="number" and dirtMax>0 and dirtMax<math.huge
        local dirt = if calibrated and dirtRaw then normalized(dirtRaw/dirtMax) else nil
        if current~=lastCab or model~=lastModel then
            lastCab,lastModel,dirty,damaged = current,model,false,false
        end
        -- Allow for f32 rounding at the inclusive and exclusive boundaries.
        local eps = 1e-6
        if dirt then dirty = dirt>=0.8-eps or (dirty and dirt>=0.6-eps) end
        if body then damaged = body<0.7-eps or (damaged and body<=0.8+eps) end
        -- A gap in sampling neither creates a penalty nor clears hysteresis.
        local wash = dirt~=nil and dirty and rules.canWash==true
        local repair = body~=nil and damaged
        if wash then table.insert(reasons,"dirty")
        elseif (dirt and dirty) or (not calibrated and dirtRaw and dirtRaw>0 and dirtRaw<math.huge) then
            table.insert(reasons,"dirt_hint")
        end
        if repair then table.insert(reasons,"body") end
        return wash or repair,body,engine,dirt
    end

    -- Preview without acquiring a cab. After prepare, take one snapshot per
    -- offer and retain it in Ride. Later observations never modify that table.
    function world.vehicleStatus(player)
        local ok, status, current = pcall(world.driverStatus,player)
        if not ok or status~="ready" then
            return {baseClass="economy", class="economy", blocked=true,
                reasons={if ok then status else "unavailable"}}
        end
        local model, kind, count
        if cab then
            model,kind,count = selectedModel,if bike then "bike" else "car",capacity
        else
            local read, key, vehicleType = pcall(preview,current)
            if read then model,kind = key,vehicleType end
            count = optional("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS","h->i32",current)
        end
        local class = optional("VEHICLE::GET_VEHICLE_CLASS","h->i32",current)
        if class and (class<0 or class%1~=0) then class=nil end
        local rear = kind=="car" and rearRow(current,count)
        local base, source = baseClass(rules,model,class,kind,rear)
        local reasons = {}
        if base=="economy" then table.insert(reasons,source) end
        local downgrade,body,engine,dirt = condition(current,model,reasons)
        local checked, drivable = pcall(driveable,current)
        local blockReason
        if body==0 or engine==0 or (checked and drivable==false) then blockReason = "repair"
        elseif not checked or drivable==nil then blockReason = "unavailable"
        elseif kind=="unsupported" or (count and count<1) then blockReason = "vehicle" end
        if blockReason then table.insert(reasons,1,blockReason) end
        return {baseClass=base, class=if downgrade then lower[base] else base,
            reasons=reasons, blocked=blockReason~=nil, source=source, rear=rear,
            model=model, vehicleClass=class, body=body, engine=engine, dirt=dirt}
    end

    function world.check(player, requireSeat, allowWalk)
        local status, current = world.driverStatus(player)
        if status=="wanted" then return "wanted" end
        local away = allowWalk and cab and (status=="absent" or status=="notDriving")
        if away then
            if not exists(cab) then return "damage" end
            local driver = occupantAt(-1)
            if driver and driver~=player then return "driver" end
            current = cab
        elseif status~="ready" then return "driver" end
        if not driveable(current) then return "damage" end
        if not cab then
            local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", current)
            local kind = vehicleKind(model)
            if kind=="unsupported" then return "vehicle" end
            bike = kind=="bike"
            local count:any = call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", current)
            if type(count)~="number" or count%1~=0 or count<1 then return "vehicle" end
            single = count==1
            capacity = if bike then 1 else math.min(count,3)
            cab,selectedModel = current,modelKey(model)
            comfort = if world.experimental then classify(model) else nil
        end
        if away then return "away" end
        if requireSeat and not world.hasFreeSeat() then return "full" end
        return nil
    end

    function world.stopped()
        local speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", cab)
        return speed >= 0 and speed < 0.3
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

    return {
        handle=function() return cab end,
        capacity=function() return capacity end,
        isBike=function() return bike end,
        occupantAt=occupantAt, free=free, sideOf=sideOf, choose=choose, door=door,
        release=function(stale)
            cab,comfort,selectedModel = nil,nil,nil
            capacity,bike,single = 0,false,false
            if stale then lastCab,lastModel = nil,nil end
        end,
    }
end
