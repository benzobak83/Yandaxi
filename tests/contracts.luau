-- Check component boundaries independently of a complete ride.
local Game = require("./game")
local create = require("./fake_world")
local models = require("../scripts/lib/yandaxi_models")

local seen = {}
for _, entry in models do
    assert(entry.model:match("^0x%x+$") and #entry.model==18 and not seen[entry.model])
    assert(entry.outfit>0 and (not entry.style or type(entry.style)=="string"))
    seen[entry.model] = true
end
assert(#models>=24)
print("PASS unique civilian models with outfit and optional style")

local a,b = create(),create()
local first,second = Game.new(a.host,a.dispatch),Game.new(b.host,b.dispatch)
assert(not first.prepare(a.player,0) and not second.prepare(b.player,0))
for _,case in {
    {"vehicle",nil,"absent"}, {"vehicle","other","differentCab"},
    {"driver",nil,"notDriving"}, {"gone",a.player,"unavailable"}, {"dead",a.player,"dead"},
} do
    local old = a[case[1]]
    a[case[1]] = case[2]
    assert(first.driverStatus(a.player)==case[3] and first.check(a.player,false)=="driver")
    a[case[1]] = old
    assert(first.driverStatus(a.player)=="ready")
end
first.release()
assert(not next(a.active) and not first.capacity(1) and a.writes==0)
assert(next(b.active) and second.capacity(1) and b.writes==0)
second.release()
assert(not next(b.active) and not second.capacity(1))
print("PASS driver observations, unchanged cancellation and independent worlds")

local City = require("../scripts/lib/yandaxi_city")
local city = City.new(function(low,high) return if high==100 then low else high end)
for _,urgent in {false,true} do
    local maxTip = city.maxTip(urgent)
    assert(maxTip==(if urgent then 100 else 10))
    assert(city.tip(5,urgent)==maxTip)
    for stars=1,5 do
        assert(city.tip(stars,urgent)<=maxTip)
    end
end
print("PASS maximum possible City tip matches reserved amount")

local Quality = require("../scripts/lib/yandaxi_quality")
assert(first.health()==nil)
assert(not first.check(a.player,true))
local samples = Quality.new(first)
a.body=0.97
assert(Quality.damage(samples,0,false))
assert(not Quality.damage(samples,1,false))
local stars,why = Quality.score(samples,false)
assert(stars==3 and why=="damage")
assert(Quality.score(Quality.new(first),false)==5)
print("PASS fresh sampling baseline and one penalty per impact")

-- Keep the vehicle aligned with the velocity to isolate changes of course.
local function corner()
    local angle = 0
    local ride = Quality.new({
        health=first.health,
        motion=function() return 20*math.sin(angle),20*math.cos(angle),0 end,
    })
    assert(not Quality.motion(ride,0.2))
    return function(delta)
        angle+=delta
        return Quality.motion(ride,0.2)
    end
end
for _,sign in {-1,1} do
    local steer = corner()
    for _=1,5 do assert(not steer(sign*0.09)) end -- ~9 m/s²
    for _=1,3 do assert(not steer(sign*0.11)) end -- ~11 m/s²
    for _=1,3 do assert(not steer(-sign*0.11)) end
    assert(steer(-sign*0.11)=="turn")
end
print("PASS opposite turns restart the 0.8 s window, gentle curves stay quiet")

-- Use the native adapter here to catch accidental loss of the slide sign.
for _,sign in {-1,1} do
    local ride = Quality.new(first)
    local function slide(side,forward)
        a.vx,a.speed=sign*side,forward
        return Quality.motion(ride,0.2)
    end
    for _=1,5 do assert(not slide(7.5,10)) end -- exactly 45 km/h
    for _=1,5 do assert(not slide(6.9,13)) end -- below 25 km/h sideways
    for _=1,3 do assert(not slide(25/3.6,13)) end
    for _=1,3 do assert(not slide(-25/3.6,13)) end
    assert(slide(-25/3.6,13)=="turn")
end
print("PASS signed slide thresholds, reversal and sustained slide in either direction")
