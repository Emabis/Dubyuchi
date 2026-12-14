#!/usr/bin/env python3
"""Validate Elf-boy assets, selector wiring, and protected project content."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
BASELINE_ROOT = PROJECT_ROOT.parent / "boy_back_coverage_texture_fix"
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "elf_boy_40"
SPRITE_ROOT = PACK_ROOT / "sprites_43x64"
MANIFEST_PATH = PACK_ROOT / "manifest.json"
BUILD_REPORT_PATH = PROJECT_ROOT / "ELF_BOY_40_BUILD_VALIDATION.json"
REPORT_PATH = PROJECT_ROOT / "ELF_BOY_40_GAME_VALIDATION.json"
PLAYER_SCRIPT = PROJECT_ROOT / "scripts" / "player_character.gd"
TEST_SCRIPT = PROJECT_ROOT / "scripts" / "player_test.gd"
CANVAS = (43, 64)
CATEGORIES = ("straight", "wavy", "curly", "coily")
LAYERS = (
    ("front_layer", "front"),
    ("rear_layer", "rear"),
    ("back_view", "back"),
)
ALLOWED_EXISTING_CHANGES = {
    "scripts/player_character.gd",
    "scripts/player_test.gd",
}
IGNORED_PARTS = {"__pycache__"}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def expected_path(category: str, style: int, layer: str, suffix: str) -> Path:
    stem = f"elf_boy_{category}_style_{style:02d}"
    return SPRITE_ROOT / category / layer / f"{stem}_{suffix}.png"


def validate_png(path: Path, allow_empty: bool) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: {image.size}, not {CANVAS}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial transparency")
    array = np.asarray(image, dtype=np.uint8)
    visible = array[:, :, 3] > 0
    if not allow_empty and not np.any(visible):
        raise AssertionError(f"{path.name}: empty")
    if np.any(visible):
        rgb = array[visible, :3]
        if np.any(rgb[:, 0] != rgb[:, 1]) or np.any(rgb[:, 1] != rgb[:, 2]):
            raise AssertionError(f"{path.name}: not a grayscale hair mask")
    interior = visible & ndimage.binary_erosion(
        visible,
        structure=np.ones((3, 3), dtype=bool),
    )
    black = visible & np.all(array[:, :, :3] == 0, axis=2)
    return {
        "path": str(path.relative_to(PROJECT_ROOT)),
        "bbox": list(image.getchannel("A").getbbox() or (0, 0, 0, 0)),
        "visible_pixels": int(np.count_nonzero(visible)),
        "interior_black_pixels": int(np.count_nonzero(black & interior)),
        "sha256": sha256(path),
    }


def project_hashes(root: Path) -> dict[str, str]:
    hashes: dict[str, str] = {}
    for path in sorted(root.rglob("*")):
        if not path.is_file() or any(part in IGNORED_PARTS for part in path.parts):
            continue
        relative = str(path.relative_to(root))
        hashes[relative] = sha256(path)
    return hashes


def compare_baseline() -> dict[str, object]:
    baseline = project_hashes(BASELINE_ROOT)
    current = project_hashes(PROJECT_ROOT)
    existing_changed = sorted(
        key
        for key in baseline
        if current.get(key) != baseline[key]
    )
    existing_missing = sorted(key for key in baseline if key not in current)
    unexpected_existing_changes = sorted(
        set(existing_changed) - ALLOWED_EXISTING_CHANGES
    )
    if existing_missing:
        raise AssertionError(f"Baseline files missing: {existing_missing}")
    if unexpected_existing_changes:
        raise AssertionError(
            f"Unrelated existing files changed: {unexpected_existing_changes}"
        )

    new_files = sorted(key for key in current if key not in baseline)
    for key in new_files:
        allowed = (
            key.startswith("assets/hair/elf_boy_40/")
            or key.startswith("previews/elf_boy_40_fit/")
            or key in {
                "ELF_BOY_40_BUILD_VALIDATION.json",
                "ELF_BOY_40_GAME_VALIDATION.json",
                "ELF_BOY_40_GAME_INTEGRATION.md",
                "tools/build_elf_boy_hair.py",
                "tools/validate_elf_boy_40_game.py",
            }
        )
        if not allowed:
            raise AssertionError(f"Unexpected new project file: {key}")

    return {
        "existing_files_changed": existing_changed,
        "existing_files_missing": existing_missing,
        "new_files": new_files,
    }


def require_script_fragments() -> dict[str, object]:
    player = PLAYER_SCRIPT.read_text(encoding="utf-8")
    test = TEST_SCRIPT.read_text(encoding="utf-8")
    player_fragments = (
        "const ELF_BOY_HAIR_STYLE_COUNT: int = 40",
        '"res://assets/hair/elf_boy_40/sprites_43x64"',
        "func _elf_boy_hair_definition(pack_index: int) -> Dictionary:",
        'if hair_gender == "Boy":',
        "func get_elf_hair_style_count() -> int:",
        "ELF_BOY_HAIR_CATEGORY_STARTS[next_category]",
    )
    test_fragments = (
        "const ELF_GIRL_HAIR_STYLE_COUNT: int = 81",
        "const ELF_BOY_HAIR_STYLE_COUNT: int = 40",
        "var _elf_girl_hair_style_index: int = 0",
        "var _elf_boy_hair_style_index: int = 0",
        "KEY_G",
        '"NEXT ELF BOY HAIR" if _is_boy else "NEXT ELF GIRL HAIR"',
    )
    missing_player = [fragment for fragment in player_fragments if fragment not in player]
    missing_test = [fragment for fragment in test_fragments if fragment not in test]
    if missing_player or missing_test:
        raise AssertionError(
            f"Selector wiring incomplete: player={missing_player}, test={missing_test}"
        )

    # Catch stale one-index Elf test-room logic, which previously made Girl
    # and Boy overwrite one another's selected style.
    stale = re.findall(r"\b_elf_hair_style_index\b", test)
    if stale:
        raise AssertionError("Test room still uses one shared Elf style index")
    return {
        "player_fragments_checked": len(player_fragments),
        "test_fragments_checked": len(test_fragments),
        "stale_shared_elf_indices": len(stale),
    }


def validate_assets() -> tuple[list[dict[str, object]], dict[str, object]]:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    build_report = json.loads(BUILD_REPORT_PATH.read_text(encoding="utf-8"))
    if manifest["style_count"] != 40 or manifest["layer_count"] != 120:
        raise AssertionError("Manifest count mismatch")
    if manifest["categories"] != list(CATEGORIES):
        raise AssertionError("Manifest category order mismatch")
    if not build_report.get("passed"):
        raise AssertionError("Build validation did not pass")

    records: list[dict[str, object]] = []
    back_hashes: set[str] = set()
    for category in CATEGORIES:
        for style in range(1, 11):
            for layer, suffix in LAYERS:
                path = expected_path(category, style, layer, suffix)
                if not path.is_file():
                    raise FileNotFoundError(path)
                record = validate_png(path, allow_empty=layer == "rear_layer")
                if layer == "back_view":
                    if record["interior_black_pixels"]:
                        raise AssertionError(f"{path.name}: interior black hole")
                    back_hashes.add(str(record["sha256"]))
                records.append(
                    {
                        "category": category,
                        "style": style,
                        "layer": layer,
                        **record,
                    }
                )

    actual_pngs = sorted(SPRITE_ROOT.rglob("*.png"))
    if len(actual_pngs) != 120 or len(records) != 120:
        raise AssertionError(
            f"Expected 120 Elf-boy PNGs, found {len(actual_pngs)}"
        )
    if len(back_hashes) != 40:
        raise AssertionError("Two Elf-boy back PNGs are byte-identical")
    return records, {
        "styles": 40,
        "layers": 120,
        "category_counts": [10, 10, 10, 10],
        "unique_back_pngs": len(back_hashes),
        "back_elf_skull_pixels_exposed_after": int(
            build_report["back_elf_skull_pixels_exposed_after"]
        ),
        "pointed_ear_outer_pixels_covered": int(
            build_report["pointed_ear_outer_pixels_covered"]
        ),
        "corrected_front_eye_buffer_overlaps": int(
            build_report["corrected_front_eye_buffer_overlaps"]
        ),
        "unique_back_texture_signatures": int(
            build_report["unique_back_texture_signatures"]
        ),
    }


def main() -> None:
    records, asset_summary = validate_assets()
    script_summary = require_script_fragments()
    comparison = compare_baseline()
    report = {
        "passed": True,
        "source_checkpoint": "DubyuchiIntro_TODDLER_BOY_BACKS_FULL_HEAD_COVERAGE_DISTINCT_TEXTURES_FIXED_IN_GAME.zip",
        "hair_counts": {
            "human_girl": 155,
            "human_boy": 40,
            "elf_girl": 81,
            "elf_boy": 40,
        },
        "asset_summary": asset_summary,
        "script_summary": script_summary,
        "baseline_comparison": comparison,
        "body_changed": False,
        "human_hair_changed": False,
        "elf_girl_hair_changed": False,
        "scenes_changed": False,
        "records": records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        json.dumps(
            {
                "passed": True,
                "hair_counts": report["hair_counts"],
                "elf_boy_layers": asset_summary["layers"],
                "back_exposed_head_pixels": asset_summary[
                    "back_elf_skull_pixels_exposed_after"
                ],
                "outer_ear_pixels_covered": asset_summary[
                    "pointed_ear_outer_pixels_covered"
                ],
                "protected_existing_changes": comparison[
                    "existing_files_changed"
                ],
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
