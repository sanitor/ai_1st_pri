"""Offline desktop checks. Uses simulated seats and never starts the real Orca CLI."""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from run import engine_path

HERE = Path(__file__).resolve().parent


def check(*args):
    print("Running", *args, flush=True)
    subprocess.run(args, cwd=HERE, check=True, timeout=200)


def main():
    if sys.platform not in ("win32","darwin") and not sys.platform.startswith("linux"):
        sys.exit("The desktop classroom requires Windows, macOS or Linux")
    check("node", "--test", "tests/updates.test.cjs", "tests/sources.test.cjs", "tests/actions.test.cjs", "tests/questions.test.cjs", "tests/orca_bridge.test.cjs", "../../experiments/orca_live/test.cjs",
          "../../experiments/orca_actions/test.cjs")
    if sys.platform == "darwin" or sys.platform.startswith("linux"):
        check(engine_path(), "--headless", "-s", "tests/session_processes.gd", "--", shutil.which("node"))
    check(engine_path(), "--headless", "-s", "tests/update_process.gd", "--", shutil.which("node"))
    units = subprocess.run([engine_path(), "--headless", "--quit-after", "12", "-s", "tests/desktop_unit.gd"],
                           cwd=HERE, encoding="utf8", errors="replace", stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=30, check=True)
    print(units.stdout, flush=True)
    if "ERROR:" in units.stdout or "PASS desktop unit:" not in units.stdout:
        sys.exit("Desktop unit tests failed")
    run = (sys.executable, "run.py", "--blue")
    with tempfile.TemporaryDirectory(prefix="m7-classroom-") as temp:
        dest = Path(temp)
        for mode, flags in [
            ("single", ["--compact"]),
            ("grid", ["--grid"]),
            ("projects", ["--projects", "--review-dir", str(dest)]),
        ]:
            check(*run, "--orca-replay", str(dest / f"{mode}.png"), *flags)
        check(*run, "--demo-check", "--review-dir", str(dest))
        for name in ("portrait-0","portrait-1","portrait-2","portrait-3","portrait-class",
                     "portrait-hair","portrait-fit","portrait-skull","portrait-flower","portrait-phones","portrait-mask",
                     *(f"styles-{i}" for i in range(7)),
                     "single", "grid", "projects", "hover-preview", "orca-axis",
                     "orca-slide", "orca-close", "orca-settings", "orca-summary", "orca-summary-long-follow", "orca-summary-table", "orca-summary-follow", "orca-summary-permission", "question", "attention"):
            image = dest / f"{name}.png"
            if not image.is_file() or image.stat().st_size < 1000:
                sys.exit(f"Missing or empty preview: {name}")
    check(*run, "--orca-integration")
    check(*run, "--lod", "auto", "--check")
    print("PASS offline classroom suite", flush=True)


if __name__ == "__main__":
    main()
