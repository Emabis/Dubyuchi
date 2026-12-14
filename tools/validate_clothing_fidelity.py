#!/usr/bin/env python3
"""Validate reference traceability, pose continuity, footwear identity, and locked fit."""

from __future__ import annotations

import hashlib
import json
from collections import Counter, deque
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
UPLOAD_ROOT = ROOT.parents[2] / "upload"
POSES = [
    "00_walk_left", "01_walk_center", "02_walk_right", "03_overstep",
    "04_stumble", "05_kneel", "06_catch", "07_fallen",
]
VIEWS = ("front", "back")
EXPECTED_LAYER_ORDER = [
    "DiaperBase", "SocksLayer", "BottomsLayer", "ShirtLayer",
    "ShirtHemLayer", "OverallTopLayer", "FootwearLayer", "OnePieceLayer",
    "OuterwearLayer",
]
DRESS_WRAP_TOKENS = (
    "stripe", "polka", "dais", "flower_hem", "heart_pattern",
    "fair_isle", "snowflake_trim", "heart_hem", "tier", "lace", "ruffle_hem",
)
SEASONAL_WRAP_TOKENS = {
    "stripes", "polka", "daisies", "flowers", "hearts", "stars",
    "moons", "fair_isle", "bears", "bunnies", "sheep", "clouds",
}
PRIORITY_IDS = {
    "d02_yellow_bow", "d03_lavender_flower_hem", "d09_purple_polkas",
    "d23_pink_polka_pocket", "d37_red_pearl_bow", "d40_pink_tiered",
    "sp04_coral_flower_coat_dress", "sp06_pink_flower_bow_dress",
    "wi05_navy_double_breasted_coat", "rc02_pink_heart_raincoat",
    "rc03_red_toggle_raincoat", "rc04_cyan_zip_raincoat",
}
FOOTWEAR_BBOX = {
    "socks": (19, 13, 49),
    "sneakers": (20, 11, 52),
    "rain_boots": (21, 14, 49),
    "winter_boots": (21, 14, 49),
    "slippers": (20, 10, 53),
}


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pixels(path: Path) -> tuple[Image.Image, Counter]:
    image = Image.open(path).convert("RGBA")
    colors = Counter(pixel[:3] for pixel in image.get_flattened_data() if pixel[3])
    return image, colors


def components(alpha: Image.Image) -> list[list[tuple[int, int]]]:
    remaining = {
        (x, y) for y in range(alpha.height) for x in range(alpha.width)
        if alpha.getpixel((x, y))
    }
    result: list[list[tuple[int, int]]] = []
    while remaining:
        queue = deque([remaining.pop()])
        current: list[tuple[int, int]] = []
        while queue:
            point = queue.popleft()
            current.append(point)
            for neighbor in (
                (point[0] - 1, point[1]), (point[0] + 1, point[1]),
                (point[0], point[1] - 1), (point[0], point[1] + 1),
            ):
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    queue.append(neighbor)
        result.append(current)
    return sorted(result, key=len, reverse=True)


def item_palette(item: dict) -> set[tuple[int, int, int]]:
    return {rgb(color) for color in item.get("fidelity_palette", [])}


def validate() -> dict:
    errors: list[str] = []
    checks = 0

    def check(condition: bool, message: str) -> None:
        nonlocal checks
        checks += 1
        if not condition:
            errors.append(message)

    dress_manifest = load_json(ROOT / "assets/clothing/dresses/manifest.json")
    seasonal_manifest = load_json(ROOT / "assets/clothing/seasonal/manifest.json")
    modular_catalog = load_json(ROOT / "assets/clothing/modular/catalog.json")
    tshirt_manifest = load_json(ROOT / "assets/clothing/tshirts/manifest.json")
    repair_report = load_json(ROOT / "CLOTHING_FIDELITY_REPAIR_REPORT.json")
    silhouette_report = load_json(ROOT / "CLOTHING_FIDELITY_SILHOUETTE_VALIDATION.json")
    reference_index = load_json(ROOT / "CLOTHING_FIDELITY_REFERENCE_INDEX.json")

    collections = [
        ("dresses", dress_manifest["designs"]),
        ("seasonal", seasonal_manifest["outfits"]),
        ("modular", modular_catalog["items"]),
        ("tshirts", tshirt_manifest["designs"]),
    ]
    expected_ids = {item["id"] for _, items in collections for item in items}
    indexed_ids = [entry["id"] for entry in reference_index["entries"]]
    check(len(expected_ids) == 589, "exactly 589 installed clothing items are active")
    check(len(indexed_ids) == 589 and len(indexed_ids) == len(set(indexed_ids)), "reference index has one unique entry per active item")
    check(set(indexed_ids) == expected_ids, "reference index covers every active item")
    missing_references: list[str] = []
    for entry in reference_index["entries"]:
        for filename in entry["reference_files"]:
            if filename == "approved T-shirt manifest":
                continue
            if not (UPLOAD_ROOT / filename).exists():
                missing_references.append(f"{entry['id']}: {filename}")
    check(not missing_references, "every indexed original reference board is present")

    active_frames = 0
    palette_frames = 0
    palette_failures: list[str] = []
    base_shadow_failures: list[str] = []
    front_detail_checks = 0
    front_detail_failures: list[str] = []
    dress_wrap_checks = 0
    dress_wrap_failures: list[str] = []
    seasonal_wrap_checks = 0
    seasonal_wrap_failures: list[str] = []

    for category, items in collections:
        for item in items:
            palette = item_palette(item)
            check(len(palette) >= 3, f"{item['id']} stores an explicit repaired palette")
            item_root = ROOT / "assets" / "clothing" / category / item["id"]
            base = rgb(item["base"]) if "base" in item else None
            shadow = rgb(item["shadow"]) if "shadow" in item else None
            extra = palette - {(0, 0, 0)} - ({base, shadow} if base and shadow else set())
            for view in VIEWS:
                for pose in POSES:
                    path = item_root / view / f"{pose}.png"
                    active_frames += 1
                    if not path.exists():
                        palette_failures.append(f"missing {path.relative_to(ROOT)}")
                        continue
                    image, colors = pixels(path)
                    palette_frames += 1
                    used = set(colors)
                    if image.size != (64, 64) or not used.issubset(palette):
                        palette_failures.append(str(path.relative_to(ROOT)))
                    if category != "modular" and base and shadow and (base not in used or shadow not in used):
                        base_shadow_failures.append(str(path.relative_to(ROOT)))

                    if view == "front" and item["id"] in PRIORITY_IDS and extra:
                        front_detail_checks += 1
                        if not any(colors[color] for color in extra):
                            front_detail_failures.append(str(path.relative_to(ROOT)))

                    if category == "dresses" and any(token in item["detail"] for token in DRESS_WRAP_TOKENS) and extra:
                        dress_wrap_checks += 1
                        if not any(colors[color] for color in extra):
                            dress_wrap_failures.append(str(path.relative_to(ROOT)))

                    if category == "seasonal" and set(item["details"]) & SEASONAL_WRAP_TOKENS and extra:
                        seasonal_wrap_checks += 1
                        if not any(colors[color] for color in extra):
                            seasonal_wrap_failures.append(str(path.relative_to(ROOT)))

    # Hood overlays are additional active animation frames outside the 16-frame outfit layers.
    hood_frames = 0
    hood_failures: list[str] = []
    seasonal_by_id = {item["id"]: item for item in seasonal_manifest["outfits"]}
    for item_id, item in seasonal_by_id.items():
        hood_root = ROOT / "assets" / "clothing" / "seasonal" / item_id / "hood"
        if not hood_root.exists():
            continue
        palette = item_palette(item)
        for view in VIEWS:
            for stage in range(4):
                path = hood_root / f"{view}_stage_{stage}.png"
                hood_frames += 1
                if not path.exists():
                    hood_failures.append(str(path.relative_to(ROOT)))
                    continue
                image, colors = pixels(path)
                if image.size != (64, 64) or not set(colors).issubset(palette):
                    hood_failures.append(str(path.relative_to(ROOT)))

    # The boy collection also includes attached four-stage hoods for hooded
    # pajamas, light jackets, and winter coats.
    for item in modular_catalog["items"]:
        if not bool(item.get("hooded", False)):
            continue
        hood_root = ROOT / "assets" / "clothing" / "modular" / item["id"] / "hood"
        palette = item_palette(item)
        for view in VIEWS:
            for stage in range(4):
                path = hood_root / f"{view}_stage_{stage}.png"
                hood_frames += 1
                if not path.exists():
                    hood_failures.append(str(path.relative_to(ROOT)))
                    continue
                image, colors = pixels(path)
                if image.size != (64, 64) or not set(colors).issubset(palette):
                    hood_failures.append(str(path.relative_to(ROOT)))

    check(active_frames == 9424, "all 9,424 main front/back clothing pose layers were checked")
    check(hood_frames == 272, "all 272 dual-hood overlay frames were checked")
    full_bottom_report = load_json(ROOT / "FULL_BOTTOMS_LAYERING_VALIDATION.json")
    check(repair_report.get("status") == "repaired" and full_bottom_report.get("status") == "PASS", "legacy fidelity repair and full-bottom integration repair both pass")
    check(not palette_failures and palette_frames == 9424, "every main pose uses only its explicit approved fidelity palette")
    check(not base_shadow_failures, "every dress, seasonal outfit, and T-shirt keeps base fabric plus construction shading in every pose")
    check(not front_detail_failures and front_detail_checks == 96, "priority bows, flowers, polka dots, coat closures, and pockets persist through all eight front poses")
    check(not dress_wrap_failures and dress_wrap_checks == 304, "dress patterns and trims continue through 304 applicable front/back pose views")
    check(not seasonal_wrap_failures and seasonal_wrap_checks == 544, "seasonal all-over patterns continue through 544 applicable front/back pose views")
    check(not hood_failures, "every hood overlay stays within its outfit's approved palette")

    # Footwear must read as five different construction types at the same toddler scale.
    footwear_frames = 0
    disconnected_failures: list[str] = []
    boot_tone_failures: list[str] = []
    cuff_identity_checks = 0
    cuff_identity_failures: list[str] = []
    bbox_failures: list[str] = []
    for item in modular_catalog["items"]:
        category = item["category"]
        if category not in FOOTWEAR_BBOX:
            continue
        idle = Image.open(ROOT / "assets/clothing/modular" / item["id"] / "front/01_walk_center.png").convert("RGBA")
        bbox = idle.getchannel("A").getbbox()
        expected_width, expected_height, expected_y = FOOTWEAR_BBOX[category]
        if bbox is None or (bbox[2] - bbox[0], bbox[3] - bbox[1], bbox[1]) != (expected_width, expected_height, expected_y):
            bbox_failures.append(item["id"])
        for view in VIEWS:
            for pose in POSES:
                path = ROOT / "assets/clothing/modular" / item["id"] / view / f"{pose}.png"
                image = Image.open(path).convert("RGBA")
                alpha = image.getchannel("A")
                parts = components(alpha)
                footwear_frames += 1
                if len(parts) != 2:
                    disconnected_failures.append(str(path.relative_to(ROOT)))
                    continue
                if category in {"rain_boots", "winter_boots"}:
                    nonblack = {
                        pixel[:3] for pixel in image.get_flattened_data()
                        if pixel[3] and pixel[:3] != (0, 0, 0)
                    }
                    if len(nonblack) < 2:
                        boot_tone_failures.append(str(path.relative_to(ROOT)))
                    for part in parts[:2]:
                        cuff_identity_checks += 1
                        x0 = min(x for x, _ in part)
                        x1 = max(x for x, _ in part)
                        y0 = min(y for _, y in part)
                        top = [x for x in range(x0, x1 + 1) if alpha.getpixel((x, y0))]
                        marks = sum(
                            image.getpixel((x, y0 + 1))[:3] == (0, 0, 0)
                            for x in (top[1], top[-2])
                        ) if len(top) >= 6 else -1
                        expected_marks = 2 if category == "winter_boots" else 0
                        if marks != expected_marks:
                            cuff_identity_failures.append(str(path.relative_to(ROOT)))

    check(footwear_frames == 1584, "all 1,584 closed sock/shoe/boot/slipper frames were identity-checked")
    check(not disconnected_failures, "every sock and closed footwear frame keeps two separate feet")
    check(not bbox_failures, "sock, sneaker, boot, and slipper silhouettes retain their distinct toddler-scale envelopes")
    check(not boot_tone_failures, "every rain and winter boot retains shaft/ankle/sole tone separation")
    check(not cuff_identity_failures and cuff_identity_checks == 1248, "rain-boot straight cuffs and winter-boot scalloped insulated cuffs remain distinct on both feet in every pose")

    # Explicit exports must be byte-identical to the repaired live game layers.
    export_checks = 0
    export_failures: list[str] = []
    for design in dress_manifest["designs"]:
        for base_name in dress_manifest["allowed_bases"]:
            for view in VIEWS:
                for pose in POSES:
                    source = ROOT / "assets/clothing/dresses" / design["id"] / view / f"{pose}.png"
                    target = ROOT / "exports/toddler_dresses_by_base" / base_name / design["id"] / view / f"{pose}.png"
                    export_checks += 1
                    if not target.exists() or sha(source) != sha(target):
                        export_failures.append(str(target.relative_to(ROOT)))
    all_bases = ("human_boy", "elf_boy", "human_girl", "elf_girl")
    girl_bases = ("human_girl", "elf_girl")
    for outfit in seasonal_manifest["outfits"]:
        bases = all_bases if outfit["allowed"] == "all" else girl_bases
        for base_name in bases:
            for view in VIEWS:
                for pose in POSES:
                    source = ROOT / "assets/clothing/seasonal" / outfit["id"] / view / f"{pose}.png"
                    target = ROOT / "exports/toddler_seasonal_by_base" / base_name / outfit["id"] / view / f"{pose}.png"
                    export_checks += 1
                    if not target.exists() or sha(source) != sha(target):
                        export_failures.append(str(target.relative_to(ROOT)))
    for design in tshirt_manifest["designs"]:
        for base_name in all_bases:
            for view in VIEWS:
                for pose in POSES:
                    source = ROOT / "assets/clothing/tshirts" / design["id"] / view / f"{pose}.png"
                    target = ROOT / "exports/toddler_tshirts_by_base" / base_name / design["id"] / view / f"{pose}.png"
                    export_checks += 1
                    if not target.exists() or sha(source) != sha(target):
                        export_failures.append(str(target.relative_to(ROOT)))
    check(export_checks == 5760 and not export_failures, "all 5,760 explicit character-base exports match repaired live assets byte-for-byte")

    scene = (ROOT / "scenes/player_character.tscn").read_text(encoding="utf-8")
    offsets = [scene.index(f'[node name="{name}"') for name in EXPECTED_LAYER_ORDER]
    check(offsets == sorted(offsets), "layer order is body/diaper, socks, bottoms, shirt, footwear, one-piece, outerwear")
    silhouette_baseline = load_json(ROOT / "CLOTHING_FIDELITY_SILHOUETTE_BASELINE.json")
    locked_file_count = int(silhouette_baseline.get("file_count", 0))
    check(
        silhouette_report.get("status") == "passed"
        and silhouette_report.get("checked_files") == locked_file_count
        and locked_file_count == 11714
        and not silhouette_report.get("accepted_documented_exceptions"),
        "all 11,714 installed clothing PNG alpha silhouettes remain pixel-exact",
    )
    for report_name in ("FULL_BOTTOMS_LAYERING_VALIDATION.json", "MODULAR_BOTTOMS_FOOTWEAR_VALIDATION.json", "MODULAR_CLOTHING_VALIDATION.json", "SEASONAL_HOODS_VALIDATION.json"):
        check(load_json(ROOT / report_name).get("status") in {"PASS", "passed"}, f"{report_name} passes")

    report = {
        "status": "FAIL" if errors else "PASS",
        "checks": checks,
        "active_items": 589,
        "active_pose_layers": active_frames,
        "hood_frames": hood_frames,
        "reference_index_entries": len(indexed_ids),
        "palette_frames": palette_frames,
        "priority_detail_pose_checks": front_detail_checks,
        "dress_pattern_pose_checks": dress_wrap_checks,
        "seasonal_pattern_pose_checks": seasonal_wrap_checks,
        "closed_footwear_frames": footwear_frames,
        "boot_cuff_component_checks": cuff_identity_checks,
        "explicit_export_checks": export_checks,
        "silhouette_locked_pngs": silhouette_report.get("checked_files"),
        "failed_checks": errors,
        "diagnostics": {
            "missing_references": missing_references,
            "palette_failures": palette_failures,
            "base_shadow_failures": base_shadow_failures,
            "front_detail_failures": front_detail_failures,
            "dress_wrap_failures": dress_wrap_failures,
            "seasonal_wrap_failures": seasonal_wrap_failures,
            "hood_failures": hood_failures,
            "disconnected_footwear_failures": disconnected_failures,
            "footwear_bbox_failures": bbox_failures,
            "boot_tone_failures": boot_tone_failures,
            "boot_cuff_identity_failures": cuff_identity_failures,
            "export_failures": export_failures,
        },
    }
    (ROOT / "CLOTHING_FIDELITY_VALIDATION.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    report = validate()
    print(json.dumps(report, indent=2))
    return 1 if report["failed_checks"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
