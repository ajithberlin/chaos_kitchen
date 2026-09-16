#!/usr/bin/env python3
"""Regression tests for the project image-skill transparency contract."""
from pathlib import Path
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
    Image.fromarray(rgba, "RGBA").save(path)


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
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            out = np.asarray(Image.open(output).convert("RGBA"))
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
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            out = np.asarray(Image.open(output).convert("RGBA"))
            self.assertTrue(np.any(out[..., 3] == 0))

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
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                out = np.asarray(Image.open(output).convert("RGBA"))
                self.assertTrue(np.all(out[..., 3][0, :] == 0), color)

    def test_skill_text_is_alpha_first(self):
        skill = (ROOT / ".agents/skills/pixel-spritesheet-gen/SKILL.md").read_text()
        playbook = (ROOT / ".agents/skills/pixel-spritesheet-gen/references/prompt-playbook.md").read_text()
        self.assertIn("alpha == 0", skill)
        self.assertIn("#FF00FF", skill)
        self.assertIn("transparent RGBA", playbook)
        self.assertNotIn("Background is ALWAYS chroma green for sheets YOU generate", skill)
        self.assertNotIn("ALWAYS chroma green — never dark, never white", playbook)


if __name__ == "__main__":
    unittest.main()
