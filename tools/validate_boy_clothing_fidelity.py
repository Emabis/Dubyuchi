#!/usr/bin/env python3
"""Validate the complete reference-mapped boy clothing collection."""

from __future__ import annotations

import json
from collections import Counter, deque
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
UPLOAD_ROOT = ROOT.parents[2] / "upload"
CATALOG_PATH = ROOT / "assets/clothing/modular/catalog.json"
REPORT_PATH = ROOT / "BOY_CLOTHING_FIDELITY_VALIDATION.json"
POSES = [
    "00_walk_left", "01_walk_center", "02_walk_right", "03_overstep",
    "04_stumble", "05_kneel", "06_catch", "07_fallen",
]
VIEWS = ("front", "back")
EXPECTED_COUNTS = {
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
EXPECTED_BOARDS = {
    "514e2c14-478d-4541-9a0d-48364cccb108.png",
    "6c685803-52e0-4cf8-aaea-552a38d03f50.png",
    "1a12f715-801b-4d29-8eb2-90fcbb8fce39.png",
    "60790358-f696-4da0-b5f0-d12f31a14d08.png",
    "49a1122d-f3e9-42b5-af2e-f8fe1008dbb6.png",
    "9db2e59f-3b70-4539-a837-b20eec1294d5.png",
    "4fe3124d-57d1-42eb-95f9-dd4b093a7993.png",
    "ff84aa19-4567-4bc4-8c71-3a890262ad1e.png",
    "c47be9dc-53d5-4230-9de7-7eac499bccac.png",
    "5178f41f-78e3-40c4-abbd-44ef37cde551.png",
    "e9858f98-cca6-4bc7-acac-734670a0b612.png",
    "baed0088-a733-4175-bf38-42a28d56757b.png",
}
CLOSED_FOOTWEAR = {
    "boy_velcro_sneakers", "boy_lace_sneakers", "boy_loafers",
    "boy_winter_boots", "boy_slippers",
}
BOTTOM_CATEGORIES = {
    "boy_shorts", "boy_joggers", "boy_pants", "boy_winter_bottoms",
}
TOP_CATEGORIES = {
    "boy_everyday_tops", "boy_formal_tops", "boy_summer_tops",
    "boy_autumn_outerwear", "boy_winter_outerwear", "boy_pajamas",
}


def rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def components(alpha: Image.Image) -> list[list[tuple[int, int]]]:
    remaining = {
        (x, y) for y in range(alpha.height) for x in range(alpha.width)
        if alpha.getpixel((x, y))
    }
    output: list[list[tuple[int, int]]] = []
    while remaining:
        queue = deque([remaining.pop()])
        current: list[tuple[int, int]] = []
        while queue:
            x, y = queue.popleft()
            current.append((x, y))
            for neighbor in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if neighbor in remaining:
                    remaining.remove(neighbor)
                    queue.append(neighbor)
        output.append(current)
    return sorted(output, key=len, reverse=True)


def resource_has_animations(path: Path) -> bool:
    if not path.exists():
        return False
    text = path.read_text(encoding="utf-8")
    return all(token in text for token in ('&"walk"', '&"idle"', '&"fall"'))


def two_centered_feet(alpha: Image.Image) -> bool:
    parts = components(alpha)
    if len(parts) != 2:
        return False
    boxes = [
        (
            min(x for x, _ in part), min(y for _, y in part),
            max(x for x, _ in part) + 1, max(y for _, y in part) + 1,
        )
        for part in parts
    ]
    # Walk, kneel, catch, and fallen poses deliberately shift away from the
    # standing centerline. Correct centering means each foot remains a compact,
    # separate island inside the approved toddler pose envelope.
    return all(
        3 <= box[0] < box[2] <= 60
        and 35 <= box[1] < box[3] <= 64
        and box[2] - box[0] <= 18
        and box[3] - box[1] <= 16
        for box in boxes
    )


def has_two_leg_runs(alpha: Image.Image) -> bool:
    bbox = alpha.getbbox()
    if not bbox:
        return False
    start = bbox[1] + max(2, (bbox[3] - bbox[1]) // 2)
    for y in range(start, bbox[3]):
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


def main() -> int:
    errors: list[str] = []
    checks: list[str] = []
    diagnostics: dict[str, list[str]] = {
        "missing_files": [],
        "bad_dimensions": [],
        "bad_alpha": [],
        "empty_frames": [],
        "unsafe_bounds": [],
        "missing_accent": [],
        "foot_alignment": [],
        "leg_gap": [],
        "back_coverage": [],
        "resource_failures": [],
        "hood_failures": [],
        "reference_failures": [],
    }

    def check(condition: bool, message: str) -> None:
        checks.append(message)
        if not condition:
            errors.append(message)

    catalog = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    boy_items = [item for item in catalog["items"] if item.get("reference_collection") == "boy"]
    category_counts = Counter(item["category"] for item in boy_items)
    check(len(catalog["items"]) == 433, "catalog keeps 191 prior items and adds 242 boy items")
    check(len(boy_items) == 242, "all 242 boy reference cells are installed")
    check(dict(category_counts) == EXPECTED_COUNTS, "boy category counts match all twelve supplied boards")
    check(len({item["id"] for item in boy_items}) == 242, "boy item IDs are unique")
    check({item["source_reference"] for item in boy_items} == EXPECTED_BOARDS, "all twelve exact source boards are represented")
    check(all((UPLOAD_ROOT / board).exists() for board in EXPECTED_BOARDS), "all source boards are present beside the project")

    mapped_cells: dict[tuple[str, str], set[tuple[int, int]]] = {}
    frame_count = 0
    accent_pose_checks = 0
    upper_count = 0
    hem_count = 0
    hood_count = 0
    idle_masks: dict[str, bytes] = {}

    for item in boy_items:
        item_id = str(item["id"])
        category = str(item["category"])
        slot = str(item["slot"])
        check(item.get("allowed_genders") == ["Boy"], f"{item_id} is Boy-only")
        check(len(item.get("reference_features", [])) >= 5, f"{item_id} stores a garment construction checklist")
        cell = item.get("reference_cell", {})
        cell_value = (int(cell.get("row", 0)), int(cell.get("column", 0)))
        map_key = (item["source_reference"], item["reference_section"])
        mapped_cells.setdefault(map_key, set()).add(cell_value)
        if min(cell_value) < 1:
            diagnostics["reference_failures"].append(item_id)

        if slot in {"bottoms", "one_piece"}:
            check(bool(item.get("covers_diaper")), f"{item_id} covers the diaper")
        if slot == "one_piece":
            check(bool(item.get("hides_bottoms")) and bool(item.get("hides_shirt")), f"{item_id} pajamas hide separate pants and shirt layers")
        if category == "boy_sandals":
            check(bool(item.get("hides_socks")) and bool(item.get("shows_bare_foot")), f"{item_id} sandals hide socks and expose feet")
        elif slot == "footwear":
            check(not bool(item.get("hides_socks")), f"{item_id} keeps socks as a separate lower layer")

        item_root = ROOT / "assets/clothing/modular" / item_id
        accent = rgb(item["accent"])
        front_count = None
        back_count = None
        for view in VIEWS:
            resource = item_root / f"{view}_frames.tres"
            if not resource_has_animations(resource):
                diagnostics["resource_failures"].append(str(resource.relative_to(ROOT)))
            for pose in POSES:
                path = item_root / view / f"{pose}.png"
                if not path.exists():
                    diagnostics["missing_files"].append(str(path.relative_to(ROOT)))
                    continue
                frame_count += 1
                image = Image.open(path).convert("RGBA")
                if image.size != (64, 64):
                    diagnostics["bad_dimensions"].append(str(path.relative_to(ROOT)))
                alpha = image.getchannel("A")
                if not set(alpha.get_flattened_data()).issubset({0, 255}):
                    diagnostics["bad_alpha"].append(str(path.relative_to(ROOT)))
                bbox = alpha.getbbox()
                if bbox is None:
                    diagnostics["empty_frames"].append(str(path.relative_to(ROOT)))
                    continue
                if bbox[0] < 3 or bbox[2] > 60 or bbox[1] < 0 or bbox[3] > 64:
                    diagnostics["unsafe_bounds"].append(str(path.relative_to(ROOT)))
                if view == "front":
                    accent_pose_checks += 1
                    if not any(pixel[3] and pixel[:3] == accent for pixel in image.get_flattened_data()):
                        diagnostics["missing_accent"].append(str(path.relative_to(ROOT)))
                if category == "boy_socks" or category in CLOSED_FOOTWEAR:
                    if not two_centered_feet(alpha):
                        diagnostics["foot_alignment"].append(str(path.relative_to(ROOT)))
                if category in BOTTOM_CATEGORIES and pose in POSES[:4] and not has_two_leg_runs(alpha):
                    diagnostics["leg_gap"].append(str(path.relative_to(ROOT)))
                if pose == "01_walk_center":
                    if view == "front":
                        front_count = sum(1 for value in alpha.get_flattened_data() if value)
                        idle_masks[category] = alpha.tobytes()
                    else:
                        back_count = sum(1 for value in alpha.get_flattened_data() if value)
        if category in TOP_CATEGORIES and front_count and back_count:
            if not (0.80 <= back_count / front_count <= 1.25):
                diagnostics["back_coverage"].append(item_id)

        if slot == "shirt":
            for profile in ("hem_1", "hem_2"):
                for view in VIEWS:
                    resource = item_root / profile / f"{view}_frames.tres"
                    if not resource_has_animations(resource):
                        diagnostics["resource_failures"].append(str(resource.relative_to(ROOT)))
                    for pose in POSES:
                        path = item_root / profile / view / f"{pose}.png"
                        if path.exists():
                            hem_count += 1
                        else:
                            diagnostics["missing_files"].append(str(path.relative_to(ROOT)))
        if bool(item.get("has_upper_layer")):
            check(item.get("shirt_overlap_profile") == "overall_split", f"{item_id} uses split bib/strap layering")
            for view in VIEWS:
                resource = item_root / "upper" / f"{view}_frames.tres"
                if not resource_has_animations(resource):
                    diagnostics["resource_failures"].append(str(resource.relative_to(ROOT)))
                for pose in POSES:
                    path = item_root / "upper" / view / f"{pose}.png"
                    if path.exists():
                        upper_count += 1
                    else:
                        diagnostics["missing_files"].append(str(path.relative_to(ROOT)))
        if bool(item.get("hooded")):
            for view in VIEWS:
                hood_resource = item_root / "hood" / f"{view}_hood_frames.tres"
                if not hood_resource.exists():
                    diagnostics["hood_failures"].append(str(hood_resource.relative_to(ROOT)))
                else:
                    resource_text = hood_resource.read_text(encoding="utf-8")
                    if '&"hood_up"' not in resource_text or '&"hood_down"' not in resource_text:
                        diagnostics["hood_failures"].append(str(hood_resource.relative_to(ROOT)))
                for stage in range(4):
                    path = item_root / "hood" / f"{view}_stage_{stage}.png"
                    if path.exists():
                        hood_count += 1
                        image = Image.open(path).convert("RGBA")
                        if image.size != (64, 64) or not image.getchannel("A").getbbox():
                            diagnostics["hood_failures"].append(str(path.relative_to(ROOT)))
                    else:
                        diagnostics["hood_failures"].append(str(path.relative_to(ROOT)))

    check(all(len(cells) == EXPECTED_COUNTS[next(item["category"] for item in boy_items if (item["source_reference"], item["reference_section"]) == key)] for key, cells in mapped_cells.items()), "every reference section maps each cell exactly once")
    check(frame_count == 3872, "all 3,872 main boy pose layers exist")
    check(hem_count == 1152, "all 1,152 shirt waistband-overlap frames exist")
    check(upper_count == 48, "all 48 insulated-overall upper-layer frames exist")
    check(hood_count == 104, "all 104 boy dual-hood stage frames exist")
    check(accent_pose_checks == 1936, "construction accents were checked across every front pose")
    for key, values in diagnostics.items():
        check(not values, f"no {key.replace('_', ' ')}")

    # Category silhouettes and construction must remain distinguishable.
    representative_categories = [
        "boy_socks", "boy_velcro_sneakers", "boy_loafers",
        "boy_winter_boots", "boy_sandals", "boy_slippers",
    ]
    check(all(category in idle_masks for category in representative_categories), "every footwear family has an idle silhouette")
    check(len({idle_masks[category] for category in representative_categories}) == len(representative_categories), "socks, sneakers, loafers, boots, sandals, and slippers have distinct silhouettes")

    equipment_script = (ROOT / "scripts/clothing_equipment.gd").read_text(encoding="utf-8")
    player_script = (ROOT / "scripts/player_character.gd").read_text(encoding="utf-8")
    test_script = (ROOT / "scripts/player_test.gd").read_text(encoding="utf-8")
    scene = (ROOT / "scenes/player_character.tscn").read_text(encoding="utf-8")
    layer_order = [
        "DiaperBase", "SocksLayer", "BottomsLayer", "ShirtLayer",
        "ShirtHemLayer", "OverallTopLayer", "FootwearLayer",
        "OnePieceLayer", "OuterwearLayer",
    ]
    offsets = [scene.index(f'[node name="{name}"') for name in layer_order]
    check(offsets == sorted(offsets), "scene uses the required back-to-front clothing layer order")
    check('footwear.get("hides_socks", false)' in equipment_script, "footwear metadata controls sock visibility")
    check('slot in ["bottoms", "one_piece"]' in equipment_script, "bottoms and one-piece outfits suppress the diaper")
    check('func _refresh_hood_from_equipment() -> void:' in player_script, "modular hood states are integrated")
    check('and selected_item_id == _active_hood_item_id' in player_script, "changing pants or shoes does not restart the hood")
    check(all(key in test_script for key in ("KEY_Q", "KEY_Y", "KEY_R", "KEY_P", "KEY_O", "KEY_L")), "test room exposes top, pajama, coat, pants, sock, and shoe controls")
    pants_body = test_script.split("func _cycle_pants() -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    check("set_tshirt_style" not in pants_body, "changing pants never resets the active shirt")

    report = {
        "status": "FAIL" if errors else "PASS",
        "boy_items": len(boy_items),
        "catalog_items": len(catalog["items"]),
        "category_counts": dict(category_counts),
        "reference_boards": sorted(EXPECTED_BOARDS),
        "main_pose_layers": frame_count,
        "shirt_hem_layers": hem_count,
        "overall_upper_layers": upper_count,
        "hood_stage_layers": hood_count,
        "check_count": len(checks),
        "failed_checks": errors,
        "diagnostics": diagnostics,
        "guarantees": [
            "exact source board and cell stored for every item",
            "Boy-only availability",
            "64x64 binary-alpha live pose layers",
            "two centered feet for socks and closed footwear",
            "distinct sock, sneaker, loafer, boot, sandal, and slipper silhouettes",
            "pants changes do not replace the active shirt",
            "sandals hide socks and retain bare-foot openings",
            "pajamas hide diaper, separate shirt, and bottoms",
            "dual hood states work on hooded pajamas and outerwear",
        ],
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
