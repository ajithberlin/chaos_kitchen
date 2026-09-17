# Pixel UI Component Plan

> Requested behavior overrides every placement hint in this report.
> Use Flutter for screen-space layout and Flame/Bonfire for world-space or game-loop behavior.

| Family | Category | Placement hint | Pattern | States | Size | Nine-slice |
|---|---|---|---|---|---:|:---:|
| `btn_primary` | ui | shared | asset-backed component; choose from requested behavior | default, hover, pressed | 64x32 | yes |
| `btn_secondary` | ui | shared | asset-backed component; choose from requested behavior | default, hover, pressed | 64x32 | yes |

## Placement review

Resolve every `shared` family from the requested behavior before implementation. 
A minimap marker is normally Flutter overlay UI; a marker following a world object is normally a Flame/Bonfire component or a camera-projected Flutter overlay.
