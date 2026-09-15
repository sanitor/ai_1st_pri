#!/usr/bin/env python3
"""Build reviewed full-pose character skins from AI-completed pose candidates.

The approved visual baseline contains two different students: a blue raised-hand
student and an olive writing student. This builder preserves them as separate skins.
It never combines their identities and never box-crops semantic furniture layers.
"""
from __future__ import annotations

import argparse
import json
import shutil
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw

CANVAS = (1024, 1536)
POSES = ("idle", "working", "waiting_user", "completed", "failed")
SKINS = ("blue", "olive")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--blue-raised", type=Path, required=True)
    parser.add_argument("--olive-writing", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--flutter-assets", type=Path)
    return parser.parse_args()


def largest_foreground(image: Image.Image) -> Image.Image:
    rgb = image.convert("RGB")
    width, height = rgb.size
    pixels = rgb.load()
    background = Image.new("L", rgb.size, 0)
    mask = background.load()
    queue = deque()
    for x in range(width):
        queue.extend(((x, 0), (x, height - 1)))
    for y in range(height):
        queue.extend(((0, y), (width - 1, y)))

    while queue:
        x, y = queue.popleft()
        if mask[x, y]:
            continue
        red, green, blue = pixels[x, y]
        if min(red, green, blue) < 205 or max(red, green, blue) - min(red, green, blue) > 35:
            continue
        mask[x, y] = 255
        if x:
            queue.append((x - 1, y))
        if x + 1 < width:
            queue.append((x + 1, y))
        if y:
            queue.append((x, y - 1))
        if y + 1 < height:
            queue.append((x, y + 1))

    alpha = background.point(lambda value: 0 if value else 255)
    result = rgb.convert("RGBA")
    result.putalpha(alpha)
    return result


def on_canvas(image: Image.Image) -> Image.Image:
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise SystemExit("pose candidate has no foreground")
    sprite = image.crop(bounds)
    sprite.thumbnail((760, 1320), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    canvas.alpha_composite(sprite, ((CANVAS[0] - sprite.width) // 2, CANVAS[1] - sprite.height - 42))
    return canvas


def pose_variant(base: Image.Image, pose: str) -> Image.Image:
    if pose != "failed":
        return base.copy()
    # Full-pose fallback: retain one coherent expression instead of overlaying
    # open and closed eye crops. Failed-state distinction is handled by motion.
    return base.copy()


def checker(size: tuple[int, int]) -> Image.Image:
    result = Image.new("RGBA", size, (238, 238, 238, 255))
    draw = ImageDraw.Draw(result)
    for y in range(0, size[1], 24):
        for x in range(0, size[0], 24):
            if (x // 24 + y // 24) % 2:
                draw.rectangle((x, y, x + 23, y + 23), fill=(210, 210, 210, 255))
    return result


def write_contact_sheet(poses: dict[str, Image.Image], output: Path) -> None:
    sheet = Image.new("RGB", (900, 720), "#252525")
    draw = ImageDraw.Draw(sheet)
    for index, (name, image) in enumerate(poses.items()):
        cell = checker((280, 300))
        crop = image.crop(image.getchannel("A").getbbox())
        crop.thumbnail((260, 280), Image.Resampling.LANCZOS)
        cell.alpha_composite(crop, ((280 - crop.width) // 2, (300 - crop.height) // 2))
        x, y = (index % 3) * 300, (index // 3) * 360
        sheet.paste(cell.convert("RGB"), (x + 10, y + 40))
        draw.text((x + 12, y + 12), name, fill="white")
    sheet.save(output, optimize=True)


def main() -> None:
    args = parse_args()
    sources = {
        "blue": on_canvas(largest_foreground(Image.open(args.blue_raised))),
        "olive": on_canvas(largest_foreground(Image.open(args.olive_writing))),
    }
    output = args.output
    output.mkdir(parents=True, exist_ok=True)
    quality: dict[str, object] = {"canvas": list(CANVAS), "skins": {}}

    for skin, base in sources.items():
        skin_dir = output / skin
        skin_dir.mkdir(parents=True, exist_ok=True)
        poses = {pose: pose_variant(base, pose) for pose in POSES}
        for pose, image in poses.items():
            image.save(skin_dir / f"{pose}.png", optimize=True)
        write_contact_sheet(poses, output / f"{skin}-contact-sheet.png")
        quality["skins"][skin] = {
            pose: {"alphaBounds": list(image.getchannel("A").getbbox() or ())}
            for pose, image in poses.items()
        }

    (output / "quality.json").write_text(json.dumps(quality, indent=2) + "\n")
    if args.flutter_assets:
        if args.flutter_assets.exists():
            shutil.rmtree(args.flutter_assets)
        shutil.copytree(output, args.flutter_assets)


if __name__ == "__main__":
    main()
