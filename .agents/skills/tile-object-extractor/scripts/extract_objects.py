#!/usr/bin/env python3
"""Extract game objects from an AI sprite/object sheet into bottom-anchored 32px cells.

Objects are specified as regions (pixel rects) + how many tile cells they occupy.
If the source has a genuine alpha-zero border, its alpha channel is used as the
mask. Otherwise the opaque green, magenta, dark, or other near-uniform fallback
background is keyed out by color distance to a sampled (or given) color. The
largest connected component is kept as the object; the result is centered
horizontally and BOTTOM-ANCHORED in a cols x rows block of --cell-sized
transparent cells, saved as a single PNG.

Grid standard: cells are 32x32 (modern top-down base grid). Objects lock to
multiples of the grid: props 1x1/1x2, shop fronts 2x3, large set pieces up to
3x3. Author at native pixel size and let the engine integer-scale (2x/4x/8x);
never author or export at 4K.

Usage:
  python3 extract_objects.py sheet.png --out-dir out/ \
      --spec name,x1,y1,x2,y2,cols,rows [--spec ...] \
      [--bg R,G,B] [--tol 45] [--cell 32] [--pad 2] [--allow-upscale N]

Resizing is NEAREST and the output alpha is strictly binary ({0,255}) —
crisp pixel-art edges, never soft fringes. Small-but-clean sources can be
upscaled by an integer factor via --allow-upscale (NEAREST, pixel-art safe).

Example (from a 1024x1024 sheet with dark bg):
  python3 extract_objects.py asset.png --out-dir tiles/ \
      --spec konbini,14,42,115,163,2,3 --spec traffic_light,291,34,318,99,1,2
"""
import argparse
import numpy as np
from PIL import Image
from scipy import ndimage


def keyout_mask(region, bg, tol):
    dist = np.sqrt(((region.astype(np.int32) - np.array(bg, dtype=np.int32)) ** 2).sum(axis=2))
    return dist > tol


def has_alpha_background(rgba):
    """Return True only when the image border is genuinely transparent."""
    h, w = rgba.shape[:2]
    s = max(1, min(20, h, w))
    corners = np.concatenate([
        rgba[:s, :s, 3].ravel(), rgba[:s, -s:, 3].ravel(),
        rgba[-s:, :s, 3].ravel(), rgba[-s:, -s:, 3].ravel(),
    ])
    return bool((corners <= 10).mean() >= 0.75)


def largest_component(mask):
    lab, n = ndimage.label(mask)
    if n == 0:
        return mask
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    return lab == (1 + int(np.argmax(sizes)))


def extract(img_rgba, spec, bg, tol, cell, pad, allow_upscale=0,
            alpha_mode=False):
    name, x1, y1, x2, y2, cols, rows = spec
    region = np.array(img_rgba.crop((x1, y1, x2, y2)))
    rgb = region[..., :3]
    mask = largest_component(region[..., 3] > 10) if alpha_mode else \
           largest_component(keyout_mask(rgb, bg, tol))
    if not mask.any():
        return None, "empty mask (alpha or bg tolerance removed everything?)"
    ys, xs = np.where(mask)
    obj = rgb[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    amask = mask[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    oh, ow = obj.shape[:2]
    bw, bh = cols * cell, rows * cell
    scale = min((bw - 2 * pad) / ow, (bh - 2 * pad) / oh)
    note = ""
    if scale > 1.0:
        # Upscale only on explicit request: integer factors, NEAREST (pixel-art safe)
        if allow_upscale and scale >= 2.0:
            factor = min(int(scale), allow_upscale)
            scale = float(factor)
            note = f" [UPSCALED x{factor} NEAREST]"
        else:
            scale = 1.0
    nw, nh = max(1, int(ow * scale)), max(1, int(oh * scale))
    rgba = np.dstack([obj, (amask * 255).astype(np.uint8)])
    im = Image.fromarray(rgba, "RGBA")
    if (nw, nh) != (ow, oh):
        im = im.resize((nw, nh), Image.NEAREST)  # hard edges, never LANCZOS
    arr = np.array(im)
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0).astype(np.uint8)  # binary alpha
    im = Image.fromarray(arr, "RGBA")
    canvas = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    canvas.paste(im, ((bw - nw) // 2, bh - nh), im)  # bottom-anchor, h-center
    return canvas, f"{ow}x{oh} -> {nw}x{nh} in {cols}x{rows} cells{note}"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("sheet")
    p.add_argument("--out-dir", required=True)
    p.add_argument("--spec", action="append", required=True,
                   help="name,x1,y1,x2,y2,cols,rows (repeatable)")
    p.add_argument("--bg", help="R,G,B (default: sample top-left pixel)")
    p.add_argument("--tol", type=int, default=45)
    p.add_argument("--cell", type=int, default=32)
    p.add_argument("--pad", type=int, default=2)
    p.add_argument("--allow-upscale", type=int, default=0, metavar="N",
                   help="max integer upscale factor for small sources (NEAREST); 0=never")
    a = p.parse_args()

    import os
    os.makedirs(a.out_dir, exist_ok=True)
    img = Image.open(a.sheet).convert("RGBA")
    source = np.array(img)
    alpha_mode = has_alpha_background(source)
    if a.bg and not alpha_mode:
        bg = tuple(int(v) for v in a.bg.split(","))
    elif not alpha_mode:
        px = source[..., :3]
        corners = np.concatenate([px[0, :20], px[-1, :20], px[:20, 0], px[:20, -1]])
        bg = tuple(int(v) for v in np.median(corners, axis=0))
    else:
        bg = None
    bg_note = "alpha==0 (direct mask)" if alpha_mode else f"bg={bg}"
    if a.bg and alpha_mode:
        print("[info] --bg ignored because the source has a genuine alpha-zero border")
    print(f"sheet {img.size}, {bg_note}, tol={a.tol}, cell={a.cell}")

    for s in a.spec:
        parts = s.split(",")
        spec = (parts[0],) + tuple(int(v) for v in parts[1:])
        canvas, info = extract(img, spec, bg, a.tol, a.cell, a.pad,
                               a.allow_upscale, alpha_mode)
        if canvas is None:
            print(f"  WARN {spec[0]}: {info}")
            continue
        out = f"{a.out_dir}/{spec[0]}.png"
        canvas.save(out)
        print(f"  {spec[0]}: {info} -> {out}")


if __name__ == "__main__":
    main()
