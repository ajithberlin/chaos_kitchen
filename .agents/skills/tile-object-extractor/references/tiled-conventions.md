# Tiled Conventions — The Rules That Prevent Shipped Bugs

Every rule here is a bug that shipped once. `build_tilemap.py` enforces
them automatically; this file explains why, and what to check if you hand-
edit the JSON afterwards.

## Contents
- Layer contract
- The double-collision bug (collision type MUST be "")
- The hidden deco layer (visible:false is load-bearing)
- The tileset path bug (bare filenames only)
- Multi-cell gid math
- Object placement rules (doors, spawns, npcs)
- Post-edit checklist

## Layer contract

Fixed layer order and names:

| # | name | type | visible | purpose |
|---|------|------|---------|---------|
| 1 | ground | tilelayer | true | base terrain (grass/water/sand) |
| 2 | streets | tilelayer | true | roads, sidewalks, rails, markings |
| 3 | deco | tilelayer | **false** | objects stamped as tiles (buildings, props) |
| 4 | collisions | objectgroup | true | solid rects |
| 5 | objects | objectgroup | true | doors, spawns, npcs |

The engine looks layers up BY NAME. A tile layer named the same as an
objectgroup shadows it (first-match lookup) — never rename these.

## The double-collision bug

Bonfire's TiledWorldBuilder AUTO-BUILDS colliders for any objectgroup
object whose `type` is `collision`. If your loader ALSO parses the
collisions layer manually, every collider exists twice (overlapping
hitboxes, jitter, stuck player).

**Rule: every object in the `collisions` objectgroup has `type: ""`.
Forever. If you re-add `type:"collision"`, double colliders return.**
build_tilemap.py writes `""`; check after any hand edit.

## The hidden deco layer

The deco tile layer has `visible:false`. This is not a mistake: the engine
re-renders deco tiles as Y-sorted components (so the player walks BEHIND
buildings and poles). If you flip deco to visible:
- the map looks fine standing still
- the player can never walk behind anything, and tall objects draw wrong
The layer is data, not pixels. Leave it hidden.

## The tileset path bug

The tileset `image` field must be a BARE FILENAME (`"tileset.png"`), and
the JSON and PNG must sit in the SAME directory under the engine's image
root. A relative path with directories (`"../tiles/tileset.png"`) silently
fails in some loaders and renders an INVISIBLE "void" map — game runs, no
background, no error. build_tilemap.py rejects non-bare names.

## Multi-cell gid math

A w x h object occupies a w x h block of cells. Tiled stores each cell as:

```
gid(cell dx,dy) = gid_of_slot_top_left + dy * tileset_columns + dx
```

gid 0 = empty cell. build_tilemap.py stamps this for you from the gid
map's `gid`, `w_cells`, `h_cells`. If you hand-place multi-cell tiles in
Tiled editor, it does the same math — but only if the tileset image is
correctly aligned (margin 0, spacing 0).

## Object placement rules

- **Spawns**: 1-cell object, `type:"spawn"`. The spawn cell must NOT
  overlap any collision rect or door sensor rect — a spawn inside a door
  sensor bounces zones instantly.
- **Doors**: 1-cell object, `type:"door"`, with properties for the target
  zone/spawn. Place ON the building's front edge cell.
- **NPCs**: 1-cell object, `type:"npc"`, property `npcId`. Never inside a
  collision rect (NPCs can't be reached) and not on a door sensor.
- Keep collision tuning ONLY in the JSON (single place to tune; ±5% rect
  size is fine).

## Post-edit checklist (after ANY hand edit of the map JSON)

1. `python3 -m json.tool map.json > /dev/null` — valid JSON
2. deco layer `"visible": false`
3. every collisions object `"type": ""`
4. tilesets[0].image is a bare filename
5. ground/streets/deco/collisions/objects names unchanged
6. nextobjectid larger than every object id
