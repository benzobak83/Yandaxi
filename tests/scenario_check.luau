local Game = require("../scripts/lib/yandaxi_game")
local Ride = require("../scripts/lib/yandaxi_ride")
local places = require("../scripts/lib/yandaxi_places")
local create = require("./fake_world")
local scenario = require("./scenario")

-- Use real catalog coordinates, including the stop labels shown to the driver.
local function replay(seed, roll, skip, passenger, replan)
    local s = create()
    local settings = {seed=seed, pickup=1, destination=3, tipRoll=roll, passenger=passenger}
    local dispatch, random = scenario(settings, places, s.dispatch, s.random)
    settings.destination = 2
    local r = Ride.new(Game.new(s.host, dispatch), nil, nil, random)
    local function step(command, dt)
        local event, err = Ride.step(r, s.player, dt or 0.1, command)
        assert(event~="error", tostring(err))
    end
    local function board()
        local entry = #s.entered+1
        step("accept")
        s.at(#s.routes)
        s.fx, s.fy, s.fz = s.x+1, s.y, s.z
        step()
        assert(r.phase=="board" and s.entered[entry])
        s.walking, s.inside, s.sitting = false, true, s.entered[entry]
        step()
        assert(r.phase=="drive" and r.caption=="hello")
    end
    local function checkDefault()
        assert(r.phase=="offer" and r.from==45 and r.to==164 and s.chatDraws==0)
        s.chat = if passenger=="regular" then 30 else 19
        board()
        assert(s.chatDraws==1 and r.chat==(if passenger=="regular" then "tipsy" else "coffee"))
        assert(random(1,100)==80 and s.draws==1)
    end
    if replan then s.off = 1 end -- first pickup probe misses the kerb
    step("accept")
    local delay = r.delay
    if replan then
        step(nil, 3)
        assert(r.phase=="checking" and r.replanned and #s.entered==0)
        step(nil, delay)
        checkDefault()
        return
    end
    step(nil, delay)
    assert(r.phase=="offer" and r.from==places[1].label and r.to==places[3].label)
    s.delay = 9
    local chat, tip
    if skip then
        step("skip")
        assert(r.phase=="home" and s.writes==0)
        step("accept")
    else
        board()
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
    checkDefault()
    return delay, chat, tip
end

local a,b,c = replay(130,50,false)
local d,e,f = replay(130,50,false)
assert(a==d and b==e and c==2 and f==2)
local alt,_,noTip = replay(131,51,false)
assert(alt~=a and noTip==0)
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

for _,kind in {"tipsy","regular"} do
    replay(130,1,true,kind)
    replay(130,1,false,kind,true)
    -- For seed 131 the second draw would miss the tip, but the third earns it.
    local delay,chat,tip = replay(131,nil,false,kind)
    assert(delay==alt and tip==2 and chat==(if kind=="tipsy" then "tipsy" else nil))
end
print("PASS real boarding chat and seeded tip, default passenger after completion, skip or road replan")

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
    assert(roll==(if kind=="tipsy" then 28 else 3))
    assert(draw(1,100)==control(1,100) and draw(1,30)==control(1,30))
end
local start,draw = scenario({seed=130,pickup=1,destination=3,passenger="tipsy",tipRoll=51},
    places,s.dispatch,s.random)
start()
assert(draw(1,100)==51 and draw(1,3)==2 and draw(2,30)==19)
assert(draw(1,30)==28 and draw(1,100)==51 and draw(1,30)==16)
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
