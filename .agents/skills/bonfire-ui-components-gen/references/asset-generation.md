# Asset generation

Read this when the user asks for UI components without providing images, a
manifest, or an asset directory — or when existing assets are missing states a
recipe needs. Never regenerate art the user already has; fill gaps only.

## Generator constraints (image_generation plugin)

- Transparent background is mandatory for component art: PNG only, 1K only,
  ratios `1:1`, `3:2`, `2:3`. Plan every sprite around those three canvases.
- One image per call. Batch related states as separate calls, never as one
  sheet — sheets produce misaligned states that cannot be layered.
- `generate` accepts only public `--reference-image` URLs. To keep states
  consistent, upload the first accepted state with `image-to-url` and pass the
  returned URL as `--reference-image` for the remaining states of that family.

## Style anchor

Write one style sentence and reuse it verbatim in every prompt of the kit so
all components match. Derive it from the game's theme if known, otherwise:

> "2D pixel-art game UI asset, crisp dark outline, vibrant limited palette,
> soft inner shading, flat front view, centered single object, no text, no
> watermark, transparent background"

For a coherent family, generate the primary state first, review it, then use
it as the reference image for sibling states.

## Per-component recipes

| Component | Files to generate | Ratio | Canvas after normalize | Nine-slice |
|---|---|---|---|---|
| Drawer | `panels/drawer_panel__default.png`, optional `panels/drawer_handle__default.png` | 1:1 | 96x96 (panel), 32x16 (handle) | panel: yes, padding = measured border |
| Glow loader | `loaders/glow_loader__ring.png`, `loaders/glow_loader__glow.png` | 1:1 | 64x64 both | no |
| XP / progress bar | `bars/xp_bar__empty.png`, `bars/xp_bar__filled.png`, optional `bars/xp_bar__complete.png` | 3:2 | 96x16 all three | no |
| Button | `buttons/<name>__default.png`, `__hover`, `__pressed`, `__disabled` | 3:2 | 96x32 all | usually yes |

Prompt notes:

- **Drawer panel**: "ornate square panel frame with a uniform thick border and
  a completely empty flat center" — a true nine-slice needs uniform borders.
  AI borders are never perfectly uniform: measure the thinnest border and use
  that as `recommended_padding`, or crop to symmetry before measuring.
- **Glow loader**: generate the ring/orb (`ring`) and the soft halo (`glow`)
  as two sprites — "circular energy ring, glowing rune segments" and "soft
  radial light halo, same diameter, same center". Layering a blurred halo
  under a crisp ring animates far better than one baked glow.
- **XP bar**: all states must be the same horizontal bar at the same position:
  "horizontal experience bar, empty dark socket" / "same bar, fully filled
  with bright golden liquid" / "same bar with burst sparks at both ends".
  Generate `empty` first and use it as reference image for `filled`.
- **Always**: end prompts with "no text, no letters, no numbers" — baked-in
  text ruins components that render their own labels.

## Normalize, then manifest

Raw AI output is ~1024px with random margins. Normalize every file with
`trim_sprite.py` before writing the manifest. All states of one family MUST
share one `--canvas`, otherwise layered recipes (bars, buttons) misalign:

```bash
python3 <skill>/scripts/trim_sprite.py raw/xp_empty.png kit/bars/xp_bar__empty.png \
  --canvas 96x16 --alpha-threshold 12
python3 <skill>/scripts/trim_sprite.py raw/panel.png kit/panels/drawer_panel__default.png \
  --canvas 96x96 --alpha-threshold 12
```

Filenames are the manifest key: `<component>__<state>.png` inside a category
subdirectory. Then build and validate the manifest in one step:

```bash
python3 <skill>/scripts/images_to_manifest.py kit \
  --nine-slice drawer_panel=14 \
  --asset-prefix assets/images/ui/kit
```

## Quality gate (check each sprite before manifesting)

1. Alpha channel exists and the trim box is not the full frame (a full-frame
   bbox means the background is not transparent — regenerate).
2. No baked-in text, numbers, or coordinate borders. Generators often stamp a
   faint corner watermark: clear that corner rectangle's alpha before trimming
   (the art is centered, so corners are safe), or the trim box latches onto it.
3. All states of a family produced the exact same `WIDTHxHEIGHT` output.
4. Layered states overlap: the `filled` bar's alpha bbox must sit inside the
   `empty` frame's bbox. If not, regenerate `filled` with `empty` as
   `--reference-image`.
5. Nine-slice borders look uniform on all four edges at the chosen padding.

If a sprite fails the gate twice, simplify the prompt (fewer adjectives,
stronger "single centered object") rather than patching pixels by hand.
