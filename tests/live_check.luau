-- Verify the live runner itself, without starting VODKA or touching a save.
local create = require("./fake_world")
local Game = require("../scripts/lib/yandaxi_game")
local Ride = require("../scripts/lib/yandaxi_ride")
local start = require("./live")

local function simulate(mode)
    local s = create()
    s.x,s.y,s.nodes = 1715.5,174.1,true
    local tick, report, spawned
    local host = s.host
    host.on_tick = function(fn) tick = fn end
    host.storage = {set=function(key,value)
        assert(key=="result")
        report = value
    end}
    host.gameui = {mission_flag=function() return mode=="mission" or mode=="allowed" end}
    host.native.available = function() return true end
    host.native.call = function(name, sig, a, b, ...)
        if name=="PLAYER::PLAYER_PED_ID" then return s.player end
        if name=="DLC::GET_IS_LOADING_SCREEN_ACTIVE" or name=="STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS"
            or name=="MISC::_GET_PAUSE_STATE_FLAGS" then return false end
        if name=="CAMERA::IS_SCREEN_FADED_IN" or name=="CAMERA::IS_GAMEPLAY_CAM_RENDERING"
            or name=="STREAMING::HAS_MODEL_LOADED" then return true end
        if name=="STREAMING::REQUEST_MODEL" or name=="STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED" then return end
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
    start(host,Game,Ride,mode=="allowed")
    for _=1,1500 do
        tick(0.1)
        if s.leaves>0 then
            s.walking,s.inside,s.sitting = true,false,nil
        elseif #s.entered>0 and mode~="stuck" then
            s.walking,s.inside,s.sitting = false,true,s.entered[1]
        end
        if report.status~="RUNNING" then break end
    end
    assert(s.writes==0 and s.reads==0 and not s.claimed)
    if mode=="mission" then assert(not spawned) end
    return report
end

local ok = simulate("normal")
assert(ok.status=="PASS" and ok.payments==1 and ok.seat==2,tostring(ok.message))
local refused = simulate("refused")
assert(refused.status=="FAIL" and refused.payments==0)
local stuck = simulate("stuck")
assert(stuck.status=="FAIL" and stuck.payments==0,tostring(stuck.message))
local blocked = simulate("mission")
assert(blocked.status=="RUNNING" and blocked.phase=="waiting for free roam")
local allowed = simulate("allowed")
assert(allowed.status=="PASS" and allowed.mission)
print("PASS live runner simulation: receipt, rejected vehicle, missing boarding, mission gate, no real balance access")
