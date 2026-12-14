#!/usr/bin/env python3
"""Validate every generated modular bottom, sock, and footwear frame."""

from __future__ import annotations

import json
from collections import Counter
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
CATALOG_PATH = ROOT / "assets" / "clothing" / "modular" / "catalog.json"
REPORT_PATH = ROOT / "MODULAR_BOTTOMS_FOOTWEAR_VALIDATION.json"
EXPECTED_COUNTS = {
    "pants": 12,
    "jeans": 12,
    "shorts": 12,
    "skirts": 12,
    "overalls": 24,
    "socks": 15,
    "sneakers": 21,
    "rain_boots": 24,
    "winter_boots": 15,
    "slippers": 24,
    "sandals": 20,
	"boy_everyday_tops": 12,
	"boy_formal_tops": 12,
	"boy_pajamas": 12,
	"boy_summer_tops": 12,
	"boy_autumn_outerwear": 12,
	"boy_winter_outerwear": 12,
	"boy_shorts": 12,
	"boy_joggers": 12,
	"boy_pants": 12,
	"boy_winter_bottoms": 12,
	"boy_socks": 12,
	"boy_velcro_sneakers": 18,
	"boy_loafers": 15,
	"boy_winter_boots": 20,
	"boy_sandals": 15,
	"boy_slippers": 24,
	"boy_lace_sneakers": 18,
}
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
BOOT_COVERAGE_REGIONS = {
    "00_walk_left": [(23, 49, 32, 55), (34, 48, 44, 62)],
    "01_walk_center": [(23, 52, 32, 62), (34, 49, 41, 58)],
    "02_walk_right": [(23, 53, 31, 62), (33, 49, 41, 56)],
    "03_overstep": [(13, 49, 25, 62), (29, 48, 39, 56)],
    "04_stumble": [(12, 51, 25, 59), (27, 52, 37, 62)],
    "05_kneel": [(13, 54, 24, 62), (26, 54, 38, 62)],
    "06_catch": [(14, 54, 23, 62), (26, 54, 35, 62)],
    "07_fallen": [(16, 55, 26, 62), (36, 55, 46, 62)],
}


def connected_components(alpha: Image.Image) -> int:
    remaining = {
        (x, y)
        for y in range(alpha.height)
        for x in range(alpha.width)
        if alpha.getpixel((x, y)) > 0
    }
    count = 0
    while remaining:
        count += 1
        pending = [remaining.pop()]
        while pending:
            x, y = pending.pop()
            for neighbor in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    pending.append(neighbor)
    return count


def has_two_lower_leg_runs(alpha: Image.Image, bbox: tuple[int, int, int, int]) -> bool:
    lower_start = bbox[1] + max(1, (bbox[3] - bbox[1]) // 2)
    for y in range(lower_start, bbox[3]):
        runs = 0
        inside = False
        for x in range(bbox[0], bbox[2]):
            opaque = alpha.getpixel((x, y)) > 0
            if opaque and not inside:
                runs += 1
            inside = opaque
        if runs >= 2:
            return True
    return False


def main() -> None:
    errors: list[str] = []
    checks: list[str] = []

    def check(condition: bool, message: str) -> None:
        checks.append(message)
        if not condition:
            errors.append(message)

    check(CATALOG_PATH.exists(), "modular catalog exists")
    catalog = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    items = catalog.get("items", [])
    ids = [str(item.get("id", "")) for item in items]
    counts = Counter(str(item.get("category", "")) for item in items)

    check(len(items) == 433, "catalog contains all 191 original and 242 boy-reference items")
    check(len(ids) == len(set(ids)), "all modular item IDs are unique")
    check(dict(counts) == EXPECTED_COUNTS, "category counts match all seven reference boards")
    check(catalog.get("canvas") == [64, 64], "runtime layers use transparent 64x64 padding")
    check(catalog.get("source_character_area") == [43, 64], "visible character artwork targets the 43x64 source area")
    check(catalog.get("pose_order") == POSES, "catalog pose order matches the toddler body")

    png_count = 0
    nonbinary_alpha: list[str] = []
    bad_dimensions: list[str] = []
    empty_frames: list[str] = []
    oversized_frames: list[str] = []
    resource_failures: list[str] = []
    sandal_opening_failures: list[str] = []
    connected_pair_failures: list[str] = []
    footwear_size_failures: list[str] = []
    boot_coverage_failures: list[str] = []
    pants_leg_gap_failures: list[str] = []
    body_alpha = {
        pose: Image.open(
            ROOT / "assets" / "animations" / "toddler_walk_fall" / f"{pose}.png"
        ).convert("RGBA").getchannel("A")
        for pose in POSES
    }

    for item in items:
        item_id = str(item["id"])
        category = str(item["category"])
        allowed = list(item.get("allowed_genders", []))
        if item.get("reference_collection") == "boy":
            check(allowed == ["Boy"], f"{item_id} is boy-only")
        elif category in {"pants", "jeans", "shorts", "skirts", "overalls", "socks", "sandals"}:
            check(allowed == ["Girl"], f"{item_id} is girl-only")
        else:
            check(allowed == ["Girl", "Boy"], f"{item_id} is unisex")
        if item.get("slot") in {"bottoms", "one_piece"}:
            check(bool(item.get("covers_diaper")), f"{item_id} suppresses the diaper")
        if category in {"sandals", "boy_sandals"}:
            check(bool(item.get("hides_socks")), f"{item_id} hides socks")
            check(bool(item.get("shows_bare_foot")), f"{item_id} exposes bare foot pixels")
        else:
            check(not bool(item.get("hides_socks")), f"{item_id} does not suppress socks")

        item_root = ROOT / "assets" / "clothing" / "modular" / item_id
        for view in ("front", "back"):
            resource_path = item_root / f"{view}_frames.tres"
            if not resource_path.exists():
                resource_failures.append(str(resource_path.relative_to(ROOT)))
            else:
                resource_text = resource_path.read_text(encoding="utf-8")
                for animation in ('&"walk"', '&"idle"', '&"fall"'):
                    if animation not in resource_text:
                        resource_failures.append(
                            f"{resource_path.relative_to(ROOT)} missing {animation}"
                        )
                for pose in POSES:
                    if f"/{view}/{pose}.png" not in resource_text:
                        resource_failures.append(
                            f"{resource_path.relative_to(ROOT)} missing {pose}"
                        )

            for pose in POSES:
                frame_path = item_root / view / f"{pose}.png"
                if not frame_path.exists():
                    empty_frames.append(str(frame_path.relative_to(ROOT)))
                    continue
                png_count += 1
                with Image.open(frame_path) as source:
                    image = source.convert("RGBA")
                if image.size != (64, 64):
                    bad_dimensions.append(str(frame_path.relative_to(ROOT)))
                alpha = image.getchannel("A")
                alpha_values = set(alpha.get_flattened_data())
                if not alpha_values.issubset({0, 255}):
                    nonbinary_alpha.append(str(frame_path.relative_to(ROOT)))
                bbox = alpha.getbbox()
                if bbox is None:
                    empty_frames.append(str(frame_path.relative_to(ROOT)))
                elif bbox[0] < 3 or bbox[2] > 59:
                    oversized_frames.append(str(frame_path.relative_to(ROOT)))
                if bbox is not None and category in {
                    "socks",
                    "sneakers",
                    "rain_boots",
                    "winter_boots",
                    "slippers",
                }:
                    # Each foot must remain its own sprite island. This catches
                    # the old joined sock/shoe bar in every walk/fall pose.
                    if connected_components(alpha) != 2:
                        connected_pair_failures.append(str(frame_path.relative_to(ROOT)))
                    width = bbox[2] - bbox[0]
                    height = bbox[3] - bbox[1]
                    maximum_width = 33 if category in {"socks", "rain_boots", "winter_boots"} else 29
                    if width > maximum_width or height > 15:
                        footwear_size_failures.append(str(frame_path.relative_to(ROOT)))
                    if category in {"rain_boots", "winter_boots"}:
                        for x0, y0, x1, y1 in BOOT_COVERAGE_REGIONS[pose]:
                            uncovered = any(
                                body_alpha[pose].getpixel((x, y)) > 0
                                and alpha.getpixel((x, y)) == 0
                                for y in range(y0, y1 + 1)
                                for x in range(x0, x1 + 1)
                            )
                            if uncovered:
                                boot_coverage_failures.append(str(frame_path.relative_to(ROOT)))
                                break
                if (
                    bbox is not None
                    and category in {"pants", "jeans", "shorts", "overalls"}
                    and pose in POSES[:4]
                ):
                    if not has_two_lower_leg_runs(alpha, bbox):
                        pants_leg_gap_failures.append(str(frame_path.relative_to(ROOT)))
                if category == "sandals" and bbox is not None:
                    # Sandals must be straps/sole, never a closed shoe silhouette.
                    crop = alpha.crop((max(0, bbox[0]), max(0, bbox[1]), bbox[2], bbox[3]))
                    coverage = sum(1 for value in crop.get_flattened_data() if value) / max(1, crop.width * crop.height)
                    if coverage >= 0.78:
                        sandal_opening_failures.append(str(frame_path.relative_to(ROOT)))

    check(png_count == 6928, "all 6,928 front/back animation PNGs exist")
    check(not bad_dimensions, "every animation frame is exactly 64x64")
    check(not nonbinary_alpha, "every frame uses hard binary alpha for crisp pixels")
    check(not empty_frames, "every animation frame has visible artwork")
    check(not oversized_frames, "every moving pose stays inside safe transparent padding")
    check(not resource_failures, "all SpriteFrames resources map walk, idle, and fall correctly")
    check(not sandal_opening_failures, "all sandal frames retain open bare-foot areas")
    check(not connected_pair_failures, "socks and closed footwear remain two separate feet in every pose")
    check(not footwear_size_failures, "closed footwear stays within its toddler-scale pose envelope")
    check(not boot_coverage_failures, "rain and winter boots cover every base-foot pixel in every pose")
    check(not pants_leg_gap_failures, "legged bottoms retain a visible crotch/leg gap in all upright poses")
    check(
        not any(
            "formal" in item_id and item.get("slot") == "footwear"
            for item_id, item in zip(ids, items)
        ),
        "formal footwear remains intentionally excluded",
    )

    equipment_script = (ROOT / "scripts" / "clothing_equipment.gd").read_text(encoding="utf-8")
    player_script = (ROOT / "scripts" / "player_character.gd").read_text(encoding="utf-8")
    test_script = (ROOT / "scripts" / "player_test.gd").read_text(encoding="utf-8")
    check('footwear.get("hides_socks", false)' in equipment_script, "sandals suppress the live SocksLayer")
    check("func are_socks_visible() -> bool:" in equipment_script, "sock visibility is exposed to UI/gameplay")
    check("func are_bottoms_visible() -> bool:" in equipment_script, "pants visibility is exposed to UI/gameplay")
    check('"hides_bottoms": true' in (ROOT / "scripts" / "clothing_inventory.gd").read_text(encoding="utf-8"), "full seasonal outfits mask modular pants")
    check("func equip_modular_clothing_item(item_id: String) -> bool:" in player_script, "PlayerCharacter can equip catalog items by ID")
    check("func _remove_disallowed_modular_equipment() -> void:" in player_script, "gender changes remove disallowed equipment")
    check("KEY_P" in test_script and "KEY_O" in test_script and "KEY_L" in test_script, "test room exposes pants, socks, and footwear controls")
    cycle_pants_body = test_script.split("func _cycle_pants() -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    check("set_tshirt_style" not in cycle_pants_body, "cycling pants never resets the active outfit to a T-shirt")

    report = {
        "status": "FAIL" if errors else "PASS",
        "catalog_items": len(items),
        "category_counts": dict(counts),
        "png_frames": png_count,
        "sprite_frame_resources": len(items) * 2,
        "gender_rules": {
            "pants, jeans, shorts, skirts, overalls": "Girl only",
            "socks": "Girl only",
            "sandals": "Girl only",
            "sneakers": "Girl and Boy",
            "rain_boots": "Girl and Boy",
            "winter_boots": "Girl and Boy",
            "slippers": "Girl and Boy",
			"boy reference collection": "Boy only",
        },
        "sandals_hide_socks": True,
        "sandals_show_bare_foot": True,
        "formal_shoes_included": False,
        "check_count": len(checks),
        "failed_checks": errors,
        "diagnostics": {
            "bad_dimensions": bad_dimensions,
            "nonbinary_alpha": nonbinary_alpha,
            "empty_frames": empty_frames,
            "oversized_frames": oversized_frames,
            "resource_failures": resource_failures,
            "sandal_opening_failures": sandal_opening_failures,
            "connected_pair_failures": connected_pair_failures,
            "footwear_size_failures": footwear_size_failures,
            "boot_coverage_failures": boot_coverage_failures,
            "pants_leg_gap_failures": pants_leg_gap_failures,
        },
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    raise SystemExit(1 if errors else 0)


if __name__ == "__main__":
    main()
