#!/usr/bin/env python3
"""Validate a pixel-UI manifest and emit Dart metadata plus a component plan."""

import argparse
import csv
import os
import re
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path, PurePosixPath
from typing import Dict, Iterable, List, Optional, Sequence, Tuple


REQUIRED_COLUMNS = (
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
)
SCALING_MODES = {"none", "stretch", "tile"}
LIBRARY_RE = re.compile(r"^[a-z][a-z0-9_]*$")
CLASS_RE = re.compile(r"^[A-Z][A-Za-z0-9]*$")
TOKEN_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")


class ManifestError(ValueError):
    """A manifest or generation contract violation."""


@dataclass(frozen=True)
class AssetRow:
    row_number: int
    component: str
    category: str
    state: str
    width: int
    height: int
    suggested_filename: str
    nine_slice: bool
    recommended_padding: int
    scaling: str
    file: str
    asset_path: str


@dataclass(frozen=True)
class ComponentFamily:
    name: str
    category: str
    rows: Tuple[AssetRow, ...]
    placement: str
    pattern: str

    @property
    def nine_slice(self) -> bool:
        return all(row.nine_slice for row in self.rows)

    @property
    def width(self) -> int:
        return self.rows[0].width

    @property
    def height(self) -> int:
        return self.rows[0].height


def _error(row_number: int, field: str, value: object, message: str) -> ManifestError:
    return ManifestError(
        f"row {row_number}, field '{field}', value {value!r}: {message}"
    )


def _required_text(raw: Dict[str, str], field: str, row_number: int) -> str:
    value = (raw.get(field) or "").strip()
    if not value:
        raise _error(row_number, field, raw.get(field), "value is required")
    return value


def _portable_token(raw: Dict[str, str], field: str, row_number: int) -> str:
    value = _required_text(raw, field, row_number)
    if not TOKEN_RE.fullmatch(value):
        raise _error(
            row_number,
            field,
            value,
            "expected a portable token using letters, digits, underscores, or hyphens",
        )
    return value


def _positive_int(raw: Dict[str, str], field: str, row_number: int) -> int:
    value = _required_text(raw, field, row_number)
    try:
        parsed = int(value)
    except ValueError as error:
        raise _error(row_number, field, value, "expected an integer") from error
    if parsed <= 0:
        raise _error(row_number, field, value, "expected an integer greater than zero")
    return parsed


def _nonnegative_int(raw: Dict[str, str], field: str, row_number: int) -> int:
    value = _required_text(raw, field, row_number)
    try:
        parsed = int(value)
    except ValueError as error:
        raise _error(row_number, field, value, "expected an integer") from error
    if parsed < 0:
        raise _error(row_number, field, value, "expected zero or a positive integer")
    return parsed


def _boolean(raw: Dict[str, str], field: str, row_number: int) -> bool:
    value = _required_text(raw, field, row_number).lower()
    if value == "true":
        return True
    if value == "false":
        return False
    raise _error(row_number, field, value, "expected True or False")


def _safe_asset_prefix(value: str) -> str:
    if not value or "\\" in value or any(ord(char) < 32 for char in value):
        raise ManifestError(
            f"unsafe asset prefix {value!r}; use a relative POSIX bundle path"
        )
    prefix = PurePosixPath(value)
    if prefix.is_absolute() or not prefix.parts or ".." in prefix.parts:
        raise ManifestError(
            f"unsafe asset prefix {value!r}; it must be a relative bundle path"
        )
    return prefix.as_posix().rstrip("/")


def _safe_asset_path(
    value: str, asset_root: Path, asset_prefix: str, row_number: int
) -> Tuple[str, Path]:
    if "\\" in value or any(ord(char) < 32 or ord(char) == 127 for char in value):
        raise _error(
            row_number,
            "file",
            value,
            "unsafe asset path; use a relative POSIX path",
        )
    relative = PurePosixPath(value)
    if relative.is_absolute() or not relative.parts or ".." in relative.parts:
        raise _error(
            row_number,
            "file",
            value,
            "unsafe asset path; it must stay below the asset root",
        )
    resolved_root = asset_root.resolve()
    resolved = resolved_root.joinpath(*relative.parts).resolve()
    if resolved != resolved_root and resolved_root not in resolved.parents:
        raise _error(
            row_number,
            "file",
            value,
            "unsafe asset path; it resolves outside the asset root",
        )
    if not resolved.is_file():
        raise _error(
            row_number,
            "file",
            value,
            f"asset does not exist at {resolved}",
        )
    flutter_path = PurePosixPath(asset_prefix, *relative.parts).as_posix()
    return flutter_path, resolved


def load_manifest(
    path: Path, asset_root: Path, asset_prefix: str
) -> List[AssetRow]:
    """Load and validate all manifest rows without producing output."""
    manifest_path = Path(path)
    root_path = Path(asset_root)
    bundle_prefix = _safe_asset_prefix(asset_prefix)
    if not manifest_path.is_file():
        raise ManifestError(f"manifest does not exist: {manifest_path}")
    if not root_path.is_dir():
        raise ManifestError(f"asset root does not exist: {root_path}")

    rows: List[AssetRow] = []
    seen: Dict[Tuple[str, str], int] = {}
    with manifest_path.open("r", encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        headers = reader.fieldnames or []
        missing = [column for column in REQUIRED_COLUMNS if column not in headers]
        if missing:
            raise ManifestError(
                "manifest is missing required columns: " + ", ".join(missing)
            )

        for row_number, raw in enumerate(reader, start=2):
            component = _portable_token(raw, "component", row_number)
            category = _portable_token(raw, "category", row_number)
            state = _portable_token(raw, "state", row_number)
            width = _positive_int(raw, "width", row_number)
            height = _positive_int(raw, "height", row_number)
            dimensions = _required_text(raw, "dimensions", row_number).lower()
            expected_dimensions = f"{width}x{height}"
            if dimensions != expected_dimensions:
                raise _error(
                    row_number,
                    "dimensions",
                    dimensions,
                    f"expected {expected_dimensions} from width and height",
                )
            suggested_filename = _required_text(
                raw, "suggested_filename", row_number
            )
            nine_slice = _boolean(raw, "nine_slice", row_number)
            padding = _nonnegative_int(raw, "recommended_padding", row_number)
            scaling = _required_text(raw, "scaling", row_number).lower()
            if scaling not in SCALING_MODES:
                raise _error(
                    row_number,
                    "scaling",
                    scaling,
                    "expected one of: none, stretch, tile",
                )
            file_value = _required_text(raw, "file", row_number)
            asset_path, _ = _safe_asset_path(
                file_value, root_path, bundle_prefix, row_number
            )

            if nine_slice and (width - 2 * padding <= 0 or height - 2 * padding <= 0):
                raise _error(
                    row_number,
                    "recommended_padding",
                    padding,
                    "nine-slice borders must leave a positive stretchable center",
                )

            key = (component, state)
            if key in seen:
                raise _error(
                    row_number,
                    "component/state",
                    f"{component}/{state}",
                    f"duplicate component/state; first declared on row {seen[key]}",
                )
            seen[key] = row_number
            rows.append(
                AssetRow(
                    row_number=row_number,
                    component=component,
                    category=category,
                    state=state,
                    width=width,
                    height=height,
                    suggested_filename=suggested_filename,
                    nine_slice=nine_slice,
                    recommended_padding=padding,
                    scaling=scaling,
                    file=file_value,
                    asset_path=asset_path,
                )
            )

    if not rows:
        raise ManifestError("manifest contains no component rows")
    return rows


def classify_family(name: str, category: str) -> Tuple[str, str]:
    """Return an advisory placement and implementation pattern."""
    if category in {"buttons", "actions"}:
        return "flutter", "stateful image control"
    if category == "panels":
        return "flutter", "nine-slice panel"
    if category == "hud" and name.startswith("bar_"):
        return "flutter", "layered resource bar"
    if category == "minimap":
        return "flutter", "minimap layer"
    if name.startswith("marker_"):
        return "shared", "marker sprite; choose from requested behavior"
    if category == "navigation":
        return "flutter", "navigation control or overlay asset"
    return "shared", "asset-backed component; choose from requested behavior"


def build_families(rows: Iterable[AssetRow]) -> List[ComponentFamily]:
    grouped: Dict[str, List[AssetRow]] = {}
    for row in rows:
        grouped.setdefault(row.component, []).append(row)

    families: List[ComponentFamily] = []
    for name, family_rows in grouped.items():
        first = family_rows[0]
        for row in family_rows[1:]:
            if row.category != first.category:
                raise _error(
                    row.row_number,
                    "category",
                    row.category,
                    f"component {name!r} uses category {first.category!r} on row {first.row_number}",
                )
            if (row.width, row.height) != (first.width, first.height):
                raise _error(
                    row.row_number,
                    "dimensions",
                    f"{row.width}x{row.height}",
                    f"component {name!r} uses {first.width}x{first.height} on row {first.row_number}",
                )
        placement, pattern = classify_family(name, first.category)
        families.append(
            ComponentFamily(
                name=name,
                category=first.category,
                rows=tuple(family_rows),
                placement=placement,
                pattern=pattern,
            )
        )
    return families


def _lower_camel(value: str) -> str:
    words = [word for word in re.split(r"[^A-Za-z0-9]+", value) if word]
    if not words:
        raise ManifestError(f"cannot derive a Dart identifier from {value!r}")
    identifier = words[0].lower() + "".join(word[:1].upper() + word[1:] for word in words[1:])
    if identifier[0].isdigit():
        identifier = "asset" + identifier[:1].upper() + identifier[1:]
    return identifier


def _dart_string(value: str) -> str:
    escaped: List[str] = []
    replacements = {
        "\\": "\\\\",
        "'": "\\'",
        "$": "\\$",
        "\n": "\\n",
        "\r": "\\r",
        "\t": "\\t",
        "\b": "\\b",
        "\f": "\\f",
    }
    for character in value:
        replacement = replacements.get(character)
        if replacement is not None:
            escaped.append(replacement)
        elif ord(character) < 32 or ord(character) == 127:
            escaped.append(f"\\u{ord(character):04x}")
        else:
            escaped.append(character)
    return "".join(escaped)


def _validate_dart_names(
    rows: Iterable[AssetRow], library_name: str, class_name: str
) -> Dict[Tuple[str, str], str]:
    if not LIBRARY_RE.fullmatch(library_name):
        raise ManifestError(
            f"invalid Dart library name {library_name!r}; use lower_snake_case"
        )
    if not CLASS_RE.fullmatch(class_name):
        raise ManifestError(
            f"invalid Dart class name {class_name!r}; use UpperCamelCase"
        )
    identifiers: Dict[Tuple[str, str], str] = {}
    claimed: Dict[str, Tuple[str, str]] = {}
    for row in rows:
        key = (row.component, row.state)
        identifier = _lower_camel(f"{row.component}_{row.state}")
        previous = claimed.get(identifier)
        if previous is not None and previous != key:
            raise ManifestError(
                "Dart identifier collision: "
                f"{previous[0]}/{previous[1]} and {row.component}/{row.state} "
                f"both become {identifier!r}"
            )
        claimed[identifier] = key
        identifiers[key] = identifier
    return identifiers


def render_dart(
    rows: Sequence[AssetRow],
    families: Sequence[ComponentFamily],
    library_name: str,
    class_name: str,
) -> str:
    """Render a typed Dart catalog without writing it."""
    identifiers = _validate_dart_names(rows, library_name, class_name)
    lines = [
        "// GENERATED FILE. DO NOT EDIT.",
        "// Regenerate from the pixel UI manifest with manifest_to_dart.py.",
        "// ignore: unnecessary_library_name",
        f"library {library_name};",
        "",
        "import 'package:flutter/material.dart';",
        "",
        "enum PixelUiScaling { none, stretch, tile }",
        "",
        "@immutable",
        "class PixelUiAsset {",
        "  const PixelUiAsset({",
        "    required this.path,",
        "    required this.sourceSize,",
        "    required this.padding,",
        "    required this.nineSlice,",
        "    required this.scaling,",
        "  });",
        "",
        "  final String path;",
        "  final Size sourceSize;",
        "  final double padding;",
        "  final bool nineSlice;",
        "  final PixelUiScaling scaling;",
        "",
        "  FilterQuality get filterQuality => FilterQuality.none;",
        "",
        "  String flameKey({String imagesPrefix = 'assets/images/'}) {",
        "    if (!path.startsWith(imagesPrefix)) {",
        "      throw ArgumentError.value(",
        "        imagesPrefix,",
        "        'imagesPrefix',",
        "        'Asset path does not start with the Flame images prefix',",
        "      );",
        "    }",
        "    return path.substring(imagesPrefix.length);",
        "  }",
        "",
        "  Rect? get centerSlice => nineSlice",
        "      ? Rect.fromLTRB(",
        "          padding,",
        "          padding,",
        "          sourceSize.width - padding,",
        "          sourceSize.height - padding,",
        "        )",
        "      : null;",
        "}",
        "",
        f"abstract final class {class_name} {{",
        f"  {class_name}._();",
        "",
    ]
    for row in rows:
        identifier = identifiers[(row.component, row.state)]
        lines.extend(
            [
                f"  static const PixelUiAsset {identifier} = PixelUiAsset(",
                f"    path: '{_dart_string(row.asset_path)}',",
                f"    sourceSize: Size({row.width}.0, {row.height}.0),",
                f"    padding: {row.recommended_padding}.0,",
                f"    nineSlice: {str(row.nine_slice).lower()},",
                f"    scaling: PixelUiScaling.{row.scaling},",
                "  );",
                "",
            ]
        )
    lines.append(
        "  static const Map<String, Map<String, PixelUiAsset>> byComponentAndState = {"
    )
    for family in families:
        lines.append(f"    '{_dart_string(family.name)}': {{")
        for row in family.rows:
            identifier = identifiers[(row.component, row.state)]
            lines.append(f"      '{_dart_string(row.state)}': {identifier},")
        lines.append("    },")
    lines.extend(["  };", "}", ""])
    return "\n".join(lines)


def render_plan(families: Sequence[ComponentFamily]) -> str:
    """Render an advisory Markdown plan without writing it."""
    lines = [
        "# Pixel UI Component Plan",
        "",
        "> Requested behavior overrides every placement hint in this report.",
        "> Use Flutter for screen-space layout and Flame/Bonfire for world-space or game-loop behavior.",
        "",
        "| Family | Category | Placement hint | Pattern | States | Size | Nine-slice |",
        "|---|---|---|---|---|---:|:---:|",
    ]
    for family in families:
        states = ", ".join(row.state for row in family.rows)
        lines.append(
            f"| `{family.name}` | {family.category} | {family.placement} | "
            f"{family.pattern} | {states} | {family.width}x{family.height} | "
            f"{'yes' if family.nine_slice else 'no'} |"
        )
    lines.extend(
        [
            "",
            "## Placement review",
            "",
            "Resolve every `shared` family from the requested behavior before implementation. ",
            "A minimap marker is normally Flutter overlay UI; a marker following a world object is normally a Flame/Bonfire component or a camera-projected Flutter overlay.",
            "",
        ]
    )
    return "\n".join(lines)


def _write_temporary(path: Path, content: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w",
        encoding="utf-8",
        newline="\n",
        prefix=f".{path.name}.",
        suffix=".tmp",
        dir=str(path.parent),
        delete=False,
    ) as handle:
        handle.write(content)
        return Path(handle.name)


def _snapshot_output(path: Path) -> Optional[bytes]:
    return path.read_bytes() if path.exists() else None


def _restore_outputs(snapshots: Dict[Path, Optional[bytes]]) -> List[str]:
    errors: List[str] = []
    for path, content in snapshots.items():
        try:
            if content is None:
                try:
                    path.unlink()
                except FileNotFoundError:
                    pass
            else:
                path.write_bytes(content)
        except OSError as error:
            errors.append(f"{path}: {error}")
    return errors


def generate(
    manifest: Path,
    asset_root: Path,
    asset_prefix: str,
    dart_out: Path,
    plan_out: Path,
    library_name: str,
    class_name: str,
) -> None:
    """Validate, render both outputs, then replace explicitly named files."""
    dart_path = Path(dart_out)
    plan_path = Path(plan_out)
    if dart_path.resolve() == plan_path.resolve():
        raise ManifestError("Dart and plan output paths must be different")

    rows = load_manifest(Path(manifest), Path(asset_root), asset_prefix)
    families = build_families(rows)
    dart = render_dart(rows, families, library_name, class_name)
    plan = render_plan(families)

    temporary_paths: List[Path] = []
    snapshots = {
        dart_path: _snapshot_output(dart_path),
        plan_path: _snapshot_output(plan_path),
    }
    try:
        dart_temp = _write_temporary(dart_path, dart)
        temporary_paths.append(dart_temp)
        plan_temp = _write_temporary(plan_path, plan)
        temporary_paths.append(plan_temp)
        os.replace(str(dart_temp), str(dart_path))
        temporary_paths.remove(dart_temp)
        os.replace(str(plan_temp), str(plan_path))
        temporary_paths.remove(plan_temp)
    except OSError as error:
        restore_errors = _restore_outputs(snapshots)
        if restore_errors:
            raise ManifestError(
                "output replacement failed and rollback was incomplete: "
                + "; ".join(restore_errors)
            ) from error
        raise ManifestError(
            f"output replacement failed; restored both outputs: {error}"
        ) from error
    finally:
        for temporary_path in temporary_paths:
            try:
                temporary_path.unlink()
            except FileNotFoundError:
                pass


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Validate a pixel UI manifest and generate Dart metadata."
    )
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--asset-root", type=Path, required=True)
    parser.add_argument(
        "--asset-prefix",
        required=True,
        help="Flutter bundle path corresponding to --asset-root",
    )
    parser.add_argument("--dart-out", type=Path, required=True)
    parser.add_argument("--plan-out", type=Path, required=True)
    parser.add_argument("--library-name", default="pixel_ui_assets")
    parser.add_argument("--class-name", default="PixelUiAssets")
    return parser


def main(argv: Sequence[str] = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        rows = load_manifest(args.manifest, args.asset_root, args.asset_prefix)
        families = build_families(rows)
        generate(
            args.manifest,
            args.asset_root,
            args.asset_prefix,
            args.dart_out,
            args.plan_out,
            args.library_name,
            args.class_name,
        )
    except ManifestError as error:
        print(f"manifest error: {error}", file=sys.stderr)
        return 2
    print(
        f"Generated {len(rows)} assets in {len(families)} component families: "
        f"{args.dart_out} and {args.plan_out}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
