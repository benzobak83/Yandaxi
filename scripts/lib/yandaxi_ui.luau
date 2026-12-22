--!strict
-- Use an immutable PT Sans Bold strip, 64x96 per cell. Loading fonts during
-- HUD drawing can rebuild the shared DX12 font atlas.
local UI = {}
-- Generated driver cells (tools/driver_ui.py)
local driverCells: {[string]:{number}} = {
    home={2,2,386,739},
    bill={392,2,416,208},
    banner={812,2,416,92},
    metrics={1232,2,356,88},
    top={1592,2,350,82},
    phoneOrder={2,745,386,82},
    buttonsphone0={392,745,356,70},
    buttonsphone1={752,745,356,70},
    surge={1112,745,356,52},
    buttonskb0={1472,745,356,52},
    buttonskb1={2,831,356,52},
    buttonsxbox0={362,831,356,52},
    buttonsxbox1={722,831,356,52},
    buttonsps0={1082,831,356,52},
    buttonsps1={1442,831,356,52},
    icon_blue={1946,2,50,50},
    icon_green={1832,745,50,50},
    icon_red={1886,745,50,50},
    icon_amber={1940,745,50,50},
    icon_purple={1994,745,50,50},
    online={2,887,320,48},
    offline={326,887,320,48},
    factor15={1802,831,82,44},
    factor20={1888,831,82,44},
    factor30={650,887,82,44},
    goal50={736,887,218,42},
    goal100={958,887,218,42},
    rate50={1180,887,218,42},
    rate100={1402,887,218,42},
    large_economy={1624,887,218,40},
    large_comfort={2,939,218,40},
    large_comfort_plus={224,939,218,40},
    large_business={446,939,218,40},
    day={668,939,214,40},
    earned={886,939,214,40},
    pending={1104,939,214,40},
    urgent={1322,939,356,39},
    before={1682,939,213,36},
    again={2,983,213,36},
    start={219,983,213,36},
    rewind={436,983,213,36},
    noClock={653,983,213,36},
    save={870,983,350,36},
    reward={1224,983,350,36},
    rewardWin={1578,983,350,36},
    rewardLate={2,1023,350,36},
    off={1846,887,176,34},
    search={356,1023,176,34},
    noCar={536,1023,310,32},
    other={850,1023,310,32},
    moto={1164,1023,310,32},
    slash={2000,2,12,32},
    colon={2016,2,12,32},
    badge_economy={1899,939,128,30},
    badge_comfort={1478,1023,128,30},
    badge_comfort_plus={1610,1023,128,30},
    badge_business={1742,1023,128,30},
    orders={1932,983,76,30},
    order={1874,1023,76,30},
    few={1954,1023,76,30},
    bill_fare={2,1063,105,30},
    bill_tip={111,1063,105,30},
    bill_rating={220,1063,105,30},
    bill_bonus={329,1063,105,30},
    addressA={438,1063,220,28},
    addressB={662,1063,220,28},
    car1={886,1063,195,26},
    car2={1085,1063,195,26},
    car3={1284,1063,195,26},
    car4={1483,1063,195,26},
    car5={1682,1063,195,26},
    car6={2,1097,195,26},
    car7={201,1097,195,26},
    car8={400,1097,195,26},
    car9={599,1097,195,26},
    car10={798,1097,195,26},
    car11={997,1097,195,26},
    car12={1196,1097,195,26},
    car13={1395,1097,195,26},
    car14={1594,1097,195,26},
    car15={1793,1097,195,26},
    car16={2,1127,195,26},
    car17={201,1127,195,26},
    car18={400,1127,195,26},
    car19={599,1127,195,26},
    car20={798,1127,195,26},
    car21={997,1127,195,26},
    car22={1196,1127,195,26},
    car23={1395,1127,195,26},
    car24={1594,1127,195,26},
    car25={1793,1127,195,26},
    car26={2,1157,195,26},
    car27={201,1157,195,26},
    car28={400,1157,195,26},
    car29={599,1157,195,26},
    car30={798,1157,195,26},
    car31={997,1157,195,26},
    car32={1196,1157,195,26},
    car33={1395,1157,195,26},
    car34={1594,1157,195,26},
    car35={1793,1157,195,26},
    car36={2,1187,195,26},
    car37={201,1187,195,26},
    car38={400,1187,195,26},
    car39={599,1187,195,26},
    car40={798,1187,195,26},
    car41={997,1187,195,26},
    car42={1196,1187,195,26},
    car43={1395,1187,195,26},
    car44={1594,1187,195,26},
    car45={1793,1187,195,26},
    car46={2,1217,195,26},
    car47={201,1217,195,26},
    car48={400,1217,195,26},
    car49={599,1217,195,26},
    car50={798,1217,195,26},
    car51={997,1217,195,26},
    car52={1196,1217,195,26},
    car53={1395,1217,195,26},
    car54={1594,1217,195,26},
    car55={1793,1217,195,26},
    car56={2,1247,195,26},
    car57={201,1247,195,26},
    car58={400,1247,195,26},
    car59={599,1247,195,26},
    car60={798,1247,195,26},
    car61={997,1247,195,26},
    car62={1196,1247,195,26},
    car63={1395,1247,195,26},
    car64={1594,1247,195,26},
    car65={1793,1247,195,26},
    car66={2,1277,195,26},
    car67={201,1277,195,26},
    car68={400,1277,195,26},
    car69={599,1277,195,26},
    car70={798,1277,195,26},
    car71={997,1277,195,26},
    car72={1196,1277,195,26},
    car73={1395,1277,195,26},
    car74={1594,1277,195,26},
    car75={1793,1277,195,26},
    car76={2,1307,195,26},
    car77={201,1307,195,26},
    car78={400,1307,195,26},
    car79={599,1307,195,26},
    car80={798,1307,195,26},
    car81={997,1307,195,26},
    car82={1196,1307,195,26},
    car83={1395,1307,195,26},
    car84={1594,1307,195,26},
    car85={1793,1307,195,26},
    car86={2,1337,195,26},
    car87={201,1337,195,26},
    car88={400,1337,195,26},
    car89={599,1337,195,26},
    car90={798,1337,195,26},
    car91={997,1337,195,26},
    car92={1196,1337,195,26},
    car93={1395,1337,195,26},
    car94={1594,1337,195,26},
    car95={1793,1337,195,26},
    car96={2,1367,195,26},
    car97={201,1367,195,26},
    car98={400,1367,195,26},
    car99={599,1367,195,26},
    car100={798,1367,195,26},
    car101={997,1367,195,26},
    car102={1196,1367,195,26},
    car103={1395,1367,195,26},
    car104={1594,1367,195,26},
    car105={1793,1367,195,26},
    car106={2,1397,195,26},
    car107={201,1397,195,26},
    car108={400,1397,195,26},
    car109={599,1397,195,26},
    car110={798,1397,195,26},
    car111={997,1397,195,26},
    car112={1196,1397,195,26},
    car113={1395,1397,195,26},
    car114={1594,1397,195,26},
    car115={1793,1397,195,26},
    car116={2,1427,195,26},
    car117={201,1427,195,26},
    car118={400,1427,195,26},
    car119={599,1427,195,26},
    car120={798,1427,195,26},
    car121={997,1427,195,26},
    car122={1196,1427,195,26},
    car123={1395,1427,195,26},
    car124={1594,1427,195,26},
    car125={1793,1427,195,26},
    car126={2,1457,195,26},
    car127={201,1457,195,26},
    car128={400,1457,195,26},
    car129={599,1457,195,26},
    car130={798,1457,195,26},
    car131={997,1457,195,26},
    car132={1196,1457,195,26},
    car133={1395,1457,195,26},
    car134={1594,1457,195,26},
    car135={1793,1457,195,26},
    car136={2,1487,195,26},
    car137={201,1487,195,26},
    car138={400,1487,195,26},
    car139={599,1487,195,26},
    car140={798,1487,195,26},
    car141={997,1487,195,26},
    car142={1196,1487,195,26},
    car143={1395,1487,195,26},
    car144={1594,1487,195,26},
    car145={1793,1487,195,26},
    car146={2,1517,195,26},
    car147={201,1517,195,26},
    car148={400,1517,195,26},
    car149={599,1517,195,26},
    car150={798,1517,195,26},
    car151={997,1517,195,26},
    car152={1196,1517,195,26},
    car153={1395,1517,195,26},
    car154={1594,1517,195,26},
    car155={1793,1517,195,26},
    car156={2,1547,195,26},
    car157={201,1547,195,26},
    car158={400,1547,195,26},
    car159={599,1547,195,26},
    car160={798,1547,195,26},
    pinA={1974,831,26,26},
    pinB={2004,831,26,26},
    msg_speed={997,1547,282,26},
    sub_speed={1283,1547,282,26},
    msg_turn={1569,1547,282,26},
    sub_turn={2,1577,282,26},
    msg_damage={288,1577,282,26},
    sub_damage={574,1577,282,26},
    msg_earlyStop={860,1577,282,26},
    sub_earlyStop={1146,1577,282,26},
    msg_orderSearch={1432,1577,282,26},
    sub_orderSearch={1718,1577,282,26},
    msg_pickup={2,1607,282,26},
    sub_pickup={288,1607,282,26},
    msg_drive={574,1607,282,26},
    sub_drive={860,1607,282,26},
    msg_wait={1146,1607,282,26},
    sub_wait={1432,1607,282,26},
    msg_stop={1718,1607,282,26},
    sub_stop={2,1637,282,26},
    msg_endStop={288,1637,282,26},
    sub_endStop={574,1637,282,26},
    msg_searching={860,1637,282,26},
    sub_searching={1146,1637,282,26},
    msg_checking={1432,1637,282,26},
    sub_checking={1718,1637,282,26},
    msg_walk={2,1667,282,26},
    sub_walk={288,1667,282,26},
    msg_blocked={574,1667,282,26},
    sub_blocked={860,1667,282,26},
    msg_full={1146,1667,282,26},
    sub_full={1432,1667,282,26},
    msg_move={1718,1667,282,26},
    sub_move={2,1697,282,26},
    msg_safe={288,1697,282,26},
    sub_safe={574,1697,282,26},
    msg_enter={860,1697,282,26},
    sub_enter={1146,1697,282,26},
    msg_exit={1432,1697,282,26},
    sub_exit={1718,1697,282,26},
    msg_cancelstop={2,1727,282,26},
    sub_cancelstop={288,1727,282,26},
    msg_driverWait={574,1727,282,26},
    sub_driverWait={860,1727,282,26},
    msg_late={1146,1727,282,26},
    sub_late={1432,1727,282,26},
    msg_cancel={1718,1727,282,26},
    msg_offline={2,1757,282,26},
    msg_why_blocked={288,1757,282,26},
    msg_why_lost={574,1757,282,26},
    msg_why_exit={860,1757,282,26},
    msg_why_road={1146,1757,282,26},
    msg_why_full={1432,1757,282,26},
    msg_why_driver={1718,1757,282,26},
    msg_why_damage={2,1787,282,26},
    msg_why_wanted={288,1787,282,26},
    msg_why_mission={574,1787,282,26},
    msg_why_unavailable={860,1787,282,26},
    msg_why_money={1146,1787,282,26},
    msg_why_vehicle={1432,1787,282,26},
    msg_why_offline={1718,1787,282,26},
    msg_leveldown={2,1817,282,26},
    msg_plus={288,1817,282,26},
    sub_plus={574,1817,282,26},
    msg_business={860,1817,282,26},
    sub_business={1146,1817,282,26},
    msg_retry={1432,1817,282,26},
    sub_retry={1718,1817,282,26},
    msg_error={2,1847,282,26},
    sub_error={288,1847,282,26},
    msg_uncertain={574,1847,282,26},
    sub_uncertain={860,1847,282,26},
    msg_bank={1855,1547,182,26},
    sub_bank={1146,1847,282,26},
    msg_wallet={1432,1847,182,26},
    sub_wallet={1618,1847,282,26},
    msg_partial={2,1877,182,26},
    sub_partial={188,1877,282,26},
    msg_bonusWin={474,1877,282,26},
    msg_bonusLate={760,1877,282,26},
    msg_won={1046,1877,282,26},
    msg_missed={1332,1877,282,26},
    msg_bonus={1618,1877,282,26},
    msg_unrated={2,1907,282,26},
    msg_level_economy={288,1907,282,26},
    msg_level_comfort={574,1907,282,26},
    msg_level_comfort_plus={860,1907,282,26},
    msg_level_business={1146,1907,282,26},
    edgeTop={1432,1907,392,25},
    edgeBottom={2,1937,392,25},
}
-- End driver cells
UI.driverCells = table.freeze(driverCells)

-- Small projection types keep rendering independent of the native world.
type Order = {
    client:number?, tariff:string?, earlyStop:boolean?, urgent:boolean?, rushWon:boolean?, seconds:number?,
    demand:number?, multiplier:number?, tripMeters:number?, tripEstimate:boolean?, economy:boolean?,
}
type Offer = Order & {
    from:number, to:number, amount:number, meters:number, estimate:boolean?, locked:boolean?,
    remaining:number, offerDuration:number,
}
type Hint = {phase:string, receipt:any?, driverWait:number?, earlyStop:boolean?, reason:string?, waiting:number?, passengerDistance:number?, boardRemaining:number?, radius:number, distance:number?}
type Timer = {phase:string, urgent:boolean?, rushWon:boolean?, seconds:number?}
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

local function numberLabel(ui:any,x:number,y:number,k:number,value:string, cx:number, cy:number, size:number, white:boolean?, language:string?, strip:string?, green:boolean?)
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
            local ok = ui.draw_image(atlas,gx-(index-1)*cell,top,#glyphs*cell,1.5*cell,if green then 0 else c,if green then 0.47 else c,if green then 0.32 else c,1)
            ui.pop_clip_rect()
            if not ok then error("missing "..atlas) end
        end
        left += advance
    end
end

-- Generated by tools/city_ui.py. Logical 1024 x 1024, shared RU/EN layout.
local cityCells: {[string]:{number}} = {
    summary={2,2,392,212},
    history={398,2,352,96},
    stage_walk={2,218,334,60},
    stage_enter={340,218,334,60},
    stage_stop={678,218,334,60},
    stage_checking={2,282,334,60},
    stage_full={340,282,334,60},
    stage_blocked={678,282,334,60},
    stage_pickup={2,346,334,60},
    stage_wait={340,346,334,60},
    stage_search={678,346,334,60},
    timer={2,410,300,58},
    timeout={306,410,300,58},
    factors={610,410,350,44},
    demand={2,472,350,44},
    review_great={356,472,350,44},
    review_damage={2,520,350,44},
    review_speed={356,520,350,44},
    review_turn={2,568,350,44},
    review_damage_speed={356,568,350,44},
    review_damage_turn={2,616,350,44},
    review_rush={356,616,350,44},
    acceptText={754,2,108,40},
    rush={866,2,154,38},
    rushOnly={710,472,154,38},
    won={868,472,154,38},
    onTime={710,520,304,36},
    late={710,568,304,36},
    economy={710,616,128,36},
    comfort={842,616,128,36},
    comfort_plus={2,664,128,36},
    business={134,664,128,36},
    closed={266,664,128,36},
    name1={398,664,84,36},
    name2={486,664,84,36},
    name3={574,664,84,36},
    name4={662,664,84,36},
    name5={750,664,84,36},
    name6={838,664,84,36},
    name7={926,664,84,36},
    name8={2,704,84,36},
    name9={90,704,84,36},
    name10={178,704,84,36},
    name11={266,704,84,36},
    name12={354,704,84,36},
    missing={964,410,42,36},
    unknown={442,704,336,26},
    model={2,744,336,26},
    bike={342,744,336,26},
    no_rear={682,744,336,26},
    level={2,774,336,26},
    vehicle={342,774,336,26},
    unavailable={682,774,336,26},
    ready={2,804,336,26},
    error={342,804,336,26},
    plusOpen={682,804,336,26},
    plusLock={2,834,336,26},
    bizOpen={342,834,336,26},
    bizLock={682,834,336,26},
    fallback={2,864,336,26},
    unknownPay={342,864,336,26},
    class={782,704,228,26},
    repair={682,864,228,26},
    curve={2,894,228,26},
    fixed={234,894,228,26},
    before={466,894,228,26},
    bank={698,894,228,26},
    wallet={2,924,228,26},
    resetText={234,924,228,26},
    backText={466,924,228,26},
    tariffText={698,924,228,26},
    again={2,954,228,26},
}

local function decimal(value:string,language:string?):string
    return if language=="ru" then (value:gsub("%.",",")) else value
end

local function distanceText(meters:number,estimate:boolean?,language:string?):string
    local shown = if meters<1000 then tostring(math.ceil(meters)).." m" else string.format("%.1f km",meters/1000)
    return (if estimate then "~" else "")..decimal(shown,language)
end

local function tier(order:Order):string
    return order.tariff or (if order.economy then "economy" else "comfort")
end

local function limitation(code:string):string
    return if cityCells[code] then code else "vehicle"
end

-- One extra VISE picture per language. Use the same clip API as the address
-- strip so native sprites, the compact phone and offline previews agree.
local function cityPanel(ui:any,x:number,y:number,k:number,language:string?)
    local atlas=root..(if language=="ru" then "atlas_city_ru.png" else "atlas_city_en.png")
    local function tile(name:string,l:number,t:number,scale:number?)
        local cell=cityCells[name]
        local s=k*(scale or 1)
        local left,top=x+l*k,y+t*k
        ui.push_clip_rect(left,top,cell[3]*s,cell[4]*s)
        local ok=ui.draw_image(atlas,left-cell[1]*s,top-cell[2]*s,1024*s,1024*s,1,1,1,1)
        ui.pop_clip_rect()
        if not ok then error("missing "..atlas) end
    end
    local function fit(value:string,cx:number,cy:number,size:number,width:number,white:boolean?)
        numberLabel(ui,x,y,k,value,cx,cy,math.min(size,width/numberWidth(value,1)),white,language)
    end
    local function timer(seconds:number,cx:number,cy:number,size:number,white:boolean)
        local total=math.clamp(math.ceil(seconds),0,5999)
        local offset=size*0.73
        fit(string.format("%02d",math.floor(total/60)),cx-offset,cy,size,50,white)
        fit(string.format("%02d",total%60),cx+offset,cy,size,50,white)
    end
    local function passenger(order:Order,l:number,t:number,scale:number?)
        if order.client then tile("name"..order.client,l,t,scale) end
    end
    local function rush(order:Order,l:number,t:number)
        if not order.urgent then return end
        if order.rushWon then
            tile("won",l,t)
        elseif order.seconds then
            tile("rush",l,t)
            timer(order.seconds,l+115.5,t+19,22,false)
        else
            tile("rushOnly",l,t)
        end
    end
    local function distance(meters:number?,estimate:boolean?,cx:number,cy:number,size:number,width:number)
        if meters then
            fit(distanceText(meters,estimate,language),cx,cy,size,width)
        else
            tile("missing",cx-21,cy-18)
        end
    end
    local function factors(order:Order,l:number,t:number)
        tile("factors",l,t)
        fit(decimal(string.format("%.1f",order.demand or 1),language),l+133,t+22,23,54)
        fit(decimal(string.format("%.2f",order.multiplier or 1),language),l+311,t+22,23,66)
    end
    local function center(name:string,cx:number,cy:number,scale:number?)
        local cell=cityCells[name]
        local s=scale or 1
        tile(name,cx-cell[3]*s/2,cy-cell[4]*s/2,s)
    end
    return {tile=tile,fit=fit,timer=timer,passenger=passenger,rush=rush,distance=distance,factors=factors,center=center}
end

-- Logical positions in the bilingual driver sheet, also used on the phone.
local function driver(ui:any,x:number,y:number,k:number,lang:string?)
    local path=root.."atlas_driver_"..(if lang=="ru" then "ru" else "en")..".png"
    return function(name:string,l:number,t:number,scale:number?)
        local cell=assert(driverCells[name],"driver cell "..name)
        local s=k*(scale or 1)
        local a,b=x+l*k,y+t*k
        ui.push_clip_rect(a,b,cell[3]*s,cell[4]*s)
        local ok=ui.draw_image(path,a-cell[1]*s,b-cell[2]*s,2048*s,2048*s,1,1,1,1)
        ui.pop_clip_rect()
        if not ok then error("missing "..path) end
    end
end

local function offerCard(ui:any,r:Offer,x:number,y:number,k:number,lang:string?,device:string?)
    local p=cityPanel(ui,x,y,k,lang)
    local draw=driver(ui,x,y,k,lang)
    local surge=(r.demand or 1)>1
    local extra=(if surge then 60 else 0)+(if r.urgent then 46 else 0)
    local phone=device==nil
    if not phone then
        draw("edgeTop",0,0)
        ui.draw_rect(x,y+24*k,392*k,(250+extra)*k,1,1,1,1,0)
        draw("edgeBottom",0,273+extra)
    end
    p.passenger(r,14,12,1.08)
    p.tile(tier(r),244,12)
    draw("metrics",18,60)
    p.distance(r.meters,r.estimate,104,116,31,151)
    p.distance(r.tripMeters,r.tripEstimate,288,116,31,151)
    local top=if phone then 170 else 156
    if surge then
        draw("surge",18,top)
        draw("factor"..math.round((r.demand or 1)*10),282,top+4)
        top+=60
    end
    if r.urgent then
        draw("urgent",18,top)
        p.timer(r.seconds or 0,312,top+20,21,false)
        top+=46
    end
    if phone then top+=(if extra==0 then 82 else 26) end
    for i,id in {r.from,r.to} do
        local key=if i==1 then "A" else "B"
        local line=top+(i-1)*(if phone then 92 else 35)
        if phone then
            draw("address"..key,54,line)
            line+=26
        end
        draw("pin"..key,18,line+5)
        local left,ay=x+54*k,y+line*k
        ui.push_clip_rect(left,ay,320*k,36*k)
        ui.draw_image(root.."r_places.png",left-(id%6)*320*k,ay-math.floor(id/6)*36*k,1920*k,2016*k,1,1,1,1)
        ui.pop_clip_rect()
    end
    local by=if phone then 564 else 232+extra
    local bh=if phone then 70 else 52
    draw("buttons"..(device or "phone")..(if surge then "1" else "0"),18,by)
    local remaining=math.clamp(r.remaining,0,r.offerDuration)
    if remaining>0 then
        ui.draw_rect(x+185*k,y+(by+bh-8)*k,174*k*remaining/r.offerDuration,3*k,
            if surge then 1 else 0.62,if surge then 1 else 0.36,if surge then 1 else 0,0.64,1*k)
    end
    p.fit(tostring(math.ceil(remaining))..(if lang=="ru" then " c" else " s"),342,by+bh/2,if phone then 22 else 19,54,surge)
end

function UI.offer(ui:any,ride:Offer,pad:string,language:string?)
    local device=if pad=="dualshock" or pad=="dualsense" then "ps" elseif pad=="none" then "kb" else "xbox"
    local extra=(if (ride.demand or 1)>1 then 60 else 0)+(if ride.urgent then 46 else 0)
    offerCard(ui,ride,1440,660-extra,1,language,device)
end

-- Independent of UI.hint. Keep the 12%-height zone banner and captions clear.
function UI.timer(ui:any,ride:Timer,w:number,h:number,language:string?)
    -- Arrival wins even at zero seconds. A failed exit task can leave phase=drive.
    if ride.rushWon or not (ride.phase=="drive" and ride.urgent and ride.seconds and w>0 and h>0) then return end
    local k=math.min(w*0.9/300,h/1080)
    local panel=cityPanel(ui,(w-300*k)/2,h*0.05,k,language)
    panel.tile(if ride.seconds>0 then "timer" else "timeout",0,0)
    panel.timer(ride.seconds,241,29,30,false)
end

function UI.passengerMarker(ui:any,pin:any)
    local w,h=ui.viewport_size()
    if w<=0 or h<=0 then return end
    local k=math.clamp(h/1080,0.8,2)
    local r,g,b=1,0.84,0.04
    local x,y=pin.x*w,pin.y*h
    local dx,dy=pin.dx or 0,pin.dy or 1
    for _,outline in {true,false} do
        for _,side in {-1,1} do
            local left = x+(side*10*dy-9*dx)*k
            local top = y-(side*10*dx+9*dy)*k
            if outline then ui.draw_line(left,top,x,y,0.05,0.05,0.06,0.94,8*k)
            else ui.draw_line(left,top,x,y,r,g,b,1,4*k) end
        end
    end
end

-- One shared sheet from tools/trip_ui.py, with English in the lower half.
local tripCells: {[string]:{number}} = {
    driverWait={2,2,354,60}, earlyStop={2,66,354,60}, partial={2,130,350,36},
    orderSearch={2,170,176,44}, dot={194,170,6,6}, earlyAddress={2,218,216,30},
}
local function tripSprite(ui:any,name:string,x:number,y:number,k:number,language:string?,alpha:number?)
    local cell=tripCells[name]
    local top=cell[2]+(if language=="ru" then 0 else 256)
    ui.push_clip_rect(x,y,cell[3]*k,cell[4]*k)
    local ok=ui.draw_image(root.."atlas_trip.png",x-cell[1]*k,y-top*k,384*k,512*k,1,1,1,alpha or 1)
    ui.pop_clip_rect()
    return ok
end

function UI.hint(ride:Hint):string?
    local phase = ride.phase
    if phase=="cancel" then return "cancelstop" end
    if phase=="checking" then return if ride.receipt then nil else "orderSearch" end
    if phase=="drive" then
        if ride.driverWait~=nil then return "driverWait" end
        if ride.earlyStop then return if ride.reason=="move" then "move" else "earlyStop" end
    end
    if ride.reason=="move" then return "move" end
    if phase=="pickup" and (ride.passengerDistance or ride.boardRemaining) then return "pickup" end
    if phase=="pickup" and ride.waiting~=nil then return "searching" end
    if phase=="board" and ride.reason then return ride.reason end
    if phase=="board" or phase=="exit" then return phase end
    if (phase=="pickup" or phase=="drive") and ride.distance and ride.distance<=100 then
        return if ride.distance<=ride.radius then "stop" else phase
    end
    return nil
end

local function zone(ui:any,ride:any,hint:string,x:number,y:number,k:number,language:string?)
    if (ride.phase=="board" or ride.phase=="pickup") and ride.boardStage
        and (ride.phase=="board" or ride.passengerDistance or ride.boardRemaining) then
        local stage=if ride.phase=="board" and ride.reason then ride.reason else ride.boardStage
        local panel=cityPanel(ui,x,y,k,language)
        panel.tile("stage_"..stage,10,0)
        panel.distance(ride.passengerDistance,false,233,30,22,74)
        if ride.boardRemaining and ride.boardRemaining<=10 then
            panel.fit(tostring(math.ceil(ride.boardRemaining))..(if language=="ru" then " c" else " s"),310,30,22,58)
        end
        return true
    end
    if hint=="driverWait" or hint=="earlyStop" then
        if not tripSprite(ui,hint,x,y,k,language) then return false end
        if hint=="driverWait" then
            -- The colon is baked into the badge. Round up until the last instant.
            local left=math.clamp(math.ceil(ride.driverWait),0,30)
            numberLabel(ui,x,y,k,"0",280,30,28,true,language)
            numberLabel(ui,x,y,k,string.format("%02d",left),311,30,28,true,language)
        end
        return true
    end
    local drawn=ui.draw_image(assets(language).."r_zone_"..hint..".png",x,y,354*k,60*k,1,1,1,1)
    if drawn and (hint=="pickup" or hint=="drive") then
        local left=math.ceil(ride.distance-ride.radius)
        numberLabel(ui,x,y,k,tostring(left).." m",300,30,26,nil,language)
    end
    return drawn
end

-- One top-right slot. Only the owner selected by tick draws here.
local function popup(ui:any,lang:string?,title:string,sub:string?,tone:string,progress:number?)
    local w,h=ui.viewport_size()
    local k=math.min(w/1920,h/1080)
    local x,y=w-504*k,74*k
    local draw=driver(ui,x,y,k,lang)
    draw("banner",0,0)
    draw("icon_"..tone,17,21)
    draw("msg_"..title,83,17)
    if sub then draw(sub,83,47) end
    if progress and progress>0 then
        local c=if tone=="green" then {0,0.65,0.46} elseif tone=="purple" then {0.5,0.21,0.86}
            elseif tone=="amber" then {0.97,0.62,0.05} else {0.8,0.23,0.17}
        ui.draw_rect(x+23*k,y+88*k,370*k*math.min(1,progress),4*k,c[1],c[2],c[3],0.8,1)
    end
    return cityPanel(ui,x,y,k,lang),draw
end

function UI.reaction(ui:any,key:string,left:number,language:string?)
    if left<=0 then return end
    local code=if key=="stop" then "earlyStop" else key
    popup(ui,language,code,"sub_"..code,if key=="stop" then "red" else "amber",left/3)
end

function UI.banner(ui:any,ride:any,_w:number,_h:number,language:string?)
    local hint=UI.hint(ride)
    if not hint then return end
    local name:string=hint
    if hint=="stop" and ride.phase=="drive" then name="endStop"
    elseif hint=="move" and (ride.phase=="drive" or ride.phase=="exit") then name="safe"
    elseif hint=="board" then name=ride.boardStage or "enter"
    elseif hint=="pickup" and (ride.passengerDistance or ride.boardRemaining) then
        name=ride.boardStage or "pickup"
    end
    if name=="search" then name="searching" end
    if not driverCells["sub_"..name] then name="checking" end
    local tone=if name=="driverWait" or name=="earlyStop" then "red"
        elseif name=="safe" or name=="move" or name=="full" or name=="blocked" or name=="cancelstop" then "amber"
        elseif name=="stop" or name=="endStop" or name=="enter" then "green" else "blue"
    local countdown = (ride.phase=="board" or ride.phase=="pickup") and ride.boardRemaining and ride.boardRemaining<=10
    local p,draw=popup(ui,language,name,if countdown then nil else "sub_"..name,tone,nil)
    if countdown then
        local small = name~="walk" and name~="wait"
        draw("sub_"..name,83,if small then 50 else 47,if small then 0.79 else 1)
        p.fit(tostring(math.ceil(ride.boardRemaining))..(if language=="ru" then " c" else " s"),350,60,19,64)
    end
    if name=="driverWait" then
        draw("colon",307,44)
        p.timer(ride.driverWait,313,60,21,false)
    elseif name=="pickup" or name=="drive" then
        p.distance(if ride.distance then math.max(0,ride.distance-ride.radius) else nil,false,285,60,20,127)
    elseif name=="wait" or name=="walk" then
        p.distance(ride.passengerDistance,false,254,60,20,99)

    end
end

function UI.notice(ui:any,n:any,language:string?)
    local kind=n.kind
    local key,sub,tone=kind,"sub_"..kind,"amber"
    if kind=="leveldown" then sub="msg_level_"..n.level
    elseif kind=="business" or kind=="plus" then tone="purple"
    elseif kind=="approach" then key,sub="blocked","sub_blocked"
    elseif kind=="offline" or kind=="cancel" then
        sub="msg_why_"..(n.reason or "unavailable")
        if not driverCells[sub] then sub="msg_why_unavailable" end
        tone="red"
    elseif kind=="error" or kind=="retry" then tone="red" end
    popup(ui,language,key,sub,tone,n.left/4)
end

function UI.miniReceipt(ui:any,n:any,lang:string?,_phoneVisible:boolean?)
    local b=n.bill
    if b.result~="bank" and b.result~="wallet" then
        popup(ui,lang,"uncertain","sub_uncertain","red",n.left/4)
        return
    end
    local x,y=1416,74
    local draw=driver(ui,x,y,1,lang)
    local p=cityPanel(ui,x,y,1,lang)
    local key=if b.earlyStop then "partial" else b.result
    draw("bill",0,0)
    if b.bonus and b.review then draw("banner",0,153) end
    draw(if b.earlyStop then "icon_amber" else "icon_green",17,21)
    draw("msg_"..key,83,17)
    local detail=if b.bonus then "msg_bonus" else "sub_"..key
    if b.urgent and not b.earlyStop then
        detail=if b.bonus then (if b.rushWon then "msg_bonusWin" else "msg_bonusLate")
            elseif b.rushWon then "msg_won" else "msg_missed"
    end
    draw(detail,83,47)
    p.fit("$"..b.amount,331,30,30,125)
    draw("bill_fare",21,91)
    p.fit("$"..b.base,144,106,20,79)
    draw(if b.bonus then "bill_bonus" else "bill_tip",211,91)
    p.fit("$"..(b.bonus or b.tip),353,106,20,84)
    if b.bonus then
        draw("bill_tip",21,120)
        p.fit("$"..b.tip,144,135,20,79)
    end
    local row=if b.bonus then 155 else 128
    if b.stars then
        for i=1,5 do
            ui.draw_image(assets(lang).."hud_bill_"..(if i<=b.stars then "star" else "empty")..".png",
                x+20+(i-1)*26,y+row,26,26,1,1,1,1)
        end
    else draw("msg_unrated",21,row) end
    if n.rating then
        draw("bill_rating",211,row-2)
        p.fit(decimal(string.format("%.2f",n.rating),lang),353,row+13,21,79)
    end
    if b.review then
        p.tile("review_"..b.review,33,if b.bonus then 187 else 158)
    end
    ui.draw_rect(x+23,y+(if b.bonus and b.review then 241 else 204),370*math.clamp(n.left/(if b.bonus then 5 else 4),0.001,1),4,0,0.62,0.43,0.8,1)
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

    local function dropoff(order:any,left:number,top:number,width:number)
        if order.earlyStop then
            tripSprite(ui,"earlyAddress",x+left*k,y+top*k,k*width/260,language)
        else
            place(order.to,left,top,width)
        end
    end

    local panel=cityPanel(ui,x,y,k,language)
    local function rating(value:number?,cx:number,cy:number)
        if value then
            panel.fit(decimal(string.format("%.2f",value),language),cx,cy,23,76)
        else
            panel.center("missing",cx,cy)
        end
    end
    local function fill(left:number,top:number,width:number,height:number,fraction:number,danger:boolean?)
        ui.draw_rect(x+left*k,y+top*k,width*k,height*k,0.94,0.95,0.96,1,18*k)
        if fraction>0 then
            ui.push_clip_rect(x+left*k,y+top*k,width*k*math.min(1,fraction),height*k)
            ui.draw_rect(x+left*k,y+top*k,width*k,height*k,1,if danger then 0.65 else 0.85,
                if danger then 0.59 else 0.14,1,18*k)
            ui.pop_clip_rect()
        end
    end
    local function profileScreen(confirm:boolean)
        ui.push_clip_rect(x,y,410*k,838*k)
        local ok=image("e04_profile",if confirm then -410 else 0,0,820,838)
        ui.pop_clip_rect()
        return ok
    end
    local draw=driver(ui,x,y,k,language)
    local function dashboard(searching:boolean)
        local state=if ride.profile then ride.profile.state else {level="comfort",trips=0}
        local terms=ride.preview or ride
        local car=terms.vehicleStatus
        draw("home",12,61)
        draw(if searching then "search" else "off",198,80)
        local key=if not car or not car.model then "noCar" elseif car.modelId then "car"..car.modelId
            elseif car.source=="bike" then "moto" else "other"
        draw(key,46,168)
        if car and car.model then draw("badge_"..car.baseClass,44,206) end
        if terms.blocked then panel.center("closed",99,311)
        else draw("large_"..tier(terms),37,289) end
        rating(ride.rating,338,301)
        image("e04_star",274,287,26,28)
        local function counter(n:number,total:number,cy:number)
            panel.fit(tostring(math.min(n,total)),299,cy,20,43)
            draw("slash",319,cy-16)
            panel.fit(tostring(total),353,cy,20,42)
        end
        local function progress(f:number,top:number,r:number,g:number,b:number)
            if f>0 then ui.draw_rect(x+47*k,y+top*k,316*k*math.min(1,f),7*k,r,g,b,1,3*k) end
        end
        if state.level=="business" then
            draw("top",30,336)
            panel.fit(tostring(state.trips),153,393,18,77)
        else
            local target=if state.level=="comfort" then 50 else 100
            draw((if state.trips>=target then "rate" else "goal")..target,47,344)
            counter(state.trips,target,365)
            progress(state.trips/target,396,0.84,0.57,0)
        end
        local day,now=state.day,ride.gameMinute
        if day and now and now>=day.start+1440 then day=nil end
        local count=if day then day.count else 0
        draw(if day and day.pending then "pending" elseif count==20 then "earned" else "day",47,438)
        counter(count,20,516)
        progress(count/20,484,0,0.49,0.37)
        if not now then draw("noClock",47,498)
        elseif day and now<day.start then draw("rewind",47,498)
        elseif not day then draw("start",47,498)
        else
            draw(if count==20 then "again" else "before",47,498)
            local cx=if count==20 then 150 else 110
            draw("colon",cx-6,500)
            panel.timer(day.start%1440,cx,516,19,false)
        end
        local countShift=ride.count or 0
        panel.fit(tostring(countShift),150,576,20,44)
        local unit="orders"
        if countShift==1 or (language=="ru" and countShift%10==1 and countShift%100~=11) then unit="order"
        elseif language=="ru" and countShift%10>=2 and countShift%10<=4 and (countShift%100<12 or countShift%100>14) then unit="few" end
        draw(unit,176,561)
        panel.fit("$"..ride.income,315,576,23,126)
        if ride.reason and not searching then
            local name=if ride.reason=="cancelled" then "v2_cancelled" else "state_"..ride.reason
            image(name,86,581,238,70)
        elseif ride.profile and ride.profile.error then draw("save",30,600)
        elseif terms.blocked then
            panel.center(limitation((terms.reasons or {})[1] or "vehicle"),205,619)
        end
        draw(if searching then "offline" else "online",45,656)
    end
    local phase = ride.phase
    local page = ride.tab or phase
    if phase=="checking" and ride.receipt then page="receipt" end
    local prompt,base = "",380
    if page=="home" or page=="checking" then
        local searching = page=="checking"
        dashboard(searching)
        if searching then prompt,base = "v2_search",415 else prompt,base = "v2_home",660 end
    elseif page=="reset" then
        if not profileScreen(true) then return false end
        local state,choice=ride.profile.state,ride.resetPrompt
        rating(state.rating,325,377)
        panel.fit(tostring(state.trips),325,417,21,91)
        panel.center(state.level,304,457,0.9)
        fill(30,648,350,55,if choice.confirm then 0 else 1)
        panel.center("backText",205,675,1.22)
        fill(30,718,350,56,choice.seconds/3,true)
        if choice.confirm then
            ui.draw_rect(x+33*k,y+730*k,5*k,32*k,0.8,0.17,0.12,1,2*k)
        end
        panel.center("resetText",205,746,1.22)
        prompt,base = "v2_back",215
    elseif page=="profile" then
        if not profileScreen(false) then return false end
        local state=if ride.profile then ride.profile.state else {level="comfort",trips=0}
        local terms=ride.preview or ride
        local car=terms.vehicleStatus
        panel.center(if terms.blocked then "closed" else tier(terms),294,294,1.23)
        panel.center(if car then car.baseClass else tier(terms),96,376)
        panel.center(state.level,286,376)
        local reasons=terms.reasons or {}
        if #reasons==0 then panel.center("ready",205,456) end
        local rows=math.min(4,#reasons)
        for i=1,rows do
            panel.center(limitation(reasons[i]),205,407+(i-0.5)*99/rows,if rows==4 then 0.93 else 1)
        end
        rating(ride.rating,315,530)
        if ride.rating and not image("e04_star",346,516,26,28) then return false end
        panel.fit(tostring(state.trips),323,562,22,108)
        panel.center(if state.level=="comfort" then "plusLock" else "plusOpen",205,608)
        panel.center(if state.level=="business" then "bizOpen" else "bizLock",205,642)
        if not image(if ride.sound then "v2_on" else "v2_off",316,673,54,32) then return false end
        if ride.resetFailed or (ride.profile and ride.profile.error) then panel.center("error",205,723) end
        prompt,base = "v2_profile",680
    elseif page=="income" then
        if not image("v2_income",0,0,410,838) then return false end
        local total="$"..ride.income
        local size=math.min(49,304/numberWidth(total,1))
        label(total,math.max(117,50+numberWidth(total,size)/2),221,size)
        label(tostring(ride.count),332,269,25)
        if #ride.history == 0 then
            if not image("v2_empty",30,395,350,95) then return false end
            prompt,base = "v2_back",215
        else
            local first = math.floor((ride.cursor-1)/3)*3+1
            local last=math.min(first+2,#ride.history)
            local cityPage=false
            for i=first,last do
                if ride.history[i].client then
                    cityPage=true
                    break
                end
            end
            for i=first,last do
                local row = ride.history[i]
                if cityPage then
                    local top=380+(i-first)*106
                    if i==ride.cursor then ui.draw_rect(x+25*k,y+(top-4)*k,360*k,104*k,1,0.83,0.04,1,23*k) end
                    panel.tile("history",29,top)
                    panel.passenger(row,34,4+top,0.9)
                    panel.fit("$"..row.amount,322,top+19,24,96)
                    if not image("r_ab",45,top+39,24,52) then return false end
                    place(row.from,78,top+37,230)
                    dropoff(row,78,top+63,230)
                else
                    local top=388+(i-first)*97
                    if i==ride.cursor then ui.draw_rect(x+25*k,y+(top-4)*k,360*k,94*k,1,0.83,0.04,1,23*k) end
                    if not image("r_row",29,top,352,86) then return false end
                    place(row.from,76,top+16,220)
                    dropoff(row,76,top+45,220)
                    label("$"..row.amount,333,top+43,26)
                end
            end
            prompt,base = "v2_income",565
        end
    elseif page=="receipt" or page=="record" then
        local receipt = if page=="record" then ride.history[ride.cursor] else ride.receipt
        if not image("r_bill",0,0,410,838) then return false end
        local paid=receipt.result=="bank" or receipt.result=="wallet"
        if paid then
            numberLabel(ui,x,y,k,"$"..receipt.amount,205,161,53,false,language,nil,true)
            panel.center(receipt.result,205,211,1.26)
            panel.fit("$"..receipt.base,320,264,24,108)
            panel.fit("$"..receipt.tip,320,303,23,108)
        else
            panel.center("unknownPay",205,177,1.08)
            panel.center("missing",320,264)
            panel.center("missing",320,303)
        end
        panel.center(tier(receipt),96,264,0.93)
        panel.distance(receipt.tripMeters,receipt.tripEstimate,210,264,19,100)
        panel.fit("$"..receipt.income,294,342,22,148)
        panel.factors(receipt,30,372)
        if receipt.fareType=="fallback" or receipt.fareType=="fixed" then
            panel.center(receipt.fareType,205,438)
        else
            panel.center("before",130,438)
            rating(receipt.ratingBefore,316,438)
        end
        if receipt.bonus then
            draw(if not receipt.urgent then "reward" elseif receipt.rushWon then "rewardWin" else "rewardLate",30,456)
        elseif receipt.earlyStop then
            if not tripSprite(ui,"partial",x+30*k,y+456*k,k,language) then return false end
        elseif receipt.urgent then
            panel.tile(if receipt.rushWon then "onTime" else "late",53,456)
        end
        panel.passenger(receipt,30,497)
        if receipt.stars then
            for i=1,receipt.stars do
                if not image("e04_star",374-28*i,501,26,28) then return false end
            end
        elseif not image("e04_unrated",266,501,107,28) then return false end
        if receipt.client and receipt.review and cityCells["review_"..receipt.review] then
            panel.tile("review_"..receipt.review,30,540)
        elseif receipt.why and not image("r_"..receipt.why,137,546,136,32) then return false end
        if not image("r_ab",39,602,26,56) then return false end
        place(receipt.from,73,600,290)
        dropoff(receipt,73,633,290)
        rating(receipt.rating,321,702)
        if paid and receipt.tariff and receipt.fareType then
            local row=if receipt.fareType=="curve" then 0 elseif receipt.fareType=="fallback" then 1
                elseif receipt.tariff=="economy" then 2 else 3
            ui.push_clip_rect(x+30*k,y+742*k,350*k,32*k)
            local ok=image("r_rates",30,742-row*32,350,128)
            ui.pop_clip_rect()
            if not ok then return false end
            if row<2 then
                panel.fit(decimal(string.format("%.1f",receipt.tariffFactor or 1),language),323,757,20,56)
            end
        end
        if page=="record" then
            prompt,base = "v2_back",215
        else
            prompt,base = "v2_again",610
        end
    elseif page=="offer" then
        prompt,base = "offer",510
        ui.draw_rect(x+12*k,y+61*k,386*k,739*k,1,1,1,1,0)
        draw("phoneOrder",12,61)
        offerCard(ui,ride,x+12*k,y+145*k,k*386/392,language,nil)
    elseif page=="cancel" then
        if not image("v2_search",0,0,410,838) then return false end
        if not image("state_cancel",30,462,350,104) then return false end
        prompt,base = "trip",210
    else
        local sheet = if page=="pickup" then "pickup" elseif page=="board" then "board" else "drive"
        if not image("r_"..sheet,0,0,410,838) then return false end
        place(ride.from,70,484,303)
        dropoff(ride,70,538,303)
        panel.passenger(ride,30,152)
        panel.tile(tier(ride),247,152)
        panel.rush(ride,128,396)
        if sheet=="drive" then
            local total=math.clamp(math.floor((if page=="exit" then ride.duration else ride.elapsed) or 0),0,5999)
            panel.timer(total,115,272,32,false)
            for _,dy in {-5,5} do
                ui.draw_rect(x+113*k,y+(270+dy)*k,4*k,4*k,0.11,0.11,0.12,1,2*k)
            end
        else
            panel.distance(ride.passengerDistance or ride.distance,false,115,271,28,155)
        end
        panel.distance(if ride.earlyStop then nil else ride.tripMeters,ride.tripEstimate,295,271,28,155)
        if (ride.demand or 1)>1 then
            draw("surge",27,326)
            draw("factor"..math.round(ride.demand*10),291,330)
        end
        local hint = UI.hint(ride)
        if hint and not zone(ui,ride,hint,x+28*k,y+683*k,k,language) then return false end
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
