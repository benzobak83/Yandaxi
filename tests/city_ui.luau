-- Offline command stream and layout checks. Pass --args ru or en to inspect a sample.
local UI = require("../scripts/lib/yandaxi_ui")
local Display = require("../scripts/lib/yandaxi_display")
local Atlas = require("../scripts/lib/yandaxi_atlas")
local preview = ...
local function fixture()
    local receipt = {from=147,to=268,base=256,tip=100,amount=356,stars=5,income=123456,
        result="bank",tripMeters=12345,tripEstimate=true,demand=1.5,multiplier=1.1,
        economy=false,regular=true,client=10,urgent=true,rushWon=true,review="regular"}
    local ride:any = table.clone(receipt)
    ride.amount,ride.meters,ride.estimate=receipt.base,532,true
    ride.phase,ride.seconds,ride.remaining="offer",83.2,12
    ride.world,ride.distance,ride.elapsed,ride.duration={radius=16},53,76,128
    ride.history,ride.cursor,ride.receipt={receipt},1,receipt
    ride.count,ride.rating,ride.sound,ride.locked=1,4.9,true,true
    return ride
end

local function render(ride,lang,page,pad)
    local folded=page=="folded"
    local hud=folded or page=="timer"
    local w,h=if hud then 1920 else 410,if hud then 1080 else 838
    local clip,places,tiles,digits,images,content=nil,{},{},{},{},{}
    local function trace(...)
        if preview==lang then print(...) end
    end
    local function bounds(x,y,width,height)
        assert(width>0 and height>0 and x>=-0.01 and y>=-0.01 and x+width<=w+0.01 and y+height<=h+0.01,page)
    end
    local function isCity(path) return path:find("/atlas_city_",1,true) end
    local canvas={
        viewport_size=function() return w,h end,
        push_clip_rect=function(x,y,width,height)
            assert(not clip)
            bounds(x,y,width,height)
            clip={x,y,width,height}
            trace("clip",x,y,width,height)
        end,
        pop_clip_rect=function()
            assert(clip)
            clip=nil
            trace("pop")
        end,
        draw_rect=function(...)
            bounds(...)
            trace("rect",...)
        end,
        draw_image=function(path,x,y,width,height,...)
            trace("image",path,x,y,width,height,...)
            local name=path:match("([^/]+)%.png$")
            images[name]=true
            if not name:find("_kb_") and not name:find("_xbox_") and not name:find("_ps_")
                and not name:match("^%a+_offer$") then
                table.insert(content,table.concat({path,x,y,width,height},"/"))
            end
            if not clip then
                bounds(x,y,width,height)
            elseif isCity(path) then
                assert(path=="media/yandaxi/atlas_city_"..lang..".png")
                local u,v=math.round((clip[1]-x)*1024/width),math.round((clip[2]-y)*1024/height)
                assert(u>=0 and v>=0 and u+clip[3]*1024/width<=1024 and v+clip[4]*1024/height<=1024)
                if page~="income" or clip[3]<352 then table.insert(tiles,clip) end
            elseif name=="digits" then
                local slot=math.round((clip[1]-x)*17/width)+1
                local glyphs="0123456789$.,kms~"
                table.insert(digits,glyphs:sub(slot,slot))
            elseif name=="r_places" then
                local id=math.round((clip[1]-x)*6/width)+6*math.round((clip[2]-y)*56/height)
                table.insert(places,{id=id,rect=clip})
            end
            return true
        end,
    }
    trace("page",page)
    if folded then
        UI.offer(canvas,ride,pad,lang)
    elseif hud then
        UI.timer(canvas,ride,w,h,lang)
        UI.banner(canvas,ride,w,h,lang)
    else
        ride.phase=page
        assert(UI.draw(canvas,ride,pad,0,0,1,1,lang))
    end
    assert(not clip)
    for _,place in places do
        local p=place.rect
        for _,t in tiles do
            assert(p[1]+p[3]<=t[1] or t[1]+t[3]<=p[1] or p[2]+p[4]<=t[2] or t[2]+t[4]<=p[2],
                page.." city sprite over address")
        end
    end
    if (page~="profile" and not hud) or folded then
        local count=if page=="income" then math.min(3,#ride.history) else 1
        assert(#places==2*count and places[1].id==147 and places[2].id==268,page)
    end
    return table.concat(content),table.concat(digits),images,tiles
end

if preview then
    local ride=fixture()
    for _,page in {"offer","folded","pickup","drive","timer","receipt","profile","income"} do
        render(ride,preview,page,"none")
    end
    return
end

for _,lang in {"ru","en"} do
    local ride=fixture()
    local dec=if lang=="ru" then "," else "."
    for _,pad in {"none","xbox","dualsense"} do
        local _,offer=render(ride,lang,"offer",pad)
        local _,folded=render(ride,lang,"folded",pad)
        assert(offer==folded and offer=="0124~532m~12"..dec.."3km1"..dec.."51"..dec.."10$25612s",offer)
    end
    for _,page in {"pickup","board","drive","exit","profile","income"} do render(ride,lang,page,"xbox") end
    ride.phase="drive"
    for _,seconds in {83.2,0,-0.5} do
        ride.seconds=seconds
        local _,digits,images,tiles=render(ride,lang,"timer","none")
        assert(digits==(if seconds>0 then "012437m" else "000037m"))
        assert(images.r_zone_drive and #tiles==1 and tiles[1][2]+tiles[1][4]<1080*0.12)
    end
    ride.urgent=false
    local _,_,_,tiles=render(ride,lang,"timer","none")
    assert(#tiles==0)
    ride.tripMeters,ride.seconds=nil,nil
    local regular,partial=render(ride,lang,"offer","none")
    assert(partial:find("~532m",1,true) and not partial:find("km",1,true))
    ride.urgent=true
    local noTime,shown=render(ride,lang,"offer","none")
    assert(noTime~=regular and shown==partial)
    local reviews={}
    for i,review in {"great","regular","damage","speed","turn","damage_speed","damage_turn"} do
        ride.receipt.review=review
        local bill=render(ride,lang,"receipt","xbox")
        assert(not reviews[bill])
        reviews[bill]=true
        ride.client,ride.demand,ride.amount,ride.income,ride.regular=i,3,2000,99999999,false
        assert(render(ride,lang,"record","xbox")==bill)
    end
    ride.receipt.review,ride.receipt.stars,ride.receipt.result=nil,nil,"unknown"
    local _,_,images=render(ride,lang,"receipt","xbox")
    assert(images.e04_unrated and images.state_unknown)
    local names={}
    ride=fixture()
    for i=1,12 do
        ride.client=i
        local offer=render(ride,lang,"offer","xbox")
        assert(not names[offer])
        names[offer]=true
    end
    ride.history={ride.receipt,ride.receipt,ride.receipt}
    ride.cursor=3
    render(ride,lang,"income","xbox")
    print("PASS",lang,"city offer, trip, timers, receipt replay, review keys, bounds and address clearance")

    -- Test the actual native sprite path and texture budget without any game calls.
    local paths,freed,city={},0,0
    local screen=Display.new({
        native={call=function(name,_,id,_,x,y,w,h,_,_,_,_,_,u,v,right,bottom)
            if name:find("MODEL") then return 42 end
            if name:find("RIGHT_HAND") then return 1 end
            if name:find("GET_ENTITY_RENDER_TARGET_ID") then return 71 end
            if name:find("_ALLOCATE_RENDER_TARGET") then return 72 end
            if name:find("SPRITE") and paths[id]=="media/yandaxi/atlas_city_"..lang..".png" then
                city+=1
                assert(u>=0 and v>=0 and right<=1 and bottom<=1 and u<right and v<bottom)
                assert(x-w/2>=-1e-6 and y-h/2>=-1e-6 and x+w/2<=1.000001 and y+h/2<=1.000001)
            end
            return nil
        end,handle_valid=function(id) return id==1 end},
        gameui={picture_load=function(path)
            table.insert(paths,path)
            return #paths
        end,picture_release=function() freed+=1 end},
        joaat=string.len,log=function(s) assert(not s:find("failed"),s) end,
    },Atlas)
    assert(screen.acquire(1))
    for _,page in {"home","checking","offer","profile","income","pickup","board","drive","exit","receipt","record"} do
        ride.phase=page
        if page=="checking" then ride.receipt=nil elseif page=="receipt" then ride.receipt=ride.history[1] end
        assert(screen.draw(UI,ride,"none",lang))
        screen.hud(UI,ride,"none",lang,"controls")
        if page=="offer" then screen.hud(UI,ride,"none",lang,"offer") end
        if page=="drive" then
            local before=city
            screen.hud(UI,ride,"none",lang,"timer")
            assert(city==before+1)
        end
    end
    local controls=require("../scripts/lib/yandaxi_controls")
    ride.tab,ride.dev,ride.devRow="dev",{experimental=false},1
    assert(screen.draw(controls.wrap(UI),ride,"none",lang))
    local prior=city
    screen.hud(UI,ride,"none",lang,"receipt",{bill=ride.history[1],rating=ride.rating,left=3})
    assert(city==prior+1)
    screen.release()
    assert(city>20 and #paths<16 and freed==#paths)
    print("PASS",lang,"native city UVs, release and picture budget",#paths)
end
