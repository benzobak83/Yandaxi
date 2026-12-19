-- Owns one spawn request, the confirmed passenger, and the walk to the cab.
-- A replacement releases one attempt. A stale save must never touch old ped handles.
type Point = {x:number, y:number, z:number}
type Stage = {
    offset:number, replacing:boolean, retry:number, reported:{[string]:boolean},
    model:string?, requested:number?, loaded:boolean?, outfit:string?, dressed:string?,
    hint:Point?, wait:Point?, opposite:boolean?, point:Point?, target:Point?, car:Point?,
    path:number?, pathSeat:number?, blockedDoor:number?, since:number?, toCab:boolean?,
    walking:boolean?, activity:("idle" | "face" | "walk")?, reason:string?, logged:boolean?,
}

return function(world, api, vehicle, routes, models)
    local native, host = api.native, api.host
    local call: (...any) -> ...any = native.call
    local exists, position, distance = api.exists, api.position, api.distance
    local NO_ENTITY, STOP_RADIUS = api.noEntity, world.radius
    local occupantAt, free = vehicle.occupantAt, vehicle.free
    local sideOf, choose, door = vehicle.sideOf, vehicle.choose, vehicle.door
    local fare, pendingSpawn, pickup
    local seenWalkers = {}

    function world.takenByOther(seat)
        local ped = occupantAt(seat)
        return ped~=nil and ped~=fare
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

    local cast = 0
    local stage: Stage?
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
        cast=cast%#models+1
        local model,outfit=models[cast].model,models[cast].outfit
        stage.model,stage.requested=model,now
        stage.loaded=pcall(call,"STREAMING::REQUEST_MODEL","u64->",model)
        local ok,h=pcall(call,"VISE::_REQUEST_MODEL_OUTFIT","u64,u32->h",model,outfit)
        if ok and h and h~=NO_ENTITY and native.handle_valid(h) then stage.outfit=h end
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
    local function location(car)
        local hint = stage.hint
        local dx,dy = (hint.x-pickup.x)/3.5,(hint.y-pickup.y)/3.5
        local reason = "no outdoor ground"
        for pass=1,2 do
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

    local function plan(player,range,now)
        if range>200 then
            clearPath()
            return status("approaching")
        end
        if now<stage.retry then return nil end
        if not stage.hint then
            local hint = {x=pickup.wx or pickup.x+3.5,y=pickup.wy or pickup.y,z=pickup.z}
            stage.hint = hint
            stage.wait = pavement(hint,true) or pavement(hint,false)
        end
        if range>150 then
            clearPath()
            return status("approaching")
        end
        local car = position(vehicle.handle())
        if not stage.path then
            local q = location(car)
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
        pickup = routes.pickup()
        stage = {offset=if replacements>0 then replacements+2 else 1, replacing=replacements>0,
            retry=0,reported={}}
        nextModel(0)
        host.log(string.format("[Yandaxi] pickup %d preparing %s outfit=%s range=%.1f",world.from,
            stage.model,tostring(stage.outfit~=nil),world.range(false)))
    end

    local function outfitReady()
        return stage.outfit and call("MISC::_HAS_OUTFIT_REQUEST_LOADED","h->b",stage.outfit)==true
    end

    local function queuePassenger(player,range,now)
        if not native.resolve("VISE::_CREATE_PED") then return status("create unavailable") end
        if not outfitReady() then
            local reason=if stage.outfit then "outfit streaming" else "outfit unavailable"
            if now-stage.requested>=(if stage.outfit then 5 else 0.5) then nextModel(now) end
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
        if pendingSpawn and (now-pendingSpawn.queued>limit or range>200) then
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
            local scenario = models[cast].idle
            if not pcall(call,"TASK::TASK_START_SCENARIO_IN_PLACE_HASH","h,u32,i32,b,u32,f32,b->",
                fare,scenario,-1,true,0,0.0,false) then
                call("TASK::TASK_STAND_STILL","h,i32->",fare,-1)
            end
        end
    end

    function world.boardEvent(event,elapsed,seat)
        if stage and not fare and stage.reason then event ..= " reason="..stage.reason end
        host.log(string.format("[Yandaxi] pickup %d %s elapsed=%.2f seat=%s",
            world.from,event,elapsed,tostring(seat)))
    end

    function world.alive()
        return exists(fare) and call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", fare,true) == false
    end

    function world.passengerSeat(preferred)
        if preferred==nil or call("PED::IS_PED_SITTING_IN_VEHICLE", "h,h->b", fare,vehicle.handle()) ~= true then return nil end
        -- A delayed entry may finish in a different passenger seat.
        if call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", vehicle.handle(),preferred) == fare then return preferred end
        for seat=0,vehicle.capacity()-1 do
            if seat~=preferred and call("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", vehicle.handle(),seat) == fare then
                return seat
            end
        end
        return nil
    end

    function world.entering()
        return optionalFlag("PED::IS_PED_GETTING_INTO_A_VEHICLE",fare)
    end

    function world.clearOfVehicles()
        return call("PED::IS_PED_IN_VEHICLE", "h,h,b->b", fare,vehicle.handle(),false) == false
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
        walk(door(seat,if vehicle.isBike() then position(fare) else nil))
    end

    function world.gap(seat)
        local p=position(fare)
        return distance(p,door(seat,p))
    end

    function world.enter(seat)
        -- Never start front entry from the driver's side.
        local entrySide = if seat==0 then 2 else seat
        local available,direct=free(seat)
        if not available or (not vehicle.isBike() and sideOf(position(fare))~=entrySide) then return false end
        if not world.readyToBoard() or (direct and world.gap(seat)>0.95) then return false end
        call("TASK::CLEAR_PED_TASKS", "h,b->", fare,false)
        if direct then
            call("TASK::TASK_WARP_PED_INTO_VEHICLE","h,h,i32->",fare,vehicle.handle(),seat)
            return true
        end
        call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", fare,vehicle.handle(),world.entryTimeout*1000,seat,1.0,0)
        return true
    end

    function world.leave()
        if exists(vehicle.handle()) and world.stopped() and call("PED::IS_PED_IN_VEHICLE", "h,h,b->b", fare,vehicle.handle(),false) == true then
            call("TASK::TASK_LEAVE_VEHICLE", "h,h,i32,u64,u64,u64,i32->", fare,vehicle.handle(),0,0,0,0,0)
            return true
        end
        return false
    end

    function world.inCab()
        return exists(vehicle.handle()) and world.alive() and not world.outside()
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

    function world.releasePassenger()
        clearPath()
        releaseLook()
        unload()
        local waiting = stage and stage.activity=="idle"
        stage=nil
        local ped = fare
        local pendingOnly = not ped
        if pendingOnly then
            local ok,candidate=pcall(pendingPassenger)
            if ok then ped=candidate end
        end
        fare, pendingSpawn = nil,nil
        if ped and exists(ped) then
            local ok, walking = pcall(call, "PED::IS_PED_ON_FOOT", "h->b", ped)
            if not pendingOnly and (waiting or (ok and walking == true)) then
                pcall(call, "TASK::CLEAR_PED_TASKS", "h,b->", ped,false)
            end
            if not pendingOnly then pcall(call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped,false) end
            local h = buffer.create(16)
            buffer.writestring(h,0,ped)
            local released, err = pcall(call, "ENTITY::SET_PED_AS_NO_LONGER_NEEDED", "buf->", h)
            if not released then host.log("[Yandaxi] release: " .. tostring(err)) end
        end
    end

    return function(stale)
        table.clear(seenWalkers)
        pickup = nil
        if stale then
            unload()
            stage, fare, pendingSpawn = nil,nil,nil
        else
            world.releasePassenger()
        end
    end
end
