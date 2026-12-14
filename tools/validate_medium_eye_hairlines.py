#!/usr/bin/env python3
"""Validate the repaired Medium bangs against the live Human face."""

from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "human_medium_52"
SPRITE_ROOT = PACK_ROOT / "sprites_43x64" / "medium"
REPORT_PATH = PROJECT_ROOT / "MEDIUM_EYE_HAIRLINES_FIX.json"
CANVAS = (43, 64)
HAIR_CENTER = (32.5, 13.5)
TARGETS = {"straight": 14, "wavy": 14, "curly": 12}
ALLOWED = {(0, 0, 0), (255, 255, 255)}
NEIGHBORS = np.ones((3, 3), dtype=np.uint8)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


RENDERER = load_module(
    "medium_eye_hairline_validator_renderer",
    PROJECT_ROOT / "tools" / "validate_human_02_11_ear_visibility.py",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def paste_centered(
    canvas: Image.Image,
    sprite: Image.Image,
    center: tuple[float, float],
) -> None:
    canvas.alpha_composite(
        sprite,
        (
            round(center[0] - sprite.width / 2),
            round(center[1] - sprite.height / 2),
        ),
    )


def scene_to_texture(scene_mask: np.ndarray) -> np.ndarray:
    texture = np.zeros((CANVAS[1], CANVAS[0]), dtype=bool)
    left = round(HAIR_CENTER[0] - CANVAS[0] / 2)
    top = round(HAIR_CENTER[1] - CANVAS[1] / 2)
    for y in range(CANVAS[1]):
        scene_y = y + top
        if not 0 <= scene_y < scene_mask.shape[0]:
            continue
        for x in range(CANVAS[0]):
            scene_x = x + left
            if 0 <= scene_x < scene_mask.shape[1]:
                texture[y, x] = scene_mask[scene_y, scene_x]
    return texture


def live_masks() -> tuple[np.ndarray, np.ndarray]:
    head = RENDERER.load_human_head(
        RENDERER.IMPORTED_EAR_CENTERS_FIXED,
        include_ears=False,
    )
    head_mask = scene_to_texture(np.array(head)[:, :, 3] > 0)

    eyes = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    RENDERER.MOUTH_RENDERER.add_open_eyes(eyes, (169, 104, 66))
    eye_scene = np.array(eyes)[:, :, 3] > 0
    eye_buffer = ndimage.binary_dilation(
        eye_scene,
        structure=NEIGHBORS,
        iterations=1,
    )
    return head_mask, scene_to_texture(eye_buffer)


HEAD_MASK, EYE_BUFFER = live_masks()
YY, XX = np.indices((CANVAS[1], CANVAS[0]))
FACE_ZONE = HEAD_MASK & (XX >= 7) & (XX <= 35) & (YY >= 24) & (YY <= 42)
FOREHEAD_ZONE = FACE_ZONE & (XX >= 9) & (XX <= 33) & (YY <= 33)


def longest_black_forehead_run(black: np.ndarray) -> int:
    longest = 0
    for y in range(24, 34):
        run = 0
        for occupied in black[y, 9:34]:
            if occupied:
                run += 1
                longest = max(longest, run)
            else:
                run = 0
    return longest


def validate_front(path: Path, expected_hash: str) -> dict[str, int]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: wrong canvas {image.size}")
    if sha256(path) != expected_hash:
        raise AssertionError(f"{path.name}: hash does not match repair report")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")

    array = np.array(image)
    mask = array[:, :, 3] > 0
    palette = {
        tuple(int(channel) for channel in color)
        for color in np.unique(array[mask, :3], axis=0)
    }
    if palette - ALLOWED:
        raise AssertionError(f"{path.name}: invalid palette {palette}")
    if np.count_nonzero(mask & EYE_BUFFER):
        raise AssertionError(f"{path.name}: hair remains in eye clearance")

    boundary = mask & ndimage.binary_dilation(
        ~mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    black = mask & np.all(array[:, :, :3] == (0, 0, 0), axis=2)
    interior_black = black & ~boundary
    upper_one = np.zeros_like(interior_black)
    upper_one[1:] = interior_black[:-1]
    upper_two = np.zeros_like(interior_black)
    upper_two[2:, 1:-1] = (
        interior_black[:-2, :-2]
        | interior_black[:-2, 1:-1]
        | interior_black[:-2, 2:]
    )
    unsupported_ring = (
        black
        & boundary
        & FOREHEAD_ZONE
        & ~(upper_one & upper_two)
    )
    if np.count_nonzero(unsupported_ring):
        raise AssertionError(f"{path.name}: black face-guide ring remains")

    labels, count = ndimage.label(mask, structure=NEIGHBORS)
    face_orphans = 0
    for label_id in range(1, count + 1):
        component = labels == label_id
        size = int(np.count_nonzero(component))
        if size <= 8 and np.count_nonzero(component & FACE_ZONE):
            face_orphans += size
    if face_orphans:
        raise AssertionError(f"{path.name}: {face_orphans} orphan face pixels")

    longest_run = longest_black_forehead_run(black)
    if longest_run > 6:
        raise AssertionError(
            f"{path.name}: {longest_run}-pixel black forehead line remains"
        )
    return {
        "eye_buffer_overlap": 0,
        "unsupported_black_ring": 0,
        "orphan_face_pixels": 0,
        "longest_black_forehead_run": longest_run,
    }


def main() -> None:
    report = json.loads(REPORT_PATH.read_text(encoding="utf-8"))
    records = report.get("records", [])
    expected_keys = {
        (category, style)
        for category, count in TARGETS.items()
        for style in range(1, count + 1)
    }
    report_keys = {
        (str(record["category"]), int(record["style"]))
        for record in records
    }
    if report_keys != expected_keys:
        raise AssertionError("Repair report does not contain exactly 40 targets")

    results = []
    for record in records:
        path = PROJECT_ROOT / str(record["front_path"])
        metrics = validate_front(path, str(record["front_after_sha256"]))
        results.append({
            "category": str(record["category"]),
            "style": int(record["style"]),
            **metrics,
        })

    all_fronts = list(SPRITE_ROOT.glob("*/front_layer/*.png"))
    if len(all_fronts) != 52:
        raise AssertionError(f"Expected 52 Medium fronts, found {len(all_fronts)}")
    coily_fronts = list((SPRITE_ROOT / "coily" / "front_layer").glob("*.png"))
    if len(coily_fronts) != 12:
        raise AssertionError(f"Expected 12 untouched Coily fronts, found {len(coily_fronts)}")

    summary = {
        "passed": True,
        "fronts_checked": len(results),
        "eye_buffer_overlaps": 0,
        "unsupported_black_rings": 0,
        "orphan_face_pixels": 0,
        "maximum_black_forehead_run": max(
            result["longest_black_forehead_run"] for result in results
        ),
        "medium_fronts_present": len(all_fronts),
        "coily_fronts_present": len(coily_fronts),
    }
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
