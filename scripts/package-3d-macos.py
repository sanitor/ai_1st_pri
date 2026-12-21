"""Build a local ad-hoc signed macOS .app for the current architecture."""
import hashlib
import platform
import plistlib
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zlib
from pathlib import Path
from zipfile import ZipFile

from desktop_runtime import APP, copy_runtime, notices_for

ROOT = APP.parents[1]
CACHE = ROOT / ".tools/desktop-build"
DIST = ROOT / "dist"
GODOT = "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable_export_templates.tpz"
TEMPLATE = "8da2ef1f33ca326fb8201d5b9a0548528fcd487b5115ded692a1c59c0b640fd0"
NODE = {
    "arm64": "d595961e563fcae057d4a0fb992f175a54d97fcc4a14dc2d474d92ddeea3b9f8",
    "x64": "6f03c1b48ddbe1b129a6f8038be08e0899f05f17185b4d3e4350180ab669a7f3",
}
sys.path.insert(0, str(APP))
from run import MODEL, SOURCES, build_reveal, engine_path


def run(args, cwd=APP, markers=()):
    proc = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=240)
    print(proc.stdout, end="", flush=True)
    if proc.returncode or "ERROR:" in proc.stdout or any(m not in proc.stdout for m in markers):
        sys.exit(f"Failed: {args[0]}")


def fetch(name, url, sha, template=False):
    target = CACHE / name
    if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == sha:
        return target
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        part = Path(tmp) / "download"
        # Raw deflate stream for templates/macos.zip in the pinned 4.5.1 TPZ.
        byte_range = ["-r", "848519951-976663564"] if template else []
        subprocess.run(["curl", "-fsSL", "--retry", "3", *byte_range, url, "-o", part], check=True)
        if template:
            if part.stat().st_size == 128143614:
                part.write_bytes(zlib.decompress(part.read_bytes(), -15))
            else:
                with ZipFile(part) as archive:
                    part = Path(archive.extract("templates/macos.zip", tmp))
        if hashlib.sha256(part.read_bytes()).hexdigest() != sha:
            sys.exit(f"Invalid SHA-256 for {name}")
        part.replace(target)
    return target


def check_destination(target):
    # Godot keeps its cwd inside the bundle. Removing that directory breaks
    # the running session bridge even though the old window stays visible.
    engine = target / "Contents/MacOS/Godot"
    if engine.is_file():
        result = subprocess.run(["/usr/sbin/lsof", "-t", engine], capture_output=True)
        if result.stdout or result.returncode != 1:
            sys.exit(f"Cannot replace an active app. Quit {target} before rebuilding.")


def main():
    if sys.platform != "darwin":
        sys.exit("Run on macOS with Xcode command line tools")
    target = DIST / "AI First Pri.app"
    check_destination(target)
    CACHE.mkdir(parents=True, exist_ok=True)
    DIST.mkdir(exist_ok=True)
    version = (ROOT / "VERSION").read_text().strip()
    arch = "arm64" if platform.machine() == "arm64" else "x64"
    node = f"node-v24.13.0-darwin-{arch}"
    archive = fetch(node+".tar.gz", f"https://nodejs.org/dist/v24.13.0/{node}.tar.gz", NODE[arch])
    template = fetch("macos.zip", GODOT, TEMPLATE, True)
    editor = engine_path()
    run([editor, "--version"], markers=["4.5.1.stable"])
    run([editor, "--headless", "--quit-after", "12", "-s", "tests/desktop_unit.gd"],
        markers=["PASS desktop unit:"])
    if not MODEL.exists() or any((APP / name).stat().st_mtime_ns > MODEL.stat().st_mtime_ns for name in SOURCES):
        run([sys.executable, "build.py", "128"])
    run(["node", "lod.mjs"])
    with tempfile.TemporaryDirectory(dir=DIST) as tmp:
        bundle = Path(tmp) / "AI First Pri.app"
        contents = bundle / "Contents"
        binary = contents / "MacOS"
        binary.mkdir(parents=True)
        resources = contents / "Resources"
        runtime = resources / "runtime"
        copy_runtime(runtime)
        # Start transparent before the first Metal frame reaches the screen.
        project = runtime / "project.godot"
        config = project.read_text().replace("[display]", """[display]
window/size/borderless=true
window/size/transparent=true
window/size/resizable=false
window/size/always_on_top=true""").replace("[application]", """[application]
boot_splash/bg_color=Color(0,0,0,0)""")
        project.write_text(config)
        with ZipFile(template) as z:
            base = "macos_template.app/Contents/"
            universal = Path(z.extract(base+"MacOS/godot_macos_release.universal", tmp))
            (resources / "PrivacyInfo.xcprivacy").write_bytes(z.read(base+"Resources/PrivacyInfo.xcprivacy"))
        engine = binary / "Godot"
        run(["lipo", universal, "-thin", platform.machine(), "-output", engine])
        engine.chmod(0o755)
        run(["codesign", "--force", "--sign", "-", engine])
        with tarfile.open(archive) as tar:
            (binary / "node").write_bytes(tar.extractfile(node+"/bin/node").read())
            (binary / "node").chmod(0o755)
            (resources / "LICENSE-Node.txt").write_bytes(tar.extractfile(node+"/LICENSE").read())
        shutil.copy2(ROOT / "LICENSE", resources / "LICENSE.txt")
        notices_for(runtime, engine, run)
        build_reveal(binary)
        launcher = binary / "AI First Pri"
        run(["clang", "-mmacosx-version-min=14.0", "-framework", "Foundation", APP / "macos/Launcher.m", "-o", launcher])
        icon = Path(tmp) / "classroom.iconset"
        icon.mkdir()
        run([editor, "--headless", "-s", "tests/build_icon.gd", "--", icon], markers=["PASS macOS icon"])
        run(["iconutil", "-c", "icns", icon, "-o", resources / "classroom.icns"])
        info = dict(CFBundleExecutable=launcher.name, CFBundleIdentifier="app.aifirstpri.desktop",
                    CFBundleName=launcher.name, CFBundlePackageType="APPL", CFBundleIconFile="classroom.icns",
                    CFBundleVersion=version, CFBundleShortVersionString=version, NSHighResolutionCapable=True,
                    LSUIElement=True, LSMinimumSystemVersion="14.0")
        (contents / "Info.plist").write_bytes(plistlib.dumps(info))
        run(["codesign", "--force", "--sign", "-", bundle])
        run(["codesign", "--verify", "--deep", "--strict", bundle])
        run([binary / "node", "-e", "const {plugin}=require('./sources/host.cjs');"
             "for(const source of require('./sources/catalog.json')) plugin(source.id);"
             "require('fs').accessSync(require('./sources/macos.cjs').helper, 1)"], runtime)
        run([editor, "--headless", "-s", "tests/session_processes.gd", "--", binary / "node"],
            markers=["PASS session bridge:"])
        run([launcher, "--check"], ROOT, ("PASS LOD:", "PASS 144 poses", "PASS wardrobe:", "PASS neck:"))
        check_destination(target)
        if target.exists():
            target.rename(Path(tmp) / "old.app")
        bundle.rename(target)
        print("PASS macOS package", target)


if __name__ == "__main__":
    main()
