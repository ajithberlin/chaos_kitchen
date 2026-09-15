#!/usr/bin/env python3
"""Generate procedural 32px base tiles (ground/street layer fillers).

AI map renders are layout REFERENCES, not tile sources: their streets/cars/text
make bad tiles. These procedural tiles give a clean, seamless base layer that
matches a muted pixel-city palette. Extracted objects (extract_objects.py) are
stamped on top.

Best-practice features baked in:
- 32x32 base grid (modern top-down standard); pass --cell for other sizes.
- Restricted palette: cool, DESATURATED ground/street tiles so vibrant,
  saturated objects and characters stand out.
- Seamless interconnectivity: noise is spatially independent and line/wave
  patterns wrap on the modulo of the cell, so any tile abuts any copy of
  itself cleanly.
- VARIATIONS: --variants N emits N slight variants of the repeating center
  tiles (grass/asphalt/sand/water/sidewalk) so large fields don't show an
  obvious grid. Recommended 2-5.
- TRANSITION tiles: soft borders where two materials meet
  (grass<->sand, sand<->water) so edges aren't hard grid lines.

Usage:
  python3 procedural_tiles.py --out-dir tiles/ [--cell 32] [--seed 7]
                              [--variants 3]
Writes base tiles: asphalt.png sidewalk.png curb_h.png road_h.png road_v.png
  zebra_h.png rail_h.png rail_v.png grass.png water.png sand.png
Variants (when --variants>1): grass_v2.png asphalt_v2.png ... (v2..vN)
Transitions: grass_sand.png sand_water.png (plus rotations _r90/_r180/_r270)
"""
import argparse
import numpy as np
from PIL import Image


# ---- Center/base tile fields (the "variation" materials) -------------------

def noise_tile(rng, base, sigma, size):
    n = rng.normal(0, sigma, (size, size, 1))
    arr = np.clip(np.array(base, dtype=np.float32) + n, 0, 255).astype(np.uint8)
    return np.broadcast_to(arr, (size, size, 3)).copy() if arr.shape[2] == 1 else arr


def speckle(rng, arr, colors, count, size):
    for _ in range(count):
        y, x = rng.integers(0, size, 2)
        arr[y, x] = colors[rng.integers(0, len(colors))]
    return arr


def grass_field(rng, size):
    g = noise_tile(rng, (74, 112, 68), 6, size)          # cool, desaturated green
    return speckle(rng, g, [(92, 132, 82), (60, 96, 56)], max(8, size * size // 47), size)


def asphalt_field(rng, size):
    a = noise_tile(rng, (58, 58, 62), 4, size)
    return speckle(rng, a, [(75, 75, 80), (45, 45, 48)], max(6, size * size // 73), size)


def sand_field(rng, size):
    t = noise_tile(rng, (186, 168, 130), 5, size)
    return speckle(rng, t, [(200, 184, 148), (170, 152, 116)], max(8, size * size // 57), size)


def water_field(rng, size):
    w = noise_tile(rng, (52, 86, 110), 3, size)          # cool blue, low sat
    for y in range(4, size, max(6, size // 3)):
        xs = (np.arange(size) + y) % size
        w[y, xs < size // 2] = (70, 106, 132)
    return w


def sidewalk_field(rng, size):
    s = noise_tile(rng, (128, 126, 120), 3, size)        # neutral grey pavers
    step = max(2, size // 2)
    s[::step, :] = (105, 103, 98)
    s[:, ::step] = (105, 103, 98)
    return s


# materials that benefit from small variations to break grid repetition
VARIANT_MATERIALS = {
    "grass": grass_field,
    "asphalt": asphalt_field,
    "sand": sand_field,
    "water": water_field,
    "sidewalk": sidewalk_field,
}


# ---- Transition tiles ------------------------------------------------------

def _diagonal_transition(a, b, size, feather=None):
    """Blend field `a` (top-left) into field `b` (bottom-right) across the
    anti-diagonal with a small dithered feather so the seam isn't a hard line.
    Returns a tile that, placed on an `a` field, reads as an `a`->`b` corner."""
    feather = feather if feather is not None else max(2, size // 8)
    yy, xx = np.mgrid[0:size, 0:size]
    d = (xx + yy) - (size - 1)                     # <0 => a side, >0 => b side
    out = a.copy()
    # ordered dither threshold so the boundary band mixes both materials
    bayer = (((xx * 7 + yy * 13) % (2 * feather)) - feather)
    take_b = d + bayer >= 0
    out[take_b] = b[take_b]
    return out.astype(np.uint8)


def make_transitions(rng, size):
    """A minimal, extensible transition set. Each is emitted with 90-degree
    rotations so all four corner orientations exist."""
    grass = grass_field(rng, size)
    sand = sand_field(rng, size)
    water = water_field(rng, size)
    T = {}
    for name, a, b in [("grass_sand", grass, sand), ("sand_water", sand, water)]:
        base = _diagonal_transition(a, b, size)
        T[name] = base
        T[f"{name}_r90"] = np.ascontiguousarray(np.rot90(base, -1))
        T[f"{name}_r180"] = np.ascontiguousarray(np.rot90(base, -2))
        T[f"{name}_r270"] = np.ascontiguousarray(np.rot90(base, -3))
    return T


# ---- Full tile set ---------------------------------------------------------

def make_tiles(size, seed, variants=1):
    rng = np.random.default_rng(seed)
    T = {}

    # base variant materials (v1 keeps the bare name; v2..vN get suffixes)
    for name, fn in VARIANT_MATERIALS.items():
        for v in range(1, max(1, variants) + 1):
            key = name if v == 1 else f"{name}_v{v}"
            T[key] = fn(rng, size)

    # curb: sidewalk over asphalt (uses the v1 fields)
    c = T["sidewalk"].copy()
    c[size // 2:] = T["asphalt"][size // 2:]
    c[size // 2 - 1:size // 2 + 1, :] = (95, 93, 88)
    T["curb_h"] = c

    # road_h: dashed center line
    r = T["asphalt"].copy()
    dash = max(3, size // 6)
    for x in range(size // 8, size, max(4, size // 4)):
        r[size // 2 - 1:size // 2 + 1, x:x + dash] = (190, 170, 90)
    T["road_h"] = r
    T["road_v"] = np.ascontiguousarray(np.rot90(r, -1))

    # zebra_h crossing
    z = T["asphalt"].copy()
    band = max(2, size // 8)
    for y in range(2, size - 2, band * 2):
        z[y:y + band, 4:size - 4] = (205, 205, 200)
    T["zebra_h"] = z

    # rail bed (gravel) with ties + steel rails
    b = noise_tile(rng, (96, 84, 70), 5, size)
    for y in range(size // 5, size, max(4, size // 3)):
        b[y:y + max(2, size // 16), :] = (70, 58, 46)
    for x in (size // 4, 3 * size // 4):
        b[:, x:x + max(2, size // 16)] = (150, 150, 155)
    T["rail_h"] = b
    T["rail_v"] = np.ascontiguousarray(np.rot90(b, -1))

    # transition tiles
    T.update(make_transitions(rng, size))
    return T


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", required=True)
    p.add_argument("--cell", type=int, default=32)
    p.add_argument("--seed", type=int, default=7)
    p.add_argument("--variants", type=int, default=1,
                   help="slight variants per center material (grass/asphalt/"
                        "sand/water/sidewalk) to break grid repetition; 2-5")
    a = p.parse_args()
    import os
    os.makedirs(a.out_dir, exist_ok=True)
    for name, arr in make_tiles(a.cell, a.seed, a.variants).items():
        Image.fromarray(arr, "RGB").save(f"{a.out_dir}/{name}.png")
        print(f"  {name}.png")


if __name__ == "__main__":
    main()
