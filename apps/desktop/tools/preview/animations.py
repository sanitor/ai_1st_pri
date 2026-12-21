"""Render pose sheets, clips and turntables for run.py --export."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def export_previews(command, study, mode, destination):
    encoder = shutil.which(os.environ.get("IMG2WEBP", "img2webp"))
    if not encoder:
        sys.exit("Install img2webp or set IMG2WEBP to its executable path")
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)

        def capture(size, *flags):
            result = subprocess.run(command + ["--resolution", size, "--quit-after", "650"]
                                    + study + list(flags), capture_output=True, text=True,
                                    encoding="utf-8", errors="replace", timeout=240)
            print(result.stdout, end="")
            if result.returncode or "ERROR:" in result.stdout + result.stderr:
                sys.exit(result.stderr or "Godot capture failed")

        sheet = root / f"{mode}.png"
        pose = f"--{mode}"
        cycle = f"--{mode}-cycle"
        capture("668x888", pose, "--sheet", str(sheet))
        outputs = [sheet]
        if mode == "done":
            oblique = root / "done-oblique.png"
            capture("668x888", pose, "--angle", "-32", "--save", str(oblique))
            outputs.append(oblique)
        clips = (
            (f"{mode}-cycle", "408x540", 288, [cycle]),
            (f"{mode}-side", "408x540", 288, [cycle, "--angle", "90"]),
            (f"{mode}-desktop", "136x180", 144, [pose, "--desktop", "--clear"]),
        )
        if mode == "blue":
            clips = (
                ("blue-reel", "408x540", 576, ["--blue", "--reel"]),
                ("green-reel", "408x540", 576, ["--reel"]),
                ("blue-desktop", "136x180", 576, ["--blue", "--reel", "--desktop", "--clear"]),
                ("blue-turntable", "408x540", 144, ["--blue", "--turntable"]),
            )
        for name, size, count, flags in clips:
            folder = root / name
            folder.mkdir()
            capture(size, *flags, "--frames", str(folder))
            if name.endswith("-reel"):
                for frame in (16, 89, 230, 361, 528):
                    still = root / f"{name[:-5]}-{frame:03d}.png"
                    shutil.copyfile(folder / f"{frame:03d}.png", still)
                    outputs.append(still)
            target = root / (name + ".webp")
            args = [encoder, "-loop", "0", "-lossy", "-q", "91"]
            for i in range(count):
                args.extend(["-d", str(34 if i % 3 == 2 else 33), f"{i:03d}.png"])
            subprocess.run(args + ["-o", str(target)], cwd=folder, check=True)
            outputs.append(target)
        destination.mkdir(parents=True, exist_ok=True)
        for path in outputs:
            shutil.copyfile(path, destination / path.name)
