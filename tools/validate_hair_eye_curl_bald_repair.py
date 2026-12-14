#!/usr/bin/env python3
"""Validate the targeted hair repair in the 115-style game build."""

from __future__ import annotations

import hashlib
import importlib.util
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
REPORT_PATH = PROJECT_ROOT / "HAIR_EYES_CURLS_BALD_REPAIR.json"
FACE_GUIDE_REPORT_PATH = PROJECT_ROOT / "HAIR_FACE_GUIDE_BARS_FIX.json"
OUTPUT_PATH = PROJECT_ROOT / "HAIR_EYES_CURLS_BALD_VALIDATION.json"
HAIR_CENTER = (32.5, 13.5)
CANVAS = (43, 64)
VALID_MASK_COLORS = {(0, 0, 0), (255, 255, 255)}


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


RENDERER = load_module(
    "final_hair_repair_renderer",
    PROJECT_ROOT / "tools" / "validate_human_02_11_ear_visibility.py",
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_png(path: Path, mask_only: bool = True) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path}: {image.size}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path}: partial alpha")
    if mask_only:
        array = np.array(image)
        opaque = array[:, :, 3] > 0
        colors = {
            tuple(int(channel) for channel in color)
            for color in np.unique(array[opaque, :3], axis=0)
        }
        if colors - VALID_MASK_COLORS:
            raise AssertionError(f"{path}: {colors}")
    return image


def scene_mask(image: Image.Image, scale_x: float = 1.0) -> np.ndarray:
    source = image.convert("RGBA")
    if scale_x != 1.0:
        source = source.resize(
            (round(source.width * scale_x), source.height),
            Image.Resampling.NEAREST,
        )
    source_mask = np.array(source)[:, :, 3] > 0
    output = np.zeros((64, 64), dtype=bool)
    left = round(HAIR_CENTER[0] - source.width / 2)
    top = round(HAIR_CENTER[1] - source.height / 2)
    for y in range(64):
        source_y = y - top
        if not 0 <= source_y < source.height:
            continue
        x0 = max(0, left)
        x1 = min(64, left + source.width)
        if x0 < x1:
            output[y, x0:x1] = source_mask[source_y, x0 - left : x1 - left]
    return output


def eye_mask() -> np.ndarray:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    RENDERER.MOUTH_RENDERER.add_open_eyes(canvas, (169, 104, 66))
    return np.array(canvas)[:, :, 3] > 0


def mouth_mask() -> np.ndarray:
    skin, detail = RENDERER.MOUTH_RENDERER.load_mouth_layers(23)
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    canvas.alpha_composite(skin, RENDERER.MOUTH_RENDERER.MOUTH_TOP_LEFT)
    canvas.alpha_composite(detail, RENDERER.MOUTH_RENDERER.MOUTH_TOP_LEFT)
    return np.array(canvas)[:, :, 3] > 0


def lower_face_mask() -> np.ndarray:
    """Cover the lower face area where the source head guide cannot remain."""

    head = RENDERER.load_human_head(
        RENDERER.IMPORTED_EAR_CENTERS_FIXED,
        include_ears=False,
    )
    head_mask = np.array(head.convert("RGBA"))[:, :, 3] > 0
    face_core = ndimage.binary_erosion(
        head_mask,
        structure=np.ones((3, 3), dtype=np.uint8),
        iterations=1,
        border_value=0,
    )
    rows = np.indices(face_core.shape)[0]
    return face_core & (rows >= 19) & (rows <= 24)


def one_pixel_interior_black_components(image: Image.Image) -> int:
    array = np.array(image)
    mask = array[:, :, 3] > 0
    boundary = mask & ~ndimage.binary_erosion(
        mask,
        structure=np.ones((3, 3), dtype=np.uint8),
        border_value=0,
    )
    black = mask & np.all(array[:, :, :3] == (0, 0, 0), axis=2)
    labels, count = ndimage.label(
        black & ~boundary,
        structure=np.ones((3, 3), dtype=np.uint8),
    )
    if count == 0:
        return 0
    sizes = np.bincount(labels.ravel())
    return int(sum(1 for size in sizes[1:] if size == 1))


def regular_path(category: str, style: int, layer: str) -> Path:
    suffix = {"front": "front", "rear": "rear", "back": "back"}[layer]
    folder = {"front": "front_layer", "rear": "rear_layer", "back": "back_view"}[layer]
    return (
        PROJECT_ROOT
        / "assets"
        / "hair"
        / "human_modulate_52"
        / "sprites_43x64"
        / category
        / folder
        / f"human_{category}_style_{style:02d}_{suffix}.png"
    )


def validate_static_res_paths() -> list[str]:
    missing: list[str] = []
    pattern = re.compile(r"res://[^\"'\s)]+")
    for path in PROJECT_ROOT.rglob("*"):
        if not path.is_file() or path.suffix not in {
            ".gd", ".tscn", ".tres", ".godot", ".gdshader"
        }:
            continue
        text = path.read_text(encoding="utf-8", errors="ignore")
        for resource in pattern.findall(text):
            if "%" in resource or "{" in resource or resource.endswith("_"):
                continue
            target = PROJECT_ROOT / resource.removeprefix("res://")
            if not target.exists():
                missing.append(f"{path.relative_to(PROJECT_ROOT)} -> {resource}")
    return sorted(set(missing))


def main() -> None:
    report = json.loads(REPORT_PATH.read_text(encoding="utf-8"))
    face_report = json.loads(FACE_GUIDE_REPORT_PATH.read_text(encoding="utf-8"))
    face_records = {
        str(record["path"]): record for record in face_report["records"]
    }
    eyes = eye_mask()
    mouth = mouth_mask()
    lower_face = lower_face_mask()
    checked = 0
    for record in report["regular_records"]:
        category = str(record["category"])
        style = int(record["style"])
        if record["front_changed"]:
            path = regular_path(category, style, "front")
            image = load_png(path)
            mask = scene_mask(image)
            if np.count_nonzero(mask & eyes):
                raise AssertionError(f"Eye covered: {category} {style:02d}")
            if np.count_nonzero(mask & mouth):
                raise AssertionError(f"Mouth covered: {category} {style:02d}")
            relative_path = str(path.relative_to(PROJECT_ROOT))
            face_record = face_records.get(relative_path)
            expected_hash = (
                str(face_record["sha256_after"])
                if face_record is not None
                else str(record["front_sha256_after"])
            )
            if sha256(path) != expected_hash:
                raise AssertionError(f"Front hash mismatch: {path}")
            if face_record is not None and np.count_nonzero(mask & lower_face):
                raise AssertionError(
                    f"Lower face guide remains: {category} {style:02d}"
                )
            if category in {"curly", "coily"}:
                if one_pixel_interior_black_components(image):
                    raise AssertionError(f"Orphan black dot: {category} {style:02d}")
            checked += 1
        for layer in ("rear", "back"):
            if not record[f"{layer}_changed"]:
                continue
            path = regular_path(category, style, layer)
            image = load_png(path)
            if sha256(path) != record[f"{layer}_sha256_after"]:
                raise AssertionError(f"{layer} hash mismatch: {path}")
            if one_pixel_interior_black_components(image):
                raise AssertionError(f"Orphan black dot: {path}")
            if not record[f"{layer}_silhouette_preserved"]:
                raise AssertionError(f"{layer} silhouette changed: {path}")
            checked += 1

    medium = report["medium_curly_01"]
    medium_path = PROJECT_ROOT / medium["path"]
    medium_image = load_png(medium_path)
    medium_relative = str(medium_path.relative_to(PROJECT_ROOT))
    medium_face_record = face_records.get(medium_relative)
    medium_expected_hash = (
        str(medium_face_record["sha256_after"])
        if medium_face_record is not None
        else str(medium["sha256_after"])
    )
    if sha256(medium_path) != medium_expected_hash:
        raise AssertionError("Medium Curly 01 hash mismatch")
    if np.count_nonzero(scene_mask(medium_image) & eyes):
        raise AssertionError("Medium Curly 01 covers an eye")
    if medium["enclosed_bald_holes_after"] != 0:
        raise AssertionError("Medium Curly 01 enclosed bald hole")
    if np.count_nonzero(scene_mask(medium_image) & lower_face):
        raise AssertionError("Medium Curly 01 lower face guide remains")
    checked += 1

    for record in report["classic_records"]:
        style = int(record["style"])
        path = (
            PROJECT_ROOT / "assets" / "hair" / "hair_style_01_front.png"
            if style == 1
            else PROJECT_ROOT
            / "assets"
            / "hair"
            / "human_visible_fit_v2"
            / "front_layer"
            / f"human_hair_style_{style:02d}_front_v2.png"
        )
        load_png(path, mask_only=False)
        if sha256(path) != record["sha256_after"]:
            raise AssertionError(f"Classic hash mismatch: {style:02d}")
        if record["upper_scalp_gap_after"] != 0:
            raise AssertionError(f"Classic scalp gap: {style:02d}")
        checked += 1

    expected_counts = {"coily": 14, "curly": 14, "wavy": 12, "straight": 12}
    for category, count in expected_counts.items():
        for style in range(1, count + 1):
            for layer in ("front", "rear", "back"):
                load_png(regular_path(category, style, layer))

    player_script = (PROJECT_ROOT / "scripts" / "player_character.gd").read_text(
        encoding="utf-8"
    )
    for required in (
        "@export_range(0, 114, 1) var human_hair_style_index",
        "const HUMAN_HAIR_STYLE_COUNT: int",
        "const HUMAN_MEDIUM_HAIR_STYLE_COUNT: int = 52",
        '"coily",\n\t"curly",\n\t"wavy",\n\t"straight",',
    ):
        if required not in player_script:
            raise AssertionError(f"Missing 115-style wiring: {required}")

    missing_resources = validate_static_res_paths()
    if missing_resources:
        raise AssertionError("Missing resources:\n" + "\n".join(missing_resources))

    result = {
        "passed": True,
        "targeted_files_checked": checked,
        "regular_styles_checked": 52,
        "medium_styles_still_present": 52,
        "human_styles_wired": 115,
        "eye_overlap_in_targeted_fronts": 0,
        "mouth_overlap_in_targeted_fronts": 0,
        "lower_face_guide_overlap_in_targeted_fronts": 0,
        "orphan_one_pixel_curl_dots": 0,
        "missing_static_resources": 0,
    }
    OUTPUT_PATH.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
