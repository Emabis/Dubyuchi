#!/usr/bin/env python3
"""Render debug-only collision overlays over the unchanged dresser sprites."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "furniture" / "toddler_dressers"
OUTPUT = ASSETS / "previews" / "dresser_collision_footprint_proof.png"
VARIANTS = [
    ("classic_wood", "WOOD", (-10, 60, 156, 56), (-10, 80, 126, 16)),
    ("white", "WHITE", (-8, 60, 160, 56), (-8, 80, 132, 16)),
    ("cubby_bins", "DARK CUBBY/BIN", (-8, 60, 170, 56), (-8, 80, 140, 16)),
    ("cute_bear", "BEAR", (-6, 62, 142, 56), (-6, 80, 114, 16)),
]

scale = 2
cell_w, cell_h = 420, 500
canvas = Image.new("RGB", (cell_w * 2, cell_h * 2), (35, 31, 29))
font_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
small_path = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
font = ImageFont.truetype(font_path, 22)
small = ImageFont.truetype(small_path, 17)


def rect_from_center(cx: float, cy: float, width: float, height: float, ox: int, oy: int):
    center_x = ox + 96 * scale + cx * scale
    center_y = oy + 96 * scale + cy * scale
    return (
        round(center_x - width * scale / 2),
        round(center_y - height * scale / 2),
        round(center_x + width * scale / 2),
        round(center_y + height * scale / 2),
    )


for index, (variant, label, interaction, footprint) in enumerate(VARIANTS):
    col, row = index % 2, index // 2
    cell_x, cell_y = col * cell_w, row * cell_h
    sprite = Image.open(ASSETS / f"dresser_{variant}_closed.png").convert("RGBA")
    sprite = sprite.resize((192 * scale, 192 * scale), Image.Resampling.NEAREST)
    origin_x = cell_x + (cell_w - sprite.width) // 2
    origin_y = cell_y + 42
    canvas.paste(sprite, (origin_x, origin_y), sprite)
    overlay = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    ix, iy, iw, ih = interaction
    fx, fy, fw, fh = footprint
    interaction_rect = rect_from_center(ix, iy, iw, ih, origin_x, origin_y)
    footprint_rect = rect_from_center(fx, fy, fw, fh, origin_x, origin_y)
    draw.rectangle(interaction_rect, fill=(40, 190, 255, 48), outline=(55, 205, 255, 255), width=4)
    draw.rectangle(footprint_rect, fill=(255, 77, 70, 105), outline=(255, 77, 70, 255), width=5)
    canvas = Image.alpha_composite(canvas.convert("RGBA"), overlay).convert("RGB")
    draw = ImageDraw.Draw(canvas)
    draw.text((cell_x + 18, cell_y + 12), label, font=font, fill=(255, 245, 230))
    draw.text(
        (cell_x + 18, cell_y + 432),
        f"RED physical: {int(fw)}x{int(fh)} at base",
        font=small,
        fill=(255, 125, 115),
    )
    draw.text(
        (cell_x + 18, cell_y + 457),
        f"BLUE interaction: {int(iw)}x{int(ih)} (Area2D only)",
        font=small,
        fill=(105, 215, 255),
    )

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
canvas.save(OUTPUT)
print(OUTPUT)
