"""Verify every playable shift has its complete isometric art set."""

import json
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def read(path):
    return json.loads((ROOT / path).read_text())


class IsometricAssetsTest(unittest.TestCase):
    def test_every_used_sprite_and_animation_has_a_distinct_visible_cell(self):
        index = read("assets/content/content_index.json")
        defs = {
            tile["id"]: tile
            for path in index["tileFiles"]
            for tile in read(path)["tiles"]
        }
        sheets = {sheet["name"]: sheet for sheet in index["sheets"]}
        for path in index["levelFiles"]:
            level = read(path)
            with self.subTest(shift=level["id"]):
                sheet = sheets["iso_" + level["tileset"]]
                sidecar = read(sheet["index"])
                self.assertEqual(sidecar["tile_size"], 64)
                with Image.open(ROOT / sheet["image"]) as atlas:
                    self.assertEqual(atlas.mode, "RGBA")

                    def cell(name):
                        x, y = sidecar["tiles"][name]
                        self.assertLess(64 * x, atlas.width)
                        self.assertLess(64 * y, atlas.height)
                        return atlas.crop((64 * x, 64 * y, 64 * x + 64, 64 * y + 64))

                    for name in sidecar["tiles"]:
                        alpha = cell(name).getchannel("A")
                        self.assertIsNotNone(alpha.getbbox(), name)
                        self.assertEqual(alpha.getpixel((0, 0)), 0, name)
                    floor = cell("floor_a").getchannel("A")
                    self.assertEqual(floor.getbbox(), (0, 32, 64, 64))
                    self.assertEqual(floor.getpixel((32, 48)), 255)
                    ids = {level["legend"][ch] for row in level["map"] for ch in row}
                    if ids.intersection({"plate_stack", "dish_rack"}):
                        self.assertIn("plate_rack_empty", sidecar["tiles"])
                    for tile_id in ids - {"spawn"}:
                        tile = defs[tile_id]
                        self.assertIn(tile["sprite"], sidecar["tiles"])
                        anim = tile.get("animation")
                        if anim:
                            frames = [cell(n).tobytes() for n in anim["frames"]]
                            self.assertGreater(len(set(frames)), 1)
                    if any(m["kind"] == "door" for m in level.get("movers", [])):
                        self.assertNotEqual(
                            cell("gate_open").tobytes(), cell("gate_closed").tobytes()
                        )
                card = (
                    ROOT
                    / "assets/images/ui/generated/levels"
                    / f"iso_{level['id']}.png"
                )
                with Image.open(card) as preview:
                    self.assertGreater(preview.width, preview.height)
                    self.assertGreater(len(preview.getcolors(10000)), 25)


if __name__ == "__main__":
    unittest.main()
