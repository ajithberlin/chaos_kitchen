import csv
import importlib.util
import tempfile
import unittest
from unittest import mock
from pathlib import Path


SKILL_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = Path(__file__).resolve().parents[4]
SCRIPT = SKILL_ROOT / "scripts" / "manifest_to_dart.py"
MANIFEST = REPO_ROOT / "assets" / "images" / "ui" / "city_builder" / "manifest.csv"
ASSET_ROOT = MANIFEST.parent
ASSET_PREFIX = "assets/images/ui/city_builder"
HAS_REAL_MANIFEST = MANIFEST.is_file()

spec = importlib.util.spec_from_file_location("manifest_to_dart", SCRIPT)
if spec is None or spec.loader is None:
    raise RuntimeError(f"Unable to load {SCRIPT}")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


FIELDS = [
    "component",
    "category",
    "state",
    "width",
    "height",
    "dimensions",
    "suggested_filename",
    "nine_slice",
    "recommended_padding",
    "scaling",
    "file",
]


def valid_row(**overrides):
    row = {
        "component": "button_primary",
        "category": "buttons",
        "state": "default",
        "width": "96",
        "height": "32",
        "dimensions": "96x32",
        "suggested_filename": "button_primary_default.png",
        "nine_slice": "True",
        "recommended_padding": "8",
        "scaling": "stretch",
        "file": "buttons/button_primary_default.png",
    }
    row.update(overrides)
    return row


class ManifestGeneratorTest(unittest.TestCase):
    def write_fixture(self, rows, *, create_assets=False):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        manifest = root / "manifest.csv"
        with manifest.open("w", encoding="utf-8", newline="") as handle:
            writer = csv.DictWriter(handle, fieldnames=FIELDS)
            writer.writeheader()
            writer.writerows(rows)
        if create_assets:
            for row in rows:
                relative = Path(row["file"])
                if ".." in relative.parts or relative.is_absolute():
                    continue
                asset = root / relative
                asset.parent.mkdir(parents=True, exist_ok=True)
                asset.touch()
        return manifest, root

    @unittest.skipUnless(HAS_REAL_MANIFEST, "game repository manifest not present")
    def test_real_manifest_groups_component_states(self):
        rows = module.load_manifest(MANIFEST, ASSET_ROOT, ASSET_PREFIX)
        families = {
            family.name: family for family in module.build_families(rows)
        }

        self.assertEqual(46, len(rows))
        self.assertEqual(
            ["default", "disabled", "focused", "hover", "pressed"],
            [row.state for row in families["button_primary"].rows],
        )
        self.assertTrue(families["button_primary"].nine_slice)
        self.assertEqual("flutter", families["button_primary"].placement)
        self.assertEqual("shared", families["marker_npc"].placement)

    def test_rejects_duplicate_component_state(self):
        manifest, root = self.write_fixture(
            [valid_row(), valid_row()], create_assets=True
        )

        with self.assertRaisesRegex(
            module.ManifestError, "duplicate component/state"
        ):
            module.load_manifest(manifest, root, "assets/images/ui/fixture")

    def test_rejects_unsafe_asset_path(self):
        manifest, root = self.write_fixture(
            [valid_row(file="../outside.png")]
        )

        with self.assertRaisesRegex(module.ManifestError, "unsafe asset path"):
            module.load_manifest(manifest, root, "assets/images/ui/fixture")

    def test_rejects_missing_asset(self):
        manifest, root = self.write_fixture([valid_row()])

        with self.assertRaisesRegex(module.ManifestError, "asset does not exist"):
            module.load_manifest(manifest, root, "assets/images/ui/fixture")

    def test_rejects_invalid_nine_slice_geometry(self):
        manifest, root = self.write_fixture(
            [
                valid_row(
                    width="16",
                    height="16",
                    dimensions="16x16",
                    recommended_padding="8",
                )
            ],
            create_assets=True,
        )

        with self.assertRaisesRegex(
            module.ManifestError, "positive stretchable center"
        ):
            module.load_manifest(manifest, root, "assets/images/ui/fixture")

    def test_rejects_dart_identifier_collision(self):
        manifest, root = self.write_fixture(
            [
                valid_row(component="button-a", file="buttons/a.png"),
                valid_row(
                    component="button_a",
                    file="buttons/b.png",
                ),
            ],
            create_assets=True,
        )
        rows = module.load_manifest(manifest, root, "assets/images/ui/fixture")

        with self.assertRaisesRegex(module.ManifestError, "Dart identifier"):
            module.render_dart(
                rows,
                module.build_families(rows),
                library_name="fixture_assets",
                class_name="FixtureAssets",
            )

    @unittest.skipUnless(HAS_REAL_MANIFEST, "game repository manifest not present")
    def test_render_dart_contains_typed_metadata_and_state_lookup(self):
        rows = module.load_manifest(MANIFEST, ASSET_ROOT, ASSET_PREFIX)
        dart = module.render_dart(
            rows,
            module.build_families(rows),
            library_name="city_builder_ui_assets",
            class_name="CityBuilderUiAssets",
        )

        self.assertIn("library city_builder_ui_assets;", dart)
        self.assertIn("// ignore: unnecessary_library_name", dart)
        self.assertNotIn("package:flutter/foundation.dart", dart)
        self.assertIn("enum PixelUiScaling { none, stretch, tile }", dart)
        self.assertIn("'button_primary':", dart)
        self.assertIn("'pressed':", dart)
        self.assertIn("FilterQuality.none", dart)
        self.assertIn("Rect? get centerSlice", dart)
        self.assertIn("String flameKey({String imagesPrefix = 'assets/images/'})", dart)

    @unittest.skipUnless(HAS_REAL_MANIFEST, "game repository manifest not present")
    def test_render_plan_explains_behavior_overrides_hint(self):
        rows = module.load_manifest(MANIFEST, ASSET_ROOT, ASSET_PREFIX)
        plan = module.render_plan(module.build_families(rows))

        self.assertIn("Requested behavior overrides", plan)
        self.assertIn("`marker_npc`", plan)
        self.assertIn("shared", plan)

    def test_generate_does_not_write_partial_output_on_error(self):
        manifest, root = self.write_fixture(
            [valid_row(), valid_row()], create_assets=True
        )
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        output = Path(temporary.name)
        dart_out = output / "assets.g.dart"
        plan_out = output / "plan.md"

        with self.assertRaises(module.ManifestError):
            module.generate(
                manifest,
                root,
                "assets/images/ui/fixture",
                dart_out,
                plan_out,
                "fixture_assets",
                "FixtureAssets",
            )

        self.assertFalse(dart_out.exists())
        self.assertFalse(plan_out.exists())

    def test_rejects_manifest_tokens_that_break_generated_formats(self):
        for field, value in (
            ("component", "button|bad"),
            ("state", "pressed\nnow"),
            ("category", "hud\x01"),
        ):
            with self.subTest(field=field):
                manifest, root = self.write_fixture(
                    [valid_row(**{field: value})], create_assets=True
                )
                with self.assertRaisesRegex(
                    module.ManifestError, "portable token"
                ):
                    module.load_manifest(
                        manifest, root, "assets/images/ui/fixture"
                    )

    def test_dart_escapes_quote_and_dollar_in_asset_path(self):
        manifest, root = self.write_fixture(
            [valid_row(file="buttons/price$'tag.png")], create_assets=True
        )
        rows = module.load_manifest(
            manifest, root, "assets/images/ui/fixture"
        )

        dart = module.render_dart(
            rows,
            module.build_families(rows),
            library_name="fixture_assets",
            class_name="FixtureAssets",
        )

        self.assertIn("price\\$\\'tag.png", dart)

    def test_explicit_asset_prefix_is_independent_of_asset_root_location(self):
        manifest, root = self.write_fixture([valid_row()], create_assets=True)

        rows = module.load_manifest(
            manifest, root.resolve(), "assets/images/custom_ui"
        )

        self.assertEqual(
            "assets/images/custom_ui/buttons/button_primary_default.png",
            rows[0].asset_path,
        )

    def test_rejects_unsafe_asset_prefix(self):
        manifest, root = self.write_fixture([valid_row()], create_assets=True)

        with self.assertRaisesRegex(module.ManifestError, "asset prefix"):
            module.load_manifest(manifest, root, "../outside")

    @unittest.skipUnless(HAS_REAL_MANIFEST, "game repository manifest not present")
    def test_generate_restores_both_outputs_when_second_replace_fails(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        output = Path(temporary.name)
        dart_out = output / "assets.g.dart"
        plan_out = output / "plan.md"
        dart_out.write_text("old dart", encoding="utf-8")
        plan_out.write_text("old plan", encoding="utf-8")
        real_replace = module.os.replace

        def fail_plan_replace(source, destination):
            if Path(destination) == plan_out:
                raise OSError("injected plan replacement failure")
            return real_replace(source, destination)

        with mock.patch.object(module.os, "replace", side_effect=fail_plan_replace):
            with self.assertRaisesRegex(module.ManifestError, "restored"):
                module.generate(
                    MANIFEST,
                    ASSET_ROOT,
                    ASSET_PREFIX,
                    dart_out,
                    plan_out,
                    "city_builder_ui_assets",
                    "CityBuilderUiAssets",
                )

        self.assertEqual("old dart", dart_out.read_text(encoding="utf-8"))
        self.assertEqual("old plan", plan_out.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
