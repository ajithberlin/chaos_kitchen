#!/usr/bin/env python3
"""Validate and RANK 2D top-down assets against modern best practices.

Scores every PNG in a directory (tiles, extracted objects, and/or a packed
tileset) on the rules that make a 32x32 top-down set look clean and run fast,
then prints a ranked table (worst first) and optionally writes a JSON report.

Rules checked (weights sum to 100):
  grid        (25) width & height are exact multiples of --cell (default 32)
  format      (10) real PNG, RGBA/RGB, 8-bit
  alpha       (20) alpha is BINARY ({0,255}) — no soft/anti-aliased fringe.
                   Base tiles (fully opaque) also pass. Objects must have some
                   transparency (a full-opaque object == uncropped background).
  palette     (15) restricted palette — few unique colors per cell. A muddy,
                   over-detailed 32x32 tile (visual noise) scores low.
  silhouette  (15) objects read as ONE clean shape: a single dominant connected
                   component covering the opaque pixels (clear silhouette).
                   Base tiles are exempt (they fill the whole cell).
  pow2        (15) tileset atlases are power-of-two on both axes. Applied only
                   to images flagged as an atlas (--atlas NAME or auto: any
                   image whose name contains 'tileset'/'atlas'/'sheet').

Classification:
  - "base"   : opaque, single-cell, fills the cell (procedural ground/street).
  - "object" : has transparency (extracted prop). Silhouette + alpha enforced.
  - "atlas"  : a packed tileset PNG. pow2 + grid enforced; palette/silhouette
               skipped (an atlas is many tiles).
  Override any file's kind with --kind FILE=base|object|atlas.

Usage:
  python3 validate_assets.py --in-dir tiles/all [--cell 32] [--report r.json]
                             [--atlas tileset.png] [--min-score 70]
                             [--kind sign.png=object]
Exit code is non-zero if any asset scores below --min-score (CI gate).
"""
import argparse
import json
import os
import numpy as np
from PIL import Image

WEIGHTS = {"grid": 25, "format": 10, "alpha": 20,
           "palette": 15, "silhouette": 15, "pow2": 15}
ATLAS_HINTS = ("tileset", "atlas", "sheet")


def _is_pow2(n):
    return n > 0 and (n & (n - 1)) == 0


def _binary_alpha_ratio(alpha):
    """Fraction of pixels whose alpha is a hard 0 or 255."""
    hard = np.isin(alpha, (0, 255)).sum()
    return hard / alpha.size


def _dominant_component_ratio(opaque):
    """Largest 4-connected component / total opaque pixels (silhouette clarity).
    Pure-numpy flood-free labeling via iterative propagation is overkill; use a
    simple two-pass union-find on a small tile."""
    h, w = opaque.shape
    if opaque.sum() == 0:
        return 0.0
    parent = np.arange(h * w)

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    def union(i, j):
        ri, rj = find(i), find(j)
        if ri != rj:
            parent[max(ri, rj)] = min(ri, rj)

    idx = lambda y, x: y * w + x
    for y in range(h):
        for x in range(w):
            if not opaque[y, x]:
                continue
            if x + 1 < w and opaque[y, x + 1]:
                union(idx(y, x), idx(y, x + 1))
            if y + 1 < h and opaque[y + 1, x]:
                union(idx(y, x), idx(y + 1, x))
    roots = {}
    for y in range(h):
        for x in range(w):
            if opaque[y, x]:
                r = find(idx(y, x))
                roots[r] = roots.get(r, 0) + 1
    biggest = max(roots.values())
    return biggest / opaque.sum()


def classify(name, im, forced):
    if forced:
        return forced
    lname = name.lower()
    if any(h in lname for h in ATLAS_HINTS):
        return "atlas"
    if im.mode == "RGBA":
        a = np.asarray(im)[..., 3]
        if a.min() < 255:          # some transparency present
            return "object"
    return "base"


def score_asset(path, cell, kind_override):
    name = os.path.basename(path)
    res = {"name": name, "kind": None, "size": None, "scores": {}, "notes": []}
    try:
        im = Image.open(path)
        im.load()
    except Exception as e:  # noqa: BLE001
        res["kind"] = "invalid"
        res["scores"] = {k: 0 for k in WEIGHTS}
        res["total"] = 0
        res["notes"].append(f"cannot open: {e}")
        return res

    kind = classify(name, im.convert("RGBA") if im.mode != "RGBA" else im, kind_override)
    res["kind"] = kind
    res["size"] = list(im.size)
    w, h = im.size
    rgba = np.asarray(im.convert("RGBA"))
    alpha = rgba[..., 3]
    s, notes = {}, res["notes"]

    # --- grid ---
    grid_ok = (w % cell == 0) and (h % cell == 0)
    s["grid"] = 1.0 if grid_ok else 0.0
    if not grid_ok:
        notes.append(f"dims {w}x{h} not multiples of {cell}")

    # --- format ---
    fmt_ok = (im.format == "PNG") and im.mode in ("RGB", "RGBA", "P")
    s["format"] = 1.0 if fmt_ok else 0.0
    if im.format != "PNG":
        notes.append(f"not PNG ({im.format}) — export PNG for crisp edges/alpha")

    # --- alpha (binary, and transparency present for objects) ---
    if kind == "object":
        bin_ratio = _binary_alpha_ratio(alpha)
        has_trans = alpha.min() < 255
        s["alpha"] = bin_ratio if has_trans else 0.0
        if not has_trans:
            notes.append("object fully opaque — background not cropped?")
        elif bin_ratio < 0.98:
            notes.append(f"soft alpha fringe ({(1-bin_ratio)*100:.1f}% partial) "
                         "— use NEAREST + binary alpha")
    else:
        s["alpha"] = 1.0  # base/atlas: opacity fine

    # --- palette (per-cell unique color budget) ---
    if kind in ("base", "object"):
        rgb = rgba[..., :3]
        if kind == "object":
            op = alpha > 0
            colors = rgb[op] if op.any() else rgb.reshape(-1, 3)
        else:
            colors = rgb.reshape(-1, 3)
        ncell = max(1, (w // cell) * (h // cell))
        uniq = len({tuple(c) for c in colors})
        per_cell = uniq / ncell
        # budget: a clean 32x32 tile stays well under ~64 colors; noise blows up.
        s["palette"] = float(np.clip(1.0 - (per_cell - 32) / 224, 0.0, 1.0))
        if per_cell > 96:
            notes.append(f"{per_cell:.0f} colors/cell — muddy/over-detailed; "
                         "restrict the palette")
    else:
        s["palette"] = None

    # --- silhouette (objects only) ---
    if kind == "object":
        op = alpha > 0
        dom = _dominant_component_ratio(op)
        s["silhouette"] = float(dom)
        if dom < 0.9:
            notes.append(f"silhouette split — largest blob only {dom*100:.0f}% "
                         "of object (detached parts?)")
    else:
        s["silhouette"] = None

    # --- pow2 (atlas only) ---
    if kind == "atlas":
        ok = _is_pow2(w) and _is_pow2(h)
        s["pow2"] = 1.0 if ok else 0.0
        if not ok:
            notes.append(f"atlas {w}x{h} not power-of-two — pad to 128/256/512…")
    else:
        s["pow2"] = None

    # weighted total over the applicable rules
    tot, wsum = 0.0, 0
    for k, wt in WEIGHTS.items():
        if s.get(k) is None:
            continue
        tot += s[k] * wt
        wsum += wt
    res["scores"] = {k: (round(v, 3) if v is not None else None) for k, v in s.items()}
    res["total"] = round(100 * tot / wsum, 1) if wsum else 0.0
    return res


def parse_kinds(pairs):
    out = {}
    for p in pairs or []:
        if "=" not in p:
            raise SystemExit(f"--kind expects FILE=kind, got {p!r}")
        f, k = p.split("=", 1)
        if k not in ("base", "object", "atlas"):
            raise SystemExit(f"--kind kind must be base|object|atlas, got {k!r}")
        out[f] = k
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--in-dir", required=True, help="directory of PNGs to grade")
    p.add_argument("--cell", type=int, default=32)
    p.add_argument("--report", help="write full JSON report here")
    p.add_argument("--atlas", action="append", default=[],
                   help="filename to force-classify as an atlas (repeatable)")
    p.add_argument("--kind", action="append", default=[],
                   help="FILE=base|object|atlas override (repeatable)")
    p.add_argument("--min-score", type=float, default=70.0,
                   help="fail (exit 1) if any asset scores below this")
    a = p.parse_args()

    kinds = parse_kinds(a.kind)
    for at in a.atlas:
        kinds[at] = "atlas"

    files = sorted(f for f in os.listdir(a.in_dir) if f.lower().endswith(".png"))
    if not files:
        raise SystemExit(f"no PNGs in {a.in_dir}")

    results = [score_asset(os.path.join(a.in_dir, f), a.cell, kinds.get(f))
               for f in files]
    results.sort(key=lambda r: r["total"])  # worst first

    print(f"\nAsset scorecard — {len(results)} files, cell={a.cell}px "
          f"(ranked worst → best)\n")
    print(f"{'score':>6}  {'kind':<8} {'size':<11} name")
    print("-" * 64)
    failing = 0
    for r in results:
        flag = "" if r["total"] >= a.min_score else "  ✗"
        if r["total"] < a.min_score:
            failing += 1
        size = f"{r['size'][0]}x{r['size'][1]}" if r["size"] else "?"
        print(f"{r['total']:>6.1f}  {r['kind']:<8} {size:<11} {r['name']}{flag}")
        for n in r["notes"]:
            print(f"        - {n}")

    avg = round(sum(r["total"] for r in results) / len(results), 1)
    print("-" * 64)
    print(f"average {avg}   passing {len(results)-failing}/{len(results)} "
          f"(min {a.min_score})")

    if a.report:
        with open(a.report, "w") as fp:
            json.dump({"cell": a.cell, "weights": WEIGHTS, "average": avg,
                       "min_score": a.min_score,
                       "passing": len(results) - failing, "count": len(results),
                       "assets": results}, fp, indent=2)
        print(f"report -> {a.report}")

    raise SystemExit(1 if failing else 0)


if __name__ == "__main__":
    main()
