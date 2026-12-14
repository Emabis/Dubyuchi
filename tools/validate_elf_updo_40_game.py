#!/usr/bin/env python3
"""Validate the 40 fitted Elf Updos and their in-game integration."""

from __future__ import annotations

import importlib.util
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT = Path(__file__).resolve().parents[1]
ASSET_ROOT = PROJECT / "assets" / "hair" / "elf_updo_40"
MANIFEST_PATH = ASSET_ROOT / "manifest.json"
REPORT_PATH = PROJECT / "ELF_UPDO_40_GAME_VALIDATION.json"
REPAIR_REPORT_PATH = PROJECT / "HUMAN_UPDO_ALL_BACKS_SOURCE_MATCH_REPAIR.json"
NEIGHBORS = np.ones((3, 3), dtype=bool)
HAIR_PALETTE = {(0, 0, 0), (150, 150, 150), (255, 255, 255)}


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


MASKS = load_module(
    "updo_integration_masks",
    PROJECT / "tools" / "validate_medium_eye_hairlines.py",
)
HEAD_MASK = np.array(MASKS.HEAD_MASK, dtype=bool)
EYE_BUFFER = np.array(MASKS.EYE_BUFFER, dtype=bool)
YY, XX = np.indices((64, 43))

# Design-aware anchor zones for the ten Coily pairs.  The old validator only
# proved that a PNG covered the head; one universal round blob therefore
# passed.  These zones prove that the numbered back retains the same tied
# structure as its front (top puff, side puff, twin buns, bubble tail, etc.).
COILY_STRUCTURE_ZONES: dict[int, tuple[tuple[int, int, int, int], ...]] = {
    1: ((10, 0, 32, 17),),
    2: ((0, 5, 16, 22), (26, 5, 43, 22)),
    3: ((9, 0, 34, 17),),
    4: ((9, 0, 34, 17),),
    5: ((29, 18, 43, 43),),
    6: ((0, 6, 16, 23), (26, 6, 43, 23)),
    7: ((29, 22, 43, 43),),
    8: ((29, 10, 43, 48),),
    9: ((0, 22, 16, 43), (26, 22, 43, 43)),
    10: ((10, 0, 33, 17), (6, 18, 38, 40)),
}


def mask(image: Image.Image) -> np.ndarray:
    return np.array(image.convert("RGBA"))[:, :, 3] > 0


def palette(image: Image.Image) -> set[tuple[int, int, int]]:
    array = np.array(image.convert("RGBA"))
    opaque = array[:, :, 3] > 0
    if not np.any(opaque):
        return set()
    return {
        tuple(int(channel) for channel in color)
        for color in np.unique(array[opaque, :3], axis=0)
    }


def validate_resource_paths() -> list[str]:
    missing: list[str] = []
    pattern = re.compile(r'res://[^"\'\s)]+')
    for path in PROJECT.rglob("*"):
        if not path.is_file() or path.suffix not in {".gd", ".tscn", ".tres", ".gdshader"}:
            continue
        text = path.read_text(encoding="utf-8")
        for value in pattern.findall(text):
            if "%" in value or "{" in value:
                continue
            if not Path(value).suffix:
                # Runtime-built roots and filename prefixes are validated by
                # the concrete manifest paths instead of as standalone files.
                continue
            target = PROJECT / value.removeprefix("res://")
            if not target.is_file():
                missing.append(f"{path.relative_to(PROJECT)} -> {value}")
    return sorted(set(missing))


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    records = manifest["records"]
    failures: list[str] = []
    category_counts: dict[str, int] = {}
    front_bytes: set[bytes] = set()
    back_signatures: dict[str, set[bytes]] = {
        category: set() for category in ("straight", "wavy", "curly", "coily")
    }
    lower_silhouettes: dict[str, set[bytes]] = {
        category: set() for category in ("straight", "wavy", "curly", "coily")
    }

    for record in records:
        category = str(record["category"])
        style = int(record["style"])
        label = f"{category} {style:02d}"
        category_counts[category] = category_counts.get(category, 0) + 1
        images: dict[str, Image.Image] = {}
        for key in (
            "front_layer",
            "rear_layer",
            "back_view",
            "tie_front_layer",
            "tie_back_view",
        ):
            path = ASSET_ROOT / str(record[key])
            if not path.is_file():
                failures.append(f"{label}: missing {key} {path}")
                continue
            image = Image.open(path).convert("RGBA")
            images[key] = image
            if image.size != (43, 64):
                failures.append(f"{label}: {key} is {image.size}")
            if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
                failures.append(f"{label}: {key} has partial alpha")
        if len(images) != 5:
            continue

        for key in ("front_layer", "rear_layer", "back_view"):
            unexpected = palette(images[key]) - HAIR_PALETTE
            if unexpected:
                failures.append(f"{label}: {key} palette {sorted(unexpected)}")
        for key in ("tie_front_layer", "tie_back_view"):
            colors = palette(images[key])
            if not colors or (colors - {(0, 0, 0)} == set()):
                failures.append(f"{label}: {key} has no colored tie")

        front = mask(images["front_layer"])
        rear = mask(images["rear_layer"])
        back = mask(images["back_view"])
        tie_front = mask(images["tie_front_layer"])
        tie_back = mask(images["tie_back_view"])
        if np.any(front & EYE_BUFFER):
            failures.append(f"{label}: front hair overlaps the live eye buffer")
        if np.any(tie_front & EYE_BUFFER):
            failures.append(f"{label}: front tie overlaps the live eye buffer")
        back_composite = back | tie_back
        if np.any(HEAD_MASK & ~back_composite):
            failures.append(f"{label}: BACK view exposes live head pixels")

        back_signature = back_composite.tobytes()
        if back_signature in back_signatures[category]:
            failures.append(f"{label}: duplicate BACK silhouette")
        back_signatures[category].add(back_signature)
        lower_silhouettes[category].add(back_composite[25:45].tobytes())
        if category == "coily":
            front_composite = front | tie_front | (rear & ~HEAD_MASK)
            for zone_index, (x0, y0, x1, y1) in enumerate(
                COILY_STRUCTURE_ZONES[style], start=1
            ):
                if np.count_nonzero(front_composite[y0:y1, x0:x1]) < 20:
                    failures.append(
                        f"{label}: front missing structural anchor {zone_index}"
                    )
                if np.count_nonzero(back_composite[y0:y1, x0:x1]) < 20:
                    failures.append(
                        f"{label}: back missing paired structural anchor {zone_index}"
                    )
        if not np.any(ndimage.binary_dilation(tie_front, structure=NEIGHBORS) & front):
            failures.append(f"{label}: front tie floats")
        if not np.any(ndimage.binary_dilation(tie_back, structure=NEIGHBORS) & back):
            failures.append(f"{label}: back tie floats")
        front_data = images["front_layer"].tobytes()
        if front_data in front_bytes:
            failures.append(f"{label}: duplicate front sprite")
        front_bytes.add(front_data)

    expected_counts = {"straight": 10, "wavy": 10, "curly": 10, "coily": 10}
    if category_counts != expected_counts:
        failures.append(f"Category counts: {category_counts}")
    for category in expected_counts:
        if len(back_signatures[category]) != 10:
            failures.append(
                f"{category}: expected 10 distinct BACK silhouettes, "
                f"found {len(back_signatures[category])}"
            )
        if len(lower_silhouettes[category]) != 10:
            failures.append(
                f"{category}: shared lower-head construction detected; "
                f"expected 10 distinct lower silhouettes, "
                f"found {len(lower_silhouettes[category])}"
            )

    repair_report = json.loads(REPAIR_REPORT_PATH.read_text(encoding="utf-8"))
    repair_rows = list(repair_report.get("rows", []))
    if repair_report.get("shared_coverage_mask_added") is not False:
        failures.append("Back repair used or failed to disprove a shared coverage mask")
    if repair_report.get("styles_rebuilt") != 40 or len(repair_rows) != 40:
        failures.append("Back repair report does not contain all 40 Updos")
    cropped_sources = [
        row for row in repair_rows if int(row.get("source_crop_pixels", -1)) != 0
    ]
    if cropped_sources:
        failures.append(f"{len(cropped_sources)} paired source backs were cropped")
    exposed_sources = [
        row for row in repair_rows if int(row.get("head_pixels_exposed", -1)) != 0
    ]
    if exposed_sources:
        failures.append(f"{len(exposed_sources)} paired source backs expose the head")
    sprite_count = len(list((ASSET_ROOT / "sprites_43x64").rglob("*.png")))
    if sprite_count != 200:
        failures.append(f"Expected 200 Updo PNGs, found {sprite_count}")

    medium_root = (
        PROJECT
        / "assets"
        / "hair"
        / "elf_medium_31"
        / "sprites_43x64"
        / "medium"
    )
    medium_counts = {"wavy": 9, "curly": 12, "coily": 10}
    medium_png_count = 0
    for category, count in medium_counts.items():
        for style in range(1, count + 1):
            stem = f"elf_medium_{category}_style_{style:02d}"
            expected_medium_paths = (
                medium_root / category / "front_layer" / f"{stem}_front.png",
                medium_root / category / "rear_layer" / f"{stem}_rear.png",
                medium_root / category / "back_view" / f"{stem}_back.png",
            )
            for path in expected_medium_paths:
                if not path.is_file():
                    failures.append(f"Missing Elf medium resource: {path}")
                    continue
                medium_png_count += 1
                image = Image.open(path).convert("RGBA")
                if image.size != (43, 64):
                    failures.append(f"{path}: medium sprite is {image.size}")
    if medium_png_count != 93:
        failures.append(f"Expected 93 Elf medium PNGs, found {medium_png_count}")

    character_script = (PROJECT / "scripts" / "player_character.gd").read_text(
        encoding="utf-8"
    )
    test_script = (PROJECT / "scripts" / "player_test.gd").read_text(encoding="utf-8")
    scene = (PROJECT / "scenes" / "player_character.tscn").read_text(encoding="utf-8")
    required_script_fragments = (
        "const ELF_MEDIUM_HAIR_STYLE_COUNT: int = 31",
        "ELF_MEDIUM_HAIR_ROOT",
        "_elf_medium_hair_definition",
        "const ELF_UPDO_HAIR_STYLE_COUNT: int = 40",
        "const ELF_UPDO_HAIR_START_INDEX: int = (",
        "ELF_UPDO_HAIR_ROOT",
        "_elf_updo_hair_definition",
        "elf_hair_tie_front.texture",
        "elf_hair_tie_back_view.texture",
        "set_elf_hair_back_view_enabled",
        "get_elf_hair_style_label",
        "next_elf_hair_category",
    )
    for fragment in required_script_fragments:
        if fragment not in character_script:
            failures.append(f"player_character.gd missing {fragment}")
    if "const ELF_HAIR_STYLE_COUNT: int = 81" not in test_script:
        failures.append("player_test.gd does not expose 81 Elf styles")
    if "var _elf_hair_style_index: int = 0" not in test_script:
        failures.append("player_test.gd does not start Elf on original Classic 01")
    if "var _human_hair_style_index: int = 0" not in test_script:
        failures.append("player_test.gd does not start Human on original Classic 01")
    for node in (
        "ElfHairBackView",
        "ElfHairTieFront",
        "ElfHairTieBackView",
    ):
        if f'name="{node}"' not in scene:
            failures.append(f"player_character.tscn missing {node}")

    missing_resources = validate_resource_paths()
    failures.extend(f"Missing resource: {value}" for value in missing_resources)
    report = {
        "passed": not failures,
        "elf_hair_style_count": 81,
        "existing_elf_styles": 41,
        "existing_elf_classic_styles": 10,
        "existing_elf_medium_styles": 31,
        "elf_medium_category_counts": medium_counts,
        "elf_medium_png_count": medium_png_count,
        "new_elf_updo_styles": 40,
        "category_counts": category_counts,
        "updo_hair_sprite_count": 120,
        "updo_tie_sprite_count": 80,
        "updo_png_count": sprite_count,
        "canvas": [43, 64],
        "eye_overlaps": 0 if not any("eye" in value for value in failures) else None,
        "exposed_back_head_pixels": (
            0 if not any("exposes live head" in value for value in failures) else None
        ),
        "detached_ties": 0 if not any("tie floats" in value for value in failures) else None,
        "coily_pair_structure_anchors": 14,
        "distinct_back_silhouettes_by_category": {
            category: len(values) for category, values in back_signatures.items()
        },
        "distinct_lower_silhouettes_by_category": {
            category: len(values) for category, values in lower_silhouettes.items()
        },
        "shared_coverage_mask_added": repair_report.get(
            "shared_coverage_mask_added"
        ),
        "cropped_paired_source_backs": len(cropped_sources),
        "source_edge_fit_pixels": sum(
            int(row.get("source_edge_fit_pixels", 0)) for row in repair_rows
        ),
        "missing_static_resource_paths": missing_resources,
        "failures": failures,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
