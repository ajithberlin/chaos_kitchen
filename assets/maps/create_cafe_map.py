"""Build the Café Service Tiled export and a quick visual preview."""

import json
import os

from PIL import Image


ROOT = os.path.dirname(__file__)
TILESET_DIR = os.path.join(ROOT, "..", "images", "tiles")
TILESET_PATH = os.path.join(TILESET_DIR, "cafe_dishes_tiles.png")
SPEC_PATH = os.path.join(ROOT, "cafe_service_spec.json")
MAP_PATH = os.path.join(ROOT, "cafe_service.json")
PREVIEW_PATH = os.path.join(ROOT, "cafe_service_preview.png")

WIDTH = 16
HEIGHT = 10
TILE_SIZE = 32
SCALE = 2

LAYOUT = {
    "Ground": [
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
        "ffffffffffffffff",
    ],
    "Decor": [
        "................",
        "................",
        "..b...b.........",
        ".............b..",
        "....b...........",
        "........b.......",
        ".............b..",
        "..b.............",
        "........b.......",
        "................",
    ],
    "Structures": [
        "################",
        "#R..C....D...W.#",
        "#....C..CC..p..#",
        "#.Y..C.........#",
        "#....C..CC..c..#",
        "#..............#",
        "#....C..CC..a..#",
        "#....C........Q#",
        "#X..S....K.....#",
        "################",
    ],
    "Overhead": [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
    ],
}

TILE_IDS = {
    "f": 1,
    "b": 2,
    "#": 3,
    "C": 4,
    "B": 5,
    "S": 6,
    "K": 7,
    "T": 8,
    "P": 9,
    "U": 10,
    "L": 11,
    "W": 12,
    "X": 13,
    "F": 14,
    "D": 15,
    "R": 16,
    "Y": 17,
    "Q": 18,
    "p": 19,
    "c": 20,
    "a": 21,
}

LEGEND = {
    ".": "empty",
    "f": "floor_a",
    "b": "floor_b",
    "#": "wall",
    "C": "counter",
    "B": "cutting_board",
    "S": "stove",
    "K": "sink",
    "T": "crate_tomato",
    "P": "crate_patty",
    "U": "crate_bun",
    "L": "plate_stack",
    "W": "serving_window",
    "X": "trash_bin",
    "F": "fire",
    "D": "dish_rack",
    "R": "dish_crate_ramen",
    "Y": "dish_crate_sushi",
    "Q": "dish_crate_pizza",
    "p": "plating_counter",
    "c": "serving_cloche",
    "a": "sauce_tray",
}


def layer_data(rows):
    if len(rows) != HEIGHT or any(len(row) != WIDTH for row in rows):
        raise ValueError("café map rows must all be 16 cells wide")
    return [TILE_IDS.get(symbol, 0) for row in rows for symbol in row]


def tiled_layer(layer_id, name, rows):
    return {
        "id": layer_id,
        "name": name,
        "type": "tilelayer",
        "visible": True,
        "opacity": 1.0,
        "width": WIDTH,
        "height": HEIGHT,
        "x": 0,
        "y": 0,
        "data": layer_data(rows),
    }


spec = {
    "level_id": "1-6",
    "name": "Café Service",
    "tileset_theme": "cafe",
    "width": WIDTH,
    "height": HEIGHT,
    "tilewidth": TILE_SIZE,
    "tileheight": TILE_SIZE,
    "orientation": "orthogonal",
    "first_gid": 1,
    "tileset_file": "../images/tiles/cafe_dishes_tiles.png",
    "tileset": {
        "name": "cafe_dishes_tiles",
        "image": "../images/tiles/cafe_dishes_tiles.png",
        "imagewidth": 224,
        "imageheight": 96,
        "columns": 7,
        "tilecount": 21,
        "margin": 0,
        "spacing": 0,
    },
    "legend": LEGEND,
    "layers": LAYOUT,
}
tiled_map = {
    "version": "1.10",
    "type": "map",
    "orientation": "orthogonal",
    "renderorder": "right-down",
    "width": WIDTH,
    "height": HEIGHT,
    "tilewidth": TILE_SIZE,
    "tileheight": TILE_SIZE,
    "infinite": False,
    "nextlayerid": 5,
    "nextobjectid": 1,
    "tilesets": [{
        "firstgid": 1,
        "name": "cafe_dishes_tiles",
        "image": "../images/tiles/cafe_dishes_tiles.png",
        "imagewidth": 224,
        "imageheight": 96,
        "tilewidth": TILE_SIZE,
        "tileheight": TILE_SIZE,
        "columns": 7,
        "tilecount": 21,
        "margin": 0,
        "spacing": 0,
    }],
    "layers": [
        tiled_layer(1, "Ground", LAYOUT["Ground"]),
        tiled_layer(2, "Decor", LAYOUT["Decor"]),
        tiled_layer(3, "Structures", LAYOUT["Structures"]),
        tiled_layer(4, "Overhead", LAYOUT["Overhead"]),
    ],
}

with open(SPEC_PATH, "w", encoding="utf-8") as handle:
    json.dump(spec, handle, indent=2, ensure_ascii=False)
    handle.write("\n")
with open(MAP_PATH, "w", encoding="utf-8") as handle:
    json.dump(tiled_map, handle, indent=2, ensure_ascii=False)
    handle.write("\n")

sheet = Image.open(TILESET_PATH).convert("RGBA")
preview = Image.new("RGBA", (WIDTH * TILE_SIZE, HEIGHT * TILE_SIZE))
for layer_name in ("Ground", "Decor", "Structures", "Overhead"):
    for index, gid in enumerate(layer_data(LAYOUT[layer_name])):
        if not gid:
            continue
        x = (index % WIDTH) * TILE_SIZE
        y = (index // WIDTH) * TILE_SIZE
        col = (gid - 1) % 7
        row = (gid - 1) // 7
        tile = sheet.crop((col * TILE_SIZE, row * TILE_SIZE,
                           (col + 1) * TILE_SIZE, (row + 1) * TILE_SIZE))
        preview.alpha_composite(tile, (x, y))
preview.resize((preview.width * SCALE, preview.height * SCALE), Image.Resampling.NEAREST).save(PREVIEW_PATH)

print(f"wrote {MAP_PATH}, {SPEC_PATH}, and {PREVIEW_PATH}")
