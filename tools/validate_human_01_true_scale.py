from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[1]
TOOLS_ROOT = PROJECT_ROOT / "tools"
HAIR_ROOT = PROJECT_ROOT / "assets" / "hair"
PREVIEW_ROOT = PROJECT_ROOT / "previews"
SKIN_TONE = (169, 104, 66)
LIGHT_BROWN = (138, 90, 58)
BACKGROUND = (8, 18, 32, 255)
HAIR_CENTER_WORLD = (32.5, 13.5)
ORIGINAL_BOB_SCALE_X = 1.45


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


MOUTH_RENDERER = load_module(
    "human_01_mouth_renderer",
    TOOLS_ROOT / "validate_fixed_mouths.py",
)
COLOR_BUILDER = MOUTH_RENDERER.COLOR_BUILDER


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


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


def scale_hair(sprite: Image.Image, scale_x: float) -> Image.Image:
    if scale_x == 1.0:
        return sprite
    width = round(sprite.width * scale_x)
    return sprite.resize((width, sprite.height), Image.Resampling.NEAREST)


def tint_hair(sprite: Image.Image) -> Image.Image:
    array = np.array(sprite.convert("RGBA"))
    brightness = np.dot(
        array[:, :, :3].astype(np.float32),
        [0.299, 0.587, 0.114],
    ) / 255.0
    color = np.array(LIGHT_BROWN, dtype=np.float32)
    array[:, :, :3] = np.clip(
        brightness[:, :, None] * color,
        0,
        255,
    ).astype(np.uint8)
    return Image.fromarray(array, "RGBA")


def render_character(
    rear: Image.Image,
    front: Image.Image,
    scale_x: float,
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    tinted_rear = tint_hair(scale_hair(rear, scale_x))
    paste_centered(canvas, tinted_rear, HAIR_CENTER_WORLD)

    body = Image.open(
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    ).convert("RGBA")
    canvas.alpha_composite(COLOR_BUILDER.multiply_tint(body, SKIN_TONE))
    canvas.alpha_composite(
        MOUTH_RENDERER.render_head_layer("Human", SKIN_TONE)
    )
    MOUTH_RENDERER.add_open_eyes(canvas, SKIN_TONE)
    mouth_skin, mouth_details = MOUTH_RENDERER.load_mouth_layers(23)
    canvas.alpha_composite(
        COLOR_BUILDER.multiply_tint(mouth_skin, SKIN_TONE),
        MOUTH_RENDERER.MOUTH_TOP_LEFT,
    )
    canvas.alpha_composite(
        mouth_details,
        MOUTH_RENDERER.MOUTH_TOP_LEFT,
    )

    tinted_front = tint_hair(scale_hair(front, scale_x))
    paste_centered(canvas, tinted_front, HAIR_CENTER_WORLD)
    return canvas


def load_font(size: int) -> ImageFont.ImageFont:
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
    y: int,
    value: str,
    font: ImageFont.ImageFont,
) -> None:
    box = draw.textbbox((0, 0), value, font=font)
    draw.text(
        (center_x - (box[2] - box[0]) // 2, y),
        value,
        font=font,
        fill=(255, 255, 255, 255),
    )


def style_paths(style_number: int) -> tuple[Path, Path, float]:
    if style_number == 1:
        root = HAIR_ROOT / "human_original_bob_true_scale"
        return (
            root / "human_hair_style_01_rear_original.png",
            root / "human_hair_style_01_front_original.png",
            ORIGINAL_BOB_SCALE_X,
        )
    root = HAIR_ROOT / "human_visible_fit_v2"
    return (
        root
        / "rear_layer"
        / f"human_hair_style_{style_number:02d}_rear_v2.png",
        root
        / "front_layer"
        / f"human_hair_style_{style_number:02d}_front_v2.png",
        1.0,
    )


def make_before_after() -> Path:
    fixed_rear_path, fixed_front_path, fixed_scale = style_paths(1)
    fixed_rear = Image.open(fixed_rear_path).convert("RGBA")
    fixed_front = Image.open(fixed_front_path).convert("RGBA")

    broken = render_character(fixed_rear, fixed_front, 1.0)
    fixed = render_character(fixed_rear, fixed_front, fixed_scale)
    crop_box = (7, 0, 58, 32)
    zoom = 9
    tile_size = (
        (crop_box[2] - crop_box[0]) * zoom,
        (crop_box[3] - crop_box[1]) * zoom,
    )
    canvas = Image.new(
        "RGBA",
        (tile_size[0] * 2 + 54, tile_size[1] + 112),
        (23, 43, 59, 255),
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        12,
        "HUMAN 01 — ACTUAL GAME LAYERS",
        load_font(24),
    )
    for index, (label, character) in enumerate(
        (("REMOVED WRONG SCALE", broken), ("FIXED ORIGINAL SCALE", fixed))
    ):
        tile = character.crop(crop_box).resize(
            tile_size,
            Image.Resampling.NEAREST,
        )
        backing = Image.new("RGBA", tile_size, BACKGROUND)
        backing.alpha_composite(tile)
        left = 18 + index * (tile_size[0] + 18)
        canvas.alpha_composite(backing, (left, 62))
        centered_text(
            draw,
            left + tile_size[0] // 2,
            tile_size[1] + 70,
            label,
            load_font(16),
        )
    path = PREVIEW_ROOT / "human_01_before_after_true_scale.png"
    canvas.convert("RGB").save(path)
    return path


def make_all_styles() -> Path:
    columns = 5
    rows = 3
    crop_box = (7, 0, 58, 32)
    zoom = 5
    tile_width = (crop_box[2] - crop_box[0]) * zoom
    tile_height = (crop_box[3] - crop_box[1]) * zoom
    label_height = 30
    gap = 16
    title_height = 72
    canvas = Image.new(
        "RGBA",
        (
            gap * (columns + 1) + tile_width * columns,
            title_height
            + gap * (rows + 1)
            + (tile_height + label_height) * rows,
        ),
        (23, 43, 59, 255),
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        14,
        "11 HUMAN STYLES — STYLE 01 TRUE-SCALE FIX",
        load_font(24),
    )
    for index in range(11):
        style_number = index + 1
        rear_path, front_path, scale_x = style_paths(style_number)
        character = render_character(
            Image.open(rear_path).convert("RGBA"),
            Image.open(front_path).convert("RGBA"),
            scale_x,
        )
        tile = character.crop(crop_box).resize(
            (tile_width, tile_height),
            Image.Resampling.NEAREST,
        )
        backing = Image.new("RGBA", tile.size, BACKGROUND)
        backing.alpha_composite(tile)
        column = index % columns
        row = index // columns
        left = gap + column * (tile_width + gap)
        top = title_height + gap + row * (tile_height + label_height + gap)
        canvas.alpha_composite(backing, (left, top))
        label = (
            "HUMAN 01 — FIXED"
            if style_number == 1
            else f"HUMAN {style_number:02d}"
        )
        centered_text(
            draw,
            left + tile_width // 2,
            top + tile_height + 5,
            label,
            load_font(15),
        )
    path = PREVIEW_ROOT / "human_11_styles_with_01_true_scale_fixed.png"
    canvas.convert("RGB").save(path)
    return path


def validate() -> dict[str, object]:
    rear_path, front_path, scale_x = style_paths(1)
    expected = {
        "rear": "4eea69fd4ddbf946dc699a48251836c0d0fb11414e0b2beaed0454c88ede8538",
        "front": "36169b8fbcd7c0cdb0759ed4a1598e6cefa890d6735559cd02d9bd21292afd5b",
    }
    actual = {
        "rear": sha256(rear_path),
        "front": sha256(front_path),
    }
    if actual != expected:
        raise ValueError("HUMAN 01 is not the untouched original bob")
    if scale_x != ORIGINAL_BOB_SCALE_X:
        raise ValueError("HUMAN 01 scale is not 1.45")

    script = (PROJECT_ROOT / "scripts" / "player_character.gd").read_text(
        encoding="utf-8"
    )
    scene = (PROJECT_ROOT / "scenes" / "player_character.tscn").read_text(
        encoding="utf-8"
    )
    required_script_lines = (
        "HUMAN_ORIGINAL_BOB_SCALE: Vector2 = Vector2(1.45, 1.0)",
        "if human_hair_style_index == 0",
        "human_hair_back.scale = selected_scale",
        "human_hair_front.scale = selected_scale",
    )
    for line in required_script_lines:
        if line not in script:
            raise ValueError(f"Missing script rule: {line}")
    if scene.count("scale = Vector2(1.45, 1)") < 2:
        raise ValueError("Initial HUMAN 01 scale is missing from the scene")

    before_after = make_before_after()
    all_styles = make_all_styles()
    report = {
        "human_style_count": 11,
        "human_01_status": "fixed",
        "human_01_assets": "untouched original bob",
        "human_01_scale": [1.45, 1.0],
        "human_styles_02_to_11_scale": [1.0, 1.0],
        "human_01_sha256": actual,
        "previews": [
            str(before_after.relative_to(PROJECT_ROOT)),
            str(all_styles.relative_to(PROJECT_ROOT)),
        ],
    }
    (PROJECT_ROOT / "HUMAN_01_TRUE_SCALE_VALIDATION.json").write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )
    return report


if __name__ == "__main__":
    print(json.dumps(validate(), indent=2))
