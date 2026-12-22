"""Check the packed passenger notifications offline with Pillow."""
from pathlib import Path
import re

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "scripts/media/yandaxi"
ATLAS = (ROOT / "scripts/lib/yandaxi_atlas.luau").read_text("utf-8")
REACTIONS = {"stop", "damage", "speed", "turn"}


def check_language(lang):
    section = ATLAS.split(f"    {lang} = {{", 1)[1].split("\n    }", 1)[0]
    cells = re.findall(r'\["([^"]+)"\]=\{([\d,]+)\}', section)
    images = {}
    seen = set()
    for page in (1, 2):
        boxes = []
        with Image.open(MEDIA / f"atlas_{lang}{page}.png") as atlas:
            assert atlas.size == (2048, 2048)
            for name, coordinates in cells:
                index, x, y, w, h = map(int, coordinates.split(","))
                if index != page:
                    continue
                assert name not in seen and x + w <= 2048 and y + h <= 2048 and w and h, name
                seen.add(name)
                for left, top, right, bottom in boxes:
                    assert x >= right or y >= bottom or x+w <= left or y+h <= top, name
                boxes.append((x, y, x + w, y + h))
                if not name.startswith("reaction_"):
                    continue
                key = name.removeprefix("reaction_").removesuffix(".png")
                assert (w, h) == (640, 93), name
                tile = atlas.crop(boxes[-1]).convert("RGBA")
                # Expect visible white lettering, with room on all four sides.
                pixels = tile.get_flattened_data() if hasattr(tile, "get_flattened_data") else tile.getdata()
                ink = [(i % w, i // w) for i, rgba in enumerate(pixels) if min(rgba) > 200]
                assert len(ink) > 150, (lang, name)
                assert all(0 < x < w-1 and 0 < y < h-1 for x, y in ink), (lang, name)
                images[key] = tile.tobytes()
    assert len(seen) == len(cells)
    assert images.keys() == REACTIONS and len(set(images.values())) == len(REACTIONS)
    print("PASS", lang, len(seen), "atlas regions and", len(images), "distinct notifications")
    return images


if __name__ == "__main__":
    ru, en = check_language("ru"), check_language("en")
    for key in REACTIONS:
        assert ru[key] != en[key], key
        for folder in (MEDIA, MEDIA / "en"):
            with Image.open(folder / f"reaction_{key}.png") as source:
                assert source.size == (800, 116)
                source.verify()
