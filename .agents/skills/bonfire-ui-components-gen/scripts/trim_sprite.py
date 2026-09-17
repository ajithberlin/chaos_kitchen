#!/usr/bin/env python3
"""Normalize AI-generated component art into game-ready transparent sprites.

Trims transparent margins, optionally snaps faint alpha, and fits the art
onto an exact shared canvas so every state in a component family ends up the
same size (layered bars, button states, and drawer frames require identical
dimensions). Prints the final size as ``WIDTHxHEIGHT`` for manifest use.
"""

import argparse
import sys
from pathlib import Path
from typing import Optional, Tuple

from PIL import Image

RESAMPLE = {
    "lanczos": Image.LANCZOS,
    "nearest": Image.NEAREST,
}


class SpriteError(ValueError):
    """The input image cannot be normalized."""


def parse_size(value: str) -> Tuple[int, int]:
    parts = value.lower().split("x")
    if len(parts) != 2:
        raise argparse.ArgumentTypeError(f"expected WxH, got {value!r}")
    try:
        width, height = int(parts[0]), int(parts[1])
    except ValueError as error:
        raise argparse.ArgumentTypeError(
            f"expected integer WxH, got {value!r}"
        ) from error
    if width <= 0 or height <= 0:
        raise argparse.ArgumentTypeError(f"size must be positive, got {value!r}")
    return width, height


def load_rgba(path: Path) -> Image.Image:
    if not path.is_file():
        raise SpriteError(f"input does not exist: {path}")
    try:
        image = Image.open(path)
    except OSError as error:
        raise SpriteError(f"cannot read image {path}: {error}") from error
    return image.convert("RGBA")


def snap_alpha(image: Image.Image, threshold: int) -> Image.Image:
    """Zero out alpha below threshold; return a copy (threshold 0 = no-op)."""
    if threshold <= 0:
        return image
    rgba = image.copy()
    alpha = rgba.getchannel("A").point(lambda a: 0 if a < threshold else a)
    rgba.putalpha(alpha)
    return rgba


def content_bbox(image: Image.Image) -> Tuple[int, int, int, int]:
    bbox = image.getchannel("A").getbbox()
    if bbox is None:
        raise SpriteError(
            "image is fully transparent; regenerate the asset instead of trimming"
        )
    return bbox


def trim(image: Image.Image, pad: int = 0) -> Image.Image:
    left, top, right, bottom = content_bbox(image)
    if pad > 0:
        left = max(0, left - pad)
        top = max(0, top - pad)
        right = min(image.width, right + pad)
        bottom = min(image.height, bottom + pad)
    return image.crop((left, top, right, bottom))


def fit_canvas(
    image: Image.Image,
    canvas: Tuple[int, int],
    resample: int,
    allow_upscale: bool = False,
) -> Image.Image:
    """Contain-fit the image centered on an exact transparent canvas."""
    canvas_w, canvas_h = canvas
    scale = min(canvas_w / image.width, canvas_h / image.height)
    if not allow_upscale:
        scale = min(scale, 1.0)
    target_w = max(1, round(image.width * scale))
    target_h = max(1, round(image.height * scale))
    resized = (
        image.resize((target_w, target_h), resample)
        if (target_w, target_h) != image.size
        else image
    )
    result = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    result.paste(resized, ((canvas_w - target_w) // 2, (canvas_h - target_h) // 2))
    return result


def normalize_sprite(
    source: Path,
    output: Path,
    canvas: Optional[Tuple[int, int]] = None,
    pad: int = 0,
    alpha_threshold: int = 0,
    resample: int = Image.LANCZOS,
    allow_upscale: bool = False,
    do_trim: bool = True,
) -> Tuple[int, int]:
    image = load_rgba(source)
    image = snap_alpha(image, alpha_threshold)
    if do_trim:
        image = trim(image, pad=pad)
    if canvas is not None:
        image = fit_canvas(image, canvas, resample, allow_upscale=allow_upscale)
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, format="PNG")
    return image.size


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Trim and normalize transparent component art onto a fixed canvas."
    )
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument(
        "--canvas",
        type=parse_size,
        default=None,
        metavar="WxH",
        help="exact output canvas; all states of one family must share it",
    )
    parser.add_argument("--pad", type=int, default=0, help="pixels kept around the trim box")
    parser.add_argument(
        "--alpha-threshold",
        type=int,
        default=0,
        help="zero out alpha below this value (cleans AI halo noise)",
    )
    parser.add_argument(
        "--resample",
        choices=sorted(RESAMPLE),
        default="lanczos",
        help="downscale filter; use nearest for hand-drawn pixel art",
    )
    parser.add_argument(
        "--allow-upscale",
        action="store_true",
        help="permit enlarging art smaller than the canvas",
    )
    parser.add_argument("--no-trim", action="store_true", help="keep the full source frame")
    return parser


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)
    if args.pad < 0:
        print("sprite error: --pad must be nonnegative", file=sys.stderr)
        return 2
    try:
        width, height = normalize_sprite(
            args.input,
            args.output,
            canvas=args.canvas,
            pad=args.pad,
            alpha_threshold=args.alpha_threshold,
            resample=RESAMPLE[args.resample],
            allow_upscale=args.allow_upscale,
            do_trim=not args.no_trim,
        )
    except SpriteError as error:
        print(f"sprite error: {error}", file=sys.stderr)
        return 2
    print(f"{width}x{height}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
