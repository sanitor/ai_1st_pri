"""Build and smoke-test the portable Ubuntu / Linux x64 tarball. Run with Python 3.11."""
import argparse
import hashlib
import re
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
GODOT_TPZ = "https://github.com/godotengine/godot-builds/releases/download/4.5.1-stable/Godot_v4.5.1-stable_export_templates.tpz"
TEMPLATE_MEMBER = "templates/linux_release.x86_64"
TEMPLATE_RANGE = "822016764-848519873"
TEMPLATE_COMPRESSED_SIZE = 26503110
TEMPLATE_SHA256 = "54cc228405e5be61934192e3bc5461c91dcb4a3275578b29a869557a4322e79c"
NODE = "node-v24.13.0-linux-x64"
NODE_URL = f"https://nodejs.org/dist/v24.13.0/{NODE}.tar.xz"
NODE_SHA256 = "e798599612f4bb71333a3397ab0d095fd62214e115aea45aa858a145fc72d67e"
CHECK = ["--headless", "--quit-after", "240", "-s", "study.gd", "--",
         "--perspective", "--lod", "auto", "--blue", "--check"]

sys.path.insert(0, str(APP))
from run import engine_path, prepare_models


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def run(args, cwd=APP, markers=()):
    proc = subprocess.run(args, cwd=cwd, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=240)
    print(proc.stdout, end="", flush=True)
    if proc.returncode or "ERROR:" in proc.stdout or any(m not in proc.stdout for m in markers):
        sys.exit(f"Failed check in {cwd}: {args[0]}")


def fetch(name, url, expected, template=False):
    target = CACHE / name
    if target.exists() and digest(target) == expected:
        return target
    with tempfile.TemporaryDirectory(dir=CACHE) as tmp:
        part = Path(tmp) / "download"
        byte_range = ["-r", TEMPLATE_RANGE] if template else []
        subprocess.run(["curl", "-fsSL", "--retry", "3", "--max-time", "600",
                        *byte_range, url, "-o", part], check=True)
        if template:
            if part.stat().st_size == TEMPLATE_COMPRESSED_SIZE:
                part.write_bytes(zlib.decompress(part.read_bytes(), -15))
            else:
                with ZipFile(part) as archive:
                    part = Path(archive.extract(TEMPLATE_MEMBER, tmp))
        if digest(part) != expected:
            sys.exit(f"SHA-256 mismatch for {name}")
        part.replace(target)
    return target


def stage(folder, template, node_archive, version):
    runtime = folder / "runtime"
    copy_runtime(runtime)
    # Start borderless and transparent to avoid Mutter titlebar resize bounce on startup.
    project = runtime / "project.godot"
    config = project.read_text(encoding="utf8").replace("[display]", """[display]
window/size/borderless=true
window/size/transparent=true
window/size/resizable=false
window/size/always_on_top=true""").replace("[application]", """[application]
boot_splash/bg_color=Color(0,0,0,0)""")
    project.write_text(config, encoding="utf8")

    engine = runtime / "godot"
    shutil.copy2(template, engine)
    engine.chmod(0o755)

    with tarfile.open(node_archive, "r:xz") as tar:
        node_bin = runtime / "node"
        node_bin.write_bytes(tar.extractfile(f"{NODE}/bin/node").read())
        node_bin.chmod(0o755)
        (folder / "LICENSE-Node.txt").write_bytes(tar.extractfile(f"{NODE}/LICENSE").read())

    shutil.copy2(ROOT / "LICENSE", folder / "LICENSE.txt")
    (folder / "README.txt").write_text(
        (APP / "LINUX.txt").read_text(encoding="utf8").replace("@VERSION@", version), encoding="utf8")
    shutil.copy2(ROOT / "VERSION", folder / "VERSION")

    launcher = folder / "AI First Pri"
    shutil.copy2(APP / "linux/launcher.sh", launcher)
    launcher.chmod(0o755)

    desktop_installer = folder / "install-desktop.sh"
    shutil.copy2(APP / "linux/install-desktop.sh", desktop_installer)
    desktop_installer.chmod(0o755)

    linux_dir = folder / "linux"
    linux_dir.mkdir(parents=True)
    gnome_installer = linux_dir / "install-gnome-extension.sh"
    shutil.copy2(APP / "linux/install-gnome-extension.sh", gnome_installer)
    gnome_installer.chmod(0o755)
    shutil.copytree(APP / "linux/gnome-extension", linux_dir / "gnome-extension")

    notices_for(runtime, engine, run)


def pack_snap(folder, version):
    # Reuse the tested staging tree, never mutate the portable archive.
    source = APP / "linux/snap"
    meta = folder / "meta"
    gui = meta / "gui"
    gui.mkdir(parents=True)
    manifest = (source / "snap.yaml").read_text(encoding="utf8")
    (meta / "snap.yaml").write_text(manifest.replace("@VERSION@", version), encoding="utf8")
    shutil.copy2(source / "ai-first-pri.desktop", gui)
    runtime = folder / "runtime"
    shutil.copy2(runtime / "classroom.svg", gui / "icon.svg")
    (runtime / "snap-store").touch()
    shutil.rmtree(runtime / "updates")
    (folder / "AI First Pri").rename(folder / "launch")
    for name in ("install-desktop.sh", "README.txt"):
        (folder / name).unlink()
    subprocess.run(["snap", "pack", str(folder), str(DIST)], check=True)
    snap = DIST / f"ai-first-pri_{version}_amd64.snap"
    line = f"{digest(snap)}  {snap.name}"
    (DIST / (snap.name + ".sha256")).write_text(line + "\n", encoding="ascii")
    print("PASS Snap package", line)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag")
    parser.add_argument("--snap", action="store_true", help="also pack a Classic Snap candidate")
    parser.add_argument("--rebuild", action="store_true", help="regenerate both LODs from source")
    args = parser.parse_args()
    if not sys.platform.startswith("linux"):
        sys.exit("Linux x64 required")
    version = (ROOT / "VERSION").read_text(encoding="ascii").strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        sys.exit("VERSION must contain MAJOR.MINOR.PATCH")
    if args.tag and args.tag != "v" + version:
        sys.exit(f"Expected v{version}")

    CACHE.mkdir(exist_ok=True, parents=True)
    DIST.mkdir(exist_ok=True)
    editor = engine_path()
    run([editor, "--version"], markers=("4.5.1.stable",))
    run([editor, "--headless", "--quit-after", "12", "-s", "tests/desktop_unit.gd"],
        markers=("PASS desktop unit:",))
    template = fetch("godot-linux-x86_64", GODOT_TPZ, TEMPLATE_SHA256, template=True)
    node_archive = fetch(NODE + ".tar.xz", NODE_URL, NODE_SHA256)
    prepare_models("auto", rebuild=args.rebuild, release=True)

    markers = ("PASS LOD:", "PASS 144 poses", "PASS wardrobe:", "PASS neck:")
    run([editor, *CHECK], APP, markers)

    name = f"AI-First-Pri-v{version}-Linux-x64.tar.gz"
    with tempfile.TemporaryDirectory(prefix="AI First Pri ", dir=DIST) as work:
        root_name = "AI-First-Pri"
        folder = Path(work) / root_name
        stage(folder, template, node_archive, version)
        archive = Path(work) / name
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(folder, arcname=root_name)

        extracted = Path(work) / "解压 test"
        extracted.mkdir()
        with tarfile.open(archive, "r:gz") as tar:
            tar.extractall(extracted)
        app_root = extracted / root_name
        runtime = app_root / "runtime"
        if not (runtime / "sources/linux.cjs").is_file():
            sys.exit("Missing Linux source helper")
        if not (app_root / "linux/gnome-extension/extension.js").is_file():
            sys.exit("Missing GNOME Shell extension")
        run([runtime / "node", "-e", "const {registered}=require('./sources/install.cjs');"
             "registered('orca',new AbortController().signal).then(r=>{if(!Array.isArray(r.paths))process.exit(1)})"],
            runtime)
        run([runtime / "node", "-e", "const {plugin}=require('./sources/host.cjs');"
             "for(const s of require('./sources/catalog.json'))if(typeof plugin(s.id).create!=='function')process.exit(1)"],
            runtime)
        run([editor, "--headless", "-s", "tests/session_processes.gd", "--", runtime / "node"],
            APP, ("PASS session bridge:",))
        run([runtime / "godot", *CHECK], runtime, markers)
        run([app_root / "AI First Pri", "--check"], ROOT, markers)
        archive.replace(DIST / name)
        if args.snap:
            pack_snap(folder, version)

    line = f"{digest(DIST / name)}  {name}"
    (DIST / (name + ".sha256")).write_bytes((line + "\n").encode("ascii"))
    print("PASS extracted Linux package", line)


if __name__ == "__main__":
    main()
