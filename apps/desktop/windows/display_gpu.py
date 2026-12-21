"""Match a single active Windows display adapter to the Godot renderer's device list."""
import ctypes as c
import sys
import json
import re
import subprocess
from pathlib import Path


class Display(c.Structure):
    _fields_ = [("size", c.c_uint32), ("name", c.c_wchar*32), ("adapter", c.c_wchar*128),
                ("flags", c.c_uint32), ("id", c.c_wchar*128), ("key", c.c_wchar*128)]


def gpu_args(engine, index=None, driver="vulkan"):
    if index is not None:
        if index < 0:
            raise ValueError("GPU index must be nonnegative")
        return ["--gpu-index", str(index)]
    if sys.platform != "win32":
        return []
    active, all_names = set(), set()
    display = Display(size=c.sizeof(Display))
    i = 0
    while c.windll.user32.EnumDisplayDevicesW(None,i,c.byref(display),0):
        if not display.flags & 8:
            all_names.add(display.adapter)
            if display.flags & 1:
                active.add(display.adapter)
        i += 1
    if len(active) != 1:
        return []
    here = Path(__file__).resolve().parents[1]
    cache = here / f".godot/display_gpu_{driver}.json"
    try:
        key = [str(engine),Path(engine).stat().st_mtime_ns,sorted(active),sorted(all_names)]
        try:
            cached = json.loads(cache.read_text(encoding="utf8"))
        except (OSError,ValueError):
            cached = {}
        if isinstance(cached,dict) and cached.get("key") == key and isinstance(cached.get("index"),int):
            index = cached["index"]
        else:
            result = subprocess.run([engine,"--path",str(here),"--verbose","--minimized",
                "--rendering-method","mobile","--rendering-driver",driver,"--audio-driver","Dummy",
                "-s","windows/gpu_probe.gd"],capture_output=True,text=True,encoding="utf8",errors="replace",timeout=25)
            adapters = re.findall(r"^\s*#(\d+): (.+?) - Supported,",result.stdout,re.MULTILINE)
            matches = [int(i) for i, name in adapters if name.endswith(next(iter(active)))]
            if result.returncode or len(matches) != 1:
                return []
            index = matches[0]
            cache.parent.mkdir(exist_ok=True)
            cache.write_text(json.dumps(dict(key=key,index=index)),encoding="utf8")
    except (OSError,subprocess.TimeoutExpired):
        return []
    print(f"Display adapter matched Godot device {index}: {next(iter(active))}",flush=True)
    return ["--gpu-index",str(index)]
