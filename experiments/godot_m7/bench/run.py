"""Run only the two disposable test processes. No system-wide sampling."""
import math
import os
import statistics
import subprocess
import sys
import time
from threading import Timer
from pathlib import Path

work = Path(sys.argv[1])
godot = sys.argv[2]
app = "ai_1st_school_overlay"
flutter = work / f"flutter/build/macos/Build/Products/Release/{app}.app/Contents/MacOS/{app}"
commands = {
    "Flutter": [flutter],
    "Godot": [godot, "--path", work / "probe", "--resolution", "1200x720",
              "--audio-driver", "Dummy", "--quit-after", "360", "-s", "bench.gd"],
}


def sample(pid):
    values = subprocess.check_output([work / "sample", str(pid)], text=True)
    return time.monotonic(), *map(int, values.split())


def measure(engine, count, mode):
    env = dict(os.environ, M7_COUNT=str(count), M7_MODE=mode)
    with subprocess.Popen(commands[engine], env=env, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT) as proc:
        watchdog = Timer(25, proc.kill)
        watchdog.start()
        log = []
        samples = []
        frames = None
        try:
            for line in proc.stdout:
                log.append(line)
                if line.startswith("READY "):
                    if line.strip() != "READY 1200 720":
                        raise ValueError("Expected 1200 x 720 backing pixels. " + line)
                    samples.append(sample(proc.pid))
                    for _ in range(5):
                        time.sleep(1)
                        samples.append(sample(proc.pid))
                elif line.startswith("END"):
                    samples.append(sample(proc.pid))
                elif line.startswith("FRAMES "):
                    frames = [int(v) for v in line[7:].strip().split(",") if v]
        finally:
            watchdog.cancel()
            if proc.poll() is None and frames is None:
                proc.terminate()
            proc.wait(timeout=5)
    if proc.returncode or len(samples) != 7 or frames is None or "ERROR:" in "".join(log):
        raise RuntimeError("".join(log))
    elapsed, cpu, _, irq, idle, gpu = [b-a for a,b in zip(samples[0], samples[-1])]
    if not 5.9 < elapsed < 6.2 or (mode in ("step", "write") and len(frames) < 20):
        raise ValueError((elapsed, len(frames)))
    rss = statistics.mean(row[2] for row in samples) / 2**20
    intervals = sorted((b-a)/1000 for a,b in zip(frames, frames[1:]))
    p95 = round(intervals[math.ceil(len(intervals)*0.95)-1], 1) if intervals else "-"
    print(engine, count, mode, f"{cpu/1e7/elapsed:.2f}", f"{rss:.1f}",
          f"{irq/elapsed:.1f}", f"{idle/elapsed:.1f}", f"{len(frames)/elapsed:.2f}",
          p95, gpu if gpu > 0 else "NA", flush=True)


print("engine count mode cpu% rssMiB irq/s pkgIdle/s fps p95ms gpuDelta", flush=True)
if os.getenv("M7_METAL") == "1":
    commands["Godot"][1:1] = ["--rendering-method", "mobile", "--rendering-driver", "metal"]
    for mode in ("still", "step", "freeze", "write"):
        measure("Godot", 10, mode)
    sys.exit(0)

for count in (1, 10):
    for mode in ("still", "step", "write"):
        for engine in commands:
            if engine == "Flutter" and mode == "step":
                continue
            measure(engine, count, mode)

measure("Godot", 10, "sleep")
