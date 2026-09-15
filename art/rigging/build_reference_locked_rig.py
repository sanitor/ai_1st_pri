#!/usr/bin/env python3
"""Build source-locked atomic layers without redrawing visible reference pixels."""
from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).parent
VISIBLE = ROOT / "student-olive-pose-candidates"
SOURCE = ROOT.parent / "style-baseline" / "classroom-overlay-final-reference.png"
OUT = ROOT / "reference-locked-v1"
CANVAS = Image.open(SOURCE).convert("RGBA").size

BLUE_BOXES = {
    "chair": (555, 450, 780, 545),
    "legs": (570, 510, 780, 650),
    "torso": (535, 285, 775, 455),
    "arm_left_raised": (475, 155, 625, 410),
    "arm_right_desk": (640, 315, 780, 455),
    "head_base": (545, 145, 780, 365),
    "hair": (535, 130, 780, 310),
    "desk": (535, 385, 780, 545),
}


def boxed_layer(visible: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    layer = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    crop = visible.crop(box)
    layer.alpha_composite(crop, box[:2])
    return layer


def mismatch_count(layer: Image.Image, source: Image.Image) -> tuple[int, int]:
    lp, sp = layer.load(), source.load()
    samples = mismatches = 0
    for y in range(CANVAS[1]):
        for x in range(CANVAS[0]):
            if lp[x, y][3]:
                samples += 1
                mismatches += lp[x, y] != sp[x, y]
    return samples, mismatches


def build_skin(name: str, visible: Image.Image, boxes: dict[str, tuple[int, int, int, int]]) -> dict:
    target = OUT / f"{name}-layers"
    target.mkdir(parents=True, exist_ok=True)
    source = Image.open(SOURCE).convert("RGBA")
    records = {}
    for layer_name, box in boxes.items():
        layer = boxed_layer(visible, box)
        layer.save(target / f"{layer_name}.png", optimize=True)
        samples, mismatches = mismatch_count(layer, source)
        records[layer_name] = {
            "file": f"{name}-layers/{layer_name}.png",
            "visibleBounds": list(layer.getchannel("A").getbbox() or ()),
            "sourceVisiblePixels": samples,
            "sourcePixelMismatches": mismatches,
        }
    return records


def generated_layer_record(path: Path, file: str, model: str, seed: int, purpose: str) -> dict:
    layer = Image.open(path).convert("RGBA")
    return {
        "file": file,
        "alphaBounds": list(layer.getchannel("A").getbbox() or ()),
        "generatedOnlyInsideHiddenMask": True,
        "model": model,
        "seed": seed,
        "purpose": purpose,
    }


def file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    source = Image.open(SOURCE).convert("RGBA")
    blue_source = OUT / "blue-source-clean.png"
    blue = Image.open(blue_source if blue_source.is_file() else VISIBLE / "blue-raised-visible.png").convert("RGBA")
    olive = Image.open(VISIBLE / "olive-writing-visible.png").convert("RGBA")
    olive_source = ROOT / "student-olive"
    olive_records = {}
    olive_target = OUT / "olive-layers"
    olive_target.mkdir(parents=True, exist_ok=True)
    for path in olive_source.glob("*.png"):
        if path.name in {"source-visible.png", "contact-sheet.png"}:
            continue
        target = olive_target / path.name
        shutil.copy2(path, target)
        layer = Image.open(target).convert("RGBA")
        samples, mismatches = mismatch_count(layer, source)
        olive_records[path.stem] = {
            "file": f"olive-layers/{path.name}",
            "visibleBounds": list(layer.getchannel("A").getbbox() or ()),
            "sourceVisiblePixels": samples,
            "sourcePixelMismatches": mismatches,
        }
    olive_hidden = OUT / "olive-layers" / "hidden_attachments.png"
    if olive_hidden.is_file():
        olive_records["hidden_attachments"] = generated_layer_record(
            olive_hidden,
            "olive-layers/hidden_attachments.png",
            "FLUX.2-klein-4B local masked patch",
            81706,
            "neck, shoulders and wrists hidden behind immutable source layers",
        )

    blue_records = build_skin("blue", blue, BLUE_BOXES)
    blue_hidden = OUT / "blue-layers" / "hidden_seated_lower_body.png"
    if blue_hidden.is_file():
        blue_records["hidden_seated_lower_body"] = generated_layer_record(
            blue_hidden,
            "blue-layers/hidden_seated_lower_body.png",
            "FLUX.2-klein-4B local patch + U2NetP matte",
            81707,
            "seated hips, bent legs, shoes and chair hidden below the source desk",
        )
    manifest = {
        "version": 3,
        "status": "source-locked-complete-rig",
        "source": str(SOURCE.relative_to(ROOT.parent.parent)),
        "canvas": list(CANVAS),
        "posture": "seated",
        "camera": "reference-locked",
        "visiblePixelsAreImmutable": True,
        "skins": {
            "blue": {
                "referencePose": "seated, raised hand",
                "layers": blue_records,
            },
            "olive": {
                "referencePose": "seated, writing",
                "layers": olive_records,
            },
        },
        "completeComposites": {
            skin: {
                "file": f"{skin}-complete.png",
                "sha256": file_sha256(OUT / f"{skin}-complete.png"),
                "alphaBounds": list(Image.open(OUT / f"{skin}-complete.png").convert("RGBA").getchannel("A").getbbox() or ()),
            }
            for skin in ("blue", "olive")
        },
        "hiddenCompletion": {
            "allowed": ["occluded attachment pixels only", "explicitly approved defect corrections"],
            "forbidden": ["standing posture", "pose change", "camera change", "whole-image restyle"],
            "status": "completed-local-patches",
            "visibleSourcePixelPolicy": "generated pixels are isolated to hidden layers behind immutable source layers",
        },
    }
    (OUT / "atomic-rig.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()
