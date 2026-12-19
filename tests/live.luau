-- Only staged by live.py, in a disposable copy of the game profile.
local function start(host, Game, Ride, allowMission)
    local model = "0xBF0A70C52349C98F" -- vise-validate: model-hash (sedan)
    local native = host.native
    local call = native.call
    local result = {status="RUNNING", phase="start", payments=0, trace={}}
    local elapsed, stable, driving, total = 0, 0, 0, 0
    local player, cab, point, previous, ride
    local requested, done = false, false

    local function stage(name)
        if result.phase == name then return end
        result.phase = name
        elapsed = 0
        table.insert(result.trace,name)
        host.log("[Yandaxi test] "..name)
        host.storage.set("result",result)
    end

    local function release()
        if requested then
            requested = false
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",model)
        end
    end

    local function finish(status, why)
        done = true
        pcall(release)
        if ride then pcall(Ride.reset,ride,false) end
        result.status, result.message = status, why
        host.log("[Yandaxi test] "..status.." "..why)
        host.storage.set("result",result)
    end

    local function vehicles(allModels)
        local set = call("ITEMSETS::CREATE_ITEMSET","b->i32",true)
        assert(set and set~=-1,"vehicle scan unavailable")
        local ok, found = pcall(function()
            local cars = {}
            call("ENTITY::_GET_ENTITIES_NEAR_POINT","v3,f32,i32,i32->i32",
                point.x,point.y,point.z,6,set,2)
            for i=0,call("ITEMSETS::GET_ITEMSET_SIZE","i32->i32",set)-1 do
                local item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","i32,i32->i32",i,set)
                local car = call("MISC::_GET_VEHICLE_FROM_INDEXED_ITEM","i32->h",item)
                if native.handle_valid(car) and (allModels or call("ENTITY::GET_ENTITY_MODEL","h->u64",car)==model) then
                    cars[car] = true
                end
            end
            return cars
        end)
        call("ITEMSETS::DESTROY_ITEMSET","i32->",set)
        if not ok then error(found) end
        return found
    end

    local function testRide()
        -- Keep real world queries, NPC tasks, GPS, seat checks and settlement.
        -- Only simulate cash and a short route with overlapping stop radii.
        local balance = 100
        local function isolatedCall(name,signature,...)
            if name=="VISE::_ADD_CASH" then
                local _, amount = ...
                if amount~=0 then
                    result.payments += 1
                    result.amount = amount
                    result.paidOutside = ride.world.outside()
                end
                balance += amount
                return balance
            end
            return call(name,signature,...)
        end
        local world = Game.new({native={call=isolatedCall,resolve=native.resolve,
            handle_valid=native.handle_valid},log=host.log}, function(here)
            local x,y,z = here.x,here.y,here.z
            return {x=x,y=y,z=z,label=1},{x=x+8,y=y,z=z,label=2}
        end)
        ride = Ride.new(world,nil,nil,function(low) return low end)
    end

    local function step(dt)
        elapsed += dt
        if result.phase=="start" then stage("loading") end
        if player then total += dt end
        assert(total<120,"timeout: "..result.phase)
        if not native.available() then return end
        local ped = call("PLAYER::PLAYER_PED_ID","->h")
        if not native.handle_valid(ped) or call("DLC::GET_IS_LOADING_SCREEN_ACTIVE","->b")~=false
            or call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS","->b")~=false then
            stable = 0
            assert(not player,"world changed")
            return
        end
        local mission = host.gameui.mission_flag()
        if mission~=false and not (mission==true and allowMission) then
            stable = 0
            assert(not player,"mission started")
            stage("waiting for free roam")
            return
        end
        if call("MISC::_GET_PAUSE_STATE_FLAGS","->b")~=false
            or not call("CAMERA::IS_SCREEN_FADED_IN","->b")
            or not call("CAMERA::IS_GAMEPLAY_CAM_RENDERING","->b") then
            stable = 0
            return
        end
        assert(not player or player==ped,"character changed")
        if not player then
            stable += dt
            if stable<3 then return end
            result.mission = mission
            player = ped
            local x,y,z = call("ENTITY::GET_ENTITY_COORDS","h,b->v3",ped,true)
            local pos, heading = buffer.create(16), buffer.create(4)
            local found = false
            -- A story save may resume indoors, outside the road query's search radius.
            for radius=0,80,20 do
                for i=0,(if radius==0 then 0 else 11) do
                    local angle = i*math.pi/6
                    if call("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",
                        x+radius*math.cos(angle),y+radius*math.sin(angle),z,pos,heading,1) then
                        point = {x=buffer.readf32(pos,0),y=buffer.readf32(pos,4),
                            z=buffer.readf32(pos,8),heading=buffer.readf32(heading,0)}
                        local gap = (x-point.x)^2+(y-point.y)^2+(z-point.z)^2
                        if gap<100^2 and next(vehicles(true))==nil then
                            found = true
                            break
                        end
                    end
                end
                if found then break end
            end
            assert(found,"no empty road near player")
            call("STREAMING::REQUEST_MODEL","u64->",model)
            requested = true
            stage("model")
        elseif not previous then
            if not call("STREAMING::HAS_MODEL_LOADED","u64->b",model) then return end
            local existing = vehicles()
            local queued = call("VISE::_CREATE_VEHICLE","u64,v3,f32->i32",
                model,point.x,point.y,point.z+0.5,point.heading)
            if queued==0 then return end
            assert(queued==1,"vehicle request refused")
            previous = existing
            stage("spawn")
        elseif not cab then
            for car in vehicles() do
                if not previous[car] and call("VEHICLE::IS_VEHICLE_SEAT_FREE","h,i32->b",car,-1) then
                    cab = car
                    call("TASK::TASK_WARP_PED_INTO_VEHICLE","h,h,i32->",ped,cab,-1)
                    stage("driver")
                    break
                end
            end
        elseif not ride then
            if elapsed<3 or call("VEHICLE::GET_PED_IN_VEHICLE_SEAT","h,i32->h",cab,-1)~=ped then return end
            release()
            testRide()
            stage("order")
        else
            local before = ride.phase
            local command = if before=="home" or before=="offer" then "accept"
                elseif before=="pickup" and not ride.last then "right" else nil
            if before=="drive" then
                assert(ride.world.passengerSeat(ride.seat)==ride.seat and ride.seat~=nil,"seat lost")
                driving += dt
                if driving<2 then return end
            end
            local event, err = Ride.step(ride,ped,dt,command)
            assert(event~="error",tostring(err))
            assert(ride.phase~="home" and ride.phase~="cancel",tostring(ride.reason or ride.cancelReason))
            if ride.phase=="drive" then result.seat = ride.seat end
            if ride.phase=="receipt" then
                assert(driving>=2 and result.seat~=nil and result.paidOutside,"boarding or exit unconfirmed")
                assert(result.payments==1 and result.amount==ride.receipt.amount and ride.count==1
                    and #ride.history==1 and ride.income==result.amount,"settlement mismatch")
                if before=="receipt" and elapsed>=2 then
                    finish("PASS","passenger seated, exited, one simulated payment")
                    return
                end
            else
                assert(result.payments==0,"early payment")
            end
            stage(ride.phase)
        end
    end
    host.on_tick(function(dt)
        if done then return end
        local ok, err = pcall(step,dt)
        if not ok then finish("FAIL",tostring(err)) end
    end)
end

return start
