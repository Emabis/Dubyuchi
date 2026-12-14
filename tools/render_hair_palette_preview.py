#!/usr/bin/env python3
"""Render the six Godot hair-shader palettes on both current head types."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from render_elf_only_hair_game_preview import (
    ASSETS,
    HAIR,
    SKIN,
    build_color_preview,
    crop_atlas,
    load_rgba,
    modulate,
    paste_centered,
)


ROOT = Path(__file__).resolve().parents[1]
PREVIEWS = ROOT / "previews"
TRANSPARENT = (0, 0, 0, 0)
BACKGROUND = (25, 45, 64, 255)
PANEL = (18, 34, 49, 255)

PALETTES: tuple[tuple[str, tuple[int, int, int]], ...] = (
    ("BLOND", (0xD9, 0xB4, 0x5B)),
    ("STRAWBERRY BLOND", (0xC9, 0x78, 0x52)),
    ("DARK BROWN", (0x3A, 0x21, 0x18)),
    ("BLACK", (0x1B, 0x1C, 0x22)),
    ("LIGHT BROWN", (0x8A, 0x5A, 0x3A)),
    ("GINGER", (0xB9, 0x4F, 0x28)),
)


def shader_recolor(
    image: Image.Image,
    base_color: tuple[int, int, int],
) -> Image.Image:
    """Match hair_palette.gdshader, including future grayscale shadow pixels."""
    source = image.convert("RGBA")
    output = Image.new("RGBA", source.size, TRANSPARENT)
    for y in range(source.height):
        for x in range(source.width):
            red, green, blue, alpha = source.getpixel((x, y))
            if alpha == 0:
                continue
            brightness = red * 0.299 + green * 0.587 + blue * 0.114
            pixel_color = tuple(
                round(channel * brightness / 255.0)
                for channel in base_color
            )
            output.putpixel((x, y), (*pixel_color, alpha))
    return output


def add_face_layers(canvas: Image.Image, elf: bool) -> None:
    center = (32.0, 15.5)
    if elf:
        head = modulate(
            load_rgba(ASSETS / "body_parts" / "06_head_elf.png"),
            SKIN,
        )
        paste_centered(canvas, head, center, (1.0, 0.794118))
    else:
        head = modulate(
            load_rgba(ASSETS / "body_parts" / "01_head_round_human.png"),
            SKIN,
        )
        paste_centered(canvas, head, center, (0.674419, 0.642857))

    eye_skin = modulate(
        crop_atlas(
            ASSETS / "eyes" / "image_24be5e_skin_mask.png",
            (0, 0, 16, 8),
        ),
        SKIN,
    )
    eye_details = crop_atlas(
        ASSETS / "eyes" / "image_24be5e_details.png",
        (0, 0, 16, 8),
    )
    paste_centered(canvas, eye_skin, (32.0, 17.0), (1.5, 1.5))
    paste_centered(canvas, eye_details, (32.0, 17.0), (1.5, 1.5))

    mouth_skin = modulate(
        crop_atlas(
            ASSETS / "mouths" / "mouth_skin_atlas_27.png",
            (0, 0, 24, 12),
        ),
        SKIN,
    )
    mouth_details = crop_atlas(
        ASSETS / "mouths" / "mouth_detail_atlas_27.png",
        (0, 0, 24, 12),
    )
    paste_centered(canvas, mouth_skin, (32.0, 26.0))
    paste_centered(canvas, mouth_details, (32.0, 26.0))


def render_head(
    base_color: tuple[int, int, int],
    elf: bool,
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), TRANSPARENT)
    center = (32.0, 15.5)

    if elf:
        back = shader_recolor(
            load_rgba(
                HAIR
                / "elf_only"
                / "front_view"
                / "rear_layer"
                / "elf_hair_style_01_rear_layer.png"
            ),
            base_color,
        )
        front = shader_recolor(
            load_rgba(
                HAIR
                / "elf_only"
                / "front_view"
                / "front_layer"
                / "elf_hair_style_01_front_layer.png"
            ),
            base_color,
        )
        paste_centered(canvas, back, center)
        add_face_layers(canvas, True)
        paste_centered(canvas, front, center)
    else:
        back = shader_recolor(
            load_rgba(HAIR / "hair_style_01_back.png"),
            base_color,
        )
        front = shader_recolor(
            load_rgba(HAIR / "hair_style_01_front.png"),
            base_color,
        )
        paste_centered(canvas, back, center, (1.45, 1.0))
        add_face_layers(canvas, False)
        paste_centered(canvas, front, center, (1.45, 1.0))

    return canvas


def font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    if path.exists():
        return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def centered_text(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    y: int,
    text: str,
    text_font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    fill: tuple[int, int, int, int] = (255, 255, 255, 255),
) -> None:
    bounds = draw.textbbox((0, 0), text, font=text_font)
    draw.text(
        (center_x - (bounds[2] - bounds[0]) // 2, y),
        text,
        font=text_font,
        fill=fill,
    )


def build_preview() -> Path:
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    columns = 3
    rows = 2
    panel_width = 470
    panel_height = 235
    margin = 24
    title_height = 72
    canvas = Image.new(
        "RGBA",
        (
            margin * 2 + columns * panel_width,
            margin * 2 + title_height + rows * panel_height,
        ),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        22,
        "SIX PIXEL-HAIR SHADER COLORS — HUMAN + ELF",
        font(30),
    )

    crop_box = (4, 0, 60, 38)
    zoom = 4
    label_font = font(21)
    small_font = font(15)
    for index, (name, color) in enumerate(PALETTES):
        column = index % columns
        row = index // columns
        left = margin + column * panel_width
        top = margin + title_height + row * panel_height
        ImageDraw.Draw(canvas).rounded_rectangle(
            (left + 8, top + 8, left + panel_width - 8, top + panel_height - 8),
            radius=12,
            fill=PANEL,
        )

        human = render_head(color, False).crop(crop_box).resize(
            ((crop_box[2] - crop_box[0]) * zoom,
             (crop_box[3] - crop_box[1]) * zoom),
            Image.Resampling.NEAREST,
        )
        elf = render_head(color, True).crop(crop_box).resize(
            human.size,
            Image.Resampling.NEAREST,
        )
        pair_width = human.width + elf.width
        pair_left = left + (panel_width - pair_width) // 2
        pair_top = top + 42
        canvas.alpha_composite(human, (pair_left, pair_top))
        canvas.alpha_composite(elf, (pair_left + human.width, pair_top))
        centered_text(
            draw,
            left + panel_width // 2,
            top + 12,
            name,
            label_font,
        )
        centered_text(
            draw,
            pair_left + human.width // 2,
            top + 198,
            "HUMAN",
            small_font,
            (176, 225, 234, 255),
        )
        centered_text(
            draw,
            pair_left + human.width + elf.width // 2,
            top + 198,
            "ELF",
            small_font,
            (176, 225, 234, 255),
        )

    path = PREVIEWS / "hair_shader_six_colors_human_elf.png"
    canvas.save(path)
    return path


if __name__ == "__main__":
    preview_path = build_color_preview()
    print(preview_path)
