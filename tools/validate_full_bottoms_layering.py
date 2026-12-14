#!/usr/bin/env python3
"""Validate and visually prove the full bottoms/layering repair pass."""

from __future__ import annotations

import io
import json
import math
import zipfile
from collections import Counter, deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
UPLOAD_ROOT = ROOT.parents[2] / "upload"
CATALOG_PATH = ROOT / "assets/clothing/modular/catalog.json"
PREVIEW_ROOT = ROOT / "previews/full_bottoms_layering"
REPORT_PATH = ROOT / "FULL_BOTTOMS_LAYERING_VALIDATION.json"
POSES = [
    "00_walk_left", "01_walk_center", "02_walk_right", "03_overstep",
    "04_stumble", "05_kneel", "06_catch", "07_fallen",
]
VIEWS = ("front", "back")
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
}
BOTTOM_CATEGORIES = {"pants", "jeans", "shorts", "skirts", "overalls"}
FOOT_BOXES = {
    "00_walk_left": [(23, 49, 32, 55), (34, 48, 44, 62)],
    "01_walk_center": [(23, 52, 32, 62), (34, 49, 41, 58)],
    "02_walk_right": [(23, 53, 31, 62), (33, 49, 41, 56)],
    "03_overstep": [(13, 49, 25, 62), (29, 48, 39, 56)],
    "04_stumble": [(12, 51, 25, 59), (27, 52, 37, 62)],
    "05_kneel": [(13, 54, 24, 62), (26, 54, 38, 62)],
    "06_catch": [(14, 54, 23, 62), (26, 54, 35, 62)],
    "07_fallen": [(16, 55, 26, 62), (36, 55, 46, 62)],
}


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


def alpha_is_binary(image: Image.Image) -> bool:
    return set(image.getchannel("A").get_flattened_data()).issubset({0, 255})


def reference_image(item: dict, zip_cache: dict[str, zipfile.ZipFile]) -> Image.Image:
    source = str(item["source_reference"])
    source_path = UPLOAD_ROOT / source
    member = str(item.get("source_member", ""))
    if member:
        archive = zip_cache.setdefault(source, zipfile.ZipFile(source_path))
        return Image.open(io.BytesIO(archive.read(member))).convert("RGB")
    return Image.open(source_path).convert("RGB")


def reference_crop(item: dict, zip_cache: dict[str, zipfile.ZipFile]) -> Image.Image:
    board = reference_image(item, zip_cache)
    cell = item["reference_cell"]
    column, row = int(cell["column"]), int(cell["row"])
    cell_w, cell_h = board.width / 4, board.height / 3
    left = round((column - 1) * cell_w)
    top = round((row - 1) * cell_h)
    right = round(column * cell_w)
    bottom = round(row * cell_h)
    return board.crop((left, top, right, bottom))


def framed_sprite(layers: list[Path], scale: int = 2) -> Image.Image:
    frame = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    for path in layers:
        if path.exists():
            frame.alpha_composite(Image.open(path).convert("RGBA"))
    frame = frame.resize((64 * scale, 64 * scale), Image.Resampling.NEAREST)
    panel = Image.new("RGB", frame.size, (7, 17, 31))
    panel.paste(frame.convert("RGB"), mask=frame.getchannel("A"))
    return panel


def draw_text(draw: ImageDraw.ImageDraw, xy: tuple[int, int], text: str, color=(255, 255, 255)) -> None:
    draw.text(xy, text, font=ImageFont.load_default(), fill=color)


def make_reference_proof(bottoms: list[dict]) -> Path:
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    columns, panel_w, panel_h = 4, 334, 178
    rows = math.ceil(len(bottoms) / columns)
    sheet = Image.new("RGB", (columns * panel_w, rows * panel_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    zip_cache: dict[str, zipfile.ZipFile] = {}
    try:
        for index, item in enumerate(bottoms):
            px, py = (index % columns) * panel_w, (index // columns) * panel_h
            crop = reference_crop(item, zip_cache).resize((146, 146), Image.Resampling.LANCZOS)
            item_root = ROOT / "assets/clothing/modular" / item["id"]
            layers = [item_root / "front/01_walk_center.png"]
            if item.get("has_upper_layer"):
                layers.append(item_root / "upper/front/01_walk_center.png")
            sprite = framed_sprite(layers, 2)
            sheet.paste(crop, (px + 4, py + 28))
            sheet.paste(sprite, (px + 194, py + 28))
            draw_text(draw, (px + 4, py + 4), f"{item['id']}  {item['label']}", (255, 208, 68))
            draw_text(draw, (px + 4, py + 16), "REFERENCE", (129, 222, 235))
            draw_text(draw, (px + 194, py + 16), "IN-GAME 64x64", (129, 222, 235))
    finally:
        for archive in zip_cache.values():
            archive.close()
    output = PREVIEW_ROOT / "all_72_bottoms_reference_vs_game.png"
    sheet.save(output, optimize=True)
    return output


def layered_paths(item: dict, tshirt: str, view: str, pose: str) -> list[Path]:
    paths = [ROOT / "assets/animations/toddler_walk_fall" / f"{pose}.png"]
    item_root = ROOT / "assets/clothing/modular" / item["id"]
    paths.append(item_root / view / f"{pose}.png")
    shirt_root = ROOT / "assets/clothing/tshirts" / tshirt
    paths.append(shirt_root / view / f"{pose}.png")
    profile = item["shirt_overlap_profile"]
    if profile == "waist_1px":
        paths.append(shirt_root / "hem_1" / view / f"{pose}.png")
    elif profile == "waist_2px":
        paths.append(shirt_root / "hem_2" / view / f"{pose}.png")
    if item.get("has_upper_layer"):
        paths.append(item_root / "upper" / view / f"{pose}.png")
    return paths


def make_layering_proof(bottoms: list[dict]) -> Path:
    representatives = [
        next(item for item in bottoms if item["id"] == "gp03_olive_cargo"),
        next(item for item in bottoms if item["id"] == "gj07_heart_patch"),
        next(item for item in bottoms if item["id"] == "gsh09_mint_watermelon"),
        next(item for item in bottoms if item["id"] == "gsk02_purple_tiered_bow"),
        next(item for item in bottoms if item["id"] == "gov04_lavender_daisy"),
        next(item for item in bottoms if item["id"] == "gwo02_brown_cargo"),
    ]
    tshirts = ["01_red", "02_blue_star", "04_pink_heart", "05_yellow", "06_white_blue_stripes", "11_green_raglan"]
    scale, label_w, row_h = 2, 246, 140
    sheet = Image.new("RGB", (label_w + len(POSES) * 64 * scale, len(representatives) * 2 * row_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for item_index, item in enumerate(representatives):
        for view_index, view in enumerate(VIEWS):
            row = item_index * 2 + view_index
            y = row * row_h
            draw_text(draw, (8, y + 10), f"{item['id']}  {view.upper()}", (255, 208, 68))
            draw_text(draw, (8, y + 23), item["shirt_overlap_profile"], (129, 222, 235))
            draw_text(draw, (8, y + 36), "8 live walk/fall poses")
            for pose_index, pose in enumerate(POSES):
                sprite = framed_sprite(layered_paths(item, tshirts[item_index], view, pose), scale)
                sheet.paste(sprite, (label_w + pose_index * 64 * scale, y + 6))
    output = PREVIEW_ROOT / "category_layering_front_back_all_8_poses.png"
    sheet.save(output, optimize=True)
    return output


def make_sock_proof(socks: list[dict]) -> Path:
    scale, label_w, row_h = 2, 190, 136
    sheet = Image.new("RGB", (label_w + len(POSES) * 64 * scale, len(socks) * row_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for row, item in enumerate(socks):
        y = row * row_h
        draw_text(draw, (8, y + 10), item["id"], (255, 208, 68))
        draw_text(draw, (8, y + 23), item["label"][:27], (129, 222, 235))
        draw_text(draw, (8, y + 36), "2 centered feet / pose")
        for column, pose in enumerate(POSES):
            sprite = framed_sprite([
                ROOT / "assets/animations/toddler_walk_fall" / f"{pose}.png",
                ROOT / "assets/clothing/modular" / item["id"] / "front" / f"{pose}.png",
            ], scale)
            sheet.paste(sprite, (label_w + column * 64 * scale, y + 4))
    output = PREVIEW_ROOT / "sock_alignment_all_15_styles_all_8_poses.png"
    sheet.save(output, optimize=True)
    return output


def make_outerwear_back_proof() -> Path:
    manifest = json.loads((ROOT / "assets/clothing/seasonal/manifest.json").read_text(encoding="utf-8"))
    rows = [item for item in manifest["outfits"] if item.get("kind") in {"spring_coat_dress", "winter_coat", "raincoat"}]
    columns, panel_w, panel_h = 6, 160, 150
    sheet = Image.new("RGB", (columns * panel_w, math.ceil(len(rows) / columns) * panel_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for index, item in enumerate(rows):
        px, py = (index % columns) * panel_w, (index // columns) * panel_h
        sprite = framed_sprite([
            ROOT / "assets/animations/toddler_walk_fall/01_walk_center.png",
            ROOT / "assets/clothing/seasonal" / item["id"] / "back/01_walk_center.png",
        ], 2)
        sheet.paste(sprite, (px + 16, py + 20))
        draw_text(draw, (px + 4, py + 4), item["id"], (255, 208, 68))
    output = PREVIEW_ROOT / "outerwear_back_coverage_all_23.png"
    sheet.save(output, optimize=True)
    return output


def refresh_reference_index(catalog: dict) -> int:
    path = ROOT / "CLOTHING_FIDELITY_REFERENCE_INDEX.json"
    existing = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {"entries": []}
    modular_ids = {item["id"] for item in catalog["items"]}
    retained = [entry for entry in existing.get("entries", []) if entry.get("id") not in modular_ids]
    modular_entries = []
    for item in catalog["items"]:
        entry = {
            "id": item["id"],
            "category": item["category"],
            "reference_files": [item["source_reference"]],
            "features": item.get("reference_features", [item.get("reference_feature", item["label"])]),
        }
        if item.get("source_member"):
            entry["reference_member"] = item["source_member"]
        if item.get("reference_cell"):
            entry["reference_cell"] = item["reference_cell"]
        if item.get("reference_collection"):
            entry["reference_collection"] = item["reference_collection"]
        if item.get("reference_section"):
            entry["reference_section"] = item["reference_section"]
        modular_entries.append(entry)
    updated = {
        "rule": "Every active item maps to its supplied board/cell or approved manifest; bottom construction features are explicit",
        "entries": retained + modular_entries,
        "entry_count": len(retained) + len(modular_entries),
        "boy_collection_count": sum(
            entry.get("reference_collection") == "boy"
            for entry in modular_entries
        ),
    }
    path.write_text(json.dumps(updated, indent=2) + "\n", encoding="utf-8")
    return len(updated["entries"])


def validate() -> dict:
    errors: list[str] = []
    checks = 0

    def check(condition: bool, message: str) -> None:
        nonlocal checks
        checks += 1
        if not condition:
            errors.append(message)

    catalog = json.loads(CATALOG_PATH.read_text(encoding="utf-8"))
    items = catalog["items"]
    counts = Counter(item["category"] for item in items)
    bottoms = [item for item in items if item["category"] in BOTTOM_CATEGORIES]
    socks = [item for item in items if item["category"] == "socks"]
    check(len(items) == 433, "catalog contains 191 prior and 242 boy-reference modular items")
    check(
        all(counts[category] == expected for category, expected in EXPECTED_COUNTS.items()),
        "all original bottom, sock, and footwear category counts remain intact",
    )
    check(len(bottoms) == 72, "all 72 girl bottom references are installed")
    check(all(item.get("allowed_genders") == ["Girl"] for item in bottoms), "all requested bottoms remain girl-only")
    check(all(len(item.get("reference_features", [])) >= 3 for item in bottoms), "every bottom records at least three reference-specific construction details")

    source_failures: list[str] = []
    resource_failures: list[str] = []
    frame_failures: list[str] = []
    detail_failures: list[str] = []
    upper_failures: list[str] = []
    sock_failures: list[str] = []
    silhouette_failures: list[str] = []
    zip_cache: dict[str, zipfile.ZipFile] = {}
    main_frames = 0
    upper_frames = 0
    try:
        for item in bottoms:
            source = UPLOAD_ROOT / item["source_reference"]
            if not source.exists():
                source_failures.append(f"{item['id']}: {source.name}")
            elif item.get("source_member"):
                archive = zip_cache.setdefault(source.name, zipfile.ZipFile(source))
                if item["source_member"] not in archive.namelist():
                    source_failures.append(f"{item['id']}: {item['source_member']}")
            expected_profile = (
                "overall_split" if item.get("has_upper_layer")
                else "waist_1px" if item["category"] in {"shorts", "skirts"}
                else "waist_2px"
            )
            check(item.get("shirt_overlap_profile") == expected_profile, f"{item['id']} uses its category-specific overlap profile")
            item_root = ROOT / "assets/clothing/modular" / item["id"]
            color_union: set[tuple[int, int, int]] = set()
            for view in VIEWS:
                resource = item_root / f"{view}_frames.tres"
                if not resource.exists():
                    resource_failures.append(str(resource.relative_to(ROOT)))
                for pose in POSES:
                    path = item_root / view / f"{pose}.png"
                    if not path.exists():
                        frame_failures.append(str(path.relative_to(ROOT)))
                        continue
                    image = Image.open(path).convert("RGBA")
                    main_frames += 1
                    if image.size != (64, 64) or not alpha_is_binary(image) or image.getbbox() is None:
                        frame_failures.append(str(path.relative_to(ROOT)))
                    color_union.update(pixel[:3] for pixel in image.get_flattened_data() if pixel[3])
                    bbox = image.getbbox()
                    if bbox and view == "front" and pose == "01_walk_center":
                        height = bbox[3] - bbox[1]
                        if item["category"] in {"pants", "jeans"} and height < 18:
                            silhouette_failures.append(item["id"])
                        if item["category"] == "shorts" and height > 16:
                            silhouette_failures.append(item["id"])
                        if item["category"] == "skirts" and not 13 <= height <= 20:
                            silhouette_failures.append(item["id"])
            if len(color_union) < 3:
                detail_failures.append(item["id"])
            if item.get("has_upper_layer"):
                for view in VIEWS:
                    resource = item_root / "upper" / f"{view}_frames.tres"
                    if not resource.exists():
                        upper_failures.append(str(resource.relative_to(ROOT)))
                    for pose in POSES:
                        path = item_root / "upper" / view / f"{pose}.png"
                        if not path.exists():
                            upper_failures.append(str(path.relative_to(ROOT)))
                            continue
                        image = Image.open(path).convert("RGBA")
                        upper_frames += 1
                        if image.size != (64, 64) or image.getbbox() is None or not alpha_is_binary(image):
                            upper_failures.append(str(path.relative_to(ROOT)))

        for item in socks:
            for view in VIEWS:
                for pose in POSES:
                    path = ROOT / "assets/clothing/modular" / item["id"] / view / f"{pose}.png"
                    image = Image.open(path).convert("RGBA")
                    parts = components(image.getchannel("A"))
                    if len(parts) != 2:
                        sock_failures.append(f"{item['id']}/{view}/{pose}: {len(parts)} parts")
                        continue
                    centers = sorted((sum(x for x, _ in part) / len(part), sum(y for _, y in part) / len(part)) for part in parts)
                    boxes = sorted(FOOT_BOXES[pose])
                    for (cx, cy), (x0, y0, x1, y1) in zip(centers, boxes):
                        if not (x0 <= cx <= x1 and y0 <= cy <= y1):
                            sock_failures.append(f"{item['id']}/{view}/{pose}: centroid {cx:.1f},{cy:.1f}")
    finally:
        for archive in zip_cache.values():
            archive.close()

    check(main_frames == 1152, "all 1,152 main bottom pose layers are valid")
    check(upper_frames == 400, "all 400 split bib/strap overlay layers are valid")
    check(not source_failures, "every bottom maps to an available reference board and cell")
    check(not resource_failures, "every bottom has front/back SpriteFrames resources")
    check(not frame_failures, "every bottom frame is nonempty 64x64 hard-alpha pixel art")
    check(not detail_failures, "every bottom uses outline plus at least two garment/detail colors")
    check(not upper_failures, "every overall/suspender item has complete upper overlays")
    check(not silhouette_failures, "pants, shorts, and skirts keep distinct category lengths")
    check(not sock_failures, "all 240 sock pose layers stay centered as two separate feet")

    tshirt_manifest = json.loads((ROOT / "assets/clothing/tshirts/manifest.json").read_text(encoding="utf-8"))
    hem_failures: list[str] = []
    back_failures: list[str] = []
    hem_frames = 0
    for design in tshirt_manifest["designs"]:
        root = ROOT / "assets/clothing/tshirts" / design["id"]
        for view in VIEWS:
            for depth in (1, 2):
                resource = root / f"hem_{depth}" / f"{view}_frames.tres"
                if not resource.exists():
                    hem_failures.append(str(resource.relative_to(ROOT)))
                for pose in POSES:
                    path = root / f"hem_{depth}" / view / f"{pose}.png"
                    if not path.exists():
                        hem_failures.append(str(path.relative_to(ROOT)))
                        continue
                    image = Image.open(path).convert("RGBA")
                    hem_frames += 1
                    bbox = image.getbbox()
                    if bbox is None or bbox[3] - bbox[1] != depth:
                        hem_failures.append(str(path.relative_to(ROOT)))
            for pose in POSES:
                shirt = Image.open(root / view / f"{pose}.png").convert("RGBA")
                pants = Image.open(ROOT / "assets/clothing/modular/gp01_navy_drawstring" / view / f"{pose}.png").convert("RGBA")
                waist = pants.getbbox()[1]
                if view == "back" and not any(shirt.getpixel((x, waist - 1))[3] for x in range(64)):
                    back_failures.append(f"{design['id']}/{pose}")
    check(hem_frames == 384 and not hem_failures, "all 384 one/two-pixel shirt hem overlays are complete")
    check(not back_failures, "all T-shirt backs reach the live waistband in every pose")

    scene = (ROOT / "scenes/player_character.tscn").read_text(encoding="utf-8")
    order = ["DiaperBase", "SocksLayer", "BottomsLayer", "ShirtLayer", "ShirtHemLayer", "OverallTopLayer", "FootwearLayer", "OnePieceLayer", "OuterwearLayer"]
    offsets = [scene.index(f'[node name="{name}"') for name in order]
    check(offsets == sorted(offsets), "scene order supports bottom-under-shirt and bib-over-shirt layering")
    equipment = (ROOT / "scripts/clothing_equipment.gd").read_text(encoding="utf-8")
    player = (ROOT / "scripts/player_character.gd").read_text(encoding="utf-8")
    test = (ROOT / "scripts/player_test.gd").read_text(encoding="utf-8")
    for token in ("_refresh_auxiliary_frames", "shirt_overlap_profile", "upper_front_frames", "overall_top_front"):
        check(token in equipment, f"runtime equipment implements {token}")
    check("hem_frame_sets" in player, "T-shirt equipment publishes category-specific hem resources")
    cycle_body = test.split("func _cycle_pants() -> void:", 1)[1].split("\n\nfunc ", 1)[0]
    check('next_modular_clothing_item", "bottoms")' in cycle_body and '", "pants")' not in cycle_body, "test room cycles the complete bottom set")
    check("set_tshirt_style" not in cycle_body, "changing bottoms never resets the active top")

    outerwear_manifest = json.loads((ROOT / "assets/clothing/seasonal/manifest.json").read_text(encoding="utf-8"))
    outerwear = [item for item in outerwear_manifest["outfits"] if item.get("kind") in {"spring_coat_dress", "winter_coat", "raincoat"}]
    check(len(outerwear) == 23 and all(item.get("back_coverage_repair") for item in outerwear), "all 23 coat/raincoat backs record construction coverage repair")

    reference_entries = refresh_reference_index(catalog)
    proof_paths = [
        make_reference_proof(bottoms),
        make_layering_proof(bottoms),
        make_sock_proof(socks),
        make_outerwear_back_proof(),
    ]
    report = {
        "status": "FAIL" if errors else "PASS",
        "check_count": checks,
        "catalog_items": len(items),
        "category_counts": dict(counts),
        "bottom_items": len(bottoms),
        "main_bottom_frames": main_frames,
        "upper_overlay_frames": upper_frames,
        "shirt_hem_overlay_frames": hem_frames,
        "sock_alignment_frames": len(socks) * 16,
        "reference_index_entries": reference_entries,
        "proofs": [path.relative_to(ROOT).as_posix() for path in proof_paths],
        "failed_checks": errors,
        "diagnostics": {
            "source_failures": source_failures,
            "resource_failures": resource_failures,
            "frame_failures": frame_failures,
            "detail_failures": detail_failures,
            "upper_failures": upper_failures,
            "silhouette_failures": sorted(set(silhouette_failures)),
            "sock_failures": sock_failures,
            "hem_failures": hem_failures,
            "back_failures": back_failures,
        },
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    report = validate()
    print(json.dumps(report, indent=2))
    return 1 if report["status"] == "FAIL" else 0


if __name__ == "__main__":
    raise SystemExit(main())
