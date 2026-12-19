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
        return nil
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

-- Inspect the actual sprite batch, including atlas lookup and clipping.
for _,lang in {"ru","en"} do
    local sprites,paths={},{}
    local screen=Display.new({
        native={call=function(name,_,id,_,x,y,w,h,_,_,_,_,_,u,v)
            assert(name:find("SPRITE"))
            local path=paths[id]
            local page=tonumber(path:match("atlas_"..lang.."(%d+)%.png"))
            if not page then
                assert(path=="media/yandaxi/r_places.png")
                table.insert(sprites,{name="address",v=v,u=u})
                return
            end
            for file,cell in Atlas[lang] do
                if page==cell[1] and u*2048>=cell[2] and u*2048<cell[2]+cell[4]
                    and v*2048>=cell[3] and v*2048<cell[3]+cell[5] then
                    local slot=math.round((u*2048-cell[2]-0.5)*17/(cell[4]-1))+1
                    table.insert(sprites,{name=file,x=x*1920,y=y*1080,w=w*1920,h=h*1080,slot=slot})
                    return
                end
            end
            error("sprite outside atlas")
        end},
        gameui={picture_load=function(path)
            table.insert(paths,path)
            return #paths
        end},
        joaat=string.len,log=error,
    },Atlas)
    for _,case in {{"none","kb",15},{"xbox","xbox",9},{"dualshock","ps",1},{"dualsense","ps",0}} do
        table.clear(sprites)
        local economy=case[1]=="none"
        local offer={from=259,to=17,amount=if economy then 24 else 32,economy=economy,
            remaining=case[3],meters=if economy then 1049.5 else 5.6,estimate=economy}
        screen.hud(UI,offer,case[1],lang,"offer")
        local seen,addresses={},{}
        local digits,distance="",""
        local symbols=if lang=="ru" then "0123456789$.,kmc~" else "0123456789$.,kms~"
        for _,pic in sprites do
            seen[pic.name]=pic
            if pic.name=="digits.png" then digits..=symbols:sub(pic.slot,pic.slot) end
            if pic.name=="hud_distance.png" then distance..=symbols:sub(pic.slot,pic.slot) end
            if pic.name=="address" then table.insert(addresses,math.floor(pic.v*56+0.5)*6+math.floor(pic.u*6+0.5)) end
        end
        local card=seen["hud_card.png"]
        assert(card and card.x+card.w/2==1832 and card.y+card.h/2==958)
        assert(seen[if economy then "hud_eco.png" else "hud_comfort.png"])
        assert(seen["hud_pickup.png"] and seen["hud_distance.png"] and seen["hud_"..case[2]..".png"])
        assert(digits=="$"..offer.amount..case[3]..(if lang=="ru" then "c" else "s"))
        assert(distance==(if not economy then "6m" elseif lang=="ru" then "~1,0km" else "~1.0km"))
        assert(#addresses==2 and addresses[1]==offer.from and addresses[2]==offer.to)
        local fill=seen["hud_fill.png"]
        if case[3]==0 then assert(not fill)
        else assert(math.abs(fill.w-198*case[3]/15)<1e-5) end
    end
    assert(#paths==3)
    print("PASS",lang,"folded card anchor, tariff, pickup, endpoints, device buttons and countdown")
    for _,key in {"tipsy","tipsy2","tipsy3"} do
        table.clear(sprites)
        screen.hud(UI,{caption=key},"none",lang,"caption")
        assert(#sprites==1 and sprites[1].name=="caption_"..key..".png")
        assert(sprites[1].w==720 and sprites[1].h==44)
    end
    assert(#paths==3,"passenger subtitle loaded outside the language atlas")
    print("PASS",lang,"passenger subtitle in native HUD")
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
