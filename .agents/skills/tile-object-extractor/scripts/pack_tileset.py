#!/usr/bin/env python3
"""Pack 32px tiles + multi-cell object PNGs into a single Tiled-compatible tileset.

Every input image must have dimensions that are multiples of --cell (32).
Each image occupies a slot of (w/cell) x (h/cell) cells. Slots are packed
left-to-right into rows of --cols cells. Output: tileset PNG + JSON gid map.

Tiled gid convention: gid = 1 + row*cols + col (1-based; 0 = empty).
Objects taller than 1 cell are anchored by their BOTTOM-LEFT cell in Tiled
(objects y = (row+h)*cell, height = h*cell) -- see references/tiled-conventions.md.

Power-of-two: modern engines compress/upload textures best when the atlas is a
power-of-two square (128/256/512/1024...). --pow2 (default on) pads the packed
sheet up to the next power-of-two on BOTH axes with transparent pixels. The gid
grid is unchanged (columns stay = --cols); only trailing empty space is added,
so gids and the map stay valid. Use --no-pow2 to keep the tight packing.

Usage:
  python3 pack_tileset.py --in-dir tiles/ --out tileset.png --map gid_map.json \
      [--cell 32] [--cols 16] [--no-pow2]
"""
import argparse
import json
import os
from PIL import Image


def next_pow2(n):
    p = 1
    while p < n:
        p <<= 1
    return p


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--in-dir", required=True, help="dir of cell-aligned PNGs")
    p.add_argument("--out", required=True, help="tileset PNG path")
    p.add_argument("--map", required=True, help="gid map JSON path")
    p.add_argument("--cell", type=int, default=32)
    p.add_argument("--cols", type=int, default=16)
    p.add_argument("--pow2", dest="pow2", action="store_true", default=True,
                   help="pad atlas to power-of-two dims (default)")
    p.add_argument("--no-pow2", dest="pow2", action="store_false",
                   help="keep tight packing, do not pad to power-of-two")
    a = p.parse_args()

    files = sorted(f for f in os.listdir(a.in_dir) if f.endswith(".png"))
    items = []
    for f in files:
        im = Image.open(os.path.join(a.in_dir, f)).convert("RGBA")
        if im.width % a.cell or im.height % a.cell:
            raise SystemExit(f"{f}: {im.size} not a multiple of cell {a.cell}")
        items.append((os.path.splitext(f)[0], im, im.width // a.cell, im.height // a.cell))

    # shelf-pack slots
    placements, x, y, row_h = [], 0, 0, 0
    for name, im, cw, ch in items:
        if x + cw > a.cols:
            x, y, row_h = 0, y + row_h, 0
        placements.append((name, im, x, y, cw, ch))
        x += cw
        row_h = max(row_h, ch)
    rows = y + row_h

    tight_w, tight_h = a.cols * a.cell, rows * a.cell
    if a.pow2:
        sheet_w, sheet_h = next_pow2(tight_w), next_pow2(tight_h)
    else:
        sheet_w, sheet_h = tight_w, tight_h

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
    gid_map = {}
    for name, im, cx, cy, cw, ch in placements:
        sheet.paste(im, (cx * a.cell, cy * a.cell), im)
        gid = 1 + cy * a.cols + cx  # gid of TOP-LEFT cell of the slot
        gid_map[name] = {"gid": gid, "w_cells": cw, "h_cells": ch,
                         "col": cx, "row": cy}
    sheet.save(a.out)

    # Tiled reads the tileset by its true image dims and column count; the extra
    # padded rows below `rows` simply hold no tiles.
    img_rows = sheet_h // a.cell
    with open(a.map, "w") as fp:
        json.dump({"tilewidth": a.cell, "tileheight": a.cell, "columns": a.cols,
                   "tilecount": a.cols * img_rows,
                   "imagewidth": sheet_w, "imageheight": sheet_h,
                   "pow2": bool(a.pow2), "tiles": gid_map}, fp, indent=2)
    tag = f"{sheet_w}x{sheet_h}px" + (" pow2" if a.pow2 else " tight")
    print(f"{len(items)} images -> {a.out} ({a.cols}x{rows} cells, {tag}), map -> {a.map}")
    for name, im, cx, cy, cw, ch in placements:
        print(f"  gid {1 + cy * a.cols + cx:3d}  {name} ({cw}x{ch})")


if __name__ == "__main__":
    main()
