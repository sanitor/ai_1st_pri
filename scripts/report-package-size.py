"""Record the download and extracted payload sizes of the primary CI artifacts."""
import os
from pathlib import Path
import tarfile
import zipfile

DIST = Path(__file__).resolve().parents[1] / "dist"


def payload_size(artifact):
    if artifact.suffix == ".dmg":
        bundle = artifact.parent / "update-app/AI First Pri.app"
        if not bundle.is_dir():
            raise FileNotFoundError(bundle)
        return sum(p.stat().st_size for p in bundle.rglob("*") if p.is_file() and not p.is_symlink())
    if artifact.suffix == ".zip":
        with zipfile.ZipFile(artifact) as archive:
            return sum(entry.file_size for entry in archive.infolist() if not entry.is_dir())
    with tarfile.open(artifact, "r:gz") as archive:
        return sum(entry.size for entry in archive if entry.isfile())


def report(artifact):
    size = payload_size(artifact)
    if not size:
        raise ValueError(f"Empty payload: {artifact}")
    return f"| {artifact.name} | {artifact.stat().st_size / 1e6:.2f} | {size / 1e6:.2f} |"


if __name__ == "__main__":
    version = (DIST.parent / "VERSION").read_text().strip()
    files = sorted(p for p in DIST.glob(f"AI-First-Pri-v{version}-*")
                   if p.name.endswith((".zip", ".tar.gz", ".dmg")))
    if not files:
        raise SystemExit("No desktop package to measure")
    lines = ["", "### Desktop package sizes", "", "| Package | Download MB | Payload MB |",
             "| --- | ---: | ---: |", *map(report, files), ""]
    summary = "\n".join(lines)
    print(summary)
    if "GITHUB_STEP_SUMMARY" in os.environ:
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as out:
            print(summary, file=out)
