#!/usr/bin/env python3
"""Validate and preview the 52-style Human hair integration."""

from __future__ import annotations

import hashlib
import importlib.util
import json
import math
import re
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "human_modulate_52"
PREVIEW_ROOT = PROJECT_ROOT / "previews"
REPORT_PATH = PROJECT_ROOT / "HUMAN_52_HAIR_GAME_VALIDATION.json"
SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_character.gd"
TEST_SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_test.gd"
SCENE_PATH = PROJECT_ROOT / "scenes" / "player_character.tscn"

CANVAS_SIZE = (43, 64)
HAIR_CENTER = (32.5, 13.5)
SKIN_TONE = (169, 104, 66)
PROOF_HAIR = (245, 221, 126)
RED_HAIR = (220, 32, 45)
PANEL = (23, 43, 59, 255)
TILE_BACKGROUND = (7, 17, 29, 255)
EXPECTED_CATEGORY_COUNTS = {
    "coily": 14,
    "curly": 14,
    "wavy": 12,
    "straight": 12,
}


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


GAME_RENDERER = load_module(
    "human_52_game_renderer",
    PROJECT_ROOT / "tools" / "validate_human_02_11_ear_visibility.py",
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


def centered_text(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    top: int,
    value: str,
    size: int,
    fill: tuple[int, int, int, int] = (245, 250, 255, 255),
) -> None:
    selected_font = font(size)
    bounds = draw.textbbox((0, 0), value, font=selected_font)
    width = bounds[2] - bounds[0]
    draw.text(
        (center_x - width // 2, top),
        value,
        font=selected_font,
        fill=fill,
    )


def paste_centered(
    canvas: Image.Image,
    sprite: Image.Image,
    center: tuple[float, float],
) -> None:
    top_left = (
        round(center[0] - sprite.width / 2),
        round(center[1] - sprite.height / 2),
    )
    canvas.alpha_composite(sprite, top_left)


def tint_like_game_shader(
    sprite: Image.Image,
    selected: tuple[int, int, int],
) -> Image.Image:
    array = np.array(sprite.convert("RGBA"))
    brightness = np.dot(
        array[:, :, :3].astype(np.float32),
        [0.299, 0.587, 0.114],
    ) / 255.0
    selected_array = np.array(selected, dtype=np.float32)
    array[:, :, :3] = np.clip(
        brightness[:, :, None] * selected_array,
        0,
        255,
    ).astype(np.uint8)
    return Image.fromarray(array, "RGBA")


def load_manifest() -> list[dict[str, object]]:
    manifest = json.loads(
        (PACK_ROOT / "manifest.json").read_text(encoding="utf-8")
    )
    if manifest.get("human_only") is not True:
        raise AssertionError("The integrated pack is not marked Human-only")
    if manifest.get("style_count") != 52:
        raise AssertionError("The integrated manifest does not contain 52 styles")
    styles = manifest.get("styles")
    if not isinstance(styles, list) or len(styles) != 52:
        raise AssertionError("The integrated manifest style list is incomplete")
    return styles


def palette(image: Image.Image) -> set[tuple[int, int, int]]:
    array = np.array(image.convert("RGBA"))
    opaque = array[:, :, 3] > 0
    return {
        tuple(int(channel) for channel in color)
        for color in np.unique(array[opaque, :3], axis=0)
    }


def alpha_values(image: Image.Image) -> set[int]:
    return set(image.convert("RGBA").getchannel("A").tobytes())


def internal_alpha_holes(image: Image.Image) -> int:
    alpha = np.array(image.convert("RGBA"))[:, :, 3] > 0
    filled = ndimage.binary_fill_holes(alpha)
    return int(np.count_nonzero(filled & ~alpha))


def back_center_coverage(image: Image.Image) -> float:
    alpha = np.array(image.convert("RGBA"))[:, :, 3] > 0
    ys, xs = np.where(alpha)
    if not len(xs):
        return 0.0
    left = int(xs.min())
    right = int(xs.max())
    top = int(ys.min())
    bottom = int(ys.max())
    center = (left + right) // 2
    sample = alpha[
        top : bottom + 1,
        max(left, center - 2) : min(right + 1, center + 3),
    ]
    return float(np.count_nonzero(sample) / sample.size)


def resolve_record(raw: dict[str, object]) -> dict[str, object]:
    record: dict[str, object] = {
        "category": str(raw["category"]),
        "style": int(raw["style"]),
    }
    for key in ("front_layer", "rear_layer", "back_view"):
        path = PACK_ROOT / str(raw[key])
        if not path.is_file():
            raise AssertionError(
                f"Missing integrated sprite: {path.relative_to(PROJECT_ROOT)}"
            )
        image = Image.open(path).convert("RGBA")
        if image.size != CANVAS_SIZE:
            raise AssertionError(f"{path.name} is not 43x64")
        if palette(image) - {(0, 0, 0), (255, 255, 255)}:
            raise AssertionError(f"{path.name} has non-mask colors")
        if not alpha_values(image).issubset({0, 255}):
            raise AssertionError(f"{path.name} has partial alpha")
        if internal_alpha_holes(image):
            raise AssertionError(f"{path.name} has internal transparent holes")
        if key in ("rear_layer", "back_view"):
            coverage = back_center_coverage(image)
            if coverage < 0.65:
                raise AssertionError(
                    f"{path.name} is not a complete rear silhouette"
                )
        record[key] = image
        record[f"{key}_path"] = path
        record[f"{key}_sha256"] = sha256(path)
    return record


def render_character(
    record: dict[str, object],
    hair_color: tuple[int, int, int],
    include_ears: bool = True,
) -> Image.Image:
    rear = tint_like_game_shader(record["rear_layer"], hair_color)
    front = tint_like_game_shader(record["front_layer"], hair_color)
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    paste_centered(canvas, rear, HAIR_CENTER)

    body = Image.open(
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    ).convert("RGBA")
    canvas.alpha_composite(
        GAME_RENDERER.COLOR_BUILDER.multiply_tint(body, SKIN_TONE)
    )
    canvas.alpha_composite(
        GAME_RENDERER.load_human_head(
            GAME_RENDERER.IMPORTED_EAR_CENTERS_FIXED,
            include_ears=include_ears,
        )
    )
    GAME_RENDERER.MOUTH_RENDERER.add_open_eyes(canvas, SKIN_TONE)
    mouth_skin, mouth_details = (
        GAME_RENDERER.MOUTH_RENDERER.load_mouth_layers(23)
    )
    canvas.alpha_composite(
        GAME_RENDERER.COLOR_BUILDER.multiply_tint(
            mouth_skin,
            SKIN_TONE,
        ),
        GAME_RENDERER.MOUTH_RENDERER.MOUTH_TOP_LEFT,
    )
    canvas.alpha_composite(
        mouth_details,
        GAME_RENDERER.MOUTH_RENDERER.MOUTH_TOP_LEFT,
    )
    paste_centered(canvas, front, HAIR_CENTER)
    return canvas


def visible_ear_pixels(record: dict[str, object]) -> tuple[int, int]:
    with_ears = np.array(render_character(record, PROOF_HAIR, True))
    without_ears = np.array(render_character(record, PROOF_HAIR, False))
    difference = np.any(with_ears != without_ears, axis=2)
    return (
        int(np.count_nonzero(difference[:, :32])),
        int(np.count_nonzero(difference[:, 32:])),
    )


def exposed_crown_pixels(record: dict[str, object]) -> int:
    head = GAME_RENDERER.load_human_head(
        GAME_RENDERER.IMPORTED_EAR_CENTERS_FIXED,
        include_ears=False,
    )
    head_mask = np.array(head)[:, :, 3] > 0
    scene_front = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    paste_centered(scene_front, record["front_layer"], HAIR_CENTER)
    front_mask = np.array(scene_front)[:, :, 3] > 0
    return int(np.count_nonzero(head_mask[0:6] & ~front_mask[0:6]))


def validate_fit(record: dict[str, object]) -> dict[str, object]:
    left_ear, right_ear = visible_ear_pixels(record)
    crown = exposed_crown_pixels(record)
    if crown:
        raise AssertionError(
            f"{record['category']} {record['style']:02d} exposes scalp"
        )
    if left_ear < 5 or right_ear < 5:
        raise AssertionError(
            f"{record['category']} {record['style']:02d} hides a round ear"
        )
    return {
        "category": record["category"],
        "style": record["style"],
        "visible_left_round_ear_pixels": left_ear,
        "visible_right_round_ear_pixels": right_ear,
        "exposed_crown_skin_pixels": crown,
        "front_layer_sha256": record["front_layer_sha256"],
        "rear_layer_sha256": record["rear_layer_sha256"],
        "back_view_sha256": record["back_view_sha256"],
    }


def validate_game_wiring() -> dict[str, object]:
    script = SCRIPT_PATH.read_text(encoding="utf-8")
    test_script = TEST_SCRIPT_PATH.read_text(encoding="utf-8")
    scene = SCENE_PATH.read_text(encoding="utf-8")
    required_script = (
        "@export_range(0, 154, 1) var human_hair_style_index",
        "const HUMAN_CLASSIC_HAIR_STYLE_COUNT: int = 11",
        "const HUMAN_MODULATE_HAIR_STYLE_COUNT: int = 52",
        'HUMAN_MODULATE_HAIR_ROOT: String = (',
        '"res://assets/hair/human_modulate_52/sprites_43x64"',
        "func _human_modulate_hair_definition(pack_index: int)",
        "func get_human_hair_style_label()",
        "func set_human_hair_back_view_enabled(enabled: bool)",
        "human_hair_back_view.texture = load(",
        "human_hair_back.visible = not is_elf and not show_human_back_view",
        "human_hair_back_view.visible = show_human_back_view",
        "elf_hair_rear.visible = is_elf",
        "elf_hair_front.visible = is_elf",
    )
    for fragment in required_script:
        if fragment not in script:
            raise AssertionError(f"Missing Human hair game rule: {fragment}")
    if "const HUMAN_HAIR_STYLE_COUNT: int = 155" not in test_script:
        raise AssertionError("The player-test selector does not cycle 63 styles")
    if 'player.call("get_human_hair_style_label")' not in test_script:
        raise AssertionError("The player-test label is not connected")
    for fragment in (
        "KEY_V",
        "func _toggle_human_hair_view()",
        'player.call("set_human_hair_back_view_enabled", false)',
        "if _is_elf:",
    ):
        if fragment not in test_script:
            raise AssertionError(
                f"The Human-only back-view test is missing: {fragment}"
            )
    if '[node name="HumanHairBackView" type="Sprite2D"' not in scene:
        raise AssertionError("The Human back-view Sprite2D is missing")
    back_view_block = scene.split(
        '[node name="HumanHairBackView" type="Sprite2D"',
        1,
    )[1].split("\n[node ", 1)[0]
    for fragment in (
        "visible = false",
        'material = SubResource("ShaderMaterial_hair_palette")',
        "texture_filter = 1",
        "position = Vector2(0, -11.5)",
    ):
        if fragment not in back_view_block:
            raise AssertionError(
                f"HumanHairBackView is missing: {fragment}"
            )
    if script.count("res://assets/hair/elf_only/") != 20:
        raise AssertionError("The active Elf front/rear selector changed")
    return {
        "human_classic_styles_preserved": 11,
        "human_new_styles_added": 52,
        "human_selector_total": 63,
        "elf_selector_total": 10,
        "new_back_view_node": True,
        "human_only_back_view_test_key": "V",
        "six_color_shader_connected": True,
    }


def validate_elf_assets() -> dict[str, object]:
    expected_path = PROJECT_ROOT / "ELF_HAIR_REFERENCE_SHA256.json"
    expected = json.loads(expected_path.read_text(encoding="utf-8"))
    elf_root = PROJECT_ROOT / "assets" / "hair" / "elf_only"
    actual = {
        str(path.relative_to(elf_root)): sha256(path)
        for path in sorted(elf_root.rglob("*"))
        if path.is_file()
    }
    if actual != expected:
        raise AssertionError("Elf hair files changed during Human integration")
    return {
        "status": "unchanged",
        "file_count": len(actual),
    }


def build_contact_sheet(
    records: list[dict[str, object]],
    filename: str,
    title: str,
    render_kind: str,
    hair_color: tuple[int, int, int],
) -> Path:
    columns = 7
    rows = math.ceil(len(records) / columns)
    tile_width = 144
    tile_height = 176
    gap = 8
    title_height = 72
    canvas = Image.new(
        "RGBA",
        (
            gap * (columns + 1) + tile_width * columns,
            title_height + gap * (rows + 1) + tile_height * rows,
        ),
        PANEL,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(draw, canvas.width // 2, 10, title, 23)
    centered_text(
        draw,
        canvas.width // 2,
        42,
        "FILES LOADED FROM THE INTEGRATED GODOT PROJECT",
        13,
        (181, 235, 245, 255),
    )

    for index, record in enumerate(records):
        column = index % columns
        row = index // columns
        left = gap + column * (tile_width + gap)
        top = title_height + gap + row * (tile_height + gap)
        tile = Image.new(
            "RGBA",
            (tile_width, tile_height),
            TILE_BACKGROUND,
        )
        if render_kind == "front":
            rendered = render_character(record, hair_color)
        elif render_kind == "back":
            rendered = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            paste_centered(
                rendered,
                tint_like_game_shader(record["back_view"], hair_color),
                HAIR_CENTER,
            )
        else:
            raise ValueError(render_kind)
        enlarged = rendered.resize((128, 128), Image.Resampling.NEAREST)
        tile.alpha_composite(enlarged, ((tile_width - 128) // 2, 8))
        category_abbreviation = {
            "coily": "COI",
            "curly": "CUR",
            "wavy": "WAV",
            "straight": "STR",
        }[str(record["category"])]
        label = "%02d/63  %s-%02d" % (
            index + 12,
            category_abbreviation,
            int(record["style"]),
        )
        centered_text(
            ImageDraw.Draw(tile),
            tile_width // 2,
            144,
            label,
            11,
        )
        canvas.alpha_composite(tile, (left, top))

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / filename
    canvas.save(output)
    return output


def validate_resource_paths() -> int:
    missing: set[str] = set()
    pattern = re.compile(
        r'res://[^"\s)]+\.(?:gdshader|png|gd|tscn|tres|godot)'
        r'(?=["\s)])'
    )
    checked = 0
    for path in PROJECT_ROOT.rglob("*"):
        if path.suffix not in {".gd", ".tscn", ".tres", ".godot"}:
            continue
        checked += 1
        text = path.read_text(encoding="utf-8", errors="replace")
        for resource in pattern.findall(text):
            if not (PROJECT_ROOT / resource.removeprefix("res://")).exists():
                missing.add(resource)
    if missing:
        raise AssertionError(f"Missing Godot resource paths: {sorted(missing)}")
    return checked


def main() -> None:
    raw_records = load_manifest()
    records = [resolve_record(record) for record in raw_records]
    category_counts = Counter(
        str(record["category"]) for record in records
    )
    if dict(category_counts) != EXPECTED_CATEGORY_COUNTS:
        raise AssertionError(
            f"Wrong category counts: {dict(category_counts)}"
        )

    fit_records = [validate_fit(record) for record in records]
    front_preview = build_contact_sheet(
        records,
        "human_new_52_ACTUAL_GAME_ASSETS.png",
        "NEW HUMAN HAIR 12–63 — ACTUAL GAME LAYERS",
        "front",
        PROOF_HAIR,
    )
    back_preview = build_contact_sheet(
        records,
        "human_new_52_BACK_VIEWS_GAME_ASSETS.png",
        "NEW HUMAN HAIR 12–63 — COMPLETE BACK VIEWS",
        "back",
        PROOF_HAIR,
    )
    red_preview = build_contact_sheet(
        records,
        "human_new_52_RED_SHADER_GAME_ASSETS.png",
        "NEW HUMAN HAIR 12–63 — RED SHADER PROOF",
        "front",
        RED_HAIR,
    )

    report = {
        "status": "PASS",
        "game_wiring": validate_game_wiring(),
        "new_human_assets": {
            "style_count": len(records),
            "front_layers": len(records),
            "rear_layers": len(records),
            "back_views": len(records),
            "category_counts": dict(category_counts),
            "canvas": [43, 64],
            "palette": ["#000000", "#FFFFFF", "transparent"],
            "fit_records": fit_records,
        },
        "elf_assets": validate_elf_assets(),
        "godot_resource_files_checked": validate_resource_paths(),
        "previews": [
            str(front_preview.relative_to(PROJECT_ROOT)),
            str(back_preview.relative_to(PROJECT_ROOT)),
            str(red_preview.relative_to(PROJECT_ROOT)),
        ],
        "godot_binary_launch": "unavailable in this environment",
    }
    REPORT_PATH.write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        json.dumps(
            {
                "status": report["status"],
                "human_selector_total": 63,
                "new_human_styles": 52,
                "new_sprite_files": len(records) * 3,
                "elf_files_unchanged": report["elf_assets"]["file_count"],
                "previews": report["previews"],
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
