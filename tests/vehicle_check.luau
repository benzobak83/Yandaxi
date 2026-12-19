local Vehicle = require("../project/experiments/vehicle")
local Game = require("../scripts/lib/yandaxi_game")
local Ride = require("../scripts/lib/yandaxi_ride")
local create = require("./fake_world")

-- Synthetic only. A and B differ in the last bit above 2^53.
-- A and C share their low 32 bits. Neither a double nor a u32 suffices.
local A, B, C = "0xFA00000000000000", "0xFA00000000000001", "0xFB00000000000000"
local classes = {
    [A]={category="basic", comfort=false},
    [B]={category="standard", comfort=true},
    [C]={category="premium", comfort=true},
}

local function rig()
    local s = create()
    s.model, s.modelReads = A, 0
    local native = s.host.native
    function native.call(name, sig, handle, ...)
        if name == "ENTITY::GET_ENTITY_MODEL" and handle == s.vehicle then
            assert(sig == "h->u64")
            s.modelReads += 1
            if s.failModel then error("model unavailable") end
            return s.model
        end
        if name == "VEHICLE::IS_THIS_MODEL_A_CAR" then
            assert(sig == "u64->b" and handle == s.model)
        end
        return s.call(name, sig, handle, ...)
    end
    local r = Ride.new(Game.new(s.host, s.dispatch), nil, nil, s.random)
    local read = Vehicle.reader(native)
    function s.preview(manualEconomy)
        return Vehicle.forSearch(r, s.player, read, classes, manualEconomy)
    end
    function s.tick(dt, command)
        local event, err = Ride.step(r, s.player, dt, command)
        assert(event ~= "error", tostring(err))
        return event
    end
    return s, r
end

do
    local s = rig()
    for model, rule in classes do
        s.model = model
        for _, economy in {false, true} do
            local result = s.preview(economy)
            assert(result.reason == "known" and result.model == model and result.cab == s.cab)
            assert(result.category == rule.category and result.comfort == rule.comfort)
            assert(result.economy == (economy or model == A))
        end
    end
    s.doors, s.seats = 2, 1
    s.model = B
    assert(s.preview(false).comfort == true)
    s.doors, s.seats = 8, 6
    s.model = A
    assert(s.preview(false).comfort == false)
end
print("PASS exact VISE u64, three synthetic classes, manual Economy and independent seating")

for _, economy in {false, true} do
    local s, r = rig()
    local function fallback(reason)
        local result = s.preview(economy)
        assert(result.reason == reason and result.comfort == nil and result.economy == economy)
    end
    assert(s.preview(economy).comfort == false)
    s.model = "0xFA00000000000002"
    fallback("unknown")
    assert(s.preview(economy).model == s.model)
    for _, bad in {false, 42, "", "0xFF", "0x0000000000000000", "0xFA0000000000000G", A.."0"} do
        s.model = bad
        fallback("invalid")
    end
    s.model = nil
    fallback("missing")
    s.model, s.failModel = A, true
    fallback("api")
    local reads = s.modelReads
    s.vehicle = nil
    fallback("missing")
    s.vehicle, s.gone = s.cab, s.cab
    fallback("missing")
    s.gone, s.driver = nil, "another driver"
    fallback("missing")
    s.driver = s.player
    s.host.native.handle_valid = function(handle) return handle ~= s.cab end
    fallback("missing")
    assert(s.modelReads == reads)
    local function substitute() return s.cab, A end
    local function unknown(rules)
        local result = Vehicle.forSearch(r, s.player, substitute, rules, economy)
        assert(result.reason == "unknown" and result.model == A and result.economy == economy)
        assert(result.category == nil and result.comfort == nil)
    end
    local broken = {__index=function() error("classification lookup failed") end}
    unknown(nil)
    unknown(42)
    unknown({})
    unknown({[A]=42})
    unknown({[A]={comfort=false}})
    unknown(setmetatable({}, broken))
    unknown({[A]=setmetatable({category="basic"}, broken)})
end
print("PASS both preferences survive unavailable models and malformed classification tables")

local function driving()
    local s, r = rig()
    local preference = r.economy
    local function offer(amount)
        local result = s.preview(preference)
        assert(result.cab == s.vehicle and result.model == s.model)
        r.economy = result.economy
        s.tick(0, "accept")
        assert(r.phase == "checking" and r.amount == amount)
        assert(s.preview(preference) == nil)
        assert(s.tick(2) == "alert" and r.phase == "offer" and r.amount == amount)
        assert(s.preview(preference) == nil)
    end
    s.vehicle = "other cab"
    offer(24)
    s.tick(0, "skip")
    assert(r.phase == "home")
    s.vehicle, s.model = s.cab, B
    offer(32)
    s.tick(0, "accept")
    assert(r.phase == "pickup")
    local reads = s.modelReads
    s.model = A
    assert(s.preview(true) == nil and s.modelReads == reads)
    s.at(1)
    s.tick(0)
    assert(r.phase == "board")
    s.inside, s.walking, s.sitting = true, false, s.entered[1]
    s.tick(0.1)
    assert(r.phase == "drive" and r.amount == 32)
    return s, r, offer, reads
end

do
    local s, r, offer, reads = driving()
    s.vehicle, s.speed = "other cab", 5
    assert(s.preview(false) == nil and s.modelReads == reads)
    s.tick(0.1)
    assert(r.phase == "cancel" and r.cancelReason == "driver" and r.amount == 32 and s.leaves == 0)
    assert(s.preview(false) == nil)
    s.speed = 0
    s.tick(0.1)
    assert(s.leaves == 1)
    s.inside, s.walking = false, true
    s.tick(0.1)
    assert(r.phase == "home" and r.reason == "driver" and not r.receipt and s.writes == 0)
    offer(24)
end
print("PASS fresh tariff per search, Game and Ride cancel without payout on cab change")

for _, uncertain in {false, true} do
    local s, r = driving()
    s.uncertain = uncertain
    s.at(2)
    s.tick(0.1)
    assert(r.phase == "exit" and s.writes == 0 and s.preview(false) == nil)
    s.inside, s.walking = false, true
    s.tick(0.1)
    assert(r.receipt.base == 32 and r.receipt.amount == 32 and s.writes == 1 and s.balance == 132)
    if uncertain then
        -- Only an unconfirmed credit keeps Ride in receipt until explicit restart.
        local receipt = r.receipt
        assert(r.phase == "receipt" and receipt.result == "unknown")
        s.model = B
        assert(s.preview(false).economy == false)
        s.vehicle, s.model = "replacement cab", A
        local nextOrder = s.preview(false)
        assert(nextOrder.cab == s.vehicle and nextOrder.model == A and nextOrder.economy == true)
        r.economy = nextOrder.economy
        s.tick(0, "skip")
        assert(r.phase == "checking" and r.amount == 24)
        assert(s.tick(2) == "alert" and r.phase == "offer" and r.amount == 24)
        assert(receipt.amount == 32 and s.writes == 1)
    else
        assert(r.phase == "checking" and s.preview(false) == nil)
    end
end
print("PASS locked price, one simulated credit and fresh tariff on cab change at receipt")
