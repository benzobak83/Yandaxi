"""Build the two UX-01 sprite sheets with the bundled font. Run with --check for QA."""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
MEDIA = SCRIPTS / "media/yandaxi"
SIZE = 1024  # Logical pixels at 2x, same texture size as the VISE atlases.
INK, MUTED, GRAY = "#1c1c1e", "#55555d", "#f3f3f5"
BLUE, GREEN, VIOLET, RUST = "#175d9f", "#006544", "#702598", "#a53715"


def build(ru):
    sheet = Image.new("RGBA", (SIZE*2, SIZE*2))
    cells = {}
    x = y = 2
    next_y = 2

    def tile(name, w, h):
        nonlocal x, y, next_y, draw, width, height
        if x+w+2 > SIZE:
            x, y = 2, next_y
        assert y+h+2 <= SIZE and name not in cells, name
        width, height = w, h
        cells[name] = (x, y, w, h)
        next_y = max(next_y, y+h+4)
        x += w+4
        draw = ImageDraw.Draw(sheet)

    def box(l, t, w, h, color, radius=0):
        assert 0 <= l < l+w <= width and 0 <= t < t+h <= height
        ox, oy, _, _ = cells[next(reversed(cells))]
        draw.rounded_rectangle(((ox+l)*2, (oy+t)*2, (ox+l+w)*2-1, (oy+t+h)*2-1),
                               radius*2, fill=color)

    def text(pair, cx, cy, size, limit, color=INK):
        value = pair[0 if ru else 1]
        font = ImageFont.truetype(str(MEDIA/"PTSans-Bold.ttf"), size*2)
        name = next(reversed(cells))
        ox, oy, _, _ = cells[name]
        pos = (cx*2, cy*2)
        left, top, right, bottom = draw.textbbox(pos, value, font=font, anchor="mm")
        assert right-left <= 2*limit and 0 < left < right < width*2 and 0 < top < bottom < height*2, (name, value, right-left)
        draw.text(((ox+cx)*2, (oy+cy)*2), value, font=font, fill=color, anchor="mm")

    draw = width = height = None
    tile("summary", 392, 212)
    box(0, 0, 392, 212, "white", 25)
    box(0, 45, 392, 167, "white")
    for i, (title, color, bg) in enumerate([
            (("До подачи", "Pickup"), BLUE, "#eaf4ff"),
            (("Поездка", "Trip"), GREEN, "#e4f6ed")]):
        box(18+182*i, 62, 174, 85, bg, 16)
        text(title, 105+182*i, 82, 21, 166, color)
    box(18, 210, 356, 1, "#e8e8ea")

    tile("bill", 350, 154)
    box(0, 0, 350, 154, GRAY, 20)
    for i, title in enumerate([("За поездку", "Fare"), ("Чаевые", "Tip"), ("Доход за смену", "Shift earnings")]):
        text(title, 88, 25+51*i, 21, 160)
        if i:
            box(16, 51*i, 318, 1, "#dedee3")

    tile("passenger", 354, 115)
    box(0, 0, 354, 115, "white", 20)
    box(14, 57, 326, 1, "#e8e8ea")
    for key, title, tint in [("timer", ("Срочная поездка", "Rush trip"), "#252528"),
                             ("timeout", ("Время вышло", "Time is up"), RUST)]:
        tile(key, 300, 58)
        box(0, 0, 300, 58, tint, 18)
        text(title, 100, 28, 22, 176, "white")
        for top in (21, 33):
            box(239, top, 4, 4, "white", 2)

    for option in ("economy", "comfort", "locked"):
        tile(option, 322, 49)
        for i, title in enumerate([("Эконом", "Economy"), ("Комфорт", "Comfort")]):
            active = (option == "comfort") == bool(i)
            box(i*164, 0, 158, 49, "#ffdc2c" if active else "white", 15)
            text(title, 79+i*164, 24, 21, 140, "#88888d" if option == "locked" and i else INK)
    tile("lockNote", 322, 65)
    box(0, 0, 322, 65, GRAY)
    text(("Для этой машины доступен", "This car is only eligible"), 161, 17, 20, 316, MUTED)
    text(("только Эконом", "for Economy"), 161, 42, 20, 316, MUTED)

    tile("factors", 350, 44)
    box(0, 0, 350, 44, "#f2e5ff", 14)
    text(("Спрос ×", "Demand ×"), 60, 21, 20, 104, VIOLET)
    box(174, 9, 1, 26, "#d5b9ef")
    text(("Рейтинг ×", "Rating ×"), 231, 21, 20, 101, VIOLET)
    tile("fare", 392, 78)
    box(0, 0, 392, 78, "white")
    text(("Гарантия", "Guaranteed"), 186, 38, 21, 132, MUTED)
    tile("demand", 74, 54)
    box(0, 0, 74, 54, "white")
    box(3, 5, 68, 44, "#f2e5ff", 14)
    text(("×", "×"), 16, 26, 22, 18, VIOLET)
    tile("rush", 154, 38)
    box(0, 0, 154, 38, "#ffebdc", 14)
    text(("Срочно", "Rush"), 43, 18, 20, 75, RUST)
    for top in (13, 21):
        box(114, top, 3, 3, INK, 1)

    for key, title, color, bg in [
            ("eco", ("Эконом", "Economy"), INK, GRAY),
            ("plus", ("Комфорт", "Comfort"), INK, GRAY),
            ("regular", ("Постоянный", "Regular"), GREEN, "#e4f6ed")]:
        tile(key, 116, 34)
        box(0, 0, 116, 34, bg, 15)
        text(title, 58, 16, 18 if key == "regular" else 20, 106, color)
    tile("trip", 98, 36)
    text(("Поездка", "Trip"), 49, 17, 20, 92, GREEN)
    tile("missing", 42, 36)
    text(("—", "—"), 21, 17, 24, 40, MUTED)
    for key, title, color in [
            ("onTime", ("Срочный заказ · успели", "Rush trip · on time"), GREEN),
            ("late", ("Срочный заказ · опоздали", "Rush trip · late"), RUST)]:
        tile(key, 304, 36)
        text(title, 152, 17, 21, 300, color)
    for i, name in enumerate("Alex Sam Mia Leo Eva Tom Ben Zoe Max Anna Nick Kate".split(), 1):
        tile(f"name{i}", 84, 36)
        text((name, name), 42, 17, 25, 82)

    for key, line in {
        "great": ("Отличная поездка, спасибо!", "Great ride, thank you!"),
        "regular": ("Снова с вами. Как всегда, супер!", "Great to ride with you again!"),
        "damage": ("Удар меня напугал.", "That crash scared me."),
        "speed": ("Для меня слишком быстро.", "Too fast for me."),
        "turn": ("На поворотах укачало.", "Those turns made me dizzy."),
        "damage_speed": ("Гнали и ещё врезались!", "Speeding and a crash!"),
        "damage_turn": ("Резкие повороты и удар!", "Sharp turns and a crash!"),
    }.items():
        tile("review_"+key, 350, 44)
        box(0, 0, 350, 44, GRAY, 14)
        text(line, 175, 21, 21, 336)
    tile("history", 352, 96)
    box(0, 0, 352, 96, GRAY, 20)
    tile("rushOnly", 154, 38)
    box(0, 0, 154, 38, "#ffebdc", 14)
    text(("Срочно", "Rush"), 77, 18, 20, 140, RUST)
    tile("won", 154, 38)
    box(0, 0, 154, 38, "#e4f6ed", 14)
    text(("Успели", "On time"), 77, 18, 20, 140, GREEN)
    tile("ecoOnly", 128, 34)
    box(0, 0, 128, 34, GRAY, 15)
    text(("Только Эконом", "Economy only"), 64, 16, 17, 120)
    tile("declineRush", 350, 48)
    box(0, 0, 350, 48, "#252528", 16)
    for left in (18, 75):
        box(left, 9, 36, 30, "#ffdc2c", 7)
    text(("Q", "Q"), 36, 22, 21, 30)
    text(("/", "/"), 64, 23, 21, 18, "white")
    # PT Sans Bold has no left arrow glyph.
    ox, oy, _, _ = cells["declineRush"]
    for points in [[(85, 24), (102, 24)], [(92, 17), (85, 24), (92, 31)]]:
        draw.line([((ox+px)*2, (oy+py)*2) for px, py in points], fill=INK, width=5, joint="curve")
    text(("Снять срочность", "Decline rush only"), 227, 23, 23, 216, "white")
    tile("review_rush", 350, 44)
    box(0, 0, 350, 44, GRAY, 14)
    text(("Успели вовремя, спасибо!", "Right on time, thank you!"), 175, 21, 21, 336)
    return sheet, cells


def main(check):
    layout = None
    for lang in ("ru", "en"):
        sheet, cells = build(lang == "ru")
        assert layout is None or layout == cells
        layout = cells
        path = MEDIA/f"atlas_city_{lang}.png"
        if check:
            with Image.open(path) as image:
                assert image.size == sheet.size and image.tobytes() == sheet.tobytes(), path
        else:
            sheet.save(path)
        print(lang, len(cells), "city sprites")
    ui = SCRIPTS/"lib/yandaxi_ui.luau"
    source = ui.read_text("utf-8")
    start = source.index("local cityCells:")
    end = source.index("\n}", start)
    rows = "".join(f"\n    {key}={{{x},{y},{w},{h}}}," for key, (x, y, w, h) in layout.items())
    updated = source[:source.index("\n", start)] + rows + source[end:]
    if check:
        assert source == updated, "stale city coordinates"
    else:
        ui.write_text(updated, "utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    main(parser.parse_args().check)
