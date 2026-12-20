-- Owns the selected cab, its doors and telemetry. Never chooses a passenger.
export type DriverStatus = "ready" | "unavailable" | "dead" | "wanted" | "absent" | "differentCab" | "notDriving"

return function(world, api)
    local native, call, position = api.native, api.native.call, api.position
    local exists, optional, NO_ENTITY = api.exists, api.optional, api.noEntity
    local cab, comfort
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
        release=function()
            cab,comfort = nil,nil
            capacity,bike,single = 0,false,false
        end,
    }
end
