local Game = require("../scripts/lib/yandaxi_game")
local Ride = require("../scripts/lib/yandaxi_ride")
local places = require("../scripts/lib/yandaxi_places")
local create = require("./fake_world")
local scenario = require("./scenario")

-- Use real catalog coordinates, including the stop labels shown to the driver.
local function replay(seed, roll, skip, passenger)
    local s = create()
    local settings = {seed=seed, pickup=1, destination=3, tipRoll=roll, passenger=passenger}
    local dispatch, random = scenario(settings, places, s.dispatch, function(low,high)
        if low==1 and high==30 then return 19 end
        return s.random(low,high)
    end)
    settings.destination = 2
    local r = Ride.new(Game.new(s.host, dispatch), nil, nil, random)
    local function step(command, dt)
        local event, err = Ride.step(r, s.player, dt or 0.1, command)
        assert(event~="error", tostring(err))
    end
    step("accept")
    local delay = r.delay
    step(nil, delay)
    assert(r.phase=="offer" and r.from==places[1].label and r.to==places[3].label)
    s.delay = 9
    local chat, tip
    if skip then
        step("skip")
        assert(r.phase=="home" and s.writes==0)
        step("accept")
    else
        step("accept")
        s.at(1)
        s.fx, s.fy, s.fz = s.x+1, s.y, s.z
        step()
        assert(r.phase=="board" and s.entered[1])
        s.walking, s.inside, s.sitting = false, true, s.entered[1]
        step()
        assert(r.phase=="drive")
        chat = r.chat
        s.at(2)
        step()
        assert(r.phase=="exit" and s.writes==0)
        s.walking, s.inside, s.sitting = true, false, nil
        step()
        assert(#r.history==1 and s.writes==1 and s.draws==0)
        tip = r.history[1].tip
    end
    assert(r.phase=="checking" and r.delay==9)
    step(nil, 9)
    assert(r.phase=="offer" and r.from==45 and r.to==164)
    assert(random(1,30)==19)
    assert(random(1,100)==80 and s.draws==1)
    return delay, chat, tip
end

local a,b,c = replay(130,50,false)
local d,e,f = replay(130,50,false)
assert(a==d and b==e and c==2 and f==2)
local alt,_,noTip = replay(131,51,false)
assert(alt~=a and noTip==0)
replay(130,1,true,"tipsy")
local seedDelay,seedChat,seedTip = replay(130,nil,false)
local againDelay,againChat,againTip = replay(130,nil,false)
assert(seedDelay==againDelay and seedChat==againChat and seedTip==againTip and seedTip==2)
for _=1,2 do
    local probe = create()
    local first, draw = scenario({seed=130,pickup=1,destination=3},places,probe.dispatch,probe.random)
    first()
    assert(draw(1,100)==31 and draw(1,100)==4 and draw(1,100)==15)
end
print("PASS deterministic offer, tip boundary, automatic next order and skip")

local s = create()
for _,kind in {"tipsy","regular"} do
    -- Seed 27 naturally rolls tipsy, seed 130 naturally rolls regular.
    local seed = if kind=="regular" then 27 else 130
    local options = {seed=seed,pickup=1,destination=3,passenger=kind}
    local dispatch,draw = scenario(options,places,s.dispatch,s.random)
    options.passenger = nil
    local plain,control = scenario(options,places,s.dispatch,s.random)
    dispatch()
    plain()
    assert((control(1,30)>=28)~=(kind=="tipsy"))
    local roll = draw(1,30)
    assert(roll>=1 and roll<=30 and (roll>=28)==(kind=="tipsy"))
    assert(draw(1,100)==control(1,100) and draw(1,30)==control(1,30))
end
local start,draw = scenario({seed=130,pickup=1,destination=3,passenger="tipsy",tipRoll=51},
    places,s.dispatch,s.random)
start()
assert(draw(1,100)==51 and draw(1,3)==2 and draw(2,30)==19)
assert(draw(1,30)>=28 and draw(1,100)==51 and draw(1,30)==16)
print("PASS one boarding override only, unchanged seeded and explicit tips")

for _,bad in {
    {seed=0}, {seed=1.5}, {seed=math.huge}, {pickup=0}, {destination=1},
    {destination=#places+1}, {tipRoll=0}, {tipRoll=101}, {tipRoll=false}, {typo=true},
    {passenger=false}, {passenger=1}, {passenger={}}, {passenger=""}, {passenger="Tipsy"},
    {passenger="regular "}, {passenger="unknown"},
} do
    local config:any = {seed=1, pickup=1, destination=3}
    for key,value in bad do config[key] = value end
    assert(not pcall(scenario, config, places, s.dispatch, s.random))
end
local choose, random = scenario({seed=42, pickup=1, destination=3},places,s.dispatch,s.random)
choose()
local nextPoint = choose({y=0}, {}, {}, {from=places[1].label,to=places[3].label})
assert(nextPoint.label==45 and random(1,100)==80 and s.writes==0 and s.reads==0)
print("PASS invalid presets rejected before use and replan falls back to default dispatch")

-- Catalog rows are one-based, but atlas labels start at zero.
for i,stop in places do
    local other = if stop.label==places[1].label then 2 else 1
    local selectPair = scenario({seed=17, pickup=i, destination=other},places,s.dispatch,s.random)
    local aStop,bStop = selectPair()
    assert(aStop.label==stop.label and bStop.label==places[other].label)
end
print("PASS all catalog stops, including atlas label zero")
