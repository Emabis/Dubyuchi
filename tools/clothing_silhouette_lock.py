#!/usr/bin/env python3
"""Capture or verify pixel-exact alpha silhouettes for every clothing PNG.

The fidelity repair is allowed to recolor existing opaque pixels only.  This
lock makes any accidental change to garment width, length, placement, limb
coverage, or transparent margins a hard failure.  The baseline may also name
an exact approved post-repair alpha record for a narrowly documented fit fix.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from collections import Counter
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets" / "clothing"
DEFAULT_BASELINE = ROOT / "CLOTHING_FIDELITY_SILHOUETTE_BASELINE.json"


def record_for(path: Path) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    alpha = image.getchannel("A")
    bbox = alpha.getbbox()
    opaque = sum(1 for value in alpha.get_flattened_data() if value)
    return {
        "size": [image.width, image.height],
        "alpha_sha256": hashlib.sha256(alpha.tobytes()).hexdigest(),
        "opaque_pixels": opaque,
        "bbox": list(bbox) if bbox else None,
    }


def inventory() -> dict[str, dict[str, object]]:
    return {
        path.relative_to(ROOT).as_posix(): record_for(path)
        for path in sorted(ASSET_ROOT.rglob("*.png"))
    }


def capture(output: Path) -> int:
    files = inventory()
    category_counts = Counter(path.split("/")[2] for path in files)
    payload = {
        "rule": "RGB may change; alpha bytes, size, bbox, and opaque-pixel count may not change",
        "file_count": len(files),
        "category_counts": dict(sorted(category_counts.items())),
        "files": files,
    }
    output.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "status": "captured",
        "baseline": output.relative_to(ROOT).as_posix(),
        "file_count": len(files),
        "category_counts": payload["category_counts"],
    }, indent=2))
    return 0


def verify(baseline_path: Path) -> int:
    baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
    expected = baseline["files"]
    actual = inventory()
    allowed_exceptions = baseline.get("allowed_alpha_exceptions", {})
    errors: list[dict[str, object]] = []
    accepted_exceptions: list[str] = []

    for relative in sorted(set(expected) | set(actual)):
        if relative not in expected:
            errors.append({"file": relative, "error": "new PNG not present in silhouette baseline"})
            continue
        if relative not in actual:
            errors.append({"file": relative, "error": "baseline PNG is missing"})
            continue
        expected_record = expected[relative]
        allowed_record = allowed_exceptions.get(relative)
        if allowed_record and all(
            actual[relative][key] == allowed_record[key]
            for key in ("size", "alpha_sha256", "opaque_pixels", "bbox")
        ):
            expected_record = allowed_record
            accepted_exceptions.append(relative)
        differences = {
            key: {"expected": expected_record[key], "actual": actual[relative][key]}
            for key in ("size", "alpha_sha256", "opaque_pixels", "bbox")
            if expected_record[key] != actual[relative][key]
        }
        if differences:
            errors.append({"file": relative, "differences": differences})

    report = {
        "status": "failed" if errors else "passed",
        "checked_files": len(expected),
        "geometry_fields": ["size", "alpha_sha256", "opaque_pixels", "bbox"],
        "accepted_documented_exceptions": accepted_exceptions,
        "errors": errors,
    }
    report_path = ROOT / "CLOTHING_FIDELITY_SILHOUETTE_VALIDATION.json"
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "status": report["status"],
        "checked_files": report["checked_files"],
        "error_count": len(errors),
        "accepted_exception_count": len(accepted_exceptions),
        "report": report_path.relative_to(ROOT).as_posix(),
    }, indent=2))
    return 1 if errors else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("capture", "verify"))
    parser.add_argument("--baseline", type=Path, default=DEFAULT_BASELINE)
    args = parser.parse_args()
    baseline = args.baseline if args.baseline.is_absolute() else ROOT / args.baseline
    return capture(baseline) if args.mode == "capture" else verify(baseline)


if __name__ == "__main__":
    raise SystemExit(main())
