"""Build the Café Service Tiled export from the packed café atlas."""

import json
import os

from PIL import Image


ROOT = os.path.dirname(__file__)
TILESET_DIR = os.path.join(ROOT, "..", "images", "tiles")
TILESET_PATH = os.path.join(TILESET_DIR, "cafe_dishes_tiles.png")
TILESET_JSON_PATH = os.path.join(TILESET_DIR, "cafe_dishes_tiles.json")
SPEC_PATH = os.path.join(ROOT, "cafe_service_spec.json")
MAP_PATH = os.path.join(ROOT, "cafe_service.json")
PREVIEW_PATH = os.path.join(ROOT, "cafe_service_preview.png")

WIDTH = 24
HEIGHT = 16
TILE_SIZE = 32
SCALE = 2

LAYOUT = {
    "Ground": [
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
        "f" * WIDTH,
    ],
    "Decor": [
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
    ],
    "Structures": [
        "########################",
        "#...N..J...V...J...W...#",
        "#..GCCCCCCCCCCCCCCCC...#",
        "#..E.F.M.H..B..K.SL....#",
        "#......................#",
        "#..T..P..U..D..R.c..a..#",
        "#....C...C...C...p.....#",
        "#...1.........2........#",
        "#..O..h.....O..h..O....#",
        "#..h........h....h.....#",
        "#..O..h.....b....q.....#",
        "#......J....g.....J....#",
        "#..r...o...i...l...d...#",
        "#..t.......A...........#",
        "#..Q...........X.......#",
        "########################",
    ],
    "Overhead": [
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
        "." * WIDTH,
    ],
}

with open(TILESET_JSON_PATH, encoding="utf-8") as handle:
    TILESET = json.load(handle)

TILE_IDS = {
    "f": TILESET["tiles"]["floor_a"][0]
        + TILESET["tiles"]["floor_a"][1] * TILESET["columns"] + 1,
    "b": TILESET["tiles"]["floor_b"][0]
        + TILESET["tiles"]["floor_b"][1] * TILESET["columns"] + 1,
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
    "I": "fire",
    "D": "dish_rack",
    "R": "dish_crate_ramen",
    "Y": "dish_crate_sushi",
    "Q": "dish_crate_pizza",
    "p": "plating_counter",
    "c": "serving_cloche",
    "a": "sauce_tray",
    "E": "coffee_machine",
    "F": "latte_station",
    "M": "milkshake_blender",
    "H": "matcha_station",
    "G": "register",
    "N": "menu_board",
    "V": "pastry_case",
    "J": "shelf",
    "O": "table",
    "h": "chair",
    "b": "booth",
    "q": "plant",
    "l": "pendant_lamp",
    "r": "fridge",
    "o": "oven",
    "i": "ice_bin",
    "t": "staff_door",
    "A": "cafe_door",
    "d": "window",
    "g": "coffee_bags",
}

for symbol, tile_name in LEGEND.items():
    if tile_name != "empty":
        col, row = TILESET["tiles"][tile_name]
        TILE_IDS[symbol] = col + row * TILESET["columns"] + 1


def layer_data(rows):
    if len(rows) != HEIGHT or any(len(row) != WIDTH for row in rows):
        raise ValueError("café map rows must all be 24 cells wide")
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
        "imagewidth": TILESET["image_width"],
        "imageheight": TILESET["image_height"],
        "columns": TILESET["columns"],
        "tilecount": TILESET["tilecount"],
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
        "imagewidth": TILESET["image_width"],
        "imageheight": TILESET["image_height"],
        "tilewidth": TILE_SIZE,
        "tileheight": TILE_SIZE,
        "columns": TILESET["columns"],
        "tilecount": TILESET["tilecount"],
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
        col = (gid - 1) % TILESET["columns"]
        row = (gid - 1) // TILESET["columns"]
        tile = sheet.crop((col * TILE_SIZE, row * TILE_SIZE,
                           (col + 1) * TILE_SIZE, (row + 1) * TILE_SIZE))
        preview.alpha_composite(tile, (x, y))
preview.resize((preview.width * SCALE, preview.height * SCALE), Image.Resampling.NEAREST).save(PREVIEW_PATH)

print(f"wrote {MAP_PATH}, {SPEC_PATH}, and {PREVIEW_PATH}")
