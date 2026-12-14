#!/usr/bin/env python3
"""Validate dresser footprint collision without touching dresser artwork."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCENES = ROOT / "scenes" / "interactables"
ASSETS = ROOT / "assets" / "furniture" / "toddler_dressers"

EXPECTED = {
    "classic_wood": {
        "interaction_size": (156.0, 56.0),
        "interaction_position": (-10.0, 60.0),
        "footprint_size": (126.0, 16.0),
        "footprint_position": (-10.0, 80.0),
    },
    "white": {
        "interaction_size": (160.0, 56.0),
        "interaction_position": (-8.0, 60.0),
        "footprint_size": (132.0, 16.0),
        "footprint_position": (-8.0, 80.0),
    },
    # This is the dark cubby/bin dresser visible in the test room.
    "cubby_bins": {
        "interaction_size": (170.0, 56.0),
        "interaction_position": (-8.0, 60.0),
        "footprint_size": (140.0, 16.0),
        "footprint_position": (-8.0, 80.0),
    },
    "cute_bear": {
        "interaction_size": (142.0, 56.0),
        "interaction_position": (-6.0, 62.0),
        "footprint_size": (114.0, 16.0),
        "footprint_position": (-6.0, 80.0),
    },
}

ART_HASHES = {
    "dresser_classic_wood_closed.png": "39f891bda7cdfb319678ecbc2c2ce894342e40b3a443957e2fb42cb8390e7312",
    "dresser_classic_wood_open.png": "5cb9de8a51fe0b0e13b9ba2f3ace2f7fcf5da29c9fdc71414a38d482c1b14299",
    "dresser_white_closed.png": "d1136e8dc6e7420173b046ca3172e43cda90463e0b3c0502cfda639fb8422a55",
    "dresser_white_open.png": "c85c1d927107626337a7d3e8060212eb88216c032d5b624aad49e7197a9b3f6d",
    "dresser_cubby_bins_closed.png": "fa510907f3a3d4326c781bae5b318cf07d83077e6c2d4e27d5bc411a361214da",
    "dresser_cubby_bins_open.png": "ade34b6ecf68069828785c27c727caacc3f81ca4fd776d6f6d470759528febca",
    "dresser_cute_bear_closed.png": "1981debe9282de9b5bee80d86db5b1a35520f58271aa49a84681c3f0fbb56594",
    "dresser_cute_bear_open.png": "afac8baf4aff637691c1b9903abd1c9413cf316421642d289221061e5b363dcb",
}

checks: list[dict[str, object]] = []


def check(name: str, passed: bool, detail: str = "") -> None:
    checks.append({"name": name, "passed": bool(passed), "detail": detail})


def vector(text: str, property_name: str) -> tuple[float, float] | None:
    match = re.search(
        rf"^{re.escape(property_name)}\s*=\s*Vector2\(([-0-9.]+),\s*([-0-9.]+)\)",
        text,
        re.MULTILINE,
    )
    if match is None:
        return None
    return float(match.group(1)), float(match.group(2))


base_scene = (SCENES / "dresser_interactable.tscn").read_text(encoding="utf-8")
script = (ROOT / "scripts" / "interactables" / "dresser_interactable.gd").read_text(
    encoding="utf-8"
)

check(
    "interaction detector is a non-physical Area2D",
    '[node name="DresserInteractable" type="Area2D"]' in base_scene,
)
check(
    "interaction detector uses only interactable layer 3",
    "collision_layer = 4\ncollision_mask = 0" in base_scene,
)
check(
    "physical collision is a separate StaticBody2D",
    '[node name="SolidBody" type="StaticBody2D" parent="."]' in base_scene,
)
check(
    "physical body uses world collision layer/mask",
    "collision_layer = 1\ncollision_mask = 1" in base_scene,
)
check("old shared collision_size path is removed", "collision_size" not in script)
for token in (
    "interaction_shape.position = interaction_area_position",
    "area_rectangle.size = interaction_area_size",
    "solid_shape.position = physical_footprint_position",
    "solid_rectangle.size = physical_footprint_size",
):
    check(f"separate collision configuration: {token}", token in script)

room = (ROOT / "scenes" / "universal_interaction_test_room.tscn").read_text(
    encoding="utf-8"
)
for variant, expected in EXPECTED.items():
    scene_path = SCENES / f"toddler_dresser_{variant}.tscn"
    check(f"{variant} dresser scene exists", scene_path.is_file())
    if not scene_path.is_file():
        continue
    scene = scene_path.read_text(encoding="utf-8")
    actual = {
        "interaction_size": vector(scene, "interaction_area_size"),
        "interaction_position": vector(scene, "interaction_area_position"),
        "footprint_size": vector(scene, "physical_footprint_size"),
        "footprint_position": vector(scene, "physical_footprint_position"),
    }
    for key, expected_value in expected.items():
        check(
            f"{variant} {key} is explicit",
            actual[key] == expected_value,
            f"expected {expected_value}, got {actual[key]}",
        )
    interaction_size = actual["interaction_size"]
    footprint_size = actual["footprint_size"]
    footprint_position = actual["footprint_position"]
    if interaction_size and footprint_size and footprint_position:
        check(
            f"{variant} physical footprint is shallower than detector",
            footprint_size[1] <= 16.0
            and footprint_size[1] < interaction_size[1]
            and footprint_size[0] < interaction_size[0],
        )
        check(
            f"{variant} physical footprint stays at dresser base",
            72.0 <= footprint_position[1] <= 88.0,
            str(footprint_position),
        )
    check(
        f"Universal Interaction Test Room contains {variant}",
        f"toddler_dresser_{variant}.tscn" in room,
    )

for filename, expected_hash in ART_HASHES.items():
    path = ASSETS / filename
    actual_hash = hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else "missing"
    check(
        f"dresser art unchanged: {filename}",
        actual_hash == expected_hash,
        actual_hash,
    )

failures = [item for item in checks if not item["passed"]]
report = {
    "system": "Dresser Physical Footprint / Interaction Area Separation",
    "status": "PASS" if not failures else "FAIL",
    "checks_total": len(checks),
    "checks_passed": len(checks) - len(failures),
    "checks_failed": len(failures),
    "note": "The dark dresser in this build is the cubby_bins variant; the current test room contains four dresser scenes, not a separate fifth dark scene.",
    "checks": checks,
}
(ROOT / "DRESSER_COLLISION_VALIDATION.json").write_text(
    json.dumps(report, indent=2) + "\n", encoding="utf-8"
)
print(json.dumps({key: value for key, value in report.items() if key != "checks"}, indent=2))
if failures:
    for failure in failures:
        print(f"FAIL: {failure['name']} — {failure['detail']}")
    raise SystemExit(1)
