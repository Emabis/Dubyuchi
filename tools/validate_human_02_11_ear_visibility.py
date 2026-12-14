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
SCRIPT_PATH = PROJECT_ROOT / "scripts" / "player_character.gd"

SKIN_TONE = (169, 104, 66)
LIGHT_BROWN = (138, 90, 58)
BACKGROUND = (8, 18, 32, 255)
PANEL = (23, 43, 59, 255)
HAIR_CENTER = (32.5, 13.5)
HEAD_CENTER = (32.5, 13.5)
EAR_Y = 15.0
STYLE_01_EAR_CENTERS = ((20.1, EAR_Y), (45.0, EAR_Y))
IMPORTED_EAR_CENTERS_BEFORE = STYLE_01_EAR_CENTERS
IMPORTED_EAR_CENTERS_FIXED = ((18.1, EAR_Y), (47.0, EAR_Y))


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


MOUTH_RENDERER = load_module(
    "ear_visibility_mouth_renderer",
    TOOLS_ROOT / "validate_fixed_mouths.py",
)
COLOR_BUILDER = MOUTH_RENDERER.COLOR_BUILDER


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
    text: str,
    selected_font: ImageFont.ImageFont,
    fill: tuple[int, int, int, int] = (245, 250, 255, 255),
) -> None:
    bounds = draw.textbbox((0, 0), text, font=selected_font)
    width = bounds[2] - bounds[0]
    draw.text((center_x - width // 2, top), text, font=selected_font, fill=fill)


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


def tint_hair(sprite: Image.Image) -> Image.Image:
    array = np.array(sprite.convert("RGBA"))
    brightness = np.dot(
        array[:, :, :3].astype(np.float32),
        [0.299, 0.587, 0.114],
    ) / 255.0
    selected = np.array(LIGHT_BROWN, dtype=np.float32)
    array[:, :, :3] = np.clip(
        brightness[:, :, None] * selected,
        0,
        255,
    ).astype(np.uint8)
    return Image.fromarray(array, "RGBA")


def style_paths(style_number: int) -> tuple[Path, Path, float]:
    if style_number == 1:
        root = HAIR_ROOT / "human_original_bob_true_scale"
        return (
            root / "human_hair_style_01_rear_original.png",
            root / "human_hair_style_01_front_original.png",
            1.45,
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


def scale_hair(sprite: Image.Image, scale_x: float) -> Image.Image:
    if scale_x == 1.0:
        return sprite
    return sprite.resize(
        (round(sprite.width * scale_x), sprite.height),
        Image.Resampling.NEAREST,
    )


def load_human_head(
    ear_centers: tuple[tuple[float, float], tuple[float, float]],
    include_ears: bool = True,
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    part_root = PROJECT_ROOT / "assets" / "body_parts"
    head = Image.open(
        part_root / "01_head_round_human.png"
    ).convert("RGBA").resize((29, 41), Image.Resampling.NEAREST)
    head = COLOR_BUILDER.multiply_tint(head, SKIN_TONE)

    if include_ears:
        left = Image.open(
            part_root / "02_ear_small_left.png"
        ).convert("RGBA").resize((7, 10), Image.Resampling.NEAREST)
        right = Image.open(
            part_root / "03_ear_small_right.png"
        ).convert("RGBA").resize((7, 10), Image.Resampling.NEAREST)
        left = COLOR_BUILDER.multiply_tint(left, SKIN_TONE)
        right = COLOR_BUILDER.multiply_tint(right, SKIN_TONE)
        paste_centered(canvas, left, ear_centers[0])
        paste_centered(canvas, right, ear_centers[1])

    paste_centered(canvas, head, HEAD_CENTER)
    return canvas


def render_character(
    style_number: int,
    ear_centers: tuple[tuple[float, float], tuple[float, float]],
    include_ears: bool = True,
) -> Image.Image:
    rear_path, front_path, scale_x = style_paths(style_number)
    rear = tint_hair(
        scale_hair(Image.open(rear_path).convert("RGBA"), scale_x)
    )
    front = tint_hair(
        scale_hair(Image.open(front_path).convert("RGBA"), scale_x)
    )

    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    paste_centered(canvas, rear, HAIR_CENTER)

    body = Image.open(
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    ).convert("RGBA")
    canvas.alpha_composite(COLOR_BUILDER.multiply_tint(body, SKIN_TONE))
    canvas.alpha_composite(load_human_head(ear_centers, include_ears))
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
    paste_centered(canvas, front, HAIR_CENTER)
    return canvas


def visible_ear_difference(
    style_number: int,
    ear_centers: tuple[tuple[float, float], tuple[float, float]],
) -> tuple[int, int]:
    with_ears = np.array(
        render_character(style_number, ear_centers, include_ears=True)
    )
    without_ears = np.array(
        render_character(style_number, ear_centers, include_ears=False)
    )
    difference = np.any(with_ears != without_ears, axis=2)
    return (
        int(difference[:, :32].sum()),
        int(difference[:, 32:].sum()),
    )


def build_fixed_contact_sheet() -> Path:
    styles = list(range(2, 12))
    columns = 5
    rows = 2
    tile_width = 230
    tile_height = 230
    label_height = 30
    gap = 12
    title_height = 70
    canvas = Image.new(
        "RGBA",
        (
            gap * (columns + 1) + tile_width * columns,
            title_height
            + gap * (rows + 1)
            + (tile_height + label_height) * rows,
        ),
        PANEL,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        10,
        "HUMAN 02–11 — ROUND EARS VISIBLE IN GAME POSITIONS",
        font(24),
    )
    centered_text(
        draw,
        canvas.width // 2,
        42,
        "HUMAN 01 UNCHANGED",
        font(15),
        (181, 235, 245, 255),
    )
    crop_box = (9, 0, 56, 47)
    for index, style_number in enumerate(styles):
        character = render_character(
            style_number,
            IMPORTED_EAR_CENTERS_FIXED,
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
        centered_text(
            draw,
            left + tile_width // 2,
            top + tile_height + 4,
            f"HUMAN {style_number:02d}",
            font(16),
        )
    path = PREVIEW_ROOT / "human_02_11_round_ears_actual_game_fixed.png"
    canvas.convert("RGB").save(path)
    return path


def build_before_after() -> Path:
    selected_styles = (2, 6, 11)
    tile_width = 250
    tile_height = 250
    gap = 14
    title_height = 82
    label_height = 30
    columns = 2
    rows = len(selected_styles)
    canvas = Image.new(
        "RGBA",
        (
            gap * (columns + 1) + tile_width * columns,
            title_height
            + gap * (rows + 1)
            + (tile_height + label_height) * rows,
        ),
        PANEL,
    )
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        canvas.width // 2,
        10,
        "HUMAN 02–11 EARS: BEFORE / FIXED",
        font(20),
    )
    centered_text(
        draw,
        gap + tile_width // 2,
        48,
        "BEFORE — HIDDEN",
        font(16),
        (255, 177, 166, 255),
    )
    centered_text(
        draw,
        gap * 2 + tile_width + tile_width // 2,
        48,
        "FIXED — VISIBLE",
        font(16),
        (181, 245, 205, 255),
    )
    crop_box = (8, 0, 57, 49)
    for row, style_number in enumerate(selected_styles):
        for column, ear_centers in enumerate(
            (
                IMPORTED_EAR_CENTERS_BEFORE,
                IMPORTED_EAR_CENTERS_FIXED,
            )
        ):
            character = render_character(style_number, ear_centers)
            tile = character.crop(crop_box).resize(
                (tile_width, tile_height),
                Image.Resampling.NEAREST,
            )
            backing = Image.new("RGBA", tile.size, BACKGROUND)
            backing.alpha_composite(tile)
            left = gap + column * (tile_width + gap)
            top = (
                title_height
                + gap
                + row * (tile_height + label_height + gap)
            )
            canvas.alpha_composite(backing, (left, top))
            centered_text(
                draw,
                left + tile_width // 2,
                top + tile_height + 4,
                f"HUMAN {style_number:02d}",
                font(15),
            )
    path = PREVIEW_ROOT / "human_02_11_ears_before_after.png"
    canvas.convert("RGB").save(path)
    return path


def validate_script() -> None:
    script = SCRIPT_PATH.read_text(encoding="utf-8")
    required_fragments = (
        "HUMAN_STYLE_01_EAR_LEFT_POSITION: Vector2 = Vector2(-12.4211, -10.0)",
        "HUMAN_STYLE_01_EAR_RIGHT_POSITION: Vector2 = Vector2(12.5, -10.0)",
        "HUMAN_IMPORTED_EAR_LEFT_POSITION: Vector2 = Vector2(-14.4211, -10.0)",
        "HUMAN_IMPORTED_EAR_RIGHT_POSITION: Vector2 = Vector2(14.5, -10.0)",
        "if uses_original_bob_fit",
        "else HUMAN_IMPORTED_EAR_LEFT_POSITION",
        "else HUMAN_IMPORTED_EAR_RIGHT_POSITION",
    )
    for fragment in required_fragments:
        if fragment not in script:
            raise AssertionError(f"Missing game wiring: {fragment}")


def main() -> None:
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    validate_script()

    visibility = {}
    for style_number in range(2, 12):
        before = visible_ear_difference(
            style_number,
            IMPORTED_EAR_CENTERS_BEFORE,
        )
        fixed = visible_ear_difference(
            style_number,
            IMPORTED_EAR_CENTERS_FIXED,
        )
        if fixed[0] <= 0 or fixed[1] <= 0:
            raise AssertionError(
                f"Human {style_number:02d} still hides an ear: {fixed}"
            )
        visibility[f"human_{style_number:02d}"] = {
            "before_visible_ear_pixels": list(before),
            "fixed_visible_ear_pixels": list(fixed),
        }

    style_01_rear, style_01_front, _ = style_paths(1)
    style_01_hashes = {
        "rear": sha256(style_01_rear),
        "front": sha256(style_01_front),
    }
    expected_style_01_hashes = {
        "rear": "4eea69fd4ddbf946dc699a48251836c0d0fb11414e0b2beaed0454c88ede8538",
        "front": "36169b8fbcd7c0cdb0759ed4a1598e6cefa890d6735559cd02d9bd21292afd5b",
    }
    if style_01_hashes != expected_style_01_hashes:
        raise AssertionError("Human 01 changed")

    fixed_sheet = build_fixed_contact_sheet()
    comparison = build_before_after()
    report = {
        "human_01": "unchanged",
        "human_01_sha256": style_01_hashes,
        "human_02_to_11": "ears moved 2 pixels outward in the actual game",
        "hair_pixels_changed": False,
        "before_ear_centers": IMPORTED_EAR_CENTERS_BEFORE,
        "fixed_ear_centers": IMPORTED_EAR_CENTERS_FIXED,
        "visible_ear_pixels": visibility,
        "previews": [
            str(fixed_sheet.relative_to(PROJECT_ROOT)),
            str(comparison.relative_to(PROJECT_ROOT)),
        ],
    }
    report_path = PROJECT_ROOT / "HUMAN_02_11_EAR_VISIBILITY_VALIDATION.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
