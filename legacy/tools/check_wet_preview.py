"""Run wet/dense-traffic previews and verify bounded, clean shutdown on Windows."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
CASES = {"rain-day": ("1", "0"), "rain-night": ("3", "0"),
         "tunnel-day": ("1", "2140"), "tunnel-night": ("3", "2140")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--case", action="append", choices=CASES)
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument("--all-biomes", action="store_true", help="Dry dense traffic, all five biomes, day and night")
    parser.add_argument("--biome", type=int, action="append", choices=range(5), help="Restrict --all-biomes to selected biome indices")
    parser.add_argument("--period", action="append", choices=["day", "night"], help="Restrict --all-biomes to selected times")
    parser.add_argument("--verbose", action="store_true", help="Include Godot resource diagnostics")
    parser.add_argument("--quality", choices=["Niedrig", "Mittel", "Hoch"], default="Hoch")
    parser.add_argument("--profile", action="store_true", help="Measure frame times after warmup")
    parser.add_argument("--stop-game-time", action="store_true", help="Pause and set time_scale=0 during teardown")
    args = parser.parse_args()
    candidates = sorted((ROOT.parent / "godot").glob("*console.exe"))
    godot = args.godot or shutil.which("godot") or (candidates[0] if candidates else None)
    if not godot:
        parser.error("Supply --godot with the Godot console executable")
    output = ROOT / "build"
    output.mkdir(exist_ok=True)
    startup = None
    if os.name == "nt":
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    scenarios = [(case, *CASES[case], "4", "1") for case in args.case or CASES]
    if args.all_biomes:
        scenarios = [(f"{name}-{period}", tod, "0", str(biome), "0")
                     for biome, name in enumerate(["forest", "desert", "snow", "city", "alpine"])
                     if args.biome is None or biome in args.biome
                     for period, tod in [("day", "1"), ("night", "3")]
                     if args.period is None or period in args.period]
    for iteration in range(1, args.repeat + 1):
        for case, tod, distance, biome, wet in scenarios:
            suffix = "-stopped" if args.stop_game_time else ""
            biome_suffix = f"-b{biome}" if args.all_biomes else ""
            quality_suffix = f"-{args.quality}" if args.quality != "Hoch" else ""
            label = f"{case}{biome_suffix}{quality_suffix}{suffix}-{iteration}"
            log = output / f"preview-shutdown-{label}.log"
            env = dict(os.environ, ATM_LABEL=label, ATM_TOD=tod, ATM_WET=wet, ATM_BIOME=biome,
                       COCKPIT_PORTRAIT="1", COCKPIT_DISTANCE=distance,
                       PREVIEW_STOP_GAME_TIME="1" if args.stop_game_time else "0")
            env.update(ATM_QUALITY=args.quality, PREVIEW_PROFILE="1" if args.profile else "0")
            started = time.monotonic()
            with log.open("w", encoding="utf-8") as stream:
                process = subprocess.Popen([str(godot), *(["--verbose"] if args.verbose else []), "--audio-driver", "Dummy", "--path", str(ROOT), "res://tools/wet_traffic_preview.tscn"],
                                           cwd=ROOT, env=env, stdout=stream, stderr=stream, startupinfo=startup)
                try:
                    code = process.wait(timeout=90)
                except subprocess.TimeoutExpired:
                    # Terminate only this explicitly launched process and its children.
                    if os.name == "nt":
                        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True)
                    else:
                        process.kill()
                    process.wait()
                    raise RuntimeError(f"Preview timeout: {log}")
            text = log.read_text(encoding="utf-8", errors="replace")
            if code or "scene_freed=true" not in text or any(word in text for word in ("ERROR:", "WARNING:")):
                raise RuntimeError(f"Unclean preview exit ({code}): {log}")
            print(f"PASS {label}: exit=0, scene_freed=true, {time.monotonic() - started:.1f}s", flush=True)


if __name__ == "__main__":
    main()
