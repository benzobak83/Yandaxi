-- One profile for all characters. Only the tick/settlement owner calls the
-- storage adapter. Rendering and tariff selection can read session.state.
local Profile = {}
local KEY, BACKUP, LEGACY = "driver_profile_v2", "driver_profile_backup_v2", "driver_ratings_v1"

function Profile.level(trips, rating, previous)
    if not rating or trips < 25 then return "comfort" end
    -- Match the phone's displayed hundredths, keeping the raw mean for quotes.
    local shown = tonumber(string.format("%.2f",rating))
    if trips >= 50 and (shown > 3.50 or previous == "business" and shown > 3.20) then
        return "business"
    end
    local hadPlus = previous == "comfort_plus" or previous == "business"
    if shown > 3.00 or hadPlus and shown > 2.80 then return "comfort_plus" end
    return "comfort"
end

local function snapshot(trips, ratings, previous)
    local sum = 0
    for i=1,#ratings do sum += string.byte(ratings,i)-48 end
    local rating = if #ratings > 0 then sum/#ratings else nil
    return table.freeze({
        trips=trips, ratings=ratings, rating=rating,
        level=Profile.level(trips,rating,previous),
    })
end

local EMPTY = snapshot(0,"",nil)

-- Call exactly once per settled receipt, before the next search. Stars and
-- confirmed payment are independent. Cancellations have no receipt.
function Profile.advance(state, receipt)
    if not receipt then return state end
    local paid = receipt.result == "bank" or receipt.result == "wallet"
    local full = paid and not receipt.earlyStop
    local stars, ratings = receipt.stars, state.ratings
    if type(stars) == "number" and stars >= 1 and stars <= 5 and stars%1 == 0 then
        ratings = string.sub(ratings..stars,-100)
    elseif not full then
        return state
    end
    return snapshot(state.trips + (if full then 1 else 0),ratings,state.level)
end

-- The final delimiter detects a truncated window. An empty v2 record after
-- reset is authoritative even when the legacy key still holds old ratings.
local function encode(state)
    return "2:"..state.trips..":"..state.level..":"..state.ratings..":"
end

local function decode(raw)
    if type(raw) ~= "string" or #raw > 140 then return nil end
    local count, level, ratings = raw:match("^2:(%d+):([a-z_]+):([1-5]*):$")
    local trips = tonumber(count)
    if not trips or #count > 12 or #ratings > 100 then return nil end
    local state = snapshot(trips,ratings,level)
    -- Reject inconsistent unlocks, unknown versions and noncanonical counts.
    if encode(state) == raw then return state end
    return nil
end

local function read(storage, key)
    if not storage or type(storage.get) ~= "function" then return false end
    local ok, value, err = pcall(storage.get,key)
    return ok and not err, value
end

local function verifiedWrite(storage, key, value)
    local ok, result, err = pcall(storage.set,key,value)
    local readable, saved = read(storage,key)
    return ok and result ~= false and not err and readable and saved == value,
        if readable then saved else nil
end

local function load(storage)
    local ok, raw = read(storage,KEY)
    if not ok then return EMPTY, "read" end
    if raw ~= nil then
        local state = decode(raw)
        if not state then return EMPTY, "invalid" end
        return state, nil, raw
    end
    -- A missing primary with a backup is a damaged v2 store. Never implicitly
    -- restore an older career (possibly from before a successful reset).
    local checked, backup = read(storage,BACKUP)
    if not checked then return EMPTY, "read" end
    if backup ~= nil then return EMPTY, "recovery" end
    local found, legacy = read(storage,LEGACY)
    if not found then return EMPTY, "read" end
    if legacy == nil then return EMPTY end
    if type(legacy) ~= "string" or #legacy > 100 or legacy:find("[^1-5]") then
        return EMPTY, "invalid"
    end
    return snapshot(#legacy,legacy,nil), nil, nil, legacy
end

function Profile.open(storage)
    local state, problem, saved, legacy = load(storage)
    if not problem and type(storage.set) ~= "function" then problem = "readonly" end
    local session = {state=state, error=problem}

    local function save(nextState)
        if problem then return false end
        -- Recheck the shared source before changing either key. A stale
        -- session must not undo a reset or replace a newer character's trips.
        local _, err, current, old = load(storage)
        if err or current ~= saved or old ~= legacy then
            problem = err or "stale"
            session.error = problem
            return false
        end
        local raw = encode(nextState)
        if not decode(raw) then
            session.error = "invalid"
            return false
        end
        -- The original legacy key already survives the first migration.
        if saved and not verifiedWrite(storage,BACKUP,saved) then
            session.error = "backup"
            return false
        end
        local success, observed = verifiedWrite(storage,KEY,raw)
        if not success then
            -- A setter can throw after writing. Compensate only our attempted
            -- update, retaining the verified backup if rollback also fails.
            if saved and observed ~= saved and not verifiedWrite(storage,KEY,saved) then
                problem = "recovery"
            end
            session.error = problem or "write"
            return false
        end
        saved, legacy, session.error = raw, nil, nil
        return true
    end

    -- Keep normal trip feedback in memory even if storage is unavailable.
    -- A later successful save includes pending trips without replaying credit.
    function session.record(receipt)
        local nextState = Profile.advance(session.state,receipt)
        if nextState == session.state then return false end
        session.state = nextState
        return save(nextState)
    end

    -- The caller owns the separate release / hold screen. Clear history and
    -- shift statistics only on true. No money or settings are part of reset.
    function session.reset(offline, confirmed)
        -- A failed migration has no verified v2 record to roll back to.
        if offline ~= true or confirmed ~= true or legacy ~= nil then return false end
        if not save(EMPTY) then return false end
        session.state = EMPTY
        return true
    end

    if legacy ~= nil then save(state) end
    return session
end

return Profile
