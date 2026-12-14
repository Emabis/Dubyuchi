#!/usr/bin/env python3
"""Render the repaired Medium fronts from the same files the game loads."""

from __future__ import annotations

import importlib.util
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[1]
WORK_ROOT = PROJECT_ROOT.parent
BEFORE_PROJECT = (
    WORK_ROOT.parent
    / "DubyuchiIntro_FOREHEAD_HAIRLINES_FIXED_WORK"
    / "DubyuchiIntro_WALK_FALL_ANIMATED"
)
PACK_RELATIVE = Path("assets/hair/human_medium_52/sprites_43x64/medium")
PREVIEW_ROOT = PROJECT_ROOT / "previews"
STRAWBERRY_BLOND = (201, 120, 82)
BACKGROUND = (7, 17, 29, 255)
PANEL = (23, 43, 59, 255)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


RENDERER = load_module(
    "medium_eye_hairline_proof_renderer",
    PROJECT_ROOT / "tools" / "validate_human_52_hair_game.py",
)


def font(size: int) -> ImageFont.ImageFont:
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation2/LiberationSans-Bold.ttf",
    ):
        if Path(path).is_file():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def centered_text(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    y: int,
    value: str,
    selected_font: ImageFont.ImageFont,
    fill: tuple[int, int, int, int] = (242, 249, 255, 255),
) -> None:
    bounds = draw.textbbox((0, 0), value, font=selected_font)
    width = bounds[2] - bounds[0]
    draw.text((center_x - width // 2, y), value, font=selected_font, fill=fill)


def record(project: Path, category: str, style: int) -> dict[str, object]:
    root = project / PACK_RELATIVE / category
    stem = f"human_medium_{category}_style_{style:02d}"
    return {
        "category": category,
        "style": style,
        "front_layer": Image.open(
            root / "front_layer" / f"{stem}_front.png"
        ).convert("RGBA"),
        "rear_layer": Image.open(
            root / "rear_layer" / f"{stem}_rear.png"
        ).convert("RGBA"),
    }


def head_crop(project: Path, category: str, style: int) -> Image.Image:
    character = RENDERER.render_character(
        record(project, category, style),
        STRAWBERRY_BLOND,
    )
    return character.crop((8, 0, 57, 48)).resize(
        (294, 288),
        Image.Resampling.NEAREST,
    )


def before_after() -> Path:
    examples = (
        ("straight", 7),
        ("straight", 8),
        ("straight", 12),
        ("wavy", 1),
        ("wavy", 8),
        ("curly", 6),
        ("curly", 7),
        ("curly", 11),
        ("curly", 12),
    )
    columns = 2
    tile_width = 294
    tile_height = 288
    gap = 16
    title_height = 92
    label_height = 34
    width = gap * 3 + tile_width * columns
    height = (
        title_height
        + gap
        + len(examples) * (tile_height + label_height + gap)
    )
    canvas = Image.new("RGBA", (width, height), PANEL)
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        width // 2,
        10,
        "MEDIUM HAIR — ACTUAL GAME LAYERS",
        font(25),
    )
    centered_text(
        draw,
        gap + tile_width // 2,
        54,
        "BEFORE",
        font(19),
        (255, 181, 170, 255),
    )
    centered_text(
        draw,
        gap * 2 + tile_width + tile_width // 2,
        54,
        "FIXED",
        font(19),
        (183, 246, 207, 255),
    )
    for row, (category, style) in enumerate(examples):
        top = title_height + gap + row * (tile_height + label_height + gap)
        for column, project in enumerate((BEFORE_PROJECT, PROJECT_ROOT)):
            left = gap + column * (tile_width + gap)
            tile = Image.new("RGBA", (tile_width, tile_height), BACKGROUND)
            tile.alpha_composite(head_crop(project, category, style))
            canvas.alpha_composite(tile, (left, top))
        label = f"MEDIUM {category.upper()} {style:02d}"
        centered_text(
            draw,
            width // 2,
            top + tile_height + 5,
            label,
            font(18),
        )
    path = PREVIEW_ROOT / "medium_eye_hairlines_before_after.png"
    canvas.convert("RGB").save(path, optimize=True)
    return path


def all_fixed() -> Path:
    styles = [
        *(('straight', style) for style in range(1, 15)),
        *(('wavy', style) for style in range(1, 15)),
        *(('curly', style) for style in range(1, 13)),
    ]
    columns = 5
    tile_width = 196
    tile_height = 192
    label_height = 28
    gap = 10
    title_height = 72
    rows = (len(styles) + columns - 1) // columns
    width = gap * (columns + 1) + tile_width * columns
    height = title_height + gap * (rows + 1) + rows * (tile_height + label_height)
    canvas = Image.new("RGBA", (width, height), PANEL)
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        width // 2,
        10,
        "40 REPAIRED MEDIUM FRONTS — GAME FILES",
        font(24),
    )
    centered_text(
        draw,
        width // 2,
        42,
        "Straight 01–14 • Wavy 01–14 • Curly 01–12",
        font(16),
        (185, 232, 244, 255),
    )
    for index, (category, style) in enumerate(styles):
        row = index // columns
        column = index % columns
        left = gap + column * (tile_width + gap)
        top = title_height + gap + row * (tile_height + label_height + gap)
        character = RENDERER.render_character(
            record(PROJECT_ROOT, category, style),
            STRAWBERRY_BLOND,
        )
        head = character.crop((8, 0, 57, 48)).resize(
            (196, 192),
            Image.Resampling.NEAREST,
        )
        tile = Image.new("RGBA", (tile_width, tile_height), BACKGROUND)
        tile.alpha_composite(head)
        canvas.alpha_composite(tile, (left, top))
        centered_text(
            draw,
            left + tile_width // 2,
            top + tile_height + 3,
            f"{category.upper()} {style:02d}",
            font(14),
        )
    path = PREVIEW_ROOT / "medium_eye_hairlines_fixed_actual_game.png"
    canvas.convert("RGB").save(path, optimize=True)
    return path


def main() -> None:
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    print(before_after())
    print(all_fixed())


if __name__ == "__main__":
    main()
