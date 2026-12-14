#!/usr/bin/env python3
"""Seat every Medium front-view hair pair on the live Human toddler skull.

The Medium sprites were authored against the unscaled 43x64 head source, while
the Godot character renders the Human head at 29x41.  The lower side lengths are
already correct, so this tool compresses only the crown zone.  Rows below the
hairline anchor stay pixel-for-pixel unchanged, and all approved back-facing
views stay byte-for-byte unchanged.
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
FIT_REPORT_PATH = PROJECT_ROOT / "HUMAN_MEDIUM_52_LIVE_HEAD_FIT.json"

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


def union_top(front: Image.Image, rear: Image.Image) -> int:
    union = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    union.alpha_composite(rear)
    union.alpha_composite(front)
    bounds = union.getchannel("A").getbbox()
    if bounds is None:
        raise AssertionError("Hair pair is empty")
    return int(bounds[1])


def fit_crown(image: Image.Image, source_top: int) -> Image.Image:
    if source_top >= TARGET_CROWN_TOP:
        return image.copy()
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    source_strip = image.crop(
        (0, source_top, CANVAS[0], HAIRLINE_ANCHOR_ROW + 1)
    )
    fitted_height = HAIRLINE_ANCHOR_ROW + 1 - TARGET_CROWN_TOP
    fitted_strip = source_strip.resize(
        (CANVAS[0], fitted_height),
        Image.Resampling.NEAREST,
    )
    output.alpha_composite(fitted_strip, (0, TARGET_CROWN_TOP))
    lower = image.crop(
        (0, HAIRLINE_ANCHOR_ROW + 1, CANVAS[0], CANVAS[1])
    )
    output.alpha_composite(lower, (0, HAIRLINE_ANCHOR_ROW + 1))
    return output


def relative_path(record: dict[str, object], key: str) -> Path:
    return PACK_ROOT / str(record[key])


def main() -> None:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    source_report = json.loads(SOURCE_REPORT_PATH.read_text(encoding="utf-8"))
    report_records = {
        (str(record["category"]), int(record["style"])): record
        for record in source_report["records"]
    }

    results: list[dict[str, object]] = []
    for record in manifest["styles"]:
        category = str(record["category"])
        style = int(record["style"])
        front_path = relative_path(record, "front_layer")
        rear_path = relative_path(record, "rear_layer")
        back_path = relative_path(record, "back_view")

        front_before = load_rgba(front_path)
        rear_before = load_rgba(rear_path)
        back_before_hash = sha256(back_path)
        source_top = union_top(front_before, rear_before)

        front_after = fit_crown(front_before, source_top)
        rear_after = fit_crown(rear_before, source_top)

        before_front_array = np.array(front_before)
        after_front_array = np.array(front_after)
        before_rear_array = np.array(rear_before)
        after_rear_array = np.array(rear_after)
        lower_start = HAIRLINE_ANCHOR_ROW + 1
        if not np.array_equal(
            before_front_array[lower_start:], after_front_array[lower_start:]
        ):
            raise AssertionError(f"Lower front length changed: {category} {style}")
        if not np.array_equal(
            before_rear_array[lower_start:], after_rear_array[lower_start:]
        ):
            raise AssertionError(f"Lower rear length changed: {category} {style}")

        before_front_hash = sha256(front_path)
        before_rear_hash = sha256(rear_path)
        front_after.save(front_path, optimize=True)
        rear_after.save(rear_path, optimize=True)
        load_rgba(front_path)
        load_rgba(rear_path)
        if sha256(back_path) != back_before_hash:
            raise AssertionError(f"Approved back view changed: {back_path.name}")

        after_front_hash = sha256(front_path)
        after_rear_hash = sha256(rear_path)
        fitted_top = union_top(front_after, rear_after)
        if fitted_top != TARGET_CROWN_TOP:
            raise AssertionError(
                f"{category} {style:02d} crown begins at {fitted_top}"
            )

        source_record = report_records[(category, style)]
        source_record["pre_live_head_fit_front_sha256"] = before_front_hash
        source_record["pre_live_head_fit_rear_sha256"] = before_rear_hash
        source_record["front_sha256"] = after_front_hash
        source_record["rear_sha256"] = after_rear_hash
        source_record["back_sha256"] = back_before_hash
        source_record["live_head_source_crown_top"] = source_top
        source_record["live_head_fitted_crown_top"] = fitted_top
        source_record["live_head_lower_rows_unchanged_from"] = lower_start

        results.append(
            {
                "category": category,
                "style": style,
                "source_crown_top": source_top,
                "fitted_crown_top": fitted_top,
                "front_before_sha256": before_front_hash,
                "front_after_sha256": after_front_hash,
                "rear_before_sha256": before_rear_hash,
                "rear_after_sha256": after_rear_hash,
                "back_view_sha256": back_before_hash,
                "lower_front_rows_unchanged": True,
                "lower_rear_rows_unchanged": True,
                "back_view_byte_unchanged": True,
            }
        )

    source_report["live_head_fit"] = {
        "applied": True,
        "reason": (
            "Medium source hair used a full-size head envelope while the live "
            "Godot Human head renders at 29x41"
        ),
        "target_crown_top_row": TARGET_CROWN_TOP,
        "hairline_anchor_row": HAIRLINE_ANCHOR_ROW,
        "front_layers_changed": 52,
        "rear_layers_changed": 52,
        "back_views_changed": 0,
        "lower_medium_lengths_preserved": True,
        "generated_redraw_used": False,
    }
    SOURCE_REPORT_PATH.write_text(
        json.dumps(source_report, indent=2) + "\n",
        encoding="utf-8",
    )

    fit_report = {
        "passed": True,
        "project": "Dubyuchi toddler Human Medium hair",
        "styles_checked": len(results),
        "front_and_rear_files_changed": len(results) * 2,
        "back_views_byte_unchanged": len(results),
        "target_crown_top_row": TARGET_CROWN_TOP,
        "hairline_anchor_row": HAIRLINE_ANCHOR_ROW,
        "lower_rows_preserved_from": HAIRLINE_ANCHOR_ROW + 1,
        "canvas": list(CANVAS),
        "palette": ["#000000", "#FFFFFF", "transparent"],
        "records": results,
    }
    FIT_REPORT_PATH.write_text(
        json.dumps(fit_report, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        "Fitted 52 Medium front/rear pairs; preserved all 52 back views and "
        "every lower row below the crown anchor."
    )


if __name__ == "__main__":
    main()
