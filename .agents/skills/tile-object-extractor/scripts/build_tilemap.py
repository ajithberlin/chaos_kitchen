#!/usr/bin/env python3
"""Build a Tiled v1.10 JSON map from a compact layout spec + gid map.

Encodes the LangTown/Bonfire conventions that prevent shipped bugs:
- tile layers in order: ground, streets, deco (deco has visible:false -- the
  engine re-renders it as Y-sorted components; never set visible:true)
- objectgroup "collisions": plain rects, type ALWAYS "" (TiledWorldBuilder
  auto-builds colliders for type 'collision' -> double collision bug)
- objectgroup "objects": doors/spawns/npcs with typed properties
- multi-cell deco images are stamped cell-by-cell (gid = top + dy*cols + dx)

Layout spec JSON:
{
  "name": "city", "cols": 40, "rows": 25,
  "fills":  [{"layer":"ground","tile":"grass","rect":[c,r,w,h]}, ...],
  "stamps": [{"layer":"deco","tile":"konbini","at":[c,r]}, ...],   // top-left cell
  "collisions": [[c,r,w,h], ...],                                  // in CELLS
  "objects": [{"name":"spawn_west","type":"spawn","cell":[1,12],
               "properties":{"spawnId":"west"}}, ...]              // 1-cell default
}

Usage:
  python3 build_tilemap.py --layout city_layout.json --gid-map gid_map.json \
      --tileset-image tileset.png --out city.json
"""
import argparse
import json


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--layout", required=True)
    p.add_argument("--gid-map", required=True)
    p.add_argument("--tileset-image", required=True, help="bare filename only")
    p.add_argument("--out", required=True)
    a = p.parse_args()

    layout = json.load(open(a.layout))
    gm = json.load(open(a.gid_map))
    tiles, tcols = gm["tiles"], gm["columns"]
    CW, CH = layout["cols"], layout["rows"]
    tw = th = gm["tilewidth"]
    if "/" in a.tileset_image or ".." in a.tileset_image:
        raise SystemExit("tileset image must be a bare filename (Bonfire path bug)")

    layer_names = ["ground", "streets", "deco"]
    grids = {n: [[0] * CW for _ in range(CH)] for n in layer_names}

    for f in layout.get("fills", []):
        c, r, w, h = f["rect"]
        gid = tiles[f["tile"]]["gid"]
        g = grids[f.get("layer", "ground")]
        for rr in range(r, r + h):
            for cc in range(c, c + w):
                if 0 <= rr < CH and 0 <= cc < CW:
                    g[rr][cc] = gid

    for s in layout.get("stamps", []):
        c, r = s["at"]
        t = tiles[s["tile"]]
        g = grids[s.get("layer", "deco")]
        for dy in range(t["h_cells"]):
            for dx in range(t["w_cells"]):
                rr, cc = r + dy, c + dx
                if 0 <= rr < CH and 0 <= cc < CW:
                    g[rr][cc] = t["gid"] + dy * tcols + dx

    layers, lid = [], 1
    for n in layer_names:
        layers.append({
            "id": lid, "name": n, "type": "tilelayer", "width": CW, "height": CH,
            "x": 0, "y": 0, "opacity": 1, "visible": n != "deco",
            "locked": False, "offsetx": 0, "offsety": 0,
            "data": [v for row in grids[n] for v in row]})
        lid += 1

    coll = [{"id": i + 1, "name": "", "type": "", "rotation": 0, "visible": True,
             "x": c * tw, "y": r * th, "width": w * tw, "height": h * th,
             "properties": []}
            for i, (c, r, w, h) in enumerate(layout.get("collisions", []))]
    layers.append({"id": lid, "name": "collisions", "type": "objectgroup",
                   "x": 0, "y": 0, "opacity": 1, "visible": True, "locked": False,
                   "offsetx": 0, "offsety": 0, "draworder": "topdown", "objects": coll})
    lid += 1

    objs, oid = [], len(coll) + 1  # object ids must be unique across ALL groups
    for o in layout.get("objects", []):
        c, r = o["cell"]
        props = [{"name": k, "type": "string", "value": str(v)}
                 for k, v in o.get("properties", {}).items()]
        objs.append({"id": oid, "name": o["name"], "type": o.get("type", ""),
                     "rotation": 0, "visible": True, "x": c * tw, "y": r * th,
                     "width": o.get("w", 1) * tw, "height": o.get("h", 1) * th,
                     "properties": props})
        oid += 1
    layers.append({"id": lid, "name": "objects", "type": "objectgroup",
                   "x": 0, "y": 0, "opacity": 1, "visible": True, "locked": False,
                   "offsetx": 0, "offsety": 0, "draworder": "topdown", "objects": objs})

    tsimg_w = gm.get("imagewidth", tcols * tw)
    tsimg_h = gm["imageheight"]
    m = {"type": "map", "version": "1.10", "tiledversion": "1.10.2",
         "orientation": "orthogonal", "renderorder": "right-down", "infinite": False,
         "width": CW, "height": CH, "tilewidth": tw, "tileheight": th,
         "nextlayerid": lid + 1, "nextobjectid": oid,
         "backgroundcolor": "#3a3a3e",
         "tilesets": [{"firstgid": 1, "columns": tcols, "image": a.tileset_image,
                       "imageheight": tsimg_h, "imagewidth": tsimg_w,
                       "margin": 0, "spacing": 0, "name": "tileset",
                       "tilecount": gm["tilecount"], "tileheight": th, "tilewidth": tw}],
         "layers": layers}
    with open(a.out, "w") as fp:
        json.dump(m, fp, separators=(",", ":"))
    print(f"{a.out}: {CW}x{CH} cells, {len(coll)} collisions, {len(objs)} objects")


if __name__ == "__main__":
    main()
