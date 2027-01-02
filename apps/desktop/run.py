"""Launch the 3D desktop app, demo, or model tests from a source checkout."""
import argparse
import os
import platform
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
MODEL = HERE / "generated/models/dense.bin"
SOURCES = ("tools/model/build.py", "tools/model/export.py", "tools/model/shirt.py", "requirements.txt")


def build_reveal(folder):
    if sys.platform.startswith("linux"):
        return
    if sys.platform == "darwin":
        folder.mkdir(exist_ok=True, parents=True)
        helper = folder / "Desktop"
        source = HERE / "macos/Desktop.swift"
        if not helper.exists() or helper.stat().st_mtime_ns < source.stat().st_mtime_ns:
            subprocess.run(["swiftc", "-Onone", "-target", platform.machine()+"-apple-macosx14.0", source, "-o", helper], check=True)
        return
    build_window_helper(folder / "RevealOrca.exe", HERE / "windows/RevealOrca.cs")
    build_window_helper(folder / "ThinkRailDesktop.exe", HERE / "sources/thinkrail/Desktop.cs", HERE / "windows/AppLocator.cs")


def build_window_helper(helper, *sources):
    if not helper.exists() or any(helper.stat().st_mtime_ns < src.stat().st_mtime_ns for src in sources):
        helper.parent.mkdir(exist_ok=True, parents=True)
        csc = Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
        refs = []
        if helper.name == "ThinkRailDesktop.exe":
            refs = [f"/reference:{csc.parent / 'WPF' / (lib + '.dll')}"
                    for lib in ("UIAutomationTypes", "UIAutomationClient", "WindowsBase")]
        subprocess.run([csc, "/nologo", "/target:winexe", "/optimize+", *refs, f"/out:{helper}", *sources], check=True)


def engine_path():
    override = os.environ.get("GODOT")
    if override:
        return shutil.which(override) or sys.exit("GODOT must point to the Godot executable")
    for name in ("godot", "godot4"):
        path = shutil.which(name)
        if path:
            return path
    if sys.platform == "win32":
        local = HERE.parents[1] / ".tools/Godot_v4.5.1-stable_win64_console.exe"
        if local.is_file():
            return str(local)
    if sys.platform.startswith("linux"):
        arch = "arm64" if platform.machine() in ("aarch64", "arm64") else "x86_64"
        for name in (f"Godot_v4.5.1-stable_linux.{arch}", "Godot_v4.5.1-stable_linux.x86_64"):
            local = HERE.parents[1] / ".tools" / name
            if local.is_file():
                return str(local)
    for base in (Path("/Applications"), HERE.parents[1] / ".tools"):
        path = base / "Godot.app/Contents/MacOS/Godot"
        if path.is_file():
            return str(path)
    sys.exit("Install Godot 4.5.1 Standard and set GODOT to its executable path")


def prepare_models(lod=None, *, rebuild=False, release=False):
    """Share the same model inputs and outputs across previews and both packagers."""
    if rebuild or not MODEL.exists() or any(
        (HERE / name).stat().st_mtime_ns > MODEL.stat().st_mtime_ns for name in SOURCES
    ):
        subprocess.run([sys.executable, "tools/model/build.py", "128"], cwd=HERE, check=True)
    if not lod:
        return
    levels = ("15000", "5000") if lod == "auto" else (lod,)
    inputs = (MODEL, HERE / "tools/model/lod.mjs", HERE / "package-lock.json")
    changed = max(src.stat().st_mtime_ns for src in inputs)
    paths = [MODEL.parent / f"lod{level}.bin" for level in levels]
    if release or any(not path.exists() or changed > path.stat().st_mtime_ns for path in paths):
        if not (HERE / "node_modules/meshoptimizer").is_dir():
            sys.exit("Run npm ci --ignore-scripts in apps/desktop to install the mesh simplifier")
        subprocess.run(["node", "tools/model/lod.mjs"], cwd=HERE, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rebuild", action="store_true", help="regenerate dense.bin")
    parser.add_argument("--blue", action="store_true", help="preview the blue outfit (C toggles)")
    parser.add_argument("--classroom-demo", action="store_true", help="interactive synthetic classroom, no Orca or saved preferences")
    parser.add_argument("--demo-check", action="store_true", help="exercise interactive demo and exit")
    parser.add_argument("--projects",action="store_true",help="group Orca seats by project and persist appearance choices")
    layout = parser.add_mutually_exclusive_group()
    layout.add_argument("--compact",action="store_true",help="single column sized to the desktop work area (default)")
    layout.add_argument("--grid",action="store_true",help="opt in to two columns when one overflows")
    parser.add_argument("--orca-replay",type=Path,help="test synthetic seats and save a transparent PNG")
    parser.add_argument("--review-dir",type=Path,help="save extra review images during project replay or demo checks")
    parser.add_argument("--orca-integration",action="store_true",help="run isolated Godot-to-Node focus checks without Orca")
    parser.add_argument("--orca", action="store_true", help="live desktop preview with Orca sessions")
    parser.add_argument("--orca-frames",type=int,help="frame count for --orca-check (default 300)")
    parser.add_argument("--orca-check", action="store_true", help="check live polling without switching terminals")
    parser.add_argument("--overlay", action="store_true", help="desktop probe, right click to exit")
    parser.add_argument("--driver",choices=("vulkan","d3d12"))
    parser.add_argument("--display-driver",choices=("auto","x11","wayland"),default="auto",
                        help="Linux display server backend (auto prefers x11/XWayland when DISPLAY is set)")
    parser.add_argument("--gpu-index", type=int, help="override automatic Windows display GPU selection")
    hit = parser.add_mutually_exclusive_group()
    hit.add_argument("--polygon", action="store_true", help="legacy region clipping when the cursor is near")
    hit.add_argument("--layered", action="store_true", help="Windows UpdateLayeredWindow experiment (python -m windows.build_layered)")
    hit.add_argument("--async-hit", action="store_true", help="experimental asynchronous pointer alpha for --overlay")
    hit.add_argument("--point-hit", action="store_true", help="experimental pointer alpha sampling for --overlay")
    parser.add_argument("--always-precise", action="store_true", help="keep per-frame overlay masks even far from pointer")
    parser.add_argument("--monitor", type=int, help="zero-based monitor for --overlay (defaults to primary)")
    parser.add_argument("--lod", choices=("auto","50000","15000","5000"),
                        help="auto selects 15k or 5k by viewport height, or choose a fixed budget")
    actions = parser.add_mutually_exclusive_group()
    actions.add_argument("--bench", action="store_true",
                       help="compare real-time SSAO on/off at 136x180 (three paired runs)")
    actions.add_argument("--check", action="store_true", help="check motion and render a temporary sheet")
    actions.add_argument("--export-wardrobe", dest="export", action="store_const", const="blue",
                         help="render matched green and blue motion previews")
    for mode in ("waiting", "done", "idle", "error", "sleep"):
        actions.add_argument(f"--{mode}", dest="pose", action="store_const", const=mode,
                             help=f"start in {mode} pose ({mode[0].upper()} toggles)")
        actions.add_argument(f"--export-{mode}", dest="export", action="store_const", const=mode,
                             help=f"render {mode} previews with img2webp")
    args = parser.parse_args()
    if sys.platform == "darwin" and (args.layered or args.gpu_index is not None or args.driver == "d3d12"):
        parser.error("macOS uses Metal and system GPU selection")
    if sys.platform.startswith("linux") and (args.layered or args.gpu_index is not None or args.driver == "d3d12"):
        parser.error("Linux uses Vulkan and system GPU selection")
    if args.driver == "d3d12" and args.async_hit:
        parser.error("Godot 4.5.1 D3D12 async readback failed on this machine. Use --point-hit.")
    if args.review_dir and not (args.demo_check or (args.orca_replay and args.projects)):
        parser.error("--review-dir requires --demo-check or --orca-replay --projects")
    if args.classroom_demo or args.demo_check:
        if any((args.orca, args.orca_check, args.orca_replay, args.orca_integration, args.grid, args.pose, args.check, args.bench, args.export)):
            parser.error("The classroom demo runs by itself without a live source or capture")
        args.classroom_demo = args.overlay = args.projects = True
    if args.projects and (args.grid or args.orca_integration or not (args.orca or args.orca_replay or args.orca_check or args.classroom_demo)):
        parser.error("--projects requires --orca, --orca-replay or --orca-check without --grid")
    if (args.compact or args.grid) and not (args.orca or args.orca_replay or args.orca_check or args.orca_integration):
        parser.error("--compact and --grid require Orca mode")
    if args.orca_frames is not None and (not args.orca_check or args.orca_frames < 1):
        parser.error("--orca-frames requires --orca-check and a positive count")
    if args.orca_integration:
        if args.orca or args.orca_check or args.orca_replay or args.pose or not shutil.which("node"):
            parser.error("Isolated integration requires Node and no other Orca or pose flags")
        args.overlay = True
    if args.orca_replay:
        if args.orca or args.orca_check or args.pose:
            parser.error("Replay does not use live sessions or manual poses")
        args.overlay = True
    if args.orca or args.orca_check:
        args.overlay = True
        if args.pose or not shutil.which("node"):
            parser.error("Live mode requires Node and no manual pose")
    if args.gpu_index is not None and args.gpu_index < 0:
        parser.error("--gpu-index must be nonnegative")
    if args.polygon and not args.overlay:
        parser.error("--polygon requires --overlay")
    if (args.point_hit or args.async_hit or args.layered) and (not args.overlay or args.always_precise):
        parser.error("alternative hit modes require --overlay without --always-precise")
    if args.always_precise and not args.overlay:
        parser.error("--always-precise requires --overlay")
    if args.monitor is not None and not args.overlay:
        parser.error("--monitor requires --overlay")
    if args.overlay:
        if (sys.platform not in ("win32","darwin") and not sys.platform.startswith("linux")) or args.export or args.bench or args.check:
            parser.error("--overlay requires interactive Windows, macOS or Linux preview")
        args.lod = args.lod or "auto"
    if args.lod and args.export:
        parser.error("Use python -m tools.preview.lod_preview for LOD captures to preserve the dense previews")
    if args.orca or args.orca_check:
        build_reveal(HERE / ".godot")
    engine = engine_path()
    prepare_models(args.lod, rebuild=args.rebuild)
    # Preserve Vulkan for offline renders and explicit async readback tests.
    if args.driver is None:
        args.driver = "d3d12" if sys.platform == "win32" and args.overlay and not args.async_hit else "vulkan"
    driver = "metal" if sys.platform == "darwin" else args.driver
    command = [engine, "--path", str(HERE), "--rendering-method", "mobile",
               "--rendering-driver", driver, "--audio-driver", "Dummy"]
    if sys.platform.startswith("linux"):
        display_driver = args.display_driver
        if display_driver == "auto":
            display_driver = "x11" if os.environ.get("DISPLAY") else ("wayland" if os.environ.get("WAYLAND_DISPLAY") else "x11")
        command += ["--display-driver", display_driver]
    study = ["-s", "study.gd", "--", "--perspective"]
    if sys.platform == "win32" and (args.overlay or args.gpu_index is not None):
        from windows.display_gpu import gpu_args
        command += gpu_args(engine,args.gpu_index,args.driver)
    if args.lod:
        study.extend(["--lod", args.lod])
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
    if args.export:
        from tools.preview.animations import export_previews
        export_previews(command, study, args.export, HERE / "generated/previews")
        return 0
    if args.blue:
        study.append("--blue")
    if args.pose:
        study.append(f"--{args.pose}")
    if args.overlay:
        study.append("--overlay")
        if args.projects:
            study.append("--projects")
        if args.grid:
            study.append("--grid")
        if args.classroom_demo:
            study.append("--classroom-demo")
            if args.demo_check:
                study.append("--demo-check")
                if args.review_dir:
                    args.review_dir.mkdir(parents=True,exist_ok=True)
                    study.extend(["--portrait-save",str(args.review_dir.resolve())])
        if args.orca_replay:
            study.extend(["--orca-replay",str(args.orca_replay.resolve())])
            if args.review_dir:
                args.review_dir.mkdir(parents=True,exist_ok=True)
                for key in ("hover","axis","slide","close","settings","summary"):
                    name = "hover-preview" if key == "hover" else f"orca-{key}"
                    study.extend([f"--{key}-save",str(args.review_dir.resolve()/f"{name}.png")])
        if args.orca_integration:
            study.extend(["--orca-node",shutil.which("node"),"--orca-integration"])
        if args.orca or args.orca_check:
            study.extend(["--orca-node",shutil.which("node")])
            if args.orca_check:
                study.append("--orca-check")
                if args.orca_frames:
                    study.extend(["--audit-frames",str(args.orca_frames)])
        if args.layered:
            study.append("--layered")
        is_automated = bool(args.orca_replay or args.orca_integration or args.demo_check)
        linux_wayland = sys.platform.startswith("linux") and (
            args.display_driver == "wayland" or
            os.environ.get("XDG_SESSION_TYPE") == "wayland" or
            bool(os.environ.get("WAYLAND_DISPLAY"))
        )
        if args.async_hit or not (args.layered or args.point_hit or args.polygon or args.always_precise):
            if linux_wayland and not is_automated and not args.async_hit:
                study.append("--polygon")
            else:
                study.append("--point-hit" if args.driver == "d3d12" else "--async-hit")
        if args.point_hit:
            study.append("--point-hit")
        if args.always_precise:
            study.append("--always-precise")
        if args.monitor is not None:
            study.extend(["--monitor", str(args.monitor)])
        command += ["--resolution", "136x180"]
        if args.orca_replay or args.orca_integration or args.demo_check:
            # A GDScript assertion can terminate only its coroutine while the engine
            # keeps running, or a later coroutine can still print a PASS marker.
            markers = ["PASS live replay"]
            if args.projects:
                markers = ["PASS dock:", "PASS narrow layouts:", "PASS projects:", "PASS controls:", "PASS local excerpt:"]
            if args.demo_check:
                markers = ["PASS offline classroom:", "PASS portrait editor:"]
                if sys.platform == "darwin":
                    markers.append("PASS macOS overlay:")
                elif sys.platform.startswith("linux"):
                    markers.append("PASS Linux overlay:")
            if args.orca_integration:
                markers = ["PASS cold start:", "PASS isolated Orca:"]
            result = subprocess.run(command + ["--quit-after", "900" if args.orca_integration or args.demo_check or args.projects else "450"] + study,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, encoding="utf-8", errors="replace", timeout=100)
            print(result.stdout,end="")
            if result.returncode or "ERROR:" in result.stdout or any(m not in result.stdout for m in markers):
                sys.exit("Godot classroom verification failed")
            return 0
        return subprocess.call(command + study)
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
            if "--check" in flags and "PASS 144 idle poses" not in result.stdout:
                sys.exit("Idle test did not finish")
            if "--check" in flags and "PASS 144 completion poses" not in result.stdout:
                sys.exit("Completion test did not finish")
            if "--check" in flags and "PASS waiting and error" not in result.stdout:
                sys.exit("Rest pose tests did not finish")
            if "--check" in flags and "PASS sleep:" not in result.stdout:
                sys.exit("Sleep test did not finish")
            if "--check" in flags and "PASS wardrobe" not in result.stdout:
                sys.exit("Wardrobe tests did not finish")
            if "--check" in flags and "PASS neck" not in result.stdout:
                sys.exit("Neck tests did not finish")
            if "--check" in flags and args.lod == "auto" and "PASS LOD" not in result.stdout:
                sys.exit("LOD switch tests did not finish")
        if not image.is_file() or image.stat().st_size < 1024:
            sys.exit("No turnaround image")
        print("PASS perspective + SSAO turnaround")
    return 0


if __name__ == "__main__":
    sys.exit(main())
