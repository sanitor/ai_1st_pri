"""Render matching real-size LOD clips and stills with the study camera."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from run import HERE, engine_path

OUT = HERE / "generated/previews/lod"
LEVELS = ("dense", "50000", "15000", "5000")


def capture(pair):
    model, height = pair
    name = f"{model}-{height}"
    encoder = shutil.which(os.getenv("IMG2WEBP", "img2webp"))
    if not encoder:
        sys.exit("Set IMG2WEBP to the img2webp executable")
    with tempfile.TemporaryDirectory() as work:
        command = [engine_path(), "--path", str(HERE), "--rendering-method", "mobile",
                   "--rendering-driver", "metal" if sys.platform == "darwin" else "vulkan",
                   "--audio-driver", "Dummy", "--resolution", "408x540", "--quit-after", "400",
                   "-s", "study.gd", "--", "--perspective", "--ssao", "--blue",
                   "--height", str(height), "--cycle", "--frames", work]
        if model != "dense":
            command += ["--lod", model]
        result = subprocess.run(command, capture_output=True, text=True, encoding="utf8",
                                errors="replace", timeout=300)
        if result.returncode or "ERROR:" in result.stdout + result.stderr:
            raise RuntimeError(result.stdout + result.stderr)
        opts = [encoder, "-loop", "0", "-lossy", "-q", "94"]
        for i in range(288):
            opts.extend(["-d", str(34 if i%3 == 2 else 33), f"{i:03d}.png"])
        subprocess.run(opts + ["-o", str(OUT / (name + ".webp"))], cwd=work, check=True)
        for pose, frame in (("write", 16), ("wait", 108)):
            shutil.copyfile(Path(work)/f"{frame:03d}.png", OUT/f"{name}-{pose}.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(capture, [(m,h) for h in (180,320,120) for m in LEVELS]))
