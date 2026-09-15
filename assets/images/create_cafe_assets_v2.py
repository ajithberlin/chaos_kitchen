"""Build the Café Service 32x32 atlas and drink item sheet.

The atlas is intentionally assembled from strict 32px cells.  The four drink
sprites and espresso machine are extracted AI assets; the repeatable ground
and small station silhouettes are authored here so their edges stay grid-safe.
Run the packer from the tile-object-extractor skill after this script:

  python3 create_cafe_assets_v2.py --work-dir /private/tmp/cafe_rebuild
  python3 .../pack_tileset.py --in-dir /private/tmp/cafe_rebuild/atlas_input \
      --out tiles/cafe_dishes_tiles.png --map /private/tmp/cafe_rebuild/gid_map.json \
      --cols 16
"""

import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw


CELL = 32
INK = (48, 31, 25, 255)
ESPRESSO = (78, 43, 29, 255)
ESPRESSO_DARK = (48, 28, 23, 255)
CREAM = (247, 225, 184, 255)
CREAM_HI = (255, 244, 214, 255)
CREAM_SHADOW = (202, 162, 112, 255)
WOOD = (129, 72, 44, 255)
WOOD_HI = (183, 111, 65, 255)
WOOD_DARK = (88, 43, 31, 255)
SAGE = (104, 145, 102, 255)
SAGE_DARK = (57, 91, 66, 255)
SAGE_HI = (174, 204, 145, 255)
STEEL = (106, 129, 139, 255)
STEEL_HI = (177, 198, 199, 255)
BRASS = (214, 156, 56, 255)
BRASS_HI = (255, 212, 104, 255)
STRAWBERRY = (214, 92, 96, 255)
PINK_HI = (247, 157, 156, 255)
MATCHA = (143, 181, 70, 255)
YELLOW = (243, 191, 82, 255)
BLUE = (103, 177, 192, 255)


def blank():
    return Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))


def rect(draw, box, fill, outline=INK, width=1):
    draw.rectangle(box, fill=fill, outline=outline, width=width)


def floor(fill, seed):
    image = Image.new("RGBA", (CELL, CELL), fill)
    draw = ImageDraw.Draw(image)
    # A quiet terrazzo texture: no edge frame, so copies meet seamlessly.
    for x, y, color in (
        (4, 5, seed), (14, 11, CREAM_SHADOW), (25, 6, seed),
        (7, 23, CREAM_HI), (19, 27, seed), (28, 19, CREAM_SHADOW),
    ):
        draw.rectangle((x, y, x + 1, y + 1), fill=color)
    draw.point((2, 16), fill=CREAM_SHADOW)
    draw.point((30, 13), fill=CREAM_HI)
    return image


def wall():
    image = Image.new("RGBA", (CELL, CELL), ESPRESSO)
    draw = ImageDraw.Draw(image)
    for y in (7, 15, 23, 31):
        draw.line((0, y, 31, y), fill=ESPRESSO_DARK)
        if y < 31:
            draw.line((0, y - 1, 31, y - 1), fill=WOOD_HI)
    for y, offset in ((0, 0), (8, 6), (16, 0), (24, 6)):
        for x in range(offset, CELL, 12):
            draw.line((x, y, x, min(y + 6, 31)), fill=ESPRESSO_DARK)
    return image


def counter():
    image = blank()
    draw = ImageDraw.Draw(image)
    # Rounded slab with a dark toe-kick and a cream service surface.
    rect(draw, (1, 7, 30, 27), WOOD_DARK, width=2)
    rect(draw, (3, 5, 28, 20), WOOD, width=1)
    draw.line((4, 8, 27, 8), fill=WOOD_HI, width=2)
    draw.line((4, 18, 27, 18), fill=CREAM_SHADOW)
    draw.rectangle((5, 22, 26, 25), fill=ESPRESSO_DARK)
    draw.rectangle((7, 23, 11, 24), fill=WOOD_HI)
    draw.rectangle((21, 23, 25, 24), fill=WOOD_HI)
    return image


def cutting_board():
    image = counter()
    draw = ImageDraw.Draw(image)
    rect(draw, (5, 3, 26, 10), CREAM_SHADOW, width=1)
    draw.line((7, 5, 23, 5), fill=CREAM_HI)
    draw.line((11, 8, 18, 4), fill=WOOD_DARK, width=2)
    draw.line((20, 6, 26, 2), fill=STEEL_HI, width=1)
    draw.rectangle((24, 2, 27, 3), fill=INK)
    return image


def stove():
    image = station_base()
    draw = ImageDraw.Draw(image)
    rect(draw, (3, 6, 28, 23), SAGE_DARK, width=1)
    draw.rectangle((5, 8, 26, 11), fill=SAGE)
    draw.ellipse((7, 12, 16, 20), fill=ESPRESSO_DARK, outline=INK)
    draw.ellipse((17, 12, 26, 20), fill=ESPRESSO_DARK, outline=INK)
    draw.rectangle((10, 22, 21, 24), fill=BRASS)
    return image


def sink():
    image = station_base()
    draw = ImageDraw.Draw(image)
    rect(draw, (3, 7, 28, 23), CREAM_SHADOW, width=1)
    rect(draw, (6, 10, 25, 20), BLUE, width=1)
    draw.rectangle((8, 12, 23, 18), fill=(139, 207, 214, 255))
    draw.arc((18, 3, 27, 12), 180, 340, fill=INK, width=2)
    draw.line((22, 7, 22, 12), fill=INK, width=1)
    return image


def ingredient_crate(kind):
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (2, 12, 29, 28), WOOD_DARK, width=1)
    draw.rectangle((4, 14, 27, 25), fill=WOOD)
    draw.line((5, 16, 26, 24), fill=WOOD_HI)
    draw.line((26, 16, 5, 24), fill=WOOD_DARK)
    color = {
        "tomato": STRAWBERRY,
        "patty": ESPRESSO_DARK,
        "bun": YELLOW,
    }[kind]
    for x, y in ((10, 17), (18, 17), (14, 22)):
        draw.ellipse((x - 3, y - 2, x + 3, y + 2), fill=color, outline=INK)
    return image


def plate_stack():
    image = station_base()
    draw = ImageDraw.Draw(image)
    for y in (7, 10, 13, 16):
        draw.ellipse((7, y, 24, y + 7), fill=CREAM_HI, outline=INK)
        draw.line((10, y + 3, 21, y + 3), fill=CREAM_SHADOW)
    return image


def station_base():
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (2, 21, 29, 28), WOOD_DARK, width=1)
    draw.rectangle((4, 22, 27, 25), fill=WOOD)
    draw.line((5, 22, 26, 22), fill=WOOD_HI)
    return image


def coffee_machine(source_dir):
    source = Image.open(source_dir / "espresso_machine.png").convert("RGBA")
    source = source.resize((30, 30), Image.Resampling.NEAREST)
    image = blank()
    image.alpha_composite(source, (1, 0))
    return image


def latte_station():
    image = station_base()
    draw = ImageDraw.Draw(image)
    # Milk pitcher + steaming cup: intentionally distinct from the drink icon.
    rect(draw, (4, 8, 15, 21), STEEL, width=1)
    draw.rectangle((6, 10, 13, 18), fill=STEEL_HI)
    draw.line((7, 12, 12, 12), fill=CREAM_HI)
    draw.arc((11, 10, 18, 18), 270, 90, fill=INK, width=1)
    draw.ellipse((18, 12, 27, 20), fill=CREAM_HI, outline=INK)
    draw.ellipse((20, 14, 25, 18), fill=ESPRESSO, outline=WOOD_DARK)
    draw.line((21, 15, 24, 17), fill=CREAM_HI)
    draw.line((23, 10, 24, 7), fill=CREAM_HI)
    return image


def milkshake_blender():
    image = station_base()
    draw = ImageDraw.Draw(image)
    draw.polygon([(8, 6), (23, 6), (21, 21), (10, 21)], fill=STEEL_HI, outline=INK)
    draw.polygon([(10, 11), (22, 11), (21, 20), (11, 20)], fill=STRAWBERRY)
    draw.rectangle((13, 3, 18, 7), fill=CREAM_HI, outline=INK)
    draw.line((15, 3, 15, 1), fill=INK, width=1)
    draw.rectangle((5, 23, 26, 26), fill=STEEL, outline=INK)
    draw.rectangle((12, 24, 19, 25), fill=STRAWBERRY)
    return image


def matcha_station():
    image = station_base()
    draw = ImageDraw.Draw(image)
    draw.ellipse((5, 11, 24, 24), fill=CREAM_HI, outline=INK)
    draw.ellipse((8, 13, 21, 21), fill=MATCHA, outline=SAGE_DARK)
    draw.line((21, 7, 27, 2), fill=WOOD_DARK, width=2)
    draw.line((22, 8, 28, 3), fill=WOOD_HI)
    draw.line((23, 9, 29, 4), fill=CREAM_HI)
    return image


def cup_stack():
    image = station_base()
    draw = ImageDraw.Draw(image)
    for y in (7, 10, 13):
        draw.ellipse((7, y, 21, y + 7), fill=CREAM_HI, outline=INK)
        draw.arc((9, y + 2, 19, y + 6), 0, 180, fill=SAGE)
    draw.rectangle((21, 13, 25, 22), fill=STEEL_HI, outline=INK)
    draw.line((23, 15, 23, 20), fill=STEEL)
    return image


def pastry_case():
    image = station_base()
    draw = ImageDraw.Draw(image)
    rect(draw, (3, 7, 28, 22), STEEL, width=1)
    draw.rectangle((5, 9, 26, 18), fill=CREAM_HI)
    draw.line((5, 19, 26, 19), fill=STEEL_HI)
    draw.ellipse((8, 12, 14, 16), fill=WOOD_HI, outline=WOOD_DARK)
    draw.arc((9, 12, 13, 15), 180, 350, fill=CREAM_HI)
    draw.ellipse((17, 12, 23, 16), fill=STRAWBERRY, outline=WOOD_DARK)
    return image


def menu_board():
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (4, 5, 27, 25), WOOD_DARK, width=1)
    draw.rectangle((7, 8, 24, 21), fill=CREAM_HI)
    draw.line((10, 11, 21, 11), fill=ESPRESSO, width=1)
    draw.line((10, 14, 20, 14), fill=SAGE_DARK, width=1)
    draw.line((10, 17, 22, 17), fill=STRAWBERRY, width=1)
    draw.rectangle((10, 19, 15, 20), fill=YELLOW)
    return image


def dish_rack():
    image = station_base()
    draw = ImageDraw.Draw(image)
    rect(draw, (3, 13, 28, 25), SAGE_DARK, width=1)
    draw.rectangle((5, 21, 26, 23), fill=WOOD_HI)
    for x in (8, 14, 20, 26):
        draw.ellipse((x - 3, 6, x + 3, 15), fill=CREAM_HI, outline=INK)
        draw.line((x - 2, 10, x + 2, 10), fill=CREAM_SHADOW)
    return image


def drink_crate(color, icon):
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (2, 12, 29, 28), WOOD_DARK, width=1)
    draw.rectangle((4, 14, 27, 25), fill=WOOD)
    draw.line((5, 16, 26, 24), fill=WOOD_HI)
    draw.line((26, 16, 5, 24), fill=WOOD_DARK)
    draw.ellipse((9, 7, 23, 20), fill=color, outline=INK)
    draw.rectangle((11, 9, 21, 18), fill=icon)
    draw.rectangle((13, 10, 19, 11), fill=CREAM_HI)
    return image


def dish_crate(kind):
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (2, 12, 29, 28), WOOD_DARK, width=1)
    draw.rectangle((4, 14, 27, 25), fill=WOOD)
    if kind == "ramen":
        draw.ellipse((7, 7, 24, 21), fill=CREAM_HI, outline=INK)
        draw.ellipse((10, 10, 21, 18), fill=(190, 117, 54, 255), outline=ESPRESSO)
        draw.arc((11, 12, 20, 18), 20, 160, fill=STRAWBERRY, width=1)
    elif kind == "sushi":
        for x, color in ((9, STRAWBERRY), (16, MATCHA), (23, YELLOW)):
            rect(draw, (x - 3, 11, x + 3, 16), ESPRESSO_DARK, width=1)
            draw.rectangle((x - 1, 12, x + 2, 15), fill=color)
    else:
        draw.polygon([(7, 10), (24, 13), (14, 22)], fill=YELLOW, outline=INK)
        for x, y in ((13, 14), (17, 17), (14, 19)):
            draw.rectangle((x, y, x + 2, y + 1), fill=STRAWBERRY)
    return image


def plating_counter():
    image = counter()
    draw = ImageDraw.Draw(image)
    draw.ellipse((5, 8, 15, 15), fill=CREAM_HI, outline=INK)
    draw.ellipse((17, 8, 27, 15), fill=CREAM_HI, outline=INK)
    draw.ellipse((8, 10, 12, 13), fill=STRAWBERRY, outline=ESPRESSO)
    draw.ellipse((20, 10, 24, 13), fill=MATCHA, outline=SAGE_DARK)
    return image


def serving_cloche():
    image = blank()
    draw = ImageDraw.Draw(image)
    draw.rectangle((3, 24, 28, 27), fill=WOOD_DARK)
    draw.ellipse((6, 9, 26, 25), fill=CREAM_HI, outline=INK)
    draw.rectangle((7, 18, 25, 23), fill=CREAM_SHADOW)
    draw.ellipse((14, 5, 18, 10), fill=BRASS, outline=INK)
    draw.arc((9, 12, 23, 23), 200, 340, fill=CREAM_HI, width=1)
    return image


def sauce_tray():
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (3, 18, 29, 27), WOOD_DARK, width=1)
    for x, color in ((8, STRAWBERRY), (16, YELLOW), (24, MATCHA)):
        draw.rectangle((x - 3, 10, x + 3, 22), fill=color, outline=INK)
        draw.rectangle((x - 2, 7, x + 2, 11), fill=CREAM_HI, outline=INK)
        draw.rectangle((x - 1, 5, x + 1, 8), fill=INK)
    return image


def serving_window():
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (1, 4, 30, 26), WOOD_DARK, width=2)
    draw.rectangle((5, 8, 26, 19), fill=ESPRESSO_DARK)
    draw.rectangle((7, 10, 24, 17), fill=CREAM_HI)
    draw.rectangle((7, 20, 24, 23), fill=WOOD)
    draw.rectangle((11, 12, 20, 15), fill=SAGE)
    return image


def trash_bin():
    image = blank()
    draw = ImageDraw.Draw(image)
    rect(draw, (7, 8, 25, 27), SAGE_DARK, width=1)
    rect(draw, (5, 6, 27, 10), SAGE, width=1)
    draw.line((12, 12, 12, 24), fill=SAGE_HI)
    draw.line((20, 12, 20, 24), fill=SAGE_HI)
    return image


def fire():
    image = blank()
    draw = ImageDraw.Draw(image)
    draw.rectangle((3, 26, 28, 28), fill=INK)
    draw.polygon([(6, 26), (8, 16), (12, 20), (15, 8), (19, 19), (24, 12), (27, 26)], fill=STRAWBERRY, outline=INK)
    draw.polygon([(10, 26), (13, 18), (16, 21), (18, 13), (22, 23), (24, 26)], fill=(237, 135, 54, 255), outline=INK)
    draw.polygon([(14, 26), (16, 19), (20, 24), (20, 26)], fill=YELLOW)
    return image


def build_tiles(source_dir, out_dir):
    drink_sources = {
        "coffee": Image.open(source_dir / "drink_coffee.png").convert("RGBA"),
        "latte": Image.open(source_dir / "drink_latte.png").convert("RGBA"),
        "milkshake": Image.open(source_dir / "drink_milkshake.png").convert("RGBA"),
        "matcha_latte": Image.open(source_dir / "drink_matcha_latte.png").convert("RGBA"),
    }
    tiles = {
        "floor_a": floor((214, 193, 159, 255), (191, 167, 129, 255)),
        "floor_b": floor((185, 202, 174, 255), (145, 170, 140, 255)),
        "wall": wall(),
        "counter": counter(),
        "cutting_board": cutting_board(),
        "stove": stove(),
        "sink": sink(),
        "crate_tomato": ingredient_crate("tomato"),
        "crate_patty": ingredient_crate("patty"),
        "crate_bun": ingredient_crate("bun"),
        "plate_stack": plate_stack(),
        "coffee_machine": coffee_machine(source_dir),
        "latte_station": latte_station(),
        "milkshake_blender": milkshake_blender(),
        "matcha_station": matcha_station(),
        "cup_stack": cup_stack(),
        "pastry_case": pastry_case(),
        "menu_board": menu_board(),
        "dish_rack": dish_rack(),
        "drink_crate_coffee": drink_crate(ESPRESSO, (74, 39, 27, 255)),
        "drink_crate_latte": drink_crate(CREAM, (177, 113, 62, 255)),
        "drink_crate_milkshake": drink_crate(STRAWBERRY, PINK_HI),
        "drink_crate_matcha": drink_crate(MATCHA, SAGE_HI),
        "dish_crate_ramen": dish_crate("ramen"),
        "dish_crate_sushi": dish_crate("sushi"),
        "dish_crate_pizza": dish_crate("pizza"),
        "plating_counter": plating_counter(),
        "serving_cloche": serving_cloche(),
        "sauce_tray": sauce_tray(),
        "serving_window": serving_window(),
        "trash_bin": trash_bin(),
        "fire": fire(),
    }
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, image in tiles.items():
        image.save(out_dir / f"{name}.png")

    item_sheet = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    item_json = {
        "tile_size": CELL,
        "columns": 4,
        "image_width": CELL * 4,
        "image_height": CELL,
        "tilecount": 4,
        "tiles": {},
    }
    for col, name in enumerate(("coffee", "latte", "milkshake", "matcha_latte")):
        item_sheet.alpha_composite(drink_sources[name], (col * CELL, 0))
        item_json["tiles"][f"drink_{name}"] = [col, 0]
    item_sheet.save(out_dir.parent / "cafe_drinks.png")
    with (out_dir.parent / "cafe_drinks.json").open("w", encoding="utf-8") as handle:
        json.dump(item_json, handle, indent=2)
        handle.write("\n")
    print(f"created {len(tiles)} café atlas cells in {out_dir}")
    print(f"created café drink sheet at {out_dir.parent / 'cafe_drinks.png'}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--work-dir", required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parent
    build_tiles(root / "source" / "cafe", Path(args.work_dir) / "atlas_input")


if __name__ == "__main__":
    main()
