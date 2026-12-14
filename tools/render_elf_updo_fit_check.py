#!/usr/bin/env python3
"""Render the integrated 40 Elf updos on the live Elf toddler base."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from render_elf_only_hair_game_preview import (
    BLOND,
    SKIN,
    add_body_and_face,
    load_rgba,
    shader_recolor,
)
from validate_fixed_mouths import COLOR_BUILDER, render_head_layer


ROOT = Path(__file__).resolve().parents[1]
UPDO_ROOT = ROOT / "assets" / "hair" / "elf_updo_40"
PREVIEW_ROOT = ROOT / "previews" / "elf_updo_fit_check"
TRANSPARENT = (0, 0, 0, 0)
BACKGROUND = (25, 45, 64, 255)
PANEL = (18, 34, 49, 255)
# Put the 64x64 character lower inside a larger proof canvas so tall updos are
# visible. Relative to the live character, Godot centers each 43x64 updo at
# (32.5, 13.5), which is top-left (11, -18) before this proof-only offset.
CHARACTER_TOP_LEFT = (16, 24)
HAIR_TOP_LEFT = (27, 6)


def font(size: int):
    path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    return ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default()


def render_front(record: dict[str, object]) -> Image.Image:
    canvas = Image.new("RGBA", (96, 96), TRANSPARENT)
    rear = shader_recolor(load_rgba(UPDO_ROOT / str(record["rear_layer"])), BLOND)
    front = shader_recolor(load_rgba(UPDO_ROOT / str(record["front_layer"])), BLOND)
    tie = load_rgba(UPDO_ROOT / str(record["tie_front_layer"]))
    canvas.alpha_composite(rear, HAIR_TOP_LEFT)
    character = Image.new("RGBA", (64, 64), TRANSPARENT)
    add_body_and_face(character, "Elf")
    canvas.alpha_composite(character, CHARACTER_TOP_LEFT)
    canvas.alpha_composite(front, HAIR_TOP_LEFT)
    canvas.alpha_composite(tie, HAIR_TOP_LEFT)
    return canvas


def render_back(record: dict[str, object]) -> Image.Image:
    canvas = Image.new("RGBA", (96, 96), TRANSPARENT)
    character = Image.new("RGBA", (64, 64), TRANSPARENT)
    body = load_rgba(ROOT / "assets" / "animations" / "toddler_walk_fall" / "01_walk_center.png")
    character.alpha_composite(COLOR_BUILDER.multiply_tint(body, SKIN))
    character.alpha_composite(render_head_layer("Elf", SKIN))
    canvas.alpha_composite(character, CHARACTER_TOP_LEFT)
    hair = shader_recolor(load_rgba(UPDO_ROOT / str(record["back_view"])), BLOND)
    tie = load_rgba(UPDO_ROOT / str(record["tie_back_view"]))
    canvas.alpha_composite(hair, HAIR_TOP_LEFT)
    canvas.alpha_composite(tie, HAIR_TOP_LEFT)
    return canvas


def build_category(category: str, records: list[dict[str, object]]) -> Path:
    zoom = 4
    crop = (8, 0, 88, 90)
    pair_width = (crop[2] - crop[0]) * zoom
    pair_height = (crop[3] - crop[1]) * zoom
    panel_width = pair_width * 2 + 100
    panel_height = pair_height + 72
    margin = 24
    title_height = 86
    canvas = Image.new(
        "RGBA",
        (margin * 3 + panel_width * 2, title_height + margin * 2 + panel_height * 5),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    title = f"ELF UPDO FIT CHECK — {category.upper()}"
    bounds = draw.textbbox((0, 0), title, font=font(28))
    draw.text(((canvas.width - (bounds[2] - bounds[0])) // 2, 18), title, font=font(28), fill="white")
    subtitle = "EXACT 43×64 GAME LAYERS ON LIVE ELF HEAD — FRONT / BACK"
    bounds = draw.textbbox((0, 0), subtitle, font=font(16))
    draw.text(((canvas.width - (bounds[2] - bounds[0])) // 2, 56), subtitle, font=font(16), fill=(176, 225, 234, 255))

    for index, record in enumerate(records):
        column = index % 2
        row = index // 2
        left = margin + column * (panel_width + margin)
        top = title_height + margin + row * panel_height
        draw.rounded_rectangle((left, top, left + panel_width, top + panel_height - 12), radius=12, fill=PANEL)
        front = render_front(record).crop(crop).resize((pair_width, pair_height), Image.Resampling.NEAREST)
        back = render_back(record).crop(crop).resize((pair_width, pair_height), Image.Resampling.NEAREST)
        canvas.alpha_composite(front, (left + 24, top + 10))
        canvas.alpha_composite(back, (left + 52 + pair_width, top + 10))
        label = f"{category.upper()} {int(record['style']):02d}"
        bounds = draw.textbbox((0, 0), label, font=font(18))
        draw.text((left + (panel_width - (bounds[2] - bounds[0])) // 2, top + pair_height + 22), label, font=font(18), fill="white")
        draw.text((left + 24, top + pair_height - 12), "FRONT", font=font(13), fill=(176, 225, 234, 255))
        draw.text((left + 52 + pair_width, top + pair_height - 12), "BACK", font=font(13), fill=(176, 225, 234, 255))

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / f"elf_updo_{category}_fit_check.png"
    canvas.save(output)
    return output


def main() -> None:
    manifest = json.loads((UPDO_ROOT / "manifest.json").read_text(encoding="utf-8"))
    records = list(manifest["records"])
    for category in ("straight", "wavy", "curly", "coily"):
        selected = [record for record in records if record["category"] == category]
        print(build_category(category, selected))


if __name__ == "__main__":
    main()
