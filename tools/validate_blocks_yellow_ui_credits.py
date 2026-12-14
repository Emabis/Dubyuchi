#!/usr/bin/env python3
"""Static guardrails for the block toy, yellow UI, Credits room, and protected files."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
FAILURES: list[str] = []
PASSES: list[str] = []

PROTECTED_HASHES = {
    "scripts/player_character.gd": "df9ada9c03c53220e9fdac85ea218d8adb2c21e2ae815c9d281e5f306cd78d7c",
    "scripts/data/character_data.gd": "cc8ba2b082c8a3a24d752016258e6ac751ebbcae8613eac5510291de44545f9f",
    "scripts/interactables/bed_interactable.gd": "74201d9165926fa72c6926327fc48414f8b15b56f33287dc2f0c65f9964efa6d",
    "scenes/interactables/bed_interactable.tscn": "3f7b7c717fbf3dcd77490de1052c9b66bcb78ce1dfac13be514deec32e312ef4",
    "scripts/interactables/dresser_interactable.gd": "939e84b82ff14f42a815882214af9081c9c74db2bbd5ddda8c348ed2fa10d569",
    "scenes/interactables/dresser_interactable.tscn": "d380eebe9cc461a5d77c15fc3ac7d7fa1cc9a3d42608eabcf7d3c710839fdc30",
}


def check(condition: bool, message: str) -> None:
    (PASSES if condition else FAILURES).append(message)


def text(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def aggregate(folder: str) -> str:
    digest = hashlib.sha256()
    for path in sorted((ROOT / folder).rglob("*")):
        if path.is_file() and path.suffix.lower() in {".png", ".tres"}:
            digest.update(path.relative_to(ROOT).as_posix().encode())
            digest.update(path.read_bytes())
    return digest.hexdigest()


def validate() -> None:
    for relative, expected in PROTECTED_HASHES.items():
        path = ROOT / relative
        check(path.is_file(), f"protected file exists: {relative}")
        if path.is_file():
            check(sha(path) == expected, f"protected file unchanged: {relative}")

    check(
        aggregate("assets/furniture/toddler_bed_approved")
        == "568e932927de490fb976c781f6d302e5fdc5f702e5d322e09077f8bfa09305e5",
        "bed artwork and variants are unchanged",
    )
    check(
        aggregate("assets/furniture/toddler_dressers")
        == "5db5d037e0b6e526ec53c5c830c8b6c006402caca4090331b464e927770d814b",
        "dresser artwork and variants are unchanged",
    )

    player_scene = text("scenes/player_character.tscn")
    check("size = Vector2(16, 4)" in player_scene,
          "player physics collider is reduced to a shallow feet-scale rectangle")
    check("position = Vector2(0, 30)" in player_scene,
          "player physics collider sits at the toddler feet instead of the full body")

    yellow_dir = ROOT / "assets/ui/complete_ui_essential_pack/yellow"
    yellow_files = [p.name.lower() for p in yellow_dir.rglob("*") if p.is_file()]
    check(bool(yellow_files), "yellow UI pack assets are installed")
    check(not any(token in name for name in yellow_files for token in ("blue", "gray", "grey", "orange")),
          "installed UI subset contains no blue, gray, or orange assets")
    all_relevant = "\n".join(
        text(path) for path in (
            "scripts/minigames/building_blocks_minigame.gd",
            "scripts/ui/test_room_furniture_controls.gd",
            "scripts/ui/credits_room.gd",
            "scenes/universal_interaction_test_room.tscn",
            "assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres",
        )
    ).lower()
    check("yellow_ui_theme.tres" in all_relevant, "all new UI surfaces use the shared yellow theme")
    check(not any(f"ui_flat_{token}" in all_relevant for token in ("blue", "gray", "grey", "orange")),
          "new UI references no alternate-color pack family")
    theme = text("assets/ui/complete_ui_essential_pack/yellow/yellow_ui_theme.tres")
    for state in ("normal", "hover", "pressed", "focus"):
        check(f"Button/styles/{state}" in theme, f"yellow buttons define {state} feedback")

    toy_scene = text("scenes/interactables/building_blocks_toy.tscn")
    toy_script = text("scripts/interactables/building_blocks_toy.gd")
    minigame = text("scripts/minigames/building_blocks_minigame.gd")
    block = text("scripts/minigames/draggable_toy_block.gd")
    room = text("scenes/universal_interaction_test_room.tscn")
    room_script = text("scripts/interaction/universal_interaction_test_room.gd")
    check('"Play With Blocks"' in toy_script, "world action is Play With Blocks")
    check("collision_layer = 4" in toy_scene and "collision_mask = 0" in toy_scene,
          "toy interaction area is nonblocking")
    check('name="SolidBody"' in toy_scene and "collision_layer = 1" in toy_scene,
          "toy has a separate physical floor footprint")
    check("building_blocks_toy.tscn" in room, "block pile is placed in the Universal test room")
    check("extends RigidBody2D" in block and "PhysicsMaterial" in block,
          "individual blocks use real rigid-body toy physics")
    for feature in ("begin_drag", "_finish_drag", "reset_blocks", "clear_build", "ROTATION_STEP"):
        check(feature in minigame, f"playable block feature exists: {feature}")
    for button in ("BackButton", "ResetButton", "ClearButton"):
        check(button in minigame, f"working yellow minigame control exists: {button}")
    check("begin_external_interaction" in minigame and "end_external_interaction" in minigame,
          "minigame uses existing movement lock/restoration hooks")
    check("signal play_progress" in minigame and "Fun %.2f / Creativity %.2f / Motor %.2f" in room_script,
          "Fun, Creativity, and Motor are clean hooks only")
    check("CharacterData." not in minigame and "CharacterData." not in room_script
          and 'preload("res://scripts/data/character_data.gd")' not in room_script,
          "toy does not couple to CharacterData")

    furniture = text("scripts/ui/test_room_furniture_controls.gd")
    for button in (
        "BedSelector", "DresserSelector", "CleanButton", "MessyButton",
        "ClosedButton", "OpenButton", "CreditsButton",
    ):
        check(button in furniture, f"furniture UI contains working control: {button}")
    for prefix in ("Frame", "Pillow", "Blanket", "Style"):
        check(f'"{prefix}"' in furniture and 'prefix + "Previous"' in furniture
              and 'prefix + "Next"' in furniture,
              f"furniture UI builds working Previous/Next controls: {prefix}")
    check("cycle_frame_variant" in furniture and "cycle_pillow_variant" in furniture
          and "cycle_blanket_variant" in furniture,
          "clickable bed controls call the existing independent variant API")
    check("set_drawer_state" in furniture, "dresser toggle calls the existing drawer API")

    catalog = json.loads(text("data/credits_catalog.json"))
    catalog_dump = json.dumps(catalog, ensure_ascii=False)
    exact_values = (
        "Complete UI Essential Pack Free",
        "Crusenho Agus Hennihuno",
        "https://crusenho.itch.io",
        "Creative Commons Attribution 4.0 International (CC BY 4.0)",
        "https://creativecommons.org/licenses/by/4.0/",
        "UI assets may be resized, cropped, or adapted for use in Dubyuchi.",
    )
    for value in exact_values:
        check(value in catalog_dump, f"Credits data preserves exact required text: {value}")
    categories = catalog.get("category_order", [])
    check(categories == ["DUBYUCHI", "THIRD-PARTY ASSETS", "LICENSES"],
          "Credits data uses expandable category structure")
    credits = text("scripts/ui/credits_room.gd")
    check("ScrollContainer.new()" in credits and "credits_catalog.json" in credits,
          "Credits room is scrollable and data-driven")
    check("OS.shell_open(url)" in credits, "credit buttons use OS.shell_open")
    check("push_error(failure_message)" in credits,
          "browser failures print a clear Godot error")
    check("CURSOR_POINTING_HAND" in credits and "pressed.connect(_open_url.bind" in credits,
          "credit links have hover/cursor feedback and real handlers")
    check("_previous_scene" in credits and "PROCESS_MODE_DISABLED" in credits,
          "Credits Back preserves and restores the exact prior room")

    runtime_test = text("tests/building_blocks_yellow_ui_credits_test.gd")
    for phrase in (
        "approaching selects the block pile", "three individual physics blocks",
        "an unbalanced block falls", "Reset returns blocks", "Back restores normal",
        "creator store is an obvious clickable", "Credits Back restores",
    ):
        check(phrase in runtime_test, f"runtime regression covers: {phrase}")


def main() -> int:
    validate()
    report = {
        "suite": "building blocks + yellow UI + credits",
        "passed": len(PASSES),
        "failed": len(FAILURES),
        "failures": FAILURES,
    }
    (ROOT / "BLOCKS_YELLOW_UI_CREDITS_VALIDATION.json").write_text(
        json.dumps(report, indent=2) + "\n", encoding="utf-8"
    )
    for message in PASSES:
        print(f"PASS: {message}")
    for message in FAILURES:
        print(f"FAIL: {message}")
    print(f"RESULT: {len(PASSES)} passed, {len(FAILURES)} failed")
    return 1 if FAILURES else 0


if __name__ == "__main__":
    raise SystemExit(main())
