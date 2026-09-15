#!/usr/bin/env python3
"""Overlay a labeled tile grid on a top-down map render so you can read
object positions in TILE coordinates (col,row) when designing a tilemap.

Usage:
    python3 grid_overlay.py render.png out.png --tile 48 [--cols 40 --rows 25]
    python3 grid_overlay.py render.png out.png --tile 48 --zoom x1,y1,x2,y2 [--scale 3]
    python3 grid_overlay.py render.png out.png --crop x1,y1,x2,y2   # cut chrome first

Labeling defaults (readability first):
- full-map mode: ruler labels (col numbers on top, row numbers on left) +
  heavier major lines every --major N cells. No per-cell labels.
- zoom mode (or --labels all): per-cell 'col,row' labels.
--zoom crops the region, magnifies it --scale x (NEAREST), then draws the
grid; labels show absolute tile indices via --origin-col/--origin-row.
--crop removes non-map chrome (asset strips/legends) BEFORE anything else;
all other pixel args then refer to the cropped image.
"""
import argparse
import sys

from PIL import Image, ImageDraw


def parse_rect(s):
    return [int(v) for v in s.split(',')]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('render')
    ap.add_argument('out')
    ap.add_argument('--tile', type=int, default=48)
    ap.add_argument('--cols', type=int, default=0, help='stop grid at col N')
    ap.add_argument('--rows', type=int, default=0, help='stop grid at row N')
    ap.add_argument('--crop', default=None, help='pixel rect x1,y1,x2,y2 (cut chrome first)')
    ap.add_argument('--zoom', default=None, help='pixel rect x1,y1,x2,y2 (after crop)')
    ap.add_argument('--scale', type=int, default=3, help='zoom magnification (NEAREST)')
    ap.add_argument('--labels', choices=['auto', 'all', 'axes'], default='auto',
                    help='auto: per-cell labels only when zoomed or <=200 cells')
    ap.add_argument('--major', type=int, default=5, help='major line/label interval')
    ap.add_argument('--origin-col', type=int, default=0)
    ap.add_argument('--origin-row', type=int, default=0)
    args = ap.parse_args()

    im = Image.open(args.render).convert('RGB')
    if args.crop:
        x1, y1, x2, y2 = parse_rect(args.crop)
        im = im.crop((x1, y1, x2, y2))
    ox = oy = 0
    zoomed = False
    if args.zoom:
        x1, y1, x2, y2 = parse_rect(args.zoom)
        im = im.crop((x1, y1, x2, y2))
        ox, oy = x1, y1
        zoomed = True
    t = args.tile
    if zoomed and args.scale > 1:
        im = im.resize((im.width * args.scale, im.height * args.scale), Image.NEAREST)
        t = t * args.scale
    w, h = im.size
    cols = args.cols or (w + t - 1) // t
    rows = args.rows or (h + t - 1) // t

    if args.labels == 'all':
        cell_labels = True
    elif args.labels == 'axes':
        cell_labels = False
    else:
        cell_labels = zoomed or (cols * rows <= 200)

    dr = ImageDraw.Draw(im, 'RGBA')
    for c in range(cols + 1):
        x = c * t
        major = c % args.major == 0
        dr.line([(x, 0), (x, h)], fill=(255, 220, 80, 200) if major else (255, 80, 80, 110),
                width=3 if major else 1)
    for r in range(rows + 1):
        y = r * t
        major = r % args.major == 0
        dr.line([(0, y), (w, y)], fill=(255, 220, 80, 200) if major else (255, 80, 80, 110),
                width=3 if major else 1)

    def acol(c):
        return c + args.origin_col + ox // args.tile

    def arow(r):
        return r + args.origin_row + oy // args.tile

    # ruler labels on top/left edges at major intervals (always)
    for c in range(0, cols, args.major):
        dr.text((c * t + 3, 2), str(acol(c)), fill=(255, 220, 80, 255))
    for r in range(0, rows, args.major):
        dr.text((2, r * t + 2), str(arow(r)), fill=(255, 220, 80, 255))
    # per-cell labels only where readable
    if cell_labels:
        for r in range(rows):
            for c in range(cols):
                dr.text((c * t + 4, r * t + 14), f'{acol(c)},{arow(r)}',
                        fill=(255, 255, 255, 235))
    im.save(args.out)
    mode = 'zoom' if zoomed else 'full'
    print(f'grid {cols}x{rows} @ {t}px ({mode}, cell_labels={cell_labels}) -> {args.out}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
