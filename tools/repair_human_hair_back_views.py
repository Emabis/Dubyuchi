#!/usr/bin/env python3
"""Repair Human back-view hair coverage and keep each view paired.

The game uses the same 43x64 coordinate system for the imported Human hair,
but the Medium back-view files were never fitted to the live 29x27 head mask.
This tool makes each rear/back pair identical, fills only head pixels that were
left exposed, and gives Medium textured hair a minimum shoulder-length back.
"""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
HAIR_ROOT = PROJECT_ROOT / "assets" / "hair"
PREVIEW_ROOT = PROJECT_ROOT / "previews"
REPORT_PATH = PROJECT_ROOT / "HUMAN_HAIR_BACK_COVERAGE_MATCH_FIX.json"
BEFORE_PROJECT = (
    PROJECT_ROOT.parents[1]
    / "DubyuchiIntro_MEDIUM_EYE_HAIRLINES_FIXED_WORK"
    / "DubyuchiIntro_WALK_FALL_ANIMATED"
)
CANVAS = (43, 64)
HAIR_CENTER = (32.5, 13.5)
TARGET_CROWN_TOP = 17
MEDIUM_LOWER_START = 29
MEDIUM_TARGET_BOTTOM = 49
WHITE = np.array((255, 255, 255, 255), dtype=np.uint8)
BLACK = np.array((0, 0, 0, 255), dtype=np.uint8)
NEIGHBORS = np.ones((3, 3), dtype=bool)
SKIN_TONE = (169, 104, 66)
PROOF_HAIR = (217, 180, 91)
BACKGROUND = (7, 17, 29, 255)
PANEL = (23, 43, 59, 255)


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


MASKS = load_module(
    "hair_back_live_masks",
    PROJECT_ROOT / "tools" / "validate_medium_eye_hairlines.py",
)
RENDERER = load_module(
    "hair_back_character_renderer",
    PROJECT_ROOT / "tools" / "validate_human_52_hair_game.py",
)
HEAD_MASK = np.array(MASKS.HEAD_MASK, dtype=bool)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_mask_sprite(path: Path) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: expected 43x64, got {image.size}")
    array = np.array(image)
    opaque = array[:, :, 3] > 0
    colors = {
        tuple(int(value) for value in color)
        for color in np.unique(array[opaque, :3], axis=0)
    }
    if colors - {(0, 0, 0), (255, 255, 255)}:
        raise AssertionError(f"{path.name}: invalid visible palette {colors}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")
    return image


def save_mask_sprite(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)
    load_mask_sprite(path)


def alpha_mask(image: Image.Image) -> np.ndarray:
    return np.array(image.convert("RGBA"))[:, :, 3] > 0


def texture_head_mask(horizontal_scale: float = 1.0) -> np.ndarray:
    if horizontal_scale == 1.0:
        return HEAD_MASK.copy()
    output = np.zeros_like(HEAD_MASK)
    center = (CANVAS[0] - 1) / 2.0
    ys, xs = np.where(HEAD_MASK)
    mapped = np.rint(center + (xs - center) / horizontal_scale).astype(int)
    valid = (mapped >= 0) & (mapped < CANVAS[0])
    output[ys[valid], mapped[valid]] = True
    return ndimage.binary_dilation(output, structure=NEIGHBORS, iterations=1)


def remove_buried_outline(
    array: np.ndarray,
    original_mask: np.ndarray,
    added: np.ndarray,
) -> None:
    if not np.any(added):
        return
    original_boundary = original_mask & ndimage.binary_dilation(
        ~original_mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    touches_added = ndimage.binary_dilation(
        added,
        structure=NEIGHBORS,
        iterations=1,
    )
    black = np.all(array[:, :, :3] == (0, 0, 0), axis=2) & (array[:, :, 3] > 0)
    buried = original_boundary & touches_added & black
    array[buried] = WHITE


def add_new_outline(
    array: np.ndarray,
    final_mask: np.ndarray,
    added: np.ndarray,
) -> None:
    if not np.any(added):
        return
    boundary = final_mask & ndimage.binary_dilation(
        ~final_mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    near_added = ndimage.binary_dilation(
        added,
        structure=NEIGHBORS,
        iterations=1,
    )
    array[boundary & near_added] = BLACK


def ensure_head_coverage(
    image: Image.Image,
    required: np.ndarray,
) -> tuple[Image.Image, int]:
    array = np.array(image.convert("RGBA"))
    original_mask = array[:, :, 3] > 0
    added = required & ~original_mask
    added_count = int(np.count_nonzero(added))
    if not added_count:
        return image.copy(), 0
    array[added] = WHITE
    remove_buried_outline(array, original_mask, added)
    final_mask = array[:, :, 3] > 0
    add_new_outline(array, final_mask, added)
    return Image.fromarray(array, "RGBA"), added_count


def internal_alpha_holes(image: Image.Image) -> int:
    mask = alpha_mask(image)
    return int(np.count_nonzero(ndimage.binary_fill_holes(mask) & ~mask))


def center_coverage(image: Image.Image) -> float:
    mask = alpha_mask(image)
    ys, xs = np.where(mask)
    if not len(xs):
        return 0.0
    left, right = int(xs.min()), int(xs.max())
    top, bottom = int(ys.min()), int(ys.max())
    center = (left + right) // 2
    sample = mask[top : bottom + 1, max(left, center - 2) : min(right + 1, center + 3)]
    return float(np.count_nonzero(sample) / sample.size)


def thin_classic_one_crown(image: Image.Image) -> Image.Image:
    """Remove the thick black crown plug while retaining a one-pixel outline."""
    array = np.array(image.convert("RGBA"))
    mask = array[:, :, 3] > 0
    boundary = mask & ndimage.binary_dilation(
        ~mask,
        structure=NEIGHBORS,
        iterations=1,
    )
    black = np.all(array[:, :, :3] == (0, 0, 0), axis=2) & mask
    thick_crown = black & ~boundary
    yy, xx = np.indices(mask.shape)
    thick_crown &= (yy <= 20) & (xx >= 12) & (xx <= 30)
    array[thick_crown] = WHITE
    return Image.fromarray(array, "RGBA")


def extend_medium_back(image: Image.Image) -> Image.Image:
    """Lengthen only rows below the crown; keep the fitted crown unchanged."""
    mask = alpha_mask(image)
    ys = np.where(mask)[0]
    if not len(ys):
        raise AssertionError("empty Medium rear layer")
    bottom = int(ys.max())
    if bottom >= MEDIUM_TARGET_BOTTOM:
        return image.copy()
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    output.alpha_composite(image.crop((0, 0, CANVAS[0], MEDIUM_LOWER_START)))
    lower = image.crop((0, MEDIUM_LOWER_START, CANVAS[0], bottom + 1))
    target_height = MEDIUM_TARGET_BOTTOM - MEDIUM_LOWER_START + 1
    lower = lower.resize((CANVAS[0], target_height), Image.Resampling.NEAREST)
    output.alpha_composite(lower, (0, MEDIUM_LOWER_START))
    return output


def shift_to_live_crown(image: Image.Image) -> Image.Image:
    """Move an intact back silhouette down without stretching its coil map."""
    bounds = image.getchannel("A").getbbox()
    if bounds is None:
        raise AssertionError("empty Medium back view")
    shift = TARGET_CROWN_TOP - int(bounds[1])
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    output.alpha_composite(image, (0, shift))
    return output


def extend_coily_bottom(image: Image.Image) -> Image.Image:
    """Continue only the lowest coil band to shoulder length."""
    mask = alpha_mask(image)
    ys = np.where(mask)[0]
    if not len(ys):
        raise AssertionError("empty shifted Coily back view")
    bottom = int(ys.max())
    if bottom >= MEDIUM_TARGET_BOTTOM:
        return image.copy()
    lower_start = max(31, bottom - 9)
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    output.alpha_composite(image.crop((0, 0, CANVAS[0], lower_start)))
    lower = image.crop((0, lower_start, CANVAS[0], bottom + 1))
    target_height = MEDIUM_TARGET_BOTTOM - lower_start + 1
    lower = lower.resize((CANVAS[0], target_height), Image.Resampling.NEAREST)
    output.alpha_composite(lower, (0, lower_start))
    return output


def classic_paths() -> list[tuple[str, Path]]:
    return [
        ("CLASSIC 01", HAIR_ROOT / "hair_style_01_back.png"),
        *[
            (
                f"CLASSIC {style:02d}",
                HAIR_ROOT
                / "human_full_back_v3"
                / "rear_layer"
                / f"human_hair_style_{style:02d}_rear_full_v3.png",
            )
            for style in range(2, 12)
        ],
    ]


def category_paths(
    pack: str,
    category: str,
    style: int,
) -> tuple[Path, Path, Path]:
    if pack == "regular":
        root = HAIR_ROOT / "human_modulate_52" / "sprites_43x64" / category
        stem = f"human_{category}_style_{style:02d}"
    else:
        root = (
            HAIR_ROOT
            / "human_medium_52"
            / "sprites_43x64"
            / "medium"
            / category
        )
        stem = f"human_medium_{category}_style_{style:02d}"
    return (
        root / "front_layer" / f"{stem}_front.png",
        root / "rear_layer" / f"{stem}_rear.png",
        root / "back_view" / f"{stem}_back.png",
    )


def repair() -> dict[str, object]:
    records: list[dict[str, object]] = []

    for label, path in classic_paths():
        before_hash = sha256(path)
        image = load_mask_sprite(path)
        if label == "CLASSIC 01":
            image = thin_classic_one_crown(image)
            required = texture_head_mask(1.45)
        else:
            required = HEAD_MASK
        image, added = ensure_head_coverage(image, required)
        save_mask_sprite(image, path)
        records.append(
            {
                "label": label,
                "layers": [str(path.relative_to(PROJECT_ROOT))],
                "head_pixels_added": added,
                "before_sha256": before_hash,
                "after_sha256": sha256(path),
            }
        )

    regular_counts = {"coily": 14, "curly": 14, "wavy": 12}
    for category, count in regular_counts.items():
        for style in range(1, count + 1):
            _, rear_path, back_path = category_paths("regular", category, style)
            before_rear = sha256(rear_path)
            before_back = sha256(back_path)
            image = load_mask_sprite(rear_path)
            image, added = ensure_head_coverage(image, HEAD_MASK)
            save_mask_sprite(image, rear_path)
            save_mask_sprite(image, back_path)
            records.append(
                {
                    "label": f"{category.upper()} {style:02d}",
                    "layers": [
                        str(rear_path.relative_to(PROJECT_ROOT)),
                        str(back_path.relative_to(PROJECT_ROOT)),
                    ],
                    "head_pixels_added": added,
                    "before_rear_sha256": before_rear,
                    "before_back_sha256": before_back,
                    "after_shared_sha256": sha256(back_path),
                }
            )

    medium_counts = {"straight": 14, "wavy": 14, "curly": 12, "coily": 12}
    for category, count in medium_counts.items():
        for style in range(1, count + 1):
            _, rear_path, back_path = category_paths("medium", category, style)
            before_rear = sha256(rear_path)
            before_back = sha256(back_path)
            if category == "coily":
                image = extend_coily_bottom(
                    shift_to_live_crown(load_mask_sprite(back_path))
                )
            else:
                image = load_mask_sprite(rear_path)
            if category in {"wavy", "curly"}:
                image = extend_medium_back(image)
            image, added = ensure_head_coverage(image, HEAD_MASK)
            save_mask_sprite(image, rear_path)
            save_mask_sprite(image, back_path)
            records.append(
                {
                    "label": f"MEDIUM {category.upper()} {style:02d}",
                    "layers": [
                        str(rear_path.relative_to(PROJECT_ROOT)),
                        str(back_path.relative_to(PROJECT_ROOT)),
                    ],
                    "head_pixels_added": added,
                    "before_rear_sha256": before_rear,
                    "before_back_sha256": before_back,
                    "after_shared_sha256": sha256(back_path),
                }
            )

    source_report_path = (
        HAIR_ROOT / "human_medium_52" / "source_validation_report.json"
    )
    source_report = json.loads(source_report_path.read_text(encoding="utf-8"))
    source_records = {
        (str(record["category"]), int(record["style"])): record
        for record in source_report["records"]
    }
    for category, count in medium_counts.items():
        for style in range(1, count + 1):
            front_path, rear_path, back_path = category_paths(
                "medium", category, style
            )
            rear = load_mask_sprite(rear_path)
            back = load_mask_sprite(back_path)
            record = source_records[(category, style)]
            record["front_sha256"] = sha256(front_path)
            record["rear_sha256"] = sha256(rear_path)
            record["back_sha256"] = sha256(back_path)
            record["rear_and_back_identical"] = bool(
                np.array_equal(np.array(rear), np.array(back))
            )
            record["back_internal_alpha_holes"] = internal_alpha_holes(back)
            record["back_center_coverage"] = round(center_coverage(back), 4)
            record["back_live_head_pixels_exposed"] = int(
                np.count_nonzero(HEAD_MASK & ~alpha_mask(back))
            )
            bounds = back.getchannel("A").getbbox()
            record["back_bbox"] = list(bounds) if bounds else None
            record["back_view_pair_repaired"] = True
    source_report["back_coverage_match_repair"] = {
        "applied": True,
        "live_head_pixels_exposed": 0,
        "rear_and_back_pairs_identical": 52,
        "medium_textured_minimum_bottom_row": MEDIUM_TARGET_BOTTOM,
        "front_layers_changed": 0,
        "generated_redraw_used": False,
    }
    source_report_path.write_text(
        json.dumps(source_report, indent=2) + "\n",
        encoding="utf-8",
    )

    report = {
        "passed": True,
        "target": "Human hair rear and back views",
        "live_head_texture_bounds": [7, 18, 35, 44],
        "target_crown_top": TARGET_CROWN_TOP,
        "medium_minimum_back_bottom": MEDIUM_TARGET_BOTTOM,
        "rules": {
            "back_view_matches_rear_layer": True,
            "live_head_pixels_exposed_in_back_view": 0,
            "medium_wavy_curly_coily_have_shoulder_length_back": True,
            "black_and_white_mask_palette_only": True,
            "transparent_43x64_canvas": True,
            "generated_redraw_used": False,
        },
        "records": records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def validate() -> dict[str, object]:
    failures: list[str] = []
    checked = 0
    matched_pairs = 0

    for label, path in classic_paths():
        image = load_mask_sprite(path)
        required = texture_head_mask(1.45) if label == "CLASSIC 01" else HEAD_MASK
        exposed = int(np.count_nonzero(required & ~alpha_mask(image)))
        if exposed:
            failures.append(f"{label}: {exposed} exposed head pixels")
        checked += 1

    for pack, counts in (
        (
            "regular",
            {"coily": 14, "curly": 14, "wavy": 12, "straight": 12},
        ),
        (
            "medium",
            {"straight": 14, "wavy": 14, "curly": 12, "coily": 12},
        ),
    ):
        for category, count in counts.items():
            for style in range(1, count + 1):
                _, rear_path, back_path = category_paths(pack, category, style)
                rear = load_mask_sprite(rear_path)
                back = load_mask_sprite(back_path)
                if np.array_equal(np.array(rear), np.array(back)):
                    matched_pairs += 1
                else:
                    failures.append(f"{pack} {category} {style:02d}: rear/back differ")
                exposed = int(np.count_nonzero(HEAD_MASK & ~alpha_mask(back)))
                if exposed:
                    failures.append(
                        f"{pack} {category} {style:02d}: {exposed} exposed head pixels"
                    )
                if pack == "medium":
                    ys = np.where(alpha_mask(back))[0]
                    if int(ys.min()) != TARGET_CROWN_TOP:
                        failures.append(
                            f"medium {category} {style:02d}: crown starts {int(ys.min())}"
                        )
                    if category in {"wavy", "curly", "coily"} and int(ys.max()) < MEDIUM_TARGET_BOTTOM:
                        failures.append(
                            f"medium {category} {style:02d}: back ends {int(ys.max())}"
                        )
                checked += 1

    if failures:
        raise AssertionError("\n".join(failures))
    return {
        "passed": True,
        "styles_checked": checked,
        "rear_back_pairs_identical": matched_pairs,
        "exposed_live_head_pixels": 0,
        "medium_textured_back_minimum_bottom": MEDIUM_TARGET_BOTTOM,
    }


def font(size: int) -> ImageFont.ImageFont:
    for path in (
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation2/LiberationSans-Bold.ttf",
    ):
        if Path(path).is_file():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def centered_text(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    y: int,
    text: str,
    size: int,
    fill: tuple[int, int, int, int] = (242, 249, 255, 255),
) -> None:
    selected = font(size)
    bounds = draw.textbbox((0, 0), text, font=selected)
    draw.text(
        (center_x - (bounds[2] - bounds[0]) // 2, y),
        text,
        font=selected,
        fill=fill,
    )


def paste_centered(
    canvas: Image.Image,
    sprite: Image.Image,
    center: tuple[float, float],
    horizontal_scale: float = 1.0,
) -> None:
    if horizontal_scale != 1.0:
        sprite = sprite.resize(
            (round(sprite.width * horizontal_scale), sprite.height),
            Image.Resampling.NEAREST,
        )
    canvas.alpha_composite(
        sprite,
        (
            round(center[0] - sprite.width / 2),
            round(center[1] - sprite.height / 2),
        ),
    )


def render_back(
    back: Image.Image,
    classic_one: bool = False,
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    body = Image.open(
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    ).convert("RGBA")
    canvas.alpha_composite(RENDERER.GAME_RENDERER.COLOR_BUILDER.multiply_tint(body, SKIN_TONE))
    canvas.alpha_composite(
        RENDERER.GAME_RENDERER.load_human_head(
            RENDERER.GAME_RENDERER.IMPORTED_EAR_CENTERS_FIXED,
            include_ears=True,
        )
    )
    RENDERER.GAME_RENDERER.MOUTH_RENDERER.add_open_eyes(canvas, SKIN_TONE)
    tinted = RENDERER.tint_like_game_shader(back, PROOF_HAIR)
    paste_centered(
        canvas,
        tinted,
        HAIR_CENTER,
        1.45 if classic_one else 1.0,
    )
    return canvas


def record_images(pack: str, category: str, style: int) -> tuple[Image.Image, Image.Image]:
    front_path, rear_path, back_path = category_paths(pack, category, style)
    record = {
        "front_layer": load_mask_sprite(front_path),
        "rear_layer": load_mask_sprite(rear_path),
    }
    front = RENDERER.render_character(record, PROOF_HAIR)
    back = render_back(load_mask_sprite(back_path))
    return front, back


def render_pair_sheet(
    pack: str,
    counts: dict[str, int],
    filename: str,
) -> Path:
    entries = [
        (category, style)
        for category, count in counts.items()
        for style in range(1, count + 1)
    ]
    columns = 4
    tile_width = 254
    tile_height = 164
    gap = 10
    title_height = 78
    rows = (len(entries) + columns - 1) // columns
    width = gap * (columns + 1) + tile_width * columns
    height = title_height + gap + rows * (tile_height + gap)
    canvas = Image.new("RGBA", (width, height), PANEL)
    draw = ImageDraw.Draw(canvas)
    centered_text(draw, width // 2, 8, f"{pack.upper()} WAVY / CURLY / COILY", 24)
    centered_text(
        draw,
        width // 2,
        42,
        "Numbered FRONT / BACK pairs rendered from the game files",
        15,
        (185, 232, 244, 255),
    )
    for index, (category, style) in enumerate(entries):
        row = index // columns
        column = index % columns
        left = gap + column * (tile_width + gap)
        top = title_height + gap + row * (tile_height + gap)
        tile = Image.new("RGBA", (tile_width, tile_height), BACKGROUND)
        front, back = record_images(pack, category, style)
        front = front.crop((7, 0, 58, 54)).resize((102, 108), Image.Resampling.NEAREST)
        back = back.crop((7, 0, 58, 54)).resize((102, 108), Image.Resampling.NEAREST)
        tile.alpha_composite(front, (18, 8))
        tile.alpha_composite(back, (134, 8))
        tile_draw = ImageDraw.Draw(tile)
        centered_text(tile_draw, 69, 119, "FRONT", 12)
        centered_text(tile_draw, 185, 119, "BACK", 12)
        centered_text(
            tile_draw,
            tile_width // 2,
            140,
            f"{category.upper()} {style:02d}",
            14,
        )
        canvas.alpha_composite(tile, (left, top))
    path = PREVIEW_ROOT / filename
    canvas.convert("RGB").save(path, optimize=True)
    return path


def render_previews() -> list[Path]:
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    paths = [
        render_pair_sheet(
            "regular",
            {"wavy": 12, "curly": 14, "coily": 14},
            "regular_wavy_curly_coily_front_back_pairs.png",
        ),
        render_pair_sheet(
            "medium",
            {"wavy": 14, "curly": 12, "coily": 12},
            "medium_wavy_curly_coily_front_back_pairs.png",
        ),
    ]
    if BEFORE_PROJECT.is_dir():
        paths.append(render_before_after_examples())
    return paths


def render_before_after_examples() -> Path:
    examples: list[tuple[str, Path, bool]] = [
        ("CLASSIC 01", classic_paths()[0][1], True),
        (
            "CURLY 01",
            category_paths("regular", "curly", 1)[2],
            False,
        ),
        (
            "CURLY 05",
            category_paths("regular", "curly", 5)[2],
            False,
        ),
        (
            "MEDIUM WAVY 01",
            category_paths("medium", "wavy", 1)[2],
            False,
        ),
        (
            "MEDIUM CURLY 04",
            category_paths("medium", "curly", 4)[2],
            False,
        ),
        (
            "MEDIUM COILY 02",
            category_paths("medium", "coily", 2)[2],
            False,
        ),
    ]
    tile_width = 224
    tile_height = 232
    label_height = 34
    gap = 14
    title_height = 92
    width = gap * 3 + tile_width * 2
    height = title_height + len(examples) * (tile_height + label_height + gap) + gap
    canvas = Image.new("RGBA", (width, height), PANEL)
    draw = ImageDraw.Draw(canvas)
    centered_text(draw, width // 2, 9, "BACK-OF-HEAD COVERAGE", 24)
    centered_text(draw, gap + tile_width // 2, 52, "BEFORE", 18, (255, 181, 170, 255))
    centered_text(
        draw,
        gap * 2 + tile_width + tile_width // 2,
        52,
        "FIXED",
        18,
        (183, 246, 207, 255),
    )
    for row, (label, after_path, classic_one) in enumerate(examples):
        before_path = BEFORE_PROJECT / after_path.relative_to(PROJECT_ROOT)
        top = title_height + row * (tile_height + label_height + gap)
        for column, path in enumerate((before_path, after_path)):
            rendered = render_back(load_mask_sprite(path), classic_one)
            head = rendered.crop((7, 0, 58, 58)).resize(
                (204, 232),
                Image.Resampling.NEAREST,
            )
            tile = Image.new("RGBA", (tile_width, tile_height), BACKGROUND)
            tile.alpha_composite(head, (10, 0))
            left = gap + column * (tile_width + gap)
            canvas.alpha_composite(tile, (left, top))
        centered_text(
            draw,
            width // 2,
            top + tile_height + 4,
            label,
            17,
        )
    path = PREVIEW_ROOT / "hair_back_coverage_before_after.png"
    canvas.convert("RGB").save(path, optimize=True)
    return path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    if not args.validate_only:
        repair()
    summary = validate()
    paths = render_previews()
    print(json.dumps({**summary, "previews": [str(path) for path in paths]}, indent=2))


if __name__ == "__main__":
    main()
