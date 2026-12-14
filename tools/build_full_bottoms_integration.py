#!/usr/bin/env python3
"""Build the complete reference-mapped toddler bottoms set and centered socks.

This is the authoritative bottoms integration pass.  It preserves the live
64x64 pose alignment while treating pants, jeans, shorts, skirts, and overalls
as different constructions.  Overalls and the suspender skirt export a lower
BottomsLayer plus a separate upper straps/bib layer for rendering above shirts.
"""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from build_modular_bottoms_footwear import (
    BLACK,
    BOOT_FEET,
    OUT_ROOT,
    PANTS,
    PANTS_POLYGONS,
    POSES,
    ROOT,
    SOCKS,
    color,
    clipped_draw,
    paint_mask,
    sprite_frames_text,
)


BODY_ROOT = ROOT / "assets" / "animations" / "toddler_walk_fall"
REFERENCE_PANTS = "1eac48a8-201f-405c-ae6a-fc8b59fb70fa.png"
REFERENCE_SIMPLE_OVERALLS = "file_00000000cf68822fa205425b57572cbc (1).png"
REFERENCE_ZIP = "drive-download-20260816T080929Z-1-001.zip"
REFERENCE_MEMBERS = {
    "work_overalls": "file_00000000a460820c83570bcb42995cc1.png",
    "jeans": "file_0000000028d0820d8a54a2068594aad5.png",
    "shorts": "file_000000008d0c820d99e34e486917d774.png",
    "skirts": "file_000000007b00820d80424ac94b56c6bb.png",
}

POSE_SPECS = {
    "00_walk_left": {"center": 34, "neck": 23},
    "01_walk_center": {"center": 32, "neck": 23},
    "02_walk_right": {"center": 32, "neck": 24},
    "03_overstep": {"center": 29, "neck": 25},
    "04_stumble": {"center": 30, "neck": 28},
    "05_kneel": {"center": 28, "neck": 37},
    "06_catch": {"center": 25, "neck": 41},
    "07_fallen": {"center": 31, "neck": 45},
}


def cell(index: int) -> dict[str, int]:
    return {"row": (index - 1) // 4 + 1, "column": (index - 1) % 4 + 1}


def bottom(
    item_id: str,
    label: str,
    category: str,
    base: str,
    shadow: str,
    accent: str,
    construction: str,
    features: list[str],
    reference: str,
    index: int,
    *,
    member: str = "",
    silhouette: str = "pants",
    garment_type: str = "pants",
    upper: str = "",
    storage_slots: int = 2,
    storage_weight: float = 0.24,
) -> dict:
    return {
        "id": item_id,
        "label": label,
        "category": category,
        "base": base,
        "shadow": shadow,
        "accent": accent,
        "construction": construction,
        "reference_features": features,
        "source_reference": reference,
        "source_member": member,
        "reference_cell": cell(index),
        "silhouette": silhouette,
        "garment_type": garment_type,
        "upper_kind": upper,
        "storage_slots": storage_slots,
        "storage_weight": storage_weight,
    }


def legacy_pants() -> list[dict]:
    result: list[dict] = []
    feature_map = {
        "drawstring": ["elastic waistband", "drawstring", "ankle cuffs", "side pockets"],
        "cargo": ["waistband", "cargo pockets", "knee seams", "ankle cuffs"],
        "pockets": ["button waistband", "front pockets", "center fly", "cuffs"],
        "denim": ["button waistband", "front pockets", "fly seam", "rolled cuffs"],
        "pinstripe": ["waistband", "pinstripes", "front seam", "cuffs"],
        "button": ["button waistband", "front pockets", "center seam", "cuffs"],
        "daisy": ["elastic waistband", "daisy pattern", "center seam", "cuffs"],
        "ribbed": ["ribbed waistband", "side pockets", "center seam", "ribbed cuffs"],
    }
    for index, row in enumerate(PANTS, start=1):
        item_id, label, base, shadow, accent, detail, garment_type = row
        cargo = garment_type == "cargo_pants"
        result.append(bottom(
            item_id, label, "pants", base, shadow, accent, detail,
            feature_map.get(detail, ["waistband", "pockets", "cuffs"]),
            REFERENCE_PANTS, index,
            garment_type=garment_type,
            storage_slots=4 if cargo else 2,
            storage_weight=0.40 if cargo else 0.24,
        ))
    return result


JEANS = [
    ("gj01_classic_blue_cuff", "Classic Blue Rolled Jeans", "#315C91", "#19365F", "#D6E4F3", "classic", ["belt loops", "button", "front pockets", "fly seam", "rolled cuffs"]),
    ("gj02_dark_indigo_cuff", "Dark Indigo Rolled Jeans", "#253F72", "#13264B", "#AFC8E8", "classic", ["belt loops", "button", "coin pocket", "fly seam", "rolled cuffs"]),
    ("gj03_light_wash_cuff", "Light Wash Rolled Jeans", "#8FB4D8", "#567CA5", "#E4EDF5", "classic", ["belt loops", "button", "curved pockets", "fly seam", "rolled cuffs"]),
    ("gj04_faded_blue", "Faded Blue Jeans", "#6E94BF", "#3D648F", "#BBD3E8", "fade", ["belt loops", "button", "faded thigh panels", "pocket stitching", "rolled cuffs"]),
    ("gj05_acid_wash", "Acid Wash Jeans", "#9CB7D1", "#597A9B", "#E1EBF2", "acid", ["belt loops", "button", "acid wash patches", "fly seam", "rolled cuffs"]),
    ("gj06_ripped_knee", "Ripped Knee Jeans", "#3E6596", "#203F69", "#F0D1B8", "ripped", ["belt loops", "front pockets", "knee rips", "fly seam", "rolled cuffs"]),
    ("gj07_heart_patch", "Heart Patch Jeans", "#294A78", "#152E51", "#F173A4", "patch", ["belt loops", "heart patch", "square patch", "mending stitches", "rolled cuffs"]),
    ("gj08_black_denim", "Black Denim Jeans", "#33343A", "#17181D", "#777A82", "classic", ["belt loops", "button", "black pocket stitching", "fly seam", "dark cuffs"]),
    ("gj09_charcoal_denim", "Charcoal Denim Jeans", "#45474E", "#26282D", "#858892", "fade", ["belt loops", "button", "charcoal wash", "rear pockets", "dark cuffs"]),
    ("gj10_indigo_hearts", "Indigo Heart Jeans", "#315486", "#192F55", "#B9D2EA", "hearts", ["belt loops", "heart pattern", "pocket stitching", "fly seam", "rolled cuffs"]),
    ("gj11_two_tone_panel", "Two-Tone Panel Jeans", "#406C9E", "#244A76", "#9AB9D6", "panel", ["belt loops", "contrast leg panels", "front pockets", "fly seam", "rolled cuffs"]),
    ("gj12_distressed_blue", "Distressed Blue Jeans", "#426A9B", "#24476F", "#E9CDB7", "ripped", ["belt loops", "small distressed rips", "front pockets", "fly seam", "rolled cuffs"]),
]

SHORTS = [
    ("gsh01_frayed_denim", "Frayed Denim Shorts", "#75A2CC", "#3D6E9F", "#FFFFFF", "frayed", ["button waistband", "front pockets", "fly seam", "frayed hem"]),
    ("gsh02_blue_sport", "Blue Sport Shorts", "#3266A8", "#173D73", "#FFFFFF", "sport", ["elastic waistband", "bow drawstring", "contrast side piping", "curved hem"]),
    ("gsh03_khaki_cargo", "Khaki Cargo Shorts", "#B99B62", "#826B3F", "#70461F", "cargo", ["belt loops", "button", "hip pockets", "cargo pockets", "stitched hem"]),
    ("gsh04_pink_drawstring", "Pink Drawstring Shorts", "#E58AAE", "#B94F7B", "#9F2E5D", "drawstring", ["elastic waistband", "bow drawstring", "curved pockets", "stitched hem"]),
    ("gsh05_red_athletic", "Red Athletic Shorts", "#DC3C3C", "#982128", "#FFFFFF", "sport", ["elastic waistband", "white drawstring", "side piping", "contrast hem"]),
    ("gsh06_yellow_daisy", "Yellow Daisy Shorts", "#E9B831", "#B27B12", "#FFFFFF", "daisies", ["gathered waistband", "bow drawstring", "daisy pattern", "soft hem"]),
    ("gsh07_teal_drawstring", "Teal Drawstring Shorts", "#22A6A8", "#0B7477", "#075B60", "drawstring", ["elastic waistband", "bow drawstring", "curved pockets", "folded hem"]),
    ("gsh08_navy_stripe", "Navy Stripe Board Shorts", "#315B8F", "#17365E", "#FFFFFF", "stripes", ["drawstring waistband", "horizontal stripes", "side seam", "board-short hem"]),
    ("gsh09_mint_watermelon", "Mint Watermelon Shorts", "#8FD8B6", "#53A080", "#EE7182", "watermelon", ["gathered waistband", "pink bow", "watermelon pattern", "soft hem"]),
    ("gsh10_lavender_athletic", "Lavender Athletic Shorts", "#9B79C8", "#634798", "#FFFFFF", "sport", ["elastic waistband", "white drawstring", "side piping", "contrast hem"]),
    ("gsh11_coral_hearts", "Coral Heart Shorts", "#E7736D", "#AE4747", "#FFFFFF", "hearts", ["elastic waistband", "white drawstring", "heart pattern", "stitched hem"]),
    ("gsh12_olive_chino", "Olive Chino Shorts", "#70764D", "#464B30", "#8B5A2B", "chino", ["button waistband", "front pockets", "fly seam", "folded hem"]),
]

SKIRTS = [
    ("gsk01_green_pleated", "Green Pleated Skirt", "#245338", "#123222", "#D3A93A", "pleated", ["button waistband", "box pleats", "gold hem trim"]),
    ("gsk02_purple_tiered_bow", "Purple Tiered Bow Skirt", "#7F4A9D", "#4F286B", "#C08BE0", "tiered_bow", ["waist bow", "center knot", "three ruffle tiers", "ruffled hem"]),
    ("gsk03_red_plaid_chain", "Red Plaid Chain Skirt", "#A92E35", "#5E1820", "#D3A743", "plaid", ["black belt", "gold buckle", "plaid lines", "decorative chain", "pleated hem"]),
    ("gsk04_navy_star_wrap", "Navy Star Wrap Skirt", "#213A68", "#111F42", "#D7A73F", "star_wrap", ["striped side bow", "asymmetric wrap", "gold trim", "star pattern"]),
    ("gsk05_pink_flower_pocket", "Pink Flower Pocket Skirt", "#D98CA0", "#A45772", "#FFF0D4", "flower_pocket", ["button waistband", "curved pocket", "flower embroidery", "lace hem"]),
    ("gsk06_brown_suspender_plaid", "Brown Suspender Plaid Skirt", "#6F4A32", "#3E291F", "#D9B85D", "suspender", ["adjustable straps", "gold buckles", "plaid skirt", "heart strap buttons", "pleated hem"]),
    ("gsk07_green_wrap", "Green Wrap Skirt", "#24523B", "#133126", "#D5A940", "wrap", ["waist tie", "asymmetric wrap panel", "gold blanket stitching", "cream underskirt"]),
    ("gsk08_purple_belt", "Purple Belt Skirt", "#663987", "#3E235B", "#D2A843", "belt", ["gold belt", "gem buckle", "front pleats", "embroidered emblem"]),
    ("gsk09_navy_moon_tiered", "Navy Moon Tiered Skirt", "#243B6B", "#121F44", "#D3A640", "moon_tiered", ["moon buckle", "waist sash", "two ruffle tiers", "star pattern"]),
    ("gsk10_red_strawberry_tiered", "Red Strawberry Tiered Skirt", "#B9343B", "#761C26", "#FFF3DC", "strawberry", ["large side bow", "strawberry applique", "two ruffle tiers", "white dotted trim"]),
    ("gsk11_blue_school_pleated", "Blue School Pleated Skirt", "#275178", "#15344F", "#E6E9E8", "school", ["button waistband", "box pleats", "crest patch", "double stripe hem"]),
    ("gsk12_brown_cargo_wrap", "Brown Cargo Wrap Skirt", "#6A503C", "#3F3027", "#B99B6C", "cargo_wrap", ["green waist tie", "cargo pocket", "wrap panel", "embroidered hem", "cream underskirt"]),
]

SIMPLE_OVERALLS = [
    ("gov01_blue_classic", "Blue Classic Short Overalls", "#315D91", "#19375F", "#D1A23A", "classic", ["adjustable straps", "gold buckles", "bib pocket", "side buttons", "rolled hems"]),
    ("gov02_lightblue_polka", "Light Blue Polka Overalls", "#78A5CE", "#466F9B", "#FFFFFF", "polka", ["adjustable straps", "gold buckles", "bib pocket", "white polka dots", "rolled hems"]),
    ("gov03_pink_heart", "Pink Heart Overalls", "#D88BA0", "#A65370", "#E26E8D", "heart", ["pink straps", "gold buckles", "heart bib pocket", "side buttons", "stitched hems"]),
    ("gov04_lavender_daisy", "Lavender Daisy Overalls", "#9A78C3", "#62468E", "#FFFFFF", "daisy", ["lavender straps", "gold buckles", "daisy bib pocket", "side pockets", "rolled hems"]),
    ("gov05_brown_corduroy", "Brown Corduroy Overalls", "#78502F", "#472E1E", "#C99A42", "corduroy", ["corduroy straps", "gold buckles", "bib pocket", "vertical ribs", "stitched hems"]),
    ("gov06_olive_utility", "Olive Utility Overalls", "#647044", "#3D482D", "#D0A746", "utility", ["olive straps", "gold buckles", "bib pocket", "deep side pockets", "stitched hems"]),
    ("gov07_mustard_daisy", "Mustard Daisy Overalls", "#D99A33", "#9A6320", "#FFFFFF", "daisies", ["mustard straps", "gold buckles", "bib pocket", "daisy pattern", "rolled hems"]),
    ("gov08_cream_strawberry", "Cream Strawberry Overalls", "#E9D7B1", "#B99A68", "#E65C62", "strawberry", ["cream straps", "gold buckles", "strawberry bib patch", "side pockets", "rolled hems"]),
    ("gov09_blue_hearts", "Blue Heart Overalls", "#5E86B0", "#385D86", "#E98AA3", "hearts", ["blue straps", "gold buckles", "bib pocket", "heart pattern", "rolled hems"]),
    ("gov10_rose_corduroy", "Rose Corduroy Overalls", "#A86567", "#704043", "#D8A948", "corduroy", ["rose straps", "gold buckles", "bib pocket", "vertical ribs", "stitched hems"]),
    ("gov11_teal_rainbow", "Teal Rainbow Overalls", "#4E7E7E", "#2D5556", "#E9A93E", "rainbow", ["teal straps", "gold buckles", "rainbow bib patch", "side pockets", "rolled hems"]),
    ("gov12_navy_stars", "Navy Star Overalls", "#293F67", "#152542", "#FFFFFF", "stars", ["navy straps", "gold buckles", "bib pocket", "star pattern", "rolled hems"]),
]

WORK_OVERALLS = [
    ("gwo01_navy_kneepad", "Navy Utility Overalls", "#203B61", "#102640", "#C99B3B", "utility", ["reinforced straps", "brass buckles", "multi-pocket bib", "tool loop", "knee pads", "rolled cuffs"]),
    ("gwo02_brown_cargo", "Brown Cargo Overalls", "#75502F", "#432E1D", "#C69B45", "cargo", ["reinforced straps", "brass buckles", "flap bib pocket", "cargo pockets", "knee pads", "rolled cuffs"]),
    ("gwo03_blue_multi_pocket", "Blue Multi-Pocket Overalls", "#2C527E", "#173554", "#CEA142", "utility", ["reinforced straps", "brass buckles", "multi-pocket bib", "cargo pockets", "dark knee pads", "rolled cuffs"]),
    ("gwo04_mustard_tool", "Mustard Tool Overalls", "#B77B22", "#744915", "#E5B747", "tool", ["reinforced straps", "brass buckles", "flap bib pocket", "cargo pockets", "tool loops", "knee pads"]),
    ("gwo05_blue_tan_knee", "Blue Tan-Knee Overalls", "#365A80", "#1C3A59", "#B28B59", "utility", ["reinforced straps", "brass buckles", "zip bib pocket", "cargo pockets", "tan knee pads", "rolled cuffs"]),
    ("gwo06_indigo_black_knee", "Indigo Black-Knee Overalls", "#243E62", "#12263F", "#555B64", "cargo", ["reinforced straps", "brass buckles", "flap bib pocket", "cargo pockets", "black knee pads", "heavy cuffs"]),
    ("gwo07_brown_tool_bib", "Brown Tool-Bib Overalls", "#65462D", "#3C2B20", "#BD9144", "tool", ["reinforced straps", "brass buckles", "tool-slot bib", "cargo pockets", "brown knee pads", "heavy cuffs"]),
    ("gwo08_washed_blue_cargo", "Washed Blue Cargo Overalls", "#3E6387", "#24445F", "#9A9B8A", "cargo", ["reinforced straps", "brass buckles", "bib pocket", "cargo pockets", "gray knee pads", "distressed cuffs"]),
    ("gwo09_tan_hammer", "Tan Hammer-Loop Overalls", "#96703F", "#5B432A", "#C6923D", "tool", ["reinforced straps", "brass buckles", "multi-pocket bib", "hammer loop", "knee pads", "heavy cuffs"]),
    ("gwo10_blue_green_knee", "Blue Green-Knee Overalls", "#2F5279", "#193651", "#667054", "cargo", ["reinforced straps", "brass buckles", "bib pocket", "cargo pockets", "green knee pads", "rolled cuffs"]),
    ("gwo11_black_utility", "Black Utility Overalls", "#34363A", "#17191D", "#666A70", "utility", ["black straps", "brass buckles", "flap bib pocket", "cargo pockets", "gray knee pads", "heavy cuffs"]),
    ("gwo12_navy_tool_slots", "Navy Tool-Slot Overalls", "#20395D", "#10233D", "#C9A248", "tool", ["reinforced straps", "brass buckles", "tool-slot bib", "cargo pockets", "dark knee pads", "hammer loop"]),
]


def new_styles() -> list[dict]:
    result = legacy_pants()
    for index, row in enumerate(JEANS, start=1):
        item_id, label, base, shadow, accent, construction, features = row
        result.append(bottom(item_id, label, "jeans", base, shadow, accent, construction, features,
                             REFERENCE_ZIP, index, member=REFERENCE_MEMBERS["jeans"], garment_type="jeans"))
    for index, row in enumerate(SHORTS, start=1):
        item_id, label, base, shadow, accent, construction, features = row
        slots = 2 if construction in {"cargo", "chino"} else 1
        result.append(bottom(item_id, label, "shorts", base, shadow, accent, construction, features,
                             REFERENCE_ZIP, index, member=REFERENCE_MEMBERS["shorts"], silhouette="shorts",
                             garment_type="shorts", storage_slots=slots, storage_weight=0.16 if slots == 2 else 0.12))
    for index, row in enumerate(SKIRTS, start=1):
        item_id, label, base, shadow, accent, construction, features = row
        upper = "suspender" if construction == "suspender" else ""
        slots = 2 if construction == "cargo_wrap" else 1
        result.append(bottom(item_id, label, "skirts", base, shadow, accent, construction, features,
                             REFERENCE_ZIP, index, member=REFERENCE_MEMBERS["skirts"], silhouette="skirt",
                             garment_type="pinafore_skirt" if upper else "skirt", upper=upper,
                             storage_slots=slots, storage_weight=0.18 if slots == 2 else 0.10))
    for index, row in enumerate(SIMPLE_OVERALLS, start=1):
        item_id, label, base, shadow, accent, construction, features = row
        result.append(bottom(item_id, label, "overalls", base, shadow, accent, construction, features,
                             REFERENCE_SIMPLE_OVERALLS, index, silhouette="shorts", garment_type="overalls",
                             upper="overall", storage_slots=4, storage_weight=0.40))
    for index, row in enumerate(WORK_OVERALLS, start=1):
        item_id, label, base, shadow, accent, construction, features = row
        result.append(bottom(item_id, label, "overalls", base, shadow, accent, construction, features,
                             REFERENCE_ZIP, index, member=REFERENCE_MEMBERS["work_overalls"],
                             garment_type="overalls", upper="work_overall", storage_slots=6,
                             storage_weight=0.60))
    return result


def mask_from_polygons(polygons: list[list[tuple[int, int]]]) -> Image.Image:
    mask = Image.new("L", (64, 64), 0)
    draw = ImageDraw.Draw(mask)
    for polygon in polygons:
        draw.polygon(polygon, fill=255)
    return mask


def pants_mask(pose_index: int) -> Image.Image:
    return mask_from_polygons(PANTS_POLYGONS[pose_index])


def shorts_mask(pose_index: int) -> Image.Image:
    source = pants_mask(pose_index)
    bbox = source.getbbox()
    if bbox is None:
        return source
    height = bbox[3] - bbox[1]
    bottom_y = min(bbox[3] - 2, bbox[1] + max(7, round(height * 0.54)))
    pixels = source.load()
    for y in range(bottom_y + 1, 64):
        for x in range(64):
            pixels[x, y] = 0
    return source


def skirt_mask(pose_index: int) -> Image.Image:
    source = pants_mask(pose_index)
    bbox = source.getbbox()
    if bbox is None:
        return source
    x0, y0, x1, y1 = bbox
    height = y1 - y0
    bottom_y = min(y1 - 1, y0 + max(9, round(height * 0.66)))
    center = POSE_SPECS[POSES[pose_index]]["center"]
    half_top = max(8, min(12, (x1 - x0) // 2 - 2))
    half_bottom = min(16, half_top + 3)
    mask = Image.new("L", (64, 64), 0)
    draw = ImageDraw.Draw(mask)
    draw.polygon([
        (center - half_top, y0),
        (center + half_top, y0),
        (center + half_bottom, bottom_y - 1),
        (center + half_bottom - 2, bottom_y),
        (center - half_bottom + 2, bottom_y),
        (center - half_bottom, bottom_y - 1),
    ], fill=255)
    return mask


def connected_components(mask: Image.Image) -> list[list[tuple[int, int]]]:
    remaining = {(x, y) for y in range(64) for x in range(64) if mask.getpixel((x, y))}
    result: list[list[tuple[int, int]]] = []
    while remaining:
        queue = deque([remaining.pop()])
        points: list[tuple[int, int]] = []
        while queue:
            x, y = queue.popleft()
            points.append((x, y))
            for neighbor in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    queue.append(neighbor)
        result.append(points)
    return sorted(result, key=len, reverse=True)


def draw_heart(draw: ImageDraw.ImageDraw, x: int, y: int, accent: str) -> None:
    draw.point([(x - 1, y), (x + 1, y), (x - 2, y + 1), (x, y + 1), (x + 2, y + 1),
                (x - 1, y + 2), (x, y + 2), (x + 1, y + 2), (x, y + 3)], fill=color(accent))


def draw_flower(draw: ImageDraw.ImageDraw, x: int, y: int, accent: str) -> None:
    draw.point([(x, y - 2), (x - 2, y), (x + 2, y), (x, y + 2),
                (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1)], fill=color(accent))
    draw.point((x, y), fill=color("#F0B92F"))


def draw_bow(draw: ImageDraw.ImageDraw, x: int, y: int, accent: str, shade: str) -> None:
    draw.polygon([(x - 1, y), (x - 4, y - 2), (x - 4, y + 2), (x - 1, y + 1)], fill=color(accent))
    draw.polygon([(x + 1, y), (x + 4, y - 2), (x + 4, y + 2), (x + 1, y + 1)], fill=color(accent))
    draw.rectangle((x - 1, y - 1, x + 1, y + 1), fill=color(shade))
    draw.line((x - 1, y + 2, x - 2, y + 4), fill=color(accent))
    draw.line((x + 1, y + 2, x + 2, y + 4), fill=color(accent))


def draw_pattern(draw: ImageDraw.ImageDraw, mask: Image.Image, style: dict, bbox: tuple[int, int, int, int]) -> None:
    construction = style["construction"]
    x0, y0, x1, y1 = bbox
    accent = style["accent"]
    pattern_tokens = {"polka", "hearts", "daisies", "stars", "acid", "watermelon"}
    if construction not in pattern_tokens:
        return
    for row, y in enumerate(range(y0 + 5, y1 - 2, 4)):
        for x in range(x0 + 4 + (row % 2) * 2, x1 - 2, 5):
            if not mask.getpixel((x, y)):
                continue
            if construction == "hearts":
                draw_heart(draw, x, y, accent)
            elif construction == "daisies":
                draw_flower(draw, x, y, accent)
            elif construction == "stars":
                draw.line((x - 1, y, x + 1, y), fill=color(accent))
                draw.line((x, y - 1, x, y + 1), fill=color(accent))
            elif construction == "watermelon":
                draw.arc((x - 2, y - 1, x + 2, y + 2), 0, 180, fill=color(accent))
                draw.point((x, y + 1), fill=color("#365B37"))
            else:
                draw.point((x, y), fill=color(accent))


def render_bottom(style: dict, pose_index: int, back: bool) -> Image.Image:
    silhouette = style["silhouette"]
    mask = pants_mask(pose_index) if silhouette == "pants" else shorts_mask(pose_index) if silhouette == "shorts" else skirt_mask(pose_index)
    image = paint_mask(mask, style["base"], style["shadow"])
    bbox = mask.getbbox()
    if bbox is None:
        return image
    x0, y0, x1, y1 = bbox
    center = POSE_SPECS[POSES[pose_index]]["center"]
    detail = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(detail)
    base, shadow, accent = style["base"], style["shadow"], style["accent"]
    construction = style["construction"]

    # Every bottom retains a readable waistband and center construction seam.
    draw.line((x0 + 3, y0 + 2, x1 - 3, y0 + 2), fill=color(shadow))
    if silhouette != "skirt":
        draw.line((center, y0 + 3, center, min(y1 - 2, y0 + 10)), fill=color(shadow))
    if back:
        if silhouette == "skirt":
            draw.line((center, y0 + 3, center, y1 - 3), fill=color(shadow))
        else:
            draw.rectangle((center - 9, y0 + 5, center - 4, min(y1 - 3, y0 + 9)), outline=color(shadow))
            draw.rectangle((center + 4, y0 + 5, center + 9, min(y1 - 3, y0 + 9)), outline=color(shadow))
    else:
        if construction in {"drawstring", "sport", "daisies", "watermelon", "hearts"}:
            draw_bow(draw, center, y0 + 4, accent, shadow)
        elif construction not in {"tiered_bow", "star_wrap", "wrap", "belt", "moon_tiered", "strawberry", "suspender"}:
            draw.point((center, y0 + 3), fill=color(accent))

        if construction in {"cargo", "cargo_wrap", "utility", "tool", "chino"}:
            pocket_y = min(y1 - 5, y0 + 8)
            draw.rectangle((center - 12, pocket_y - 2, center - 6, pocket_y + 3), outline=color(accent))
            draw.rectangle((center + 6, pocket_y - 2, center + 12, pocket_y + 3), outline=color(accent))
        elif silhouette != "skirt":
            draw.arc((center - 12, y0 + 3, center - 3, y0 + 10), 0, 90, fill=color(shadow))
            draw.arc((center + 3, y0 + 3, center + 12, y0 + 10), 90, 180, fill=color(shadow))

    if style["category"] == "jeans":
        draw.line((x0 + 3, y0 + 1, x1 - 3, y0 + 1), fill=color(accent))
        if construction in {"ripped", "patch"}:
            yy = min(y1 - 5, y0 + 13)
            draw.line((center - 10, yy, center - 5, yy), fill=color(accent))
            draw.line((center + 5, yy + 2, center + 10, yy + 2), fill=color(accent))
        if construction == "panel":
            draw.polygon([(center, y0 + 4), (center + 5, y0 + 4), (center + 7, y1 - 3), (center, y1 - 3)], fill=color(accent))
        if not back and construction == "patch":
            draw_heart(draw, center - 7, min(y1 - 7, y0 + 12), accent)
        draw.line((x0 + 3, y1 - 4, x1 - 3, y1 - 4), fill=color(accent))

    if silhouette == "shorts":
        draw.line((x0 + 3, y1 - 3, center - 2, y1 - 3), fill=color(accent))
        draw.line((center + 2, y1 - 3, x1 - 3, y1 - 3), fill=color(accent))
        if construction == "frayed":
            for x in range(x0 + 4, x1 - 2, 3):
                draw.point((x, y1 - 2), fill=color(accent))
        if construction == "stripes":
            for yy in range(y0 + 5, y1 - 2, 4):
                draw.line((x0 + 3, yy, x1 - 3, yy), fill=color(accent))

    if silhouette == "skirt":
        if construction in {"pleated", "plaid", "school", "suspender"}:
            for x in range(center - 10, center + 11, 5):
                draw.line((x, y0 + 4, x + (1 if x < center else -1), y1 - 3), fill=color(shadow))
        if construction in {"tiered_bow", "moon_tiered", "strawberry"}:
            for fraction in (0.48, 0.72):
                yy = y0 + round((y1 - y0) * fraction)
                draw.line((x0 + 3, yy, x1 - 3, yy), fill=color(accent))
        if construction in {"wrap", "star_wrap", "cargo_wrap"}:
            draw.line((center + 10, y0 + 3, center - 3, y1 - 3), fill=color(accent))
        if construction in {"plaid", "suspender"}:
            for yy in range(y0 + 6, y1 - 2, 5):
                draw.line((x0 + 3, yy, x1 - 3, yy), fill=color(accent))
        if not back and construction in {"tiered_bow", "star_wrap", "strawberry"}:
            draw_bow(draw, center + 7, y0 + 4, accent, shadow)
        if not back and construction == "flower_pocket":
            draw.rectangle((center - 11, y0 + 5, center - 5, y0 + 10), outline=color(accent))
            draw_flower(draw, center + 7, y0 + 10, accent)
        if not back and construction == "belt":
            draw.line((x0 + 3, y0 + 4, x1 - 3, y0 + 4), fill=color(accent), width=2)
            draw.rectangle((center - 2, y0 + 2, center + 2, y0 + 6), outline=color(accent))
        draw.line((x0 + 3, y1 - 3, x1 - 3, y1 - 3), fill=color(accent))

    if style["upper_kind"]:
        # Lower overall construction: side buttons/pockets and a reinforced waist.
        draw.point([(center - 11, y0 + 3), (center + 11, y0 + 3)], fill=color(accent))
        draw.arc((center - 13, y0 + 3, center - 4, y0 + 11), 0, 100, fill=color(shadow))
        draw.arc((center + 4, y0 + 3, center + 13, y0 + 11), 80, 180, fill=color(shadow))
        if style["upper_kind"] == "work_overall":
            knee_y = min(y1 - 5, y0 + 14)
            draw.rectangle((center - 11, knee_y - 2, center - 4, knee_y + 4), outline=color(accent))
            draw.rectangle((center + 4, knee_y - 2, center + 11, knee_y + 4), outline=color(accent))
        else:
            draw.line((x0 + 3, y1 - 3, x1 - 3, y1 - 3), fill=color(accent))

    draw_pattern(draw, mask, style, bbox)
    clipped_draw(image, detail, mask)
    return image


def upper_mask(style: dict, pose_index: int, back: bool) -> Image.Image:
    pose = POSES[pose_index]
    center = POSE_SPECS[pose]["center"]
    neck = POSE_SPECS[pose]["neck"]
    waist = pants_mask(pose_index).getbbox()[1]
    mask = Image.new("L", (64, 64), 0)
    draw = ImageDraw.Draw(mask)
    if back:
        # Rear straps cross and attach to a narrow rear waistband/yoke.
        draw.line((center - 6, neck + 2, center + 4, waist - 2), fill=255, width=4)
        draw.line((center + 6, neck + 2, center - 4, waist - 2), fill=255, width=4)
        draw.rounded_rectangle((center - 10, waist - 4, center + 10, waist + 1), radius=1, fill=255)
    else:
        bib_top = max(neck + 6, waist - 10)
        draw.line((center - 7, neck + 2, center - 6, bib_top + 1), fill=255, width=4)
        draw.line((center + 7, neck + 2, center + 6, bib_top + 1), fill=255, width=4)
        draw.polygon([
            (center - 8, bib_top), (center + 8, bib_top),
            (center + 10, waist + 1), (center - 10, waist + 1),
        ], fill=255)
    return mask


def render_upper(style: dict, pose_index: int, back: bool) -> Image.Image:
    mask = upper_mask(style, pose_index, back)
    image = paint_mask(mask, style["base"], style["shadow"])
    bbox = mask.getbbox()
    if bbox is None:
        return image
    x0, y0, x1, y1 = bbox
    center = POSE_SPECS[POSES[pose_index]]["center"]
    layer = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    accent, shadow = style["accent"], style["shadow"]
    if back:
        draw.point([(center - 6, y0 + 2), (center + 6, y0 + 2)], fill=color(accent))
        draw.line((center - 8, y1 - 3, center + 8, y1 - 3), fill=color(shadow))
    else:
        buckle_y = y0 + 3
        draw.rectangle((center - 9, buckle_y - 1, center - 5, buckle_y + 2), outline=color(accent))
        draw.rectangle((center + 5, buckle_y - 1, center + 9, buckle_y + 2), outline=color(accent))
        pocket_y = min(y1 - 4, y0 + 9)
        draw.rectangle((center - 5, pocket_y - 2, center + 5, pocket_y + 3), outline=color(accent))
        construction = style["construction"]
        if construction == "heart":
            draw_heart(draw, center, pocket_y - 1, accent)
        elif construction in {"daisy", "daisies"}:
            draw_flower(draw, center, pocket_y, accent)
        elif construction == "rainbow":
            draw.arc((center - 4, pocket_y - 3, center + 4, pocket_y + 3), 180, 360, fill=color(accent), width=2)
        elif construction == "stars":
            draw.line((center - 2, pocket_y, center + 2, pocket_y), fill=color(accent))
            draw.line((center, pocket_y - 2, center, pocket_y + 2), fill=color(accent))
        elif construction == "strawberry":
            draw_heart(draw, center, pocket_y - 1, "#E65C62")
            draw.point((center, pocket_y - 3), fill=color("#4E8A42"))
        if style["upper_kind"] == "work_overall":
            for dx in (-4, 0, 4):
                draw.line((center + dx, pocket_y - 2, center + dx, pocket_y + 3), fill=color(shadow))
            draw.point((center + 7, pocket_y), fill=color(accent))
    clipped_draw(image, layer, mask)
    return image


def sprite_frames_text_for(item_id: str, prefix: str, view: str) -> str:
    resources = [
        f'[ext_resource type="Texture2D" path="res://assets/clothing/modular/{item_id}/{prefix}{view}/{pose}.png" id="{index}_{view}_{pose}"]'
        for index, pose in enumerate(POSES, start=1)
    ]
    refs = [f'ExtResource("{index + 1}_{view}_{pose}")' for index, pose in enumerate(POSES)]
    return "\n".join([
        '[gd_resource type="SpriteFrames" load_steps=9 format=3]', '', *resources, '', '[resource]',
        'animations = [{', '"frames": [{', '"duration": 1.0,', f'"texture": {refs[3]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[4]}', '}, {', '"duration": 1.0,', f'"texture": {refs[5]}',
        '}, {', '"duration": 1.0,', f'"texture": {refs[6]}', '}, {', '"duration": 1.0,', f'"texture": {refs[7]}',
        '}],', '"loop": false,', '"name": &"fall",', '"speed": 7.0', '}, {', '"frames": [{',
        '"duration": 1.0,', f'"texture": {refs[1]}', '}],', '"loop": true,', '"name": &"idle",',
        '"speed": 1.0', '}, {', '"frames": [{', '"duration": 1.0,', f'"texture": {refs[0]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[1]}', '}, {', '"duration": 1.0,', f'"texture": {refs[2]}',
        '}, {', '"duration": 1.0,', f'"texture": {refs[1]}', '}],', '"loop": true,',
        '"name": &"walk",', '"speed": 6.0', '}]', ''
    ])


def palette(item_root: Path) -> list[str]:
    colors: set[tuple[int, int, int]] = set()
    for path in item_root.rglob("*.png"):
        image = Image.open(path).convert("RGBA")
        colors.update(pixel[:3] for pixel in image.get_flattened_data() if pixel[3])
    return ["#%02X%02X%02X" % value for value in sorted(colors)]


def export_bottom(style: dict) -> dict:
    item_root = OUT_ROOT / style["id"]
    for view in ("front", "back"):
        (item_root / view).mkdir(parents=True, exist_ok=True)
        for pose_index, pose in enumerate(POSES):
            render_bottom(style, pose_index, view == "back").save(item_root / view / f"{pose}.png", optimize=True)
        (item_root / f"{view}_frames.tres").write_text(sprite_frames_text(style["id"], view), encoding="utf-8")
    has_upper = bool(style["upper_kind"])
    if has_upper:
        for view in ("front", "back"):
            (item_root / "upper" / view).mkdir(parents=True, exist_ok=True)
            for pose_index, pose in enumerate(POSES):
                render_upper(style, pose_index, view == "back").save(
                    item_root / "upper" / view / f"{pose}.png", optimize=True
                )
            (item_root / "upper" / f"{view}_frames.tres").write_text(
                sprite_frames_text_for(style["id"], "upper/", view), encoding="utf-8"
            )
    profile = "overall_split" if has_upper else "waist_1px" if style["category"] in {"shorts", "skirts"} else "waist_2px"
    item = {
        key: value for key, value in style.items()
        if key not in {"upper_kind", "silhouette"}
    }
    item.update({
        "slot": "bottoms",
        "allowed_genders": ["Girl"],
        "covers_diaper": True,
        "hides_socks": False,
        "shirt_overlap_profile": profile,
        "has_upper_layer": has_upper,
        "front_frames": f"res://assets/clothing/modular/{style['id']}/front_frames.tres",
        "back_frames": f"res://assets/clothing/modular/{style['id']}/back_frames.tres",
    })
    if has_upper:
        item["upper_front_frames"] = f"res://assets/clothing/modular/{style['id']}/upper/front_frames.tres"
        item["upper_back_frames"] = f"res://assets/clothing/modular/{style['id']}/upper/back_frames.tres"
        item["upper_layer_role"] = "straps_and_bib_above_shirt"
    item["fidelity_palette"] = palette(item_root)
    return item


def centered_sock_mask(pose_index: int) -> Image.Image:
    body_alpha = Image.open(BODY_ROOT / f"{POSES[pose_index]}.png").convert("RGBA").getchannel("A")
    mask = Image.new("L", (64, 64), 0)
    output = mask.load()
    source = body_alpha.load()
    for x0, y0, x1, y1, _ in BOOT_FEET[pose_index]:
        # Use the real moving foot/ankle pixels as the source of truth.  The
        # expanded crop never reaches the other foot, so both socks stay separate.
        # Stay inside the authored left/right foot box.  Expanding both boxes
        # by one pixel made their cuffs meet in center, stumble, kneel, and
        # catch poses, which read as one connected sock.  The one-pixel gap is
        # intentional even when the legs overlap in perspective.
        left, top, right, bottom_y = max(0, x0), max(0, y0), min(63, x1), min(63, y1)
        points = [(x, y) for y in range(top, bottom_y + 1) for x in range(left, right + 1) if source[x, y]]
        if not points:
            continue
        min_y = min(y for _, y in points)
        # Keep only ankle/foot pixels and fill one-pixel row gaps inside that
        # exact foot's horizontal run; this centers the cuff without joining feet.
        for y in range(min_y, bottom_y + 1):
            row = [x for x, yy in points if yy == y]
            if not row:
                continue
            for x in range(min(row), max(row) + 1):
                output[x, y] = 255
    return mask


def render_centered_sock(style: tuple, pose_index: int, back: bool) -> Image.Image:
    _, _, base, shadow, accent, detail = style
    mask = centered_sock_mask(pose_index)
    image = paint_mask(mask, base, shadow)
    layer = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for points in connected_components(mask)[:2]:
        x0, y0 = min(x for x, _ in points), min(y for _, y in points)
        x1, y1 = max(x for x, _ in points), max(y for _, y in points)
        center = (x0 + x1) // 2
        draw.line((x0 + 2, y0 + 2, x1 - 2, y0 + 2), fill=color(accent))
        for x in range(x0 + 2, x1 - 1, 2):
            draw.point((x, y0 + 1), fill=color(shadow))
        # Soft heel/toe shading, never a rigid sole.
        draw.point([(x0 + 2, y1 - 2), (x1 - 2, y1 - 2)], fill=color(shadow))
        if detail == "stripe":
            draw.line((x0 + 2, min(y1 - 2, y0 + 4), x1 - 2, min(y1 - 2, y0 + 4)), fill=color(accent))
        elif detail == "ruffle":
            for x in range(x0 + 1, x1):
                draw.point((x, y0 + (x % 2)), fill=color(accent))
        elif not back and detail in {"heart", "knit_heart"}:
            draw_heart(draw, center, min(y1 - 4, y0 + 4), accent)
        elif not back and detail in {"daisy"}:
            draw_flower(draw, center, min(y1 - 4, y0 + 4), accent)
        elif not back and detail in {"star", "snowflake"}:
            draw.line((center - 2, y0 + 4, center + 2, y0 + 4), fill=color(accent))
            draw.line((center, y0 + 2, center, y0 + 6), fill=color(accent))
        elif detail == "polka":
            draw.point((center, min(y1 - 3, y0 + 4)), fill=color(accent))
    clipped_draw(image, layer, mask)
    return image


def rebuild_socks(items: list[dict]) -> None:
    by_id = {item["id"]: item for item in items}
    for style in SOCKS:
        item_id = style[0]
        item_root = OUT_ROOT / item_id
        for view in ("front", "back"):
            for pose_index, pose in enumerate(POSES):
                render_centered_sock(style, pose_index, view == "back").save(
                    item_root / view / f"{pose}.png", optimize=True
                )
        item = by_id[item_id]
        item["alignment_rule"] = "mask derived from the matching live ankle/foot pixels in every pose"
        item["reference_features"] = ["centered ankle cuff", "fitted heel", "soft toe", "no rigid sole"]
        item["fidelity_palette"] = palette(item_root)


def main() -> int:
    catalog_path = OUT_ROOT / "catalog.json"
    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    retained = [item for item in catalog["items"] if item.get("slot") != "bottoms"]
    styles = new_styles()
    bottoms = [export_bottom(style) for style in styles]
    items = bottoms + retained
    rebuild_socks(items)
    catalog.update({
        "items": items,
        "bottom_cycle_order": [item["id"] for item in bottoms],
        "counts": {
            "bottoms": len(bottoms),
            "pants": 12,
            "jeans": 12,
            "shorts": 12,
            "skirts": 12,
            "overalls": 24,
            "upper_layer_bottoms": sum(bool(item.get("has_upper_layer")) for item in bottoms),
            "total_modular_items": len(items),
        },
        "rules": {
            **catalog.get("rules", {}),
            "all_bottoms": "girl_only",
            "bottoms_are_category_specific": True,
            "shirt_overlap_profiles": {
                "pants_jeans": "waist_2px",
                "shorts_skirts": "waist_1px",
                "overalls_pinafore": "overall_split",
            },
            "overall_layering": "lower section in BottomsLayer; straps and bib in OverallTopLayer above ShirtLayer",
            "sock_alignment": "derived from each live foot/ankle pose; two separate centered components",
        },
        "fidelity_repair": "full-bottoms-reference-and-integration-v2",
    })
    catalog_path.write_text(json.dumps(catalog, indent=2) + "\n", encoding="utf-8")
    report = {
        "status": "built",
        "bottoms": len(bottoms),
        "bottom_categories": {name: sum(item["category"] == name for item in bottoms) for name in ("pants", "jeans", "shorts", "skirts", "overalls")},
        "upper_layer_items": sum(bool(item.get("has_upper_layer")) for item in bottoms),
        "main_bottom_frames": len(bottoms) * 16,
        "upper_overlay_frames": sum(bool(item.get("has_upper_layer")) for item in bottoms) * 16,
        "centered_sock_frames": len(SOCKS) * 16,
        "catalog_items": len(items),
    }
    (ROOT / "FULL_BOTTOMS_BUILD_REPORT.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
