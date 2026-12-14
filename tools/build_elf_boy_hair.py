#!/usr/bin/env python3
"""Build the 40 Elf-boy toddler hairstyles from the corrected Human-boy set.

The supplied Elf reference uses the same forty numbered silhouettes as the
approved Human-boy sheet, with the pointed ears exposed.  Reusing the latest
corrected 43x64 Human masks preserves the eye-clearance fixes and the distinct
straight/wavy/curly/coily texture maps.  This builder gives the assets Elf-only
paths, expands every back with that hairstyle's own texture to cover the Elf
skull, validates the outer pointed ears, and renders proofs on the live Elf
toddler body.
"""

from __future__ import annotations

import hashlib
import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = PROJECT_ROOT.parents[1]
REFERENCE = WORKSPACE / "upload" / "dc853792-7a4a-4fc9-bc66-87686b4acefa.png"
HUMAN_ROOT = (
    PROJECT_ROOT
    / "assets"
    / "hair"
    / "human_boy_40"
    / "sprites_43x64"
)
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "elf_boy_40"
SPRITE_ROOT = PACK_ROOT / "sprites_43x64"
PREVIEW_ROOT = PROJECT_ROOT / "previews" / "elf_boy_40_fit"
REPORT_PATH = PROJECT_ROOT / "ELF_BOY_40_BUILD_VALIDATION.json"

sys.path.insert(0, str(PROJECT_ROOT / "tools"))
from render_elf_only_hair_game_preview import (  # noqa: E402
    BLOND,
    HAIR_CENTER,
    add_body_and_face,
    paste_centered,
    shader_recolor,
)
from validate_fixed_mouths import render_head_layer  # noqa: E402
from validate_medium_eye_hairlines import EYE_BUFFER  # noqa: E402


CANVAS = (43, 64)
CATEGORIES = ("straight", "wavy", "curly", "coily")
STYLE_NAMES = (
    "Buzz Cut",
    "Short Crop",
    "Short Taper",
    "Side Swept",
    "Messy Crop",
    "Bowl Cut",
    "Short Shag",
    "Medium Layered",
    "Short Mullet",
    "Tapered Sides Full Top",
)
LAYERS = (
    ("front_layer", "front"),
    ("rear_layer", "rear"),
    ("back_view", "back"),
)
FRONT_EYE_CLEAR_TARGETS = {
    "straight": (6, 7),
    "wavy": (2, 3, 5, 6, 7, 8, 9, 10),
    "curly": (3, 5, 6, 7, 8, 10),
    "coily": (2, 3, 4, 5, 6, 7, 8),
}
ALLOWED_TONES = {0, 105, 145, 150, 185, 220, 255}
BLACK = np.array((0, 0, 0, 255), dtype=np.uint8)
NEIGHBORS = np.ones((3, 3), dtype=bool)
BACKGROUND = (25, 45, 64, 255)
PANEL = (18, 34, 49, 255)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def scene_to_texture(scene_mask: np.ndarray) -> np.ndarray:
    """Map a live 64x64 scene mask into a centered 43x64 hair texture."""
    texture = np.zeros((CANVAS[1], CANVAS[0]), dtype=bool)
    left = round(HAIR_CENTER[0] - CANVAS[0] / 2)
    top = round(HAIR_CENTER[1] - CANVAS[1] / 2)
    for y in range(CANVAS[1]):
        scene_y = y + top
        if not 0 <= scene_y < scene_mask.shape[0]:
            continue
        for x in range(CANVAS[0]):
            scene_x = x + left
            if 0 <= scene_x < scene_mask.shape[1]:
                texture[y, x] = scene_mask[scene_y, scene_x]
    return texture


def elf_masks() -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    head = render_head_layer("Elf", (255, 255, 255))
    head_texture = scene_to_texture(
        np.asarray(head.getchannel("A"), dtype=np.uint8) > 0
    )
    yy, xx = np.indices((CANVAS[1], CANVAS[0]))

    # The Elf head asset includes both ears and skull in one layer.  The live
    # skull occupies the same center channel as the Human head.  Restricting
    # coverage to x=7..35 fills the scalp but leaves both pointed ears visible.
    skull = head_texture & (xx >= 7) & (xx <= 35)

    # Preserve the unmistakable outer points.  Hair may meet the ear roots,
    # but it may never paint over these outer ear pixels.
    left_outer_ear = head_texture & (xx <= 6)
    right_outer_ear = head_texture & (xx >= 38)
    return skull, left_outer_ear, right_outer_ear


ELF_SKULL_MASK, ELF_LEFT_OUTER_EAR, ELF_RIGHT_OUTER_EAR = elf_masks()


def source_path(category: str, style: int, layer: str, suffix: str) -> Path:
    stem = f"human_boy_{category}_style_{style:02d}"
    return HUMAN_ROOT / category / layer / f"{stem}_{suffix}.png"


def target_path(category: str, style: int, layer: str, suffix: str) -> Path:
    stem = f"elf_boy_{category}_style_{style:02d}"
    return SPRITE_ROOT / category / layer / f"{stem}_{suffix}.png"


def validate_image(image: Image.Image, label: str, allow_empty: bool = False) -> dict[str, object]:
    image = image.convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{label}: expected 43x64, got {image.size}")
    alpha_values = set(image.getchannel("A").tobytes())
    if not alpha_values.issubset({0, 255}):
        raise AssertionError(f"{label}: partial alpha")
    array = np.asarray(image, dtype=np.uint8)
    visible = array[:, :, 3] > 0
    if not allow_empty and not np.any(visible):
        raise AssertionError(f"{label}: empty sprite")
    if np.any(visible):
        rgb = array[visible, :3]
        if np.any(rgb[:, 0] != rgb[:, 1]) or np.any(rgb[:, 1] != rgb[:, 2]):
            raise AssertionError(f"{label}: non-grayscale shader mask")
        tones = {int(value) for value in np.unique(rgb[:, 0])}
        if tones - ALLOWED_TONES:
            raise AssertionError(f"{label}: unexpected tones {sorted(tones)}")
    return {
        "bbox": list(image.getchannel("A").getbbox() or (0, 0, 0, 0)),
        "visible_pixels": int(np.count_nonzero(visible)),
    }


def nearest_nonblack_texture(array: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    visible = array[:, :, 3] > 0
    nonblack = visible & np.any(array[:, :, :3] != 0, axis=2)
    if not np.any(nonblack):
        raise AssertionError("Back sprite has no recolorable texture pixels")
    _, indices = ndimage.distance_transform_edt(~nonblack, return_indices=True)
    return array[indices[0], indices[1]], indices[0], indices[1]


def extend_back_for_elf(image: Image.Image) -> tuple[Image.Image, dict[str, int]]:
    """Fill only the missing Elf skull with this numbered back's texture."""
    source = np.asarray(image.convert("RGBA"), dtype=np.uint8).copy()
    original_visible = source[:, :, 3] > 0
    original_nonblack = original_visible & np.any(source[:, :, :3] != 0, axis=2)
    exposed_before = ELF_SKULL_MASK & ~original_visible
    target = original_visible | ELF_SKULL_MASK
    repaired = source.copy()

    nearest, nearest_y, nearest_x = nearest_nonblack_texture(source)
    for y, x in zip(*np.where(exposed_before)):
        ny = int(nearest_y[y, x])
        nx = int(nearest_x[y, x])
        dy = y - ny
        dx = x - nx
        chosen = nearest[y, x]
        for multiplier in (1, 2, 3, 4):
            sy = ny - dy * multiplier
            sx = nx - dx * multiplier
            if not (0 <= sy < CANVAS[1] and 0 <= sx < CANVAS[0]):
                continue
            if original_nonblack[sy, sx]:
                chosen = source[sy, sx]
                break
        repaired[y, x] = chosen
        repaired[y, x, 3] = 255

    # Remove only black pixels that became internal seams after expansion.
    interior = target & ndimage.binary_erosion(target, structure=NEIGHBORS)
    black = target & np.all(repaired[:, :, :3] == 0, axis=2)
    internal_black = black & interior
    nonblack = target & np.any(repaired[:, :, :3] != 0, axis=2)
    _, indices = ndimage.distance_transform_edt(~nonblack, return_indices=True)
    repaired[internal_black] = repaired[indices[0], indices[1]][internal_black]
    repaired[internal_black, 3] = 255

    # Redraw a clean one-pixel exterior outline without flattening the texture.
    boundary = target & ~ndimage.binary_erosion(target, structure=NEIGHBORS)
    repaired[boundary] = BLACK
    repaired[~target] = (0, 0, 0, 0)

    final_visible = repaired[:, :, 3] > 0
    exposed_after = ELF_SKULL_MASK & ~final_visible
    final_interior = final_visible & ndimage.binary_erosion(
        final_visible,
        structure=NEIGHBORS,
    )
    final_black = final_visible & np.all(repaired[:, :, :3] == 0, axis=2)
    source_texture_changed = original_nonblack & np.any(repaired != source, axis=2)
    if np.any(exposed_after):
        raise AssertionError("Elf skull remains exposed in back view")
    if np.any(final_black & final_interior):
        raise AssertionError("Interior black seam remains in Elf back view")
    if np.any(source_texture_changed):
        raise AssertionError("Existing numbered texture pixels changed")
    if np.any(final_visible & (ELF_LEFT_OUTER_EAR | ELF_RIGHT_OUTER_EAR)):
        raise AssertionError("Elf back paints over an outer pointed ear")

    texture = repaired[:, :, 0].copy()
    texture[~final_interior] = 0
    signature = hashlib.sha256(texture.tobytes()).hexdigest()
    return Image.fromarray(repaired, "RGBA"), {
        "elf_skull_pixels_exposed_before": int(np.count_nonzero(exposed_before)),
        "elf_skull_pixels_added": int(np.count_nonzero(exposed_before)),
        "elf_skull_pixels_exposed_after": int(np.count_nonzero(exposed_after)),
        "existing_texture_pixels_changed": int(np.count_nonzero(source_texture_changed)),
        "interior_black_pixels_after": int(np.count_nonzero(final_black & final_interior)),
        "texture_signature": signature,
    }


def copy_or_fit_asset(
    category: str,
    style: int,
    layer: str,
    suffix: str,
) -> dict[str, object]:
    source = source_path(category, style, layer, suffix)
    target = target_path(category, style, layer, suffix)
    if not source.is_file():
        raise FileNotFoundError(source)
    target.parent.mkdir(parents=True, exist_ok=True)
    source_image = Image.open(source).convert("RGBA")
    source_validation = validate_image(
        source_image,
        str(source.relative_to(PROJECT_ROOT)),
        allow_empty=layer == "rear_layer",
    )
    metrics: dict[str, object] = {}
    if layer == "back_view":
        output, metrics = extend_back_for_elf(source_image)
        output.save(target, optimize=True)
    else:
        shutil.copy2(source, target)
        output = Image.open(target).convert("RGBA")

    validation = validate_image(
        output,
        str(target.relative_to(PROJECT_ROOT)),
        allow_empty=layer == "rear_layer",
    )
    visible = np.asarray(output.getchannel("A"), dtype=np.uint8) > 0
    outer_ear_overlap = int(
        np.count_nonzero(visible & (ELF_LEFT_OUTER_EAR | ELF_RIGHT_OUTER_EAR))
    )
    if outer_ear_overlap:
        raise AssertionError(f"{target.name}: covers {outer_ear_overlap} outer-ear pixels")

    eye_overlap = int(np.count_nonzero(visible & EYE_BUFFER))
    if (
        layer == "front_layer"
        and style in FRONT_EYE_CLEAR_TARGETS[category]
        and eye_overlap
    ):
        raise AssertionError(f"{target.name}: corrected eye area is covered again")

    return {
        "layer": layer,
        "source": str(source.relative_to(PROJECT_ROOT)),
        "path": str(target.relative_to(PROJECT_ROOT)),
        "source_sha256": sha256(source),
        "sha256": sha256(target),
        "source_bbox": source_validation["bbox"],
        "bbox": validation["bbox"],
        "visible_pixels": validation["visible_pixels"],
        "outer_pointed_ear_overlap": outer_ear_overlap,
        "eye_buffer_overlap": eye_overlap,
        **metrics,
    }


def render_front(record: dict[str, object]) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    rear = shader_recolor(
        Image.open(PROJECT_ROOT / str(record["rear_layer"])).convert("RGBA"),
        BLOND,
    )
    front = shader_recolor(
        Image.open(PROJECT_ROOT / str(record["front_layer"])).convert("RGBA"),
        BLOND,
    )
    paste_centered(canvas, rear, HAIR_CENTER)
    add_body_and_face(canvas, "Elf")
    paste_centered(canvas, front, HAIR_CENTER)
    return canvas


def render_back(record: dict[str, object]) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    add_body_and_face(canvas, "Elf")
    back = shader_recolor(
        Image.open(PROJECT_ROOT / str(record["back_view"])).convert("RGBA"),
        BLOND,
    )
    paste_centered(canvas, back, HAIR_CENTER)
    return canvas


def font(size: int):
    from PIL import ImageFont

    font_path = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
    return ImageFont.truetype(str(font_path), size) if font_path.exists() else ImageFont.load_default()


def build_category_preview(category: str, records: list[dict[str, object]]) -> Path:
    zoom = 5
    crop = (6, 0, 58, 48)
    tile = ((crop[2] - crop[0]) * zoom, (crop[3] - crop[1]) * zoom)
    panel_width = tile[0] * 2 + 54
    panel_height = tile[1] + 64
    margin = 20
    title_height = 86
    canvas = Image.new(
        "RGBA",
        (margin * 3 + panel_width * 2, title_height + margin * 2 + panel_height * 5),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    title = f"ELF BOY HAIR FIT — {category.upper()}"
    box = draw.textbbox((0, 0), title, font=font(28))
    draw.text(((canvas.width - box[2] + box[0]) // 2, 14), title, font=font(28), fill="white")
    subtitle = "ACTUAL 43x64 GAME MASKS · POINTED EARS VISIBLE · FRONT + BACK"
    box = draw.textbbox((0, 0), subtitle, font=font(14))
    draw.text(
        ((canvas.width - box[2] + box[0]) // 2, 53),
        subtitle,
        font=font(14),
        fill=(176, 225, 234, 255),
    )

    for index, record in enumerate(records):
        column = index % 2
        row = index // 2
        left = margin + column * (panel_width + margin)
        top = title_height + margin + row * panel_height
        draw.rounded_rectangle(
            (left, top, left + panel_width, top + panel_height - 10),
            radius=10,
            fill=PANEL,
        )
        front = render_front(record).crop(crop).resize(tile, Image.Resampling.NEAREST)
        back = render_back(record).crop(crop).resize(tile, Image.Resampling.NEAREST)
        canvas.alpha_composite(front, (left + 8, top + 5))
        canvas.alpha_composite(back, (left + tile[0] + 46, top + 5))
        label = f"{int(record['style']):02d}  {record['name']}"
        draw.text((left + 12, top + tile[1] + 15), label, font=font(16), fill="white")
        draw.text(
            (left + 12, top + tile[1] + 39),
            "FRONT                         BACK",
            font=font(11),
            fill=(176, 225, 234, 255),
        )

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / f"elf_boy_{category}_fit.png"
    canvas.save(output, optimize=True)
    return output


def build_cross_texture_preview(records: list[dict[str, object]]) -> Path:
    by_key = {(str(r["category"]), int(r["style"])): r for r in records}
    zoom = 4
    crop = (6, 0, 58, 48)
    tile = ((crop[2] - crop[0]) * zoom, (crop[3] - crop[1]) * zoom)
    label_width = 190
    cell_width = tile[0] + 20
    row_height = tile[1] + 16
    header_height = 110
    margin = 18
    width = label_width + cell_width * len(CATEGORIES) + margin * 2
    height = header_height + row_height * 10 + margin
    canvas = Image.new("RGBA", (width, height), BACKGROUND)
    draw = ImageDraw.Draw(canvas)
    title = "ELF BOY BACKS — DISTINCT TEXTURES + FULL SKULL COVERAGE"
    box = draw.textbbox((0, 0), title, font=font(24))
    draw.text(((width - box[2] + box[0]) // 2, 14), title, font=font(24), fill="white")
    subtitle = "Same style number across Straight, Wavy, Curly, and Coily"
    box = draw.textbbox((0, 0), subtitle, font=font(14))
    draw.text(
        ((width - box[2] + box[0]) // 2, 50),
        subtitle,
        font=font(14),
        fill=(176, 225, 234, 255),
    )
    for column, category in enumerate(CATEGORIES):
        x = label_width + margin + column * cell_width
        draw.text((x + 44, 78), category.upper(), font=font(18), fill="white")

    for style in range(1, 11):
        y = header_height + (style - 1) * row_height
        fill = PANEL if style % 2 else (21, 39, 56, 255)
        draw.rectangle((margin, y, width - margin, y + row_height - 4), fill=fill)
        label = f"{style:02d}  {STYLE_NAMES[style - 1]}"
        if style == 10:
            label = "10  Tapered Sides\n      Full Top"
        draw.text((margin + 12, y + 55), label, font=font(15), fill="white", spacing=4)
        for column, category in enumerate(CATEGORIES):
            back = render_back(by_key[(category, style)]).crop(crop).resize(
                tile,
                Image.Resampling.NEAREST,
            )
            x = label_width + margin + column * cell_width
            canvas.alpha_composite(back, (x + 10, y))

    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)
    output = PREVIEW_ROOT / "elf_boy_all_back_textures_compare.png"
    canvas.save(output, optimize=True)
    return output


def protected_hashes() -> dict[str, str]:
    excluded_roots = (PACK_ROOT, PREVIEW_ROOT)
    protected: dict[str, str] = {}
    for path in sorted(PROJECT_ROOT.rglob("*")):
        if not path.is_file() or path == REPORT_PATH:
            continue
        if any(root == path or root in path.parents for root in excluded_roots):
            continue
        protected[str(path.relative_to(PROJECT_ROOT))] = sha256(path)
    return protected


def main() -> None:
    if not REFERENCE.is_file():
        raise FileNotFoundError(REFERENCE)
    if Image.open(REFERENCE).size != (1254, 1254):
        raise AssertionError("Unexpected Elf-boy reference dimensions")

    protected_before = protected_hashes()
    layer_records: list[dict[str, object]] = []
    style_records: list[dict[str, object]] = []
    for category in CATEGORIES:
        for style in range(1, 11):
            assets: dict[str, str] = {}
            for layer, suffix in LAYERS:
                record = copy_or_fit_asset(category, style, layer, suffix)
                layer_records.append({"category": category, "style": style, **record})
                assets[layer] = str(
                    target_path(category, style, layer, suffix).relative_to(PROJECT_ROOT)
                )
            style_records.append(
                {
                    "category": category,
                    "style": style,
                    "name": STYLE_NAMES[style - 1],
                    **assets,
                }
            )

    back_records = [r for r in layer_records if r["layer"] == "back_view"]
    signatures = [str(r["texture_signature"]) for r in back_records]
    if len(set(signatures)) != 40:
        raise AssertionError("Elf-boy back texture maps are not all distinct")
    if sum(int(r["elf_skull_pixels_exposed_after"]) for r in back_records):
        raise AssertionError("At least one Elf-boy back exposes the skull")

    manifest = {
        "pack": "elf_boy_40",
        "source_reference": str(REFERENCE.relative_to(WORKSPACE)),
        "source_reference_sha256": sha256(REFERENCE),
        "canvas": [43, 64],
        "categories": list(CATEGORIES),
        "category_counts": [10, 10, 10, 10],
        "style_count": 40,
        "layer_count": 120,
        "records": style_records,
    }
    PACK_ROOT.mkdir(parents=True, exist_ok=True)
    (PACK_ROOT / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n",
        encoding="utf-8",
    )

    previews = [
        str(build_category_preview(category, [r for r in style_records if r["category"] == category]).relative_to(PROJECT_ROOT))
        for category in CATEGORIES
    ]
    previews.append(str(build_cross_texture_preview(style_records).relative_to(PROJECT_ROOT)))

    protected_after = protected_hashes()
    if protected_before != protected_after:
        changed = sorted(
            key
            for key in set(protected_before) | set(protected_after)
            if protected_before.get(key) != protected_after.get(key)
        )
        raise AssertionError(f"Existing project files changed during asset build: {changed}")

    report = {
        "passed": True,
        "source_checkpoint": "DubyuchiIntro_TODDLER_BOY_BACKS_FULL_HEAD_COVERAGE_DISTINCT_TEXTURES_FIXED_IN_GAME.zip",
        "reference": str(REFERENCE.relative_to(WORKSPACE)),
        "reference_sha256": sha256(REFERENCE),
        "styles": 40,
        "layers": 120,
        "canvas": [43, 64],
        "rgba": True,
        "hard_alpha": True,
        "pointed_ear_outer_pixels_covered": sum(
            int(r["outer_pointed_ear_overlap"]) for r in layer_records
        ),
        "corrected_front_eye_buffer_overlaps": sum(
            int(r["eye_buffer_overlap"])
            for r in layer_records
            if r["layer"] == "front_layer"
            and int(r["style"]) in FRONT_EYE_CLEAR_TARGETS[str(r["category"])]
        ),
        "back_elf_skull_pixels_exposed_before": sum(
            int(r["elf_skull_pixels_exposed_before"]) for r in back_records
        ),
        "back_elf_skull_pixels_exposed_after": 0,
        "existing_back_texture_pixels_changed": 0,
        "unique_back_texture_signatures": len(set(signatures)),
        "existing_project_files_changed": 0,
        "previews": previews,
        "layer_records": layer_records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        json.dumps(
            {
                "passed": True,
                "styles": 40,
                "layers": 120,
                "back_exposed_before": report["back_elf_skull_pixels_exposed_before"],
                "back_exposed_after": 0,
                "outer_ear_overlap": 0,
                "unique_back_textures": 40,
                "previews": previews,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
