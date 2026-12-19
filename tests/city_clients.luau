local City = require("../scripts/lib/yandaxi_city")
local Reputation = require("../project/experiments/reputation")
local Urgency = require("../project/experiments/urgency")

local function first(low) return low end
local function last(_, high) return high end
local city = City.new(first)

for _, demand in {1, 1.5, 2, 3} do
    for _, economy in {true, false} do
        local fixed = (if economy then 24 else 32) * demand
        local base, multiplier = city.quote(economy, 1, 4000, demand, false)
        assert(base == fixed and multiplier == 1)
        local function missing(meters)
            local amount, factor = city.quote(economy, 4, meters, demand, true)
            assert(amount == fixed and factor == 1 and city.rush(meters, true) == nil)
        end
        missing(nil)
        for _, meters in {0, -1, 0/0, math.huge, 30001} do missing(meters) end
    end
end
for _, value in {0, -1, 6, 0/0, math.huge} do
    local amount, factor = city.quote(false, value, 1000, value, true)
    assert(amount == 29 and factor == 1)
end
assert(city.quote(false, 5, 30000, 3, true) == 1014)
print("PASS city fixed fares, demand and invalid measurement fallback")

local function compare(rating)
    for _, meters in {600, 1000, 1875, 3625, 4000, 5000} do
        for _, economy in {true, false} do
            local expected = Reputation.quote(rating, meters / 1000, if economy then 1 else 1.2)
            local amount, factor = city.quote(economy, rating, meters, 1, true)
            assert(amount == expected.base and math.abs(factor - expected.multiplier) < 1e-12)
        end
    end
end
compare(nil)
for _, rating in {1, 2, 3, 3.25, 10/3, 3.5, 4, 5} do compare(rating) end
assert(city.quote(true, 1, 3625, 1, true) == 32) -- 45 * 0.7
assert(city.quote(true, 1, 3624.999, 1, true) == 31)
assert(city.quote(false, nil, 1000, 3, true) == 86) -- 28.8 * 3, not 29 * 3
assert(city.quote(false, 4, 4000, 1.5, true) == 95)
print("PASS city I-02 and I-04 match the prototype with single final rounding")

-- Exhaust every percentile, including the first failed roll in each band.
local chances = {0, 5, 15, 30, 50}
local regularChances = {0, 5, 15, 45, 65}
for percentile = 1, 100 do
    local function draw(low, high)
        return if high == 100 then percentile else low
    end
    local c = City.new(draw)
    for stars = 1, 5 do
        for _, regular in {true, false} do
            local chance = (if regular then regularChances else chances)[stars]
            local ordinary = if percentile <= chance then 1 else 0
            assert(c.tip(stars, regular, false) == ordinary)
            assert(c.tip(stars, regular, true) == ordinary * (if stars >= 4 then 3 else 1))
        end
    end
    assert(c.rush(1000) == (if percentile <= 10 then 74.75 else nil))
    local id, regular = City.new(draw, "AL").customer()
    assert(regular == (percentile <= 25) and id == (if regular then 1 else 2))
end
for dollars = 1, 10 do
    for bonus = 3, 10 do
        local c = City.new(function(low, high)
            return if high == 100 then 1 elseif low == 3 then bonus else dollars
        end)
        assert(c.tip(5, false, false) == dollars and c.tip(4, true, true) == dollars * bonus)
    end
end
print("PASS city all tip, urgency and repeat thresholds, ordinary and rush payouts")

local calls = 0
local broken = City.new(function()
    calls += 1
    error("unavailable")
end)
local function unassessed(stars)
    assert(broken.tip(stars, true, true) == 0 and broken.review(stars, "damage", true) == nil)
    assert(broken.quote(true, nil, 1000, 1.5, true) == 36)
end
unassessed(nil)
for _, stars in {0, 4.5, 6, math.huge, 0/0} do unassessed(stars) end
assert(broken.rush(120, false) == nil and broken.rush(120, true) == 17.55 and calls == 0)
assert(broken.tip(5, true, true) == 0 and broken.rush(1000) == nil and calls == 2)
assert(broken.customer() == 1)
for _, meters in {0.001, 1.1, 1.1000000000000003, 123.456, 1650, 4000, 30000} do
    local _, ms = Urgency.new(meters, first).status()
    assert(city.rush(meters, true) == ms * 65 / 100000)
end
for _, why in {"damage", "speed", "turn", "damage_speed", "damage_turn"} do
    assert(city.review(4, why, true) == why and city.review(1, why, false) == why)
end
assert(city.review(5, nil, false) == "great" and city.review(5, nil, true) == "regular")
assert(city.review(2, "unknown", true) == nil)
assert(city.rush(1650, true) == 117 and city.rush(4000, true) == 269.75)
assert(city.review(5, nil, true, true) == "rush")
print("PASS city missing telemetry, review keys, deadlines, override and RNG failure")

local saved, writes = "", 0
local customers = City.new(first, nil, function(value)
    saved, writes = value, writes + 1
end)
local alex, regular = customers.customer(true)
assert(alex == 1 and regular and writes == 0)
local sam, familiar = customers.customer()
assert(sam == 2 and not familiar)
customers.complete(sam, nil)
for _, stars in {1, 2, 3, 4.5, 6, 0/0} do customers.complete(sam, stars) end
for _, id in {0, -1, 1.5, 13, math.huge, 0/0} do customers.complete(id, 5) end
assert(writes == 0)
customers.complete(sam, 4)
assert(writes == 1 and saved == "B")
local other, returning = customers.customer()
assert(other ~= sam and not returning)
local repeatId, repeatFlag = customers.customer()
assert(repeatId == sam and repeatFlag and writes == 1)
customers.complete(alex, 5)
local fresh, forced = customers.customer(false)
assert(fresh == 3 and not forced)
for id = 3, 6 do customers.complete(id, 5) end
assert(saved == "BACDEF")
customers.complete(2, 5)
customers.complete(12, 4)
assert(saved == "CDEFBL" and writes == 8)
local reopened = City.new(first, saved)
assert(reopened.customer(false) == 1) -- evicted
assert(reopened.customer(true) == 2)
assert(reopened.customer(true) == 3)
local isolatedId, isolatedRegular = City.new(last).customer()
assert(isolatedId == 12 and not isolatedRegular)
print("PASS city paid high ratings only, bounded recency, reopen and instance isolation")

for _, invalid in {"AA", "ABCDEFG", "A\0B", "A@", "AM", "a", "12345", string.rep("L", 10000)} do
    local id, known = City.new(first, invalid).customer()
    assert(id == 1 and not known)
end
local offline = City.new(first, "", function() error("read-only storage") end)
offline.complete(1, 5)
assert(offline.customer() == 2)
local knownId, knownFlag = offline.customer()
assert(knownId == 1 and knownFlag)
local previous
for i = 1, 500 do
    local id = offline.customer()
    assert(id ~= previous and id >= 1 and id <= 12)
    if i % 3 ~= 0 then offline.complete(id, 5) end
    previous = id
end
print("PASS city corrupt saves, storage failure and no adjacent customers in a long shift")
