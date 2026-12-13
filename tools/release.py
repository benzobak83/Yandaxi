"""Build the install ZIP from an explicit list. Run from any working directory."""
import hashlib
from pathlib import Path
import zipfile

ROOT = Path(__file__).resolve().parents[1]
NAME = "Yandaxi-0.4.4-beta.1.zip"
FILES = ["INSTALL.txt", "LICENSE", "THIRD_PARTY_NOTICES.md", "scripts/yandaxi.luau"]
FILES += [f"scripts/lib/yandaxi_{module}.luau" for module in ("game", "phone", "places", "ride", "ui")]
MEDIA = "scripts/media/yandaxi/"
FILES += [MEDIA + f for f in ("order.wav", "Ober-LICENSE.txt", "VISE-LICENSE.txt", "OFL.txt")]
IMAGES = {
    "": "accept digits icon online",
    "e04_": "new profile rating star unrated",
    "r_": "ab bill board damage damage_speed damage_turn drive offer pickup places row speed turn",
    "r_zone_": "board drive exit move pickup stop",
    "state_": ("bank blocked cancel checking damage driver expired full lost mission money "
               "offline road skipped unknown vehicle wallet wanted"),
    "v2_": ("board cancelled comfort confirm eco economy empty exit home income move off "
            "on search waiting"),
}
for pad in ("kb", "ps", "xbox"):
    IMAGES[pad + "_"] = "offer receipt trip"
    IMAGES["v2_" + pad + "_"] = "again back confirm home income profile search trip"
FILES += [MEDIA + prefix + image + ".png"
          for prefix, names in IMAGES.items() for image in names.split()]

def normalized(name):
    data = (ROOT / name).read_bytes()
    if name.endswith((".luau", ".md")) or name == "LICENSE":
        data = data.replace(b"\r\n", b"\n")
    if name == "INSTALL.txt":
        data = data.decode("utf-8-sig").replace("\r\n", "\n").replace("\n", "\r\n").encode("utf-8-sig")
    if not data:
        raise ValueError(f"Empty input: {name}")
    return data

def build():
    if hashlib.sha256(normalized(MEDIA + "order.wav")).hexdigest() != (
        "af7f21a7ff4ffe587ebdfde6f1b82186bb333a9408ceb64d864d7821e34590b3"
    ):
        raise ValueError("Unexpected sound. Run python tools/chime.py to restore the public chime.")
    target = ROOT / "dist" / NAME
    target.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(target, "w") as archive:
        for name in sorted(FILES):
            entry = zipfile.ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, normalized(name), compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(target) as archive:
        if archive.testzip() or sorted(archive.namelist()) != sorted(set(FILES)):
            raise ValueError("ZIP verification failed")
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    target.with_suffix(".zip.sha256").write_bytes(f"{digest}  {NAME}\n".encode("ascii"))
    print(f"{target.name}: {len(FILES)} files, SHA-256 {digest}")

if __name__ == "__main__":
    build()
