"""Launch the current M7 study from any checkout. No Flutter or user data."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
MODEL = HERE / "dense.bin"
SOURCES = ("build.py", "export.py", "shirt.py", "requirements.txt")


def engine_path():
    override = os.environ.get("GODOT")
    if override:
        return shutil.which(override) or sys.exit("GODOT must point to the Godot executable")
    for name in ("godot", "godot4"):
        path = shutil.which(name)
        if path:
            return path
    if sys.platform == "win32":
        local = HERE.parents[2] / ".tools/Godot_v4.5.1-stable_win64_console.exe"
        if local.is_file():
            return str(local)
    for base in (Path("/Applications"), HERE.parents[2] / ".tools"):
        path = base / "Godot.app/Contents/MacOS/Godot"
        if path.is_file():
            return str(path)
    sys.exit("Install Godot 4.5.1 Standard and set GODOT to its executable path")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild", action="store_true", help="regenerate dense.bin")
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--bench", action="store_true",
                       help="compare real-time SSAO on/off at 136x180 (three paired runs)")
    actions.add_argument("--check", action="store_true", help="check motion and render a temporary sheet")
    args = parser.parse_args()
    engine = engine_path()
    if args.rebuild or not MODEL.exists() or any(
        (HERE / name).stat().st_mtime_ns > MODEL.stat().st_mtime_ns for name in SOURCES
    ):
        subprocess.run([sys.executable, "build.py", "128"], cwd=HERE, check=True)
    driver = "metal" if sys.platform == "darwin" else "vulkan"
    command = [engine, "--path", str(HERE), "--rendering-method", "mobile",
               "--rendering-driver", driver, "--audio-driver", "Dummy"]
    study = ["-s", "study.gd", "--", "--perspective"]
    if args.bench:
        for trial in range(3):
            modes = ["--no-ao", "--ssao"]
            if trial % 2:
                modes.reverse()
            for mode in modes:
                print(f"Trial {trial + 1} {mode} 136x180", flush=True)
                result = subprocess.run(
                    command + ["--resolution", "136x180"] + study + [mode, "--desktop", "--bench-ao"],
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    text=True, encoding="utf-8", errors="replace", timeout=120)
                print(result.stdout, end="")
                if result.returncode or "ERROR:" in result.stdout or "Frame interval (ms)" not in result.stdout:
                    sys.exit("Godot benchmark failed")
        return 0

    study.append("--ssao")
    if not args.check:
        return subprocess.call(command + ["--resolution", "680x900"] + study)

    with tempfile.TemporaryDirectory() as temp:
        image = Path(temp) / "check.png"
        for size, flags in (("136x180", ["--desktop", "--check"]), ("668x888", ["--sheet", str(image)])):
            result = subprocess.run(command + ["--resolution", size, "--quit-after", "120"]
                                    + study + flags, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, encoding="utf-8", errors="replace", timeout=90)
            print(result.stdout, end="")
            if result.returncode or "ERROR:" in result.stdout:
                sys.exit("Godot check failed")
            if "--check" in flags and "PASS 144 poses" not in result.stdout:
                sys.exit("Motion test did not finish")
        if not image.is_file() or image.stat().st_size < 1024:
            sys.exit("No turnaround image")
        print("PASS perspective + SSAO turnaround")
    return 0


if __name__ == "__main__":
    sys.exit(main())
