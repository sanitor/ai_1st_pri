"""Render the English README animations from sample data on Windows."""
import os
import shutil
import subprocess
import sys

from windows.display_gpu import gpu_args
from run import HERE, engine_path


def main():
    encoder = shutil.which(os.environ.get("IMG2WEBP", "img2webp"))
    if not encoder:
        sys.exit("Install img2webp or point IMG2WEBP to the executable")
    if not all((HERE / "generated/models" / f"lod{n}.bin").exists() for n in (5000, 15000)):
        sys.exit("Run python run.py --blue --demo-check to prepare the models")
    engine = engine_path()
    command = [engine, "--rendering-method", "mobile", "--rendering-driver", "vulkan",
               "--audio-driver", "Dummy", *gpu_args(engine), "--resolution", "136x180",
               "--quit-after", "1500", "-s", "tests/readme.gd", "--", "--perspective",
               "--lod", "auto", "--ssao", "--blue", "--overlay", "--async-hit",
               "--projects", "--classroom-demo"]
    result = subprocess.run(command, cwd=HERE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding="utf8", errors="replace", timeout=240)
    print(result.stdout)
    if result.returncode or "ERROR:" in result.stdout or "PASS README recording" not in result.stdout:
        sys.exit("Godot recording failed")
    destination = HERE.parents[1] / "docs/screenshots"
    for name, count in (("hero", 144), ("editor", 156), ("uniform", 72)):
        folder = HERE / ".godot/readme" / name
        frames = [f"{i:03d}.png" for i in range(count)]
        subprocess.run([encoder, "-min_size", "-lossy", "-q", "86", "-m", "4", "-d", "67",
                        *frames, "-o", destination / f"{name}.webp"], cwd=folder, check=True)


if __name__ == "__main__":
    main()
