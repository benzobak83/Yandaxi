"""Build the bilingual driver sheet and the MM3 lookup from the reviewed fleet."""
import argparse
import csv
from pathlib import Path
import re
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT/"scripts/media/yandaxi"
TABLE = ROOT/"project/experiments/yandaxi-classes.csv"
INK, GRAY, WHITE = "#1c1e25", "#596273", "#ffffff"
GOLD, MINT, PURPLE = "#ffda22", "#006e52", "#7934d4"
TIERS = {"Эконом":"economy", "Комфорт":"comfort", "Комфорт+":"comfort_plus", "Бизнес":"business"}


def fleet():
    with TABLE.open(encoding="utf-8-sig") as file:
        rows = list(csv.DictReader(file, delimiter=";"))
    assert len(rows) == len({row["MM3"] for row in rows}) == 160
    assert len({row["Код VISE"] for row in rows}) == len(rows)
    lines = ["local fleet = {"]
    for i, row in enumerate(rows, 1):
        model = row["MM3"]
        assert re.fullmatch("0x[0-9A-F]{16}", model)
        sport = row["Категория VISE"] in ("Спортивные", "Суперкары", "Спортивная классика")
        tier = TIERS[row["Класс"]]
        price = row["Регистрация, $"]
        if sport:
            assert tier == "business"
        elif price:
            assert tier == list(TIERS.values())[sum(int(price) >= n for n in (4000, 8000, 20000))]
        lines.append(f'    ["{model}"]={{id={i},tier="{tier}",sport={str(sport).lower()}}}, -- {row["Код VISE"]}')
    return rows, "\n".join(lines+["}"])


def render(rows, lang):
    tiles = {}

    def add(key, w, h, color=None, radius=0):
        nonlocal image, d
        assert key not in tiles
        image = tiles[key] = Image.new("RGBA", (w*2,h*2))
        d = ImageDraw.Draw(image)
        if color:
            rect(0,0,w,h,color,radius)

    def rect(x,y,w,h,c,r=0):
        d.rounded_rectangle((x*2,y*2,(x+w)*2-1,(y+h)*2-1),2*r,fill=c)

    def label(pair,x,y,sz,width,c=INK,anchor="m"):
        text = pair[lang] if isinstance(pair,tuple) else pair
        while True:
            font = ImageFont.truetype(str(MEDIA/"PTSans-Bold.ttf"),sz*2)
            if d.textlength(text,font=font) <= width*2:
                break
            sz -= 1
            assert sz >= 12, text
        d.text((x*2,y*2-2),text,c,font,anchor=anchor+"m")

    def poly(pts,c):
        d.polygon([(2*x,2*y) for x,y in pts],fill=c)

    image = d = None
    add("home",386,739,WHITE)
    label(("Город","City"),18,35,29,181,anchor="l")
    rect(18,73,350,112,"#252832",21)
    label(("Ваша машина","Your vehicle"),34,95,16,215,"#cdd3e0","l")
    rect(32,145,129,30,"#414653",10)
    # A small taxi silhouette leaves the entire model name unobstructed.
    poly([(229,153),(249,147),(272,129),(317,129),(340,148),(354,153),(354,164),(229,164)],GOLD)
    poly([(256,147),(275,133),(290,133),(290,147)],"#464e61")
    poly([(294,133),(315,133),(333,147),(294,147)],"#464e61")
    rect(286,124,18,5,GOLD,2)
    for x in (252,333):
        rect(x-10,154,20,20,"#12151c",10)
        rect(x-5,159,10,10,"#b8c5d6",5)
    label(("Ваш тариф","Your fare class"),25,214,18,205,GRAY,"l")
    rect(18,275,350,82,"#fff1b7",19)
    rect(35,335,316,7,"#e8d997",3)
    rect(18,370,350,112,"#dcf7ee",19)
    rect(35,423,316,7,"#bcded5",3)
    label("+$1 000",352,397,21,106,MINT,"r")
    label(("За смену","Shift"),26,515,19,100,GRAY,"l")
    rect(18,590,350,58,GOLD,20)
    rect(18,664,350,56,"#f1f2f5",17)
    rect(133,664,120,56,GOLD,17)
    for x,pair in [(75,("Доход","Income")),(193,("Город","City")),(310,("Профиль","Profile"))]:
        label(pair,x,692,19,106)
    for key,pair in [("online",("На линию","Go online")),("offline",("Сойти с линии","Go offline"))]:
        add(key,320,48)
        label(pair,160,24,25,300)
    for key,pair in [("off",("Вне линии","Offline")),("search",("Ищем заказ","Looking for a ride"))]:
        add(key,176,34)
        label(pair,170,17,18,167,GRAY if key=="off" else MINT,"r")
    for i,row in enumerate(rows,1):
        add("car"+str(i),195,26)
        label(row["Модель"],1,13,21,192,WHITE,"l")
    for key,pair in [("noCar",("Сядьте за руль","Get in the driver’s seat")),
                     ("other",("Автомобиль","Car")),("moto",("Мототакси","Motorcycle taxi"))]:
        add(key,310,32)
        label(pair,1,16,23,307,WHITE,"l")
    for ru,en in TIERS.items():
        name=(ru, en.replace("_plus","+").capitalize())
        add("badge_"+en,128,30)
        label(name,64,15,17,123,WHITE)
        add("large_"+en,218,40)
        label(name,1,20,31,215,INK,"l")
    for key,pair in [("goal50",("До «Комфорт+»","To Comfort+")),("goal100",("До «Бизнеса»","To Business")),
                     ("rate50",("Рейтинг выше 3,00","Rating above 3.00")),("rate100",("Рейтинг выше 3,50","Rating above 3.50"))]:
        add(key,218,42)
        label(pair,0,21,20,215,"#614513","l")
    add("top",350,82,"#eee6ff",19)
    label(("Высший допуск","Highest tier"),16,22,20,192,PURPLE,"l")
    label(("Бизнес","Business"),333,22,21,122,PURPLE,"r")
    label(("Поездок","Trips"),16,57,17,80,PURPLE,"l")
    label(("Рейтинг выше 3,20","Keep rating above 3.20"),334,57,16,170,PURPLE,"r")
    for key,pair in [("day",("Премия за сутки","Daily bonus")),("earned",("Премия получена","Bonus earned")),
                     ("pending",("Проверьте баланс","Check balance"))]:
        add(key,214,40)
        label(pair,0,20,20,212,MINT,"l")
    for key,pair in [("before",("До","Until")),("again",("Снова в","Again at")),
                     ("start",("С первого заказа · 24 ч","First order starts 24h")),("rewind",("Ждём возврата времени","Waiting for clock sync")),("noClock",("Время недоступно","Clock unavailable"))]:
        add(key,213,36)
        label(pair,0,18,17,211,MINT,"l")
    for key,pair in [("orders",("заказов","trips")),("order",("заказ","trip")),("few",("заказа","trips"))]:
        add(key,76,30)
        label(pair,0,15,17,76,GRAY,"l")
    for key,pair in [("hurt",("Тариф снижен · почините кузов","Lower fare · repair the body")),
                     ("wash",("Тариф снижен · помойте машину","Lower fare · wash the car")),
                     ("good",("Машина обслужена","Vehicle serviced")),
                     ("save",("Профиль не сохранён","Profile not saved")),
                     ("reward",("Премия за сутки  +$1 000","Daily bonus  +$1,000")),
                     ("rewardWin",("Вовремя · Премия +$1 000","On time · Daily bonus +$1,000")),
                     ("rewardLate",("Опоздание · Премия +$1 000","Late · Daily bonus +$1,000"))]:
        add(key,350,36,"#dcf7ee" if key=="good" or key.startswith("reward") else "#ffebe7",12)
        label(pair,175,18,18,334,MINT if key=="good" or key.startswith("reward") else "#ad352b")
    for key,s in [("slash","/"),("colon",":")]:
        add(key,12,32)
        label(s,6,16,20,12)
    add("phoneOrder",386,82,WHITE)
    label(("Новый заказ","New request"),20,40,28,318,anchor="l")
    rect(327,18,40,40,GOLD,14)
    label("Y",347,38,26,34)
    add("edgeTop",392,25)
    rect(0,0,392,55,WHITE,23)
    add("edgeBottom",392,25)
    rect(0,-30,392,55,WHITE,23)
    add("metrics",356,88)
    for x,c,col,pair in [(0,"#e5f3ff","#10568b",("До подачи","Pickup")),(184,"#e2f8ee",MINT,("Поездка","Trip"))]:
        rect(x,0,172,88,c,16)
        label(pair,x+86,22,18,153,col)
    add("surge",356,52,"#f0e5ff",14)
    poly([(30,9),(13,29),(24,29),(20,44),(40,21),(29,21)],PURPLE)
    label(("Повышенный спрос","High demand"),48,26,21,218,PURPLE,"l")
    for k,factor in [("15",("×1,5","×1.5")),("20","×2"),("30","×3")]:
        add("factor"+k,82,44)
        label(factor,78,22,29,80,PURPLE,"r")
    add("urgent",356,39,"#fff0c7",12)
    label(("Срочный заказ","Urgent request"),14,20,19,222,"#7c4800","l")
    label(":",294,19,21,12)
    for key,pair,letter in [("A",("Откуда","From"),"A"),("B",("Куда","To"),("Б","B"))]:
        add("pin"+key,26,26,GOLD if key=="A" else INK,13)
        label(letter,13,13,17,22,INK if key=="A" else WHITE)
        add("address"+key,220,28)
        label(pair,1,14,17,210,GRAY,"l")
    for dev,no,yes in [("kb","Del","Enter"),("xbox","X","A"),("ps","□","×"),("phone","","")]:
        for boost in (False,True):
            phone=dev=="phone"
            h=70 if phone else 52
            add("buttons"+dev+str(int(boost)),356,h)
            rect(0,0,143,h,"#eef0f4",16)
            rect(152,0,204,h,PURPLE if boost else GOLD,16)
            white=WHITE if boost else INK
            for x,width,key,pair,c in [(0,143,no,("Пропустить","Skip"),INK),(152,147,yes,("Принять","Accept"),white)]:
                inset=0
                if key:
                    w=42 if dev=="kb" and key=="Enter" else 29
                    rect(x+7,h//2-13,w,26,"#e8d8ff" if boost and yes==key else WHITE,8)
                    if key=="□":
                        d.rectangle(((x+16)*2,h-12,(x+27)*2,h+10),outline=INK,width=3)
                    else:
                        label(key,x+7+w/2,h/2,15,w-3)
                    inset=w+7
                label(pair,x+(width+inset)/2,h/2,20 if phone else 18,width-inset-8,c)
    colors={"blue":"#1868b9","green":MINT,"red":"#bf372c","amber":"#af5a07","purple":PURPLE}
    bg={"blue":"#e6f3ff","green":"#dcf7ee","red":"#ffebe7","amber":"#fff0c7","purple":"#f0e5ff"}
    for key,c in colors.items():
        # Both popup and mini-receipt are white. Keep the rounded edge inside
        # the sampled quad, away from the atlas cut at fractional HUD scales.
        add("icon_"+key,50,50,WHITE)
        rect(2,2,46,46,bg[key],16)
        if key=="green":
            d.line([25,51,43,69,76,32],fill=c,width=6)
        elif key=="purple":
            poly([(10,15),(18,21),(25,12),(32,21),(40,15),(36,33),(14,33)],c)
            rect(15,35,20,2,c)
        elif key=="blue":
            poly([(10,23),(39,10),(27,40),(23,27)],c)
        else:
            d.ellipse((21,21,79,79),outline=c,width=5)
            label("!",25,25,24,16,c)
    for name,height in (("banner",92),("bill",208)):
        add(name,416,height,WHITE,23)
        if height>92:
            rect(18,87,380,1,"#e1e4ea")
    # Keys shared by transient notices, persistent directions and the receipt.
    messages = """
speed|Пассажира пугает скорость|Slow down for your rider|Сбавьте скорость|You are driving too fast
turn|Пассажира укачивает|Your rider feels sick|Поворачивайте плавнее|Take corners gently
damage|Пассажир испугался|Your rider is scared|Будьте осторожнее за рулём|Drive carefully
earlyStop|Пассажир просит выйти|Rider wants to get out|Остановитесь в безопасном месте|Stop in a safe place
orderSearch|Ищем заказ|Looking for a ride|Вы на линии|You’re online
pickup|До зоны посадки|Pickup zone|Осталось|Remaining
drive|До зоны высадки|Drop-off zone|Осталось|Remaining
wait|Подъедьте ближе|Move closer|До пассажира|Rider distance
stop|Остановитесь здесь|Stop here|Вы в зоне посадки|In the pickup zone
endStop|Остановитесь здесь|Stop here|Вы у места высадки|At the destination
searching|Ищем пассажира|Finding the rider|Оставайтесь у места подачи|Stay at the pickup point
checking|Проверяем подход|Checking the path|Ищем путь к двери|Looking for a way to the door
walk|Пассажир идёт|Rider approaching|До машины|Distance
blocked|Пассажир не может подойти|Rider cannot reach you|Подъедьте ближе к тротуару|Pull closer to the curb
full|Освободите место|Free a seat|Нет свободных мест|No passenger seat available
move|Сместите машину|Move the car|Освободите подход к двери|Clear the way to the door
safe|Сместите машину|Move the car|Нужен безопасный выход|Find a safe place to exit
enter|Пассажир садится|Rider getting in|Дождитесь посадки|Wait for the rider
exit|Пассажир выходит|Rider getting out|Дождитесь завершения поездки|Wait for the trip to end
cancelstop|Заказ отменён|Ride cancelled|Остановитесь для выхода пассажира|Stop to let the rider out
driverWait|Вернитесь за руль|Return to the wheel|До отмены|Cancellation in
late|Время вышло|Time is up|Продолжайте без срочного бонуса|Continue without the rush bonus
cancel|Заказ отменён|Ride cancelled
offline|Вы сняты с линии|You’re offline
why_blocked|Пассажир не смог сесть|Rider could not get in
why_lost|Пассажир покинул машину|Rider left the car
why_exit|Не удалось завершить поездку|Could not finish the trip
why_road|Маршрут недоступен|Route unavailable
why_full|Нет свободных мест|No seats available
why_driver|Вы больше не за рулём|You are no longer driving
why_damage|Машине нужен ремонт|Car needs repairs
why_wanted|Вас разыскивает полиция|You are wanted
why_mission|Началась миссия|Mission started
why_unavailable|Заказы недоступны|Rides unavailable
why_money|Проверьте игровой счёт|Check your balance
why_vehicle|Нужна машина с местом|Passenger seat required
why_offline|Заказы недоступны|Rides unavailable
body|Повреждён кузов|Body damaged
dirty|Машина загрязнена|Car is dirty
repaired|Тариф восстановлен|Fare class restored
leveldown|Допуск снижен|Driver tier lowered
plus|Открыт «Комфорт+»|Comfort+ unlocked|50 поездок · рейтинг выше 3,00|50 trips · rating above 3.00
business|Открыт «Бизнес»|Business unlocked|100 поездок · рейтинг выше 3,50|100 trips · rating above 3.50
retry|Премия пока не начислена|Bonus not paid yet|Ошибка записи · Осталось 1 из 20|Save failed · One more trip needed
error|Профиль не сохранён|Profile not saved|Проверьте сохранение игры|Check your save data
uncertain|Выплата не подтверждена|Payment unconfirmed|Проверьте баланс|Check your balance
bank|Зачислено|Credited|На карту BuckMe|To BuckMe
wallet|Получено|Received|Наличными|Cash
partial|Частичная оплата|Partial fare|Досрочная высадка|Early drop-off
bonusWin|Вовремя · Премия за сутки|On time · Daily bonus
bonusLate|Опоздание · Премия за сутки|Late · Daily bonus
won|Успели вовремя · 5 звёзд|On time · 5 stars
missed|Без срочного бонуса|No rush bonus
bonus|Премия за сутки · 20 / 20|Daily bonus · 20 / 20
unrated|Без оценки|No rating
"""
    for key in ("economy","comfort","comfort_plus","business"):
        ru = next(n for n,v in TIERS.items() if v==key)
        en = key.replace("_plus","+").capitalize()
        messages += f"next_{key}|Следующий тариф — «{ru}»|Next fare — {en}\n"
        messages += f"level_{key}|Теперь доступен «{ru}»|Available now — {en}\n"
    for line in messages.strip().splitlines():
        key,*parts=line.split("|")
        for i in range(len(parts)//2):
            small=i or key.startswith(("why_","level_","next_")) or key in ("bonus","unrated","bonusWin","bonusLate","won","missed")
            w=182 if not small and key in ("bank","wallet","partial") else 282
            add(("sub_" if i else "msg_")+key,w,26)
            label(tuple(parts[2*i:2*i+2]),1,13,18 if small else 22,w-3,GRAY if small else INK,"l")
    for key,pair in [("fare",("Поездка","Trip")),("tip",("Чаевые","Tip")),("rating",("Рейтинг","Rating")),
                     ("bonus",("Премия","Bonus"))]:
        add("bill_"+key,105,30)
        label(pair,1,15,18,102,GRAY,"l")

    # Pack by height. Coordinates are shared by both languages.
    sheet = Image.new("RGBA",(2048,2048))
    cells = {}
    shelves=[]
    for key,tile in sorted(tiles.items(),key=lambda item:-item[1].height):
        w,h=tile.width//2,tile.height//2
        shelf=next((r for r in shelves if r[0]+w+2<=2048),None)
        if not shelf:
            y=shelves[-1][1]+shelves[-1][2]+4 if shelves else 2
            assert y+h+2<=2048,(key,y)
            shelf=[2,y,h]
            shelves.append(shelf)
        x,y=shelf[:2]
        cells[key]=(x,y,w,h)
        sheet.paste(tile.resize((w,h),Image.Resampling.LANCZOS),(x,y))
        if key.startswith("icon_"):
            # Cover the last resampling fringe and the neighbouring atlas texel.
            ImageDraw.Draw(sheet).rectangle((x-1,y-1,x+w,y+h),outline=WHITE,width=2)
        shelf[0]+=w+4
    return sheet,cells


def main(check):
    rows, models = fleet()
    previous=None
    for i, lang in enumerate(("ru","en")):
        sheet,cells = render(rows,i)
        assert not previous or cells==previous
        previous=cells
        out=MEDIA/f"atlas_driver_{lang}.png"
        if check:
            for name,(x,y,w,h) in cells.items():
                if name.startswith("icon_"):
                    # Both sides of the UV cut must be solid white on all edges.
                    box=sheet.crop((x-1,y-1,x+w+1,y+h+1))
                    box.paste(WHITE,(2,2,w,h))
                    assert box.getextrema()==((255,255),)*4, name
            with Image.open(out) as old:
                assert old.tobytes()==sheet.tobytes(),out
        else:
            sheet.save(out)
    atlas = "local driverCells: {[string]:{number}} = {\n"+"".join(
        f'    {k}={{{x},{y},{w},{h}}},\n' for k,(x,y,w,h) in cells.items())+"}"
    for name,tag,body in [("vehicle","fleet",models),("ui","driver cells",atlas)]:
        path=ROOT/f"scripts/lib/yandaxi_{name}.luau"
        text=path.read_text(encoding="utf-8")
        a=text.index("\n",text.index("-- Generated "+tag))+1
        b=text.index("-- End "+tag,a)
        result=text[:a]+body+"\n"+text[b:]
        if check:
            assert text==result,path
        else:
            path.write_text(result,encoding="utf-8",newline="\n")
    print("PASS driver fleet and sprites",len(rows),len(cells))


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    main(parser.parse_args().check)
