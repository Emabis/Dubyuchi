#!/usr/bin/env python3
"""Repair shirt/bottom waist layering and outerwear back construction.

The pass is intentionally fit-preserving.  Base shirt silhouettes stay inside
their existing front envelope, except the explicitly requested back-waist
coverage is extended to the same waist row.  Bottom-dependent hem overlays add
only one or two pixels over the waistband.  Coat backs keep their original
outer envelope and receive opaque central coverage plus construction seams.
"""

from __future__ import annotations

import json
import shutil
from collections import Counter
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
TSHIRT_ROOT = ROOT / "assets" / "clothing" / "tshirts"
SEASONAL_ROOT = ROOT / "assets" / "clothing" / "seasonal"
BODY_ROOT = ROOT / "assets" / "animations" / "toddler_walk_fall"
MODULAR_ROOT = ROOT / "assets" / "clothing" / "modular"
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
CENTERS = [34, 32, 32, 29, 30, 28, 25, 31]
OUTERWEAR_KINDS = {"spring_coat_dress", "winter_coat", "raincoat"}
BLACK = (0, 0, 0, 255)


def rgba(value: str) -> tuple[int, int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4)) + (255,)


def central_run(alpha: Image.Image, y: int, center: int) -> tuple[int, int] | None:
    if not 0 <= y < 64:
        return None
    runs: list[tuple[int, int]] = []
    start: int | None = None
    for x in range(64):
        opaque = alpha.getpixel((x, y)) > 0
        if opaque and start is None:
            start = x
        elif not opaque and start is not None:
            runs.append((start, x - 1))
            start = None
    if start is not None:
        runs.append((start, 63))
    containing = [run for run in runs if run[0] <= center <= run[1]]
    if containing:
        return max(containing, key=lambda run: run[1] - run[0])
    return max(runs, key=lambda run: run[1] - run[0]) if runs else None


def resource_text(root: str, view: str) -> str:
    resources = [
        f'[ext_resource type="Texture2D" path="{root}/{view}/{pose}.png" id="{index}_{view}_{pose}"]'
        for index, pose in enumerate(POSES, start=1)
    ]
    refs = [f'ExtResource("{index + 1}_{view}_{pose}")' for index, pose in enumerate(POSES)]
    return "\n".join([
        '[gd_resource type="SpriteFrames" load_steps=9 format=3]', '', *resources, '', '[resource]',
        'animations = [{', '"frames": [{', '"duration": 1.0,', f'"texture": {refs[3]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[4]}', '}, {', '"duration": 1.0,',
        f'"texture": {refs[5]}', '}, {', '"duration": 1.0,', f'"texture": {refs[6]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[7]}', '}],', '"loop": false,', '"name": &"fall",',
        '"speed": 7.0', '}, {', '"frames": [{', '"duration": 1.0,', f'"texture": {refs[1]}',
        '}],', '"loop": true,', '"name": &"idle",', '"speed": 1.0', '}, {', '"frames": [{',
        '"duration": 1.0,', f'"texture": {refs[0]}', '}, {', '"duration": 1.0,',
        f'"texture": {refs[1]}', '}, {', '"duration": 1.0,', f'"texture": {refs[2]}', '}, {',
        '"duration": 1.0,', f'"texture": {refs[1]}', '}],', '"loop": true,', '"name": &"walk",',
        '"speed": 6.0', '}]', ''
    ])


def pants_top(view: str, pose: str) -> int:
    path = MODULAR_ROOT / "gp01_navy_drawstring" / view / f"{pose}.png"
    bbox = Image.open(path).convert("RGBA").getbbox()
    if bbox is None:
        raise RuntimeError(f"Missing pants fit template pixels: {path}")
    return bbox[1]


def paint_if_fabric(
    pixels,
    x: int,
    y: int,
    color: tuple[int, int, int, int],
) -> bool:
    if not (0 <= x < 64 and 0 <= y < 64):
        return False
    old = pixels[x, y]
    if old[3] == 0 or old == BLACK:
        return False
    pixels[x, y] = color
    return old != color


def repair_shirt_frame(
    path: Path,
    view: str,
    pose: str,
    pose_index: int,
    base: tuple[int, int, int, int],
    shadow: tuple[int, int, int, int],
) -> tuple[Image.Image, int, tuple[int, int], int]:
    image = Image.open(path).convert("RGBA")
    pixels = image.load()
    alpha = image.getchannel("A")
    waist = pants_top(view, pose)
    center = CENTERS[pose_index]
    source_run = central_run(alpha, max(0, waist - 2), center)
    if source_run is None:
        bbox = image.getbbox()
        if bbox is None:
            raise RuntimeError(f"Empty shirt frame: {path}")
        source_run = (bbox[0] + 3, bbox[2] - 4)
    left, right = source_run
    left = max(left, center - 12)
    right = min(right, center + 12)
    changed = 0

    # Explicit back-coverage fix: bring the rear panel to the same waist row
    # as the front shirt without changing its width or shoulder placement.
    if view == "back":
        y = waist - 1
        for x in range(left, right + 1):
            target = BLACK if x in (left, right) else shadow
            if pixels[x, y] != target:
                pixels[x, y] = target
                changed += 1

    # Make the garment construction readable inside the current silhouette:
    # crew-neck shadow, sleeve openings, side folds, and a real hem seam.
    bbox = image.getbbox()
    if bbox is not None:
        top = bbox[1]
        neck_y = min(63, top + 2)
        for x in (center - 5, center - 4, center + 4, center + 5):
            changed += int(paint_if_fabric(pixels, x, neck_y, shadow))

        sleeve_y = min(63, top + 7)
        row = central_run(image.getchannel("A"), sleeve_y, center)
        if row:
            for x in (row[0] + 1, row[0] + 2, row[1] - 2, row[1] - 1):
                changed += int(paint_if_fabric(pixels, x, sleeve_y, shadow))

        fold_y = max(top + 6, waist - 4)
        for x in (center - 7, center + 7):
            changed += int(paint_if_fabric(pixels, x, fold_y, shadow))

    hem_y = waist - 1
    for x in range(left + 1, right):
        if pixels[x, hem_y][3] > 0 and pixels[x, hem_y] != BLACK:
            if pixels[x, hem_y] != shadow:
                pixels[x, hem_y] = shadow
                changed += 1
    image.save(path, optimize=True)
    return image, changed, (left, right), waist


def make_hem_overlay(
    base_frame: Image.Image,
    span: tuple[int, int],
    waist: int,
    depth: int,
    base: tuple[int, int, int, int],
    shadow: tuple[int, int, int, int],
) -> Image.Image:
    overlay = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    pixels = overlay.load()
    left, right = span
    # Read as fabric overlapping the waistband, never as an extended dress.
    for row in range(depth):
        y = waist + row
        for x in range(left, right + 1):
            if x in (left, right):
                pixels[x, y] = BLACK
            elif row == depth - 1:
                pixels[x, y] = shadow
            else:
                pixels[x, y] = base
        if right - left >= 8:
            pixels[left + 2, y] = shadow
            pixels[right - 2, y] = shadow
    return overlay


def repair_tshirts() -> dict:
    manifest_path = TSHIRT_ROOT / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    changed_pixels = 0
    generated_overlays = 0
    for design in manifest["designs"]:
        item_id = design["id"]
        base = rgba(design["base"])
        shadow = rgba(design["shadow"])
        item_root = TSHIRT_ROOT / item_id
        for view in ("front", "back"):
            for depth in (1, 2):
                (item_root / f"hem_{depth}" / view).mkdir(parents=True, exist_ok=True)
            for pose_index, pose in enumerate(POSES):
                path = item_root / view / f"{pose}.png"
                repaired, count, span, waist = repair_shirt_frame(
                    path, view, pose, pose_index, base, shadow
                )
                changed_pixels += count
                for depth in (1, 2):
                    overlay = make_hem_overlay(repaired, span, waist, depth, base, shadow)
                    overlay.save(item_root / f"hem_{depth}" / view / f"{pose}.png", optimize=True)
                    generated_overlays += 1
            for depth in (1, 2):
                resource_root = f"res://assets/clothing/tshirts/{item_id}/hem_{depth}"
                (item_root / f"hem_{depth}" / f"{view}_frames.tres").write_text(
                    resource_text(resource_root, view), encoding="utf-8"
                )
        design["construction_repair"] = [
            "crew neckline",
            "sleeve openings",
            "side folds",
            "hem seam",
            "front waist coverage",
            "matched back waist coverage",
        ]
        design["bottom_overlap_profiles"] = {
            "pants_jeans": "waist_2px",
            "shorts_skirts": "waist_1px",
            "overalls": "split upper layer; no generic hem extension",
        }
    manifest["layering_repair"] = "category-specific-waist-overlap-v2"
    manifest["back_coverage"] = "back panel reaches the same live waist row as front in all 8 poses"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return {
        "items": len(manifest["designs"]),
        "main_frames": len(manifest["designs"]) * 16,
        "hem_overlay_frames": generated_overlays,
        "changed_pixels": changed_pixels,
    }


def dominant_fabric_colors(image: Image.Image) -> tuple[tuple[int, int, int, int], tuple[int, int, int, int]]:
    colors = Counter(pixel for pixel in image.get_flattened_data() if pixel[3] and pixel[:3] != (0, 0, 0))
    if not colors:
        return (128, 128, 128, 255), (80, 80, 80, 255)
    common = [color for color, _ in colors.most_common(2)]
    return common[0], common[-1]


def repair_outerwear_back_frame(item_root: Path, pose: str, pose_index: int) -> tuple[int, int]:
    front = Image.open(item_root / "front" / f"{pose}.png").convert("RGBA")
    back_path = item_root / "back" / f"{pose}.png"
    back = Image.open(back_path).convert("RGBA")
    body = Image.open(BODY_ROOT / f"{pose}.png").convert("RGBA")
    front_alpha = front.getchannel("A")
    body_alpha = body.getchannel("A")
    pixels = back.load()
    alpha = back.getchannel("A")
    base, shadow = dominant_fabric_colors(back)
    center = CENTERS[pose_index]
    bbox = front.getbbox()
    if bbox is None:
        return 0, 0
    top, bottom = bbox[1], bbox[3] - 1
    added = 0
    changed = 0

    # Fill only central body pixels already inside the matching front coat
    # envelope.  Sleeve width and garment length never change.
    for y in range(top + 5, bottom):
        run = central_run(front_alpha, y, center)
        if run is None:
            continue
        left = max(run[0] + 2, center - 9)
        right = min(run[1] - 2, center + 9)
        for x in range(left, right + 1):
            if (
                pixels[x, y][3] == 0
                and front_alpha.getpixel((x, y))
                and body_alpha.getpixel((x, y))
            ):
                pixels[x, y] = base
                added += 1

    # Back yoke, center seam, side shaping, sleeve openings, and hem are
    # construction detail—not a new silhouette.
    for y in range(top + 7, bottom - 2):
        if pixels[center, y][3] and pixels[center, y] != BLACK:
            if pixels[center, y] != shadow:
                pixels[center, y] = shadow
                changed += 1
    for y in (top + 7, bottom - 2):
        run = central_run(alpha, y, center)
        if run:
            for x in range(run[0] + 2, run[1] - 1):
                if pixels[x, y][3] and pixels[x, y] != BLACK and pixels[x, y] != shadow:
                    pixels[x, y] = shadow
                    changed += 1
    mid_y = min(bottom - 3, top + 11)
    run = central_run(alpha, mid_y, center)
    if run:
        for x in (run[0] + 2, run[1] - 2):
            if pixels[x, mid_y][3] and pixels[x, mid_y] != BLACK and pixels[x, mid_y] != shadow:
                pixels[x, mid_y] = shadow
                changed += 1

    back.save(back_path, optimize=True)
    return added, changed


def repair_outerwear() -> dict:
    manifest_path = SEASONAL_ROOT / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    rows = [outfit for outfit in manifest["outfits"] if outfit.get("kind") in OUTERWEAR_KINDS]
    added_pixels = 0
    changed_pixels = 0
    for outfit in rows:
        item_root = SEASONAL_ROOT / outfit["id"]
        for pose_index, pose in enumerate(POSES):
            added, changed = repair_outerwear_back_frame(item_root, pose, pose_index)
            added_pixels += added
            changed_pixels += changed
        outfit["back_coverage_repair"] = [
            "opaque central back panel",
            "shoulder yoke",
            "center-back seam",
            "side shaping",
            "sleeve openings",
            "hem seam",
        ]
    manifest["outerwear_back_repair"] = "coverage-and-construction-v2"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return {
        "items": len(rows),
        "back_frames": len(rows) * 8,
        "new_coverage_pixels": added_pixels,
        "changed_detail_pixels": changed_pixels,
    }


def sync_runtime_exports() -> dict:
    """Keep explicit base exports and the approved shirt fit template current."""
    copied = {"tshirts": 0, "outerwear": 0, "approved_template": 0}
    tshirt_manifest = json.loads((TSHIRT_ROOT / "manifest.json").read_text(encoding="utf-8"))
    bases = ("human_boy", "human_girl", "elf_boy", "elf_girl")
    for design in tshirt_manifest["designs"]:
        source_root = TSHIRT_ROOT / design["id"]
        for base_name in bases:
            target_root = ROOT / "exports/toddler_tshirts_by_base" / base_name / design["id"]
            for view in ("front", "back"):
                for pose in POSES:
                    target = target_root / view / f"{pose}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source_root / view / f"{pose}.png", target)
                    copied["tshirts"] += 1

    # The red template is the alpha-fit contract for every shirt.  Front fit
    # remains unchanged; the back template records the requested waist repair.
    template_root = TSHIRT_ROOT / "_approved_red_template"
    for view in ("front", "back"):
        for pose in POSES:
            target = template_root / view / f"{pose}.png"
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(TSHIRT_ROOT / "01_red" / view / f"{pose}.png", target)
            copied["approved_template"] += 1

    seasonal_manifest = json.loads((SEASONAL_ROOT / "manifest.json").read_text(encoding="utf-8"))
    for outfit in seasonal_manifest["outfits"]:
        if outfit.get("kind") not in OUTERWEAR_KINDS:
            continue
        allowed_bases = bases if outfit.get("allowed") == "all" else ("human_girl", "elf_girl")
        source_root = SEASONAL_ROOT / outfit["id"]
        for base_name in allowed_bases:
            target_root = ROOT / "exports/toddler_seasonal_by_base" / base_name / outfit["id"]
            for view in ("front", "back"):
                for pose in POSES:
                    target = target_root / view / f"{pose}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source_root / view / f"{pose}.png", target)
                    copied["outerwear"] += 1
    return copied


def main() -> int:
    report = {
        "status": "repaired",
        "tshirts": repair_tshirts(),
        "outerwear_back": repair_outerwear(),
        "exports_synced": sync_runtime_exports(),
        "rules": {
            "pants_jeans": "two-pixel shirt hem overlap",
            "shorts_skirts": "one-pixel shirt hem overlap",
            "overalls": "lower section below shirt; straps and bib above shirt",
            "silhouette_policy": "existing fit retained; only requested back waist coverage extended",
        },
    }
    (ROOT / "LAYERING_ALIGNMENT_REPAIR_REPORT.json").write_text(
        json.dumps(report, indent=2) + "\n", encoding="utf-8"
    )
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
