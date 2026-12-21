"""Run this single-process Windows/Vulkan or macOS/Metal study without other captures."""
import json
import platform
import re
from statistics import median
import subprocess
import sys

from run import HERE, engine_path

def save_results(rows):
    out = HERE/"generated/previews/lod"
    (out/"bench.json").write_text(json.dumps(
        dict(system=platform.platform(), warmup=48, frames=144, samples=rows), indent=2)+"\n")
    # Offline file:// previews cannot fetch local JSON in most browsers.
    summary = []
    for count in (1,10,20):
        cells = [str(count)]
        for level in ("dense","50000","15000","5000"):
            matches = [s for s in rows if s["students"] == count and s["model"] == level]
            cells.append(" / ".join(f"{median(s[k] for s in matches):.3f}"
                                    for k in ("median_ms","p95_ms")))
        summary.append("<tr><td>"+"</td><td>".join(cells)+"</td></tr>")
    (out/"results.js").write_text("document.getElementById('results').innerHTML = "
                                  +json.dumps("".join(summary))+";\n")

def sample(model, count):
    size = {1:"136x180", 10:"680x360", 20:"680x720"}[count]
    cmd = [engine_path(), "--path", str(HERE), "--rendering-method", "mobile",
           "--rendering-driver", "metal" if sys.platform == "darwin" else "vulkan",
           "--audio-driver", "Dummy", "--resolution", size, "--quit-after", "220",
           "-s", "study.gd", "--", "--perspective", "--ssao", "--blue", "--class-size", str(count)]
    if model != "dense":
        cmd += ["--lod",model]
    if count == 20 and model == "15000":
        cmd += ["--save",str(HERE/"generated/previews/lod/class.png")]
    proc = subprocess.run(cmd, encoding="utf8", errors="replace", stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=180)
    m = re.search(r"median_ms=([\d.]+) p95_ms=([\d.]+) primitives=([\d.]+)", proc.stdout)
    if proc.returncode or not m or "ERROR:" in proc.stdout:
        sys.exit(proc.stdout)
    median,p95,primitives = map(float,m.groups())
    print(model, count, median, p95, int(primitives), flush=True)
    return dict(model=model, students=count, size=size, median_ms=median,
                p95_ms=p95, primitives=int(primitives))


if __name__ == "__main__":
    (HERE/"generated/previews/lod").mkdir(parents=True, exist_ok=True)
    levels = ["5000","15000","50000","dense"]
    rows = [dict(trial=trial+1, **sample(model, count)) for trial in range(3)
            for count in (1,10,20) for model in levels[::(-1 if trial%2 else 1)]]
    save_results(rows)
