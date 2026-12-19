local Display = require("../scripts/lib/yandaxi_display")
local UI = require("../scripts/lib/yandaxi_ui")
local Ride = require("../scripts/lib/yandaxi_ride")
local Atlas = require("../scripts/lib/yandaxi_atlas")
local Remote = require("../scripts/lib/yandaxi_remote")

for _,lang in {"ru","en"} do
    local pics,freed,draws=0,0,0
    local ids,errors={},{}
    local function call(name,_,...)
        if name:find("MODEL") then return 42 end
        if name:find("RIGHT_HAND") then return nil end
        if name:find("LEFT_HAND") then return 1 end
        if name:find("GET_ENTITY_RENDER_TARGET_ID") then return 71 end
        if name:find("_ALLOCATE_RENDER_TARGET") then return 72 end
        if name:find("UPDATE_RENDER_TARGET") then table.insert(ids,select(3,...)) end
        if name:find("SPRITE") then draws+=1 end
    end
    local screen=Display.new({
        native={call=call,handle_valid=function(id) return id==1 end},
        log=function(s) if s:find("failed") then table.insert(errors,s) end end,
        joaat=function(s) return #s end,
        gameui={picture_load=function()
            pics+=1
            if pics>=16 then return nil,"picture limit" end
            return pics
        end,picture_release=function() freed+=1 end},
    },Atlas)
    local ride=Ride.new({radius=12})
    ride.meters,ride.distance,ride.remaining=325,125,14
    ride.from,ride.to,ride.duration,ride.elapsed=1,2,20,16
    local bill={from=1,to=2,amount=32,tip=0,base=32,stars=5,income=32,result="bank"}
    ride.history={bill}
    for _,page in {"home","income","profile","checking","offer","pickup","board","drive","exit","receipt","record"} do
        ride.tab=if page=="income" or page=="profile" or page=="record" then page else nil
        ride.phase=if ride.tab then "home" else page
        if page=="receipt" then ride.receipt=bill end
        assert(screen.acquire(2))
        for _,pad in {"none","xbox","dualsense"} do
            assert(screen.draw(UI,ride,pad,lang),errors[1])
            screen.hud(UI,ride,pad,lang,"controls")
            if page=="offer" then screen.hud(UI,ride,pad,lang,"offer") end
        end
        if page=="home" then assert(ids[1]==72) end
    end
    ride.caption="hello"
    screen.hud(UI,ride,"none",lang,"caption")
    screen.hud(UI,ride,"none",lang,"marker",{x=.2,y=.3})
    screen.release()
    assert(#errors==0,errors[1])
    assert(#ids==2 and ids[2]==71 and draws>100 and freed==pics)
    print("PASS",lang,"all phone pages, folded card, restore, pictures",pics)
end

local state,send
local remote=Remote.new({on=function(_,fn) send=fn end,emit=function(_,s) state=s end})
local ride=Ride.new({})
remote.publish(ride,10,true,false)
send("10:1")
assert(remote.take(ride,11,true)=="accept")
send("10:1")
assert(not remote.take(ride,12,true))
ride.phase="offer"
remote.publish(ride,20,true,false)
assert(state.accepted==10 and state.revision==20)
send("20:2")
ride.id+=1
assert(not remote.take(ride,21,true))
remote.publish(ride,31,true,false)
send("31:3")
assert(not remote.take(ride,1400,true))
remote.publish(ride,1500,false,false)
send("1500:2")
assert(not remote.take(ride,1501,true))
print("PASS stale, repeated, blocked and expired remote commands")
