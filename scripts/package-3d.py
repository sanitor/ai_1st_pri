"""Build and smoke-test the portable Windows x64 ZIP. Run with Python 3.11."""
import argparse
import ctypes
import struct
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "apps/desktop"
CACHE = ROOT / ".tools/desktop-build"
DIST = ROOT / "dist"
GODOT = "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable_"
NODE = "node-v24.13.0-win-x64"
TEMPLATE = "templates/windows_release_x86_64.exe"
EDITOR = "Godot_v4.5.1-stable_win64.exe"
CHECK = ["--headless", "--quit-after", "240", "-s", "study.gd", "--",
         "--perspective", "--lod", "auto", "--blue", "--check"]


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def download(url, target, expected, member=None, offset=None):
    if target.exists() and digest(target) == expected:
        return target
    with tempfile.TemporaryDirectory(dir=CACHE) as temp:
        archive = Path(temp) / "download"
        # Only the final Windows x64 template and ZIP directory are needed.
        # A server ignoring Range can also supply the full archive.
        args = ["--range", f"{offset}-"] if offset else []
        subprocess.run(["curl.exe", "-fsSL", "--retry", "3", "--max-time", "600",
                        *args, url, "-o", archive], check=True)
        if member:
            with ZipFile(archive) as z:
                archive = Path(z.extract(member, temp))
        if digest(archive) != expected:
            sys.exit(f"SHA-256 mismatch for {target.name}")
        archive.replace(target)
    return target


def run(args, cwd, markers=()):
    result = subprocess.run(args, cwd=cwd, check=True, timeout=120, encoding="utf8",
                            errors="replace", stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(result.stdout, flush=True)
    if "ERROR:" in result.stdout or any(m not in result.stdout for m in markers):
        sys.exit(f"Failed check in {cwd}: {args[0]}")


def brand_runtime(exe, icon):
    """Replace the pinned Windows template's GODOT_ICON group in the staged copy."""
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    begin = kernel.BeginUpdateResourceW
    begin.restype = ctypes.c_void_p
    handle = ctypes.c_void_p(begin(str(exe), False))
    if not handle:
        raise ctypes.WinError(ctypes.get_last_error())

    def update(kind, name, data):
        if not kernel.UpdateResourceW(handle, kind, name, 1033, data, len(data)):
            raise ctypes.WinError(ctypes.get_last_error())

    try:
        raw = icon.read_bytes()
        group = raw[:6]
        for i in range(struct.unpack_from("<H", raw, 4)[0]):
            entry = 6 + 16*i
            length, offset = struct.unpack_from("<II", raw, entry + 8)
            update(3, i+1, raw[offset:offset+length])
            group += raw[entry:entry+12] + struct.pack("<H", i+1)
        update(14, "GODOT_ICON", group)
    except BaseException:
        kernel.EndUpdateResourceW(handle, True)
        raise
    if not kernel.EndUpdateResourceW(handle, False):
        raise ctypes.WinError(ctypes.get_last_error())


def stage(folder, template, node_zip, version, editor):
    runtime = folder / "runtime"
    runtime.mkdir(parents=True)
    for pattern in ("*.gd", "*.gdshader", "*.gdshaderinc"):
        for src in APP.glob(pattern):
            shutil.copy2(src, runtime)
    for name in ("project.godot", "classroom.svg", "lod5000.bin", "lod15000.bin",
                 "seat_summary.cjs"):
        shutil.copy2(APP / name, runtime)
    shutil.copytree(APP / "sources", runtime / "sources", ignore=shutil.ignore_patterns("*.cs"))
    sys.path.insert(0, str(APP))
    from run import build_reveal
    build_reveal(runtime / ".godot")
    # No global class_name scripts. The release template expects this cache.
    (runtime / ".godot/global_script_class_cache.cfg").write_text("list=[]\n", encoding="utf8")
    icon = folder.parent / "classroom.ico"
    run([editor, "--headless", "--quit-after", "12", "-s", "tests/build_icon.gd", "--", icon],
        APP, ("PASS Windows icon",))
    shutil.copy2(template, runtime / "godot.exe")
    brand_runtime(runtime / "godot.exe", icon)
    with ZipFile(node_zip) as z:
        (runtime / "node.exe").write_bytes(z.read(f"{NODE}/node.exe"))
        (folder / "LICENSE-Node.txt").write_bytes(z.read(f"{NODE}/LICENSE"))
    shutil.copy2(ROOT / "LICENSE", folder / "LICENSE.txt")
    (folder / "README.txt").write_text(
        (APP / "WINDOWS.txt").read_text(encoding="utf8").replace("@VERSION@", version), encoding="utf-8-sig")
    shutil.copy2(ROOT / "VERSION", folder / "VERSION")
    notices = runtime / "notices.gd"
    notices.write_text("""extends SceneTree
func _initialize():
    var out := FileAccess.open("res://../LICENSE-Godot.txt", FileAccess.WRITE)
    out.store_line(Engine.get_license_text())
    for item in Engine.get_copyright_info():
        out.store_line(item.name)
        for part in item.parts:
            out.store_line(str(part.copyright)+" "+str(part.license))
    var licenses := Engine.get_license_info()
    for key in licenses:
        out.store_line(key+"\\n"+licenses[key])
    out.close()
    quit()
""", encoding="utf8")
    run([runtime / "godot.exe", "--headless", "-s", notices.name], runtime)
    notices.unlink()
    if not (folder / "LICENSE-Godot.txt").is_file():
        sys.exit("Missing Godot license information")
    csc = Path(os.environ["WINDIR"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    metadata = folder / "version.cs"
    metadata.write_text(f'[assembly: System.Reflection.AssemblyVersion("{version}.0")]\n'
                        f'[assembly: System.Reflection.AssemblyFileVersion("{version}.0")]\n'
                        '[assembly: System.Reflection.AssemblyTitle("AI First Pri")]\n'
                        '[assembly: System.Reflection.AssemblyProduct("AI First Pri")]\n', encoding="utf8")
    run([csc, "/nologo", "/target:winexe", "/platform:x64", "/optimize+", "/out:AI First Pri.exe", f"/win32icon:{icon}",
         APP / "Launcher.cs", metadata], folder)
    metadata.unlink()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag")
    parser.add_argument("--rebuild", action="store_true", help="regenerate both LODs from source")
    args = parser.parse_args()
    if sys.platform != "win32":
        sys.exit("Windows x64 required")
    version = (ROOT / "VERSION").read_text(encoding="ascii").strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit("VERSION must contain MAJOR.MINOR.PATCH")
    if args.tag and args.tag != "v" + version:
        sys.exit(f"Expected v{version}")
    CACHE.mkdir(exist_ok=True, parents=True)
    DIST.mkdir(exist_ok=True)
    editor = download(GODOT + "win64.exe.zip", CACHE / EDITOR,
                      "a829242096d640007de9fa93ea923d0f666d13d6a3b472a0231c820be6dc7627", EDITOR)
    run([editor, "--headless", "--quit-after", "12", "-s", "tests/desktop_unit.gd"],
        APP, ("PASS desktop unit:",))
    template = download(GODOT + "export_templates.tpz", CACHE / "godot.exe",
                        "78ccc576e8f8bffd7ef6ad6f36ebd72a41e609a1052225a55b3407c96ea84065",
                        TEMPLATE, 1321800783)
    node_zip = download(f"https://nodejs.org/dist/v24.13.0/{NODE}.zip", CACHE / (NODE + ".zip"),
                        "ca2742695be8de44027d71b3f53a4bdb36009b95575fe1ae6f7f0b5ce091cb88")
    if args.rebuild or not (APP / "dense.bin").exists():
        subprocess.run([sys.executable, "build.py", "128"], cwd=APP, check=True)
    run(["node", "lod.mjs"], APP)
    markers = ("PASS LOD:", "PASS 144 poses", "PASS wardrobe:", "PASS neck:")
    run([editor, *CHECK], APP, markers)
    name = f"AI-First-Pri-v{version}-Windows-x64.zip"
    with tempfile.TemporaryDirectory(prefix="AI First Pri ", dir=DIST) as work:
        folder = Path(work) / "stage"
        stage(folder, template, node_zip, version, editor)
        archive = Path(work) / name
        with ZipFile(archive, "w", ZIP_DEFLATED) as z:
            for path in sorted(folder.rglob("*")):
                if path.is_file():
                    z.write(path, path.relative_to(folder))
        extracted = Path(work) / "解压 test"
        with ZipFile(archive) as z:
            z.extractall(extracted)
        runtime = extracted / "runtime"
        if not (runtime / ".godot/ThinkRailDesktop.exe").is_file():
            sys.exit("Missing ThinkRail desktop helper")
        if not (runtime / ".godot/RevealOrca.exe").is_file():
            sys.exit("Missing Orca window helper")
        run([runtime / "node.exe", "-e", "const {plugin}=require('./sources/host.cjs');for(const s of require('./sources/catalog.json'))if(typeof plugin(s.id).create!=='function')process.exit(1)"], runtime)
        run([runtime / "godot.exe", *CHECK], runtime, markers)
        run([extracted / "AI First Pri.exe", "--check"], ROOT)
        archive.replace(DIST / name)
    line = f"{digest(DIST / name)}  {name}"
    (DIST / (name + ".sha256")).write_text(line + "\n", encoding="ascii")
    print("PASS extracted Windows package", line)


if __name__ == "__main__":
    main()
