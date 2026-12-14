#!/usr/bin/env python3
"""Validate the universal interaction framework and approved modular bed."""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
BED_ROOT = ROOT / "assets" / "furniture" / "toddler_bed_approved"
EXPECTED_SOURCE_HASHES = {
    "source/approved_blanket_motion_source.png": "0b24e159ac58b336819f0fcec2801bbea95cae7154cfdd8102918e0b36207c3f",
    "source/approved_enter_bed_reference.png": "1e91b26e4db2dee5b0427f92294cfff4d58970bee7765fb4962500d7c3dbae5e",
    "source/approved_exit_messy_reference.png": "fc6eb024cfeefda4130f765cf5797ce6edd5070a239e42b7fe5460236c4a69bc",
}
FRAME_VARIANTS = ["cream", "light_wood", "dark_wood", "white", "pink", "gray"]
PILLOW_VARIANTS = ["white", "cream", "green", "blue", "pink", "patterned"]
BLANKET_VARIANTS = ["cream", "blue", "green", "pink", "red", "stars", "dots", "plain"]

checks: list[dict[str, object]] = []


def check(name: str, condition: bool, detail: str = "") -> None:
    checks.append({"name": name, "passed": bool(condition), "detail": detail})


def text(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


for relative, expected_hash in EXPECTED_SOURCE_HASHES.items():
    source = BED_ROOT / relative
    check(f"approved source installed: {relative}", source.is_file())
    actual_hash = sha256(source) if source.is_file() else "missing"
    check(f"approved source byte-identical: {relative}", actual_hash == expected_hash, actual_hash)

animation_sources = {
    "approved_headless_body_source.png": "22bcc40c09fd06bbaf1bdf2c5874af9d28f216590ea3e490c2ac15f6c30c80b9",
    "approved_head_attachment_reference.png": "a0edbf8642fb186702477edb7443b0c46c45f0b7ccbfc7d943011af40a9210da",
}
for filename, expected_hash in animation_sources.items():
    source = ROOT / "assets" / "animations" / "toddler_bed" / filename
    check(f"animation source installed: {filename}", source.is_file())
    actual_hash = sha256(source) if source.is_file() else "missing"
    check(f"animation source byte-identical: {filename}", actual_hash == expected_hash, actual_hash)

old_targets = [
    ROOT / "assets" / "furniture" / "beds" / "bed_clean_messy_reference_sheet.png",
    ROOT / "scenes" / "interactables" / "bed_cream_toddler.tscn",
    ROOT / "scenes" / "interactables" / "bed_star_toddler.tscn",
]
check(
    "old toddler beds removed",
    all(not path.exists() for path in old_targets),
    ", ".join(str(path.relative_to(ROOT)) for path in old_targets if path.exists()),
)

expected_assets: list[Path] = []
expected_assets.extend(BED_ROOT / "base" / f"bed_base_{name}.png" for name in FRAME_VARIANTS)
expected_assets.extend(BED_ROOT / "pillows" / f"pillow_{name}.png" for name in PILLOW_VARIANTS)
for blanket in BLANKET_VARIANTS:
    expected_assets.extend(
        BED_ROOT / "blankets" / blanket / f"blanket_{blanket}_{index}.png"
        for index in range(4)
    )
check("all modular bed assets exist", all(path.is_file() for path in expected_assets))

sizes: set[tuple[int, int]] = set()
has_alpha = True
for path in expected_assets:
    if not path.is_file():
        continue
    with Image.open(path) as image:
        sizes.add(image.size)
        has_alpha = has_alpha and image.mode in ("RGBA", "LA")
check("all modular layers use one aligned canvas", sizes == {(192, 380)}, str(sorted(sizes)))
check("all modular layers preserve transparency", has_alpha)
check(
    "frame variants are visibly distinct files",
    len({sha256(BED_ROOT / "base" / f"bed_base_{name}.png") for name in FRAME_VARIANTS}) == len(FRAME_VARIANTS),
)
check(
    "pillow variants are visibly distinct files",
    len({sha256(BED_ROOT / "pillows" / f"pillow_{name}.png") for name in PILLOW_VARIANTS}) == len(PILLOW_VARIANTS),
)
for blanket in BLANKET_VARIANTS:
    frames = [BED_ROOT / "blankets" / blanket / f"blanket_{blanket}_{index}.png" for index in range(4)]
    check(
        f"{blanket} blanket has four distinct transition frames",
        all(path.is_file() for path in frames)
        and len({sha256(path) for path in frames}) == 4,
    )

body_atlas = ROOT / "assets" / "animations" / "toddler_bed" / "shared_headless_body_atlas.png"
with Image.open(body_atlas) as image:
    body_size = image.size
check("shared headless body atlas is 8 aligned frames", body_size == (1792, 400), str(body_size))

transition_preview = BED_ROOT / "previews" / "approved_clean_to_messy_preview.png"
with Image.open(transition_preview) as image:
    transition_preview_size = image.size
check(
    "clean-to-messy preview contains four aligned bed frames",
    transition_preview_size == (768, 380),
    str(transition_preview_size),
)
check(
    "animated clean-to-messy preview exists",
    (BED_ROOT / "previews" / "approved_clean_to_messy_preview.gif").is_file(),
)

interactable = text("scripts/interaction/interactable.gd")
for method in (
    "can_interact", "get_available_interactions", "perform_interaction",
    "get_persistent_state", "apply_persistent_state",
):
    check(f"interactable contract: {method}", f"func {method}" in interactable)

detector = text("scripts/interaction/player_interaction_detector.gd")
check(
    "detector contains no bed-specific behavior",
    re.search(r"\bbed\b|BedInteractable", detector, re.IGNORECASE) is None,
)
for token in ("area_entered.connect", "area_exited.connect", "get_current_target", "target_hysteresis"):
    check(f"detector behavior: {token}", token in detector)

bed_script = text("scripts/interactables/bed_interactable.gd")
for token in (
    'FRAME_VARIANTS', 'PILLOW_VARIANTS', 'BLANKET_VARIANTS',
    '&"sleep"', '&"make_bed"', 'preview_clean_to_messy',
    'SharedHeadlessBodyAnimation', 'begin_bed_animation', 'end_bed_animation',
    'frame_variant', 'pillow_variant', 'blanket_variant',
):
    check(f"modular bed behavior: {token}", token in bed_script)

bed_scene = text("scenes/interactables/bed_interactable.tscn")
for node in (
    'name="BedBase"', 'name="Pillow"', 'name="BlanketBack"',
    'name="BlanketFront"', 'name="SharedHeadlessBodyAnimation"',
    'name="HeadAttachment"', 'name="HumanHead"', 'name="ElfHead"',
):
    check(f"modular bed scene node: {node}", node in bed_scene)
check("bed uses universal interaction collision layer", "collision_layer = 4" in bed_scene)

player_script = text("scripts/player_character.gd")
check(
    "player exposes reusable head attachment handoff",
    "func begin_bed_animation" in player_script and "head_joint.reparent(head_attachment" in player_script,
)
check(
    "player restores the same modular head after bed animation",
    "func end_bed_animation" in player_script and "head_joint.reparent(_bed_head_original_parent" in player_script,
)

room = text("scenes/universal_interaction_test_room.tscn")
check("dedicated interaction test room exists", "UniversalInteractionTestRoom" in room)
check("test room uses current toddler", 'path="res://scenes/player_character.tscn"' in room)
check("test room uses only new approved modular bed", room.count("modular_toddler_bed.tscn") == 1)
check("test room contains no old bed references", "bed_cream_toddler" not in room and "bed_star_toddler" not in room)
for placeholder in ("Beds", "Chairs", "Toilets", "Doors", "Storage", "OtherInteractables"):
    check(f"test room extension point: {placeholder}", f'name="{placeholder}"' in room)

room_script = text("scripts/interaction/universal_interaction_test_room.gd")
for control in ("KEY_M", "KEY_Z", "KEY_X", "KEY_C", "KEY_V", "KEY_B", "KEY_N", "KEY_W"):
    check(f"test-room variant/animation control: {control}", control in room_script)

prompt = text("scripts/interaction/interaction_prompt.gd")
check("prompt hides without interactions", "prompt_panel.visible = false" in prompt)
check("prompt supports multi-action menu", "interaction_options_requested" in prompt)

runtime_test = text("tests/universal_interaction_test.gd")
for requirement in (
    "Approved bed is detected", "Enter sequence reaches sleeping",
    "Blanket stays messy after getting out", "Make Bed finishes on clean frame",
    "Frame, pillow, and blanket variants are independently switchable",
    "Walking away clears target",
):
    check(f"runtime coverage declared: {requirement}", requirement in runtime_test)

project = text("project.godot")
check("interact input action configured", "interact={" in project)
check("nearest texture filtering preserved", "default_texture_filter=0" in project)

failures = [entry for entry in checks if not entry["passed"]]
report = {
    "system": "Dubyuchi Universal Interaction + Approved Modular Toddler Bed",
    "status": "PASS" if not failures else "FAIL",
    "checks_total": len(checks),
    "checks_passed": len(checks) - len(failures),
    "checks_failed": len(failures),
    "modular_canvas": [192, 380],
    "frame_variants": FRAME_VARIANTS,
    "pillow_variants": PILLOW_VARIANTS,
    "blanket_variants": BLANKET_VARIANTS,
    "checks": checks,
}
(ROOT / "UNIVERSAL_INTERACTION_VALIDATION.json").write_text(
    json.dumps(report, indent=2) + "\n", encoding="utf-8"
)
print(json.dumps({key: report[key] for key in report if key != "checks"}, indent=2))
if failures:
    for failure in failures:
        print(f"FAIL: {failure['name']} — {failure['detail']}")
    raise SystemExit(1)
