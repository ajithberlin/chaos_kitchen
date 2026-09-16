# Alpha-First Image Skills Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make every project image-generation skill request genuine RGBA transparency first, while supporting flat chroma green or magenta fallback images that are cleared by Python before delivery.

**Architecture:** Preserve source RGBA through inspection, segmentation, and packing. Detect a genuine alpha-zero background from corner pixels and use it directly; only opaque inputs go through color-key cleanup. Keep green/magenta keying as an explicit fallback and document the handoff between generation and cleanup.

**Tech Stack:** Markdown skill contracts, Python 3, Pillow, NumPy, SciPy, unittest.

**Spec:** User request in the current conversation: “when ai create image with no background it should have create the alpha=0 image if not create chroma geen or magenta purple then use the py to clear, ai should allow the alpha 0 bg, fix the skills”.

## Global Constraints

- “No background” means PNG/RGBA with background pixels alpha == 0.
- Request true alpha transparency before any keyed-background fallback.
- If alpha transparency is unavailable, request a flat #00FF00 chroma green or #FF00FF magenta background and run the Python keying step before packing/insertion.
- Never convert an RGBA source to RGB before deciding whether its background is genuinely transparent.
- Existing user changes outside `.agents/skills` and the new regression test remain untouched.

---

### Task 1: Add a failing transparency regression test

**Files:**
- Create: `test/skill_transparency_contract_test.py`

**Interfaces:**
- The test creates synthetic RGBA PNGs with noisy RGB values under alpha-zero pixels and exercises the grid packer, freeform packer, and spritesheet extractor.
- The test also checks that the project skill text contains the alpha-first/fallback contract and no longer declares generated sheets chroma-green-only.

- [ ] Write the failing test for alpha preservation and contract wording.
- [ ] Run `python3 -m unittest test/skill_transparency_contract_test.py -v` and confirm it fails because current scripts convert transparent inputs to RGB and the current skill contract is chroma-green-only.

### Task 2: Make spritesheet tools alpha-first

**Files:**
- Modify: `.agents/skills/pixel-spritesheet-gen/scripts/chroma_key_pack.py`
- Modify: `.agents/skills/pixel-spritesheet-gen/scripts/freeform_pack.py`
- Modify: `.agents/skills/pixel-game-asset-prep/scripts/extract_spritesheet.py`
- Create: `.agents/skills/pixel-spritesheet-gen/scripts/clear_background.py`

**Interfaces:**
- Grid/freeform packers load RGBA, use alpha > 0 for a genuine transparent background, and fall back to sampled/explicit color keying for opaque green/magenta/flat inputs.
- `clear_background.py INPUT OUTPUT [--key R,G,B] [--tol N]` preserves real alpha and border-clears an opaque fallback to transparent RGBA.
- The existing command-line flags remain compatible.

- [ ] Implement the smallest alpha-preserving loader/key fallback needed by the failing test.
- [ ] Run the regression test and the three affected scripts on synthetic alpha, green, and magenta fixtures.
- [ ] Update the docs and usage strings for the new mode selection.

### Task 3: Update project skill contracts and references

**Files:**
- Modify: `.agents/skills/pixel-spritesheet-gen/SKILL.md`
- Modify: `.agents/skills/pixel-spritesheet-gen/references/prompt-playbook.md`
- Modify: `.agents/skills/pixel-spritesheet-gen/references/extraction-contract.md`
- Modify: `.agents/skills/pixel-spritesheet-gen/references/lessons-learned.md`
- Modify: `.agents/skills/pixel-game-asset-prep/SKILL.md`
- Modify: `.agents/skills/tile-object-extractor/SKILL.md`
- Modify: `.agents/skills/tile-object-extractor/scripts/extract_objects.py`
- Modify: `.agents/skills/tileset-asset-extender/SKILL.md`

**Interfaces:**
- Every generated object/sprite prompt begins with true transparent RGBA/alpha-zero background.
- Every relevant workflow has an explicit opaque fallback: flat #00FF00 or #FF00FF, then the Python cleanup command, then verification on a contrasting background.
- Alpha-native inputs select direct-alpha extraction; opaque inputs select keying.

- [ ] Patch one skill/reference family at a time, preserving unrelated guidance.
- [ ] Run the regression test after each family and grep for stale chroma-green-only rules.

### Task 4: Final verification

**Files:**
- Test: `test/skill_transparency_contract_test.py`

- [ ] Run the targeted regression test.
- [ ] Run Python syntax compilation for all modified scripts.
- [ ] Run the relevant existing asset/script tests or smoke commands available in the repository.
- [ ] Inspect `git diff --check` and `git status --short` to confirm only scoped files changed.

