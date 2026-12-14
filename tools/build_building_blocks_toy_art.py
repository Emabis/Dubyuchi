#!/usr/bin/env python3
"""Build the small pixel-art world pile for the playable building-block toy."""

from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "toys" / "building_blocks" / "building_blocks_pile.png"

image = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
draw = ImageDraw.Draw(image)
outline = (45, 28, 17, 255)


def block(box, fill, highlight, shadow):
    x1, y1, x2, y2 = box
    draw.rectangle((x1, y1, x2, y2), fill=outline)
    draw.rectangle((x1 + 2, y1 + 2, x2 - 2, y2 - 2), fill=fill)
    draw.line((x1 + 3, y1 + 3, x2 - 3, y1 + 3), fill=highlight, width=2)
    draw.line((x2 - 3, y1 + 4, x2 - 3, y2 - 3), fill=shadow, width=2)
    draw.line((x1 + 3, y2 - 3, x2 - 3, y2 - 3), fill=shadow, width=2)


block((4, 44, 24, 58), (216, 74, 62, 255), (244, 124, 92, 255), (151, 48, 42, 255))
block((22, 42, 44, 58), (72, 126, 211, 255), (111, 171, 239, 255), (44, 79, 155, 255))
block((42, 45, 60, 58), (239, 194, 66, 255), (255, 226, 111, 255), (184, 132, 42, 255))
block((11, 30, 38, 44), (75, 158, 91, 255), (115, 201, 126, 255), (45, 105, 59, 255))
block((36, 28, 56, 45), (209, 93, 161, 255), (238, 137, 191, 255), (145, 58, 111, 255))
block((21, 15, 45, 31), (231, 133, 52, 255), (255, 179, 86, 255), (169, 82, 35, 255))
draw.rectangle((2, 58, 61, 61), fill=(39, 24, 14, 210))

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
image.save(OUTPUT)
print(OUTPUT)
