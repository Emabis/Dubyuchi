#!/usr/bin/env python3
"""Rebuild all 40 Elf-boy hairstyles against the live Elf toddler head.

The first Elf-boy pass copied Human-boy fronts unchanged and completed the
backs with a broad center mask.  This pass returns to the supplied Elf hair
reference, extracts every numbered front/back texture, and fits it directly
to the real in-game Elf skull and pointed-ear roots.

Only the Elf-boy pack, its manifest, validation report, and proof sheets are
written.  Existing Human Girl, Human Boy, Elf Girl, body, face, scene, and
selector files are protected by hashes.  Hair edges retain their normal
grayscale texture tones; no full-opacity pure-black outline is added.
"""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


PROJECT_ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = PROJECT_ROOT.parents[1]
REFERENCE = WORKSPACE / "upload" / "dc853792-7a4a-4fc9-bc66-87686b4acefa.png"
PACK_ROOT = PROJECT_ROOT / "assets" / "hair" / "elf_boy_40"
SPRITE_ROOT = PACK_ROOT / "sprites_43x64"
PREVIEW_ROOT = PROJECT_ROOT / "previews" / "elf_boy_live_head_refit"
REPORT_PATH = PROJECT_ROOT / "ELF_BOY_LIVE_HEAD_REFIT_VALIDATION.json"

sys.path.insert(0, str(PROJECT_ROOT / "tools"))
import build_elf_boy_hair as preview_builder  # noqa: E402
import build_human_boy_hair as source_tools  # noqa: E402
from render_elf_only_hair_game_preview import HAIR_CENTER  # noqa: E402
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

# The live Elf skull is 31 pixels across at the ear-root band.  These widths
# preserve each source silhouette while giving medium styles at most two
# pixels of natural volume.  They are deliberately not the old Human widths.
FRONT_WIDTHS = (31, 32, 32, 33, 33, 32, 34, 33, 32, 32)
BACK_WIDTHS = (31, 32, 32, 33, 33, 32, 34, 33, 32, 32)
FRONT_MAX_HEIGHTS = (22, 22, 22, 23, 23, 21, 25, 24, 25, 22)
BACK_MAX_HEIGHTS = (27, 27, 27, 27, 27, 25, 28, 28, 28, 27)
OUTER_ALLOWANCES = (1, 1, 1, 1, 1, 1, 2, 2, 1, 1)

TRANSPARENT = np.array((0, 0, 0, 0), dtype=np.uint8)
NEIGHBORS = np.ones((3, 3), dtype=bool)
ALLOWED_TONES = {0, 105, 145, 185, 220, 255}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def scene_to_texture(scene_mask: np.ndarray) -> np.ndarray:
    """Map a live 64x64 scene mask into the centered 43x64 hair texture."""
    texture = np.zeros((CANVAS[1], CANVAS[0]), dtype=bool)
    left = round(HAIR_CENTER[0] - CANVAS[0] / 2)
    top = round(HAIR_CENTER[1] - CANVAS[1] / 2)
    for y in range(CANVAS[1]):
        scene_y = y + top
        if 0 <= scene_y < scene_mask.shape[0]:
            texture[y] = scene_mask[scene_y, left : left + CANVAS[0]]
    return texture


def build_live_elf_masks() -> tuple[np.ndarray, np.ndarray]:
    """Separate the centered Elf skull from its integrated pointed ears.

    At the ear band, the source head layer is one connected 43-pixel span.
    The actual skull continues through the centered 31-pixel channel; pixels
    outside that channel are the pointed ears and must remain visible.
    """
    head = render_head_layer("Elf", (255, 255, 255))
    head_texture = scene_to_texture(
        np.asarray(head.getchannel("A"), dtype=np.uint8) > 0
    )
    _, xx = np.indices(head_texture.shape)
    skull = head_texture & (xx >= 6) & (xx <= 36)
    pointed_ears = head_texture & ~skull
    return skull, pointed_ears


ELF_SKULL, POINTED_EARS = build_live_elf_masks()
YY, XX = np.indices(ELF_SKULL.shape)


def live_envelope(extra_pixels: int) -> np.ndarray:
    envelope = ndimage.binary_dilation(
        ELF_SKULL,
        structure=NEIGHBORS,
        iterations=extra_pixels,
    )
    # Volume is allowed in transparent space around the skull, never over the
    # visible outer ear pixels.
    return envelope & ~POINTED_EARS


def quantized_sprite(
    rgb: np.ndarray,
    mask: np.ndarray,
    target_width: int,
    max_height: int,
) -> Image.Image:
    resized_rgb, resized_mask = source_tools.resize_source(
        rgb,
        mask,
        target_width,
        max_height,
    )
    luminance = (
        resized_rgb[:, :, 0] * 0.2126
        + resized_rgb[:, :, 1] * 0.7152
        + resized_rgb[:, :, 2] * 0.0722
    )
    values = luminance[resized_mask]
    if not values.size:
        raise AssertionError("Hair disappeared during reference conversion")

    cuts = np.quantile(values, (0.16, 0.36, 0.62, 0.82))
    tones = np.full(resized_mask.shape, 185, dtype=np.uint8)
    tones[luminance <= cuts[0]] = 105
    tones[(luminance > cuts[0]) & (luminance <= cuts[1])] = 145
    tones[(luminance > cuts[2]) & (luminance <= cuts[3])] = 220
    tones[luminance > cuts[3]] = 255

    pixels = np.zeros((*resized_mask.shape, 4), dtype=np.uint8)
    for channel in range(3):
        pixels[:, :, channel][resized_mask] = tones[resized_mask]
    pixels[:, :, 3][resized_mask] = 255

    tight = Image.fromarray(pixels, "RGBA")
    output = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    left = round((CANVAS[0] - tight.width) / 2)
    output.alpha_composite(tight, (left, 17))
    return output


def nearest_nonblack(array: np.ndarray, valid: np.ndarray) -> np.ndarray:
    source = valid & np.any(array[:, :, :3] != 0, axis=2)
    if not np.any(source):
        raise AssertionError("No texture pixels available for fit completion")
    _, indices = ndimage.distance_transform_edt(~source, return_indices=True)
    return array[indices[0], indices[1]]


def finalize_shape(
    image: Image.Image,
    envelope: np.ndarray,
    required_coverage: np.ndarray,
    clear_eyes: bool,
) -> tuple[Image.Image, dict[str, int]]:
    array = np.asarray(image.convert("RGBA"), dtype=np.uint8).copy()
    array[~envelope] = TRANSPARENT
    visible_before = array[:, :, 3] > 0
    added = required_coverage & ~visible_before
    nearest = nearest_nonblack(array, visible_before)
    array[added] = nearest[added]
    array[added, 3] = 255

    target = array[:, :, 3] > 0
    interior = target & ndimage.binary_erosion(target, structure=NEIGHBORS)
    black = target & np.all(array[:, :, :3] == 0, axis=2)
    if np.any(black & interior):
        nearest = nearest_nonblack(array, target & ~black)
        array[black & interior] = nearest[black & interior]
        array[black & interior, 3] = 255

    # Preserve the hairstyle's own shaded edge pixels.  The rejected build
    # repainted every exterior boundary pixel pure black, creating the thick
    # black halo visible around the crown, bangs, ears, and back hair when the
    # 43x64 sprites were enlarged.  The source and fitted pixels are already
    # quantized to normal grayscale hair tones, so no artificial outline is
    # needed here.

    eye_overlap_before = int(
        np.count_nonzero((array[:, :, 3] > 0) & EYE_BUFFER)
    )
    if clear_eyes:
        # Do not trace the eye buffer with black: that creates fake glasses.
        array[EYE_BUFFER] = TRANSPARENT

        # Eye clearing can sever one- or two-pixel pieces from the lower
        # hairline.  They read as black marks on the cheek rather than hair.
        # Keep the connected hairstyle and discard only detached fragments.
        cleared = array[:, :, 3] > 0
        labels, component_count = ndimage.label(
            cleared,
            structure=NEIGHBORS,
        )
        if component_count > 1:
            sizes = np.bincount(labels.ravel())
            sizes[0] = 0
            main_component = int(np.argmax(sizes))
            array[(labels != 0) & (labels != main_component)] = TRANSPARENT

    final = array[:, :, 3] > 0
    outside_envelope = int(np.count_nonzero(final & ~envelope))
    ear_overlap = int(np.count_nonzero(final & POINTED_EARS))
    required_missing = int(np.count_nonzero(required_coverage & ~final))
    eye_overlap_after = int(np.count_nonzero(final & EYE_BUFFER))
    final_interior = final & ndimage.binary_erosion(final, structure=NEIGHBORS)
    final_black = final & np.all(array[:, :, :3] == 0, axis=2)
    pure_black_pixels = int(np.count_nonzero(final_black))
    interior_black = int(np.count_nonzero(final_black & final_interior))

    if (
        outside_envelope
        or ear_overlap
        or required_missing
        or pure_black_pixels
    ):
        raise AssertionError(
            "Fit validation failed: "
            f"outside={outside_envelope}, ears={ear_overlap}, "
            f"missing={required_missing}, pure_black={pure_black_pixels}, "
            f"interior_black={interior_black}"
        )
    if clear_eyes and eye_overlap_after:
        raise AssertionError("Front hair still overlaps the live eyes")

    return Image.fromarray(array, "RGBA"), {
        "source_visible_pixels": int(np.count_nonzero(visible_before)),
        "fit_pixels_added": int(np.count_nonzero(added)),
        "outside_live_elf_envelope": outside_envelope,
        "pointed_ear_pixels_covered": ear_overlap,
        "required_coverage_missing": required_missing,
        "eye_overlap_before": eye_overlap_before,
        "eye_overlap_after": eye_overlap_after,
        "pure_black_pixels": pure_black_pixels,
        "interior_black_pixels": interior_black,
        "visible_pixels": int(np.count_nonzero(final)),
    }


def validate_png(path: Path, allow_empty: bool = False) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    if image.size != CANVAS:
        raise AssertionError(f"{path.name}: {image.size}, not {CANVAS}")
    if not set(image.getchannel("A").tobytes()).issubset({0, 255}):
        raise AssertionError(f"{path.name}: partial alpha")
    array = np.asarray(image, dtype=np.uint8)
    visible = array[:, :, 3] > 0
    if not allow_empty and not np.any(visible):
        raise AssertionError(f"{path.name}: empty")
    if np.any(visible):
        rgb = array[visible, :3]
        if np.any(rgb[:, 0] != rgb[:, 1]) or np.any(rgb[:, 1] != rgb[:, 2]):
            raise AssertionError(f"{path.name}: non-grayscale mask")
        tones = {int(value) for value in np.unique(rgb[:, 0])}
        if tones - ALLOWED_TONES:
            raise AssertionError(f"{path.name}: unexpected tones {sorted(tones)}")
    return {
        "bbox": list(image.getchannel("A").getbbox() or (0, 0, 0, 0)),
        "sha256": sha256(path),
    }


def protected_hashes() -> dict[str, str]:
    excluded = {
        "assets/hair/elf_boy_40/manifest.json",
        "ELF_BOY_LIVE_HEAD_REFIT_VALIDATION.json",
    }
    protected: dict[str, str] = {}
    for path in sorted(PROJECT_ROOT.rglob("*")):
        if not path.is_file():
            continue
        relative = str(path.relative_to(PROJECT_ROOT))
        if relative in excluded:
            continue
        if relative.startswith("assets/hair/elf_boy_40/sprites_43x64/"):
            continue
        if relative.startswith("previews/elf_boy_live_head_refit/"):
            continue
        protected[relative] = sha256(path)
    return protected


def target_path(category: str, style: int, view: str) -> Path:
    suffix = "front" if view == "front_layer" else "back"
    return (
        SPRITE_ROOT
        / category
        / view
        / f"elf_boy_{category}_style_{style:02d}_{suffix}.png"
    )


def texture_signature(path: Path) -> str:
    array = np.asarray(Image.open(path).convert("RGBA"), dtype=np.uint8)
    visible = array[:, :, 3] > 0
    interior = visible & ndimage.binary_erosion(visible, structure=NEIGHBORS)
    values = array[:, :, 0].copy()
    values[~interior] = 0
    return hashlib.sha256(values.tobytes()).hexdigest()


def main() -> None:
    if not REFERENCE.is_file():
        raise FileNotFoundError(REFERENCE)
    reference = Image.open(REFERENCE).convert("RGBA")
    if reference.size != (1254, 1254):
        raise AssertionError(f"Unexpected Elf reference size {reference.size}")
    sheet_rgb = source_tools.composite_on_white(reference)

    protected_before = protected_hashes()
    blank = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    records: list[dict[str, object]] = []
    layer_records: list[dict[str, object]] = []

    for category in CATEGORIES:
        for style_index, name in enumerate(STYLE_NAMES):
            style = style_index + 1
            allowance = OUTER_ALLOWANCES[style_index]
            envelope = live_envelope(allowance)
            front_rgb, front_mask = source_tools.crop_source(
                sheet_rgb, category, style_index, 0
            )
            back_rgb, back_mask = source_tools.crop_source(
                sheet_rgb, category, style_index, 1
            )

            front_source = quantized_sprite(
                front_rgb,
                front_mask,
                FRONT_WIDTHS[style_index],
                FRONT_MAX_HEIGHTS[style_index],
            )
            back_source = quantized_sprite(
                back_rgb,
                back_mask,
                BACK_WIDTHS[style_index],
                BACK_MAX_HEIGHTS[style_index],
            )

            # Every front must cover the upper skull before its own hairline
            # opens.  This catches the Human-sized side gaps visible in the
            # rejected proof sheets without filling the face or changing bangs.
            front_required = ELF_SKULL & (YY <= 27)
            front, front_metrics = finalize_shape(
                front_source,
                envelope,
                front_required,
                clear_eyes=True,
            )
            # In rear view there is no face cutout.  The complete live skull is
            # covered, while the source silhouette may keep natural volume.
            back, back_metrics = finalize_shape(
                back_source,
                envelope,
                ELF_SKULL,
                clear_eyes=False,
            )

            front_path = target_path(category, style, "front_layer")
            rear_path = target_path(category, style, "rear_layer")
            back_path = target_path(category, style, "back_view")
            front_path.parent.mkdir(parents=True, exist_ok=True)
            rear_path.parent.mkdir(parents=True, exist_ok=True)
            back_path.parent.mkdir(parents=True, exist_ok=True)
            front.save(front_path, optimize=True)
            blank.save(rear_path, optimize=True)
            back.save(back_path, optimize=True)

            front_validation = validate_png(front_path)
            rear_validation = validate_png(rear_path, allow_empty=True)
            back_validation = validate_png(back_path)
            layer_records.extend(
                (
                    {
                        "category": category,
                        "style": style,
                        "layer": "front_layer",
                        "path": str(front_path.relative_to(PROJECT_ROOT)),
                        **front_validation,
                        **front_metrics,
                    },
                    {
                        "category": category,
                        "style": style,
                        "layer": "rear_layer",
                        "path": str(rear_path.relative_to(PROJECT_ROOT)),
                        **rear_validation,
                    },
                    {
                        "category": category,
                        "style": style,
                        "layer": "back_view",
                        "path": str(back_path.relative_to(PROJECT_ROOT)),
                        **back_validation,
                        **back_metrics,
                        "texture_signature": texture_signature(back_path),
                    },
                )
            )
            records.append(
                {
                    "category": category,
                    "style": style,
                    "name": name,
                    "front_layer": str(front_path.relative_to(PROJECT_ROOT)),
                    "rear_layer": str(rear_path.relative_to(PROJECT_ROOT)),
                    "back_view": str(back_path.relative_to(PROJECT_ROOT)),
                }
            )

    back_records = [r for r in layer_records if r["layer"] == "back_view"]
    signatures = {str(r["texture_signature"]) for r in back_records}
    if len(signatures) != 40:
        raise AssertionError("The 40 rear views do not retain 40 texture maps")

    manifest = {
        "pack": "elf_boy_40",
        "source_reference": str(REFERENCE.relative_to(WORKSPACE)),
        "source_reference_sha256": sha256(REFERENCE),
        "fit_source": "live Elf toddler head and pointed-ear contour",
        "canvas": [43, 64],
        "categories": list(CATEGORIES),
        "category_counts": [10, 10, 10, 10],
        "style_count": 40,
        "layer_count": 120,
        "records": records,
    }
    (PACK_ROOT / "manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n",
        encoding="utf-8",
    )

    preview_builder.PREVIEW_ROOT = PREVIEW_ROOT
    previews = [
        str(
            preview_builder.build_category_preview(
                category,
                [record for record in records if record["category"] == category],
            ).relative_to(PROJECT_ROOT)
        )
        for category in CATEGORIES
    ]
    previews.append(
        str(
            preview_builder.build_cross_texture_preview(records).relative_to(
                PROJECT_ROOT
            )
        )
    )

    protected_after = protected_hashes()
    if protected_before != protected_after:
        changed = sorted(
            key
            for key in set(protected_before) | set(protected_after)
            if protected_before.get(key) != protected_after.get(key)
        )
        raise AssertionError(f"Protected project files changed: {changed}")

    report = {
        "passed": True,
        "cause": "the refit repainted every exterior hair-edge pixel pure black at full opacity",
        "repair": "removed the artificial full-opacity black boundary while preserving the fitted silhouettes and each hairstyle's normal grayscale edge shading",
        "source_checkpoint": "DubyuchiIntro_TODDLER_ELF_BOY_40_HAIR_IN_GAME.zip",
        "reference": str(REFERENCE.relative_to(WORKSPACE)),
        "reference_sha256": sha256(REFERENCE),
        "styles": 40,
        "layers": 120,
        "fronts_refitted": 40,
        "backs_refitted": 40,
        "rear_layers_reset_empty": 40,
        "canvas": [43, 64],
        "hard_alpha": True,
        "pointed_ear_pixels_covered": sum(
            int(r.get("pointed_ear_pixels_covered", 0)) for r in layer_records
        ),
        "outside_live_elf_envelope": sum(
            int(r.get("outside_live_elf_envelope", 0)) for r in layer_records
        ),
        "front_eye_overlaps_after": sum(
            int(r.get("eye_overlap_after", 0))
            for r in layer_records
            if r["layer"] == "front_layer"
        ),
        "required_fit_pixels_missing": sum(
            int(r.get("required_coverage_missing", 0)) for r in layer_records
        ),
        "pure_black_hair_pixels": sum(
            int(r.get("pure_black_pixels", 0)) for r in layer_records
        ),
        "interior_black_pixels": sum(
            int(r.get("interior_black_pixels", 0)) for r in layer_records
        ),
        "unique_back_texture_signatures": len(signatures),
        "protected_existing_files_changed": 0,
        "previews": previews,
        "layer_records": layer_records,
    }
    REPORT_PATH.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        json.dumps(
            {
                "passed": True,
                "fronts_refitted": 40,
                "backs_refitted": 40,
                "pointed_ear_pixels_covered": 0,
                "outside_live_elf_envelope": 0,
                "front_eye_overlaps_after": 0,
                "required_fit_pixels_missing": 0,
                "pure_black_hair_pixels": 0,
                "unique_back_textures": len(signatures),
                "previews": previews,
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
