#!/usr/bin/env python3
"""Restore the real Medium rear mass behind every Human hairstyle.

The front-artifact repair replaced many rear layers with copies of the front
silhouette.  That removed the hair which should remain visible behind the
ears and neck in the normal front view.  The approved back-view sprite is the
style-specific source of truth for that rear mass.  This tool derives each
rear layer from its own back view, fits only its crown to the live Human skull,
and leaves every front layer and every back-view file byte-for-byte unchanged.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


PROJECT_ROOT = Path(__file__).resolve().parents[1]
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "human_medium_52"
MANIFEST_PATH = PACK_ROOT / "manifest.json"
SOURCE_REPORT_PATH = PACK_ROOT / "source_validation_report.json"
REPORT_PATH = PROJECT_ROOT / "HUMAN_MEDIUM_52_REAR_LENGTH_FIX.json"

CANVAS = (43, 64)
TARGET_CROWN_TOP = 17
HAIRLINE_ANCHOR_ROW = 28
VISIBLE_PALETTE = {(0, 0, 0), (255, 255, 255)}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_rgba(path: Path) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name} is {image.size}, not 43x64")
    array = np.array(image)
    opaque = array[:, :, 3] > 0
    palette = {
        tuple(int(channel) for channel in color)
        for color in np.unique(array[opaque, :3], axis=0)
    }
    if palette - VISIBLE_PALETTE:
        raise AssertionError(f"{path.name} has non-mask colors: {palette}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name} has partial alpha")
    return image


def alpha_bounds(image: Image.Image) -> tuple[int, int, int, int]:
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise AssertionError("Empty hair sprite")
    return tuple(int(value) for value in bounds)


def fit_crown(back_view: Image.Image) -> Image.Image:
    """Compress only the back-view crown; keep every lower Medium row."""

    source_top = alpha_bounds(back_view)[1]
    if source_top >= TARGET_CROWN_TOP:
        return back_view.copy()
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    source_strip = back_view.crop(
        (0, source_top, CANVAS[0], HAIRLINE_ANCHOR_ROW + 1)
    )
    fitted_height = HAIRLINE_ANCHOR_ROW + 1 - TARGET_CROWN_TOP
    fitted_strip = source_strip.resize(
        (CANVAS[0], fitted_height),
        Image.Resampling.NEAREST,
    )
    output.alpha_composite(fitted_strip, (0, TARGET_CROWN_TOP))
    lower = back_view.crop(
        (0, HAIRLINE_ANCHOR_ROW + 1, CANVAS[0], CANVAS[1])
    )
    output.alpha_composite(lower, (0, HAIRLINE_ANCHOR_ROW + 1))
    return output


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    source_report = json.loads(SOURCE_REPORT_PATH.read_text(encoding="utf-8"))
    source_records = {
        (str(record["category"]), int(record["style"])): record
        for record in source_report["records"]
    }

    results: list[dict[str, object]] = []
    changed = 0
    for record in manifest["styles"]:
        category = str(record["category"])
        style = int(record["style"])
        front_path = PACK_ROOT / str(record["front_layer"])
        rear_path = PACK_ROOT / str(record["rear_layer"])
        back_path = PACK_ROOT / str(record["back_view"])

        front_hash = sha256(front_path)
        back_hash = sha256(back_path)
        old_rear_hash = sha256(rear_path)
        old_rear = load_rgba(rear_path)
        back_view = load_rgba(back_path)
        new_rear = fit_crown(back_view)

        old_bounds = alpha_bounds(old_rear)
        new_bounds = alpha_bounds(new_rear)
        back_bounds = alpha_bounds(back_view)
        old_bottom = old_bounds[3]
        new_bottom = new_bounds[3]

        new_rear.save(rear_path, optimize=True)
        load_rgba(rear_path)
        new_rear_hash = sha256(rear_path)
        if new_rear_hash != old_rear_hash:
            changed += 1
        if sha256(front_path) != front_hash:
            raise AssertionError(f"Front changed: {front_path.name}")
        if sha256(back_path) != back_hash:
            raise AssertionError(f"Back view changed: {back_path.name}")
        if new_bounds[1] != TARGET_CROWN_TOP:
            raise AssertionError(
                f"Rear crown is not fitted: {category} {style:02d}"
            )
        if new_bottom != back_bounds[3]:
            raise AssertionError(
                f"Rear lost Medium length: {category} {style:02d}"
            )

        source_record = source_records[(category, style)]
        source_record["pre_rear_length_fix_sha256"] = old_rear_hash
        source_record["rear_sha256"] = new_rear_hash
        source_record["rear_length_source_back_sha256"] = back_hash
        source_record["rear_length_old_bottom_row"] = old_bottom
        source_record["rear_length_new_bottom_row"] = new_bottom

        results.append(
            {
                "category": category,
                "style": style,
                "front_unchanged_sha256": front_hash,
                "back_view_unchanged_sha256": back_hash,
                "rear_before_sha256": old_rear_hash,
                "rear_after_sha256": new_rear_hash,
                "old_rear_bounds": list(old_bounds),
                "new_rear_bounds": list(new_bounds),
                "approved_back_bounds": list(back_bounds),
                "bottom_rows_restored": max(0, new_bottom - old_bottom),
            }
        )

    source_report["rear_length_fix"] = {
        "applied": True,
        "reason": (
            "Many live rear layers were front-silhouette copies and omitted "
            "the Medium hair mass behind the ears and neck"
        ),
        "rear_source": "matching numbered approved back_view",
        "styles_checked": len(results),
        "rear_layers_changed": changed,
        "front_layers_changed": 0,
        "back_views_changed": 0,
        "target_crown_top_row": TARGET_CROWN_TOP,
        "lower_rows_preserved_from_back_view": HAIRLINE_ANCHOR_ROW + 1,
        "generated_redraw_used": False,
    }
    SOURCE_REPORT_PATH.write_text(
        json.dumps(source_report, indent=2) + "\n",
        encoding="utf-8",
    )

    report = {
        "passed": True,
        "project": "Dubyuchi toddler Human Medium rear-length repair",
        "styles_checked": len(results),
        "rear_layers_changed": changed,
        "front_layers_changed": 0,
        "back_views_changed": 0,
        "target_crown_top_row": TARGET_CROWN_TOP,
        "canvas": list(CANVAS),
        "palette": ["#000000", "#FFFFFF", "transparent"],
        "records": results,
    }
    REPORT_PATH.write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
