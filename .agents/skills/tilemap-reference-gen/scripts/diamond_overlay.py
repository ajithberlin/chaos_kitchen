"""Overlay projected cell boundaries on an isometric layout reference."""

import argparse
from PIL import Image, ImageDraw


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference")
    parser.add_argument("output")
    parser.add_argument(
        "--origin",
        nargs=2,
        type=int,
        required=True,
        metavar=("X", "Y"),
        help="image coordinates of the rear tip of cell 0,0",
    )
    parser.add_argument("--tile-width", type=int, default=64)
    parser.add_argument("--cols", type=int, required=True)
    parser.add_argument("--rows", type=int, required=True)
    args = parser.parse_args()
    if min(args.cols, args.rows, args.tile_width) < 1 or args.tile_width % 4:
        parser.error("Use positive dimensions and a tile width divisible by four.")
    image = Image.open(args.reference).convert("RGBA")
    overlay = Image.new("RGBA", image.size)
    draw = ImageDraw.Draw(overlay)
    ox, oy = args.origin
    half = args.tile_width // 2
    quarter = half // 2

    def project(x, y):
        return ox + (x - y) * half, oy + (x + y) * quarter

    for x in range(args.cols + 1):
        draw.line([project(x, 0), project(x, args.rows)], fill=(255, 222, 90, 180))
    for y in range(args.rows + 1):
        draw.line([project(0, y), project(args.cols, y)], fill=(119, 237, 224, 180))
    for x in range(args.cols):
        for y in range(args.rows):
            draw.text(
                project(x + 0.5, y + 0.5),
                f"{x},{y}",
                anchor="mm",
                fill="white",
                stroke_width=1,
                stroke_fill="#232634",
            )
    Image.alpha_composite(image, overlay).save(args.output)


if __name__ == "__main__":
    main()
