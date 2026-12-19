-- Check component boundaries independently of a complete ride.
local Game = require("./game")
local create = require("./fake_world")
local models = require("../scripts/lib/yandaxi_models")

local seen = {}
for _, entry in models do
    assert(entry.model:match("^0x%x+$") and #entry.model==18 and not seen[entry.model])
    assert(entry.outfit>0 and entry.idle>0)
    seen[entry.model] = true
end
assert(#models>=8)
print("PASS unique civilian models with outfit and idle scenario")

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
