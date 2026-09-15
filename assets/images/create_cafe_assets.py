"""Create the warm café tile sheet used by the Café Service level.

The project uses hand-authored, crisp 32px pixel art. Keeping this small
generator beside the source assets makes the sheet reproducible without
introducing a second art pipeline.
"""

import json
import os

from PIL import Image, ImageDraw


ROOT = os.path.dirname(__file__)
OUT = os.path.join(ROOT, "tiles")
os.makedirs(OUT, exist_ok=True)

SIZE = 32
COLS = 7
ROWS = 3

OUTLINE = "#3a2a1a"
FLOOR = "#ead09c"
FLOOR_LIGHT = "#f8dfac"
FLOOR_DARK = "#d6b67b"
MINT = "#b8d0bd"
WALL = "#62382e"
WALL_LIGHT = "#925441"
WOOD = "#9c603b"
WOOD_LIGHT = "#c17a4e"
WOOD_DARK = "#553021"
CREAM = "#f7e5c0"
CREAM_DARK = "#d9bd90"
TEAL = "#3f7772"
TEAL_LIGHT = "#68a39a"
BLUE = "#5e9fbd"
RED = "#c95745"
PINK = "#d98991"
GREEN = "#709b64"
YELLOW = "#efc15c"
ORANGE = "#df7b3d"
WHITE = "#fff7e6"
BLACK = "#241b18"


def base(fill=CREAM):
    image = Image.new("RGBA", (SIZE, SIZE), fill)
    return image, ImageDraw.Draw(image)


def outline_box(draw, box, fill, width=2):
    draw.rectangle(box, fill=fill, outline=OUTLINE, width=width)


def floor(fill, accent):
    image, draw = base(fill)
    draw.rectangle((0, 0, 31, 31), outline=FLOOR_DARK)
    draw.line((0, 6, 31, 6), fill=FLOOR_LIGHT)
    draw.line((0, 25, 31, 25), fill=FLOOR_DARK)
    for x, y in ((4, 12), (13, 18), (23, 11), (27, 22), (8, 28)):
        draw.rectangle((x, y, x + 1, y + 1), fill=accent)
    return image


def wall():
    image, draw = base(WALL)
    draw.rectangle((0, 0, 31, 31), fill=WALL)
    for y in (7, 16, 25):
        draw.line((0, y, 31, y), fill=OUTLINE)
    for y, offset in ((0, 0), (8, 5), (17, 0), (26, 5)):
        for x in range(offset, 32, 12):
            draw.line((x, y, x, min(y + 7, 31)), fill=OUTLINE)
    draw.line((1, 1, 30, 1), fill=WALL_LIGHT)
    return image


def counter():
    image, draw = base(CREAM)
    outline_box(draw, (1, 4, 30, 26), WOOD)
    draw.rectangle((3, 6, 28, 11), fill=WOOD_LIGHT)
    draw.line((3, 12, 28, 12), fill=CREAM)
    draw.rectangle((4, 17, 27, 24), fill=WOOD_DARK)
    draw.rectangle((5, 18, 26, 20), fill=WOOD)
    draw.rectangle((6, 22, 9, 23), fill=YELLOW)
    draw.rectangle((23, 22, 26, 23), fill=YELLOW)
    return image


def cutting_board():
    image = counter()
    draw = ImageDraw.Draw(image)
    outline_box(draw, (6, 2, 25, 10), CREAM_DARK)
    draw.line((8, 4, 22, 4), fill=CREAM)
    draw.line((10, 8, 16, 5), fill=WOOD_DARK, width=2)
    draw.line((22, 6, 27, 2), fill=WHITE, width=2)
    draw.line((25, 3, 28, 1), fill=OUTLINE)
    return image


def stove():
    image, draw = base(CREAM)
    outline_box(draw, (2, 4, 29, 25), TEAL)
    draw.rectangle((4, 6, 27, 10), fill=TEAL_LIGHT)
    draw.ellipse((7, 11, 16, 20), fill=BLACK, outline=OUTLINE, width=2)
    draw.ellipse((17, 11, 26, 20), fill=BLACK, outline=OUTLINE, width=2)
    draw.rectangle((6, 22, 25, 24), fill=WOOD_DARK)
    draw.rectangle((10, 22, 13, 23), fill=ORANGE)
    draw.rectangle((19, 22, 22, 23), fill=ORANGE)
    return image


def sink():
    image, draw = base(CREAM)
    outline_box(draw, (2, 5, 29, 25), CREAM_DARK)
    outline_box(draw, (6, 9, 25, 21), BLUE)
    draw.rectangle((8, 11, 23, 18), fill="#8cc9d9")
    draw.line((9, 18, 22, 18), fill=TEAL)
    draw.arc((18, 3, 27, 12), 180, 340, fill=OUTLINE, width=2)
    draw.line((22, 7, 22, 12), fill=OUTLINE, width=2)
    return image


def ingredient_crate(ingredient, color):
    image, draw = base(CREAM)
    outline_box(draw, (2, 7, 29, 27), WOOD)
    draw.line((4, 10, 27, 24), fill=WOOD_LIGHT, width=2)
    draw.line((27, 10, 4, 24), fill=WOOD_DARK, width=2)
    if ingredient == "tomato":
        for x, y in ((9, 13), (20, 13), (14, 20), (23, 21)):
            draw.ellipse((x - 3, y - 3, x + 3, y + 3), fill=RED, outline=OUTLINE)
            draw.rectangle((x - 1, y - 4, x + 1, y - 2), fill=GREEN)
    elif ingredient == "patty":
        for x, y in ((10, 14), (21, 14), (15, 21)):
            draw.ellipse((x - 4, y - 2, x + 4, y + 2), fill=WOOD_DARK, outline=OUTLINE)
            draw.rectangle((x - 2, y - 1, x + 2, y), fill=WOOD)
    else:
        for x, y in ((10, 14), (21, 14), (15, 21)):
            draw.ellipse((x - 4, y - 2, x + 4, y + 2), fill=YELLOW, outline=OUTLINE)
            draw.line((x - 2, y - 1, x + 2, y - 1), fill=CREAM)
    return image


def plate_stack():
    image, draw = base(CREAM)
    outline_box(draw, (3, 18, 28, 25), WOOD_DARK)
    for y in (8, 11, 14, 17):
        draw.ellipse((6, y, 25, y + 6), fill=WHITE, outline=OUTLINE)
        draw.line((10, y + 3, 21, y + 3), fill=CREAM_DARK)
    return image


def serving_window():
    image, draw = base(CREAM)
    outline_box(draw, (1, 3, 30, 25), WOOD_DARK)
    draw.rectangle((5, 7, 26, 18), fill="#f3c86a", outline=OUTLINE, width=2)
    draw.rectangle((7, 9, 24, 16), fill="#ffe6a0")
    draw.rectangle((7, 20, 24, 23), fill=WOOD)
    draw.ellipse((14, 25, 18, 29), fill=YELLOW, outline=OUTLINE)
    return image


def trash_bin():
    image, draw = base(CREAM)
    outline_box(draw, (7, 8, 25, 27), GREEN)
    draw.rectangle((5, 6, 27, 10), fill=GREEN, outline=OUTLINE, width=2)
    draw.line((12, 12, 12, 24), fill="#42634a", width=2)
    draw.line((20, 12, 20, 24), fill="#42634a", width=2)
    return image


def fire():
    image, draw = base(CREAM)
    draw.rectangle((3, 26, 28, 28), fill=OUTLINE)
    draw.polygon([(6, 26), (7, 16), (11, 20), (14, 8), (18, 19), (23, 12), (26, 26)], fill=RED, outline=OUTLINE)
    draw.polygon([(10, 26), (12, 18), (15, 21), (17, 13), (20, 22), (23, 26)], fill=ORANGE, outline=OUTLINE)
    draw.polygon([(14, 26), (16, 19), (19, 24), (20, 26)], fill=YELLOW)
    for x, y in ((7, 7), (25, 5), (28, 10)):
        draw.rectangle((x, y, x + 1, y + 1), fill=BLACK)
    return image


def dish_rack():
    image, draw = base(CREAM)
    outline_box(draw, (2, 11, 29, 27), TEAL)
    draw.rectangle((4, 14, 27, 17), fill=TEAL_LIGHT)
    draw.rectangle((4, 23, 27, 25), fill=WOOD_DARK)
    for x in (8, 14, 20, 26):
        draw.ellipse((x - 3, 6, x + 3, 14), fill=WHITE, outline=OUTLINE)
        draw.line((x - 2, 10, x + 2, 10), fill=CREAM_DARK)
    return image


def ramen_crate():
    image, draw = base(CREAM)
    outline_box(draw, (2, 12, 29, 27), WOOD)
    draw.rectangle((5, 14, 26, 25), fill=WOOD_LIGHT)
    draw.ellipse((7, 10, 24, 23), fill=CREAM, outline=OUTLINE, width=2)
    draw.ellipse((10, 13, 21, 20), fill="#d99b50", outline=OUTLINE)
    draw.arc((11, 14, 20, 20), 20, 160, fill=RED, width=2)
    draw.line((12, 16, 19, 18), fill=YELLOW, width=2)
    draw.rectangle((13, 12, 15, 14), fill=GREEN)
    return image


def sushi_crate():
    image, draw = base(CREAM)
    outline_box(draw, (2, 12, 29, 27), WOOD)
    draw.rectangle((5, 14, 26, 25), fill=WOOD_LIGHT)
    for x, y, c in ((9, 17, RED), (16, 17, GREEN), (22, 17, PINK), (12, 22, YELLOW), (20, 22, BLUE)):
        draw.rectangle((x - 3, y - 2, x + 3, y + 2), fill=BLACK, outline=OUTLINE)
        draw.rectangle((x - 1, y - 1, x + 2, y + 1), fill=c)
    return image


def pizza_crate():
    image, draw = base(CREAM)
    outline_box(draw, (2, 12, 29, 27), WOOD)
    draw.rectangle((5, 14, 26, 25), fill=WOOD_LIGHT)
    draw.ellipse((7, 9, 24, 23), fill=CREAM, outline=OUTLINE, width=2)
    draw.polygon([(9, 12), (22, 15), (13, 21)], fill=ORANGE, outline=OUTLINE)
    for x, y in ((13, 15), (17, 17), (14, 19)):
        draw.rectangle((x, y, x + 2, y + 1), fill=RED)
    return image


def plating_counter():
    image = counter()
    draw = ImageDraw.Draw(image)
    draw.ellipse((6, 7, 15, 13), fill=WHITE, outline=OUTLINE)
    draw.ellipse((17, 7, 26, 13), fill=WHITE, outline=OUTLINE)
    draw.rectangle((9, 9, 12, 11), fill=GREEN)
    draw.rectangle((20, 9, 23, 11), fill=ORANGE)
    return image


def serving_cloche():
    image, draw = base(CREAM)
    draw.rectangle((3, 23, 28, 26), fill=WOOD_DARK)
    draw.ellipse((6, 9, 26, 25), fill=CREAM, outline=OUTLINE, width=2)
    draw.rectangle((7, 17, 25, 23), fill="#ecd29d")
    draw.ellipse((14, 5, 18, 9), fill=YELLOW, outline=OUTLINE)
    draw.arc((9, 12, 23, 23), 200, 340, fill=WHITE, width=2)
    return image


def sauce_tray():
    image, draw = base(CREAM)
    outline_box(draw, (3, 17, 29, 26), WOOD_DARK)
    for x, color in ((8, RED), (16, YELLOW), (24, GREEN)):
        draw.rectangle((x - 3, 10, x + 3, 21), fill=color, outline=OUTLINE)
        draw.rectangle((x - 2, 7, x + 2, 11), fill=CREAM, outline=OUTLINE)
        draw.rectangle((x - 1, 5, x + 1, 8), fill=OUTLINE)
    return image


TILES = {
    "floor_a": floor(FLOOR, FLOOR_DARK),
    "floor_b": floor(MINT, "#8eaa91"),
    "wall": wall(),
    "counter": counter(),
    "cutting_board": cutting_board(),
    "stove": stove(),
    "sink": sink(),
    "crate_tomato": ingredient_crate("tomato", RED),
    "crate_patty": ingredient_crate("patty", WOOD_DARK),
    "crate_bun": ingredient_crate("bun", YELLOW),
    "plate_stack": plate_stack(),
    "serving_window": serving_window(),
    "trash_bin": trash_bin(),
    "fire": fire(),
    "dish_rack": dish_rack(),
    "dish_crate_ramen": ramen_crate(),
    "dish_crate_sushi": sushi_crate(),
    "dish_crate_pizza": pizza_crate(),
    "plating_counter": plating_counter(),
    "serving_cloche": serving_cloche(),
    "sauce_tray": sauce_tray(),
}

sheet = Image.new("RGBA", (COLS * SIZE, ROWS * SIZE), (0, 0, 0, 0))
positions = {}
for index, (name, tile) in enumerate(TILES.items()):
    col = index % COLS
    row = index // COLS
    sheet.alpha_composite(tile, (col * SIZE, row * SIZE))
    positions[name] = [col, row]

sheet_path = os.path.join(OUT, "cafe_dishes_tiles.png")
json_path = os.path.join(OUT, "cafe_dishes_tiles.json")
sheet.save(sheet_path)
with open(json_path, "w", encoding="utf-8") as handle:
    json.dump({"tile_size": SIZE, "tiles": positions}, handle, indent=2)
    handle.write("\n")

print(f"wrote {sheet_path} and {json_path}")
