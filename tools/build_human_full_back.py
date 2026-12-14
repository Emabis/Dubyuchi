from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[1]
HAIR_ROOT = PROJECT_ROOT / "assets" / "hair"
SOURCE_ROOT = HAIR_ROOT / "human_visible_fit_v2"
OUTPUT_ROOT = HAIR_ROOT / "human_full_back_v3"
OUTPUT_REAR = OUTPUT_ROOT / "rear_layer"
PREVIEW_ROOT = PROJECT_ROOT / "previews"

CANVAS_SIZE = (43, 64)
HAIR_CENTER = (32.5, 13.5)
SKIN_TONE = (169, 104, 66)
PROOF_HAIR_COLOR = (245, 221, 126)
WHITE = np.array([255, 255, 255, 255], dtype=np.uint8)
BACKGROUND = (8, 18, 32, 255)
PANEL = (23, 43, 59, 255)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


GAME_RENDERER = load_module(
    "human_full_back_game_renderer",
    PROJECT_ROOT / "tools" / "validate_human_02_11_ear_visibility.py",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def contiguous_runs(mask: np.ndarray) -> list[tuple[int, int]]:
    indices = np.where(mask)[0]
    if not len(indices):
        return []
    runs: list[tuple[int, int]] = []
    start = int(indices[0])
    previous = start
    for value in indices[1:]:
        current = int(value)
        if current != previous + 1:
            runs.append((start, previous))
            start = current
        previous = current
    runs.append((start, previous))
    return runs


def build_complete_rear(source: Image.Image) -> tuple[Image.Image, dict[str, int]]:
    """Turn the partial Human rear ring into a real rear hair mass.

    The old file had two side pieces with a transparent hole between them.
    Because this sprite sits behind the opaque head and ears, that hole became
    visible only at the head/ear seams. Filling the interior of the existing
    silhouette closes those background wedges without covering the face,
    moving the ears, or changing the front hairstyle.
    """

    array = np.array(source.convert("RGBA"))
    before = array.copy()
    alpha = array[:, :, 3] > 0
    filled_rows = 0

    for y in range(CANVAS_SIZE[1]):
        row = alpha[y]
        indices = np.where(row)[0]
        if not len(indices):
            continue
        left = int(indices.min())
        right = int(indices.max())
        span = right - left + 1
        runs = contiguous_runs(row)

        # Rows 17–42 are the crown and both round-ear/root zones in the
        # exact game placement. Fill every interior hole there. Below that,
        # fill only when the source still has left and right rear lengths;
        # a single asymmetrical lock remains a single lock.
        should_fill = (
            17 <= y <= 42
            or (y > 42 and span >= 20 and len(runs) >= 2)
        )
        if not should_fill:
            continue

        transparent = array[y, left : right + 1, 3] == 0
        if not np.any(transparent):
            continue
        segment = array[y, left : right + 1]
        segment[transparent] = WHITE
        array[y, left : right + 1] = segment
        alpha[y, left : right + 1] = True
        filled_rows += 1

    changed = int(np.count_nonzero(np.any(array != before, axis=2)))
    return (
        Image.fromarray(array, "RGBA"),
        {
            "pixels_filled": changed,
            "rows_completed": filled_rows,
        },
    )


def internal_holes(image: Image.Image) -> int:
    alpha = np.array(image.convert("RGBA"))[:, :, 3] > 0
    holes = 0
    for y in range(17, 43):
        indices = np.where(alpha[y])[0]
        if not len(indices):
            continue
        left = int(indices.min())
        right = int(indices.max())
        holes += int(np.count_nonzero(~alpha[y, left : right + 1]))
    return holes


def tint_hair(sprite: Image.Image, color: tuple[int, int, int]) -> Image.Image:
    array = np.array(sprite.convert("RGBA"))
    brightness = np.dot(
        array[:, :, :3].astype(np.float32),
        [0.299, 0.587, 0.114],
    ) / 255.0
    selected = np.array(color, dtype=np.float32)
    array[:, :, :3] = np.clip(
        brightness[:, :, None] * selected,
        0,
        255,
    ).astype(np.uint8)
    return Image.fromarray(array, "RGBA")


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


def style_paths(style_number: int, use_full_back: bool) -> tuple[Path, Path, float]:
    if style_number == 1:
        root = HAIR_ROOT / "human_original_bob_true_scale"
        return (
            root / "human_hair_style_01_rear_original.png",
            root / "human_hair_style_01_front_original.png",
            1.45,
        )
    rear_root = OUTPUT_REAR if use_full_back else SOURCE_ROOT / "rear_layer"
    rear_suffix = "rear_full_v3" if use_full_back else "rear_v2"
    return (
        rear_root
        / f"human_hair_style_{style_number:02d}_{rear_suffix}.png",
        SOURCE_ROOT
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


def render_character(style_number: int, use_full_back: bool) -> Image.Image:
    rear_path, front_path, scale_x = style_paths(
        style_number,
        use_full_back,
    )
    rear = tint_hair(
        scale_hair(Image.open(rear_path).convert("RGBA"), scale_x),
        PROOF_HAIR_COLOR,
    )
    front = tint_hair(
        scale_hair(Image.open(front_path).convert("RGBA"), scale_x),
        PROOF_HAIR_COLOR,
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
    canvas.alpha_composite(
        GAME_RENDERER.COLOR_BUILDER.multiply_tint(body, SKIN_TONE)
    )
    ear_centers = (
        GAME_RENDERER.STYLE_01_EAR_CENTERS
        if style_number == 1
        else GAME_RENDERER.IMPORTED_EAR_CENTERS_FIXED
    )
    canvas.alpha_composite(
        GAME_RENDERER.load_human_head(ear_centers, include_ears=True)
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
    selected_font: ImageFont.ImageFont,
    fill: tuple[int, int, int, int] = (245, 250, 255, 255),
) -> None:
    bounds = draw.textbbox((0, 0), value, font=selected_font)
    width = bounds[2] - bounds[0]
    draw.text(
        (center_x - width // 2, top),
        value,
        font=selected_font,
        fill=fill,
    )


def build_actual_game_preview() -> Path:
    columns = 5
    rows = 2
    tile_width = 230
    tile_height = 230
    label_height = 30
    gap = 12
    title_height = 82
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
        9,
        "HUMAN 02–11 — COMPLETE REAR HAIR IN THE ACTUAL GAME LAYERS",
        font(22),
    )
    centered_text(
        draw,
        canvas.width // 2,
        42,
        "BRIGHT HAIR PROOF: NO BACKGROUND WEDGES AT THE HEAD OR ROUND EARS",
        font(14),
        (255, 236, 166, 255),
    )

    crop_box = (8, 0, 57, 49)
    for index, style_number in enumerate(range(2, 12)):
        character = render_character(style_number, use_full_back=True)
        tile = character.crop(crop_box).resize(
            (tile_width, tile_height),
            Image.Resampling.NEAREST,
        )
        backing = Image.new("RGBA", tile.size, BACKGROUND)
        backing.alpha_composite(tile)
        column = index % columns
        row = index // columns
        left = gap + column * (tile_width + gap)
        top = title_height + gap + row * (
            tile_height + label_height + gap
        )
        canvas.alpha_composite(backing, (left, top))
        centered_text(
            draw,
            left + tile_width // 2,
            top + tile_height + 4,
            f"HUMAN {style_number:02d}",
            font(16),
        )

    path = PREVIEW_ROOT / "human_02_11_COMPLETE_BACK_actual_game.png"
    canvas.convert("RGB").save(path)
    return path


def build_before_after_preview() -> Path:
    selected_styles = (2, 5, 9, 11)
    tile_width = 245
    tile_height = 245
    gap = 14
    title_height = 78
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
        9,
        "HUMAN REAR LAYER: PARTIAL / COMPLETE",
        font(21),
    )
    centered_text(
        draw,
        gap + tile_width // 2,
        44,
        "OLD PARTIAL BACK",
        font(15),
        (255, 177, 166, 255),
    )
    centered_text(
        draw,
        gap * 2 + tile_width + tile_width // 2,
        44,
        "COMPLETE BACK",
        font(15),
        (181, 245, 205, 255),
    )

    crop_box = (7, 0, 58, 51)
    for row, style_number in enumerate(selected_styles):
        for column, use_full_back in enumerate((False, True)):
            character = render_character(style_number, use_full_back)
            tile = character.crop(crop_box).resize(
                (tile_width, tile_height),
                Image.Resampling.NEAREST,
            )
            backing = Image.new("RGBA", tile.size, BACKGROUND)
            backing.alpha_composite(tile)
            left = gap + column * (tile_width + gap)
            top = title_height + gap + row * (
                tile_height + label_height + gap
            )
            canvas.alpha_composite(backing, (left, top))
            centered_text(
                draw,
                left + tile_width // 2,
                top + tile_height + 4,
                f"HUMAN {style_number:02d}",
                font(15),
            )

    path = PREVIEW_ROOT / "human_rear_partial_vs_COMPLETE.png"
    canvas.convert("RGB").save(path)
    return path


def build() -> dict[str, object]:
    OUTPUT_REAR.mkdir(parents=True, exist_ok=True)
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)

    records: list[dict[str, object]] = []
    for style_number in range(2, 12):
        source_path = (
            SOURCE_ROOT
            / "rear_layer"
            / f"human_hair_style_{style_number:02d}_rear_v2.png"
        )
        output_path = (
            OUTPUT_REAR
            / f"human_hair_style_{style_number:02d}_rear_full_v3.png"
        )
        source = Image.open(source_path).convert("RGBA")
        if source.size != CANVAS_SIZE:
            raise ValueError(
                f"Human {style_number:02d} rear is not 43x64"
            )
        completed, changes = build_complete_rear(source)
        completed.save(output_path)
        holes = internal_holes(completed)
        if holes:
            raise AssertionError(
                f"Human {style_number:02d} still has {holes} rear holes"
            )
        records.append(
            {
                "style": style_number,
                "source": str(source_path.relative_to(PROJECT_ROOT)),
                "output": str(output_path.relative_to(PROJECT_ROOT)),
                **changes,
                "remaining_internal_holes_rows_17_42": holes,
                "sha256": sha256(output_path),
            }
        )

    preview = build_actual_game_preview()
    comparison = build_before_after_preview()
    style_01_root = HAIR_ROOT / "human_original_bob_true_scale"
    report: dict[str, object] = {
        "human_01": "unchanged",
        "human_01_sha256": {
            "rear": sha256(
                style_01_root
                / "human_hair_style_01_rear_original.png"
            ),
            "front": sha256(
                style_01_root
                / "human_hair_style_01_front_original.png"
            ),
        },
        "human_02_to_11": "complete rear mass behind head and round ears",
        "front_hair_pixels_changed": False,
        "ear_positions_changed": False,
        "elf_assets_changed": False,
        "canvas": "43x64 RGBA",
        "previews": [
            str(preview.relative_to(PROJECT_ROOT)),
            str(comparison.relative_to(PROJECT_ROOT)),
        ],
        "styles": records,
    }
    report_path = PROJECT_ROOT / "HUMAN_FULL_BACK_VALIDATION.json"
    report_path.write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )
    return report


if __name__ == "__main__":
    print(json.dumps(build(), indent=2))
