"""GEO-01. Stage a synthetic fixture by default. Only --run starts a disposable game."""
import argparse
import json
from pathlib import Path
import shutil
import tempfile
from unittest.mock import patch

import live


HERE = Path(__file__).resolve().parent
PLACES = HERE.parent / "scripts/lib/yandaxi_places.luau"
ENTRY = ('local geo = require("geo")\n'
         'geo.start(vise,require("yandaxi_game"),require("yandaxi_places"),"VISE",%s)\n')
stage_live = live.stage


def stage(source, runtime, allow_mission=False):
    if any(runtime.iterdir()):
        raise ValueError("GEO requires a new empty runtime")
    stage_live(source, runtime, False)
    scripts = runtime / "scripts"
    entry = scripts / "yandaxi_live.luau"
    if list(scripts.glob("*.luau")) != [entry] or entry.resolve() != entry:
        raise ValueError("unexpected live entry point")
    # Keep the runner's storage stem. This replaces only the generated entry
    # inside mkdtemp before launch. The boarding and Ride modules stay inert.
    shutil.copy2(HERE / "geo.luau", scripts / "lib")
    shutil.copy2(PLACES, scripts / "lib")
    entry.write_text(ENTRY % json.dumps(allow_mission is True), encoding="ascii")


def check_stage():
    with tempfile.TemporaryDirectory(prefix="geo-fixture-") as tmp:
        source, runtime = Path(tmp).resolve() / "source", Path(tmp).resolve() / "runtime"
        runtime.mkdir()
        for folder in ("plugins", "D3D12", "profiles", "shader-replace", "data", "scripts"):
            (source / folder).mkdir(parents=True)
        for name in ("vodka.exe", "SDL3.dll", "xinput1_4.dll", "vise_core.dll", "bindings.ini",
                     "plugins/vise-luau.asi", "data/profile", "scripts/foreign.luau"):
            (source / name).write_bytes(b"fixture")
        stage(source, runtime)
        scripts = runtime / "scripts"
        assert (scripts / "yandaxi_live.luau").read_text("ascii") == ENTRY % "false"
        second = Path(tmp).resolve() / "opt-in"
        second.mkdir()
        stage(source, second, True)
        assert (second / "scripts/yandaxi_live.luau").read_text("ascii") == ENTRY % "true"
        assert not (scripts / "foreign.luau").exists()
        assert not (runtime / "data/profile").samefile(source / "data/profile")
        for original in (HERE / "geo.luau", PLACES, PLACES.with_name("yandaxi_game.luau")):
            assert (scripts / "lib" / original.name).read_bytes() == original.read_bytes()
        print("PASS GEO fixture staging without game launch")


def show_report(path):
    result = json.loads(path.read_bytes())["result"]
    print(f"GEO-01 {result['source']} {result['status']} mission={result.get('mission')} "
          f"allowMission={result.get('allowMission')} {result.get('message', '')}")
    print("| Case | Leg | Attempt | State | Direct | Direction | Max gap | ETA raw | Sum12 | Sum48 |")
    print("|---|---|---:|---|---:|---|---:|---:|---:|---:|")
    for row in result["rows"]:
        for key in ("pickup", "trip"):
            leg = row[key]
            for index, probe in enumerate(leg["attempts"] or [{}], 1):
                state = probe.get("status", leg.get("metric", {}).get("source", "-"))
                cells = [row["name"], key, index if probe else "-", state, leg["direct"]]
                cells.extend(probe.get(k, "-") for k in ("orientation", "maxGap", "etaRaw", "sum12", "sum48"))
                print("| " + " | ".join(f"{v:.2f}" if isinstance(v, float) else str(v) for v in cells) + " |")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--run", type=Path, metavar="SOURCE", help="explicit VODKA source directory")
    action.add_argument("--report", type=Path, help="print a GEO report from the disposable copy")
    parser.add_argument("--allow-mission", action="store_true", help="permit passive GEO probes during a mission")
    parser.add_argument("--timeout", type=int, default=1200)
    args = parser.parse_args()
    if args.report:
        show_report(args.report)
    elif args.run is None:
        check_stage()
    else:
        # live.run owns the disposable profile, launch environment and timeout.
        with patch.object(live, "stage", stage):
            raise SystemExit(live.run(args.run.resolve(strict=True), args.timeout, args.allow_mission))
