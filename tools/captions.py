"""Regenerate Russian passenger captions with Pillow from the bundled PT Sans."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

media = Path(__file__).resolve().parents[1] / "scripts/media/yandaxi"
font = ImageFont.truetype(str(media / "PTSans-Bold.ttf"), 44)
lines = {
    "hello": "Здравствуйте!",
    "bye": "Спасибо, хорошего дня!",
    "curt": "Ну, спасибо... До свидания.",
    "speed": "Можно помедленнее? Я не спешу.",
    "turn": "Полегче на поворотах, меня укачивает!",
    "damage": "Эй! Осторожнее!",
    "coffee": "У меня кофе без крышки. Держу двумя руками!",
    "music": "Если я начну подпевать, просто сделайте погромче.",
    "tipsy": "Ох… Кажется, последний бокал был лишним.",
    "tipsy2": "Да я в норме! Вас же всего двое.",
    "tipsy3": "Ой, а можно фары чуть потише?",
}
for key, line in lines.items():
    image = Image.new("RGBA", (1440, 88))
    draw = ImageDraw.Draw(image)
    text = "Пассажир  " + line
    left, top, right, bottom = draw.textbbox((720, 44), text, font=font, anchor="mm")
    if left < 30 or right > 1410 or top < 2 or bottom > 86:
        raise ValueError(f"Caption does not fit: {key}")
    draw.rounded_rectangle((left-28, 2, right+28, 85), 16, fill=(8, 8, 10, 217))
    draw.text((720, 44), text, font=font, anchor="mm", fill="white")
    image.save(media / f"caption_{key}.png")
