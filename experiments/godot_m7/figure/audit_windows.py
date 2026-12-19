"""Inspect only the study window. No cursor movement, desktop captures or synthetic clicks."""
import ctypes as ct
from ctypes import wintypes as wt
import json
from pathlib import Path
import subprocess
import tempfile
import time

from run import HERE, engine_path

user, gdi = ct.windll.user32, ct.windll.gdi32
user.SetProcessDpiAwarenessContext(ct.c_void_p(-4))
user.WindowFromPoint.argtypes = [wt.POINT]
user.WindowFromPoint.restype = wt.HWND
gdi.CreateRectRgn.restype = wt.HANDLE
gdi.PtInRegion.argtypes = [wt.HANDLE, ct.c_int, ct.c_int]
gdi.DeleteObject.argtypes = [wt.HANDLE]
user.GetWindowRgn.argtypes = [wt.HWND, wt.HANDLE]


def inspect(record, stage, pid, rgba):
    hwnd = wt.HWND(record["hwnd"])
    owner = wt.DWORD()
    user.GetWindowThreadProcessId(hwnd, ct.byref(owner))
    assert owner.value == pid, (owner.value, pid)
    rect = wt.RECT()
    assert user.GetWindowRect(hwnd, ct.byref(rect))
    w, h = rect.right-rect.left, rect.bottom-rect.top
    assert [w,h] == record["size"] and [rect.left,rect.top] == record["position"]
    assert user.GetWindowLongW(hwnd,-20) & 8, "Window not topmost"
    assert record["transparent"] and record["points"] > 0
    assert user.GetDpiForWindow(hwnd) == record["dpi"]
    assert abs(h-round((90 if stage == 0 else 180)*record["dpi"]/96)) <= 1
    assert user.IsWindowEnabled(hwnd) and user.IsWindowVisible(hwnd)
    assert user.GetWindowLongW(hwnd,-20) & 0x08000000, "Window may take focus"
    covered = False
    if h <= 135:
        assert record["lod"] == "lod5000"
    if h >= 155:
        assert record["lod"] == "lod15000"
    points = {"corner":(.03,.04,False),"head":(.5,.32,True),"desk":(.5,.62,True),
              "leg":(.25,.8,True),"gap":(.31,.79,False),"bubble":(.194,.13,stage==2)}
    region = gdi.CreateRectRgn(0,0,0,0)
    try:
        assert user.GetWindowRgn(hwnd,region) > 0
        for name,(x,y,expected) in points.items():
            a,b = round(w*x), round(h*y)
            inside = bool(gdi.PtInRegion(region,a,b))
            assert inside == expected, (name,inside,expected)
            target = user.WindowFromPoint(wt.POINT(rect.left+a,rect.top+b))
            if (target == hwnd.value) != expected:
                # If the whole test area is covered by another native window,
                # no desktop routing claim can be made for this stage.
                area = wt.RECT()
                if (expected and target and user.GetWindowRect(wt.HWND(target),ct.byref(area))
                        and area.left <= rect.left and area.right >= rect.right
                        and area.top <= rect.top and area.bottom >= rect.bottom):
                    covered = True
                else:
                    raise AssertionError((name, target, expected))
        assert len(rgba) == w*h*4
        for i,alpha in enumerate(rgba[3::4]):
            assert bool(gdi.PtInRegion(region,i%w,i//w)) == (alpha >= 32), (i,alpha)
        return covered
    finally:
        gdi.DeleteObject(region)


def main():
    # Use the GUI executable so the reported window belongs to this process.
    binary = engine_path().replace("_console.exe",".exe")
    with tempfile.TemporaryDirectory() as work:
        cmd = [binary,"--path",str(HERE),"--rendering-method","mobile","--rendering-driver","vulkan",
               "--audio-driver","Dummy","--resolution","136x180","-s","study.gd","--","--perspective",
               "--ssao","--blue","--overlay","--lod","auto","--audit-dir",work]
        proc = subprocess.Popen(cmd)
        try:
            screen, total, covered = 0,1,0
            while screen < total:
                for stage in range(4):
                    path = Path(work)/f"{screen}-{stage}.json"
                    deadline = time.monotonic()+25
                    while not path.exists() or not path.stat().st_size:
                        if proc.poll() is not None or time.monotonic()>deadline:
                            raise RuntimeError("No overlay audit frame")
                        time.sleep(.05)
                    info = json.loads(path.read_text())
                    print(screen, stage, info, flush=True)
                    total = info["screens"]
                    covered += inspect(info,stage,proc.pid,path.with_suffix(".rgba").read_bytes())
                    path.with_suffix(".ack").touch()
                screen += 1
            assert proc.wait(timeout=10) == 0
            print(f"PASS {total} screen(s), {total*24} region samples and full alpha masks")
            if covered:
                print(f"INCOMPLETE WindowFromPoint: {covered} covered stages")
            else:
                print("PASS WindowFromPoint")
            if total == 1:
                print("INCOMPLETE mixed-DPI monitors: only one monitor available")
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=10)


if __name__ == "__main__":
    main()
