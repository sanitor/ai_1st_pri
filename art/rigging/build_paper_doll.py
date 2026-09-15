#!/usr/bin/env python3
"""Build a paper-doll rig from explicitly approved atomic RGBA layers.

This builder never infers a layer from a rectangular crop. Every required input must
already contain exactly one semantic part on the shared transparent canvas. AI output
is allowed only as a reviewed upstream source for those atomic layers.
"""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

CANVAS = (1024, 1536)
REQUIRED = (
    "chair",
    "legs",
    "torso",
    "arm_right",
    "arm_left_desk",
    "arm_left_raised",
    "head_base",
    "face_eyes_open",
    "face_eyes_closed",
    "face_eyebrows",
    "face_mouth",
    "desk",
    "laptop",
)
EXPRESSION_LAYERS = {
    "face_eyes_open",
    "face_eyes_closed",
    "face_eyebrows",
    "face_mouth",
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--layers", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--flutter-assets", type=Path)
    return parser.parse_args()


def load_layer(root: Path, name: str) -> Image.Image:
    path = root / f"{name}.png"
    if not path.is_file():
        raise SystemExit(f"missing atomic layer: {path}")
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise SystemExit(f"{name} must be {CANVAS}, got {image.size}")
    if image.getchannel("A").getbbox() is None:
        raise SystemExit(f"{name} is empty")
    return image


def alpha_overlap(first: Image.Image, second: Image.Image) -> int:
    overlap = ImageChops.multiply(first.getchannel("A"), second.getchannel("A"))
    return sum(1 for value in overlap.getdata() if value)


def validate(layers: dict[str, Image.Image]) -> None:
    if alpha_overlap(layers["face_eyes_open"], layers["face_eyes_closed"]):
        raise SystemExit("open and closed eye layers overlap; expressions must be exclusive")
    for name in EXPRESSION_LAYERS:
        if alpha_overlap(layers["head_base"], layers[name]):
            raise SystemExit(f"head_base contains pixels beneath {name}; use a featureless base")


def checker(size: tuple[int, int]) -> Image.Image:
    result = Image.new("RGBA", size, (238, 238, 238, 255))
    draw = ImageDraw.Draw(result)
    for y in range(0, size[1], 24):
        for x in range(0, size[0], 24):
            if (x // 24 + y // 24) % 2:
                draw.rectangle((x, y, x + 23, y + 23), fill=(210, 210, 210, 255))
    return result


def write_contact_sheet(layers: dict[str, Image.Image], output: Path) -> None:
    width, cell_height = 900, 360
    sheet = Image.new("RGB", (width, cell_height * ((len(layers) + 2) // 3)), "#252525")
    draw = ImageDraw.Draw(sheet)
    for index, (name, image) in enumerate(layers.items()):
        column, row = index % 3, index // 3
        cell = checker((280, 300))
        crop = image.crop(image.getchannel("A").getbbox())
        crop.thumbnail((260, 260), Image.Resampling.LANCZOS)
        cell.alpha_composite(crop, ((280 - crop.width) // 2, (300 - crop.height) // 2))
        x, y = column * 300, row * cell_height
        sheet.paste(cell.convert("RGB"), (x + 10, y + 40))
        draw.text((x + 12, y + 12), name, fill="white")
    sheet.save(output, optimize=True)


def main() -> None:
    args = parse_args()
    layers = {name: load_layer(args.layers, name) for name in REQUIRED}
    validate(layers)

    output = args.output
    layers_dir = output / "layers"
    layers_dir.mkdir(parents=True, exist_ok=True)
    for old in layers_dir.glob("*.png"):
        old.unlink()
    for name, image in layers.items():
        image.save(layers_dir / f"{name}.png", optimize=True)
    write_contact_sheet(layers, output / "contact-sheet.png")

    quality = {
        "canvas": list(CANVAS),
        "source": "approved atomic layers",
        "layers": {
            name: {"alphaBounds": list(image.getchannel("A").getbbox() or ()), "nonEmpty": True}
            for name, image in layers.items()
        },
        "checks": {
            "openClosedEyesExclusive": True,
            "headBaseFeaturelessUnderExpressionMasks": True,
            "boxCropExtraction": False,
        },
    }
    (output / "quality.json").write_text(json.dumps(quality, indent=2) + "\n")

    if args.flutter_assets:
        args.flutter_assets.mkdir(parents=True, exist_ok=True)
        for old in args.flutter_assets.glob("*.png"):
            old.unlink()
        for path in layers_dir.glob("*.png"):
            shutil.copy2(path, args.flutter_assets / path.name)


if __name__ == "__main__":
    main()
