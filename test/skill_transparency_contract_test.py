#!/usr/bin/env python3
"""Regression tests for the project image-skill transparency contract."""
from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SPRITE_TOOLS = ROOT / ".agents/skills/pixel-spritesheet-gen/scripts"
ASSET_PREP = ROOT / ".agents/skills/pixel-game-asset-prep/scripts"


def make_sheet(path: Path, *, background: str = "transparent") -> None:
    h, w = 80, 160
    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    if background == "transparent":
        # RGB values under alpha==0 are intentionally noisy. Converting this
        # image to RGB must not turn the empty background into foreground.
        yy, xx = np.indices((h, w))
        rgba[..., :3] = np.where(((xx + yy) % 2)[..., None], [231, 17, 199], [9, 241, 31])
    elif background == "green":
        rgba[..., :3] = [0, 255, 0]
        rgba[..., 3] = 255
    elif background == "magenta":
        rgba[..., :3] = [255, 0, 255]
        rgba[..., 3] = 255
    else:
        raise ValueError(background)

    for x1, x2, color in ((20, 55, [235, 190, 60]), (100, 135, [75, 150, 235])):
        rgba[20:60, x1:x2, :3] = color
        rgba[20:60, x1:x2, 3] = 255
    Image.fromarray(rgba).save(path)


def run_script(script: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, str(script), *args],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )


class TransparencyContractTests(unittest.TestCase):
    def test_grid_packer_uses_alpha_zero_background(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            source, output, meta = tmp / "source.png", tmp / "atlas.png", tmp / "atlas.json"
            make_sheet(source)
            result = run_script(
                SPRITE_TOOLS / "chroma_key_pack.py",
                str(source), "--actions", "walk",
                "--out-image", str(output), "--out-json", str(meta),
                "--padding", "2",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            out = np.asarray(Image.open(output).convert("RGBA"))
            self.assertEqual(len(json.loads(meta.read_text())["actions"]["walk"]["frames"]), 2)
            self.assertTrue(np.all(out[..., 3][0, :] == 0))

    def test_freeform_packer_uses_alpha_zero_background(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            source, output, meta = tmp / "source.png", tmp / "atlas.png", tmp / "atlas.json"
            make_sheet(source)
            result = run_script(
                SPRITE_TOOLS / "freeform_pack.py",
                str(source), "--actions", "auto",
                "--out-image", str(output), "--out-json", str(meta),
                "--padding", "2",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(len(json.loads(meta.read_text())["actions"]["frames"]["frames"]), 2)
            out = np.asarray(Image.open(output).convert("RGBA"))
            self.assertTrue(np.all(out[..., 3][0, :] == 0))

    def test_spritesheet_extractor_uses_alpha_zero_background(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            source, output, meta = tmp / "source.png", tmp / "sheet.png", tmp / "sheet.json"
            make_sheet(source)
            result = run_script(
                ASSET_PREP / "extract_spritesheet.py",
                str(source), "--out-sheet", str(output), "--out-manifest", str(meta),
                "--row-names", "down", "--group-names", "walk",
                "--frames-per-group", "2", "--min-sprite-h", "10",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(json.loads(meta.read_text())["frameCount"], 2)
            out = np.asarray(Image.open(output).convert("RGBA"))
            self.assertTrue(np.any(out[..., 3] == 0))

    def test_opaque_green_and_magenta_are_supported_fallbacks(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            for color in ("green", "magenta"):
                source = tmp / f"{color}.png"
                output, meta = tmp / f"{color}_atlas.png", tmp / f"{color}_atlas.json"
                make_sheet(source, background=color)
                result = run_script(
                    SPRITE_TOOLS / "chroma_key_pack.py",
                    str(source), "--actions", "walk",
                    "--out-image", str(output), "--out-json", str(meta),
                    "--padding", "2",
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                out = np.asarray(Image.open(output).convert("RGBA"))
                self.assertTrue(np.all(out[..., 3][0, :] == 0), color)

    def test_clear_background_script_clears_magenta_fallback(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            source, output = tmp / "magenta.png", tmp / "cleared.png"
            make_sheet(source, background="magenta")
            result = run_script(
                SPRITE_TOOLS / "clear_background.py",
                str(source), str(output), "--key", "255,0,255",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            out = np.asarray(Image.open(output).convert("RGBA"))
            self.assertEqual(int(out[0, 0, 3]), 0)
            self.assertEqual(int(out[30, 30, 3]), 255)

    def test_object_extractor_prefers_alpha_over_rgb_keying(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            source, output_dir = tmp / "source.png", tmp / "objects"
            rgba = np.zeros((96, 96, 4), dtype=np.uint8)
            rgba[..., :3] = [235, 190, 60]
            rgba[20:70, 20:70, 3] = 255
            Image.fromarray(rgba).save(source)
            result = run_script(
                ROOT / ".agents/skills/tile-object-extractor/scripts/extract_objects.py",
                str(source), "--out-dir", str(output_dir),
                "--spec", "prop,10,10,80,80,2,2",
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            out = np.asarray(Image.open(output_dir / "prop.png").convert("RGBA"))
            self.assertGreater(int(np.count_nonzero(out[..., 3])), 0)

    def test_skill_text_is_alpha_first(self):
        skill = (ROOT / ".agents/skills/pixel-spritesheet-gen/SKILL.md").read_text()
        playbook = (ROOT / ".agents/skills/pixel-spritesheet-gen/references/prompt-playbook.md").read_text()
        asset_prep = (ROOT / ".agents/skills/pixel-game-asset-prep/SKILL.md").read_text()
        object_extractor = (ROOT / ".agents/skills/tile-object-extractor/SKILL.md").read_text()
        tileset_extender = (ROOT / ".agents/skills/tileset-asset-extender/SKILL.md").read_text()
        self.assertIn("alpha == 0", skill)
        self.assertIn("#FF00FF", skill)
        self.assertIn("transparent RGBA", playbook)
        self.assertIn("alpha == 0", asset_prep)
        self.assertIn("alpha == 0", object_extractor)
        self.assertIn("alpha == 0", tileset_extender)
        self.assertNotIn("Background is ALWAYS chroma green for sheets YOU generate", skill)
        self.assertNotIn("ALWAYS chroma green — never dark, never white", playbook)


if __name__ == "__main__":
    unittest.main()
