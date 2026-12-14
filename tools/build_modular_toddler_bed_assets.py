#!/usr/bin/env python3
"""Build aligned modular toddler-bed layers from the approved source strip.

The five uploaded source images are copied byte-for-byte into the project and
remain read-only references.  This builder only crops, masks, and recolors the
approved pixels; it never overwrites a source image.
"""

from __future__ import annotations

from pathlib import Path
from typing import Iterable

from PIL import Image, ImageChops, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
BED_ROOT = ROOT / "assets" / "furniture" / "toddler_bed_approved"
SOURCE = BED_ROOT / "source" / "approved_blanket_motion_source.png"
BODY_SOURCE = (
    ROOT
    / "assets"
    / "animations"
    / "toddler_bed"
    / "approved_headless_body_source.png"
)

CANVAS = (192, 380)
BODY_CELL = (224, 400)

FRAME_TARGETS = {
    "cream": (239, 201, 177),
    "light_wood": (197, 143, 91),
    "dark_wood": (104, 68, 48),
    "white": (233, 232, 226),
    "pink": (220, 145, 169),
    "gray": (133, 138, 145),
}

PILLOW_TARGETS = {
    "white": (242, 241, 235),
    "cream": (238, 208, 188),
    "green": (135, 166, 103),
    "blue": (113, 157, 197),
    "pink": (222, 151, 174),
    "patterned": (180, 155, 202),
}

BLANKET_TARGETS = {
    "cream": (238, 202, 180),
    "blue": (70, 112, 173),
    "green": (111, 145, 76),
    "pink": (215, 126, 155),
    "red": (188, 74, 69),
    "stars": (45, 79, 139),
    "dots": (225, 185, 132),
    "plain": (226, 211, 191),
}


def _alpha_core_intervals(image: Image.Image) -> list[tuple[int, int]]:
    alpha = image.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
    used_columns: list[int] = []
    for x in range(image.width):
        if alpha.crop((x, 0, x + 1, image.height)).getbbox() is not None:
            used_columns.append(x)
    intervals: list[tuple[int, int]] = []
    start = previous = used_columns[0]
    for x in used_columns[1:]:
        if x > previous + 1:
            intervals.append((start, previous))
            start = x
        previous = x
    intervals.append((start, previous))
    if len(intervals) != 8:
        raise RuntimeError(f"Expected eight approved beds; found {len(intervals)}")
    return intervals


def _approved_bed_frames() -> list[Image.Image]:
    strip = Image.open(SOURCE).convert("RGBA")
    frames: list[Image.Image] = []
    for left, right in _alpha_core_intervals(strip):
        center_x = (left + right) / 2.0
        crop_left = round(center_x - CANVAS[0] / 2.0)
        frame = strip.crop((crop_left, 234, crop_left + CANVAS[0], 614))
        # Remove only the saturated generator-edge fringing outside the bed's
        # black silhouette.  Interior approved pixels are untouched.
        pixels = frame.load()
        for y in range(frame.height):
            for x in range(frame.width):
                red, green, blue, alpha = pixels[x, y]
                saturated_edge = (
                    (x < 12 or x > 180)
                    and alpha > 0
                    and max(red, green, blue) - min(red, green, blue) > 85
                    and (red > 180 or green > 180)
                )
                if saturated_edge:
                    pixels[x, y] = (0, 0, 0, 0)
        frames.append(frame)
    return frames


def _average_edge_color(image: Image.Image, box: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = box
    samples: list[tuple[int, int, int, int]] = []
    for x in range(x0, x1):
        samples.append(image.getpixel((x, y0)))
        samples.append(image.getpixel((x, y1 - 1)))
    for y in range(y0, y1):
        samples.append(image.getpixel((x0, y)))
        samples.append(image.getpixel((x1 - 1, y)))
    opaque = [pixel for pixel in samples if pixel[3] > 128]
    return tuple(sum(pixel[channel] for pixel in opaque) // len(opaque) for channel in range(4))


def _make_base(clean_frame: Image.Image) -> Image.Image:
    base = clean_frame.copy()

    # Remove the pillow with the surrounding approved headboard color.
    pillow_box = (17, 10, 175, 181)
    pillow_fill = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    fill_pixels = pillow_fill.load()
    top_color = (244, 208, 186, 255)
    bottom_color = (239, 200, 177, 255)
    for y in range(pillow_box[1], pillow_box[3]):
        amount = (y - pillow_box[1]) / (pillow_box[3] - pillow_box[1] - 1)
        color = tuple(round(top_color[channel] * (1.0 - amount) + bottom_color[channel] * amount) for channel in range(4))
        for x in range(pillow_box[0], pillow_box[2]):
            fill_pixels[x, y] = color
    pillow_mask = Image.new("L", CANVAS, 0)
    ImageDraw.Draw(pillow_mask).rounded_rectangle(pillow_box, radius=19, fill=255)
    pillow_mask = pillow_mask.filter(ImageFilter.GaussianBlur(1.25))
    base = Image.composite(pillow_fill, base, pillow_mask)

    # Rebuild the mattress interior from its own uncovered approved pixels.
    # Side rails, foot rail, outline, size, and placement remain untouched.
    source_mattress = clean_frame.crop((16, 246, 176, 350))
    rebuilt = source_mattress.resize((160, 169), Image.Resampling.BICUBIC)
    mattress_layer = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    mattress_layer.paste(rebuilt, (16, 181))
    mattress_mask = Image.new("L", CANVAS, 0)
    ImageDraw.Draw(mattress_mask).rounded_rectangle((15, 180, 177, 351), radius=24, fill=255)
    mattress_mask = mattress_mask.filter(ImageFilter.GaussianBlur(1.25))
    base = Image.composite(mattress_layer, base, mattress_mask)

    # Restore the original silhouette alpha exactly.
    base.putalpha(clean_frame.getchannel("A"))
    return base


def _difference_mask(
    foreground: Image.Image,
    background: Image.Image,
    region: tuple[int, int, int, int],
    threshold: int = 10,
) -> Image.Image:
    rgb_diff = ImageChops.difference(foreground.convert("RGB"), background.convert("RGB"))
    gray = rgb_diff.convert("L").point(lambda value: 255 if value >= threshold else 0)
    limited = Image.new("L", CANVAS, 0)
    limited.paste(gray.crop(region), region[:2])
    limited = limited.filter(ImageFilter.MaxFilter(5))
    return ImageChops.multiply(limited, foreground.getchannel("A"))


def _recolor(image: Image.Image, target: tuple[int, int, int], mask: Image.Image) -> Image.Image:
    output = image.copy()
    source = output.load()
    mask_pixels = mask.load()
    for y in range(output.height):
        for x in range(output.width):
            strength = mask_pixels[x, y] / 255.0
            if strength <= 0.0:
                continue
            red, green, blue, alpha = source[x, y]
            luminance = (red * 0.299 + green * 0.587 + blue * 0.114) / 255.0
            if luminance < 0.22:
                continue
            shade = 0.52 + luminance * 0.62
            replacement = tuple(min(255, round(channel * shade)) for channel in target)
            source[x, y] = (
                round(red * (1.0 - strength) + replacement[0] * strength),
                round(green * (1.0 - strength) + replacement[1] * strength),
                round(blue * (1.0 - strength) + replacement[2] * strength),
                alpha,
            )
    return output


def _frame_color_mask(base: Image.Image) -> Image.Image:
    mask = Image.new("L", CANVAS, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((3, 0, 188, 201), radius=24, fill=255)
    draw.rectangle((0, 0, 20, 380), fill=255)
    draw.rectangle((172, 0, 192, 380), fill=255)
    draw.rectangle((0, 344, 192, 380), fill=255)
    # Keep the reconstructed mattress neutral.
    draw.rounded_rectangle((17, 180, 175, 351), radius=22, fill=0)
    return ImageChops.multiply(mask, base.getchannel("A"))


def _pillow_layer(clean_frame: Image.Image, base: Image.Image) -> tuple[Image.Image, Image.Image]:
    del base
    mask = Image.new("L", CANVAS, 0)
    ImageDraw.Draw(mask).rounded_rectangle((33, 29, 154, 112), radius=17, fill=255)
    mask = ImageChops.multiply(mask, clean_frame.getchannel("A"))
    layer = clean_frame.copy()
    layer.putalpha(mask)
    return layer, mask


BLANKET_POLYGONS = [
    [(4, 184), (22, 177), (166, 177), (188, 190), (188, 253), (7, 253)],
    [(5, 184), (121, 160), (160, 158), (188, 174), (188, 255), (6, 255)],
    [(5, 185), (112, 142), (151, 137), (188, 158), (188, 258), (5, 258)],
    [(5, 190), (134, 102), (153, 103), (189, 162), (188, 261), (5, 261)],
]


def _blanket_layer(frame: Image.Image, index: int) -> tuple[Image.Image, Image.Image]:
    mask = Image.new("L", CANVAS, 0)
    ImageDraw.Draw(mask).polygon(BLANKET_POLYGONS[index], fill=255)
    mask = ImageChops.multiply(mask, frame.getchannel("A"))
    layer = frame.copy()
    layer.putalpha(mask)
    return layer, mask


def _draw_pattern(image: Image.Image, mask: Image.Image, kind: str) -> Image.Image:
    overlay = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    for row, y in enumerate(range(120, 252, 34)):
        for column, x in enumerate(range(26, 178, 38)):
            if mask.getpixel((x, y)) < 180:
                continue
            if kind == "dots":
                color = (187, 83, 67, 225) if (row + column) % 2 == 0 else (79, 126, 145, 225)
                draw.ellipse((x - 5, y - 5, x + 5, y + 5), fill=color)
            else:
                color = (244, 197, 67, 235)
                points: list[tuple[float, float]] = []
                from math import cos, pi, sin

                for point in range(10):
                    radius = 7 if point % 2 == 0 else 3
                    angle = -pi / 2 + point * pi / 5
                    points.append((x + cos(angle) * radius, y + sin(angle) * radius))
                draw.polygon(points, fill=color)
    overlay.putalpha(ImageChops.multiply(overlay.getchannel("A"), mask))
    return Image.alpha_composite(image, overlay)


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)


def _build_bed_layers() -> None:
    frames = _approved_bed_frames()
    base = _make_base(frames[0])
    frame_mask = _frame_color_mask(base)
    for name, target in FRAME_TARGETS.items():
        variant = base if name == "cream" else _recolor(base, target, frame_mask)
        _save(variant, BED_ROOT / "base" / f"bed_base_{name}.png")

    pillow, pillow_mask = _pillow_layer(frames[0], base)
    for name, target in PILLOW_TARGETS.items():
        variant = _recolor(pillow, target, pillow_mask)
        if name == "patterned":
            variant = _draw_pattern(variant, pillow_mask, "dots")
        _save(variant, BED_ROOT / "pillows" / f"pillow_{name}.png")

    for blanket_name, target in BLANKET_TARGETS.items():
        for index in range(4):
            layer, blanket_mask = _blanket_layer(frames[index], index)
            variant = _recolor(layer, target, blanket_mask)
            if blanket_name in ("stars", "dots"):
                variant = _draw_pattern(variant, blanket_mask, blanket_name)
            _save(
                variant,
                BED_ROOT
                / "blankets"
                / blanket_name
                / f"blanket_{blanket_name}_{index}.png",
            )

    # Proof uses the actual separate layers, not a flattened redesign source.
    proof = Image.new("RGBA", (CANVAS[0] * 4, CANVAS[1] * 2), (33, 27, 24, 255))
    samples = [
        ("cream", "white", "cream", 0),
        ("light_wood", "green", "blue", 1),
        ("dark_wood", "cream", "stars", 2),
        ("pink", "patterned", "dots", 3),
        ("white", "pink", "pink", 0),
        ("gray", "blue", "red", 3),
        ("cream", "cream", "green", 2),
        ("light_wood", "white", "plain", 1),
    ]
    for sample_index, (frame_name, pillow_name, blanket_name, state_index) in enumerate(samples):
        composite = Image.open(BED_ROOT / "base" / f"bed_base_{frame_name}.png").convert("RGBA")
        composite = Image.alpha_composite(
            composite,
            Image.open(BED_ROOT / "pillows" / f"pillow_{pillow_name}.png").convert("RGBA"),
        )
        composite = Image.alpha_composite(
            composite,
            Image.open(
                BED_ROOT
                / "blankets"
                / blanket_name
                / f"blanket_{blanket_name}_{state_index}.png"
            ).convert("RGBA"),
        )
        x = (sample_index % 4) * CANVAS[0]
        y = (sample_index // 4) * CANVAS[1]
        proof.alpha_composite(composite, (x, y))
    _save(proof, BED_ROOT / "previews" / "modular_bed_variant_proof.png")

    # User-facing proof of the exact installed cream blanket transition.
    transition_strip = Image.new(
        "RGBA", (CANVAS[0] * 4, CANVAS[1]), (33, 27, 24, 255)
    )
    transition_frames: list[Image.Image] = []
    for state_index in range(4):
        composite = Image.open(
            BED_ROOT / "base" / "bed_base_cream.png"
        ).convert("RGBA")
        composite = Image.alpha_composite(
            composite,
            Image.open(BED_ROOT / "pillows" / "pillow_white.png").convert(
                "RGBA"
            ),
        )
        composite = Image.alpha_composite(
            composite,
            Image.open(
                BED_ROOT
                / "blankets"
                / "cream"
                / f"blanket_cream_{state_index}.png"
            ).convert("RGBA"),
        )
        transition_strip.alpha_composite(composite, (state_index * CANVAS[0], 0))
        transition_frames.append(composite)
    _save(
        transition_strip,
        BED_ROOT / "previews" / "approved_clean_to_messy_preview.png",
    )
    transition_frames[0].save(
        BED_ROOT / "previews" / "approved_clean_to_messy_preview.gif",
        save_all=True,
        append_images=transition_frames[1:] + transition_frames[-2:0:-1],
        duration=260,
        loop=0,
        disposal=2,
        optimize=False,
    )


def _build_headless_body_atlas() -> None:
    source = Image.open(BODY_SOURCE).convert("RGBA")
    atlas = Image.new("RGBA", (BODY_CELL[0] * 8, BODY_CELL[1]), (0, 0, 0, 0))
    for index in range(8):
        left = round(index * source.width / 8)
        right = round((index + 1) * source.width / 8)
        cell = source.crop((left, 300, right, 700))
        alpha_box = cell.getchannel("A").point(lambda value: 255 if value >= 128 else 0).getbbox()
        if alpha_box is None:
            raise RuntimeError(f"Headless body frame {index} is empty")
        sprite = cell.crop(alpha_box)
        target_x = index * BODY_CELL[0] + (BODY_CELL[0] - sprite.width) // 2
        # Keep upright/climbing frames near the bottom and sleeping torsos near the bed head.
        target_y = BODY_CELL[1] - sprite.height - (18 if index < 5 else 90)
        atlas.alpha_composite(sprite, (target_x, target_y))
    _save(
        atlas,
        ROOT / "assets" / "animations" / "toddler_bed" / "shared_headless_body_atlas.png",
    )


def main() -> None:
    _build_bed_layers()
    _build_headless_body_atlas()
    print("Built approved modular toddler-bed layers and shared headless body atlas.")


if __name__ == "__main__":
    main()
