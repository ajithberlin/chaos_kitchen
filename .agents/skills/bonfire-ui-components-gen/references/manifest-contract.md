# Manifest contract

Use this reference when validating a manifest, diagnosing generator output, or
adapting another pixel UI kit to the generator.

## Required CSV columns

| Column | Contract |
|---|---|
| `component` | Stable family name, such as `button_primary` |
| `category` | Advisory grouping, such as `buttons`, `hud`, or `navigation` |
| `state` | State within the family, such as `default` or `pressed` |
| `width`, `height` | Positive source-image dimensions in pixels |
| `dimensions` | Exact lowercase `<width>x<height>` duplicate check |
| `suggested_filename` | Human-readable expected filename |
| `nine_slice` | `True` or `False` |
| `recommended_padding` | Nonnegative source-pixel border inset |
| `scaling` | `none`, `stretch`, or `tile` |
| `file` | Relative POSIX path below `--asset-root` |

Extra columns are retained by the source CSV but ignored. Empty manifests fail.

## Validation

The generator stages no output until every row passes:

- all required columns and values exist;
- component, category, and state use portable letter/digit/underscore/hyphen
  tokens so Dart and Markdown output cannot be structurally corrupted;
- integers and booleans parse exactly;
- `dimensions` agrees with `width` and `height`;
- `file` is relative, contains no parent traversal/backslashes, remains below
  the resolved asset root, and names an existing file;
- each `component`/`state` pair is unique;
- every family uses one category and source size;
- nine-slice padding leaves `width - 2 * padding > 0` and
  `height - 2 * padding > 0`;
- lower-camel identifiers derived from `component_state` do not collide;
- library names use lower snake case and catalog classes use upper camel case;
- Dart and Markdown output paths are different.

Diagnostics include CSV row, field, rejected value, and a correction. A
validation failure does not create either output.

## Path resolution

`file` is resolved against `--asset-root` only for filesystem checks.
`--asset-prefix` is the explicit Flutter bundle directory corresponding to that
root; it is joined with `file` for generated paths. It must be a safe relative
POSIX path. This separation keeps output deterministic when the command runs
from a nested directory or uses an absolute/`../` filesystem root.

Declare the containing asset directory in `pubspec.yaml`; the generator does
not edit `pubspec.yaml`.

## Generated Dart

The catalog contains:

- `PixelUiScaling` (`none`, `stretch`, `tile`);
- immutable `PixelUiAsset` metadata with `path`, `sourceSize`, `padding`,
  `nineSlice`, `scaling`, `FilterQuality.none`, and a safe source-space
  `centerSlice`;
- `flameKey()`, which removes Flame's configurable images-cache prefix from
  the full Flutter bundle path and rejects mismatches;
- one constant per component-state row;
- `byComponentAndState`, a typed nested lookup preserving CSV order.

The file is deterministic for the same manifest and options. It begins with a
generated-file warning. Regenerate it instead of hand-editing it.

## Advisory plan

The Markdown report groups states into families and suggests:

- `flutter` for buttons, actions, panels, HUD bars, minimap layers, and ordinary
  navigation controls;
- `shared` for markers and ambiguous assets.

No category can prove runtime behavior. A `marker_quest` inside a minimap is a
Flutter overlay; the same art following an NPC may be a Bonfire component or a
camera-projected Flutter widget. Resolve placement from the user's request.

## City-builder example

From the repository root:

```bash
python3 .agents/skills/build-bonfire-ui-components/scripts/manifest_to_dart.py \
  assets/images/ui/city_builder/manifest.csv \
  --asset-root assets/images/ui/city_builder \
  --asset-prefix assets/images/ui/city_builder \
  --dart-out lib/ui/city_builder/city_builder_ui_assets.g.dart \
  --plan-out .dart_tool/city_builder_ui_plan.md \
  --library-name city_builder_ui_assets \
  --class-name CityBuilderUiAssets
```

This manifest contains 46 assets in 27 families. Its generated plan is a
review artifact, not permission to create every listed component.
