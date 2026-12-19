"""Offline Yandaxi checks. Run from any directory. Never launches or updates VODKA."""
import argparse
from datetime import datetime, timezone
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
GAME = Path.home() / "Downloads/GTA.6.Recomp-InsaneRamZes/Vodka-v0.5.5"
SOUND = "scripts/media/yandaxi/order.wav"


def tool(name):
    explicit = os.environ.get("LUAU_BIN")
    if explicit:
        return str(Path(explicit).resolve() / (name + (".exe" if os.name == "nt" else "")))
    return shutil.which(name) or name


def command(*args):
    run = subprocess.run(args, cwd=ROOT, capture_output=True)
    output = run.stdout.decode("utf-8", "replace").replace("\r\n", "\n")
    if run.returncode:
        print(output, run.stderr.decode("utf-8", "replace"))
        raise ValueError(f"exit {run.returncode}")
    return output


def suite(name):
    output = command(tool("luau"), f"tests/{name}.luau")
    count = sum(line.startswith("PASS") for line in output.splitlines())
    if not count:
        raise ValueError("no PASS markers")
    return f"{count} group" if count == 1 else f"{count} groups"


def manifest():
    return runpy.run_path(str(ROOT / "tools/release.py"))


# Project convention: literal imports only. The VISE entry point uses bare names.
IMPORT = re.compile(r"""\brequire\b\s*\(\s*["']([a-z0-9_]+)["']\s*\)""")


def dependencies(files, root=ROOT):
    visited = set()

    def visit(path, chain):
        if path not in files:
            raise ValueError("missing module: " + " -> ".join([*chain, path]))
        if path in visited:
            return
        visited.add(path)
        source = (root / path).read_text("utf8")
        source = re.sub(r"--[^\n]*", "", source)
        if re.search(r"\brequire\b", IMPORT.sub("", source)):
            raise ValueError(f"{path}: use literal module names")
        for name in IMPORT.findall(source):
            if name not in ("game_ui", "phone_app"):
                visit(f"scripts/lib/{name}.luau", [*chain, path])

    visit("scripts/yandaxi.luau", [])
    return len(visited)


LUAU = ("contracts", "ride", "phone", "native", "scenario_check", "geo_check", "live_check",
        "reputation_check", "urgency_check", "vehicle_check", "shift_check", "city_controls",
        "city_clients", "city_roads", "city_ride", "city_ui")
PYTHON = ("live_check", "geo_check", "geo", "preview_check", "architecture_check", "captions_check")
# Helpers and manual runners are never auto-executed, even if a new file appears.
SUPPORT = {"boot.luau", "controller.luau", "game.luau", "fake_world.luau", "scenario.luau", "passenger_hud.luau", "geo.luau", "live.luau",
           "live.py", "installer.py"}


def validate_sources():
    known = SUPPORT | {n + ".luau" for n in LUAU} | {n + ".py" for n in PYTHON}
    present = {p.name for p in (ROOT / "tests").iterdir() if p.suffix in (".luau", ".py")}
    if present != known:
        raise ValueError(f"unregistered or missing test files: {sorted(present ^ known)}")
    count = dependencies(set(manifest()["FILES"]))
    return f"{count} runtime scripts, {len(known)} test files classified"


def package(path, installed):
    release = manifest()
    expected = set(release["FILES"]) | {release["PLUGIN"], "Install.cmd", "Install.ps1"}
    digest = sha256(path.read_bytes()).hexdigest()
    if path.name != release["NAME"]:
        raise ValueError("archive version differs from tools/release.py")
    if Path(str(path) + ".sha256").read_text("ascii").split() != [digest, path.name]:
        raise ValueError("checksum or filename mismatch")
    with zipfile.ZipFile(path) as archive:
        dependencies(set(archive.namelist()))
        if sorted(archive.namelist()) != sorted(expected) or archive.testzip():
            raise ValueError("unexpected ZIP contents or CRC error")
        for name in release["FILES"]:
            if archive.read(name) != release["normalized"](name):
                raise ValueError(f"source mismatch: {name}")
        print(f"ZIP {len(expected)} entries, SHA-256 {digest}")
        if installed:
            for name in ("vodka.exe", "vise_core.dll", "plugins/vise-luau.asi"):
                if not (GAME / name).is_file():
                    raise ValueError(f"missing runtime: {name}")
            changed = []
            for name in sorted(expected):
                if not name.startswith(("plugins/", "scripts/")):
                    continue
                target = GAME / name
                if not target.is_file():
                    changed.append(name)
                elif target.read_bytes() != archive.read(name):
                    if name == SOUND:
                        print("Custom order.wav preserved")
                    else:
                        changed.append(name)
            if changed:
                raise ValueError("installation differs: " + ", ".join(changed))
    return digest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, help="verify this local build and its .sha256")
    parser.add_argument("--installed", action="store_true", help="compare ZIP with local VODKA")
    parser.add_argument("--dispatch", action="store_true", help="measure offline offer distances")
    parser.add_argument("--record", action="store_true", help="append summary to local-only/checks.jsonl")
    args = parser.parse_args()
    if args.installed and not args.zip:
        parser.error("--installed requires --zip")
    results = {}
    failed = False

    def check(name, run):
        nonlocal failed
        if name in results:
            raise ValueError(f"duplicate check: {name}")
        try:
            detail = run()
            status = "PASS"
        except (OSError, ValueError, zipfile.BadZipFile) as error:
            failed, status, detail = True, "FAIL", str(error)
        results[name] = dict(status=status, detail=detail)
        print(name, status, detail)

    check("sources", validate_sources)
    for name in LUAU:
        check(name, lambda: suite(name))
    for name in PYTHON:
        check(name + ".py", lambda: command(sys.executable, "-B", f"tests/{name}.py").strip())
    for sheet in ("city_ui", "dev_controls"):
        check(sheet + ".sprites", lambda: command(sys.executable, "-B", f"tools/{sheet}.py", "--check").strip())
    check("analyze", lambda: command(tool("luau-analyze"), "scripts", "tests",
                                      "tools/frames.luau", "project/dispatch.luau", "project/experiments").strip())
    if args.dispatch:
        check("dispatch", lambda: command(tool("luau"), "project/dispatch.luau").strip())
    if args.zip:
        check("package+install" if args.installed else "package",
              lambda: package(args.zip.resolve(), args.installed))
    if args.record:
        log = ROOT / "local-only/checks.jsonl"
        log.parent.mkdir(exist_ok=True)
        record = dict(utc=datetime.now(timezone.utc).isoformat(),
                      head=command("git", "rev-parse", "HEAD").strip(),
                      changes=command("git", "status", "--short").splitlines(), checks=results)
        with log.open("a", encoding="utf-8") as file:
            file.write(json.dumps(record, ensure_ascii=False) + "\n")
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
