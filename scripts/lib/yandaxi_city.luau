--!strict
-- Offer terms and customer history. Ride owns payment, ratings and the clock.
local City = {}
local CLIENTS, REMEMBER, RETURN_CHANCE = 12, 6, 25
local TIP_CHANCE = {0, 5, 15, 30, 50}
local REGULAR_BONUS = 15
local MAX_TIP, MAX_RUSH_FACTOR = 10, 10

local function maxTip(urgent: boolean): number
    return MAX_TIP * (if urgent then MAX_RUSH_FACTOR else 1)
end
local complaints = {damage=true, speed=true, turn=true, damage_speed=true, damage_turn=true}

local function integer(x: number?, low: number, high: number): boolean
    return type(x) == "number" and x >= low and x <= high and x % 1 == 0
end

-- Ignore corrupt route measurements for both the fare and the deadline.
local function usable(meters: number?): boolean
    return type(meters) == "number" and meters > 0 and meters <= 30000
end

local function quote(economy: boolean, rating: number?, tripMeters: number?, demand: number, experimental: boolean)
    if demand ~= 1.5 and demand ~= 2 and demand ~= 3 then demand = 1 end
    if not experimental or not tripMeters or not usable(tripMeters) then
        return (if economy then 24 else 32) * demand, 1
    end
    local multiplier = 1
    if rating and rating >= 1 and rating <= 5 then
        multiplier = 0.7 + 0.4 * (math.min(rating, 4) - 1) / 3
    end
    local raw = (16 + 8 * tripMeters / 1000) * (if economy then 1 else 1.2) * multiplier * demand
    -- One rounding after all factors, compensating for binary error at $x.50.
    return math.max(8, math.round(raw + 1e-12)), multiplier
end

local function review(stars: number?, why: string?, regular: boolean, rushWon: boolean?): string?
    if not stars or not integer(stars, 1, 5) then return nil end
    if rushWon then return "rush" end
    if why and complaints[why] then return why end
    if stars < 4 then return nil end
    return if regular then "regular" else "great"
end

-- VISE string, oldest first. One ASCII letter per client (A=1 ... L=12).
local function restore(saved: string?): {number}
    local ids: {number} = {}
    if type(saved) ~= "string" or #saved > REMEMBER then return ids end
    for i = 1, #saved do
        local id = string.byte(saved, i) - 64
        if id < 1 or id > CLIENTS or table.find(ids, id) then return {} end
        table.insert(ids, id)
    end
    return ids
end

function City.new(random: ((number, number) -> number)?, saved: string?, save: ((string) -> ())?)
    local draw: (number, number) -> number = random or math.random
    local known = restore(saved)
    local last = known[#known]
    local city = {quote=quote, review=review, maxTip=maxTip}

    local function roll(low: number, high: number): number?
        local ok, n = pcall(draw, low, high)
        if ok and integer(n, low, high) then return n end
        return nil
    end

    function city.customer(forceRegular: boolean?): (number, boolean)
        local returning, new = {}, {}
        for id = 1, CLIENTS do
            if id ~= last then
                table.insert(if table.find(known, id) then returning else new, id)
            end
        end
        local regular = if forceRegular ~= nil then forceRegular
            else #returning > 0 and (roll(1, 100) or 101) <= RETURN_CHANCE
        -- A forced regular can repeat the sole familiar name. On a fresh
        -- profile, simulate the flag without writing an unearned customer.
        local pool = new
        if regular and #known > 0 then
            pool = if #returning > 0 then returning else known
        end
        last = pool[roll(1, #pool) or 1]
        return last, regular
    end

    -- Call only after a confirmed credit. A storage failure must not abort settlement.
    function city.complete(id: number, stars: number?)
        if not integer(id, 1, CLIENTS) or (stars ~= 4 and stars ~= 5) then return end
        last = id
        local index = table.find(known, id)
        if index then table.remove(known, index) end
        table.insert(known, id)
        if #known > REMEMBER then table.remove(known, 1) end
        if save then
            local letters = {}
            for _, client in known do table.insert(letters, string.char(64 + client)) end
            pcall(save, table.concat(letters))
        end
    end

    function city.tip(stars: number?, regular: boolean, rushWon: boolean): number
        if not stars or not integer(stars, 2, 5) then return 0 end
        local chance = TIP_CHANCE[stars]
        if regular and stars >= 4 then chance += REGULAR_BONUS end
        if (roll(1, 100) or 101) > chance then return 0 end
        local tip = roll(1, MAX_TIP) or 0
        if tip > 0 and rushWon and stars >= 4 then tip *= roll(3, MAX_RUSH_FACTOR) or 1 end
        return tip
    end

    function city.rush(tripMeters: number?, forceUrgent: boolean?): number?
        if not tripMeters or not usable(tripMeters) or forceUrgent == false then return nil end
        if not forceUrgent and (roll(1, 100) or 101) > 10 then return nil end
        -- Keep 65% of the entire previous allowance, including the stop buffer.
        local ms = math.floor(tripMeters * 100)
        if tripMeters > ms / 100 then ms += 1 end
        return (15000 + ms) * 65 / 100000
    end

    return city
end

return City
