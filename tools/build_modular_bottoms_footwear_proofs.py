#!/usr/bin/env python3
"""Render proof sheets from the exact PNG layers loaded by Godot."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets" / "clothing" / "modular"
OUTPUT_ROOT = ROOT / "previews" / "modular_bottoms_footwear"
POSES = [
    "00_walk_left",
    "01_walk_center",
    "02_walk_right",
    "03_overstep",
    "04_stumble",
    "05_kneel",
    "06_catch",
    "07_fallen",
]
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = FONT_PATH.replace("Sans.ttf", "Sans-Bold.ttf") if bold else FONT_PATH
    return ImageFont.truetype(path, size)


def tint_body(image: Image.Image, skin: str = "#D9A066") -> Image.Image:
    source = image.convert("RGBA")
    solid = Image.new("RGBA", source.size, skin)
    tinted = ImageChops.multiply(source, solid)
    tinted.putalpha(source.getchannel("A"))
    return tinted


def layer(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def compose_loadout(pose: str, pants: str, socks: str | None, shoes: str) -> Image.Image:
    result = tint_body(layer(ROOT / "assets" / "animations" / "toddler_walk_fall" / f"{pose}.png"))
    if socks:
        result.alpha_composite(layer(ASSET_ROOT / socks / "front" / f"{pose}.png"))
    result.alpha_composite(layer(ASSET_ROOT / pants / "front" / f"{pose}.png"))
    result.alpha_composite(layer(ROOT / "assets" / "clothing" / "tshirts" / "01_red" / "front" / f"{pose}.png"))
    result.alpha_composite(layer(ASSET_ROOT / shoes / "front" / f"{pose}.png"))
    return result


def compose_boot_fit(pose: str, under_dress: bool) -> Image.Image:
    result = tint_body(
        layer(ROOT / "assets" / "animations" / "toddler_walk_fall" / f"{pose}.png"),
        "#775D55",
    )
    result.alpha_composite(
        layer(ASSET_ROOT / "rb03_teal_solid" / "front" / f"{pose}.png")
    )
    if under_dress:
        # This matches the Godot scene order: footwear above pants/shirts but
        # below OnePieceLayer and OuterwearLayer.
        result.alpha_composite(
            layer(
                ROOT
                / "assets"
                / "clothing"
                / "seasonal"
                / "sp06_pink_flower_bow_dress"
                / "front"
                / f"{pose}.png"
            )
        )
    return result


def build_pose_proof() -> Path:
    OUTPUT_ROOT.mkdir(parents=True, exist_ok=True)
    loadouts = [
        ("EVERYDAY: PANTS + SOCKS + SNEAKERS", "gp01_navy_drawstring", "gs01_white", "sn01_red_canvas"),
        ("CARGO STORAGE + RAIN BOOTS", "gp03_olive_cargo", "gs03_blue", "rb01_yellow_solid"),
        ("JOGGERS + WINTER BOOTS", "gp04_lavender_joggers", "gs05_lavender", "wb03_blue_snowflake"),
        ("LOUNGE PANTS + SLIPPERS", "gp06_pink_drawstring", "gs02_pink", "sl04_tan_bear"),
        ("SANDALS: SOCK LAYER OFF / BARE FOOT VISIBLE", "gp11_pink_daisy", None, "sd01_coral_daisy"),
    ]
    scale = 3
    label_width = 370
    tile = 64 * scale
    row_height = tile + 34
    width = label_width + tile * len(POSES) + 40
    height = 94 + row_height * len(loadouts)
    proof = Image.new("RGBA", (width, height), "#081522")
    draw = ImageDraw.Draw(proof)
    draw.text((24, 18), "MODULAR TODDLER BOTTOMS + FOOTWEAR — ACTUAL GAME LAYERS", fill="#F6FBFF", font=font(25, True))
    draw.text((24, 54), "All eight live walk/fall poses • nearest-neighbor pixels • 64x64 transparent runtime frame", fill="#9DDCE8", font=font(16))
    for row, (label_text, pants, socks, shoes) in enumerate(loadouts):
        y = 88 + row * row_height
        draw.rectangle((14, y, width - 14, y + row_height - 8), fill="#0D2233")
        draw.text((28, y + 54), label_text, fill="#FFD45C" if socks is None else "#DCEEF3", font=font(15, True))
        for column, pose in enumerate(POSES):
            frame = compose_loadout(pose, pants, socks, shoes)
            frame = frame.resize((tile, tile), Image.Resampling.NEAREST)
            x = label_width + column * tile
            proof.alpha_composite(frame, (x, y + 4))
    output = OUTPUT_ROOT / "modular_loadouts_all_8_poses.png"
    proof.convert("RGB").save(output, optimize=True)
    return output


def build_boot_dress_proof() -> Path:
    poses = POSES[:5]
    scale = 6
    crop_box = (8, 20, 56, 64)
    tile_w = (crop_box[2] - crop_box[0]) * scale
    tile_h = (crop_box[3] - crop_box[1]) * scale
    label_width = 290
    row_height = tile_h + 44
    width = label_width + tile_w * len(poses) + 34
    height = 94 + row_height * 2
    proof = Image.new("RGBA", (width, height), "#081522")
    draw = ImageDraw.Draw(proof)
    draw.text((24, 16), "RAIN-BOOT FOOT COVERAGE + DRESS OCCLUSION", fill="#F6FBFF", font=font(25, True))
    draw.text((24, 54), "Exact regenerated Godot layers • teal rain boots • pink flower bow dress", fill="#9DDCE8", font=font(16))
    rows = [
        ("BOOT FIT: FULL FOOT COVERED", False),
        ("DRESS ABOVE BOOT SHAFT", True),
    ]
    for row, (label_text, under_dress) in enumerate(rows):
        y = 88 + row * row_height
        draw.rectangle((14, y, width - 14, y + row_height - 8), fill="#0D2233")
        draw.text((28, y + 106), label_text, fill="#FFD45C", font=font(15, True))
        for column, pose in enumerate(poses):
            frame = compose_boot_fit(pose, under_dress)
            frame = frame.crop(crop_box).resize((tile_w, tile_h), Image.Resampling.NEAREST)
            x = label_width + column * tile_w
            proof.alpha_composite(frame, (x, y + 4))
            draw.text((x + 8, y + tile_h + 8), pose.replace("_", " "), fill="#DCEEF3", font=font(12))
    output = OUTPUT_ROOT / "rain_boot_under_dress_proof.png"
    proof.convert("RGB").save(output, optimize=True)
    return output


def build_catalog_proof() -> Path:
    catalog = json.loads((ASSET_ROOT / "catalog.json").read_text(encoding="utf-8"))
    grouped: dict[str, list[dict]] = {}
    for item in catalog["items"]:
        grouped.setdefault(item["category"], []).append(item)
    category_order = ["pants", "socks", "sneakers", "rain_boots", "winter_boots", "slippers", "sandals"]
    cell_w, cell_h, columns = 184, 118, 7
    header_h = 54
    top = 86
    section_heights = {
        category: header_h + ((len(grouped[category]) + columns - 1) // columns) * cell_h + 18
        for category in category_order
    }
    width = 28 + columns * cell_w + 28
    height = top + sum(section_heights.values()) + 24
    proof = Image.new("RGBA", (width, height), "#081522")
    draw = ImageDraw.Draw(proof)
    draw.text((24, 16), "ALL 131 INSTALLED MODULAR ITEMS", fill="#F6FBFF", font=font(27, True))
    draw.text((24, 53), "Idle-pose PNGs from the Godot catalog — not the reference boards", fill="#9DDCE8", font=font(16))
    y = top
    for category in category_order:
        items = grouped[category]
        allowed = "GIRL ONLY" if category in {"pants", "socks", "sandals"} else "GIRL + BOY"
        extra = " • SOCKS OFF • OPEN FOOT" if category == "sandals" else ""
        draw.rectangle((14, y, width - 14, y + section_heights[category] - 8), fill="#0D2233")
        draw.text((28, y + 12), f"{category.replace('_', ' ').upper()} — {len(items)} — {allowed}{extra}", fill="#FFD45C", font=font(18, True))
        for index, item in enumerate(items):
            col = index % columns
            row = index // columns
            x = 28 + col * cell_w
            cy = y + header_h + row * cell_h
            image = layer(ASSET_ROOT / item["id"] / "front" / "01_walk_center.png")
            if category == "pants":
                crop = image.crop((10, 34, 56, 64)).resize((138, 90), Image.Resampling.NEAREST)
            else:
                crop = image.crop((5, 42, 58, 64)).resize((159, 66), Image.Resampling.NEAREST)
            proof.alpha_composite(crop, (x + 10, cy + 2))
            draw.text((x + 5, cy + 91), item["id"], fill="#DDEBF0", font=font(11))
        y += section_heights[category]
    output = OUTPUT_ROOT / "all_131_modular_items.png"
    proof.convert("RGB").save(output, optimize=True)
    return output


def main() -> None:
    pose_proof = build_pose_proof()
    boot_dress_proof = build_boot_dress_proof()
    catalog_proof = build_catalog_proof()
    print(json.dumps({
        "pose_proof": str(pose_proof),
        "boot_dress_proof": str(boot_dress_proof),
        "catalog_proof": str(catalog_proof),
    }, indent=2))


if __name__ == "__main__":
    main()
