#!/usr/bin/env python3
"""Composite a reviewed local-generation result without touching source pixels."""
from __future__ import annotations

import argparse
from pathlib import Path
from PIL import Image


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--generated", type=Path, required=True)
    parser.add_argument("--mask", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    source = Image.open(args.source).convert("RGBA")
    generated = Image.open(args.generated).convert("RGBA").resize(source.size)
    mask = Image.open(args.mask).convert("L")
    if generated.size != source.size or mask.size != source.size:
        raise SystemExit("source, generated and mask must have identical dimensions")
    result = source.copy()
    result.paste(generated, (0, 0), mask)
    result.save(args.output, optimize=True)


if __name__ == "__main__":
    main()
