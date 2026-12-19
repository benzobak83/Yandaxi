"""Launch a disposable, offline VISE session. Keep all test scripts out of the ZIP."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time


ROOT = Path(__file__).resolve().parents[1]
DEFAULT = Path.home() / "Downloads/GTA.6.Recomp-InsaneRamZes/Vodka-v0.5.5"


def stage(source, runtime, allow_mission=False):
    for path in ("vodka.exe", "SDL3.dll", "xinput1_4.dll", "vise_core.dll",
                 "bindings.ini", "plugins/vise-luau.asi"):
        dest = runtime / path
        dest.parent.mkdir(exist_ok=True)
        shutil.copy2(source / path, dest)
    for directory in ("D3D12", "profiles", "shader-replace"):
        shutil.copytree(source / directory, runtime / directory)
    # Never point the test process at the real saves, script storage or other mods.
    shutil.copytree(source / "data", runtime / "data",
                    ignore=shutil.ignore_patterns("*.log", "*.owner", "temp", "*.bak"))
    (runtime / "vise.ini").write_text(
        "[vise]\nenable_luau_watch = true\nenable_overlay = false\n", encoding="ascii")
    lib = runtime / "scripts/lib"
    lib.mkdir(parents=True)
    for name in ("yandaxi_game.luau", "yandaxi_ride.luau"):
        shutil.copy2(ROOT / "scripts/lib" / name, lib)
    shutil.copy2(ROOT / "tests/live.luau", lib / "live_scenario.luau")
    (runtime / "scripts/yandaxi_live.luau").write_text(
        'local start = require("live_scenario")\n'
        f'start(vise,require("yandaxi_game"),require("yandaxi_ride"),{json.dumps(allow_mission)})\n',
        encoding="ascii")


def run(source, timeout, allow_mission):
    game = source.parent / "Game/game_scarlett_master.exe"
    if not game.is_file():
        raise FileNotFoundError(game)
    runtime = Path(tempfile.mkdtemp(prefix="Yandaxi-live-"))
    print(f"Test runtime: {runtime}", flush=True)
    stage(source, runtime, allow_mission)
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("LARP_")}
    # Compiling a cold shader cache can take several minutes. Only test runs share it.
    cache = Path(tempfile.gettempdir()) / "Yandaxi" / "test-cache"
    cache.mkdir(parents=True, exist_ok=True)
    for key, path in dict(DATA_DIR=runtime / "data", CACHE_DIR=cache,
                          GAME_DIR=game.parent, DLSS_PATH=source / "dlss",
                          STREAMLINE_DIR=source / "streamline", MNK_BINDINGS=runtime / "bindings.ini",
                          SHADER_REPLACE=runtime / "shader-replace").items():
        env["LARP_" + key] = str(path)
    env.update(LARP_RESOLUTION="1280x720", LARP_FRAME_RATE="30", LARP_HDR="off",
               LARP_FRAME_GENERATION="off", LARP_LAZY_PIPELINES="1")
    with (runtime / "runtime.log").open("wb") as log:
        process = subprocess.Popen([runtime / "vodka.exe", "run", game, "--execute",
                                    "--console", "series-x"], cwd=runtime, env=env,
                                   stdout=log, stderr=subprocess.STDOUT)
    print(f"PID {process.pid}. Select Player at the title screen. Close the test game normally when finished.", flush=True)
    report = runtime / "scripts/.data/yandaxi_live.json"
    deadline = time.monotonic() + timeout
    last = None
    while time.monotonic() < deadline:
        if report.is_file():
            state = json.loads(report.read_bytes()).get("result")
            if state != last:
                print(state, flush=True)
                last = state
                if state["status"] in ("PASS", "FAIL"):
                    return 0 if state["status"] == "PASS" else 1
        if process.poll() is not None:
            print(f"Game exited ({process.returncode}) before verdict. See runtime.log and vise.log.")
            return 2
        time.sleep(1)
    print("No verdict before timeout. Game left running.")
    return 2


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT)
    parser.add_argument("--timeout", type=int, default=1200)
    parser.add_argument("--allow-mission", action="store_true",
                        help="Exercise ride modules even if the copied save opens in a mission")
    args = parser.parse_args()
    raise SystemExit(run(args.source.resolve(), args.timeout, args.allow_mission))
