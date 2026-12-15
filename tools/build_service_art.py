"""Draw the small food-service sprites used by the isometric renderer."""

import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets/images"
INK = "#281a3c"
CREAM = "#fff0ce"


def customer(style, frame):
    image = Image.new("RGBA", (32, 32))
    d = ImageDraw.Draw(image)
    skin = ["#edbf94", "#bd8260", "#e3a785", "#875436"][style]
    coat = ["#488c82", "#bb5b55", "#7971a6", "#d2a04b"][style]
    hair = ["#593e36", "#353242", "#a26040", "#413b45"][style]
    bob = int(frame == 2)
    for x, phase in ((11, 0), (18, 2)):
        y = 26 + int((frame + phase) % 4 == 1)
        d.rectangle((x, y - 5, x + 3, y + 2), fill=INK)
        d.rectangle((x - 1, y + 1, x + 3, y + 3), fill="#514546")
    d.polygon(
        [
            (10, 14 + bob),
            (19, 13 + bob),
            (23, 18 + bob),
            (22, 24 + bob),
            (11, 25 + bob),
            (8, 21 + bob),
        ],
        fill=INK,
    )
    d.polygon(
        [
            (10, 15 + bob),
            (18, 14 + bob),
            (21, 17 + bob),
            (21, 23 + bob),
            (12, 24 + bob),
            (9, 20 + bob),
        ],
        fill=coat,
    )
    d.rectangle((11, 5 + bob, 20, 15 + bob), fill=hair)
    d.rectangle((9, 7 + bob, 19, 13 + bob), fill=skin)
    d.rectangle((10, 5 + bob, 19, 8 + bob), fill=hair)
    d.point((11, 10 + bob), fill=INK)
    d.rectangle((8, 11 + bob, 10, 12 + bob), fill=skin)
    d.rectangle((11, 14 + bob, 17, 15 + bob), fill=CREAM)
    d.line([(18, 17 + bob), (17, 21 + bob), (14, 22 + bob)], fill=skin, width=2)
    if style == 0:
        d.rectangle((9, 4 + bob, 19, 6 + bob), fill="#b6744d")
        d.rectangle((7, 7 + bob, 20, 8 + bob), fill="#e5ab70")
    elif style == 1:
        d.ellipse((15, 1 + bob, 22, 7 + bob), fill=hair)
    elif style == 2:
        d.rectangle((9, 8 + bob, 16, 10 + bob), outline=INK)
    else:
        d.rectangle((10, 3 + bob, 20, 7 + bob), fill="#6e909a")
        d.rectangle((8, 6 + bob, 20, 8 + bob), fill="#b6d4d1")
    # Travellers wear a feather, crown, wizard hat or crystal helm.
    if style == 0:
        d.polygon([(16,6+bob),(20,bob),(25,bob),(20,5+bob)],fill="#82ffc3")
    elif style == 1:
        d.polygon([(10,6+bob),(9,1+bob),(13,4+bob),(15,bob),(17,4+bob),(21,1+bob),(20,6+bob)],fill="#ffc040")
    elif style == 2:
        d.polygon([(6,7+bob),(16,bob),(23,7+bob)],fill="#9961d2")
        d.line((7,7+bob,22,7+bob),fill="#ffcb47")
    else:
        d.polygon([(11,5+bob),(15,bob),(19,5+bob),(15,8+bob)],fill="#26ddab")
    d.rectangle((13,16+bob,15,18+bob),fill="#ffcf58")
    return image


def action_strip(name):
    strip = Image.new("RGBA", (192, 48))
    for i in range(4):
        frame = Image.new("RGBA", (48, 48))
        d = ImageDraw.Draw(frame)
        if name == "knife_cutting":
            # The blade lands on the board in frame two, then rebounds.
            tip = [(18, 12), (20, 18), (27, 29), (23, 21)][i]
            handle = [(30, 5), (35, 10), (39, 22), (36, 13)][i]
            x, y = tip
            hx, hy = handle
            d.polygon(
                [
                    (x - 5, y - 2),
                    (hx - 5, hy),
                    (hx - 2, hy + 3),
                    (x + 2, y + 7),
                    (x - 4, y + 6),
                ],
                fill=INK,
            )
            d.polygon(
                [
                    (x - 4, y - 1),
                    (hx - 5, hy + 1),
                    (hx - 3, hy + 3),
                    (x + 1, y + 5),
                    (x - 3, y + 5),
                ],
                fill="#84eeca",
            )
            d.line([(x - 3, y + 5), (x + 1, y + 5), (hx - 3, hy + 3)], fill=CREAM)
            d.line([(hx - 4, hy + 1), (hx + 3, hy - 3)], fill="#246459", width=4)
            if i == 2:
                for a, b in [(15, 30), (19, 26), (33, 32)]:
                    d.rectangle((a, b, a + 2, b + 1), fill="#ed6745")
        else:
            for j in range(5):
                phase = (i + j) % 4
                x = 10 + 6 * j + phase % 2
                y = 32 - phase * 5 - j % 2 * 4
                r = 1 + (j + phase) % 3
                d.ellipse(
                    (x - r, y - r, x + r, y + r), fill="#9462e9", outline="#ceeae0"
                )
                d.point((x - 1, y - 1), fill="white")
        for j in range(3):
            x, y = 9 + j*14, 26 - (i+j)%4*6
            d.line((x-2,y,x+2,y), fill="#ffdb58")
            d.line((x,y-3,x,y+3), fill=CREAM)
        strip.paste(frame, (48 * i, 0))
    strip.save(ROOT / f"effects/{name}.png", optimize=True)


def build():
    frames = {
        f"guest_{style}_{i}": customer(style, i) for style in range(4) for i in range(4)
    }
    for i in range(4):
        image = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(image)
        for j in range(3):
            x = 8 + 7 * j
            y = 18 - ((i + j) % 4) * 3
            d.line(
                [(x, y + 5), (x - 2, y + 2), (x + 1, y - 1), (x, y - 4)],
                fill="#bcfff3",
                width=2,
            )
        frames[f"sizzle_{i}"] = image
    for dish in ["deck_breakfast", "galley_bento"]:
        img = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(img)
        d.polygon([(1, 15), (16, 7), (30, 13), (30, 20), (16, 27), (1, 21)], fill=INK)
        d.polygon([(2, 15), (16, 8), (29, 14), (16, 22)], fill="#d29b65")
        d.line([(2, 17), (16, 24), (29, 17)], fill="#b57352", width=2)
        if dish == "deck_breakfast":
            d.ellipse((4, 12, 17, 20), fill="#a9683f")
            d.ellipse((4, 10, 16, 17), fill="#f2c67b")
            d.rectangle((18, 8, 24, 16), fill=CREAM)
            d.ellipse((18, 6, 24, 10), fill="#673e37", outline=CREAM)
            d.rectangle((25, 9, 27, 13), outline=CREAM)
        else:
            d.ellipse((5, 11, 15, 18), fill="#754938")
            for x, y in [(16, 10), (21, 13)]:
                d.ellipse((x - 2, y - 2, x + 3, y + 3), fill=CREAM, outline="#385954")
            d.rectangle((14, 16, 18, 20), fill="#e37f52")
            d.rectangle((19, 17, 21, 19), fill="#6d9658")
        frames[dish + "_dish"] = img
    sheet = Image.new("RGBA", (256, 96))
    names = {}
    for i, (name, img) in enumerate(frames.items()):
        x, y = i % 8, i // 8
        names[name] = [x, y]
        sheet.paste(img, (x * 32, y * 32))
    sheet.save(ROOT / "items/service_sprites.png", optimize=True)
    (ROOT / "items/service_sprites.json").write_text(
        json.dumps(dict(tile_size=32, tiles=names), indent=2) + "\n"
    )
    scenery()
    order_ticket()
    for name in ["knife_cutting", "wash_bubbles"]:
        action_strip(name)


def scenery():
    """Seamless 256px mountain and harbor strips for the moving window view."""
    import math
    import random

    sheet = Image.new("RGBA", (1024, 256))
    for tile_id, theme in enumerate(("tram", "terminal")):
        back = Image.new("RGBA", (256, 256))
        near = Image.new("RGBA", (256, 256))
        d = ImageDraw.Draw(back)
        f = ImageDraw.Draw(near)
        alpine = theme == "tram"
        colors = (
            ["#554787", "#c07899", "#fcc992", "#e4d0a3"]
            if alpine
            else ["#303650", "#44435b", "#705970", "#ba8077"]
        )
        for i, color in enumerate(colors):
            d.rectangle((0, 64 * i, 255, 64 * i + 63), fill=color)
        for x in range(3, 255, 11):
            y = 7 + (x*37)%53
            d.line((x-1,y,x+1,y), fill=CREAM)
            d.line((x,y-2,x,y+2), fill=CREAM)
        if alpine:
            for i, color in enumerate(["#fe8391","#fec468","#ffe790","#57dbaa","#75bcec","#ab79db"]):
                d.arc((24,28+3*i,232,215-3*i),180,360,fill=color,width=3)
            for y, amp, color in [
                (119, 28, "#99b0ae"),
                (153, 33, "#718e91"),
                (184, 19, "#55797a"),
            ]:
                points = [
                    (
                        x,
                        int(
                            y
                            - amp * (1 + math.sin(x * math.tau / 128)) * 0.5
                            - 10 * math.cos(x * math.tau / 64)
                        ),
                    )
                    for x in range(0, 257, 2)
                ]
                d.polygon(points + [(256, 256), (0, 256)], fill=color)
                if y == 153:
                    for x, peak in points:
                        if peak < 129:
                            d.line((x, peak, x + 1, peak + 4), fill="#d9d8be")
            for x in range(0, 256, 16):
                y = 205 + round(5 * math.cos(x * math.tau / 64))
                f.polygon([(x - 8, y), (x, y - 29), (x + 8, y)], fill="#355d60")
                f.polygon([(x - 7, y - 9), (x, y - 34), (x + 7, y - 9)], fill="#416c67")
            f.rectangle((0, 207, 255, 255), fill="#456b66")
            f.line(
                [(0, 68), (64, 73), (128, 75), (192, 72), (255, 68)],
                fill="#596a6b",
                width=2,
            )
            f.rectangle((1, 64, 4, 209), fill="#566263")
        else:
            rng = random.Random(52)
            for x in range(0, 256, 12):
                y = rng.randrange(64, 148)
                d.rectangle((x, y, x + 11, 255), fill="#12665d")
                d.rectangle((x, y, x + 4, 190), fill="#24bd8f")
                d.polygon([(x,y),(x+5,y-16),(x+11,y)],fill="#1ee3a4")
                d.line((x+5,y-19,x+5,y-15),fill="#ffda76")
                for by in range(y + 5, 180, 8):
                    if rng.randrange(3):
                        d.rectangle((x + 3, by, x + 5, by + 1), fill="#deb67f")
            f.rectangle((0, 188, 255, 255), fill="#474c60")
            for x, h in [(12, 40), (90, 25), (160, 36), (220, 20)]:
                f.rectangle((x, 188 - h, x + 25, 188), fill="#695867")
                f.line([(x, 188 - h), (x + 25, 188 - h)], fill="#bf9076", width=2)
            for x in (32, 171):
                f.line(
                    [(x, 187), (x, 112), (x + 32, 95), (x + 32, 99), (x, 117)],
                    fill="#484554",
                    width=3,
                )
                f.line([(x + 29, 99), (x + 29, 119)], fill="#514c58")
        sheet.paste(back, (tile_id * 512, 0))
        sheet.paste(near, (tile_id * 512 + 256, 0))
    directory = ROOT / "tiles"
    sheet.save(directory / "transit_scenery.png", optimize=True)
    names = {
        key: [i, 0]
        for i, key in enumerate(
            ["tram_far", "tram_near", "terminal_far", "terminal_near"]
        )
    }
    (directory / "transit_scenery.json").write_text(
        json.dumps(dict(tile_size=256, tiles=names), indent=2) + "\n"
    )


def order_ticket():
    img = Image.new("RGBA", (158, 70))
    d = ImageDraw.Draw(img)
    d.polygon([(0, 7), (12, 1), (157, 1), (157, 61), (145, 69), (0, 69)], fill=INK)
    d.polygon([(2, 8), (13, 3), (154, 3), (144, 8)], fill="#fff0ca")
    d.polygon([(146, 9), (155, 4), (155, 60), (146, 65)], fill="#ae752e")
    d.rectangle((2, 9, 144, 66), fill="#ffcb59")
    d.rectangle((4, 11, 142, 64), fill="#fff0d1")
    d.rectangle((4, 11, 31, 64), fill="#08715f")
    for y in range(14, 63, 6):
        d.rectangle((33, y, 34, y + 2), fill="#bf9974")
    d.ellipse((7, 37, 28, 43), fill="#254b52")
    d.pieslice((8, 27, 27, 45), 180, 360, fill="#f3c567")
    d.rectangle((16, 25, 19, 27), fill="#fff2c9")
    d.line((7, 38, 28, 38), fill=CREAM, width=2)
    for y in (18,55):
        d.polygon([(12,y),(17,y-5),(22,y),(17,y+5)], fill="#ffcf58")
        d.polygon([(14,y),(17,y-3),(20,y),(17,y+3)], fill="#5cf3bd")
    img.save(ROOT / "ui/iso_ticket.png", optimize=True)
