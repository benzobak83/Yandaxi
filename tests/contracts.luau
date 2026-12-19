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
