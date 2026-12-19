-- One invitation and at most one passenger. Time is active game time in seconds.
local Ride = {}
local OFFER, STALL = 15, 30
local BOARD_LIMIT = 30
local DRIVER_LIMIT = 30
local MAJOR_BODY_LOSS = 0.08
local EPSILON = 1e-6
local TIP = 2
local MAX_TIP, MAX_RUSH_TIP = 10, 100
local quality = {
    {loss=0.20, stars=1, chance=0},
    {loss=0.10, stars=2, chance=5},
    {loss=0.03, stars=3, chance=15},
    {loss=0.00, stars=4, chance=30},
}

-- One digit per assessed ride, oldest first. Independent of session receipts.
local function average(ratings)
    if #ratings == 0 then return nil end
    local sum = 0
    for i=1,#ratings do sum += string.byte(ratings,i)-48 end
    return sum/#ratings
end

function Ride.new(world, ratings, saveRatings, random, city)
    ratings = ratings or ""
    return {world=world, phase="home", id=0, income=0, amount=32, remaining=0,
        city=city, dev={experimental=true}, demand=1, multiplier=1, locked=false,
        regular=false, urgent=false,
        ratings=ratings, rating=average(ratings), saveRatings=saveRatings, random=random or math.random,
        history={}, count=0, cursor=1, sound=true, economy=false}
end

function Ride.active(r)
    return r.phase ~= "home" and r.phase ~= "receipt"
end

function Ride.trace(r, event, details, unsafe)
    if r.world.rideEvent then
        pcall(r.world.rideEvent,event,r.phase,r.seat,details,unsafe)
    end
end

local function clearRush(r)
    r.urgent, r.seconds, r.limit, r.rushWon = false, nil, nil, nil
end

-- The profile owns the driver's choice. A car restriction lasts one order.
local function clearOrder(r)
    r.driverWait, r.earlyStop, r.kerb, r.partial = nil,nil,nil,nil
    if r.locked then r.economy = r.preferredEconomy end
    r.locked, r.preferredEconomy = false, nil
    r.tripMeters, r.tripEstimate, r.tripSource, r.client, r.options = nil, nil, nil, nil, nil
    r.demand, r.multiplier, r.regular = 1, 1, false
    clearRush(r)
end

local function finish(r, reason)
    clearOrder(r)
    r.confirm, r.tab = nil, nil
    r.phase, r.reason, r.passenger = "home", reason, false
    r.seat, r.entering, r.remaining = nil, false, 0
    r.health = nil
    r.world.release()
end

-- A cancellation is never a paid drop-off.
-- Wait for a stop before requesting exit, and never settle this order.
local function cancel(r, reason)
    Ride.trace(r,"cancel","reason="..reason)
    r.confirm = nil
    r.driverWait, r.earlyStop, r.kerb, r.partial = nil,nil,nil,nil
    r.world.clearRoutes()
    clearRush(r)
    if r.passenger and r.world.alive() then
        if (r.phase=="pickup" or r.phase=="board") and r.world.clearOfVehicles() and not r.world.entering() then
            finish(r,reason)
            return
        end
        r.phase, r.cancelReason, r.retry, r.reason = "cancel", reason, 0, nil
        if r.world.inCab() then return end
    end
    finish(r, reason)
end

function Ride.reset(r, stale)
    if stale then
        r.world.forget()
    else
        if r.passenger then
            local ok, requested = pcall(r.world.leave)
            -- The reset event already sampled the cab when safe.
            if ok and requested then Ride.trace(r,"leave","reason=reset",true) end
        end
        r.world.release()
    end
    local fresh = Ride.new(r.world,r.ratings,r.saveRatings,r.random,r.city)
    fresh.dev = r.dev
    table.clear(r)
    for k,v in fresh do r[k] = v end
end

-- Motion samples at ~5 Hz. Require sustained lateral force or a slide,
-- not one noisy frame. Straight-line braking never counts as a turn.
local function comfort(r,dt)
    local m = r.motion
    m.time += dt
    if m.time+EPSILON<0.2 or m.strikes>=2 then return end
    local t = m.time
    m.time=0
    local ok,x,y,side = pcall(r.world.motion)
    if not ok or not x or t>0.5 then
        m.x,m.fast,m.turn=nil,0,0
        return
    end
    local speed = math.sqrt(x*x+y*y)
    local lateral = if m.x and speed>0 then math.abs(x*m.y-y*m.x)/(speed*t) else 0
    m.x,m.y=x,y
    m.cooldown=math.max(0,m.cooldown-t)
    if m.cooldown>0 then return end
    m.fast = if speed>120/3.6 then m.fast+t else 0
    m.turn = if speed>10 and (side>=6 or lateral>=8) then m.turn+t else 0
    if m.fast+EPSILON>=3 or m.turn+EPSILON>=0.6 then
        m.reason = if m.fast+EPSILON>=3 then "speed" else "turn"
        m.strikes+=1
        m.fast,m.turn,m.cooldown=0,0,4
    end
end

-- Health channels are fractions. Track new lows from boarding so a rebound
-- cannot replay an impact. Advance the baseline even for ignored wear.
local function sampleDamage(r)
    local health = r.world.health()
    local low = r.health
    if not low or not health then
        r.missedSamples += 1
        return nil
    end
    local body = math.max(0,low.body-health.body)
    local engine = math.max(0,low.engine-health.engine)
    -- A damaged engine may keep deteriorating. Require a clear engine
    -- step, or a fresh loss on both channels above body sensor noise.
    -- Missed samples widen the wear window but never erase a body hit.
    local consecutive = r.missedSamples==0
    local wear = low.engine<1 and engine+EPSILON<0.005*(1+r.missedSamples)
    local combined = body>0.0001+EPSILON and not r.engineWear and r.missedSamples==0
    r.engineWear = wear and engine>EPSILON
    r.missedSamples = 0
    low.body = math.min(low.body,health.body)
    low.engine = math.min(low.engine,health.engine)
    if wear and not combined then engine = 0 end
    local hit = body+engine+EPSILON>=0.001
    local newHit = hit and not r.takingDamage
    r.takingDamage = hit
    if hit then r.damageLoss += body+engine end
    -- Never infer a series of crashes from engine wear or a telemetry gap.
    return newHit, newHit and consecutive and body+EPSILON>=MAJOR_BODY_LOSS
end

local function assess(r)
    if r.earlyStop then return 1,0,"damage" end
    -- The first on-time stop decides the rating, even if health is unavailable.
    if r.rushWon then return 5, r.city.tip(5,r.regular,true), nil end
    if sampleDamage(r)==nil then return nil, 0, nil end
    local loss = r.damageLoss
    local stars = 5
    if loss > 0 then
        for _,band in quality do
            if loss + EPSILON >= band.loss then
                stars = band.stars
                break
            end
        end
    end
    local why
    if not r.urgent then
        stars = math.max(1,stars-r.motion.strikes)
        why = r.motion.reason
    end
    if loss>0 then why = if why then "damage_"..why else "damage" end
    if r.city then
        return stars, r.city.tip(stars,r.regular,false), why
    end
    local chance = if stars==5 then 50 else quality[stars].chance
    return stars, if r.random(1,100) <= chance then TIP else 0, why
end

local function search(r,player)
    clearOrder(r)
    r.reason, r.meters, r.estimate = nil, nil, nil
    local w = r.world
    if r.city then
        r.options = table.clone(r.dev)
        w.experimental = r.options.experimental
    end
    r.amount = if r.economy then 24 else 32
    -- Prepare selects the cab and account. The actual fare is known only
    -- after routing, including any replacement pickup.
    local why = w.prepare(player,if r.city then 0 else r.amount+TIP)
    if why then return finish(r,why) end
    if r.city and r.options.experimental then
        local ok, allowed = pcall(w.comfortAllowed)
        if ok and allowed==false then
            r.locked, r.preferredEconomy, r.economy = true, r.economy, true
        end
    end
    r.phase, r.elapsed, r.replanned = "checking", 0, false
    r.delay, r.probeStart = r.random(2,10), 0
    return nil
end

local function quote(r)
    local w, city, options = r.world, r.city, r.options
    local meters = r.tripMeters
    if type(meters)~="number" or not (meters>0 and meters<math.huge) then
        meters, r.tripMeters = nil, nil
    end
    -- The estimate flag describes display precision, not the measurement source.
    if not options.experimental or r.tripSource~="curve" then meters = nil end
    r.demand = options.demand or w.demand()
    r.amount, r.multiplier = city.quote(r.economy,r.rating,meters,r.demand,options.experimental)
    if meters then
        r.limit = city.rush(meters,options.urgent)
        r.seconds, r.urgent = r.limit, r.limit~=nil
    end
    if not w.capacity(r.amount + (if r.urgent then MAX_RUSH_TIP else MAX_TIP)) then return false end
    r.client, r.regular = city.customer(options.regular)
    return true
end

local function speak(r,caption,line)
    r.caption, r.captionTime = caption, 2.8
    local ok,said = pcall(r.world.say,line)
    return ok and said==true
end

local function settle(r,player)
    local stars, tip, why = assess(r)
    local base = r.partial or r.amount
    local receipt = {id=r.id, from=r.from, to=r.to, why=why, result="unknown", income=r.income,
        base=base, tip=tip, stars=stars, amount=base+tip, earlyStop=r.earlyStop}
    if r.city then
        if not r.earlyStop then receipt.tripMeters, receipt.tripEstimate = r.tripMeters, r.tripEstimate end
        receipt.demand, receipt.multiplier = r.demand, r.multiplier
        receipt.economy, receipt.locked = r.economy, r.locked
        receipt.client, receipt.regular = r.client, r.regular
        receipt.urgent, receipt.seconds, receipt.rushWon = r.urgent and not r.earlyStop, r.seconds, r.rushWon==true
        if stars then receipt.review = r.city.review(stars,why,r.regular,receipt.rushWon) end
    end
    -- Commit terminal state before calling the external API. Even an exception
    -- after a real write cannot trigger another attempt on a future frame.
    r.phase, r.receipt, r.passenger = "receipt", receipt, false
    r.world.remember(true)
    local ok, result = pcall(r.world.credit,receipt.amount)
    if ok and (result == "bank" or result == "wallet") then
        receipt.result = result
        r.income += receipt.amount
        receipt.income = r.income
        r.count += 1
        table.insert(r.history,1,receipt)
        if #r.history > 30 then table.remove(r.history) end
        if r.city then r.city.complete(r.client,stars) end
    end
    if stars then
        r.ratings = string.sub(r.ratings..stars,-100)
        r.rating = average(r.ratings)
        if r.saveRatings then pcall(r.saveRatings,r.ratings) end
    end
    r.world.release()
    if receipt.result~="unknown" then search(r,player) end
end

-- A replacement has the same camera, route and identity checks as the first fare.
local function replacePassenger(r)
    r.world.releasePassenger()
    r.phase,r.reason,r.passenger,r.seat = "pickup",nil,false,nil
    r.entering,r.signalled = false,false
    r.scan,r.stageTime = 0,0
    r.replacements+=1
    if r.replacements<=3 then r.world.preparePassenger(r.replacements) end
end

local function stagePassenger(r,player,range)
    if r.replacements>3 then return end
    local ready,expired=r.world.stagePassenger(player,range,r.stageTime)
    if expired then
        replacePassenger(r)
        return
    end
    r.passenger=ready
    r.scan=if ready then 0 else 0.2
end

local function board(r, dt, player)
    local w = r.world
    local actual = w.passengerSeat(r.seat)
    if actual~=nil then
        w.boardEvent("seated",r.boardTime,actual)
        r.seat = actual
        if not w.route(true) then return cancel(r,"road") end
        r.health = w.health()
        r.motion = {time=0,fast=0,turn=0,cooldown=0,strikes=0}
        r.caption, r.captionTime = nil, nil
        pcall(w.say,"hello")
        r.damageLoss, r.takingDamage = 0,false
        r.missedSamples, r.engineWear = 0,false
        r.damageTimer, r.complaintTimer = 0,0
        r.distance = w.range(true)
        r.initialGap, r.crashes, r.lastCrash = r.distance, 0, nil
        r.waitVoice, r.thanked = false,nil
        r.phase, r.reason, r.unseated, r.seatMissing = "drive", nil, 0, false
        r.elapsed = 0
        return
    end
    if r.boardTime+EPSILON>=BOARD_LIMIT then
        w.boardEvent("timeout, order cancelled",r.boardTime)
        return cancel(r,"blocked")
    end
    r.stalled += dt
    r.attempt += dt
    r.distance = w.range(false)
    if not w.stopped() or r.distance>w.radius then
        r.reason = if r.distance>w.radius then "pickup" else "stop"
        r.stalled = 0
        if not r.entering then r.seat = nil end
        return
    end
    -- Walking and entering are separate tasks. Retargeting clears both.
    -- Allow one extra second for the seat handles to catch up.
    r.reason = nil
    local best: {[number]: number} = r.best
    local gap: number?
    if r.entering then
        if r.attempt < w.entryTimeout+1 and not w.takenByOther(r.seat) then return end
    elseif r.seat~=nil then
        gap = w.gap(r.seat)
        if gap + 0.6 < best[r.seat] then
            r.stalled, r.attempt, best[r.seat] = 0, 0, gap
        end
    end
    -- Keep the same passenger and deadline when another door is available.
    local alternate: number?
    if r.stalled>=16 or r.entering then
        if not w.readyToBoard() then return end
        if not w.hasFreeSeat() then return cancel(r,"full") end
        w.boardEvent(if r.entering then "entry failed" else "stalled",r.boardTime,r.seat)
        if r.entering or (r.seat~=nil and not r.switched) then
            r.failedSeat = r.seat
            alternate = w.choose(nil,r.failedSeat)
        end
        if alternate==nil then
            replacePassenger(r)
            stagePassenger(r,player,r.distance)
            return
        end
        r.entering, r.stalled, gap = false, 0, nil
    end
    local approach = false
    if gap==nil or r.attempt >= 10 or not w.hasFreeSeat(r.seat) then
        if not alternate and r.seat~=nil and not w.readyToBoard() then return end
        local seat: number? = alternate or w.choose(r.seat,r.failedSeat)
        -- If the alternate fills, the previously failed door may be the only option.
        if seat==nil and r.failedSeat~=nil and w.hasFreeSeat(r.failedSeat) then
            seat,r.failedSeat = r.failedSeat,nil
        end
        if seat==nil then
            r.reason = "full"
            return
        end
        w.boardEvent(if r.seat==nil then "selected" else "retry",r.boardTime,seat)
        if r.seat~=nil and seat~=r.seat then r.switched=true end
        r.seat, r.attempt = seat, 0
        -- A retry is not progress. Only physical movement towards a door is.
        approach = true
        gap = w.gap(seat)
        best[seat] = math.min(best[seat], gap)
    end
    if gap <= 1.6 and w.enter(r.seat) then
        r.entering, r.attempt, r.stalled = true, 0, 0
    elseif approach then
        w.approach(r.seat)
    end
    return
end

local function account(r, command)
    if command == "back" then
        if r.tab == "record" then r.tab = "income" else r.tab = nil end
    elseif r.tab == "profile" then
        if command == "accept" then
            r.sound = not r.sound
        elseif command == "skip" then
            return "listen"
        elseif command == "left" or command == "right" then
            r.economy = not r.economy
        end
    elseif r.tab == "record" and command == "accept" then
        r.tab = nil
    elseif r.tab == "income" and #r.history > 0 then
        if command == "accept" then r.tab = "record"
        elseif command == "left" then r.cursor = (r.cursor-2) % #r.history + 1
        elseif command == "right" then r.cursor = r.cursor % #r.history + 1 end
    end
    return nil
end

-- The destination gap is available even when GPS returned no curve. Net
-- progress never rewards detours. Freeze the reduced fare before the exit.
local function requestStop(r)
    r.earlyStop = true
    r.kerbTimer = 0
    r.rushWon, r.seconds = false, nil
    r.world.clearRoutes()
    local fraction = 1-r.distance/math.max(1,r.initialGap)
    r.partial = math.clamp(math.floor(r.amount*fraction),1,math.floor(r.amount*0.9))
    Ride.trace(r,"early_stop","reason=impacts amount="..r.partial)
end

local function driverAbsent(r,away,dt)
    if not away and not r.driverWait then return false end
    local left = (r.driverWait or DRIVER_LIMIT)-dt
    if left<=EPSILON then
        cancel(r,"driver")
        return true
    end
    if not away then
        Ride.trace(r,"returned","reason=driver")
        r.driverWait = nil
        return false
    end
    if not r.driverWait then
        Ride.trace(r,"waiting","reason=driver")
        r.motion.x,r.motion.fast,r.motion.turn,r.motion.time = nil,0,0,0
    end
    r.driverWait = left
    if not r.waitVoice and left<=DRIVER_LIMIT-3 and r.complaintTimer<=0 and not r.earlyStop then
        r.waitVoice = true
        pcall(r.world.say,"waiting")
        r.complaintTimer = 6
    end
    return true
end

local function update(r, player, dt, command)
    local w, phase = r.world, r.phase
    local away = false
    if phase == "receipt" and command == "skip" then
        phase, r.phase, command = "home", "home", "accept"
    end
    if phase == "home" then
        if r.tab then return account(r,command) end
        if command == "left" then
            r.tab, r.cursor = "income", 1
            return
        end
        if command == "right" then
            r.tab = "profile"
            return
        end
        if command ~= "accept" then return end
        r.receipt = nil
        search(r,player)
    elseif phase == "receipt" then
        if command == "accept" then
            clearOrder(r)
            r.phase = "home"
        end
        return
    elseif phase == "cancel" then
        if not w.inCab() then return finish(r,r.cancelReason) end
        r.retry -= dt
        if r.retry <= 0 and w.leave() then
            Ride.trace(r,"leave","reason="..r.cancelReason)
            r.retry = 8
        end
        return
    else
        local why = w.check(player, phase == "offer" or phase == "checking" or phase == "pickup",phase=="drive")
        away = why=="away" and phase=="drive"
        if why and not away then return cancel(r,why) end
        if r.passenger and not w.alive() then
            if phase~="pickup" and phase~="board" then return cancel(r,"lost") end
            replacePassenger(r)
            phase = "pickup"
        end
        if phase=="pickup" or phase=="board" or phase=="drive" then
            if command=="skip" then
                if r.confirm then return cancel(r,"cancelled") end
                r.confirm = true
            elseif r.confirm and (command=="accept" or command=="back") then
                r.confirm = nil
            end
        end
        if (phase=="pickup" or phase=="board") and r.boardTime then
            r.boardTime += dt
            -- A confirmed seat at exactly 30 s wins. A late seat cannot start a fare.
            if r.boardTime>BOARD_LIMIT+EPSILON or (phase=="pickup" and r.boardTime+EPSILON>=BOARD_LIMIT) then
                w.boardEvent("timeout, order cancelled",r.boardTime)
                return cancel(r,"blocked")
            end
        end
    end

    if r.phase == "checking" then
        if phase == "checking" then r.elapsed += dt end
        -- The receipt stays visible briefly while the next route is checked.
        if r.receipt then
            if command=="accept" then return finish(r,nil) end
            if command=="skip" or r.elapsed>=2 then r.receipt=nil end
        elseif command=="skip" then return finish(r,nil) end
        if not r.meters then
            r.meters, r.estimate, r.tripMeters, r.tripEstimate, r.tripSource = w.roads(r.elapsed-r.probeStart)
            if r.meters == false or (not r.meters and r.elapsed>=10) then
                if not r.replanned and r.elapsed<5 and w.plan(nil) then
                    r.replanned, r.probeStart, r.meters = true, r.elapsed, nil
                    return
                end
                r.meters, r.estimate, r.tripMeters, r.tripEstimate, r.tripSource = w.fallbackPickup()
                if r.meters==false then return finish(r,"road") end
            end
        end
        if r.meters and r.elapsed+EPSILON >= r.delay then
            if r.city and not quote(r) then return finish(r,"money") end
            r.phase, r.remaining, r.receipt = "offer", OFFER, nil
            r.from,r.to = w.from,w.to
            w.remember(false)
            return "alert"
        end
    elseif phase == "offer" then
        r.remaining -= dt
        local expired = r.remaining < 1e-6
        if expired or command == "skip" then
            finish(r, if expired then "expired" else "skipped")
        elseif command == "left" and r.urgent then
            clearRush(r)
        elseif command == "accept" then
            if not w.route(false) then return cancel(r,"road") end
            r.id += 1
            r.phase, r.scan, r.signalled = "pickup", 0, false
            r.waiting = nil
            r.stageTime, r.replacements, r.boardTime, r.failedSeat = 0, 0, nil, nil
            w.preparePassenger(0)
            r.distance = w.range(false)
            if r.distance<=150 then stagePassenger(r,player,r.distance) end
        end
    elseif phase == "pickup" then
        local range = w.range(false)
        r.distance = range
        local stopped = range <= w.radius and w.stopped()
        if stopped and not r.boardTime then r.boardTime = 0 end
        r.waiting = if stopped then r.boardTime else nil
        r.stageTime += dt
        r.scan -= dt
        if not r.passenger then
            if stopped and not w.hasFreeSeat() then return cancel(r,"full") end
            if r.replacements>3 then return cancel(r,"blocked") end
            if r.replacements>0 and r.boardTime and not stopped then return end
            if r.scan<=EPSILON or (stopped and r.boardTime==0) then
                stagePassenger(r,player,range)
            end
        end
        if stopped then
            if not r.passenger then return end
            r.phase, r.reason = "board", nil
            r.stalled, r.attempt, r.seat, r.switched = 0, 0, nil, false
            r.entering = false
            r.best = {[0]=math.huge,math.huge,math.huge}
            board(r,0,player)
        elseif r.passenger and (r.scan<=EPSILON or (not r.signalled and range<=42)) then
            w.waitForCab(player,range)
            r.scan=0.2
            if range<=42 then r.signalled = true end
        end
    elseif phase == "board" then
        board(r,dt,player)
    elseif phase == "drive" then
        r.elapsed += dt
        r.complaintTimer -= dt
        if r.urgent and r.rushWon==nil then
            r.seconds = math.max(0,r.limit-r.elapsed)
            if away and r.seconds==0 then r.rushWon = false end
        end
        -- A seat lookup can lag behind the in-vehicle flag after boarding.
        local actual = w.passengerSeat(r.seat)
        if actual==nil then
            if not r.seatMissing then Ride.trace(r,"seat_missing","mission=false") end
            r.seatMissing = true
            r.unseated += dt
            if (r.unseated >= 2 and w.clearOfVehicles()) or
                (r.unseated >= STALL and not (w.stillSeated and w.stillSeated(r.seat))) then
                return cancel(r,"lost")
            end
            -- Keep the last seat for retries. A confirmed passenger can still
            -- reach the first stop on the very frame the deadline expires.
        else
            if r.seatMissing then Ride.trace(r,"seat_found","mission=false") end
            r.seat, r.unseated, r.seatMissing = actual, 0, false
        end
        if driverAbsent(r,away,dt) then return end
        if actual==nil and (not r.urgent or not w.inCab() or r.earlyStop) then return end
        local strikes = r.motion.strikes
        comfort(r,dt)
        local complaint = if strikes<r.motion.strikes then r.motion.reason else nil
        r.damageTimer -= dt
        r.distance = w.range(true)
        local arrived = r.distance <= w.radius and w.stopped()
        local line = "grumble"
        if (r.damageTimer<=0 or arrived) and r.health then
            r.damageTimer = 0.5
            local hit,major = sampleDamage(r)
            if hit then complaint = "damage" end
            if major and not arrived and not r.earlyStop and actual~=nil then
                line = "impact"
                if not r.lastCrash or r.elapsed-r.lastCrash>=3 then
                    r.crashes+=1
                    r.lastCrash = r.elapsed
                    if r.crashes>=2 then
                        requestStop(r)
                        if r.complaintTimer<=0 then pcall(w.say,"protest") end
                        r.complaintTimer = 6
                        return
                    end
                end
            end
        end
        if r.earlyStop then
            if not w.stopped() then return end
            if not arrived then
                r.kerbTimer -= dt
                if r.kerbTimer>0 then return end
                r.kerbTimer = 0.5
                local ok,kerb = pcall(w.earlyKerb,r.seat)
                if not ok or not kerb then return end
                r.kerb = kerb
            else
                r.kerb = nil
            end
            arrived = true
        end
        -- Count the interval up to the first stop, including the deadline.
        -- A delayed exit task must not cost the driver the bonus.
        if r.urgent and r.rushWon==nil and (arrived or r.seconds==0) then
            r.rushWon = arrived and r.elapsed<=r.limit+EPSILON
        end
        if arrived and w.leave() then
            Ride.trace(r,"leave",if r.earlyStop then "reason=early_stop" else "reason=arrival")
            r.phase, r.elapsed, r.retry, r.duration, r.confirm = "exit", 0, 8, r.elapsed, nil
            local unhappy = not r.rushWon and (r.damageLoss>0 or (not r.urgent and r.motion.strikes>0))
            r.farewell = if unhappy then "curt" else "bye"
            r.saidBye = speak(r,r.farewell,if r.thanked and not unhappy then "goodbye" else r.farewell)
        elseif complaint and r.complaintTimer<=0 then
            speak(r,complaint,line)
            r.complaintTimer = 6
        elseif not arrived and r.thanked==nil and r.distance>w.radius and r.distance<=45
            and r.elapsed>=15 and r.damageLoss==0 and r.motion.strikes==0 and r.complaintTimer<=0
            and r.health and actual~=nil and not w.stopped() then
            local ok,said = pcall(w.say,"thanks")
            r.thanked = ok and said==true
        end
    elseif phase == "exit" then
        r.elapsed += dt
        r.damageTimer -= dt
        if r.damageTimer<=0 and r.health then
            r.damageTimer = 0.5
            sampleDamage(r)
        end
        local ready = if r.kerb then w.atKerb(r.kerb) else w.stopped() and w.range(true) <= w.radius
        if r.elapsed >= STALL then
            cancel(r,"blocked")
        elseif w.outside() then
            if ready then
                if not r.saidBye then pcall(w.say,if r.thanked and r.farewell=="bye" then "goodbye" else r.farewell) end
                settle(r,player)
            else cancel(r,"blocked") end
        elseif r.elapsed >= r.retry then
            r.reason = "move"
            if ready and w.leave() then
                Ride.trace(r,"leave","reason=arrival_retry")
                r.retry = r.elapsed + 8
            end
        end
    end
    return nil
end

function Ride.step(r: {phase: string}, player, dt: number, command: string?)
    local ok, event = pcall(update,r,player,dt,command)
    if ok then return event end
    if r.phase ~= "receipt" and r.phase ~= "cancel" then pcall(cancel,r,"offline") end
    return "error", event
end

return Ride
