-- Capture the real VISE sprite calls, including native atlas UVs, without a game.
local Display = require("../scripts/lib/yandaxi_display")
local UI = require("../scripts/lib/yandaxi_ui")
local Atlas = require("../scripts/lib/yandaxi_atlas")
local lang = if ...=="en" then "en" else "ru"
local function call(name,_,...)
    if name:find("SPRITE") then print("sprite",...) end
    return 1
end
local frame = Display.new({
    native={call=call,handle_valid=function() return true end},
    gameui={picture_load=function(path) return path end},
    joaat=string.len,log=function(msg) assert(msg:find("display bound"),msg) end,
},Atlas)
assert(frame.acquire(1))
local bill = {id=41,client=1,from=147,to=268,base=206,tip=3,amount=209,stars=5,income=209,
    result="bank",rating=4.2,review="great",tariff="comfort_plus",tripMeters=3000,
    tripSource="curve",fareType="curve",demand=1.5,multiplier=1.1,quotedBase=206,ratingBefore=4.2}
local state = {level="business",trips=60,rating=4.2}
local vehicle = {class="comfort_plus",baseClass="business",reasons={"dirty"}}
local ride:any={phase="offer",id=41,from=147,to=268,meters=545,estimate=true,remaining=14,elapsed=76,
    tariff="comfort_plus",reasons=vehicle.reasons,vehicleStatus=vehicle,level=state.level,
    preview={tariff="comfort_plus",reasons=vehicle.reasons,vehicleStatus=vehicle,level=state.level},
    profile={state=state},city={},client=1,tripMeters=3000,tripEstimate=false,demand=1.5,
    multiplier=1.1,rating=4.2,urgent=true,seconds=125,radius=16,offerDuration=15,distance=56,
    sound=true,amount=206,income=209,count=1,cursor=1,history={bill}}
local function phone(page)
    print("frame",page,386,739)
    assert(frame.draw(UI,ride,"xbox",lang))
end
local function hud(page,mode,value)
    print("frame",page,1920,1080)
    frame.hud(UI,ride,"xbox",lang,mode,value)
end
phone("offer")
hud("offer-hud","offer")
ride.phase,ride.boardStage,ride.passengerDistance,ride.boardRemaining="board","walk",12,8
phone("board")
hud("board-hud","banner")
ride.phase,ride.receipt="receipt",bill
phone("receipt")
ride.phase,ride.receipt,ride.client,ride.remaining="offer",nil,2,15
hud("next","receipt",{bill=bill,left=3,rating=4.2})
frame.hud(UI,ride,"xbox",lang,"offer")
hud("cancel","notice",{kind="cancel",reason="blocked",left=3})
ride.phase,ride.tab="home","profile"
phone("profile")
ride.tab,ride.resetPrompt="reset",{confirm=true,seconds=1.4}
phone("reset")
ride.tab="record"
phone("history")
