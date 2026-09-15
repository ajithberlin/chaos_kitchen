#!/usr/bin/env python3
"""Remove baked-in objects (vehicles, people, debris) from an AI map render
by flat-filling a pixel rect with the median color of its surroundings,
plus light noise so the patch does not look airbrushed.

Usage:
    python3 flatfill.py map.png out.png --rect x1,y1,x2,y2 [--rect ...] [--ring 6]

Repeat --rect for every object to remove. Verify afterwards by scanning the
patched area for leftover high-saturation blobs (e.g. a red car remnant).
"""
import argparse
import sys

import numpy as np
from PIL import Image


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('map')
    ap.add_argument('out')
    ap.add_argument('--rect', action='append', required=True,
                    help='pixel rect x1,y1,x2,y2 (repeatable)')
    ap.add_argument('--ring', type=int, default=6,
                    help='surrounding ring width used to sample fill color')
    args = ap.parse_args()

    im = Image.open(args.map).convert('RGB')
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    rng = np.random.default_rng(7)

    for rect in args.rect:
        x1, y1, x2, y2 = [int(v) for v in rect.split(',')]
        r = args.ring
        ring = np.concatenate([
            a[max(0, y1 - r):y1, max(0, x1 - r):min(w, x2 + r)].reshape(-1, 3),
            a[y2:min(h, y2 + r), max(0, x1 - r):min(w, x2 + r)].reshape(-1, 3),
            a[y1:y2, max(0, x1 - r):x1].reshape(-1, 3),
            a[y1:y2, x2:min(w, x2 + r)].reshape(-1, 3),
        ])
        med = np.median(ring, axis=0)
        noise = rng.normal(0, 4, (y2 - y1, x2 - x1, 3))
        a[y1:y2, x1:x2] = np.clip(med + noise, 0, 255)
        print(f'filled ({x1},{y1},{x2},{y2}) with median {med.astype(int).tolist()}')

    Image.fromarray(a.astype(np.uint8)).save(args.out)
    print(f'-> {args.out}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
