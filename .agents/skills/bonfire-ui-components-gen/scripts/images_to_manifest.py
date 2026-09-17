#!/usr/bin/env python3
"""Build a pixel-UI manifest.csv by scanning a directory of normalized PNGs.

Filename convention: ``<component>__<state>.png`` (double underscore
separates component from state). A file without ``__`` gets state
``default``. The first subdirectory below the asset root becomes the
category; files at the root use ``--category``.

Example layout::

    ui_kit/
      panels/drawer_panel__default.png      -> component drawer_panel, state default
      loaders/glow_loader__ring.png         -> component glow_loader, state ring
      bars/xp_bar__empty.png                -> component xp_bar, state empty
      bars/xp_bar__filled.png
      bars/xp_bar__complete.png

Nine-slice rows are declared explicitly, e.g. ``--nine-slice drawer_panel=14``.
Every produced manifest is validated with manifest_to_dart.load_manifest, so
the output is guaranteed to feed straight into the Dart generator.
"""

import argparse
import csv
import importlib.util
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

COLUMNS = (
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

# Canonical state ordering keeps generated output stable and readable.
STATE_ORDER = (
    "default",
    "hover",
    "focused",
    "pressed",
    "disabled",
    "empty",
    "filled",
    "complete",
)


class ScanError(ValueError):
    """The asset directory cannot produce a valid manifest."""


def _load_validator():
    script = Path(__file__).resolve().with_name("manifest_to_dart.py")
    spec = importlib.util.spec_from_file_location("manifest_to_dart", script)
    if spec is None or spec.loader is None:
        raise ScanError(f"unable to load {script}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def parse_assignment(value: str) -> Tuple[str, int]:
    if "=" not in value:
        raise argparse.ArgumentTypeError(
            f"expected component=value, got {value!r}"
        )
    name, _, raw = value.partition("=")
    name = name.strip()
    try:
        parsed = int(raw)
    except ValueError as error:
        raise argparse.ArgumentTypeError(
            f"expected an integer in {value!r}"
        ) from error
    if not name or parsed < 0:
        raise argparse.ArgumentTypeError(f"invalid assignment {value!r}")
    return name, parsed


def parse_scaling_assignment(value: str) -> Tuple[str, str]:
    if "=" not in value:
        raise argparse.ArgumentTypeError(
            f"expected component=mode, got {value!r}"
        )
    name, _, mode = value.partition("=")
    name, mode = name.strip(), mode.strip().lower()
    if not name or mode not in {"none", "stretch", "tile"}:
        raise argparse.ArgumentTypeError(
            f"expected component=none|stretch|tile, got {value!r}"
        )
    return name, mode


def split_filename(stem: str) -> Tuple[str, str]:
    if "__" in stem:
        component, _, state = stem.partition("__")
        if not component or not state:
            raise ScanError(
                f"cannot derive component/state from {stem!r}; "
                "use <component>__<state>.png"
            )
        return component, state
    return stem, "default"


def scan_assets(
    asset_root: Path,
    default_category: str = "ui",
    nine_slice: Optional[Dict[str, int]] = None,
    scaling: Optional[Dict[str, str]] = None,
) -> List[Dict[str, str]]:
    if not asset_root.is_dir():
        raise ScanError(f"asset root does not exist: {asset_root}")
    nine_slice = nine_slice or {}
    scaling = scaling or {}

    rows: List[Dict[str, str]] = []
    for path in sorted(asset_root.rglob("*.png")):
        relative = path.relative_to(asset_root)
        component, state = split_filename(path.stem)
        category = relative.parts[0] if len(relative.parts) > 1 else default_category
        with Image.open(path) as image:
            width, height = image.size
        is_nine_slice = component in nine_slice
        padding = nine_slice.get(component, 0)
        mode = scaling.get(component, "stretch" if is_nine_slice else "none")
        rows.append(
            {
                "component": component,
                "category": category,
                "state": state,
                "width": str(width),
                "height": str(height),
                "dimensions": f"{width}x{height}",
                "suggested_filename": path.name,
                "nine_slice": "True" if is_nine_slice else "False",
                "recommended_padding": str(padding),
                "scaling": mode,
                "file": relative.as_posix(),
            }
        )
    if not rows:
        raise ScanError(f"no PNG assets found below {asset_root}")

    declared = set(nine_slice) | set(scaling)
    found = {row["component"] for row in rows}
    unknown = declared - found
    if unknown:
        raise ScanError(
            "options reference components with no PNG: " + ", ".join(sorted(unknown))
        )

    order = {state: index for index, state in enumerate(STATE_ORDER)}
    rows.sort(
        key=lambda row: (
            row["component"],
            order.get(row["state"], len(order)),
            row["state"],
        )
    )
    return rows


def write_manifest(rows: List[Dict[str, str]], output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_suffix(output.suffix + ".tmp")
    with temporary.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=COLUMNS)
        writer.writeheader()
        writer.writerows(rows)
    temporary.replace(output)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Scan normalized PNGs and write a validated manifest.csv."
    )
    parser.add_argument("asset_root", type=Path)
    parser.add_argument(
        "--output",
        type=Path,
        default=None,
        help="manifest path (default: <asset_root>/manifest.csv)",
    )
    parser.add_argument(
        "--category",
        default="ui",
        help="category for PNGs directly at the asset root",
    )
    parser.add_argument(
        "--nine-slice",
        type=parse_assignment,
        action="append",
        default=[],
        metavar="COMPONENT=PADDING",
        help="declare a nine-slice component and its border padding; repeatable",
    )
    parser.add_argument(
        "--scaling",
        type=parse_scaling_assignment,
        action="append",
        default=[],
        metavar="COMPONENT=MODE",
        help="override scaling (none/stretch/tile) per component; repeatable",
    )
    parser.add_argument(
        "--asset-prefix",
        default=None,
        help="Flutter bundle prefix used for validation, e.g. assets/images/ui/kit",
    )
    return parser


def main(argv=None) -> int:
    args = build_parser().parse_args(argv)
    output = args.output or (args.asset_root / "manifest.csv")
    try:
        rows = scan_assets(
            args.asset_root,
            default_category=args.category,
            nine_slice=dict(args.nine_slice),
            scaling=dict(args.scaling),
        )
        write_manifest(rows, output)
        validator = _load_validator()
        prefix = args.asset_prefix or "assets"
        validator.load_manifest(output, args.asset_root, prefix)
    except ScanError as error:
        print(f"scan error: {error}", file=sys.stderr)
        return 2
    except Exception as error:  # validator ManifestError
        print(f"manifest error: {error}", file=sys.stderr)
        return 2
    families = {row["component"] for row in rows}
    print(f"Wrote {len(rows)} rows in {len(families)} families: {output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
