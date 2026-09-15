"""Build the playable café atlas from the supplied reference sheet.

The reference is a presentation sheet with a baked checkerboard. This script
turns its props into crisp, transparent 32px cells while keeping the existing
gameplay sprite names stable. Run from the repository root with:

    python3 assets/images/build_cafe_reference_tiles.py
"""

import json
import os
from collections import deque

from PIL import Image, ImageDraw


ROOT = os.path.dirname(__file__)
REFERENCE = os.path.join(ROOT, "source", "cafe", "cafe_reference_atlas.png")
LEGACY = os.path.join(ROOT, "source", "cafe", "legacy_cafe_dishes_tiles.png")
OUT = os.path.join(ROOT, "tiles", "cafe_dishes_tiles.png")
OUT_JSON = os.path.join(ROOT, "tiles", "cafe_dishes_tiles.json")
CELL = 32
COLS = 16

NAMES = [
    "floor_a",
    "floor_b",
    "wall",
    "counter",
    "cutting_board",
    "stove",
    "sink",
    "crate_tomato",
    "crate_patty",
    "crate_bun",
    "plate_stack",
    "serving_window",
    "trash_bin",
    "fire",
    "dish_crate_ramen",
    "dish_crate_sushi",
    "dish_crate_pizza",
    "drink_crate_coffee",
    "drink_crate_latte",
    "drink_crate_matcha",
    "drink_crate_milkshake",
    "dish_rack",
    "plating_counter",
    "serving_cloche",
    "sauce_tray",
    "coffee_machine",
    "latte_station",
    "milkshake_blender",
    "matcha_station",
    "register",
    "menu_board",
    "pastry_case",
    "shelf",
    "table",
    "chair",
    "booth",
    "plant",
    "pendant_lamp",
    "fridge",
    "oven",
    "ice_bin",
    "staff_door",
    "cafe_door",
    "window",
    "coffee_bags",
    "grinder",
    "milk_steamer",
    "syrup_bottles",
    "cup_stack",
    "mugs_cups",
    "display_case",
    "food_croissant",
    "food_muffin",
    "food_cookie",
    "food_brownie",
    "food_cheesecake",
    "food_donut",
    "food_sandwich",
    "drink_coffee",
    "drink_latte",
    "drink_iced_coffee",
    "drink_matcha_latte",
    "drink_frappe",
    "drink_hot_chocolate",
]

# Pixel rectangles measured against the 1254px generated reference.
REF_BOXES = {
    "counter": (372, 18, 545, 186),
    "cutting_board": (550, 18, 748, 188),
    "coffee_machine": (22, 192, 230, 371),
    "grinder": (242, 192, 357, 371),
    "milk_steamer": (357, 192, 465, 371),
    "milkshake_blender": (470, 192, 597, 371),
    "syrup_bottles": (607, 192, 748, 371),
    "cup_stack": (756, 192, 950, 371),
    "mugs_cups": (950, 192, 1110, 371),
    "sink": (1112, 192, 1230, 371),
    "fridge": (22, 382, 183, 565),
    "oven": (192, 382, 365, 565),
    "ice_bin": (370, 382, 462, 565),
    "trash_bin": (466, 382, 564, 565),
    "staff_door": (570, 382, 704, 565),
    "cafe_door": (704, 382, 823, 565),
    "window": (832, 382, 1017, 565),
    "pastry_case": (1030, 382, 1232, 565),
    "shelf": (22, 598, 194, 742),
    "coffee_bags": (202, 598, 378, 742),
    "display_case": (388, 598, 548, 742),
    "plant": (548, 598, 840, 742),
    "plate_stack": (842, 598, 1000, 742),
    "pendant_lamp": (1005, 598, 1230, 742),
    "table": (18, 754, 166, 916),
    "chair": (188, 754, 365, 916),
    "booth": (1080, 754, 1235, 916),
    "menu_board": (1094, 16, 1232, 186),
    "register": (930, 16, 1088, 186),
    "food_croissant": (18, 1030, 160, 1155),
    "food_muffin": (160, 1030, 300, 1155),
    "food_cookie": (300, 1030, 440, 1155),
    "food_brownie": (430, 1030, 555, 1155),
    "food_cheesecake": (545, 1030, 690, 1155),
    "food_donut": (680, 1030, 835, 1155),
    "food_sandwich": (825, 1030, 975, 1155),
    "drink_coffee": (0, 1130, 125, 1254),
    "drink_latte": (120, 1130, 270, 1254),
    "drink_iced_coffee": (255, 1115, 405, 1254),
    "drink_matcha_latte": (390, 1115, 545, 1254),
    "drink_frappe": (530, 1095, 685, 1254),
    "drink_hot_chocolate": (675, 1115, 830, 1254),
}


def _background_like(rgb):
    r, g, b = rgb
    return max(rgb) - min(rgb) <= 16 and min(rgb) >= 150


def _remove_checkerboard(source):
    """Flood-fill neutral light checkerboard pixels from crop edges."""
    width, height = source.size
    pixels = source.load()
    background = bytearray(width * height)
    queue = deque()

    def enqueue(x, y):
        index = y * width + x
        if background[index]:
            return
        if _background_like(pixels[x, y]):
            background[index] = 1
            queue.append((x, y))

    for x in range(width):
        enqueue(x, 0)
        enqueue(x, height - 1)
    for y in range(height):
        enqueue(0, y)
        enqueue(width - 1, y)

    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < width and 0 <= ny < height:
                enqueue(nx, ny)

    result = source.convert("RGBA")
    result_pixels = result.load()
    for y in range(height):
        for x in range(width):
            if background[y * width + x]:
                result_pixels[x, y] = (0, 0, 0, 0)
    return result


def _reference_tile(source, box):
    crop = _remove_checkerboard(source.crop(box))
    bbox = crop.getchannel("A").getbbox()
    if bbox is None:
        raise ValueError(f"reference crop is empty: {box}")
    crop = crop.crop(bbox)
    scale = min(28 / crop.width, 28 / crop.height)
    size = (
        max(1, round(crop.width * scale)),
        max(1, round(crop.height * scale)),
    )
    crop = crop.resize(size, Image.Resampling.NEAREST)
    output = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    x = (CELL - crop.width) // 2
    y = CELL - crop.height - 2
    output.alpha_composite(crop, (x, max(0, y)))
    return output


def _legacy_tile(sheet, name):
    legacy_names = {
        "coffee_machine": (0, 0),
        "counter": (1, 0),
        "crate_bun": (2, 0),
        "crate_patty": (3, 0),
        "crate_tomato": (4, 0),
        "cup_stack": (5, 0),
        "cutting_board": (6, 0),
        "dish_crate_pizza": (7, 0),
        "dish_crate_ramen": (8, 0),
        "dish_crate_sushi": (9, 0),
        "drink_crate_coffee": (11, 0),
        "drink_crate_latte": (12, 0),
        "drink_crate_matcha": (13, 0),
        "drink_crate_milkshake": (14, 0),
        "dish_rack": (10, 0),
        "serving_cloche": (10, 1),
        "serving_window": (11, 1),
        "sink": (12, 1),
        "stove": (13, 1),
        "trash_bin": (14, 1),
        "fire": (15, 0),
        "floor_a": (0, 1),
        "floor_b": (1, 1),
        "latte_station": (2, 1),
        "matcha_station": (3, 1),
        "milkshake_blender": (5, 1),
        "pastry_case": (6, 1),
        "plate_stack": (7, 1),
        "plating_counter": (8, 1),
        "sauce_tray": (9, 1),
    }
    col, row = legacy_names[name]
    return sheet.crop((col * CELL, row * CELL,
                       (col + 1) * CELL, (row + 1) * CELL))


def _floor(fill, accent):
    image = Image.new("RGBA", (CELL, CELL), fill)
    draw = ImageDraw.Draw(image)
    draw.rectangle((0, 0, 31, 31), outline="#c6ab78")
    draw.line((0, 6, 31, 6), fill="#f0d8a4")
    draw.line((0, 25, 31, 25), fill="#d3b27a")
    for x, y in ((4, 12), (13, 18), (23, 11), (27, 22), (8, 28)):
        draw.rectangle((x, y, x + 1, y + 1), fill=accent)
    return image


def _wall():
    image = Image.new("RGBA", (CELL, CELL), "#234538")
    draw = ImageDraw.Draw(image)
    for y in (7, 16, 25):
        draw.line((0, y, 31, y), fill="#102c25", width=2)
    for y, offset in ((0, 0), (8, 5), (17, 0), (26, 5)):
        for x in range(offset, 32, 12):
            draw.line((x, y, x, min(y + 7, 31)), fill="#102c25", width=2)
    draw.line((1, 1, 30, 1), fill="#42715d")
    return image


def build():
    source = Image.open(REFERENCE).convert("RGB")
    legacy = Image.open(LEGACY).convert("RGBA")
    tiles = {}
    for name in NAMES:
        if name in REF_BOXES:
            tiles[name] = _reference_tile(source, REF_BOXES[name])
        elif name == "floor_a":
            tiles[name] = _floor("#ead09c", "#d6b67b")
        elif name == "floor_b":
            tiles[name] = _floor("#c8d8be", "#93ad91")
        elif name == "wall":
            tiles[name] = _wall()
        elif name == "stove":
            tiles[name] = _reference_tile(source, REF_BOXES["oven"])
        elif name == "matcha_station":
            tiles[name] = _reference_tile(source, REF_BOXES["milk_steamer"])
        else:
            tiles[name] = _legacy_tile(legacy, name)

    rows = (len(NAMES) + COLS - 1) // COLS
    atlas = Image.new("RGBA", (COLS * CELL, rows * CELL), (0, 0, 0, 0))
    locations = {}
    for index, name in enumerate(NAMES):
        col = index % COLS
        row = index // COLS
        atlas.alpha_composite(tiles[name], (col * CELL, row * CELL))
        locations[name] = [col, row]

    atlas.save(OUT)
    metadata = {
        "tile_size": CELL,
        "columns": COLS,
        "image_width": atlas.width,
        "image_height": atlas.height,
        "tilecount": len(NAMES),
        "tiles": locations,
    }
    with open(OUT_JSON, "w", encoding="utf-8") as handle:
        json.dump(metadata, handle, indent=2)
        handle.write("\n")
    print(f"wrote {OUT} ({atlas.width}x{atlas.height})")
    print(f"wrote {OUT_JSON} ({len(NAMES)} tiles)")


if __name__ == "__main__":
    build()
