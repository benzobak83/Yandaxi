-- Verify the live runner itself, without starting VODKA or touching a save.
local create = require("./fake_world")
local Game = require("../scripts/lib/yandaxi_game")
local Ride = require("../scripts/lib/yandaxi_ride")
local start = require("./live")
local scenario = require("./scenario")

local function simulate(mode, mutate, seed, tipRoll, passenger)
    local s = create()
    s.x,s.y,s.nodes = 1715.5,174.1,true
    local tick, report, spawned, current
    local published, requested, released, bankCalls = 0, 0, 0, 0
    local host = s.host
    host.on_tick = function(fn) tick = fn end
    host.storage = {set=function(key,value)
        assert(key=="result")
        published += 1
        report = table.clone(value)
        report.trace = table.clone(value.trace)
    end}
    host.gameui = {mission_flag=function()
        if mode=="unknown" then return nil end
        if mode=="interrupted" then return report.phase=="drive" end
        return mode=="mission" or mode=="allowed"
    end}
    local function observe(name)
        if name=="VISE::_ADD_CASH" or name=="VISE::_CREDIT" or name=="BANK::TRANSFER"
            or type(name)~="string" then
            bankCalls += 1
        end
    end
    host.native.resolve = function(name)
        observe(name)
        return s.resolve(name)
    end
    host.native.available = function() return true end
    host.native.call = function(name, sig, a, b, ...)
        observe(name)
        if name=="PLAYER::PLAYER_PED_ID" then return s.player end
        if name=="DLC::GET_IS_LOADING_SCREEN_ACTIVE" or name=="STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS"
            or name=="MISC::_GET_PAUSE_STATE_FLAGS" then return false end
        if name=="CAMERA::IS_SCREEN_FADED_IN" or name=="CAMERA::IS_GAMEPLAY_CAM_RENDERING" then return true end
        if name=="STREAMING::HAS_MODEL_LOADED" then return mode~="timeout" end
        if name=="STREAMING::REQUEST_MODEL" then
            requested += 1
            return
        end
        if name=="STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED" then
            released += 1
            return
        end
        if name=="VISE::_CREATE_VEHICLE" then
            spawned = a
            return if mode=="refused" then -1 else 1
        end
        if name=="MISC::_GET_VEHICLE_FROM_INDEXED_ITEM" then return if spawned then s.cab else nil end
        if name=="ENTITY::GET_ENTITY_MODEL" and a==s.cab then return spawned end
        if name=="VEHICLE::IS_VEHICLE_SEAT_FREE" and b==-1 then return true end
        if name=="TASK::TASK_WARP_PED_INTO_VEHICLE" then
            assert(a==s.player and b==s.cab)
            return
        end
        return s.call(name,sig,a,b,...)
    end
    local adapter = {new=function(api, dispatch)
        assert(api.storage==nil)
        local world = Game.new(api,dispatch)
        if mutate then mutate(api.native,world) end
        return world
    end}
    local controller = table.clone(Ride)
    controller.new = function(world,ratings,saveRatings,random)
        assert(ratings==nil and saveRatings==nil,"unexpected rating storage")
        current = Ride.new(world,ratings,saveRatings,random)
        return current
    end
    if mode=="wrong-chat" then
        controller.step = function(r,...)
            local event,err = Ride.step(r,...)
            if r.phase=="drive" then r.chat = "coffee" end
            return event,err
        end
    end
    local preset = seed and scenario
    if mode=="wrong-roll" then
        preset = function(...)
            local dispatch,draw = scenario(...)
            return dispatch,function(low,high)
                local roll = draw(low,high)
                if low==1 and high==30 then return if passenger=="tipsy" then 29 else 6 end
                return roll
            end
        end
    end
    start(host,adapter,controller,mode=="allowed" or mode=="unknown",preset,seed,tipRoll,passenger)
    for _=1,1500 do
        tick(0.1)
        if s.leaves>0 and mode~="no-exit" then
            s.walking,s.inside,s.sitting = true,false,nil
        elseif #s.entered>0 and mode~="stuck" then
            s.walking,s.inside,s.sitting = false,true,s.entered[1]
            if mode=="lost" and report.phase=="drive" then s.sitting = nil end
        end
        if report.status~="RUNNING" then break end
    end
    if report.status~="RUNNING" then
        local count = published
        tick(1)
        assert(count==published,"verdict changed after completion")
    end
    assert(bankCalls==0 and s.writes==0 and s.reads==0 and s.balance==100,"bank reached")
    assert(not s.claimed and not s.set and next(s.active)==nil and requested==released,"leaked resources")
    if mode=="mission" or mode=="unknown" then assert(not spawned and requested==0) end
    if mode=="stuck" then assert(#s.entered>0 and s.releases>0) end
    if mode=="no-exit" then assert(s.leaves>0 and report.phase=="exit") end
    if report.status=="PASS" then
        assert(current and #current.ratings==1 and current.saveRatings==nil)
        assert(report.phase=="receipt" and report.paidOutside and report.payments==1)
        if not seed then assert(report.amount==34) end
        assert(s.leaves==1 and s.releases==1)
    end
    return report
end

local ok = simulate("normal")
assert(ok.status=="PASS" and ok.seat==2 and ok.mission==false,tostring(ok.message))
assert(table.concat(ok.trace,",")=="loading,model,spawn,driver,order,checking,offer,pickup,board,drive,exit,receipt")
print("PASS live receipt, one simulated payment after exit, in-memory rating")

local tipped = simulate("normal",nil,130,1)
local base = simulate("normal",nil,130,100)
assert(tipped.status=="PASS" and tipped.amount==34 and tipped.preset.seed==130)
assert(base.status=="PASS" and base.amount==32 and base.preset.tipRoll==100)
local invalid = simulate("normal",nil,130,101)
assert(invalid.status=="FAIL" and invalid.payments==0)
local a,b = simulate("normal",nil,130),simulate("normal",nil,130)
assert(a.status=="PASS" and b.status=="PASS" and a.amount==b.amount)
print("PASS one seeded live offer, with and without tips, invalid inputs never pay")

for _,kind in {"tipsy","regular"} do
    local result = simulate("normal",nil,130,100,kind)
    assert(result.status=="PASS" and result.amount==32,tostring(result.message))
    assert(result.preset.passenger==kind and result.passenger==kind)
    assert(result.passengerRoll==(if kind=="tipsy" then 28 else 3))
    local seeded = simulate("normal",nil,130,nil,kind)
    assert(seeded.status=="PASS" and seeded.amount==a.amount)
    for _,mode in {"wrong-chat","wrong-roll"} do
        local mismatch = simulate(mode,nil,130,1,kind)
        assert(mismatch.status=="FAIL" and mismatch.payments==0)
        assert(string.find(mismatch.message,"passenger mismatch",1,true),mismatch.message)
        if mode=="wrong-chat" then assert(mismatch.passenger=="regular") end
    end
end
local unknown = simulate("normal",nil,130,1,"unknown")
assert(unknown.status=="FAIL" and unknown.payments==0)
print("PASS requested and observed passenger, chat mismatch and invalid preset never pay")

local function failed(mode,reason,mutate)
    local result = simulate(mode,mutate)
    assert(result.status=="FAIL" and result.payments==0,tostring(result.message))
    assert(string.find(result.message,reason,1,true),result.message)
end
failed("refused","vehicle request refused")
failed("stuck","timeout:")
failed("lost","seat lost")
failed("no-exit","blocked")
failed("timeout","timeout: model")
failed("interrupted","mission started")
print("PASS refused vehicle, boarding failure, seat loss, blocked exit, timeout and mission interruption")

for _,mode in {"mission","unknown"} do
    local blocked = simulate(mode)
    assert(blocked.status=="RUNNING" and blocked.phase=="waiting for free roam")
end
local allowed = simulate("allowed")
assert(allowed.status=="PASS" and allowed.mission)
print("PASS mission opt-in and unknown mission state")

-- Simulate an adapter revision that catches its own errors. No new method or
-- numeric identifier may pass through to the underlying native host.
for _,name in {"VISE::_CREDIT","BANK::TRANSFER",1234} do
    failed("unexpected","unexpected native",function(native)
        pcall(native.call,name,"u32,i64->i64",0x545AA73A,34)
    end)
    failed("unexpected","unexpected native",function(native)
        pcall(native.resolve,name)
    end)
end
failed("signature","unexpected cash arguments",function(native)
    pcall(native.call,"VISE::_ADD_CASH","i64->i64",34)
end)
failed("early","early or duplicate payment",function(native)
    pcall(native.call,"VISE::_ADD_CASH","u32,i64->i64",0x96F2DE61,34)
end)
local duplicate = simulate("duplicate",function(_,world)
    local credit = world.credit
    world.credit = function(amount)
        local result = credit(amount)
        pcall(credit,amount)
        return result
    end
end)
assert(duplicate.status=="FAIL" and duplicate.payments==1 and duplicate.message=="early or duplicate payment")
print("PASS unknown calls, lookups, bad cash signature, early and repeated credits blocked")
