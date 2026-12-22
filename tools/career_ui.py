"""Generate the static career screens. Logical space includes the compact bezel."""
from PIL import Image, ImageDraw, ImageFont

INK, MUTED, GRAY = "#171921", "#58647a", "#f1f3f5"
YELLOW, GREEN, BLUE = "#ffda26", "#007854", "#1067ae"


def screens(media, ru, check):
    target = media if ru else media / "en"

    def box(x, y, w, h, color, radius=0):
        draw.rounded_rectangle((x*2, y*2, (x+w)*2-1, (y+h)*2-1), radius*2, color)

    def label(pair, x, y, size=21, color=INK, align="m", limit=350):
        value = pair[0 if ru else 1]
        font = ImageFont.truetype(str(media / "PTSans-Bold.ttf"), size*2)
        assert draw.textlength(value, font) <= limit*2, value
        draw.text((2*x, 2*y), value, color, font, align+"m")

    def poly(points, color):
        draw.polygon([(2*x, 2*y) for x, y in points], color)

    def save(name):
        path = target / (name+".png")
        if check:
            with Image.open(path) as old:
                assert old.size == canvas.size and old.tobytes() == canvas.tobytes(), path
        else:
            canvas.save(path)

    def start(title):
        nonlocal canvas, draw
        canvas = Image.new("RGBA", (820, 1676))
        draw = ImageDraw.Draw(canvas)
        box(0, 0, 410, 838, "#1c2028", 58)
        box(10, 10, 390, 818, "white", 49)
        box(149, 23, 112, 30, INK, 16)
        box(151, 812, 108, 6, INK, 3)
        label(("Yandaxi", "Yandaxi"), 43, 39, 15, INK, "l")
        for i in range(4):
            box(314+i*7, 42-3*i, 4, 5+3*i, INK)
        box(347, 34, 20, 12, INK, 3)
        label(title, 205, 103, 26)
        draw.line([(98, 188), (80, 206), (98, 224)], fill=INK, width=5, joint="curve")
        box(41, 102, 24, 3, INK)
        box(339, 86, 34, 34, YELLOW, 10)
        label(("Y", "Y"), 356, 102, 25)

    def route(top):
        for i, key in enumerate(("A", "Б" if ru else "B")):
            y = top + i*54
            box(30, y, 30, 30, INK if i else YELLOW, 15)
            label((key, key), 45, y+14, 19, "white" if i else INK)

    def landscape():
        # Side view against an evening skyline. No fictional route or GPS data.
        box(30, 139, 350, 128, "#ffe57b", 20)
        box(241, 150, 88, 88, "#fff9db", 44)
        for i, h in enumerate((35, 57, 48, 65, 26, 34, 48, 62, 33, 54, 38, 63, 76, 44, 58)):
            box(34+23*i, 236-h, 19, h, "#f5c75e")
        box(30, 231, 350, 36, "#eab044", 18)
        box(30, 230, 350, 18, "#eab044")
        for x, d in ((55, 1), (349, -1)):
            poly([(x-2, 235), (x+4, 235), (x+d*5, 178)], "#bb7824")
            for side in (-1, 1):
                for i in (0, 1):
                    poly([(x+d*5, 182), (x+side*12, 164+19*i), (x+side*24, 169+18*i),
                          (x+side*29, 180+18*i), (x+side*16, 174+16*i)], "#d9932f")
        box(61, 242, 288, 7, "#b48532", 4)
        poly([(69, 229), (74, 207), (119, 201), (158, 177), (226, 177), (271, 201),
              (322, 207), (341, 219), (344, 237), (71, 237)], "#202938")
        poly([(134, 200), (161, 181), (191, 181), (191, 200)], "#89aaca")
        poly([(198, 200), (198, 181), (225, 181), (259, 200)], "#99bad6")
        poly([(155, 200), (174, 181), (187, 181), (168, 200)], "#bed9ee")
        box(80, 208, 235, 2, "#667587")
        box(73, 211, 16, 6, "#e85e4a", 3)
        box(313, 213, 17, 5, "#fff9db", 2)
        box(136, 231, 132, 2, "#596678")
        for x in (111, 296):
            for r, color in ((20, "#121721"), (12, "#abb8c6"), (8, "#414855")):
                box(x-r, 230-r, r*2, r*2, color, r)

    canvas = draw = None
    start(("Профиль", "Profile"))
    landscape()
    label(("Ваш тариф", "Your tier"), 32, 294, 22, INK, "l")
    label(("Машина", "Vehicle"), 32, 341, 18, MUTED, "l")
    label(("Допуск", "Driver"), 222, 341, 18, MUTED, "l")
    box(30, 407, 350, 99, "#fff4cf", 16)
    for i, title in enumerate([("Рейтинг водителя", "Driver rating"), ("Завершено поездок", "Full trips")]):
        label(title, 32, 530+i*32, 20, INK, "l")
    box(32, 584, 346, 1, "#dce1e6")
    label(("Звук заказа", "Order sound"), 32, 688, 20, INK, "l")
    label(("Сбросить прогресс", "Reset progress"), 205, 759, 22, GREEN)
    profile = canvas

    start(("Профиль", "Profile"))
    box(173, 141, 64, 64, "#ffe4de", 32)
    label(("!", "!"), 205, 170, 45, "#b72719")
    label(("Начать заново?", "Start over?"), 205, 240, 33)
    label(("Для всех персонажей", "For all characters"), 205, 277, 20, MUTED)
    box(30, 307, 350, 218, GRAY, 20)
    for i, pair in enumerate([("Что сбросится", "What will be cleared"), ("Рейтинг", "Rating"),
                              ("Стаж", "Full trips"), ("Допуск", "Driver tier"),
                              ("История и статистика смены", "History and shift totals")]):
        label(pair, 49, 337+40*i, 23 if not i else 20, INK, "l")
    label(("Деньги и настройки сохранятся.", "Money and settings stay intact."), 205, 555, 20)
    label(("Отпустите кнопку для отмены.", "Release to cancel."), 205, 586, 19, MUTED)
    label(("Q / E   ·   D-pad   ·   Выбор", "Q / E   ·   D-pad   ·   Select"), 205, 618, 18, MUTED)
    reset = canvas
    canvas = Image.new("RGBA", (1640, 1676))
    canvas.paste(profile, (0, 0))
    canvas.paste(reset, (820, 0))
    save("e04_profile")

    for searching in (False, True):
        start(("Город", "City"))
        landscape()
        label(("Ищем заказ", "Finding a trip") if searching else ("Вне линии", "Offline"), 205, 303, 28)
        box(30, 336, 350, 1, "#dce1e6")
        label(("За смену", "Shift earnings"), 34, 367, 20, MUTED, "l")
        label(("Ваш тариф", "Your tier"), 34, 415, 20, MUTED, "l")
        box(30, 451, 350, 1, "#dce1e6")
        if not searching:
            box(30, 721, 350, 56, GRAY, 19)
            for x, pair in [(90, ("Доход", "Earnings")), (205, ("Город", "City")), (320, ("Профиль", "Profile"))]:
                if x == 205:
                    box(x-51, 726, 102, 46, YELLOW, 15)
                label(pair, x, 748, 21)
        save("v2_search" if searching else "v2_home")
    start(("Доход", "Earnings"))
    box(30, 145, 350, 156, "#fff4cf", 22)
    label(("За смену", "Shift earnings"), 50, 173, 21, MUTED, "l")
    label(("Оплачено поездок", "Paid trips"), 50, 269, 20, MUTED, "l")
    label(("История", "Trip history"), 33, 339, 26, INK, "l")
    save("v2_income")

    start(("Новый заказ", "New order"))
    route(391)
    box(30, 523, 350, 1, "#dce1e6")
    label(("Маршрут откроется в GPS", "GPS starts after acceptance"), 205, 663, 19, MUTED)
    box(24, 722, 144, 70, GRAY, 18)
    label(("Пропустить", "Skip"), 96, 756, 21)
    save("r_offer")
    for mode, title in (("pickup", ("На подаче", "Pickup")), ("board", ("Посадка", "Boarding")),
                        ("drive", ("В пути", "On trip"))):
        start(title)
        route(486)
        for i, (text, color, bg) in enumerate([(("До подачи" if mode!="drive" else "В пути",
                                                 "Pickup" if mode!="drive" else "Elapsed"), BLUE, "#e6f2ff"),
                                                (("Поездка", "Trip"), GREEN, "#dcf6ec")]):
            box(29+i*180, 214, 172, 92, bg, 18)
            label(text, 115+i*180, 236, 20, color)
        box(31, 455, 348, 1, "#dce1e6")
        box(31, 601, 348, 1, "#dce1e6")
        label(("Маршрут на мини-карте", "Follow the minimap"), 205, 633, 19, MUTED)
        save("r_"+mode)
    start(("Чек поездки", "Trip receipt"))
    box(30, 241, 350, 124, GRAY, 18)
    label(("Чаевые", "Tip"), 46, 303, 20, INK, "l")
    label(("За смену", "Shift earnings"), 46, 342, 20, INK, "l")
    box(46, 322, 318, 1, "#dce1e6")
    label(("Рейтинг после поездки", "New driver rating"), 33, 702, 20, MUTED, "l")
    save("r_bill")

    for device, keys in (("kb", ("Down", "Enter", "Del", "Backspace")),
                         ("xbox", ("D-pad", "A", "X", "B")), ("ps", ("D-pad", "X", "Sq", "O"))):
        canvas = Image.new("RGBA", (1360, 96))
        draw = ImageDraw.Draw(canvas)
        box(0, 0, 680, 48, "#16171d", 14)
        for key, x, width, title in zip(keys, (15, 173, 329, 477), (69, 64, 47, 105),
                                         (("Сброс", "Reset"), ("Звук", "Sound"), ("Сигнал", "Preview"), ("Назад", "Back"))):
            box(x, 9, width, 30, YELLOW, 7)
            if key == "D-pad":
                box(x+33, 15, 3, 15, INK)
                poly([(x+27, 24), (x+42, 24), (x+35, 33)], INK)
            else:
                label((key, key), x+width/2, 23, 18)
            label(title, x+width+7, 23, 19, "white", "l")
        save("v2_"+device+"_profile")
    # Keep the older filenames in upgrade packages without the old fare labels.
    for key, title in (("economy", ("Эконом", "Economy")), ("comfort", ("Комфорт", "Comfort"))):
        canvas = Image.new("RGBA", (644, 98))
        draw = ImageDraw.Draw(canvas)
        box(0, 0, 322, 49, GRAY, 15)
        label(title, 161, 24)
        save("v2_"+key)

    for name, title, tint, bg in [
        ("board", ("Пассажир садится", "Getting in"), BLUE, "#e6f2ff"),
        ("pickup", ("До зоны подачи", "To pickup zone"), BLUE, "#e6f2ff"),
        ("searching", ("Ищем пассажира", "Finding rider"), BLUE, "#e6f2ff"),
        ("drive", ("До зоны высадки", "To drop-off zone"), GREEN, "#dcf6ec"),
        ("exit", ("Пассажир выходит", "Getting out"), GREEN, "#dcf6ec"),
        ("stop", ("Остановитесь", "Stop the car"), INK, "#fff4cf"),
        ("full", ("Освободите место", "Free up a seat"), INK, "#fff4cf"),
        ("move", ("Ближе к тротуару", "Pull closer to the curb"), INK, "#fff4cf"),
    ]:
        canvas = Image.new("RGBA", (708, 120))
        draw = ImageDraw.Draw(canvas)
        box(0, 0, 354, 60, bg, 18)
        box(15, 17, 6, 26, tint, 3)
        label(title, 132 if name in ("pickup", "drive") else 177, 29, 23, tint)
        save("r_zone_"+name)
    canvas = Image.new("RGBA", (1088, 96))
    draw = ImageDraw.Draw(canvas)
    for i, char in enumerate("0123456789$.,кмс~" if ru else "0123456789$.,kms~"):
        label((char, char), i*32+16, 23, 38, "white", limit=32)
    save("digits")

    # Receipt-only formula key. Values come from the frozen quote.
    canvas = Image.new("RGBA", (700, 256))
    draw = ImageDraw.Draw(canvas)
    for i, caption in enumerate([("($28,60 + $18,20 за км) ×", "($28.60 + $18.20 per km) ×"),
                                 ("Фиксированно  $46,80 ×", "Flat fare  $46.80 ×"),
                                 ("Фиксированно  $24", "Flat fare  $24"),
                                 ("Фиксированно  $32", "Flat fare  $32")]):
        box(0, i*32, 350, 31, GRAY, 11)
        label(caption, 140 if i < 2 else 175, i*32+15, 18, MUTED)
    save("r_rates")
