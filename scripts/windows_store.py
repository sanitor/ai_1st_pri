"""Microsoft Store packaging. Partner Center signs the uploaded MSIX."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import xml.etree.ElementTree as ET

MANIFEST = Path(__file__).resolve().parents[1] / "apps/desktop/windows/store/AppxManifest.xml"


def version():
    identity = ET.parse(MANIFEST).find("{*}Identity")
    parts = identity.attrib["Version"].split(".")
    if len(parts) != 4 or parts[-1] != "0" or not all(0 <= int(n) <= 65535 for n in parts):
        raise ValueError("Store package version must be MAJOR.MINOR.BUILD.0")
    return ".".join(parts[:3])


def prepare(folder):
    runtime = folder / "runtime"
    shutil.rmtree(runtime / "updates")
    (runtime / "microsoft-store").touch()
    (folder / "README.txt").unlink()  # Contains portable ZIP installation instructions.
    shutil.copyfile(MANIFEST, folder / "AppxManifest.xml")


def pack(folder, dist, run):
    sdk = Path(os.environ["ProgramFiles(x86)"]) / "Windows Kits/10/bin"
    tool = max(sdk.glob("10.0.*/x64/makeappx.exe"),
               key=lambda p: tuple(map(int, p.parents[1].name.split("."))))
    dest = dist / f"AI-First-Pri-{version()}.0-x64.msix"
    unpacked = folder.parent / "unpacked"
    package = folder.parent / dest.name
    subprocess.run([tool, "pack", "/d", folder, "/p", package], check=True)
    subprocess.run([tool, "unpack", "/p", package, "/d", unpacked], check=True)
    for file in folder.rglob("*"):
        if file.is_file() and file.read_bytes() != (unpacked / file.relative_to(folder)).read_bytes():
            raise ValueError(f"MSIX content mismatch: {file}")
    if (unpacked / "runtime/updates").exists() or list(unpacked.rglob("Update.exe")):
        raise ValueError("External updater inside Microsoft Store package")
    run([unpacked / "AI First Pri.exe", "--check"], unpacked)
    package.replace(dest)
    with dest.open("rb") as stream:
        checksum = hashlib.file_digest(stream, "sha256").hexdigest()
    dest.with_suffix(".msix.sha256").write_text(f"{checksum}  {dest.name}\n", encoding="ascii")
    print("PASS unpacked Microsoft Store package", dest.name, checksum)
