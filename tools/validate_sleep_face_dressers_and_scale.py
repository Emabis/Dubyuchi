#!/usr/bin/env python3
"""Static validation for sleeping face, toddler dressers, and scale plan."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "assets" / "furniture" / "toddler_dressers"
VARIANTS = ["classic_wood", "white", "cubby_bins", "cute_bear"]
checks: list[dict[str, object]] = []


def check(name: str, passed: bool, detail: str = "") -> None:
    checks.append({"name": name, "passed": bool(passed), "detail": detail})


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


player = (ROOT / "scripts" / "player_character.gd").read_text(encoding="utf-8")
check(
    "sleep freezes center blink frame",
    'int(sprite.sprite_frames.get_frame_count(&"blink")) >> 1' in player,
    "Sleeping must not freeze the final reopened-eye frame.",
)
check("sleep eye force remains face-only", "func _freeze_closed_eyes" in player)

for variant in VARIANTS:
    paths = {
        state: ASSET_ROOT / f"dresser_{variant}_{state}.png"
        for state in ("closed", "open")
    }
    check(f"{variant} closed/open sprites exist", all(path.is_file() for path in paths.values()))
    sizes: set[tuple[int, int]] = set()
    alpha_ok = True
    for path in paths.values():
        if not path.is_file():
            continue
        with Image.open(path) as image:
            sizes.add(image.size)
            alpha_ok = alpha_ok and image.mode == "RGBA" and image.getchannel("A").getextrema()[0] == 0
    check(f"{variant} states share 192x192 canvas", sizes == {(192, 192)}, str(sizes))
    check(f"{variant} states retain transparency", alpha_ok)
    check(
        f"{variant} open state is visibly distinct",
        all(path.is_file() for path in paths.values())
        and digest(paths["closed"]) != digest(paths["open"]),
    )

script = (ROOT / "scripts" / "interactables" / "dresser_interactable.gd").read_text(encoding="utf-8")
for token in (
    "extends Interactable", '&"open"', '&"close"',
    "get_persistent_state", "apply_persistent_state", "drawer_state_changed",
):
    check(f"dresser reusable behavior: {token}", token in script)

room = (ROOT / "scenes" / "universal_interaction_test_room.tscn").read_text(encoding="utf-8")
for variant in VARIANTS:
    scene_token = f"toddler_dresser_{variant}.tscn"
    check(f"test room contains {variant}", scene_token in room)

detector = (ROOT / "scripts" / "interaction" / "player_interaction_detector.gd").read_text(encoding="utf-8")
check(
    "player detector remains furniture-agnostic",
    "DresserInteractable" not in detector and "dresser" not in detector.lower(),
)

plan_path = ROOT / "docs" / "LIFE_STAGE_AND_FURNITURE_SCALE_PLAN.md"
check("life-stage scale plan exists", plan_path.is_file())
plan = plan_path.read_text(encoding="utf-8") if plan_path.is_file() else ""
for stage in ("Toddler", "Child", "Teen", "Adult", "Elder"):
    check(f"scale plan includes {stage}", stage in plan)
check("scale plan forbids actor-driven furniture scaling", "never changes size" in plan)
check("scale plan leaves current toddler unresized", "no resize in this pass" in plan)

failures = [item for item in checks if not item["passed"]]
report = {
    "system": "Sleeping Face + Toddler Dresser + Life-Stage Scale Plan",
    "status": "PASS" if not failures else "FAIL",
    "checks_total": len(checks),
    "checks_passed": len(checks) - len(failures),
    "checks_failed": len(failures),
    "checks": checks,
}
(ROOT / "SLEEP_DRESSER_SCALE_VALIDATION.json").write_text(
    json.dumps(report, indent=2) + "\n", encoding="utf-8"
)
print(json.dumps({key: value for key, value in report.items() if key != "checks"}, indent=2))
if failures:
    for failure in failures:
        print(f"FAIL: {failure['name']} — {failure['detail']}")
    raise SystemExit(1)
