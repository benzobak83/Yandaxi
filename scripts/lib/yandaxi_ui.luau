--!strict
-- Use an immutable PT Sans Bold strip, 64x96 per cell. Loading fonts during
-- HUD drawing can rebuild the shared DX12 font atlas.
local UI = {}
local root = "media/yandaxi/"
local shared = {e04_star=true, r_places=true, v2_on=true, v2_off=true}

local function assets(language: string?): string
    return if language == "ru" then root else root .. "en/"
end

local widths: {[string]:number} = {[" "]=0.22, ["."]=0.28, [","]=0.28, m=0.79, c=0.45, s=0.45, ["~"]=0.6}

function UI.layout(w:number, h:number, x:any, y:any, rw:any, rh:any): (number, number, number)
    if not (type(x) == "number" and type(y) == "number" and type(rw) == "number" and type(rh) == "number"
        and x >= 0 and y >= 0 and rw > 0 and rh > 0 and x+rw <= 1 and y+rh <= 1) then
        x,y,rw,rh = 0.775,0.445,0.175,0.485
    end
    local k = math.min(w*rw/410, h*rh/838)
    return w*(x+rw/2)-205*k, h*(y+rh/2)-419*k, k
end

local function numberWidth(value:string, size:number):number
    local width = 0
    for i=1,#value do width += (widths[value:sub(i,i)] or 0.55)*size end
    return width
end

local function numberLabel(ui:any,x:number,y:number,k:number,value:string, cx:number, cy:number, size:number, white:boolean?, language:string?, strip:string?)
    local glyphs = if language == "ru" then "0123456789$.,kmc~" else "0123456789$.,kms~"
    local atlas = assets(language) .. (strip or "digits.png")
    local px = size*k
    local cell = 64/76*px
    local top = y+cy*k-48/76*px
    local left = x+cx*k-numberWidth(value,px)/2
    local c = if white then 1 else 0.11
    for i=1,#value do
        local ch = value:sub(i,i)
        local advance = (widths[ch] or 0.55)*px
        local index = string.find(glyphs,ch,1,true)
        if index then
            local gx = left+(advance-cell)/2
            ui.push_clip_rect(gx,top,cell,1.5*cell)
            local ok = ui.draw_image(atlas,gx-(index-1)*cell,top,#glyphs*cell,1.5*cell,c,c,c,1)
            ui.pop_clip_rect()
            if not ok then error("missing "..atlas) end
        end
        left += advance
    end
end

local dialogue: {[string]:string} = {
    hello="Hi there!",
    bye="Thanks, have a good one!",
    curt="Well, thanks... Bye.",
    speed="Slow down a little? I'm in no rush.",
    turn="Easy on the turns, I get carsick!",
    damage="Hey! Watch it!",
    coffee="No lid on my coffee. I've got both hands on it!",
    music="If I start singing along, just turn it up.",
    tipsy="Oof... That last drink was one too many.",
    tipsy2="I'm fine! I only see two of you.",
    tipsy3="Can you turn the headlights down? They're loud.",
}

function UI.caption(ui:any,key:string,language:string?)
    local w,h = ui.viewport_size()
    if not dialogue[key] or w<=0 or h<=0 then return end
    -- The default HUD font lacks Cyrillic. Match tools/captions.py at half resolution.
    if language=="ru" then
        local k = math.min(h/1080, w*0.94/720)
        ui.draw_image(root.."caption_"..key..".png",(w-720*k)/2,h*0.81-22*k,720*k,44*k,1,1,1,1)
        return
    end
    local text = "Passenger  " .. dialogue[key]
    local tw,th = ui.measure_text(text)
    local x,y = (w-tw)/2,h*0.81-th/2
    ui.draw_rect(x-12,y-6,tw+24,th+12,0.03,0.03,0.04,0.85,7)
    ui.draw_text(x,y,text,1,1,1,1)
end

function UI.passengerMarker(ui:any,pin:any)
    local w,h=ui.viewport_size()
    if w<=0 or h<=0 then return end
    local k=math.clamp(h/1080,0.8,2)
    local r,g,b=1,0.84,0.04
    local x,y=pin.x*w,pin.y*h
    for _,side in {-1,1} do
        ui.draw_line(x+side*10*k,y-9*k,x,y,0.05,0.05,0.06,0.94,8*k)
    end
    for _,side in {-1,1} do
        ui.draw_line(x+side*10*k,y-9*k,x,y,r,g,b,1,4*k)
    end
end

function UI.hint(ride:any):string?
    if ride.reason=="move" then return "move" end
    local phase = ride.phase
    if phase=="pickup" and ride.waiting~=nil then return "searching" end
    if phase=="board" and ride.reason then return ride.reason end
    if phase=="board" or phase=="exit" then return phase end
    if (phase=="pickup" or phase=="drive") and ride.distance<=100 then
        return if ride.distance<=ride.world.radius then "stop" else phase
    end
    return nil
end

local function zone(ui:any,ride:any,hint:string,x:number,y:number,k:number,language:string?)
    local drawn=ui.draw_image(assets(language).."r_zone_"..hint..".png",x,y,354*k,60*k,1,1,1,1)
    if drawn and (hint=="pickup" or hint=="drive") then
        local left=math.ceil(ride.distance-ride.world.radius)
        numberLabel(ui,x,y,k,tostring(left).." m",300,30,26,nil,language)
    end
    return drawn
end

function UI.banner(ui:any,ride:any,w:number,h:number,language:string?)
    local hint=UI.hint(ride)
    if hint then
        local k=math.min(w*0.9/354,h/1080)
        zone(ui,ride,hint,(w-354*k)/2,h*0.12,k,language)
    end
end

-- Same right edge as the offer, separate vertical space for simultaneous cards.
function UI.miniReceipt(ui:any,notice:any,language:string?)
    local bill,dir=notice.bill,assets(language)
    local x,y=1440+24*math.max(0,1-math.min(notice.left,4-notice.left)/0.2),86
    local function layer(name:string,left:number,top:number,w:number,h:number)
        ui.draw_image(dir.."hud_bill_"..name..".png",x+left,y+top,w,h,1,1,1,1)
    end
    layer("card",0,0,392,184)
    if bill.result=="bank" or bill.result=="wallet" then
        layer(bill.result,202,19,170,36)
        layer("plus",17,21,24,30)
        layer("fare",20,55,270,34)
        numberLabel(ui,x,y,1,"$"..bill.amount,76,36,40,true,language,"hud_bill_paid.png")
        numberLabel(ui,x,y,1,"$"..bill.base,113,72,21,false,language)
        numberLabel(ui,x,y,1,"$"..bill.tip,254,72,21,false,language)
    else
        layer("uncertain",20,19,352,60)
    end
    if bill.stars then
        for i=1,5 do layer(if i<=bill.stars then "star" else "empty",242+26*(i-1),101,26,26) end
    else
        layer("unrated",222,98,150,32)
    end
    if notice.rating then
        local rating=string.format("%.2f",notice.rating)
        numberLabel(ui,x,y,1,if language=="ru" then rating:gsub("%.",",") else rating,344,151,26,false,language)
    else
        layer("unrated",222,135,150,32)
    end
end

-- Short dispatch card for driving with the phone put away.
function UI.offer(ui:any,ride:any,pad:string,language:string?)
    -- Keep the bottom-right anchor. Rounded layers are baked by tools/offer-card.cjs.
    local x,y=1440,722
    local dir=assets(language)
    ui.draw_image(dir.."hud_card.png",x,y,392,236,1,1,1,1)
    numberLabel(ui,x,y,1,"$"..ride.amount,50,37,37,false,language)
    ui.draw_image(dir..(if ride.economy then "hud_eco.png" else "hud_comfort.png"),x+91,y+21,96,32,1,1,1,1)
    local meters=ride.meters
    local distance=if meters<1000 then tostring(math.ceil(meters)).." m" else string.format("%.1f km",meters/1000)
    if language=="ru" then distance=string.gsub(distance,"%.",",") end
    if ride.estimate then distance="~"..distance end
    local size=math.min(21,80/numberWidth(distance,1))
    local width=numberWidth(distance,size)
    ui.draw_image(dir.."hud_pickup.png",x+374-width-99,y+22,94,30,1,1,1,1)
    numberLabel(ui,x,y,1,distance,374-width/2,37,size,true,language,"hud_distance.png")
    for i,id in {ride.from,ride.to} do
        local left,top=x+54,y+82+(i-1)*36
        ui.push_clip_rect(left,top,320,36)
        ui.draw_image(root.."r_places.png",left-(id%6)*320,top-math.floor(id/6)*36,1920,2016,1,1,1,1)
        ui.pop_clip_rect()
    end
    local device=if pad=="dualshock" or pad=="dualsense" then "ps" elseif pad=="none" then "kb" else "xbox"
    local remaining=math.clamp(ride.remaining,0,15)
    if remaining>0 then
        ui.push_clip_rect(x+176,y+168,198*remaining/15,52)
        ui.draw_image(dir.."hud_fill.png",x+176,y+168,198,52,1,1,1,1)
        ui.pop_clip_rect()
    end
    ui.draw_image(dir.."hud_"..device..".png",x+18,y+168,356,52,1,1,1,1)
    numberLabel(ui,x,y,1,tostring(math.ceil(remaining))..(if language=="ru" then " c" else " s"),346,194,19,true,language)
end

function UI.draw(ui:any, ride:any, pad:string, rx:any, ry:any, rw:any, rh:any, language:string?): boolean?
    local w,h = ui.viewport_size()
    if not (w > 0 and h > 0) then return nil end
    local x,y,k = UI.layout(w,h,rx,ry,rw,rh)
    local directory = assets(language)
    local function image(name:string, left:number, top:number, width:number, height:number): boolean
        return ui.draw_image((if shared[name] then root else directory) .. name .. ".png", x+left*k, y+top*k, width*k, height*k, 1,1,1,1)
    end
    local function label(value:string, cx:number, cy:number, size:number, white:boolean?)
        numberLabel(ui,x,y,k,value,cx,cy,size,white,language)
    end

    local function place(id:number,left:number,top:number,width:number)
        local height = width*36/320
        ui.push_clip_rect(x+left*k,y+top*k,width*k,height*k)
        local ok = image("r_places",left-(id%6)*width,top-math.floor(id/6)*height,width*6,height*56)
        ui.pop_clip_rect()
        if not ok then error("missing address atlas") end
    end

    local function clock(seconds:number)
        local total = math.clamp(math.floor(seconds+1e-6),0,5999)
        label(string.format("%02d",math.floor(total/60)),128,394,37)
        label(string.format("%02d",total%60),181,394,37)
        for _,dy in {-6,6} do
            ui.draw_rect(x+152*k,y+(392+dy)*k,5*k,5*k,0.11,0.11,0.12,1,2*k)
        end
    end

    local function range(meters:number):string
        if meters<100 then return tostring(math.round(meters)).." m" end
        return string.format("%.1f km",meters/1000)
    end
    local phase = ride.phase
    local page = ride.tab or phase
    if phase=="checking" and ride.receipt then page="receipt" end
    local prompt,base = "",380
    if page=="home" or page=="checking" then
        local searching = page=="checking"
        if not image(if searching then "v2_search" else "v2_home",0,0,410,838) then return false end
        label("$"..ride.income,248,105,28)
        if searching then
            prompt,base = "v2_search",415
            if not image(if ride.meters then "v2_waiting" else "state_checking",30,462,350,104) then return false end
        else
            prompt,base = "v2_home",660
            if ride.reason then
                local name = if ride.reason=="cancelled" then "v2_cancelled" else "state_"..ride.reason
                if not image(name,30,395,350,104) then return false end
            end
            if not image("online",103,535,204,74) then return false end
        end
    elseif page=="profile" then
        if not image("e04_profile",0,0,410,838) then return false end
        if ride.rating then
            if not image("e04_rating",111,171,272,28) or not image("e04_star",246,171,26,28) then return false end
            local rating = string.format("%.2f",ride.rating)
            label(if language == "ru" then rating:gsub("%.",",") else rating,215,185,24)
        elseif not image("e04_new",111,171,272,28) then return false end
        if not image(if ride.economy then "v2_economy" else "v2_comfort",44,300,322,49) then return false end
        if not image(if ride.sound then "v2_on" else "v2_off",306,517,54,32) then return false end
        prompt,base = "v2_profile",680
    elseif page=="income" then
        if not image("v2_income",0,0,410,838) then return false end
        label("$"..ride.income,117,221,49)
        label(tostring(ride.count),332,269,25)
        if #ride.history == 0 then
            if not image("v2_empty",30,395,350,95) then return false end
            prompt,base = "v2_back",215
        else
            local first = math.floor((ride.cursor-1)/3)*3+1
            for i=first,math.min(first+2,#ride.history) do
                local row = ride.history[i]
                local top = 388+(i-first)*97
                if i==ride.cursor then ui.draw_rect(x+25*k,y+(top-4)*k,360*k,94*k,1,0.83,0.04,1,23*k) end
                if not image("r_row",29,top,352,86) then return false end
                place(row.from,76,top+16,220)
                place(row.to,76,top+45,220)
                label("$"..row.amount,333,top+43,26)
            end
            prompt,base = "v2_income",565
        end
    elseif page=="receipt" or page=="record" then
        local receipt = if page=="record" then ride.history[ride.cursor] else ride.receipt
        if not image("r_bill",0,0,410,838) then return false end
        if not image("r_ab",39,654,26,56) then return false end
        place(receipt.from,73,652,259)
        place(receipt.to,73,681,259)
        if receipt.why and not image("r_"..receipt.why,153,526,136,32) then return false end
        label("$"..receipt.amount,205,201,61)
        if not image("state_"..receipt.result,30,252,350,104) then return false end
        label("$"..receipt.base,341,410,25)
        label("$"..receipt.tip,341,476,25)
        if receipt.stars then
            label(tostring(receipt.stars),329,542,25)
            if not image("e04_star",338,528,26,28) then return false end
        elseif not image("e04_unrated",266,528,107,28) then return false end
        local income = "$"..receipt.income
        local size = math.min(25,240/#income)
        label(income,362-#income*size*0.275,608,size)
        if page=="record" then
            prompt,base = "v2_back",215
        else
            prompt,base = "v2_again",610
        end
    elseif page=="offer" then
        prompt,base = "offer",510
        if not image("r_offer",0,0,410,838) then return false end
        place(ride.from,33,460,332)
        place(ride.to,33,561,332)
        if ride.economy and not image("v2_eco",256,637,118,49) then return false end
        local distance = range(ride.meters)
        label(if ride.estimate then "~"..distance else distance,205,294,34)
        label("$"..ride.amount,66,645,33)
        local left, top, width, height = x+24*k, y+722*k, 362*k, 70*k
        ui.draw_rect(left,top,width,height,0.125,0.125,0.125,1,19*k)
        local fraction = math.clamp(ride.remaining/15,0,1)
        if fraction > 0 then
            ui.push_clip_rect(left,top,width*fraction,height)
            ui.draw_rect(left,top,width,height,0,0.537,0.33,1,19*k)
            ui.pop_clip_rect()
        end
        label(tostring(math.ceil(ride.remaining)).. (if language == "ru" then " c" else " s"),346,757,23,true)
        if not image("accept",115,722,180,70) then return false end
    elseif page=="cancel" then
        if not image("v2_search",0,0,410,838) then return false end
        label("$"..ride.income,248,105,28)
        if not image("state_cancel",30,462,350,104) then return false end
        prompt,base = "trip",210
    else
        local sheet = if page=="pickup" then "pickup" elseif page=="board" then "board" else "drive"
        if not image("r_"..sheet,0,0,410,838) then return false end
        place(ride.from,31,493,320)
        place(ride.to,31,565,320)
        if sheet=="pickup" then
            if ride.distance<=ride.world.radius then
                if not image("r_inside",90,383,192,69) then return false end
            else
                label(range(math.ceil(ride.distance-ride.world.radius)),178,394,31)
            end
        elseif sheet=="drive" then
            clock(if page=="exit" then ride.duration else ride.elapsed)
        end
        label("$"..ride.amount,346,644,28)
        local status = if ride.reason=="move" then "move"
            elseif page=="board" or page=="exit" then page else nil
        local hint = UI.hint(ride)
        if hint and hint~="move" and (hint~=page or page=="drive") then
            if not zone(ui,ride,hint,x+28*k,y+683*k,k,language) then return false end
        elseif status and not image("v2_"..status,28,683,354,60) then return false end
        prompt,base = "v2_trip",410
        if page=="exit" then
            ui.draw_rect(x+30*k,y+752*k,350*k,47*k,1,1,1,1,0)
            prompt,base = "trip",210
        elseif ride.confirm then
            ui.draw_rect(x+10*k,y+11*k,390*k,815*k,0,0,0,0.45,46*k)
            if not image("v2_confirm",28,368,354,112) then return false end
            prompt,base = "v2_confirm",420
        end
    end

    -- Keep prompts legible independently of the calibrated device size.
    local device = if pad == "dualshock" or pad == "dualsense" then "ps"
        elseif pad == "none" then "kb" else "xbox"
    local hint = if prompt:sub(1,3)=="v2_" then "v2_"..device.."_"..prompt:sub(4) else device.."_"..prompt
    local scale = math.min(math.max(h/1080,0.8),w*0.98/base,h/60)
    local pw,ph = base*scale,48*scale
    local px = math.clamp(x+205*k-pw/2,0,w-pw)
    local py = y+838*k+8*scale
    if py+ph > h then
        py = y-ph-8*scale
        if py < 0 then py = math.clamp(y+78*k,0,h-ph) end
    end
    return ui.draw_image(directory..hint..".png",px,py,pw,ph,1,1,1,1)
end

return UI
