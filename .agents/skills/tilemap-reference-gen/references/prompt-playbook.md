# Prompt Playbook — Top-Down Map Reference Renders

Replace only the [DISTRICT] / [LANDMARKS] slots. The universal clauses are
what make the render measurable.

## Contents
- Universal clauses
- City / downtown district
- Station plaza
- Shopping street (shotengai)
- Residential / shrine neighborhood
- Interior (single room)
- Per-generator notes
- Phrases that BREAK measurability
- Repair prompts

## Universal clauses (append to every prompt)

```
top-down orthographic view, directly overhead, no perspective, no tilt,
flat even lighting, no shadows, empty streets, no people, no cars,
no bicycles, no text, no signs with letters, no labels, no watermark,
muted colors, clean pixel-art game map style, crisp edges
```

## City / downtown district

```
2D game map of a Japanese city district, [LANDMARKS: e.g. a konbini on the
corner, a ramen shop, a small park with a shrine, a parking lot], grid of
streets with sidewalks and crosswalks, buildings seen from above with
simple roofs, + UNIVERSAL CLAUSES
```

## Station plaza

```
2D game map of a small Japanese train station plaza, station building with
a curved roof at the top, bus roundabout in front, taxi rank, ticket gates
visible through the entrance, planters and benches, + UNIVERSAL CLAUSES
```

## Shopping street (shotengai)

```
2D game map of a covered Japanese shopping arcade, one long straight
pedestrian street, small shops packed on both sides with distinct colored
awnings, lantern posts, a side alley or two, + UNIVERSAL CLAUSES
```

## Residential / shrine neighborhood

```
2D game map of a quiet Japanese neighborhood, small houses with tiled
roofs along narrow lanes, a shrine with a red torii gate in a wooded
corner, a tiny playground, vending machines on corners, + UNIVERSAL CLAUSES
```

## Interior (single room)

```
2D game map of the interior of [a konbini / a ramen shop / a station
office], single rectangular room, floor fully visible, shelves and counters
as solid blocks along walls and aisles, entrance at the bottom edge,
+ UNIVERSAL CLAUSES
```

Interior rule: furniture must be blocky and wall-aligned — it becomes
collision rects later. "Cozy clutter" is unbuildable.

## Per-generator notes

- **Midjourney**: `--no people, cars, text, shadows, perspective` and
  `--style raw`. `--ar 16:9` for districts, `--ar 3:2` for interiors.
  "video game map" + "pixel art" together pulls toward clean grids.
- **DALL-E 3**: insists on adding shop-name text — end the prompt with
  "absolutely no letters or numbers anywhere". 1792x1024 for districts.
- **Stable Diffusion**: negative prompt: "people, humans, cars, vehicles,
  text, letters, watermark, signature, shadows, perspective, fisheye, tilt
  shift". A top-down/map LoRA helps; denoise low if img2img from a sketch.

## Phrases that BREAK measurability

- "isometric" — NOT top-down; angles break cell mapping
- "atmospheric / cinematic lighting" — shadows read as objects
- "bustling / lively / crowded" — people and stalls everywhere
- "aerial photography" / "satellite view" — realistic textures, unusable as
  pixel reference and full of cars
- "hand-drawn sketch" — wobbly lines, no straight streets to measure
- "detailed signage / neon signs with kanji" — text artifacts

## Repair prompts

- perspective crept in → "strictly orthographic, every street parallel to
  the image edges, zero vanishing point"
- cars/people appeared → "completely empty city, no vehicles, no humans,
  early morning stillness" (then flatfill the stragglers)
- shadows → "overcast flat light, objects cast no shadows"
- text on signs → "all shop signs are blank solid color panels"
