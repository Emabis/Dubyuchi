from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image


PROJECT_ROOT = Path(__file__).resolve().parents[1]
HAIR_ROOT = PROJECT_ROOT / "assets" / "hair"
SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_character.gd"
SCENE_PATH = PROJECT_ROOT / "scenes" / "player_character.tscn"
REPORT_PATH = PROJECT_ROOT / "HUMAN_FULL_BACK_GAME_VALIDATION.json"

EXPECTED_HUMAN_01 = {
    "rear": "4eea69fd4ddbf946dc699a48251836c0d0fb11414e0b2beaed0454c88ede8538",
    "front": "36169b8fbcd7c0cdb0759ed4a1598e6cefa890d6735559cd02d9bd21292afd5b",
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def internal_holes(path: Path) -> int:
    alpha = np.array(Image.open(path).convert("RGBA"))[:, :, 3] > 0
    holes = 0
    for y in range(17, 43):
        indices = np.where(alpha[y])[0]
        if not len(indices):
            continue
        left = int(indices.min())
        right = int(indices.max())
        holes += int(np.count_nonzero(~alpha[y, left : right + 1]))
    return holes


def validate_human_rear_assets() -> list[dict[str, object]]:
    records: list[dict[str, object]] = []
    for style_number in range(2, 12):
        path = (
            HAIR_ROOT
            / "human_full_back_v3"
            / "rear_layer"
            / f"human_hair_style_{style_number:02d}_rear_full_v3.png"
        )
        if not path.is_file():
            raise AssertionError(f"Missing {path.relative_to(PROJECT_ROOT)}")
        image = Image.open(path)
        if image.size != (43, 64) or image.mode != "RGBA":
            raise AssertionError(
                f"Human {style_number:02d} rear is not 43x64 RGBA"
            )
        holes = internal_holes(path)
        if holes:
            raise AssertionError(
                f"Human {style_number:02d} has {holes} internal rear holes"
            )
        records.append(
            {
                "style": style_number,
                "path": str(path.relative_to(PROJECT_ROOT)),
                "size": list(image.size),
                "mode": image.mode,
                "internal_holes_rows_17_42": holes,
                "sha256": sha256(path),
            }
        )
    return records


def validate_human_01() -> dict[str, str]:
    root = HAIR_ROOT / "human_original_bob_true_scale"
    actual = {
        "rear": sha256(
            root / "human_hair_style_01_rear_original.png"
        ),
        "front": sha256(
            root / "human_hair_style_01_front_original.png"
        ),
    }
    if actual != EXPECTED_HUMAN_01:
        raise AssertionError("Human 01 changed")
    return actual


def validate_elf_manifest() -> int:
    manifest_path = PROJECT_ROOT / "ELF_HAIR_REFERENCE_SHA256.json"
    expected = json.loads(manifest_path.read_text(encoding="utf-8"))
    root = HAIR_ROOT / "elf_only"
    actual = {
        str(path.relative_to(root)): sha256(path)
        for path in sorted(root.rglob("*"))
        if path.is_file()
    }
    if actual != expected:
        missing = sorted(set(expected) - set(actual))
        extra = sorted(set(actual) - set(expected))
        changed = sorted(
            key
            for key in set(expected) & set(actual)
            if expected[key] != actual[key]
        )
        raise AssertionError(
            f"Elf assets changed: missing={missing}, extra={extra}, "
            f"changed={changed}"
        )
    return len(actual)


def validate_game_wiring() -> dict[str, object]:
    script = SCRIPT_PATH.read_text(encoding="utf-8")
    scene = SCENE_PATH.read_text(encoding="utf-8")
    rear_match = re.search(
        r"const HUMAN_HAIR_REAR_TEXTURES: Array\[Texture2D\] = \[(.*?)\n\]",
        script,
        flags=re.DOTALL,
    )
    if rear_match is None:
        raise AssertionError("Could not find Human rear texture list")
    rear_block = rear_match.group(1)
    if rear_block.count("human_full_back_v3") != 10:
        raise AssertionError(
            "Human rear list does not contain exactly ten complete backs"
        )
    if rear_block.count("human_original_bob_true_scale") != 1:
        raise AssertionError("Human 01 is not the first untouched rear")
    if "human_visible_fit_v2/rear_layer" in rear_block:
        raise AssertionError("Old partial Human rear paths are still active")

    required = (
        "const HUMAN_HAIR_STYLE_COUNT: int = 11",
        "HUMAN_ORIGINAL_BOB_SCALE: Vector2 = Vector2(1.45, 1.0)",
        "HUMAN_IMPORTED_HAIR_SCALE: Vector2 = Vector2.ONE",
        "HUMAN_IMPORTED_EAR_LEFT_POSITION: Vector2 = Vector2(-14.4211, -10.0)",
        "HUMAN_IMPORTED_EAR_RIGHT_POSITION: Vector2 = Vector2(14.5, -10.0)",
        "human_hair_back.visible = not is_elf",
        "human_hair_front.visible = not is_elf",
    )
    for fragment in required:
        if fragment not in script:
            raise AssertionError(f"Missing game rule: {fragment}")

    if (
        'texture = ExtResource("20_hair_back")' not in scene
        or 'texture = ExtResource("21_hair_front")' not in scene
    ):
        raise AssertionError("Human 01 scene defaults changed")

    return {
        "rear_texture_count": 11,
        "complete_back_paths": 10,
        "human_01_paths": 1,
        "human_02_to_11_ear_positions": "2 pixels outward",
        "species_lock": "Human hair hidden on Elf",
    }


def validate_previews() -> list[str]:
    relative_paths = (
        "previews/human_02_11_COMPLETE_BACK_actual_game.png",
        "previews/human_rear_partial_vs_COMPLETE.png",
    )
    for relative in relative_paths:
        path = PROJECT_ROOT / relative
        if not path.is_file():
            raise AssertionError(f"Missing preview: {relative}")
        Image.open(path).verify()
    return list(relative_paths)


def main() -> None:
    report = {
        "status": "PASS",
        "human_01": {
            "status": "unchanged",
            "sha256": validate_human_01(),
        },
        "human_02_to_11": {
            "status": "complete rear hair active",
            "assets": validate_human_rear_assets(),
        },
        "elf_assets": {
            "status": "unchanged",
            "file_count": validate_elf_manifest(),
        },
        "game_wiring": validate_game_wiring(),
        "previews": validate_previews(),
    }
    REPORT_PATH.write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
