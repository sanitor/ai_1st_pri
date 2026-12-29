"""Wrap tested desktop output using vpk 1.2.161. No signing key on build runners."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "apps/desktop"
TARGET = {"darwin": "macos-arm64", "win32": "windows-x64", "linux": "linux-x64"}[sys.platform]


def run(*args, **kw):
    subprocess.run(args, check=True, **kw)


def digest(stream):
    value = hashlib.sha256()
    for data in iter(lambda: stream.read(1024*1024), b""):
        value.update(data)
    return value.hexdigest()


def spec(file):
    with file.open("rb") as stream:
        return {"size": file.stat().st_size, "sha256": digest(stream)}


def same_contents(original, rebuilt):
    with ZipFile(original) as a, ZipFile(rebuilt) as b:
        if sorted(a.namelist()) != sorted(b.namelist()):
            return False
        for name in a.namelist():
            if a.getinfo(name).external_attr >> 16 != b.getinfo(name).external_attr >> 16:
                return False
            with a.open(name) as x, b.open(name) as y:
                if digest(x) != digest(y):
                    return False
    return True


def package(dist, version, base):
    prefix = "AI-First-Pri-v" + version
    name = "AI First Pri"
    out = dist / "updates"
    out.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dist) as tmp:
        temp = Path(tmp)
        stage, releases = temp/"app", temp/"releases"
        releases.mkdir()
        if base:
            shutil.copy2(base, releases)
        if sys.platform == "darwin":
            stage = dist / (name+".app")
            options = ["--signAppIdentity", "-", "--noInst"]
        elif sys.platform == "win32":
            with ZipFile(dist/(prefix+"-Windows-x64.zip")) as z:
                z.extractall(stage)
            name += ".exe"
            # Launcher.cs handles the fast Velopack callbacks directly.
            options = ["--skipVeloAppCheck","--noInst","-r","win-x64"]
        else:
            with tarfile.open(dist/(prefix+"-Linux-x64.tar.gz")) as archive:
                archive.extractall(temp,filter="data")
            stage = temp/"AI-First-Pri"
            (stage/name).rename(stage/"ai-first-pri")
            name = "ai-first-pri"
            run("rsvg-convert","-w","256","-h","256","-o",temp/"icon.png", APP/"classroom.svg")
            options = ["--icon",temp/"icon.png","--categories","Utility","-r","linux-x64"]
        run("vpk","pack","-u","AIFirstPri","-v",version,"--packTitle","AI First Pri",
            "--mainExe",name,"-c",TARGET,"-p",stage,"-o",releases,*options)
        stem = f"AIFirstPri-{version}-{TARGET}"
        full = releases/(stem+"-full.nupkg")
        manifest = dict(schema=1,app="AIFirstPri",version=version,target=TARGET,channel="beta")
        if sys.platform == "darwin":
            run("ditto","-x","-k",next(releases.glob("*Portable.zip")),temp/"wrapped")
            bundle = temp/"wrapped"/stage.name
            run("codesign","--verify","--deep","--strict",bundle)
            run(bundle/"Contents/MacOS"/name,"--check")
            updater = bundle/"Contents/MacOS/UpdateMac"
            run("ditto",bundle,dist/"update-app"/stage.name)
        elif sys.platform == "win32":
            portable = next(releases.glob("*Portable.zip"))
            with ZipFile(portable) as z:
                z.extractall(temp/"portable")
            updater = temp/"portable/Update.exe"
            run(temp/"portable/current"/name,"--check",timeout=90)
            shutil.copy2(portable, out/(prefix+"-Windows-x64-Portable.zip"))
        else:
            image = next(releases.glob("*.AppImage"))
            image.chmod(0o755)
            run(image,"--appimage-extract",cwd=temp,stdout=subprocess.DEVNULL)
            updater = temp/"squashfs-root/usr/bin/UpdateNix"
            run(temp/"squashfs-root/usr/bin"/name,"--check",timeout=90)
            shutil.copy2(image,out/(prefix+"-Linux-x64.AppImage"))
        if not updater.is_file():
            raise RuntimeError("Velopack updater missing from portable build")
        delta = releases/(stem+"-delta.nupkg")
        if base and delta.exists() and delta.stat().st_size < full.stat().st_size:
            # The native patcher can produce different ZIP bytes than vpk.
            # Verify every entry, then publish its deterministic result as the
            # next canonical full package, so consecutive patches share a base.
            rebuilt = temp/"rebuilt.nupkg"
            try:
                run(updater,"patch","--old",base,"--delta",delta,"--output",rebuilt,timeout=120)
                if not same_contents(full,rebuilt):
                    raise ValueError("Rebuilt package differs from original")
            except (subprocess.SubprocessError, BadZipFile, OSError, ValueError) as error:
                print(f"::warning::Skipping unverified delta, using original full package. {error}")
            else:
                shutil.copy2(delta,out/delta.name)
                manifest.update(base=base.name.split("-")[1],baseHash=spec(base)["sha256"],delta=spec(delta))
                shutil.copyfile(rebuilt,full)
        manifest["full"] = spec(full)
        shutil.copy2(full,out/full.name)
        (out/f"update-{TARGET}.json").write_text(json.dumps(manifest),encoding="utf8")


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--dist",type=Path,default=ROOT/"dist")
    args.add_argument("--version", default=(ROOT/"VERSION").read_text().strip())
    args.add_argument("--base",type=Path)
    opts = args.parse_args()
    base = opts.base
    if not base and os.getenv("GITHUB_REF_TYPE") == "tag" and (APP/"updates/public.pem").exists():
        # Only the preceding verification step promotes a download from .partial.
        base = next((opts.dist/"base").glob(f"*-{TARGET}-full.nupkg"),None)
    package(opts.dist.resolve(),opts.version,base.resolve() if base else None)
