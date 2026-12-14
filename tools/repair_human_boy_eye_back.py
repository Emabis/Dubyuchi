#!/usr/bin/env python3
"""Repair the exact Human-boy fronts and backs marked by the user.

The first fit pass checked only the outer skull envelope.  It did not detect
hair drawn over the live eyes, exposed pixels in the rear-facing head, or the
large pure-black interior patches produced by the photographic source-sheet
quantization.  This pass changes only the numbered boy sprites listed below.
"""

from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
BOY_ROOT = (
    PROJECT_ROOT
    / "assets"
    / "hair"
    / "human_boy_40"
    / "sprites_43x64"
)
REPORT_PATH = PROJECT_ROOT / "HUMAN_BOY_EYE_BACK_REPAIR.json"
PREVIEW_ROOT = PROJECT_ROOT / "previews" / "human_boy_40_eye_back_fixed"
CANVAS = (43, 64)
TRANSPARENT = np.array((0, 0, 0, 0), dtype=np.uint8)
BLACK = np.array((0, 0, 0, 255), dtype=np.uint8)
GRAY = np.array((150, 150, 150, 255), dtype=np.uint8)
NEIGHBORS = np.ones((3, 3), dtype=bool)

CATEGORIES = ("straight", "wavy", "curly", "coily")
FRONT_TARGETS = {
    "straight": (6, 7),
    "wavy": (2, 3, 5, 6, 7, 8, 9, 10),
    "curly": (3, 5, 6, 7, 8, 10),
    "coily": (2, 3, 4, 5, 6, 7, 8),
}
BACK_TARGETS = {
    "straight": tuple(range(1, 11)),
    "wavy": (2, 3, 4, 5, 6, 8, 9, 10),
    "curly": tuple(range(1, 11)),
    "coily": tuple(range(1, 11)),
}
MASK_PALETTE = {
    (0, 0, 0, 255),
    (150, 150, 150, 255),
    (255, 255, 255, 255),
}


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


LIVE_MASKS = load_module(
    "human_boy_live_masks",
    PROJECT_ROOT / "tools" / "validate_medium_eye_hairlines.py",
)
PREVIEW_BUILDER = load_module(
    "human_boy_preview_builder",
    PROJECT_ROOT / "tools" / "build_human_boy_hair.py",
)
HEAD_MASK = np.asarray(LIVE_MASKS.HEAD_MASK, dtype=bool)
EYE_BUFFER = np.asarray(LIVE_MASKS.EYE_BUFFER, dtype=bool)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sprite_path(category: str, style: int, view: str) -> Path:
    suffix = "front" if view == "front_layer" else "back"
    return (
        BOY_ROOT
        / category
        / view
        / f"human_boy_{category}_style_{style:02d}_{suffix}.png"
    )


def load_sprite(path: Path) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: expected 43x64, got {image.size}")
    array = np.asarray(image, dtype=np.uint8)
    visible = {
        tuple(int(value) for value in pixel)
        for pixel in np.unique(array[array[:, :, 3] > 0], axis=0)
    }
    if visible - MASK_PALETTE:
        raise AssertionError(f"{path.name}: invalid mask colors {visible}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")
    return image


def save_sprite(path: Path, array: np.ndarray) -> None:
    Image.fromarray(array.astype(np.uint8), "RGBA").save(path, optimize=True)
    load_sprite(path)


def alpha_mask(array: np.ndarray) -> np.ndarray:
    return array[:, :, 3] > 0


def interior_mask(mask: np.ndarray) -> np.ndarray:
    boundary = mask & ndimage.binary_dilation(
        ~mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    return mask & ~boundary


def nearest_nonblack_colors(array: np.ndarray) -> np.ndarray:
    visible = alpha_mask(array)
    nonblack = visible & np.any(array[:, :, :3] != 0, axis=2)
    if not np.any(nonblack):
        output = np.empty_like(array)
        output[:] = GRAY
        return output
    _, indices = ndimage.distance_transform_edt(
        ~nonblack,
        return_indices=True,
    )
    return array[indices[0], indices[1]]


def clear_live_eyes(image: Image.Image) -> tuple[np.ndarray, dict[str, int]]:
    array = np.asarray(image, dtype=np.uint8).copy()
    before_mask = alpha_mask(array)
    removed_mask = before_mask & EYE_BUFFER
    eye_overlap_before = int(np.count_nonzero(removed_mask))
    removed = int(np.count_nonzero(removed_mask))
    array[removed_mask] = TRANSPARENT
    # Do not outline the cutout: tracing the eye buffer produces a false pair
    # of black glasses.  The source hairline and strand pixels remain intact
    # everywhere outside the live eye-clearance mask.
    remaining = int(np.count_nonzero(alpha_mask(array) & EYE_BUFFER))
    return array, {
        "eye_overlap_before": eye_overlap_before,
        "hair_pixels_removed": removed,
        "eye_overlap_after": remaining,
    }


def complete_back(image: Image.Image) -> tuple[np.ndarray, dict[str, int]]:
    array = np.asarray(image, dtype=np.uint8).copy()
    before_mask = alpha_mask(array)
    exposed_before = int(np.count_nonzero(HEAD_MASK & ~before_mask))

    # Extend each back with its own nearest gray/white texture pixels.  This
    # keeps the individual wave/curl/highlight map instead of pasting a shared
    # generic cap over every hairstyle.
    nearest = nearest_nonblack_colors(array)
    added = HEAD_MASK & ~before_mask
    array[added] = nearest[added]
    array[added, 3] = 255

    # The shader intentionally keeps pure black pure black.  The first build
    # classified about a quarter of each dark source photo as pure black,
    # creating large black holes.  Pure black belongs only on the one-pixel
    # outside outline; gray carries the visible shadow inside the blond hair.
    filled_mask = alpha_mask(array)
    interior = interior_mask(filled_mask)
    black = filled_mask & np.all(array[:, :, :3] == 0, axis=2)
    black_interior_before = int(np.count_nonzero(black & interior))
    nearest = nearest_nonblack_colors(array)
    array[black & interior] = nearest[black & interior]
    array[black & interior, 3] = 255

    final_mask = alpha_mask(array)
    boundary = final_mask & ndimage.binary_dilation(
        ~final_mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    array[boundary] = BLACK

    final_interior = interior_mask(alpha_mask(array))
    final_black = alpha_mask(array) & np.all(array[:, :, :3] == 0, axis=2)
    exposed_after = int(np.count_nonzero(HEAD_MASK & ~alpha_mask(array)))
    black_interior_after = int(np.count_nonzero(final_black & final_interior))
    return array, {
        "head_pixels_exposed_before": exposed_before,
        "head_pixels_added": int(np.count_nonzero(added)),
        "head_pixels_exposed_after": exposed_after,
        "pure_black_interior_before": black_interior_before,
        "pure_black_interior_after": black_interior_after,
    }


def protected_hashes() -> dict[str, str]:
    protected_roots = (
        PROJECT_ROOT / "assets" / "body_parts",
        PROJECT_ROOT / "assets" / "animations",
        PROJECT_ROOT / "assets" / "eyes",
        PROJECT_ROOT / "assets" / "mouths",
        PROJECT_ROOT / "assets" / "hair" / "human_modulate_52",
        PROJECT_ROOT / "assets" / "hair" / "human_medium_52",
        PROJECT_ROOT / "assets" / "hair" / "human_updo_40",
        PROJECT_ROOT / "assets" / "hair" / "elf_only",
        PROJECT_ROOT / "assets" / "hair" / "elf_medium_31",
        PROJECT_ROOT / "assets" / "hair" / "elf_updo_40",
        PROJECT_ROOT / "scripts",
        PROJECT_ROOT / "scenes",
    )
    return {
        str(path.relative_to(PROJECT_ROOT)): sha256(path)
        for root in protected_roots
        if root.exists()
        for path in sorted(root.rglob("*"))
        if path.is_file()
    }


def unmarked_boy_hashes() -> dict[str, str]:
    targeted = {
        sprite_path(category, style, "front_layer")
        for category, styles in FRONT_TARGETS.items()
        for style in styles
    } | {
        sprite_path(category, style, "back_view")
        for category, styles in BACK_TARGETS.items()
        for style in styles
    }
    return {
        str(path.relative_to(PROJECT_ROOT)): sha256(path)
        for path in sorted(BOY_ROOT.rglob("*.png"))
        if path not in targeted
    }


def render_previews() -> list[str]:
    manifest = json.loads(
        (BOY_ROOT.parent / "manifest.json").read_text(encoding="utf-8")
    )
    PREVIEW_BUILDER.PREVIEW_ROOT = PREVIEW_ROOT
    outputs: list[str] = []
    for category in CATEGORIES:
        records = [
            record
            for record in manifest["records"]
            if record["category"] == category
        ]
        output = PREVIEW_BUILDER.build_preview(category, records)
        outputs.append(str(output.relative_to(PROJECT_ROOT)))
    return outputs


def main() -> None:
    protected_before = protected_hashes()
    unmarked_before = unmarked_boy_hashes()
    front_records: list[dict[str, object]] = []
    back_records: list[dict[str, object]] = []

    for category, styles in FRONT_TARGETS.items():
        for style in styles:
            path = sprite_path(category, style, "front_layer")
            before_hash = sha256(path)
            repaired, metrics = clear_live_eyes(load_sprite(path))
            if metrics["eye_overlap_after"] != 0:
                raise AssertionError(f"{category} {style:02d}: eye still covered")
            save_sprite(path, repaired)
            front_records.append(
                {
                    "category": category,
                    "style": style,
                    "path": str(path.relative_to(PROJECT_ROOT)),
                    "sha256_before": before_hash,
                    "sha256_after": sha256(path),
                    **metrics,
                }
            )

    for category, styles in BACK_TARGETS.items():
        for style in styles:
            path = sprite_path(category, style, "back_view")
            before_hash = sha256(path)
            repaired, metrics = complete_back(load_sprite(path))
            if metrics["head_pixels_exposed_after"] != 0:
                raise AssertionError(f"{category} {style:02d}: back still exposes head")
            if metrics["pure_black_interior_after"] != 0:
                raise AssertionError(f"{category} {style:02d}: black interior remains")
            save_sprite(path, repaired)
            back_records.append(
                {
                    "category": category,
                    "style": style,
                    "path": str(path.relative_to(PROJECT_ROOT)),
                    "sha256_before": before_hash,
                    "sha256_after": sha256(path),
                    **metrics,
                }
            )

    protected_after = protected_hashes()
    unmarked_after = unmarked_boy_hashes()
    if protected_before != protected_after:
        changed = sorted(
            key
            for key in set(protected_before) | set(protected_after)
            if protected_before.get(key) != protected_after.get(key)
        )
        raise AssertionError(f"Protected game files changed: {changed}")
    if unmarked_before != unmarked_after:
        changed = sorted(
            key
            for key in set(unmarked_before) | set(unmarked_after)
            if unmarked_before.get(key) != unmarked_after.get(key)
        )
        raise AssertionError(f"Unmarked boy files changed: {changed}")

    previews = render_previews()
    report = {
        "passed": True,
        "source_checkpoint": "DubyuchiIntro_TODDLER_BOY_HAIR_HEAD_FIT_FIXED_IN_GAME.zip",
        "front_targets": {key: list(value) for key, value in FRONT_TARGETS.items()},
        "back_targets": {key: list(value) for key, value in BACK_TARGETS.items()},
        "front_sprites_changed": len(front_records),
        "back_sprites_changed": len(back_records),
        "targeted_eye_overlaps_after": sum(
            int(record["eye_overlap_after"]) for record in front_records
        ),
        "targeted_back_head_pixels_exposed_after": sum(
            int(record["head_pixels_exposed_after"]) for record in back_records
        ),
        "targeted_back_pure_black_interior_after": sum(
            int(record["pure_black_interior_after"]) for record in back_records
        ),
        "body_girl_elf_scripts_scenes_changed": 0,
        "unmarked_boy_sprite_files_changed": 0,
        "canvas": [43, 64],
        "rgba": True,
        "hard_alpha": True,
        "previews": previews,
        "front_records": front_records,
        "back_records": back_records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "passed": True,
        "front_sprites_changed": len(front_records),
        "back_sprites_changed": len(back_records),
        "eye_overlaps_after": 0,
        "back_head_pixels_exposed_after": 0,
        "back_black_interior_after": 0,
        "previews": previews,
    }, indent=2))


if __name__ == "__main__":
    main()
