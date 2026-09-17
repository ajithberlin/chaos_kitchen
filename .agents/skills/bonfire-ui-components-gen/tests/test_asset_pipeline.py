import importlib.util
import tempfile
import unittest
from pathlib import Path

from PIL import Image


SKILL_ROOT = Path(__file__).resolve().parents[1]


def load_module(name):
    script = SKILL_ROOT / "scripts" / f"{name}.py"
    spec = importlib.util.spec_from_file_location(name, script)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Unable to load {script}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


trim_sprite = load_module("trim_sprite")
images_to_manifest = load_module("images_to_manifest")


def make_png(path, size, box=None):
    """Create a transparent PNG with an opaque rectangle at ``box``."""
    image = Image.new("RGBA", size, (0, 0, 0, 0))
    if box is not None:
        for x in range(box[0], box[2]):
            for y in range(box[1], box[3]):
                image.putpixel((x, y), (255, 0, 0, 255))
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


class TrimSpriteTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def test_trim_crops_transparent_margin(self):
        source = self.root / "raw.png"
        make_png(source, (64, 64), box=(16, 8, 48, 40))
        size = trim_sprite.normalize_sprite(source, self.root / "out.png")
        self.assertEqual((32, 32), size)

    def test_canvas_contain_fit_centers_art(self):
        source = self.root / "raw.png"
        make_png(source, (64, 64), box=(16, 8, 48, 40))
        size = trim_sprite.normalize_sprite(
            source, self.root / "out.png", canvas=(96, 32), allow_upscale=True
        )
        self.assertEqual((96, 32), size)
        with Image.open(self.root / "out.png") as image:
            self.assertEqual((96, 32), image.size)
            self.assertIsNotNone(image.getchannel("A").getbbox())

    def test_canvas_never_upscales_by_default(self):
        source = self.root / "raw.png"
        make_png(source, (10, 10), box=(0, 0, 5, 5))
        size = trim_sprite.normalize_sprite(
            source, self.root / "out.png", canvas=(96, 96)
        )
        self.assertEqual((96, 96), size)
        with Image.open(self.root / "out.png") as image:
            bbox = image.getchannel("A").getbbox()
            self.assertEqual(5, bbox[2] - bbox[0])

    def test_alpha_threshold_excludes_faint_halo_from_trim(self):
        source = self.root / "raw.png"
        make_png(source, (8, 8), box=(2, 2, 6, 6))
        image = Image.open(source).convert("RGBA")
        image.putpixel((0, 0), (255, 0, 0, 10))
        image.save(source)
        # Without the threshold the faint pixel expands the trim box to 6x6.
        size = trim_sprite.normalize_sprite(
            source, self.root / "out.png", alpha_threshold=16
        )
        self.assertEqual((4, 4), size)

    def test_fully_transparent_input_fails(self):
        source = self.root / "raw.png"
        make_png(source, (8, 8))
        with self.assertRaisesRegex(trim_sprite.SpriteError, "fully transparent"):
            trim_sprite.normalize_sprite(source, self.root / "out.png")


class ImagesToManifestTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)

    def test_scans_subdirectories_and_states(self):
        make_png(self.root / "panels" / "drawer_panel__default.png", (96, 96), (0, 0, 96, 96))
        make_png(self.root / "bars" / "xp_bar__empty.png", (96, 16), (0, 0, 96, 16))
        make_png(self.root / "bars" / "xp_bar__filled.png", (96, 16), (0, 0, 96, 16))
        rows = images_to_manifest.scan_assets(
            self.root, nine_slice={"drawer_panel": 14}
        )
        by_name = {(row["component"], row["state"]): row for row in rows}
        panel = by_name[("drawer_panel", "default")]
        self.assertEqual("panels", panel["category"])
        self.assertEqual("True", panel["nine_slice"])
        self.assertEqual("14", panel["recommended_padding"])
        self.assertEqual("stretch", panel["scaling"])
        filled = by_name[("xp_bar", "filled")]
        self.assertEqual("False", filled["nine_slice"])
        self.assertEqual("none", filled["scaling"])
        self.assertEqual("bars/xp_bar__filled.png", filled["file"])

    def test_default_state_and_category_for_root_files(self):
        make_png(self.root / "coin_icon.png", (16, 16), (0, 0, 16, 16))
        rows = images_to_manifest.scan_assets(self.root, default_category="hud")
        self.assertEqual([("coin_icon", "default", "hud")], [
            (row["component"], row["state"], row["category"]) for row in rows
        ])

    def test_empty_directory_fails(self):
        with self.assertRaisesRegex(images_to_manifest.ScanError, "no PNG assets"):
            images_to_manifest.scan_assets(self.root)

    def test_unknown_nine_slice_component_fails(self):
        make_png(self.root / "coin.png", (16, 16), (0, 0, 16, 16))
        with self.assertRaisesRegex(images_to_manifest.ScanError, "no PNG"):
            images_to_manifest.scan_assets(self.root, nine_slice={"ghost": 4})

    def test_written_manifest_passes_generator_validation(self):
        make_png(self.root / "bars" / "xp_bar__empty.png", (96, 16), (0, 0, 96, 16))
        make_png(self.root / "bars" / "xp_bar__filled.png", (96, 16), (0, 0, 96, 16))
        output = self.root / "manifest.csv"
        exit_code = images_to_manifest.main([str(self.root), "--output", str(output)])
        self.assertEqual(0, exit_code)
        self.assertTrue(output.is_file())
        validator = images_to_manifest._load_validator()
        rows = validator.load_manifest(output, self.root, "assets/images/ui/kit")
        self.assertEqual(2, len(rows))
        self.assertEqual(
            "assets/images/ui/kit/bars/xp_bar__empty.png", rows[0].asset_path
        )


if __name__ == "__main__":
    unittest.main()
