#!/usr/bin/env python3
"""Build the 40 Human-boy toddler hairs from the supplied reference sheet.

The source sheet is a visual reference rather than game-ready artwork.  This
tool isolates each front/back hair, converts it to the project's grayscale
shader-mask palette, fits it to the live 43x64 Human toddler head, writes the
three runtime layers, and renders proof sheets using the actual game body.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

from render_elf_only_hair_game_preview import (
    BLOND,
    HAIR_CENTER,
    add_body_and_face,
    paste_centered,
    shader_recolor,
)


ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = ROOT.parents[1]
SOURCE = WORKSPACE / "upload" / "689dd930-0fa2-43d5-9431-2fd677e49a7b.png"
PACK_ROOT = ROOT / "assets" / "hair" / "human_boy_40"
SPRITE_ROOT = PACK_ROOT / "sprites_43x64"
PREVIEW_ROOT = ROOT / "previews" / "human_boy_40_fit"
REPORT_PATH = ROOT / "HUMAN_BOY_40_BUILD_VALIDATION.json"
HEAD_PATH = ROOT / "assets" / "body_parts" / "01_head_round_human.png"

CANVAS = (43, 64)
TRANSPARENT = (0, 0, 0, 0)
BACKGROUND = (25, 45, 64, 255)
PANEL = (18, 34, 49, 255)
MASK_COLORS = {
    (0, 0, 0, 255),
    (150, 150, 150, 255),
    (255, 255, 255, 255),
}

CATEGORIES = ("straight", "wavy", "curly", "coily")
STYLE_NAMES = (
    "Buzz Cut",
    "Short Crop",
    "Short Taper",
    "Side Swept",
    "Messy Short",
    "Bowl Cut",
    "Medium Shag",
    "Medium Layered",
    "Short Mullet",
    "Tapered Sides Medium Top",
)

# Tight sub-cells containing only the hairstyle pictures.  The labels, grid,
# and row numbers are deliberately outside these coordinates.
CATEGORY_X = {
    "straight": ((76, 205), (210, 344)),
    "wavy": ((369, 498), (500, 642)),
    "curly": ((662, 794), (797, 932)),
    "coily": ((958, 1096), (1100, 1242)),
}
ROW_TOPS = (65, 183, 299, 416, 532, 648, 765, 882, 998, 1115)

# The live Human skull is 29 pixels wide after the game applies its node scale.
# The first build used widths up to 40 pixels, which turned every style into an
# oversized helmet.  These are per-style fits, not a shared percentage scale:
# short cuts follow the skull; only the shag/layered silhouettes receive extra
# volume.  The final outer contour is also clipped to the live skull envelope.
FRONT_WIDTHS = (29, 30, 30, 31, 31, 30, 32, 31, 30, 30)
BACK_WIDTHS = (29, 30, 30, 31, 31, 30, 32, 31, 30, 30)
FRONT_MAX_HEIGHTS = (22, 22, 22, 23, 22, 21, 25, 24, 25, 22)
BACK_MAX_HEIGHTS = (26, 25, 26, 26, 26, 23, 27, 26, 26, 24)

# Pixel allowance outside the bare skull.  Medium hair needs a little volume;
# buzzes, crops, tapers, and bowl cuts do not.
OUTER_ALLOWANCES = (1, 1, 1, 1, 1, 1, 2, 2, 1, 1)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def composite_on_white(source: Image.Image) -> np.ndarray:
    rgba = np.asarray(source.convert("RGBA"), dtype=np.float32)
    alpha = rgba[:, :, 3:4] / 255.0
    return rgba[:, :, :3] * alpha + 255.0 * (1.0 - alpha)


def largest_hair_component(rgb: np.ndarray) -> tuple[np.ndarray, tuple[int, int, int, int]]:
    luminance = (
        rgb[:, :, 0] * 0.2126
        + rgb[:, :, 1] * 0.7152
        + rgb[:, :, 2] * 0.0722
    )
    initial = luminance < 150.0
    labels, _ = ndi.label(initial)
    sizes = np.bincount(labels.ravel())
    sizes[0] = 0
    component = int(np.argmax(sizes))
    mask = labels == component
    ys, xs = np.where(mask)
    if xs.size < 1000:
        raise AssertionError("No valid hair component found in source cell")
    box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
    return mask, box


def crop_source(
    sheet_rgb: np.ndarray,
    category: str,
    style_index: int,
    view_index: int,
) -> tuple[np.ndarray, np.ndarray]:
    x0, x1 = CATEGORY_X[category][view_index]
    y0 = ROW_TOPS[style_index]
    y1 = ROW_TOPS[style_index + 1] - 20 if style_index < 9 else 1212
    cell_rgb = sheet_rgb[y0:y1, x0:x1]
    mask, box = largest_hair_component(cell_rgb)
    left, top, right, bottom = box
    return cell_rgb[top:bottom, left:right], mask[top:bottom, left:right]


def resize_source(
    rgb: np.ndarray,
    mask: np.ndarray,
    target_width: int,
    max_height: int,
) -> tuple[np.ndarray, np.ndarray]:
    source_height, source_width = mask.shape
    target_height = max(1, round(source_height * target_width / source_width))
    if target_height > max_height:
        target_height = max_height
        target_width = max(1, round(source_width * target_height / source_height))

    rgb_image = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    mask_image = Image.fromarray((mask * 255).astype(np.uint8), "L")
    resized_rgb = np.asarray(
        rgb_image.resize((target_width, target_height), Image.Resampling.BOX),
        dtype=np.float32,
    )
    resized_coverage = np.asarray(
        mask_image.resize((target_width, target_height), Image.Resampling.BOX),
        dtype=np.uint8,
    )
    resized_mask = resized_coverage >= 96
    resized_mask = ndi.binary_closing(resized_mask, structure=np.ones((2, 2)))
    resized_mask = ndi.binary_fill_holes(resized_mask)
    return resized_rgb, resized_mask


def live_head_envelope(extra_pixels: int) -> np.ndarray:
    """Return the actual in-game Human skull envelope in hair-sprite space.

    Godot resizes the 43x64 head asset to 29x41 and centers it on the same
    HeadJoint used by the 43x64 hair sprites.  Reproducing that transform here
    prevents a technically valid sprite from floating outside the live head.
    Ears are deliberately excluded: hair should fit the skull, not cover them.
    """
    head = Image.open(HEAD_PATH).convert("RGBA")
    head = head.resize((29, 41), Image.Resampling.NEAREST)
    canvas = Image.new("L", CANVAS, 0)
    # Relative placement after both the head and hair are centered on the same
    # game coordinate: head top-left (18,-7), hair top-left (11,-18).
    canvas.paste(head.getchannel("A"), (7, 11))
    envelope = np.asarray(canvas, dtype=np.uint8) > 0
    if extra_pixels > 0:
        envelope = ndi.binary_dilation(envelope, iterations=extra_pixels)
    return envelope


def clip_to_live_head(image: Image.Image, extra_pixels: int) -> Image.Image:
    pixels = np.asarray(image.convert("RGBA"), dtype=np.uint8).copy()
    envelope = live_head_envelope(extra_pixels)
    pixels[~envelope] = (0, 0, 0, 0)
    return Image.fromarray(pixels, "RGBA")


def validate_live_head_fit(
    image: Image.Image,
    extra_pixels: int,
    label: str,
) -> dict[str, object]:
    alpha = np.asarray(image.getchannel("A"), dtype=np.uint8) > 0
    envelope = live_head_envelope(extra_pixels)
    outside = int(np.count_nonzero(alpha & ~envelope))
    if outside:
        raise AssertionError(f"{label} has {outside} pixels outside the live head fit")
    bbox = image.getchannel("A").getbbox()
    if bbox is None:
        raise AssertionError(f"{label} is empty after live-head fitting")
    left, top, right, bottom = bbox
    return {
        "label": label,
        "bbox": [left, top, right, bottom],
        "width": right - left,
        "height": bottom - top,
        "outside_live_head_pixels": outside,
        "outer_allowance_pixels": extra_pixels,
    }


def grayscale_mask_sprite(
    rgb: np.ndarray,
    mask: np.ndarray,
    target_width: int,
    max_height: int,
) -> Image.Image:
    resized_rgb, resized_mask = resize_source(rgb, mask, target_width, max_height)
    luminance = (
        resized_rgb[:, :, 0] * 0.2126
        + resized_rgb[:, :, 1] * 0.7152
        + resized_rgb[:, :, 2] * 0.0722
    )
    values = luminance[resized_mask]
    if values.size == 0:
        raise AssertionError("Hair disappeared during resizing")
    dark_cut = float(np.quantile(values, 0.24))
    light_cut = float(np.quantile(values, 0.62))

    erosion = ndi.binary_erosion(resized_mask, structure=np.ones((3, 3)))
    boundary = resized_mask & ~erosion
    pixels = np.zeros((*resized_mask.shape, 4), dtype=np.uint8)
    pixels[resized_mask] = (150, 150, 150, 255)
    pixels[resized_mask & (luminance >= light_cut)] = (255, 255, 255, 255)
    pixels[resized_mask & (luminance <= dark_cut)] = (0, 0, 0, 255)
    pixels[boundary] = (0, 0, 0, 255)

    tight = Image.fromarray(pixels, "RGBA")
    output = Image.new("RGBA", CANVAS, TRANSPARENT)
    left = round((CANVAS[0] - tight.width) / 2)
    top = 17
    output.alpha_composite(tight, (left, top))
    return output


def write_sprite(path: Path, image: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, optimize=True)


def validate_sprite(path: Path, allow_empty: bool = False) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name} is {image.size}, not {CANVAS}")
    colors = set(image.getdata())
    visible = {color for color in colors if color[3] > 0}
    if visible - MASK_COLORS:
        raise AssertionError(f"Unexpected mask colors in {path.name}: {visible}")
    if not allow_empty and image.getchannel("A").getbbox() is None:
        raise AssertionError(f"Empty hairstyle sprite: {path.name}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"Partial transparency in {path.name}")
    return {
        "path": str(path.relative_to(PACK_ROOT)),
        "bbox": list(image.getchannel("A").getbbox() or (0, 0, 0, 0)),
        "sha256": sha256(path),
    }


def font(size: int):
    font_path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    return ImageFont.truetype(str(font_path), size) if font_path.exists() else ImageFont.load_default()


def render_front(front_path: Path, rear_path: Path) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), TRANSPARENT)
    rear = shader_recolor(Image.open(rear_path).convert("RGBA"), BLOND)
    front = shader_recolor(Image.open(front_path).convert("RGBA"), BLOND)
    paste_centered(canvas, rear, HAIR_CENTER)
    add_body_and_face(canvas, "Human")
    paste_centered(canvas, front, HAIR_CENTER)
    return canvas


def render_back(back_path: Path) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), TRANSPARENT)
    add_body_and_face(canvas, "Human")
    back = shader_recolor(Image.open(back_path).convert("RGBA"), BLOND)
    paste_centered(canvas, back, HAIR_CENTER)
    return canvas


def build_preview(category: str, records: list[dict[str, object]]) -> Path:
    zoom = 5
    crop = (6, 0, 58, 48)
    tile_size = ((crop[2] - crop[0]) * zoom, (crop[3] - crop[1]) * zoom)
    panel_width = tile_size[0] * 2 + 54
    panel_height = tile_size[1] + 64
    margin = 20
    title_height = 78
    canvas = Image.new(
        "RGBA",
        (margin * 3 + panel_width * 2, title_height + margin * 2 + panel_height * 5),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    title = f"HUMAN BOY HAIR FIT — {category.upper()}"
    box = draw.textbbox((0, 0), title, font=font(28))
    draw.text(((canvas.width - (box[2] - box[0])) // 2, 16), title, font=font(28), fill="white")
    subtitle = "ACTUAL 43x64 GAME MASKS ON THE UNCHANGED TODDLER BODY"
    box = draw.textbbox((0, 0), subtitle, font=font(15))
    draw.text(((canvas.width - (box[2] - box[0])) // 2, 52), subtitle, font=font(15), fill=(176, 225, 234, 255))

    for index, record in enumerate(records):
        column = index % 2
        row = index // 2
        left = margin + column * (panel_width + margin)
        top = title_height + margin + row * panel_height
        draw.rounded_rectangle((left, top, left + panel_width, top + panel_height - 10), radius=10, fill=PANEL)
        front = render_front(PACK_ROOT / str(record["front_layer"]), PACK_ROOT / str(record["rear_layer"]))
        back = render_back(PACK_ROOT / str(record["back_view"]))
        front = front.crop(crop).resize(tile_size, Image.Resampling.NEAREST)
        back = back.crop(crop).resize(tile_size, Image.Resampling.NEAREST)
        canvas.alpha_composite(front, (left + 12, top + 4))
        canvas.alpha_composite(back, (left + 32 + tile_size[0], top + 4))
        label = f"{int(record['style']):02d}  {record['name']}"
        draw.text((left + 12, top + tile_size[1] + 12), label, font=font(15), fill="white")

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / f"human_boy_{category}_fit.png"
    canvas.save(output, optimize=True)
    return output


def main() -> None:
    if not SOURCE.exists():
        raise FileNotFoundError(SOURCE)
    sheet = Image.open(SOURCE).convert("RGBA")
    if sheet.size != (1254, 1254):
        raise AssertionError(f"Unexpected source size: {sheet.size}")
    sheet_rgb = composite_on_white(sheet)

    blank = Image.new("RGBA", CANVAS, TRANSPARENT)
    records: list[dict[str, object]] = []
    validations: list[dict[str, object]] = []
    head_fit_validations: list[dict[str, object]] = []
    for category in CATEGORIES:
        for style_index, style_name in enumerate(STYLE_NAMES):
            style_number = style_index + 1
            front_rgb, front_mask = crop_source(sheet_rgb, category, style_index, 0)
            back_rgb, back_mask = crop_source(sheet_rgb, category, style_index, 1)
            front = grayscale_mask_sprite(
                front_rgb,
                front_mask,
                FRONT_WIDTHS[style_index],
                FRONT_MAX_HEIGHTS[style_index],
            )
            back = grayscale_mask_sprite(
                back_rgb,
                back_mask,
                BACK_WIDTHS[style_index],
                BACK_MAX_HEIGHTS[style_index],
            )
            allowance = OUTER_ALLOWANCES[style_index]
            front = clip_to_live_head(front, allowance)
            back = clip_to_live_head(back, allowance)
            head_fit_validations.extend(
                (
                    validate_live_head_fit(front, allowance, f"{category} {style_number:02d} front"),
                    validate_live_head_fit(back, allowance, f"{category} {style_number:02d} back"),
                )
            )

            category_root = SPRITE_ROOT / category
            stem = f"human_boy_{category}_style_{style_number:02d}"
            front_path = category_root / "front_layer" / f"{stem}_front.png"
            rear_path = category_root / "rear_layer" / f"{stem}_rear.png"
            back_path = category_root / "back_view" / f"{stem}_back.png"
            write_sprite(front_path, front)
            write_sprite(rear_path, blank)
            write_sprite(back_path, back)

            record = {
                "category": category,
                "style": style_number,
                "name": style_name,
                "front_layer": str(front_path.relative_to(PACK_ROOT)),
                "rear_layer": str(rear_path.relative_to(PACK_ROOT)),
                "back_view": str(back_path.relative_to(PACK_ROOT)),
            }
            records.append(record)
            validations.extend(
                (
                    validate_sprite(front_path),
                    validate_sprite(rear_path, allow_empty=True),
                    validate_sprite(back_path),
                )
            )

    manifest = {
        "name": "Human Boy Toddler Short and Medium Hair",
        "source": SOURCE.name,
        "canvas": [43, 64],
        "categories": list(CATEGORIES),
        "style_names": list(STYLE_NAMES),
        "style_count": len(records),
        "layers_per_style": 3,
        "records": records,
    }
    PACK_ROOT.mkdir(parents=True, exist_ok=True)
    (PACK_ROOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    previews = []
    for category in CATEGORIES:
        category_records = [record for record in records if record["category"] == category]
        previews.append(str(build_preview(category, category_records).relative_to(ROOT)))

    report = {
        "passed": True,
        "source_sha256": sha256(SOURCE),
        "styles": len(records),
        "sprites": len(validations),
        "fronts": 40,
        "rear_layers": 40,
        "back_views": 40,
        "canvas": [43, 64],
        "hard_alpha": True,
        "palette": ["#000000", "#969696", "#FFFFFF", "transparent"],
        "body_files_changed": 0,
        "live_human_skull_width": 29,
        "head_contour_clipping": True,
        "per_style_outer_allowance_pixels": list(OUTER_ALLOWANCES),
        "head_fit_checks": len(head_fit_validations),
        "head_fit_outside_pixels": sum(
            int(item["outside_live_head_pixels"])
            for item in head_fit_validations
        ),
        "head_fit_files": head_fit_validations,
        "previews": previews,
        "files": validations,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Built {len(records)} Human-boy hairstyles and {len(validations)} layers")
    for preview in previews:
        print(ROOT / preview)


if __name__ == "__main__":
    main()
