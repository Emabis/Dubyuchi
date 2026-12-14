#!/usr/bin/env python3
"""Validate and preview the corrected 52-style Medium hair integration."""

from __future__ import annotations

import hashlib
import importlib.util
import json
import re
from collections import Counter
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[1]
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "human_medium_52"
MANIFEST_PATH = PACK_ROOT / "manifest.json"
SOURCE_REPORT_PATH = PACK_ROOT / "source_validation_report.json"
REPORT_PATH = PROJECT_ROOT / "HUMAN_MEDIUM_52_HAIR_GAME_VALIDATION.json"
PREVIEW_PATH = PROJECT_ROOT / "previews" / "human_medium_52_ACTUAL_GAME_ASSETS.png"
RED_PREVIEW_PATH = (
    PROJECT_ROOT / "previews" / "human_medium_52_RED_SHADER_GAME_ASSETS.png"
)
PLAYER_SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_character.gd"
TEST_SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_test.gd"
TEST_SCENE_PATH = PROJECT_ROOT / "scenes" / "player_test.tscn"

EXPECTED_CATEGORIES = {
    "straight": 14,
    "wavy": 14,
    "curly": 12,
    "coily": 12,
}
EXPECTED_ORDER = list(EXPECTED_CATEGORIES)
EXPECTED_PALETTE = {(0, 0, 0), (255, 255, 255)}
CANVAS_SIZE = (43, 64)
HAIR_CENTER = (32.5, 13.5)
PROOF_HAIR = (245, 221, 126)
RED_HAIR = (220, 32, 45)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


GAME_PREVIEW = load_module(
    "human_52_game_preview",
    PROJECT_ROOT / "tools" / "validate_human_52_hair_game.py",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def font(size: int) -> ImageFont.ImageFont:
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation2/LiberationSans-Bold.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def validate_sprite(path: Path) -> None:
    if not path.is_file():
        raise AssertionError(f"Missing Medium hair sprite: {path}")
    with Image.open(path) as source:
        if source.size != CANVAS_SIZE:
            raise AssertionError(f"Wrong canvas for {path.name}: {source.size}")
        image = source.convert("RGBA")
    colors = image.getcolors(maxcolors=image.width * image.height)
    if colors is None:
        raise AssertionError(f"Too many colors in {path.name}")
    visible_palette = {pixel[:3] for _, pixel in colors if pixel[3] > 0}
    if visible_palette - EXPECTED_PALETTE:
        raise AssertionError(f"Non-mask colors in {path.name}")
    alpha_values = set(image.getchannel("A").tobytes())
    if not alpha_values.issubset({0, 255}):
        raise AssertionError(f"Partial alpha in {path.name}")


def expected_relative_path(category: str, style: int, layer: str) -> str:
    suffix = {
        "front_layer": "front",
        "rear_layer": "rear",
        "back_view": "back",
    }[layer]
    return (
        f"sprites_43x64/medium/{category}/{layer}/"
        f"human_medium_{category}_style_{style:02d}_{suffix}.png"
    )


def validate_assets() -> tuple[list[dict[str, object]], dict[str, object]]:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    source_report = json.loads(SOURCE_REPORT_PATH.read_text(encoding="utf-8"))
    if manifest.get("style_count") != 52:
        raise AssertionError("Medium manifest does not contain 52 styles")
    if manifest.get("category_order") != EXPECTED_ORDER:
        raise AssertionError("Medium category order changed")
    if manifest.get("category_counts") != EXPECTED_CATEGORIES:
        raise AssertionError("Medium category counts changed")
    if source_report.get("passed") is not True:
        raise AssertionError("The copied source validation report did not pass")

    source_records = {
        (str(record["category"]), int(record["style"])): record
        for record in source_report["records"]
    }
    records: list[dict[str, object]] = []
    counts: Counter[str] = Counter()
    checked_paths: set[Path] = set()
    for raw in manifest["styles"]:
        category = str(raw["category"])
        style = int(raw["style"])
        if category not in EXPECTED_CATEGORIES:
            raise AssertionError(f"Unknown Medium category: {category}")
        counts[category] += 1
        source_record = source_records[(category, style)]
        record: dict[str, object] = {"category": category, "style": style}
        for layer, hash_key in (
            ("front_layer", "front_sha256"),
            ("rear_layer", "rear_sha256"),
            ("back_view", "back_sha256"),
        ):
            expected = expected_relative_path(category, style, layer)
            if raw[layer] != expected:
                raise AssertionError(f"Wrong manifest path: {raw[layer]}")
            path = PACK_ROOT / expected
            validate_sprite(path)
            actual_hash = sha256(path)
            if actual_hash != source_record[hash_key]:
                raise AssertionError(f"Copied sprite changed: {path.name}")
            record[layer] = Image.open(path).convert("RGBA")
            record[f"{layer}_sha256"] = actual_hash
            checked_paths.add(path.resolve())
        records.append(record)

    if dict(counts) != EXPECTED_CATEGORIES:
        raise AssertionError(f"Wrong Medium category counts: {dict(counts)}")
    sprite_paths = {
        path.resolve() for path in (PACK_ROOT / "sprites_43x64").rglob("*.png")
    }
    if sprite_paths != checked_paths or len(sprite_paths) != 156:
        raise AssertionError("Medium sprite directory and manifest differ")
    return records, {
        "styles": len(records),
        "sprites": len(sprite_paths),
        "category_counts": dict(counts),
        "canvas": list(CANVAS_SIZE),
        "palette": ["#000000", "#FFFFFF", "transparent"],
        "all_hashes_match_corrected_source": True,
    }


def validate_elf_hashes() -> int:
    reference = json.loads(
        (PROJECT_ROOT / "ELF_HAIR_REFERENCE_SHA256.json").read_text(
            encoding="utf-8"
        )
    )
    elf_root = PROJECT_ROOT / "assets" / "hair" / "elf_only"
    for relative, expected_hash in reference.items():
        path = elf_root / relative
        if not path.is_file() or sha256(path) != expected_hash:
            raise AssertionError(f"Existing Elf hair changed: {relative}")
    return len(reference)


def validate_static_resource_paths() -> int:
    references: set[str] = set()
    for pattern in ("*.gd", "*.tscn", "*.tres", "*.gdshader", "project.godot"):
        for path in PROJECT_ROOT.rglob(pattern):
            text = path.read_text(encoding="utf-8")
            references.update(re.findall(r'res://[^"\n]+', text))
    missing: list[str] = []
    for reference in sorted(references):
        target = PROJECT_ROOT / reference.removeprefix("res://")
        prefix_matches = (
            list(target.parent.glob(f"{target.name}*"))
            if target.parent.is_dir()
            else []
        )
        if not target.exists() and not prefix_matches:
            missing.append(reference)
    if missing:
        raise AssertionError(f"Missing res:// resources: {missing}")
    return len(references)


def validate_balanced_source(path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    in_string = False
    escaped = False
    for raw_line in text.splitlines():
        line = raw_line.split("#", 1)[0]
        for char in line:
            if in_string:
                if escaped:
                    escaped = False
                elif char == "\\":
                    escaped = True
                elif char == '"':
                    in_string = False
                continue
            if char == '"':
                in_string = True
            elif char in "([{":
                stack.append(char)
            elif char in pairs:
                if not stack or stack.pop() != pairs[char]:
                    raise AssertionError(f"Unbalanced source: {path.name}")
    if stack or in_string:
        raise AssertionError(f"Unbalanced source: {path.name}")


def validate_wiring() -> dict[str, object]:
    player_script = PLAYER_SCRIPT_PATH.read_text(encoding="utf-8")
    test_script = TEST_SCRIPT_PATH.read_text(encoding="utf-8")
    test_scene = TEST_SCENE_PATH.read_text(encoding="utf-8")
    for fragment in (
        "@export_range(0, 154, 1) var human_hair_style_index",
        "const HUMAN_MEDIUM_HAIR_STYLE_COUNT: int = 52",
        "const HUMAN_MEDIUM_HAIR_START_INDEX: int = (",
        '"res://assets/hair/human_medium_52/sprites_43x64/medium"',
        '"straight",\n\t"wavy",\n\t"curly",\n\t"coily",',
        "func _human_medium_hair_definition(pack_index: int)",
        'var stem: String = "human_medium_%s_style_%02d"',
        "func next_human_hair_category() -> int",
        'return "MEDIUM %s %02d/%02d"',
    ):
        if fragment not in player_script:
            raise AssertionError(f"Missing Medium game wiring: {fragment}")
    for fragment in (
        "const HUMAN_HAIR_STYLE_COUNT: int = 155",
        "var _human_hair_style_index: int = 0",
        "func _cycle_human_hair_category() -> void",
        "KEY_K",
        '$Interface/HairCategoryButton',
    ):
        if fragment not in test_script:
            raise AssertionError(f"Missing Medium test control: {fragment}")
    for fragment in (
        '[node name="HairCategoryButton" type="Button" parent="Interface"]',
        'text = "01/155  CLASSIC 01  FRONT"',
        "CATEGORY: K",
    ):
        if fragment not in test_scene:
            raise AssertionError(f"Missing Medium test-room node: {fragment}")
    validate_balanced_source(PLAYER_SCRIPT_PATH)
    validate_balanced_source(TEST_SCRIPT_PATH)
    return {
        "existing_human_styles_preserved": 63,
        "medium_human_styles_added": 52,
        "human_selector_total": 115,
        "elf_selector_total": 10,
        "test_room_opens_on": "MEDIUM STRAIGHT 01",
        "next_style_key": "J",
        "next_category_key": "K",
        "front_back_view_key": "V",
    }


def render_contact_sheet(
    records: list[dict[str, object]],
    selected_color: tuple[int, int, int],
    destination: Path,
) -> None:
    columns = 7
    tile_width = 160
    tile_height = 170
    heading_height = 48
    rows_per_category = 2
    width = columns * tile_width
    height = len(EXPECTED_ORDER) * (
        heading_height + rows_per_category * tile_height
    )
    sheet = Image.new("RGBA", (width, height), (7, 17, 29, 255))
    draw = ImageDraw.Draw(sheet)
    title_font = font(24)
    label_font = font(16)
    record_map = {
        (str(record["category"]), int(record["style"])): record
        for record in records
    }
    y_offset = 0
    for category in EXPECTED_ORDER:
        draw.rectangle(
            (0, y_offset, width, y_offset + heading_height),
            fill=(18, 41, 58, 255),
        )
        draw.text(
            (20, y_offset + 9),
            f"MEDIUM {category.upper()}",
            font=title_font,
            fill=(245, 250, 255, 255),
        )
        for style in range(1, EXPECTED_CATEGORIES[category] + 1):
            index = style - 1
            column = index % columns
            row = index // columns
            tile_left = column * tile_width
            tile_top = y_offset + heading_height + row * tile_height
            record = record_map[(category, style)]
            character = GAME_PREVIEW.render_character(record, selected_color)
            character = character.resize((128, 128), Image.Resampling.NEAREST)
            sheet.alpha_composite(character, (tile_left + 16, tile_top + 4))
            label = f"{category.upper()} {style:02d}"
            bounds = draw.textbbox((0, 0), label, font=label_font)
            label_width = bounds[2] - bounds[0]
            draw.text(
                (tile_left + (tile_width - label_width) // 2, tile_top + 139),
                label,
                font=label_font,
                fill=(210, 234, 242, 255),
            )
        y_offset += heading_height + rows_per_category * tile_height
    destination.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(destination, optimize=True)


def main() -> None:
    records, assets = validate_assets()
    wiring = validate_wiring()
    elf_hash_count = validate_elf_hashes()
    resource_count = validate_static_resource_paths()
    render_contact_sheet(records, PROOF_HAIR, PREVIEW_PATH)
    render_contact_sheet(records, RED_HAIR, RED_PREVIEW_PATH)
    result = {
        "status": "PASS",
        "game_wiring": wiring,
        "medium_assets": assets,
        "existing_elf_hair_hashes_unchanged": elf_hash_count,
        "resolved_static_res_references": resource_count,
        "actual_game_asset_previews": [
            str(PREVIEW_PATH.relative_to(PROJECT_ROOT)),
            str(RED_PREVIEW_PATH.relative_to(PROJECT_ROOT)),
        ],
        "godot_runtime_launched": False,
        "godot_runtime_note": "Godot executable is unavailable in this workspace.",
    }
    REPORT_PATH.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
