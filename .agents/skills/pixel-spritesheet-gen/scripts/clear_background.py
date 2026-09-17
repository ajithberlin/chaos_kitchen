#!/usr/bin/env python3
"""Convert a generated image to a real transparent RGBA PNG.

Alpha-native PNGs are preserved. Opaque fallback images are cleared by a
border-connected color key, so a flat #00FF00 green or #FF00FF magenta
background becomes alpha==0 without deleting similarly colored enclosed art.

Usage:
    python3 clear_background.py input.png output.png
    python3 clear_background.py input.png output.png --key 255,0,255
    python3 clear_background.py input.png output.png --mode key --tol 45
"""
import argparse

import numpy as np
from PIL import Image
from scipy import ndimage


def has_alpha_background(rgba: np.ndarray) -> bool:
    """Return True when most image-border pixels are alpha-zero."""
    h, w = rgba.shape[:2]
    s = max(1, min(20, h, w))
    corners = np.concatenate([
        rgba[:s, :s, 3].ravel(), rgba[:s, -s:, 3].ravel(),
        rgba[-s:, :s, 3].ravel(), rgba[-s:, -s:, 3].ravel(),
    ])
    return bool((corners <= 10).mean() >= 0.75)


def sample_key(rgb: np.ndarray) -> np.ndarray:
    h, w = rgb.shape[:2]
    s = max(1, min(20, h, w))
    border = np.concatenate([
        rgb[:s, :].reshape(-1, 3), rgb[-s:, :].reshape(-1, 3),
        rgb[:, :s].reshape(-1, 3), rgb[:, -s:].reshape(-1, 3),
    ])
    return np.median(border, axis=0)


def border_connected_key(rgb: np.ndarray, key: np.ndarray, tol: int) -> np.ndarray:
    """Return the key-colored pixels connected to the image border."""
    distance = np.abs(rgb.astype(int) - key.astype(int)).sum(axis=2)
    candidates = distance <= tol
    seed = np.zeros_like(candidates)
    seed[0, :] = candidates[0, :]
    seed[-1, :] = candidates[-1, :]
    seed[:, 0] = candidates[:, 0]
    seed[:, -1] = candidates[:, -1]
    structure = ndimage.generate_binary_structure(2, 1)
    return ndimage.binary_propagation(seed, structure=structure, mask=candidates)


def clear(input_path: str, output_path: str, mode: str = "auto",
          requested_key=None, tol: int = 45) -> str:
    source = np.asarray(Image.open(input_path).convert("RGBA"))
    if mode == "alpha" or (mode == "auto" and has_alpha_background(source)):
        out = source.copy()
        out[out[..., 3] <= 10] = (0, 0, 0, 0)
        chosen = "alpha"
    else:
        rgb = source[..., :3]
        key = (np.array([int(v) for v in requested_key.split(",")])
               if requested_key else sample_key(rgb))
        bg = border_connected_key(rgb, key, tol)
        out = np.dstack([rgb, np.where(bg, 0, 255).astype(np.uint8)])
        # Remove color spill only on the first opaque edge around the keyed
        # border. This protects green or magenta pixels used by the subject.
        edge = (~bg) & ndimage.binary_dilation(bg, iterations=1)
        r, g, b = (rgb[..., 0].astype(int), rgb[..., 1].astype(int),
                   rgb[..., 2].astype(int))
        if key[1] > key[0] + 40 and key[1] > key[2] + 40:
            spill = edge & (g > r) & (g > b)
            out[..., 1] = np.where(spill, np.maximum(r, b), out[..., 1])
        elif key[0] > key[1] + 40 and key[2] > key[1] + 40:
            spill = edge & (r > g) & (b > g)
            out[..., 0] = np.where(spill, np.minimum(g, b), out[..., 0])
            out[..., 2] = np.where(spill, np.minimum(g, r), out[..., 2])
        chosen = f"key {key.astype(int).tolist()}"

    out[out[..., 3] == 0, :3] = 0
    Image.fromarray(out).save(output_path)
    return chosen


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("--mode", choices=("auto", "alpha", "key"), default="auto")
    ap.add_argument("--key", help="R,G,B fallback key (green or magenta supported)")
    ap.add_argument("--tol", type=int, default=45,
                    help="per-channel RGB L1 key tolerance")
    args = ap.parse_args()
    chosen = clear(args.input, args.output, args.mode, args.key, args.tol)
    print(f"mode={chosen} -> {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
