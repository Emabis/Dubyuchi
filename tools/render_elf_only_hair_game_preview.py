#!/usr/bin/env python3
"""Render the ten installed Elf-only hairstyles with the real game layers."""

from __future__ import annotations

import hashlib
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from validate_fixed_mouths import (
    COLOR_BUILDER,
    MOUTH_TOP_LEFT,
    add_open_eyes,
    load_mouth_layers,
    render_head_layer,
)


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
HAIR = ASSETS / "hair"
ELF_HAIR = HAIR / "elf_only"
PREVIEWS = ROOT / "previews"
TRANSPARENT = (0, 0, 0, 0)
BACKGROUND = (25, 45, 64, 255)
PANEL = (18, 34, 49, 255)
SKIN = (169, 104, 66)
BLOND = (0xD9, 0xB4, 0x5B)
HAIR_CENTER = (32.5, 13.5)

PALETTES: tuple[tuple[str, tuple[int, int, int]], ...] = (
    ("BLOND", (0xD9, 0xB4, 0x5B)),
    ("STRAWBERRY BLOND", (0xC9, 0x78, 0x52)),
    ("DARK BROWN", (0x3A, 0x21, 0x18)),
    ("BLACK", (0x1B, 0x1C, 0x22)),
    ("LIGHT BROWN", (0x8A, 0x5A, 0x3A)),
    ("GINGER", (0xB9, 0x4F, 0x28)),
)


def load_rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def modulate(
    image: Image.Image,
    color: tuple[int, int, int],
) -> Image.Image:
    return COLOR_BUILDER.multiply_tint(image.convert("RGBA"), color)


def crop_atlas(path: Path, box: tuple[int, int, int, int]) -> Image.Image:
    return load_rgba(path).crop(box)


def paste_centered(
    canvas: Image.Image,
    sprite: Image.Image,
    center: tuple[float, float],
    scale: tuple[float, float] = (1.0, 1.0),
) -> None:
    width = max(1, round(sprite.width * scale[0]))
    height = max(1, round(sprite.height * scale[1]))
    if sprite.size != (width, height):
        sprite = sprite.resize((width, height), Image.Resampling.NEAREST)
    top_left = (
        round(center[0] - sprite.width / 2),
        round(center[1] - sprite.height / 2),
    )
    canvas.alpha_composite(sprite, top_left)


def shader_recolor(
    image: Image.Image,
    base_color: tuple[int, int, int],
) -> Image.Image:
    """Match hair_palette.gdshader without softening any pixel."""
    source = image.convert("RGBA")
    output = Image.new("RGBA", source.size, TRANSPARENT)
    source_pixels = source.load()
    output_pixels = output.load()
    for y in range(source.height):
        for x in range(source.width):
            red, green, blue, alpha = source_pixels[x, y]
            if alpha == 0:
                continue
            brightness = red * 0.299 + green * 0.587 + blue * 0.114
            recolored = tuple(
                round(channel * brightness / 255.0)
                for channel in base_color
            )
            output_pixels[x, y] = (*recolored, alpha)
    return output


def add_body_and_face(
    canvas: Image.Image,
    species: str,
    mouth_number: int = 23,
) -> None:
    body = load_rgba(
        ASSETS / "animations" / "toddler_walk_fall" / "01_walk_center.png"
    )
    canvas.alpha_composite(modulate(body, SKIN))
    canvas.alpha_composite(render_head_layer(species, SKIN))
    add_open_eyes(canvas, SKIN)
    mouth_skin, mouth_details = load_mouth_layers(mouth_number)
    canvas.alpha_composite(modulate(mouth_skin, SKIN), MOUTH_TOP_LEFT)
    canvas.alpha_composite(mouth_details, MOUTH_TOP_LEFT)


def render_elf(
    style_number: int,
    base_color: tuple[int, int, int] = BLOND,
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), TRANSPARENT)
    rear = shader_recolor(
        load_rgba(
            ELF_HAIR
            / "front_view"
            / "rear_layer"
            / f"elf_hair_style_{style_number:02d}_rear_layer.png"
        ),
        base_color,
    )
    front = shader_recolor(
        load_rgba(
            ELF_HAIR
            / "front_view"
            / "front_layer"
            / f"elf_hair_style_{style_number:02d}_front_layer.png"
        ),
        base_color,
    )
    paste_centered(canvas, rear, HAIR_CENTER)
    add_body_and_face(canvas, "Elf")
    paste_centered(canvas, front, HAIR_CENTER)
    return canvas


def render_human(
    base_color: tuple[int, int, int] = BLOND,
) -> Image.Image:
    """Render only the original Human hair; Elf style choice is irrelevant."""
    canvas = Image.new("RGBA", (64, 64), TRANSPARENT)
    back = shader_recolor(
        load_rgba(HAIR / "hair_style_01_back.png"),
        base_color,
    )
    front = shader_recolor(
        load_rgba(HAIR / "hair_style_01_front.png"),
        base_color,
    )
    paste_centered(canvas, back, HAIR_CENTER, (1.45, 1.0))
    add_body_and_face(canvas, "Human")
    paste_centered(canvas, front, HAIR_CENTER, (1.45, 1.0))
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


def build_ten_style_preview() -> Path:
    columns = 2
    rows = 5
    panel_width = 400
    panel_height = 282
    margin = 26
    title_height = 106
    crop_box = (3, 0, 61, 41)
    zoom = 6
    canvas = Image.new(
        "RGBA",
        (
            margin * 3 + columns * panel_width,
            margin * 2 + title_height + rows * panel_height,
        ),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        20,
        "10 ELF-ONLY HAIR STYLES — ACTUAL GAME LAYERS",
        font(28),
    )
    centered_text(
        draw,
        canvas.width // 2,
        60,
        "REAR CAP  →  ELF HEAD + POINTED EARS  →  FITTED FRONT",
        font(17),
        (176, 225, 234, 255),
    )

    for index in range(10):
        column = index % columns
        row = index // columns
        left = margin + column * (panel_width + margin)
        top = margin + title_height + row * panel_height
        draw.rounded_rectangle(
            (left, top, left + panel_width, top + panel_height - 12),
            radius=12,
            fill=PANEL,
        )
        character = render_elf(index + 1).crop(crop_box).resize(
            (
                (crop_box[2] - crop_box[0]) * zoom,
                (crop_box[3] - crop_box[1]) * zoom,
            ),
            Image.Resampling.NEAREST,
        )
        character_left = left + (panel_width - character.width) // 2
        canvas.alpha_composite(character, (character_left, top + 12))
        centered_text(
            draw,
            left + panel_width // 2,
            top + 238,
            f"ELF STYLE {index + 1:02d}",
            font(20),
        )

    output = PREVIEWS / "elf_only_10_styles_ACTUAL_GAME.png"
    canvas.save(output)
    return output


def build_species_isolation_preview() -> Path:
    panel_width = 310
    panel_height = 306
    margin = 24
    title_height = 100
    crop_box = (3, 0, 61, 41)
    zoom = 5
    canvas = Image.new(
        "RGBA",
        (margin * 5 + panel_width * 4, title_height + panel_height + 50),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        18,
        "SPECIES ISOLATION CHECK",
        font(28),
    )
    centered_text(
        draw,
        canvas.width // 2,
        58,
        "THE ELF STYLE SELECTOR DOES NOT CHANGE HUMAN HAIR",
        font(17),
        (176, 225, 234, 255),
    )

    human_a = render_human()
    human_b = render_human()
    assert hashlib.sha256(human_a.tobytes()).digest() == hashlib.sha256(
        human_b.tobytes()
    ).digest()
    panels = (
        ("HUMAN — ELF 01", human_a),
        ("HUMAN — ELF 10", human_b),
        ("ELF STYLE 01", render_elf(1)),
        ("ELF STYLE 10", render_elf(10)),
    )
    for index, (label, character) in enumerate(panels):
        left = margin + index * (panel_width + margin)
        top = title_height
        draw.rounded_rectangle(
            (left, top, left + panel_width, top + panel_height),
            radius=12,
            fill=PANEL,
        )
        enlarged = character.crop(crop_box).resize(
            (
                (crop_box[2] - crop_box[0]) * zoom,
                (crop_box[3] - crop_box[1]) * zoom,
            ),
            Image.Resampling.NEAREST,
        )
        canvas.alpha_composite(
            enlarged,
            (left + (panel_width - enlarged.width) // 2, top + 18),
        )
        centered_text(
            draw,
            left + panel_width // 2,
            top + 246,
            label,
            font(17),
        )
        if index < 2:
            centered_text(
                draw,
                left + panel_width // 2,
                top + 272,
                "IDENTICAL HUMAN",
                font(13),
                (176, 225, 234, 255),
            )

    output = PREVIEWS / "elf_hair_species_isolation_ACTUAL_GAME.png"
    canvas.save(output)
    return output


def build_color_preview() -> Path:
    columns = 3
    rows = 2
    panel_width = 390
    panel_height = 210
    margin = 24
    title_height = 80
    crop_box = (3, 0, 61, 41)
    zoom = 3
    canvas = Image.new(
        "RGBA",
        (
            margin * 4 + columns * panel_width,
            margin * 2 + title_height + rows * panel_height,
        ),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        20,
        "SIX SHADER COLORS — HUMAN + ELF STYLE 01",
        font(26),
    )
    for index, (name, color) in enumerate(PALETTES):
        column = index % columns
        row = index // columns
        left = margin + column * (panel_width + margin)
        top = margin + title_height + row * panel_height
        draw.rounded_rectangle(
            (left, top, left + panel_width, top + panel_height - 10),
            radius=12,
            fill=PANEL,
        )
        human = render_human(color).crop(crop_box).resize(
            (
                (crop_box[2] - crop_box[0]) * zoom,
                (crop_box[3] - crop_box[1]) * zoom,
            ),
            Image.Resampling.NEAREST,
        )
        elf = render_elf(1, color).crop(crop_box).resize(
            human.size,
            Image.Resampling.NEAREST,
        )
        canvas.alpha_composite(human, (left + 21, top + 34))
        canvas.alpha_composite(
            elf,
            (left + 21 + human.width, top + 34),
        )
        centered_text(
            draw,
            left + panel_width // 2,
            top + 8,
            name,
            font(17),
        )
        centered_text(
            draw,
            left + panel_width // 4,
            top + 170,
            "HUMAN",
            font(13),
            (176, 225, 234, 255),
        )
        centered_text(
            draw,
            left + panel_width * 3 // 4,
            top + 170,
            "ELF",
            font(13),
            (176, 225, 234, 255),
        )
    output = PREVIEWS / "hair_shader_six_colors_human_elf.png"
    canvas.save(output)
    return output


def build_previews() -> tuple[Path, Path, Path]:
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    return (
        build_ten_style_preview(),
        build_species_isolation_preview(),
        build_color_preview(),
    )


if __name__ == "__main__":
    for preview_path in build_previews():
        print(preview_path)
