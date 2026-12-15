"""Bake kOZ Kitchen's diamond tiles and level cards. Requires Python 3 and Pillow."""

import json
import math
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw
from oz_pantry import build as build_pantry
from build_service_art import build as build_service_art

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "assets/images/tiles"
CARDS = ROOT / "assets/images/ui/generated/levels"
INK = "#302c39"
CREAM = "#fff0ce"
BRASS = "#efb955"
# Ceramic, alternate ceramic, cabinet enamel, accent glaze
PALETTES = {
    "kitchen": ("#ffdc78", "#f2bb59", "#188d79", "#ffb844"),
    "cafe": ("#efc6df", "#d9afe1", "#764d9d", "#fcc74e"),
    "pancake": ("#ffdb86", "#f0ba68", "#388668", "#eb5861"),
    "singapore": ("#bbe8bf", "#9ad4b0", "#18746d", "#e77bab"),
    "chinese": ("#ffc394", "#f59b7c", "#9e375d", "#f9cb55"),
    "hotpot": ("#c8adec", "#ae91d7", "#5f4490", "#6ef1bd"),
    "burger": ("#ffd68b", "#eba365", "#943955", "#ffb13b"),
    "hawker": ("#f9c89f", "#f4ae8c", "#3f9070", "#d93462"),
    "tram": ("#b2e7ed", "#99cadf", "#5765a7", "#feca46"),
    "terminal": ("#a8e9c2", "#8ad9ba", "#07856b", "#ffd85b"),
    "ferry": ("#abbced", "#929fda", "#375791", "#f8b952"),
}


def read(path):
    return json.loads((ROOT / path).read_text())


def shade(color, factor):
    return tuple(min(255, round(v * factor)) for v in ImageColor.getrgb(color))


class Tile:
    """Integer-raster solids on a 32-unit square. Floor centre is (32, 48)."""

    def __init__(self):
        self.image = Image.new("RGBA", (64, 64))
        self.draw = ImageDraw.Draw(self.image)

    @staticmethod
    def point(u, v, z):
        return (min(63, round(32 + u - v)), min(63, math.floor(32 + (u + v) / 2 - z)))

    def face(self, vertices, color):
        self.draw.polygon([self.point(*p) for p in vertices], fill=color)

    def box(self, u, v, w, d, base, h, color):
        r, b, top = u + w, v + d, base + h
        self.face(
            [(u, b, base), (r, b, base), (r, b, top), (u, b, top)], shade(color, 0.77)
        )
        self.face(
            [(r, v, base), (r, b, base), (r, b, top), (r, v, top)], shade(color, 0.55)
        )
        self.face([(u, v, top), (r, v, top), (r, b, top), (u, b, top)], color)

    def line(self, a, b, color, width=1):
        self.draw.line([self.point(*a), self.point(*b)], fill=color, width=width)


def make_tile(name, tile, palette, icon=None, frame=0):
    floor, alt, enamel, accent = palette
    t = Tile()
    d = t.draw
    if name == "queue_deck":
        t.box(0, 0, 32, 32, 0, 1, "#9f5832")
        for u in (1, 9, 17, 25):
            t.box(u, 1, 6, 30, 1, 1, "#f7b542")
            t.line((u + 2, 6, 2), (u + 2, 18, 2), "#ffe985")
        t.box(2, 2, 3, 3, 2, 1, BRASS)
    elif name.startswith("belt_"):
        t.box(1, 2, 30, 28, 0, 13, enamel)
        t.box(0, 1, 32, 30, 13, 2, "#676775")
        t.box(0, 4, 32, 24, 15, 1, "#424750")
        forward = name == "belt_e"
        for k in range(0, 32, 8):
            u = (k + (frame * 2 if forward else -frame * 2)) % 32
            t.line((u, 4, 16), (u, 27, 16), "#69757b", 2)
        sign = 1 if forward else -1
        for u in (8, 21):
            t.line((u, 10, 17), (u + 4 * sign, 16, 17), BRASS, 2)
            t.line((u + 4 * sign, 16, 17), (u, 22, 17), BRASS, 2)
        for k in (5, 24):
            x, y = t.point(k, 30, 7)
            d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=INK, outline=BRASS)
    elif name == "rail_track":
        for u in (4, 16, 28):
            t.box(u, 3, 3, 26, 0, 2, "#836c59")
        for v in (8, 23):
            t.box(0, v, 32, 2, 2, 2, "#8e9a96")
    elif name == "rail_cart":
        for u in (6, 23):
            for v in (6, 23):
                x, y = t.point(u, v, 4)
                d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=INK, outline="#778183")
        t.box(2, 3, 28, 26, 5, 7, enamel)
        t.box(0, 1, 32, 30, 12, 3, accent)
        t.box(2, 3, 28, 26, 15, 1, "#dec5a3")
        t.box(5, 25, 2, 2, 16, 6, BRASS)
        t.box(25, 25, 2, 2, 16, 6, BRASS)
        t.box(5, 25, 22, 2, 22, 2, BRASS)
    elif name.startswith("gate_"):
        closed = name == "gate_closed"
        for u in (3, 24):
            t.box(u, 13, 5, 6, 0, 3, INK)
            t.box(u + 1, 14, 3, 4, 3, 9, enamel)
            t.box(u, 13, 5, 6, 12, 2, "#ec7559" if closed else "#83cb91")
        h = 12 if closed else 1
        for i in range(6):
            t.box(4 + 4 * i, 15, 4, 3, h, 3, CREAM if i % 2 else accent)
    elif name.startswith("flame_"):
        wobble = [0, 3, -2, 1][frame]
        for x, y, w, h in [(24, 24, 9, 17), (34, 23, 10, 27), (41, 25, 6, 16)]:
            d.polygon(
                [
                    (x - w, y),
                    (x - w + 2, y - 10),
                    (x - 3, y - 5),
                    (x + wobble, y - h),
                    (x + 4, y - h + 10),
                    (x + w, y - 8),
                    (x + w - 2, y + 1),
                    (x, y + 4),
                ],
                fill="#da4f32",
            )
            d.polygon(
                [(x - 4, y), (x + 1, y - h // 2), (x + 5, y), (x + 1, y + 3)],
                fill="#ffc454",
            )
        d.rectangle((30 + wobble, 0, 32 + wobble, 2), fill="#ffda79")
    elif name.startswith("floor"):
        c = floor if name == "floor_a" else alt
        t.box(0, 0, 32, 32, 0, 0, shade_hex(c, 0.82))
        # Running bond of gilded bricks. Keep the original diamond footprint.
        for row in range(2):
            v = 1 + 16 * row
            edges = [1, 16, 31] if row == 0 else [1, 8, 24, 31]
            for left, right in zip(edges, edges[1:]):
                t.box(left, v, right-left-1, 14, 0, 0, c)
                t.line((left, v, 0), (right-1, v, 0), shade(c, 1.13))
                t.line((left, v+13, 0), (right-1, v+13, 0), shade(c, 0.94))
        if name == "floor_a":
            d.line((31, 44, 31, 51), fill=shade(c, 1.12))
            d.line((26, 47, 36, 47), fill=shade(c, 1.12))
    elif name.startswith("wall"):
        low = name == "wall_low"
        h = 5 if low else 22
        t.box(0, 0, 32, 32, 0, h, enamel)
        t.box(0, 0, 32, 32, h - 4, 2, accent)
        t.box(0, 0, 32, 32, h, 2, shade_hex(enamel, 1.2))
        # Tile joints, brass rivets and a narrow contrast band delineate the rail.
        t.line((2, 2, h + 2), (29, 2, h + 2), shade(enamel, 1.42))
        t.line((2, 3, h + 2), (2, 29, h + 2), shade(enamel, 1.39))
        for u, v in [(5, 5), (26, 26)]:
            x, y = t.point(u, v, h + 2)
            d.rectangle((x - 1, y, x + 1, y + 1), fill=BRASS)
        if low and palette == PALETTES["ferry"]:
            t.box(12, 12, 8, 8, h + 2, 4, INK)
            t.box(11, 11, 10, 10, h + 6, 2, "#8f9aa0")
        if name == "wall_herbs":
            if palette == PALETTES["ferry"]:
                # A life ring hangs from its stand on the upper deck.
                t.box(12, 12, 7, 7, h + 2, 11, enamel)
                d.ellipse((23, 3, 41, 21), fill=INK)
                d.ellipse((24, 3, 40, 19), fill=CREAM)
                for start in (5, 95, 185, 275):
                    d.pieslice((24, 3, 40, 19), start, start + 38, fill=accent)
                d.ellipse((28, 7, 36, 15), fill=enamel)
            else:
                t.box(7, 11, 18, 11, h + 2, 4, "#b87550")
                for x, y in [(25, 17), (33, 14), (38, 17)]:
                    d.polygon(
                        [
                            (x, y + 2),
                            (x - 6, y - 6),
                            (x - 4, y - 10),
                            (x, y - 6),
                            (x + 3, y - 13),
                            (x + 6, y - 10),
                            (x + 3, y),
                        ],
                        fill="#45795b",
                    )
                    d.line([(x, y), (x + 3, y - 8)], fill="#8ab66e", width=2)
                # Scarlet poppies with dark centres above the hedge.
                for x, y in [(22, 9), (32, 5), (41, 11)]:
                    d.ellipse((x-4,y-3,x+4,y+3), fill="#a92d57")
                    d.ellipse((x-3,y-3,x+3,y+1), fill="#ff5555")
                    d.rectangle((x-1,y,x+1,y+1), fill=INK)
                    d.point((x-2,y-2), fill=CREAM)
        if not low:
            for k in [5, 16, 27]:
                t.line((k, 32, 3), (k, 32, 15), shade(enamel, 0.53))
                t.line((32, k, 3), (32, k, 15), shade(enamel, 0.40))
            if name == "wall_light":
                # Emerald palace turrets with contrasting facets and gold finials.
                for x, y, h in [(21,23,12),(42,23,15),(32,27,24)]:
                    d.polygon([(x-6,y),(x-6,y-h+6),(x,y-h),(x+6,y-h+6),(x+6,y),(x,y+3)],fill=INK)
                    d.polygon([(x-5,y),(x-5,y-h+6),(x,y-h+1),(x,y+2)],fill="#22daa1")
                    d.polygon([(x,y+2),(x,y-h+1),(x+5,y-h+6),(x+5,y)],fill="#007268")
                    d.line((x-3,y-h+6,x-3,y-2),fill="#baffe0")
                    d.rectangle((x-1,y-h-2,x+1,y-h),fill=BRASS)
                    d.line((x-4,y-1,x+4,y-1), fill=BRASS)
                for x, y in [(17, 40), (46, 40)]:
                    d.ellipse((x - 4, y - 5, x + 4, y + 3), fill=INK)
                    d.ellipse((x - 3, y - 4, x + 3, y + 2), fill=BRASS)
                    d.rectangle((x - 1, y - 3, x + 1, y), fill=CREAM)
    elif name.endswith("plant"):
        t.box(9, 9, 14, 14, 1, 10, "#b96f50")
        t.box(8, 8, 16, 16, 10, 3, "#e59d69")
        for x, y, dx, dy, c in [
            (31, 36, -13, -11, "#428167"),
            (33, 33, 11, -16, "#427758"),
            (32, 34, -3, -23, "#5d985e"),
            (32, 34, 13, -7, "#81ab62"),
            (31, 36, -9, -15, "#96b966"),
        ]:
            d.polygon(
                [
                    (x, y),
                    (x + dx - 3, y + dy + 4),
                    (x + dx, y + dy),
                    (x + dx + 4, y + dy + 4),
                ],
                fill=c,
            )
    elif name.endswith(("chair", "table")) or name == "booth":
        chair = name.endswith("chair")
        s, h = (14, 10) if chair else (26, 17)
        a = (32 - s) // 2
        for u, v in [(a, a), (a + s - 3, a), (a, a + s - 3), (a + s - 3, a + s - 3)]:
            t.box(u, v, 3, 3, 0, h, "#825947")
        t.box(a - 1, a - 1, s + 2, s + 2, h, 3, enamel if chair else "#ca9465")
        if chair or name == "booth":
            t.box(a, a - 1, s, 3, h + 3, 9, enamel)
        else:
            t.box(12, 11, 8, 10, h + 3, 1, CREAM)
            d.rectangle((32, 21, 35, 27), fill=accent)
    elif name.endswith("lamp"):
        t.box(11, 11, 10, 10, 0, 3, enamel)
        t.box(15, 15, 3, 3, 3, 18, "#6e6258")
        d.polygon(
            [(23, 19), (28, 12), (37, 12), (42, 19), (39, 30), (33, 33), (25, 29)],
            fill=INK,
        )
        d.polygon(
            [(25, 20), (32, 22), (32, 30), (27, 28)], fill=CREAM if frame % 2 else BRASS
        )
        d.polygon([(33, 22), (40, 19), (38, 28), (33, 30)], fill=accent)
        d.rectangle((28, 12, 36, 14), fill=BRASS)
    elif name.endswith("sign") or name == "menu_board":
        for u in [7, 24]:
            t.box(u, 13, 3, 5, 0, 18, "#865738")
        t.box(4, 11, 25, 5, 10, 23, "#bc8656")
        t.face([(6, 16, 13), (27, 16, 13), (27, 16, 30), (6, 16, 30)], "#354d49")
        for z in [17, 21, 25]:
            t.line((9, 16, z), (18 + frame, 16, z), CREAM if z != 25 else BRASS)
    else:
        # Cabinet carcass, recessed doors, brass pull and a contrasting worktop.
        t.box(3, 3, 26, 26, 0, 3, INK)
        t.box(2, 2, 28, 28, 3, 14, enamel)
        t.line((5, 30, 5), (27, 30, 5), shade(enamel, 0.55))
        t.line((15, 30, 6), (15, 30, 15), shade(enamel, 0.47))
        t.line((18, 30, 13), (22, 30, 13), BRASS, 2)
        t.line((30, 7, 6), (30, 7, 14), shade(enamel, 0.46))
        for x in (17, 46):
            d.polygon([(x-4,45),(x,40),(x+4,45),(x,50)],fill=BRASS)
            d.polygon([(x-2,45),(x,42),(x+2,45),(x,48)],fill="#136964")
            d.point((x,44),fill=CREAM)
        t.box(1, 1, 30, 30, 17, 2, BRASS)
        t.box(1, 1, 30, 30, 19, 2, "#ffedc5")
        kind = tile.get("station", {}).get("type")
        if kind == "cooker" or name == "oven":
            t.box(3, 3, 26, 26, 21, 2, "#57707a")
            d.ellipse((18, 14, 45, 34), fill=INK)
            d.ellipse((20, 16, 43, 32), fill="#644078")
            d.ellipse((18, 13, 45, 27), fill=BRASS)
            d.ellipse((20, 15, 43, 25), fill=INK)
            d.ellipse((21, 17, 42, 24), fill="#55efb7")
            d.ellipse((24+frame, 18, 29+frame, 21), fill=CREAM)
            d.rectangle((30, 28, 33, 31), fill=BRASS)
            for i in range(2):
                x = 27 + 7 * i + (frame % 2)
                y = 11 - (frame + i) % 4
                d.line([(x, y + 6), (x - 2, y + 4), (x + 1, y + 1)], fill=CREAM)
        elif name == "sink" or name == "ice_bin":
            t.box(5, 5, 21, 21, 21, 1, "#565d64")
            t.box(7, 7, 17, 17, 22, 0, "#72adba")
            t.line((8, 15, 23), (14, 15, 23), "#c2e1d9")
            d.line(
                [(39, 21), (39, 13), (35, 11), (31, 13), (31, 16)],
                fill="#56636b",
                width=3,
            )
            d.line([(38, 20), (38, 14), (35, 12), (32, 14)], fill="#c4d6ce")
        elif name in ("cutting_board", "board_busy"):
            t.box(5, 7, 21, 17, 21, 2, "#aa734a")
            t.box(6, 8, 19, 15, 23, 1, "#e3b675")
            if name == "cutting_board":
                d.polygon([(22, 21), (34, 25), (33, 28), (21, 23)], fill="#d5e3dd")
                d.line([(34, 26), (40, 28)], fill=INK, width=3)
        elif name == "plate_rack_empty":
            t.box(6, 6, 20, 20, 21, 1, "#8c6b59")
            t.box(7, 7, 18, 18, 22, 1, "#a98568")
        elif name in ("plate_stack", "dish_rack"):
            for y in [27, 24, 21]:
                d.ellipse((18, y - 4, 45, y + 5), fill="#758b93")
                d.ellipse((18, y - 5, 45, y + 2), fill="#f5ead5")
            d.ellipse((24, 18, 39, 21), outline="#c6cbbc")
        elif kind == "serving":
            t.box(4, 4, 3, 22, 21, 14, enamel)
            t.box(25, 4, 3, 22, 21, 14, enamel)
            for i in range(6):
                t.box(1 + i * 5, 2, 5, 25, 35, 2, accent if i % 2 == 0 else CREAM)
            d.ellipse((25, 23, 39, 28), fill=BRASS)
            d.ellipse((28, 20, 36, 26), fill=CREAM)
        elif kind == "trash":
            t.box(4, 4, 24, 24, 20, 2, "#61736d")
            t.box(8, 8, 16, 16, 22, 0, INK)
            t.line((5, 28, 21), (15, 28, 21), BRASS, 2)
        elif kind == "dispenser":
            t.box(4, 4, 24, 24, 21, 3, "#b77a50")
            t.box(6, 6, 20, 20, 24, 0, "#79523e")
            # The front of an ingredient bin is open slatted timber.
            for z in (6, 10, 14):
                t.face(
                    [(4, 30, z), (27, 30, z), (27, 30, z + 2), (4, 30, z + 2)],
                    "#c78f61",
                )
            t.line((6, 30, 5), (6, 30, 15), BRASS)
            t.line((25, 30, 5), (25, 30, 15), BRASS)
            if icon:
                crop = icon.crop(icon.getbbox())
                crop.thumbnail((24, 22), Image.Resampling.NEAREST)
                t.image.alpha_composite(crop, (32 - crop.width // 2, 26 - crop.height))
        elif name in (
            "fridge",
            "shelf",
            "pastry_case",
            "window",
            "staff_door",
            "cafe_door",
            "register",
            "coffee_bags",
        ):
            t.box(4, 5, 24, 20, 21, 13, enamel)
            t.face([(6, 25, 23), (26, 25, 23), (26, 25, 32), (6, 25, 32)], "#92b8b9")
            t.line((8, 25, 31), (14, 25, 27), CREAM, 2)
        else:
            for k in (10, 20):
                t.line((3, k, 21), (28, k, 21), "#e3bf8e")
    return t.image


def shade_hex(color, factor):
    return "#%02x%02x%02x" % shade(color, factor)


def build():
    build_service_art()
    build_pantry()
    index = read("assets/content/content_index.json")
    defs = {d["id"]: d for f in index["tileFiles"] for d in read(f)["tiles"]}
    items = {d["id"]: d["sprite"] for f in index["itemFiles"] for d in read(f)["items"]}
    levels = [read(f) for f in index["levelFiles"]]
    icons = {}
    # Prefer the item atlas for foods which also appear in tile sheets.
    for ref in sorted(index["sheets"], key=lambda s: s["role"] != "items"):
        if ref["name"].startswith("iso_"):
            continue
        data = read(ref["index"])
        with Image.open(ROOT / ref["image"]) as sheet:
            size = data["tile_size"]
            for name, (x, y) in data["tiles"].items():
                if name not in icons:
                    icons[name] = sheet.crop(
                        (x * size, y * size, (x + 1) * size, (y + 1) * size)
                    ).convert("RGBA")
    for theme, palette in PALETTES.items():
        shifts = [s for s in levels if s["tileset"] == theme]
        ids = {s["legend"][ch] for s in shifts for row in s["map"] for ch in row}
        frames = {}
        for id in sorted(
            ids.union(
                {
                    "floor_a",
                    "floor_b",
                    "wall_low",
                    "wall_light",
                    "wall_herbs",
                    "queue_deck",
                }
            )
            - {"spawn"}
        ):
            tile = defs.get(id, {})
            icon = icons.get(items.get(tile.get("station", {}).get("item")))
            names = tile.get("animation", {}).get("frames", [tile.get("sprite", id)])
            for i, name in enumerate(names):
                frames[name] = make_tile(id, tile, palette, icon, i)
        if "cutting_board" in ids:
            frames["board_busy"] = make_tile("board_busy", {}, palette)
        if theme == "ferry":
            for state in ("gate_open", "gate_closed"):
                frames[state] = make_tile(state, {}, palette)
        for i in range(4):
            frames[f"flame_{i}"] = make_tile(f"flame_{i}", {}, palette, frame=i)
        if ids.intersection({"plate_stack", "dish_rack"}):
            frames["plate_rack_empty"] = make_tile("plate_rack_empty", {}, palette)
        atlas = Image.new("RGBA", (8 * 64, math.ceil(len(frames) / 8) * 64))
        cells = {}
        for i, (name, img) in enumerate(frames.items()):
            x, y = i % 8, i // 8
            cells[name] = [x, y]
            atlas.paste(img, (x * 64, y * 64))
        atlas.save(ART / f"iso_{theme}.png", optimize=True)
        (ART / f"iso_{theme}.json").write_text(
            json.dumps(dict(tile_size=64, tiles=cells), indent=2) + "\n"
        )
        for shift in shifts:
            make_card(shift, frames, defs)


def make_card(level, frames, defs):
    rows = level["map"]
    h, w = len(rows), len(rows[0])
    img = Image.new("RGB", ((h + w) * 32 + 32, (h + w) * 16 + 72), "#192538")
    cells = sorted(((x, y) for y in range(h) for x in range(w)), key=lambda p: sum(p))
    gates = {
        tuple(cell)
        for mover in level.get("movers", [])
        if mover["kind"] == "door"
        for cell in mover["tiles"]
    }
    for layer in ("floor", "objects"):
        for x, y in cells:
            id = level["legend"][rows[y][x]]
            if layer == "floor":
                key = "floor_b" if id == "floor_b" or (x + y) % 2 else "floor_a"
            elif (x, y) in gates:
                key = "gate_open"
            elif id in ("floor_a", "floor_b", "spawn"):
                continue
            elif id == "wall":
                key = (
                    "wall_low"
                    if x == w - 1 or y == h - 1
                    else (
                        "wall_herbs"
                        if (x + y) % 5 == 3
                        else "wall_light" if (x + y) % 4 == 1 else id
                    )
                )
            else:
                key = defs[id]["sprite"]
            tile = frames[key]
            img.paste(tile, (16 + (h - 1 + x - y) * 32, 16 + (x + y) * 16), tile)
    img.thumbnail((800, 480), Image.Resampling.NEAREST)
    img.save(CARDS / f"iso_{level['id']}.png", optimize=True)


if __name__ == "__main__":
    build()
