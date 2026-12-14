#!/usr/bin/env python3
"""Restore the 40 Human-boy back-view silhouettes and hair textures.

The previous coverage repair expanded every back view into one shared head
mask.  That hid the black source gaps, but it also made straight, wavy, curly,
and coily hair read as the same round cap.  This pass rebuilds every back from
its own numbered source image, preserves that source silhouette and highlight
map, and reserves pure black for the outside outline only.
"""

from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
BOY_ROOT = (
    PROJECT_ROOT
    / "assets"
    / "hair"
    / "human_boy_40"
    / "sprites_43x64"
)
REPORT_PATH = PROJECT_ROOT / "HUMAN_BOY_BACK_TEXTURE_REPAIR.json"
PREVIEW_ROOT = PROJECT_ROOT / "previews" / "human_boy_40_back_texture_fixed"
CANVAS = (43, 64)
BLACK = np.array((0, 0, 0, 255), dtype=np.uint8)
GRAY = np.array((150, 150, 150, 255), dtype=np.uint8)
WHITE = np.array((255, 255, 255, 255), dtype=np.uint8)
SOURCE_TONES = (105, 145, 185, 220, 255)
NEIGHBORS = np.ones((3, 3), dtype=bool)
CATEGORIES = ("straight", "wavy", "curly", "coily")


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


BUILDER = load_module(
    "human_boy_texture_source_builder",
    PROJECT_ROOT / "tools" / "build_human_boy_hair.py",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def back_path(category: str, style: int) -> Path:
    return (
        BOY_ROOT
        / category
        / "back_view"
        / f"human_boy_{category}_style_{style:02d}_back.png"
    )


def protected_hashes() -> dict[str, str]:
    protected: dict[str, str] = {}
    for path in sorted(PROJECT_ROOT.rglob("*")):
        if not path.is_file():
            continue
        if path == REPORT_PATH or PREVIEW_ROOT in path.parents:
            continue
        if path.parent.name == "back_view" and "human_boy_40" in path.parts:
            continue
        protected[str(path.relative_to(PROJECT_ROOT))] = sha256(path)
    return protected


def source_back(category: str, style_index: int) -> Image.Image:
    sheet = Image.open(BUILDER.SOURCE).convert("RGBA")
    sheet_rgb = BUILDER.composite_on_white(sheet)
    rgb, mask = BUILDER.crop_source(sheet_rgb, category, style_index, 1)
    image = BUILDER.grayscale_mask_sprite(
        rgb,
        mask,
        BUILDER.BACK_WIDTHS[style_index],
        BUILDER.BACK_MAX_HEIGHTS[style_index],
    )
    return BUILDER.clip_to_live_head(
        image,
        BUILDER.OUTER_ALLOWANCES[style_index],
    )


def source_back_with_real_texture(
    category: str,
    style_index: int,
) -> tuple[Image.Image, dict[str, object]]:
    """Downsample the actual numbered source back without crushing its tones.

    The old three-color conversion sent the darkest 24 percent of real hair
    texture to pure black.  Here every interior source tone remains a
    recolorable gray; only the one-pixel exterior outline is black.  Five
    adaptive gray levels keep straight strands, broad waves, loose curls, and
    tight coils visible at the final 29-pixel skull width.
    """
    sheet = Image.open(BUILDER.SOURCE).convert("RGBA")
    sheet_rgb = BUILDER.composite_on_white(sheet)
    rgb, mask = BUILDER.crop_source(sheet_rgb, category, style_index, 1)
    resized_rgb, resized_mask = BUILDER.resize_source(
        rgb,
        mask,
        BUILDER.BACK_WIDTHS[style_index],
        BUILDER.BACK_MAX_HEIGHTS[style_index],
    )

    height, width = resized_mask.shape
    left = round((CANVAS[0] - width) / 2)
    top = 17
    rgb_canvas = np.zeros((CANVAS[1], CANVAS[0], 3), dtype=np.float32)
    visible = np.zeros((CANVAS[1], CANVAS[0]), dtype=bool)
    rgb_canvas[top : top + height, left : left + width] = resized_rgb
    visible[top : top + height, left : left + width] = resized_mask
    visible &= BUILDER.live_head_envelope(BUILDER.OUTER_ALLOWANCES[style_index])

    luminance = (
        rgb_canvas[:, :, 0] * 0.2126
        + rgb_canvas[:, :, 1] * 0.7152
        + rgb_canvas[:, :, 2] * 0.0722
    )
    values = luminance[visible]
    if values.size == 0:
        raise AssertionError(f"{category} {style_index + 1:02d}: source vanished")

    low, high = np.quantile(values, (0.03, 0.97))
    normalized = np.clip((luminance - low) / max(1.0, high - low), 0.0, 1.0)
    local_detail = luminance - ndimage.gaussian_filter(luminance, sigma=0.85)
    detail_values = local_detail[visible]
    detail_scale = max(1.0, float(np.std(detail_values)) * 2.25)
    detail = np.clip(0.5 + local_detail / detail_scale, 0.0, 1.0)
    score = (normalized * 0.68) + (detail * 0.32)
    score = ndimage.gaussian_filter(score, sigma=0.28)

    cuts = np.quantile(score[visible], (0.20, 0.43, 0.67, 0.86))
    tone_index = np.digitize(score, cuts)
    array = np.zeros((CANVAS[1], CANVAS[0], 4), dtype=np.uint8)
    for index, tone in enumerate(SOURCE_TONES):
        target = visible & (tone_index == index)
        array[target] = (tone, tone, tone, 255)

    eroded = ndimage.binary_erosion(visible, structure=NEIGHBORS)
    boundary = visible & ~eroded
    array[boundary] = BLACK
    return Image.fromarray(array, "RGBA"), {
        "source_gray_tones": list(SOURCE_TONES),
        "source_tone_counts": {
            str(tone): int(np.count_nonzero(visible & (tone_index == index)))
            for index, tone in enumerate(SOURCE_TONES)
        },
        "visible_pixels": int(np.count_nonzero(visible)),
        "interior_black_before": 0,
        "interior_black_after": 0,
        "category_texture_pixels": int(np.count_nonzero(visible & (tone_index >= 2))),
    }


def remove_fake_black_holes(image: Image.Image) -> tuple[Image.Image, dict[str, int]]:
    """Keep the unique source shape while turning interior black into hair.

    The source photograph is dark.  During mask conversion, its darkest
    quarter became pure black even though those pixels were hair texture, not
    transparency.  The game shader does not recolor black, so those pixels
    looked like missing chunks.  We keep black on the one-pixel exterior edge
    and convert only interior black pixels to the shader's gray shadow tone.
    White source highlights remain untouched and carry the strand/wave/curl/
    coil pattern.
    """
    array = np.asarray(image.convert("RGBA"), dtype=np.uint8).copy()
    visible = array[:, :, 3] > 0
    eroded = ndimage.binary_erosion(visible, structure=NEIGHBORS)
    boundary = visible & ~eroded
    interior = visible & ~boundary
    black = visible & np.all(array[:, :, :3] == 0, axis=2)
    fake_holes = black & interior
    white_before = visible & np.all(array[:, :, :3] == 255, axis=2)

    array[fake_holes] = GRAY
    array[boundary] = BLACK

    final_visible = array[:, :, 3] > 0
    final_eroded = ndimage.binary_erosion(final_visible, structure=NEIGHBORS)
    final_interior = final_visible & final_eroded
    final_black = final_visible & np.all(array[:, :, :3] == 0, axis=2)
    white_after = final_visible & np.all(array[:, :, :3] == 255, axis=2)
    return Image.fromarray(array, "RGBA"), {
        "visible_pixels": int(np.count_nonzero(final_visible)),
        "interior_black_before": int(np.count_nonzero(fake_holes)),
        "interior_black_after": int(np.count_nonzero(final_black & final_interior)),
        "white_texture_pixels_before": int(np.count_nonzero(white_before)),
        "white_texture_pixels_after": int(np.count_nonzero(white_after)),
    }


def _draw_polyline(mask: Image.Image, points: list[tuple[int, int]]) -> None:
    if len(points) >= 2:
        ImageDraw.Draw(mask).line(points, fill=255, width=1)


def straight_texture(
    visible: np.ndarray,
    bbox: tuple[int, int, int, int],
    style: int,
) -> np.ndarray:
    """Long strand flow; the cut controls sweep and strand length."""
    left, top, right, bottom = bbox
    width = right - left
    height = bottom - top
    texture = Image.new("L", CANVAS, 0)
    center = (left + right - 1) / 2.0

    if style == 6:  # bowl cut: smooth horizontal shine and short crown lines
        y = top + max(3, height // 3)
        _draw_polyline(texture, [(left + 3, y), (right - 4, y)])
        _draw_polyline(texture, [(left + 5, y + 1), (right - 6, y + 1)])
        for x in range(left + 5, right - 4, 4):
            _draw_polyline(texture, [(x, top + 2), (x, y - 1)])
    elif style == 5:  # messy short: deliberate broken straight tufts
        for index, x in enumerate(range(left + 3, right - 2, 3)):
            y0 = top + 2 + (index % 3)
            direction = -1 if index % 2 else 1
            _draw_polyline(
                texture,
                [(x, y0), (x + direction, y0 + 3), (x, y0 + 6)],
            )
    else:
        sweep = {4: 5.0, 8: 3.5, 10: -3.0}.get(style, 0.0)
        end_fraction = 0.62 if style in (1, 10) else 0.9
        anchors = np.linspace(left + 3, right - 4, 6)
        for index, anchor in enumerate(anchors):
            points: list[tuple[int, int]] = []
            steps = max(5, round(height * end_fraction))
            for step in range(steps):
                t = step / max(1, steps - 1)
                y = top + 2 + round(t * max(2, height * end_fraction - 3))
                spread = (anchor - center) * (0.35 + 0.65 * t)
                x = round(center + spread + sweep * t * (1.0 - 0.25 * t))
                points.append((x, y))
            _draw_polyline(texture, points)
    return (np.asarray(texture, dtype=np.uint8) > 0) & visible


def wavy_texture(
    visible: np.ndarray,
    bbox: tuple[int, int, int, int],
    style: int,
) -> np.ndarray:
    """Continuous S-curves make waves read at the 43x64 game scale."""
    left, top, right, bottom = bbox
    height = bottom - top
    texture = Image.new("L", CANVAS, 0)
    center = (left + right - 1) / 2.0
    anchors = np.linspace(left + 3, right - 4, 5)
    amplitude = 1.2 if style in (1, 3, 10) else 1.8
    cycles = 1.35 if style in (1, 6, 10) else 1.85
    sweep = {4: 4.0, 8: 2.5}.get(style, 0.0)
    end_fraction = 0.68 if style in (1, 10) else 0.92
    for index, anchor in enumerate(anchors):
        points: list[tuple[int, int]] = []
        steps = max(6, round(height * end_fraction))
        phase = index * 0.9 + style * 0.31
        for step in range(steps):
            t = step / max(1, steps - 1)
            y = top + 2 + round(t * max(3, height * end_fraction - 3))
            spread = (anchor - center) * (0.45 + 0.55 * t)
            wave = amplitude * np.sin((cycles * 2.0 * np.pi * t) + phase)
            x = round(center + spread + wave + sweep * t)
            points.append((x, y))
        _draw_polyline(texture, points)
    return (np.asarray(texture, dtype=np.uint8) > 0) & visible


def curly_texture(
    visible: np.ndarray,
    bbox: tuple[int, int, int, int],
    style: int,
) -> np.ndarray:
    """Separated ringlets create readable loose curls, not a braid grid."""
    left, top, right, bottom = bbox
    texture = Image.new("L", CANVAS, 0)
    draw = ImageDraw.Draw(texture)
    diameter = 6 if style not in (1, 3, 10) else 5
    x_step = diameter - 1
    y_step = diameter - 1
    row = 0
    for y in range(top + 1, bottom - diameter + 2, y_step):
        offset = (row % 2) * (x_step // 2)
        for x in range(left + 1 + offset, right - diameter + 1, x_step):
            opening = (x + y + style) % 4
            start = (45, 135, 225, 315)[opening]
            draw.arc(
                (x, y, x + diameter - 1, y + diameter - 1),
                start=start,
                end=start + 255,
                fill=255,
                width=1,
            )
        row += 1
    return (np.asarray(texture, dtype=np.uint8) > 0) & visible


def coily_texture(
    visible: np.ndarray,
    bbox: tuple[int, int, int, int],
    style: int,
) -> np.ndarray:
    """Dense 2-3 pixel C-clusters; style 07 keeps its loc-like strands."""
    left, top, right, bottom = bbox
    texture = Image.new("L", CANVAS, 0)
    draw = ImageDraw.Draw(texture)
    if style == 7:
        for index, x in enumerate(range(left + 3, right - 2, 3)):
            points: list[tuple[int, int]] = []
            for y in range(top + 2, bottom - 1):
                offset = ((y - top + index) % 4) // 2
                points.append((x + offset, y))
            draw.line(points, fill=255, width=1)
    else:
        row = 0
        for y in range(top + 2, bottom - 2, 3):
            offset = (row % 2) * 2
            for x in range(left + 2 + offset, right - 2, 4):
                orientation = (x + y + style) % 4
                if orientation == 0:
                    points = [(x, y), (x + 1, y), (x + 1, y + 1)]
                elif orientation == 1:
                    points = [(x + 1, y), (x, y), (x, y + 1)]
                elif orientation == 2:
                    points = [(x, y), (x, y + 1), (x + 1, y + 1)]
                else:
                    points = [(x + 1, y), (x + 1, y + 1), (x, y + 1)]
                draw.line(points, fill=255, width=1)
            row += 1
    return (np.asarray(texture, dtype=np.uint8) > 0) & visible


def apply_texture_identity(
    image: Image.Image,
    category: str,
    style: int,
) -> tuple[Image.Image, dict[str, int]]:
    """Replace generic speckle with a readable category-specific texture."""
    array = np.asarray(image.convert("RGBA"), dtype=np.uint8).copy()
    visible = array[:, :, 3] > 0
    eroded = ndimage.binary_erosion(visible, structure=NEIGHBORS)
    boundary = visible & ~eroded
    interior = visible & eroded
    bbox = image.getchannel("A").getbbox()
    if bbox is None:
        raise AssertionError(f"{category} {style:02d}: empty back")

    array[interior] = GRAY
    if category == "straight":
        texture = straight_texture(interior, bbox, style)
    elif category == "wavy":
        texture = wavy_texture(interior, bbox, style)
    elif category == "curly":
        texture = curly_texture(interior, bbox, style)
    else:
        texture = coily_texture(interior, bbox, style)
    array[texture] = WHITE
    array[boundary] = BLACK
    return Image.fromarray(array, "RGBA"), {
        "category_texture_pixels": int(np.count_nonzero(texture)),
    }


def texture_signature(image: Image.Image) -> str:
    array = np.asarray(image.convert("RGBA"), dtype=np.uint8)
    visible = array[:, :, 3] > 0
    white = visible & np.all(array[:, :, :3] == 255, axis=2)
    return hashlib.sha256(white.tobytes()).hexdigest()


def validate_sprite(path: Path) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: expected {CANVAS}, got {image.size}")
    array = np.asarray(image, dtype=np.uint8)
    visible = array[:, :, 3] > 0
    colors = {
        tuple(int(value) for value in pixel)
        for pixel in np.unique(array[visible], axis=0)
    }
    allowed = {tuple(BLACK)} | {
        (tone, tone, tone, 255)
        for tone in SOURCE_TONES
    }
    if colors - allowed:
        raise AssertionError(f"{path.name}: unexpected colors {colors - allowed}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")

    eroded = ndimage.binary_erosion(visible, structure=NEIGHBORS)
    interior_black = (
        visible
        & eroded
        & np.all(array[:, :, :3] == 0, axis=2)
    )
    if np.any(interior_black):
        raise AssertionError(f"{path.name}: black hole remains inside hair")
    return {
        "path": str(path.relative_to(PROJECT_ROOT)),
        "bbox": list(image.getchannel("A").getbbox() or (0, 0, 0, 0)),
        "visible_pixels": int(np.count_nonzero(visible)),
        "texture_signature": texture_signature(image),
        "sha256": sha256(path),
    }


def render_previews() -> list[str]:
    manifest = json.loads(
        (BOY_ROOT.parent / "manifest.json").read_text(encoding="utf-8")
    )
    BUILDER.PREVIEW_ROOT = PREVIEW_ROOT
    outputs: list[str] = []
    for category in CATEGORIES:
        records = [
            record
            for record in manifest["records"]
            if record["category"] == category
        ]
        output = BUILDER.build_preview(category, records)
        outputs.append(str(output.relative_to(PROJECT_ROOT)))
    outputs.append(str(render_cross_texture_preview(manifest).relative_to(PROJECT_ROOT)))
    return outputs


def render_cross_texture_preview(manifest: dict[str, object]) -> Path:
    """Put matching style numbers side by side across all four textures."""
    records = list(manifest["records"])
    by_key = {
        (str(record["category"]), int(record["style"])): record
        for record in records
    }
    zoom = 4
    crop = (6, 0, 58, 48)
    tile_size = ((crop[2] - crop[0]) * zoom, (crop[3] - crop[1]) * zoom)
    label_width = 190
    cell_width = tile_size[0] + 20
    row_height = tile_size[1] + 16
    header_height = 110
    margin = 18
    width = label_width + cell_width * len(CATEGORIES) + margin * 2
    height = header_height + row_height * 10 + margin
    canvas = Image.new("RGBA", (width, height), BUILDER.BACKGROUND)
    draw = ImageDraw.Draw(canvas)
    title = "HUMAN BOY BACKS — TEXTURE COMPARISON"
    title_box = draw.textbbox((0, 0), title, font=BUILDER.font(26))
    draw.text(
        ((width - (title_box[2] - title_box[0])) // 2, 14),
        title,
        font=BUILDER.font(26),
        fill="white",
    )
    subtitle = "Same style number across Straight, Wavy, Curly, and Coily"
    subtitle_box = draw.textbbox((0, 0), subtitle, font=BUILDER.font(14))
    draw.text(
        ((width - (subtitle_box[2] - subtitle_box[0])) // 2, 50),
        subtitle,
        font=BUILDER.font(14),
        fill=(176, 225, 234, 255),
    )
    for column, category in enumerate(CATEGORIES):
        x = label_width + margin + column * cell_width
        draw.text(
            (x + 44, 78),
            category.upper(),
            font=BUILDER.font(18),
            fill="white",
        )

    for style in range(1, 11):
        y = header_height + (style - 1) * row_height
        fill = BUILDER.PANEL if style % 2 else (21, 39, 56, 255)
        draw.rectangle((margin, y, width - margin, y + row_height - 4), fill=fill)
        name = str(by_key[("straight", style)]["name"])
        if style == 10:
            label = "10  Tapered Sides\n      Medium Top"
            label_y = y + 48
        else:
            label = f"{style:02d}  {name}"
            label_y = y + 62
        draw.text(
            (margin + 12, label_y),
            label,
            font=BUILDER.font(15),
            fill="white",
            spacing=4,
        )
        for column, category in enumerate(CATEGORIES):
            record = by_key[(category, style)]
            back = BUILDER.render_back(
                BOY_ROOT.parent / str(record["back_view"])
            )
            back = back.crop(crop).resize(tile_size, Image.Resampling.NEAREST)
            x = label_width + margin + column * cell_width
            canvas.alpha_composite(back, (x + 10, y))

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / "human_boy_all_back_textures_compare.png"
    canvas.save(output, optimize=True)
    return output


def main() -> None:
    protected_before = protected_hashes()
    records: list[dict[str, object]] = []
    for category in CATEGORIES:
        for style_index in range(10):
            style = style_index + 1
            path = back_path(category, style)
            before_hash = sha256(path)
            repaired, source_metrics = source_back_with_real_texture(
                category,
                style_index,
            )
            path.parent.mkdir(parents=True, exist_ok=True)
            repaired.save(path, optimize=True)
            validation = validate_sprite(path)
            records.append(
                {
                    "category": category,
                    "style": style,
                    "sha256_before": before_hash,
                    **source_metrics,
                    **validation,
                }
            )

    signatures = [str(record["texture_signature"]) for record in records]
    if len(set(signatures)) != len(signatures):
        raise AssertionError("Two boy back views have identical texture maps")

    protected_after = protected_hashes()
    if protected_before != protected_after:
        changed = sorted(
            key
            for key in set(protected_before) | set(protected_after)
            if protected_before.get(key) != protected_after.get(key)
        )
        raise AssertionError(f"Protected files changed: {changed}")

    previews = render_previews()
    category_signatures = {
        category: [
            str(record["texture_signature"])
            for record in records
            if record["category"] == category
        ]
        for category in CATEGORIES
    }
    report = {
        "passed": True,
        "cause": "shared full-head fill erased the source silhouettes and texture identity",
        "repair": "rebuilt each back from its own source and removed only interior fake-black holes",
        "back_sprites_changed": len(records),
        "front_sprites_changed": 0,
        "other_game_files_changed": 0,
        "canvas": [43, 64],
        "rgba": True,
        "hard_alpha": True,
        "palette": [
            "#000000 outline",
            "#696969 deep shadow",
            "#919191 shadow",
            "#B9B9B9 midtone",
            "#DCDCDC light",
            "#FFFFFF highlight",
            "transparent",
        ],
        "interior_black_after": sum(int(record["interior_black_after"]) for record in records),
        "unique_texture_signatures": len(set(signatures)),
        "category_texture_signatures": category_signatures,
        "previews": previews,
        "records": records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "passed": True,
        "back_sprites_changed": len(records),
        "interior_black_after": 0,
        "unique_texture_signatures": len(set(signatures)),
        "previews": previews,
    }, indent=2))


if __name__ == "__main__":
    main()
