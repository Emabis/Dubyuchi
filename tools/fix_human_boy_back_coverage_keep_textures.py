#!/usr/bin/env python3
"""Cover the complete Human toddler back-head without flattening Boy textures.

The preceding texture repair correctly restored 40 different source-backed
texture maps, but it rebuilt only the photographed hair silhouettes.  That
discarded the full-head coverage applied in the earlier pass and exposed skin
along the lower and side edges in back view.

This pass unions each existing unique hairstyle with the real in-game Human
head mask.  Missing pixels are mirrored inward from that hairstyle's own
nearest non-black source pixels, so straight, wavy, curly, and coily texture
maps remain distinct.  It never substitutes a shared painted cap.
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
REPORT_PATH = PROJECT_ROOT / "HUMAN_BOY_BACK_COVERAGE_TEXTURE_FIX.json"
PREVIEW_ROOT = PROJECT_ROOT / "previews" / "human_boy_40_coverage_texture_fixed"
CANVAS = (43, 64)
CATEGORIES = ("straight", "wavy", "curly", "coily")
NEIGHBORS = np.ones((3, 3), dtype=bool)
BLACK = np.array((0, 0, 0, 255), dtype=np.uint8)
ALLOWED_TONES = {0, 105, 145, 185, 220, 255}


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


MASKS = load_module(
    "human_boy_coverage_live_masks",
    PROJECT_ROOT / "tools" / "validate_medium_eye_hairlines.py",
)
PREVIEWS = load_module(
    "human_boy_coverage_preview_builder",
    PROJECT_ROOT / "tools" / "repair_human_boy_back_textures.py",
)
HEAD_MASK = np.asarray(MASKS.HEAD_MASK, dtype=bool)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sprite_path(category: str, style: int) -> Path:
    return (
        BOY_ROOT
        / category
        / "back_view"
        / f"human_boy_{category}_style_{style:02d}_back.png"
    )


def protected_hashes() -> dict[str, str]:
    protected: dict[str, str] = {}
    for path in sorted(PROJECT_ROOT.rglob("*")):
        if not path.is_file():
            continue
        if path == REPORT_PATH or PREVIEW_ROOT in path.parents:
            continue
        if path.parent.name == "back_view" and "human_boy_40" in path.parts:
            continue
        protected[str(path.relative_to(PROJECT_ROOT))] = sha256(path)
    return protected


def validate_source(path: Path) -> tuple[np.ndarray, np.ndarray]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: expected 43x64, got {image.size}")
    array = np.asarray(image, dtype=np.uint8).copy()
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")
    visible = array[:, :, 3] > 0
    if not np.any(visible):
        raise AssertionError(f"{path.name}: empty")
    rgb = array[visible, :3]
    if np.any(rgb[:, 0] != rgb[:, 1]) or np.any(rgb[:, 1] != rgb[:, 2]):
        raise AssertionError(f"{path.name}: non-grayscale mask pixel")
    tones = {int(value) for value in np.unique(rgb[:, 0])}
    if tones - ALLOWED_TONES:
        raise AssertionError(f"{path.name}: unexpected tones {tones}")
    return array, visible


def mirror_texture_into_missing(
    array: np.ndarray,
    original_visible: np.ndarray,
    target: np.ndarray,
) -> tuple[np.ndarray, int]:
    """Fill target gaps using reflected pixels from this same hairstyle.

    Nearest-neighbor fill alone creates a flat band.  For each missing pixel,
    the nearest source coordinate provides the local boundary normal; sampling
    the same distance inward mirrors the hairstyle's real texture across that
    boundary.  If that reflected point is unavailable, the nearest non-black
    source tone is used as a safe fallback.
    """
    output = array.copy()
    original_nonblack = original_visible & np.any(array[:, :, :3] != 0, axis=2)
    if not np.any(original_nonblack):
        raise AssertionError("Hairstyle has no non-black texture pixels")

    _, indices = ndimage.distance_transform_edt(
        ~original_nonblack,
        return_indices=True,
    )
    nearest_y, nearest_x = indices
    added = target & ~original_visible
    for y, x in zip(*np.where(added)):
        ny = int(nearest_y[y, x])
        nx = int(nearest_x[y, x])
        dy = y - ny
        dx = x - nx
        chosen = output[ny, nx]
        # Walk farther inward if the exact reflection misses a source pixel.
        # This preserves the local strand/curl/coil map instead of inventing a
        # category-wide fill pattern.
        for multiplier in (1, 2, 3, 4):
            sy = ny - dy * multiplier
            sx = nx - dx * multiplier
            if not (0 <= sy < CANVAS[1] and 0 <= sx < CANVAS[0]):
                continue
            if original_nonblack[sy, sx]:
                chosen = output[sy, sx]
                break
        output[y, x] = chosen
        output[y, x, 3] = 255
    return output, int(np.count_nonzero(added))


def repair_back(path: Path) -> tuple[np.ndarray, dict[str, object]]:
    source, original_visible = validate_source(path)
    exposed_before = HEAD_MASK & ~original_visible
    target = original_visible | HEAD_MASK
    repaired, added_count = mirror_texture_into_missing(
        source,
        original_visible,
        target,
    )

    # Old black outline pixels that became internal after the union are seams,
    # not texture. Replace only those internal seams with the nearest tone from
    # this same hairstyle, then draw the new one-pixel outside outline.
    interior = target & ~(
        target
        & ndimage.binary_dilation(~target, structure=NEIGHBORS, iterations=1)
    )
    black = target & np.all(repaired[:, :, :3] == 0, axis=2)
    internal_black = black & interior
    nonblack = target & np.any(repaired[:, :, :3] != 0, axis=2)
    _, indices = ndimage.distance_transform_edt(~nonblack, return_indices=True)
    repaired[internal_black] = repaired[indices[0], indices[1]][internal_black]
    repaired[internal_black, 3] = 255

    boundary = target & ndimage.binary_dilation(
        ~target,
        structure=NEIGHBORS,
        iterations=1,
    )
    repaired[boundary] = BLACK
    repaired[~target] = (0, 0, 0, 0)

    final_visible = repaired[:, :, 3] > 0
    exposed_after = HEAD_MASK & ~final_visible
    final_interior = final_visible & ~(
        final_visible
        & ndimage.binary_dilation(
            ~final_visible,
            structure=NEIGHBORS,
            iterations=1,
        )
    )
    final_black = final_visible & np.all(repaired[:, :, :3] == 0, axis=2)
    interior_black_after = int(np.count_nonzero(final_black & final_interior))

    # Existing non-black source pixels carry the unique photographed texture.
    # None may change in this coverage pass.
    source_nonblack = original_visible & np.any(source[:, :, :3] != 0, axis=2)
    source_texture_changed = int(
        np.count_nonzero(
            source_nonblack
            & np.any(repaired != source, axis=2)
        )
    )
    if np.any(exposed_after):
        raise AssertionError(f"{path.name}: head remains exposed")
    if interior_black_after:
        raise AssertionError(f"{path.name}: internal black seam remains")
    if source_texture_changed:
        raise AssertionError(f"{path.name}: existing texture pixels changed")
    if not np.all(final_visible[original_visible]):
        raise AssertionError(f"{path.name}: original silhouette lost pixels")

    texture = repaired[:, :, 0].copy()
    texture[~final_interior] = 0
    signature = hashlib.sha256(texture.tobytes()).hexdigest()
    bbox = Image.fromarray(repaired, "RGBA").getchannel("A").getbbox()
    return repaired, {
        "head_pixels_exposed_before": int(np.count_nonzero(exposed_before)),
        "head_pixels_added": added_count,
        "head_pixels_exposed_after": int(np.count_nonzero(exposed_after)),
        "interior_black_after": interior_black_after,
        "existing_nonblack_texture_pixels_changed": source_texture_changed,
        "original_silhouette_pixels_preserved": int(np.count_nonzero(original_visible)),
        "final_visible_pixels": int(np.count_nonzero(final_visible)),
        "bbox": list(bbox or (0, 0, 0, 0)),
        "texture_signature": signature,
    }


def save_and_validate(path: Path, repaired: np.ndarray) -> None:
    Image.fromarray(repaired.astype(np.uint8), "RGBA").save(path, optimize=True)
    validate_source(path)


def main() -> None:
    protected_before = protected_hashes()
    records: list[dict[str, object]] = []
    for category in CATEGORIES:
        for style in range(1, 11):
            path = sprite_path(category, style)
            before_hash = sha256(path)
            repaired, metrics = repair_back(path)
            save_and_validate(path, repaired)
            records.append(
                {
                    "category": category,
                    "style": style,
                    "path": str(path.relative_to(PROJECT_ROOT)),
                    "sha256_before": before_hash,
                    "sha256_after": sha256(path),
                    **metrics,
                }
            )

    signatures = [str(record["texture_signature"]) for record in records]
    if len(set(signatures)) != 40:
        raise AssertionError("Two completed backs have identical texture maps")
    if sum(int(record["head_pixels_exposed_after"]) for record in records):
        raise AssertionError("A completed back still exposes head pixels")

    protected_after = protected_hashes()
    if protected_before != protected_after:
        changed = sorted(
            key
            for key in set(protected_before) | set(protected_after)
            if protected_before.get(key) != protected_after.get(key)
        )
        raise AssertionError(f"Protected game files changed: {changed}")

    PREVIEWS.PREVIEW_ROOT = PREVIEW_ROOT
    previews = PREVIEWS.render_previews()
    report = {
        "passed": True,
        "source_checkpoint": "DubyuchiIntro_TODDLER_BOY_DISTINCT_BACK_TEXTURES_FIXED_IN_GAME.zip",
        "cause": "texture rebuild omitted the full in-game back-head mask",
        "repair": "unioned each existing unique back with the real head mask and mirrored only that style's own texture into missing pixels",
        "back_sprites_changed": len(records),
        "front_sprites_changed": 0,
        "other_game_files_changed": 0,
        "canvas": [43, 64],
        "rgba": True,
        "hard_alpha": True,
        "head_pixels_exposed_before": sum(
            int(record["head_pixels_exposed_before"]) for record in records
        ),
        "head_pixels_exposed_after": 0,
        "existing_nonblack_texture_pixels_changed": 0,
        "unique_texture_signatures": len(set(signatures)),
        "previews": previews,
        "records": records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        json.dumps(
            {
                "passed": True,
                "backs_fixed": len(records),
                "head_pixels_exposed_before": report["head_pixels_exposed_before"],
                "head_pixels_exposed_after": 0,
                "unique_texture_signatures": len(set(signatures)),
                "previews": previews,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
