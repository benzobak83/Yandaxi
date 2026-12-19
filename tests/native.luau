local Display = require("../scripts/lib/yandaxi_display")
local UI = require("../scripts/lib/yandaxi_ui")
local Ride = require("../scripts/lib/yandaxi_ride")
local Atlas = require("../scripts/lib/yandaxi_atlas")
local Game = require("../scripts/lib/yandaxi_game")
local create = require("./fake_world")

-- Keep the real model, outfit, spawn and seat checks. Only the native
-- responses and pickup/destination are supplied by the offline fixture.
local function casting()
    local s=create()
    function s.host.native.call(name,sig,a,...)
        if name=="VISE::_REQUEST_MODEL_OUTFIT" then
            table.insert(s.attempts,a)
            s.noOutfit=s.available and not s.available[a]
        elseif name=="MISC::_HAS_OUTFIT_REQUEST_LOADED" and s.pollError then
            error("outfit poll failed")
        end
        return s.call(name,sig,a,...)
    end
    local w=Game.new(s.host,s.dispatch)
    function s.begin(label,to)
        s.attempts={}
        s.pickup={x=1715.5,y=174.1,z=2.1,label=label}
        s.destination={x=1744.4,y=1317.8,z=2.9,label=to}
        s.x,s.y,s.z=s.pickup.x,s.pickup.y,s.pickup.z
        assert(not w.prepare(s.player,0))
        w.preparePassenger(0)
        return s.loading
    end
    function s.finish(seated)
        assert(w.stagePassenger(s.player,0,0) and s.applied==s.fare and not s.hidden)
        w.boardEvent("selected",0,0)
        if seated then
            s.inside,s.sitting=true,0
            local seat=w.passengerSeat(0)
            assert(seat==0)
            w.boardEvent("seated",1,seat)
            w.boardEvent("seated",1,seat) -- repeated confirmation is idempotent
            s.inside,s.sitting=false,nil
        end
        w.release()
        s.arrival=false
        assert(not s.loading and not s.outfit and not s.claimed)
        return s.spawn.model
    end
    return s,w
end

local catalog={}
do
    local s=casting()
    for i=1,24 do
        local model=s.begin(45,164)
        assert(not table.find(catalog,model) and s.outfitId>0)
        table.insert(catalog,model)
        assert(s.finish(true)==model)
    end
    assert(catalog[1]=="0x1D63DA0DCFA98A51" and s.begin(45,164)==catalog[1])
    s.finish(true)
    assert(s.freed==25 and s.claims==25 and s.releases==25)
    print("PASS 24 unique civilian models dressed and seated, then rotation wraps")
end

do
    local coast,office,other=casting(),casting(),casting()
    local coastHits,officeHits=0,0
    local last={}
    for i=1,36 do
        local a=coast.begin(2,22) -- A&L Surf Mart to Badger R&D Office
        local b=office.begin(22,2)
        local c=other.begin(2,45)
        assert(a==c and coast.outfitId==other.outfitId)
        for history,model in {coast=a,office=b} do
            local key=history..model
            assert(not last[key] or i-last[key]>5)
            last[key]=i
        end
        if a=="0x7A6604249727B63F" or a=="0x41888B07BD8B3031" then coastHits+=1 end
        if b==catalog[2] or b==catalog[3] or b=="0x26C09D3DBE732A9C" then officeHits+=1 end
        coast.finish(true)
        office.finish(true)
        other.finish(true)
    end
    assert(coastHits==12 and officeHits==18)
    print("PASS pickup-only preference over 36 boardings, no repeats within five",coastHits,officeHits)
end

do
    local s,w=casting()
    for i=1,5 do
        assert(s.begin(45,164)==catalog[i])
        s.finish(true)
    end
    -- Even five cancelled pickups must not age out the first seated rider.
    for _=1,5 do
        s.begin(45,164)
        s.finish(false)
    end
    s.available={}
    for i=1,5 do s.available[catalog[i]]=true end
    assert(s.begin(45,164)==catalog[1] and #s.attempts==20)
    for i=1,19 do assert(table.find(catalog,s.attempts[i])>5) end
    s.finish(true)
    assert(s.begin(45,164)==catalog[2] and #s.attempts==20)
    s.finish(true)
    s.available[catalog[24]]=true
    assert(s.begin(45,164)==catalog[24] and #s.attempts==19)
    s.finish(true)
    w.forget()
    assert(s.begin(45,164)==catalog[1] and #s.attempts==1)
    s.finish(true)
    print("PASS confirmed boardings only, oldest fallback on refusal, reset on save change")
end

do
    local s,w=casting()
    s.available={[catalog[1]]=true}
    assert(s.begin(2,22)==catalog[1] and #s.attempts==2)
    assert(s.attempts[1]=="0x7A6604249727B63F")
    s.finish(false)
    s.available=nil
    assert(s.begin(2,22)==s.attempts[1] and s.loading=="0x7A6604249727B63F")
    s.lookPending=true
    assert(not w.stagePassenger(s.player,0,0.5) and s.freed==1)
    s.pollError=true
    assert(not w.stagePassenger(s.player,0,1) and s.freed==2 and s.loading==catalog[2])
    s.lookPending,s.pollError=false,false
    w.releasePassenger()
    w.preparePassenger(1)
    assert(s.loading==catalog[3])
    s.finish(true)
    s.available={}
    assert(not s.begin(2,22) and #s.attempts==24 and not s.outfit)
    w.release()
    print("PASS immediate outfit refusal, stalled stream, replacement and exhausted catalog")
end

do
    local s=casting()
    assert(s.begin(4,22)=="0x0A9C6CB85D6DCE81") -- A. C. Warehouse
    s.finish(true)
    assert(s.begin(45,2)==catalog[1])
    s.finish(true)
    -- Adjacent office looks in the catalog must not chain two theme waits.
    s.available={[catalog[3]]=true,[catalog[4]]=true}
    assert(s.begin(22,2)==catalog[4] and s.attempts[1]==catalog[2])
    s.finish(true)
    print("PASS industrial pickup and ordinary fallback before a second thematic look")
end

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
    ride.caption="damage"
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
        native={call=function(name,_,id,_,x,y,w,h,_,_,_,_,alpha,u,v)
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
                    table.insert(sprites,{name=file,x=x*1920,y=y*1080,w=w*1920,h=h*1080,slot=slot,alpha=alpha})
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
    for _,key in {"speed","turn"} do
        table.clear(sprites)
        screen.hud(UI,{caption=key},"none",lang,"caption")
        assert(#sprites==1 and sprites[1].name=="caption_"..key..".png")
        assert(sprites[1].w==720 and sprites[1].h==44)
    end
    assert(#paths==3,"passenger subtitle loaded outside the language atlas")
    print("PASS",lang,"passenger subtitle in native HUD")
    for _,result in {"bank","wallet","unknown"} do
        table.clear(sprites)
        local bill={result=result,amount=26,base=24,tip=2,stars=if result=="wallet" then nil else 4}
        screen.hud(UI,{},"none",lang,"receipt",{bill=bill,rating=if bill.stars then 4.79 else nil,left=2})
        local seen,nums,total={},"",""
        for _,pic in sprites do
            assert(pic.y-pic.h/2>=85 and pic.y+pic.h/2<=271 and pic.x-pic.w/2>=1439)
            seen[pic.name]=(seen[pic.name] or 0)+1
            local glyph=("0123456789$.,"):sub(pic.slot,pic.slot)
            if pic.name=="digits.png" then nums..=glyph end
            if pic.name=="hud_bill_paid.png" then total..=glyph end
        end
        assert(seen["hud_bill_card.png"]==1 and #paths==3)
        local rating=if lang=="ru" then "4,79" else "4.79"
        if result=="unknown" then
            assert(seen["hud_bill_uncertain.png"] and total=="" and nums==rating and not seen["hud_bill_plus.png"])
        else
            assert(seen["hud_bill_"..result..".png"] and seen["hud_bill_plus.png"] and total=="$26")
            assert(nums=="$24$2"..(if bill.stars then rating else ""))
        end
        if bill.stars then assert(seen["hud_bill_star.png"]==4 and seen["hud_bill_empty.png"]==1)
        else assert(seen["hud_bill_unrated.png"]==2 and not seen["hud_bill_star.png"]) end
    end
    print("PASS",lang,"mini receipt location, confirmed totals, tips, stars and rating")
    for kind,reasons in {cancel={"blocked","lost","exit","road","full"},
        offline={"driver","wanted","damage","unavailable","mission"},approach={"move"},late={"bonus"}} do
        for _,reason in reasons do
            for _,left in {3.9,2,0.1} do
                table.clear(sprites)
                screen.hud(UI,{},"none",lang,"notice",{kind=kind,reason=reason,left=left})
                local card,line=sprites[1],sprites[2]
                assert(#sprites==2 and #paths==3 and card.name=="hud_notice_"..kind..".png")
                assert(line.name=="hud_notice_reason_"..reason..".png" and line.alpha==card.alpha)
                assert(card.w==392 and card.h==84 and card.y==128 and line.x==card.x+30 and line.y==143)
                assert(card.x==(if left==2 then 1636 else 1648) and card.alpha==(if left==2 then 255 else 128))
            end
        end
    end
    print("PASS",lang,"notice sprites, reasons, fade and position")
end
