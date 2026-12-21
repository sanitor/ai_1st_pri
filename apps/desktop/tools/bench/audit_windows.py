"""Inspect only the study window. No cursor movement, desktop captures or synthetic clicks."""
import argparse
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
    assert record["transparent"]
    if stage == 23:
        assert record["passthrough"] and not record["precise"]
        assert not record["reads"] and not record["cached"] and not any(record["states"])
        return False
    if stage >= 8:
        x,y = record["pointer"]
        hit = rgba[(y*w+x)*4+3] >= 32
        assert hit == (stage in (9,10,11,13,16,17,18,20,22,24)), (stage,hit)
        if stage >= 15:
            if record["can_async"]:
                assert record["cached"] and record["callbacks"], "Silent synchronous fallback"
            assert all(s == hit for s in record["states"]), record
            if stage in (22,24):
                assert record["lod"] == "lod5000"
        assert record["passthrough"] != hit and record["reads"] > 0
        result = ct.c_ssize_t()
        location = ((rect.top+y)&65535)<<16 | ((rect.left+x)&65535)
        assert user.SendMessageTimeoutW(hwnd,0x84,0,location,2,1000,ct.byref(result))
        assert result.value == (1 if hit else -1), (stage,result.value)
        return False
    distant = stage in (4,5)
    layered = record["layered"]
    if layered:
        import numpy as np
        style = user.GetWindowLongW(hwnd,-20)
        assert style & 0x80000 and not style & 0x20 and not record["points"]
        src = np.frombuffer(rgba,dtype=np.uint8).reshape(h,w,4).astype(np.uint16)
        alpha = src[:,:,3]
        alpha[alpha < 32] = 0
        src[:,:,:3] = (src[:,:,2::-1]*alpha[:,:,None]+127)//255
        checksum = 2166136261
        for byte in src.astype(np.uint8).tobytes():
            checksum = ((checksum ^ byte)*16777619) & 0xffffffff
        assert record["surface"] == checksum, "Native premultiplied BGRA mismatch"
    else:
        assert record["precise"] != distant and record["passthrough"] == distant
        assert (record["reads"] == 0) == distant and (record["points"] == 0) == distant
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
        if distant:
            assert user.GetWindowRgn(hwnd,region) == 0, "Stale window clipping"
            result = ct.c_ssize_t()
            location = ((rect.top+h//2)&65535)<<16 | ((rect.left+w//2)&65535)
            assert user.SendMessageTimeoutW(hwnd,0x84,0,location,2,1000,ct.byref(result))
            assert result.value == -1, ("Expected HTTRANSPARENT",result.value)
            return False
        assert (user.GetWindowRgn(hwnd,region) > 0) != layered
        for name,(x,y,expected) in points.items():
            a,b = round(w*x), round(h*y)
            inside = rgba[4*(b*w+a)+3] >= 32 if layered else bool(gdi.PtInRegion(region,a,b))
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
        if layered:
            return covered
        for i,alpha in enumerate(rgba[3::4]):
            assert bool(gdi.PtInRegion(region,i%w,i//w)) == (alpha >= 32), (i,alpha)
        return covered
    finally:
        gdi.DeleteObject(region)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--driver",choices=("vulkan","d3d12"),default="vulkan")
    parser.add_argument("--gpu-index",type=int)
    parser.add_argument("--layered",action="store_true")
    args = parser.parse_args()
    # Use the GUI executable so the reported window belongs to this process.
    binary = engine_path().replace("_console.exe",".exe")
    with tempfile.TemporaryDirectory() as work:
        cmd = [binary,"--path",str(HERE),"--rendering-method","mobile","--rendering-driver",args.driver,
               "--audio-driver","Dummy","--resolution","136x180","-s","study.gd","--","--perspective",
               "--ssao","--blue","--overlay","--lod","auto","--audit-dir",work]
        from windows.display_gpu import gpu_args
        cmd[1:1] = gpu_args(engine_path(),args.gpu_index,args.driver)
        if args.layered:
            cmd.append("--layered")
        proc = subprocess.Popen(cmd)
        try:
            screen, total, covered = 0,1,0
            while screen < total:
                reference = None
                for stage in range(4 if args.layered else 25):
                    path = Path(work)/f"{screen}-{stage}.json"
                    deadline = time.monotonic()+25
                    while not path.exists() or not path.stat().st_size:
                        if proc.poll() is not None or time.monotonic()>deadline:
                            raise RuntimeError("No overlay audit frame")
                        time.sleep(.05)
                    info = json.loads(path.read_text())
                    assert info["layered"] == args.layered and info["can_async"] == (args.driver != "d3d12")
                    print(screen, stage, info, flush=True)
                    total = info["screens"]
                    rgba = path.with_suffix(".rgba").read_bytes()
                    if stage == 3:
                        reference = rgba
                    elif 3 < stage < 8:
                        assert rgba == reference, "Viewport changed during pointer transition"
                    covered += inspect(info,stage,proc.pid,rgba)
                    path.with_suffix(".ack").touch()
                screen += 1
            assert proc.wait(timeout=10) == 0
            if args.layered:
                print(f"PASS {total*4} layered surfaces, {total*24} alpha probes")
            else:
                print(f"PASS {total} screen(s), {total*36} region samples, full masks, {total*2} distant HTTRANSPARENT checks and {17*total} pointer stages (async enabled: {info['can_async']})")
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
