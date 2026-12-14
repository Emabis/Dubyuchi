#!/usr/bin/env python3
"""Validate and render the rounded toddler diaper layers installed in the game."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


PROJECT = Path(__file__).resolve().parents[1]
BODY_ROOT = PROJECT / "assets" / "animations" / "toddler_walk_fall"
DIAPER_ROOT = PROJECT / "assets" / "clothing" / "diaper"
PREVIEW_ROOT = PROJECT / "previews" / "toddler_diaper"
REPORT_PATH = DIAPER_ROOT / "rounded_install_validation.json"
PREVIEW_PATH = PREVIEW_ROOT / "toddler_diaper_installed_01_07_front_back.png"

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

EXPECTED_BODY_HASHES = {
    "00_walk_left": "c7eb40b143cd09dd37f1b8970323201b1cd8651eedd839fe704b98232fd815e5",
    "01_walk_center": "d60c05089985b64b54bb4a78bfbeadff5ec65594e982920617e7eb1e26bf870d",
    "02_walk_right": "23901356f5a41755300635dfd54ec538fdb3a31f63c226f73700d3d80c56a990",
    "03_overstep": "9e4e9d30cec792c06df3ecf9e0fc7c7a7fd4a20fa6220008107886a3e5556064",
    "04_stumble": "a9c1413805ad389115d7d57639a78c8614cdb70af2fcc7773d546bb0e7e3a003",
    "05_kneel": "ef70ed902d2845d4e17f82b6df4b41a4997693df6b307ce37d4401a95473a5bd",
    "06_catch": "291cd881e8ec7e0af4f8e38701643bc57d7f3c60ab851e7e59567508c6cf49a6",
    "07_fallen": "484344b35650d5c05548f383f49431965655a6a7e9e8772338df47fbc02c3b3f",
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size: int) -> ImageFont.ImageFont:
    path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    return ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default()


def tint_body(body: Image.Image) -> Image.Image:
    body = body.convert("RGBA")
    tint = Image.new("RGBA", body.size, (169, 104, 66, 255))
    colored = ImageChops.multiply(body, tint)
    colored.putalpha(body.getchannel("A"))
    return colored


def main() -> None:
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    scene = (PROJECT / "scenes" / "toddler_diaper_layer.tscn").read_text(encoding="utf-8")
    character_scene = (PROJECT / "scenes" / "player_character.tscn").read_text(encoding="utf-8")
    character_script = (PROJECT / "scripts" / "player_character.gd").read_text(encoding="utf-8")

    report: dict[str, object] = {
        "status": "passed",
        "installed_views": ["front", "back"],
        "poses": {},
        "body_files_unchanged": {},
        "scene_references_resolve": True,
        "diaper_base_behind_garment_slots": (
            character_scene.index('name="DiaperBase"')
            < character_scene.index('name="SocksLayer"')
            < character_scene.index('name="BottomsLayer"')
            < character_scene.index('name="ShirtLayer"')
            < character_scene.index('name="ShirtHemLayer"')
            < character_scene.index('name="OverallTopLayer"')
            < character_scene.index('name="FootwearLayer"')
            < character_scene.index('name="OnePieceLayer"')
            < character_scene.index('name="OuterwearLayer"')
        ),
        "diaper_suppression_present": "_equipped_clothing_covers_diaper"
        in (PROJECT / "scripts" / "clothing_equipment.gd").read_text(encoding="utf-8"),
        "animation_sync_present": "_sync_diaper_animation" in character_script,
    }

    for pose in POSES:
        body_path = BODY_ROOT / f"{pose}.png"
        unchanged = sha256(body_path) == EXPECTED_BODY_HASHES[pose]
        report["body_files_unchanged"][pose] = unchanged
        if not unchanged:
            report["status"] = "failed"

        report["poses"][pose] = {}
        for view in ("front", "back"):
            layer_path = DIAPER_ROOT / view / f"{pose}.png"
            reference = f'res://assets/clothing/diaper/{view}/{pose}.png'
            if not layer_path.exists() or reference not in scene:
                report["scene_references_resolve"] = False
                report["status"] = "failed"
                continue

            layer = Image.open(layer_path).convert("RGBA")
            alpha = layer.getchannel("A")
            bbox = alpha.getbbox()
            opaque_pixels = sum(1 for value in alpha.getdata() if value)
            valid = layer.size == (64, 64) and bbox is not None and opaque_pixels > 0
            if not valid:
                report["status"] = "failed"
            report["poses"][pose][view] = {
                "path": str(layer_path.relative_to(PROJECT)),
                "size": list(layer.size),
                "alpha_bbox": list(bbox) if bbox else None,
                "visible_pixels": opaque_pixels,
                "sha256": sha256(layer_path),
                "valid": valid,
            }

    if (
        not report["diaper_base_behind_garment_slots"]
        or not report["diaper_suppression_present"]
        or not report["animation_sync_present"]
    ):
        report["status"] = "failed"

    scale = 7
    cell_w = 64 * scale
    cell_h = 64 * scale + 42
    sheet = Image.new("RGB", (cell_w * 4, cell_h * 4 + 46), (8, 18, 32))
    draw = ImageDraw.Draw(sheet)
    label_font = font(19)
    footer_font = font(22)

    for view_index, view in enumerate(("front", "back")):
        for index, pose in enumerate(POSES):
            row = view_index * 2 + index // 4
            col = index % 4
            x = col * cell_w
            y = row * cell_h
            composite = tint_body(Image.open(BODY_ROOT / f"{pose}.png"))
            composite.alpha_composite(Image.open(DIAPER_ROOT / view / f"{pose}.png").convert("RGBA"))
            zoom = composite.resize((64 * scale, 64 * scale), Image.Resampling.NEAREST)
            sheet.paste(zoom.convert("RGB"), (x, y + 36))
            draw.text((x + 10, y + 8), f"{view.upper()}  {pose}", fill=(190, 241, 250), font=label_font)

    draw.rectangle((0, 0, sheet.width - 1, sheet.height - 1), outline=(42, 201, 221), width=3)
    draw.text(
        (18, sheet.height - 37),
        "RENDERED FROM THE DIAPER LAYERS INSTALLED IN THE GODOT PROJECT",
        fill=(255, 218, 112),
        font=footer_font,
    )
    sheet.save(PREVIEW_PATH)
    report["preview"] = str(PREVIEW_PATH.relative_to(PROJECT))
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    if report["status"] != "passed":
        raise SystemExit(1)


if __name__ == "__main__":
    main()
