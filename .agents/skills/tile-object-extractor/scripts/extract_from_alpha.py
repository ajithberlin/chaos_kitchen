#!/usr/bin/env python3
"""Extract objects from a sheet that ALREADY has clean transparent alpha
(no dark-bg chroma-keying needed, unlike scripts/extract_objects.py).

Use this instead of extract_objects.py whenever the source PNG has a genuine
RGBA transparent background (check: corner/gap pixels have alpha==0, not an
opaque dark color) rather than a dark render background that needs keying.

For each spec (name,x1,y1,x2,y2,cols,rows):
  - crop the region
  - (optional, --degreen) strip a translucent grid-line overlay some AI
    generators bake in along intended tile boundaries
  - take alpha>threshold as the object mask directly (no color-distance keying)
  - trim to the mask's bbox, binary-alpha it
  - NEAREST scale to fit inside cols*cell x rows*cell (integer-safe, never upscale
    unless --allow-upscale given, matching extract_objects.py conventions)
  - bottom-anchor + h-center into a transparent cols x rows cell canvas

Usage:
  python3 extract_from_alpha.py sheet.png --out-dir tiles/obj \
      --spec name,x1,y1,x2,y2,cols,rows [--spec ...] [--cell 32] [--pad 2] \
      [--degreen]

Spot-check every output on a gray background afterwards (same failure modes
as extract_objects.py apply: merged neighbors, lost thin parts) — see
references/extraction-recipes.md.
"""
import argparse
import os
import numpy as np
from PIL import Image


def _degreen(region):
    """Strip a semi-transparent green grid-line overlay some AI-generated
    sheets bake in (thin guide lines marking tile boundaries), so it doesn't
    get picked up as object silhouette / doesn't leave a green fringe. The
    overlay is a translucent green wash (alpha<240, R approx== B, G much
    higher than R/B); real opaque art (e.g. foliage) is unaffected since
    it's fully opaque. Only enable (--degreen) if you spot this artifact —
    inspect a crop for a faint green wash along cell boundaries before
    assuming it's present; skip it otherwise to avoid stripping legitimate
    translucent green content (glass, effects)."""
    r = region[:, :, 0].astype(int)
    g = region[:, :, 1].astype(int)
    b = region[:, :, 2].astype(int)
    a = region[:, :, 3].astype(int)
    gridline = (a < 240) & (g - r > 35) & (g - b > 35) & (np.abs(r - b) < 25)
    region = region.copy()
    region[gridline, 3] = 0
    return region


def extract(img_rgba, spec, cell, pad, allow_upscale=0, degreen=False):
    name, x1, y1, x2, y2, cols, rows = spec
    region = np.array(img_rgba.crop((x1, y1, x2, y2)))
    if degreen:
        region = _degreen(region)
    alpha = region[:, :, 3]
    mask = alpha > 10
    if not mask.any():
        return None, "empty region (no non-transparent pixels)"
    ys, xs = np.where(mask)
    obj = region[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    amask = mask[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    oh, ow = obj.shape[:2]
    bw, bh = cols * cell, rows * cell
    scale = min((bw - 2 * pad) / ow, (bh - 2 * pad) / oh)
    note = ""
    if scale > 1.0:
        if allow_upscale and scale >= 2.0:
            factor = min(int(scale), allow_upscale)
            scale = float(factor)
            note = f" [UPSCALED x{factor} NEAREST]"
        else:
            scale = 1.0
    else:
        note = " [DOWNSCALED]" if scale < 0.999 else ""
    nw, nh = max(1, int(ow * scale)), max(1, int(oh * scale))
    obj[..., 3] = np.where(amask, obj[..., 3], 0)
    im = Image.fromarray(obj, "RGBA")
    if (nw, nh) != (ow, oh):
        im = im.resize((nw, nh), Image.NEAREST)
    arr = np.array(im)
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0).astype(np.uint8)
    im = Image.fromarray(arr, "RGBA")
    canvas = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    canvas.paste(im, ((bw - nw) // 2, bh - nh), im)
    return canvas, f"{ow}x{oh} -> {nw}x{nh} in {cols}x{rows} cells{note}"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("sheet")
    p.add_argument("--out-dir", required=True)
    p.add_argument("--spec", action="append", required=True,
                   help="name,x1,y1,x2,y2,cols,rows (repeatable)")
    p.add_argument("--cell", type=int, default=32)
    p.add_argument("--pad", type=int, default=2)
    p.add_argument("--allow-upscale", type=int, default=0)
    p.add_argument("--degreen", action="store_true",
                   help="strip a translucent green grid-line overlay before "
                        "masking (see _degreen docstring); only enable if "
                        "you've spotted this artifact in the sheet")
    a = p.parse_args()

    os.makedirs(a.out_dir, exist_ok=True)
    img = Image.open(a.sheet).convert("RGBA")
    print(f"sheet {img.size}, cell={a.cell}, degreen={a.degreen}")

    for s in a.spec:
        parts = s.split(",")
        spec = (parts[0],) + tuple(int(v) for v in parts[1:])
        canvas, info = extract(img, spec, a.cell, a.pad, a.allow_upscale,
                                a.degreen)
        if canvas is None:
            print(f"  WARN {spec[0]}: {info}")
            continue
        out = f"{a.out_dir}/{spec[0]}.png"
        canvas.save(out)
        print(f"  {spec[0]}: {info} -> {out}")


if __name__ == "__main__":
    main()
