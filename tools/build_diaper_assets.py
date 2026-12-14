#!/usr/bin/env python3
"""Build the approved toddler diaper as independent clothing overlays.

The body art is read-only.  This script writes transparent diaper layers for
all eight toddler body poses plus a proof sheet.  The garment stays low on the
hips and uses short curved leg openings instead of the rejected tall triangle.
"""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont


PROJECT = Path(__file__).resolve().parents[1]
BODY_ROOT = PROJECT / "assets" / "animations" / "toddler_walk_fall"
ASSET_ROOT = PROJECT / "assets" / "clothing" / "diaper"
FRONT_ROOT = ASSET_ROOT / "front"
BACK_ROOT = ASSET_ROOT / "back"
PREVIEW_ROOT = PROJECT / "previews" / "toddler_diaper"

POSE_NAMES = [
    "00_walk_left",
    "01_walk_center",
    "02_walk_right",
    "03_overstep",
    "04_stumble",
    "05_kneel",
    "06_catch",
    "07_fallen",
]

TRANSPARENT = (0, 0, 0, 0)
SKIN = (0xA9, 0x68, 0x42)
WHITE = (250, 250, 250, 255)
HIGHLIGHT = (255, 255, 255, 255)
SHADOW = (222, 224, 228, 255)
SEAM = (180, 184, 190, 255)

# Each polygon follows the actual pelvis in its matching body pose.  The first
# waist path is intentionally low.  The remaining points make a short crotch
# with skin visible around both upper legs.
FRONT_POLYGONS: dict[str, list[tuple[int, int]]] = {
    "00_walk_left": [
        (22, 40), (28, 40), (30, 41), (39, 41), (41, 40), (46, 40),
        (46, 42), (45, 43), (44, 44), (42, 45), (40, 46), (38, 48),
        (32, 48), (30, 47), (28, 46), (26, 45), (24, 44), (22, 43),
    ],
    "01_walk_center": [
        (20, 40), (26, 40), (28, 41), (37, 41), (39, 40), (45, 40),
        (45, 42), (44, 43), (43, 44), (41, 44), (40, 45), (38, 46),
        (37, 47), (36, 48), (30, 48), (29, 47), (28, 47), (27, 46),
        (25, 45), (24, 44), (22, 44), (21, 43), (20, 42),
    ],
    "02_walk_right": [
        (20, 40), (26, 40), (28, 41), (37, 41), (39, 40), (45, 40),
        (45, 42), (44, 43), (43, 44), (41, 45), (39, 46), (37, 48),
        (31, 48), (29, 47), (27, 46), (25, 45), (23, 44), (21, 43),
        (20, 42),
    ],
    "03_overstep": [
        (18, 42), (23, 42), (25, 43), (34, 44), (36, 43), (42, 43),
        (42, 45), (41, 46), (39, 47), (37, 48), (35, 49), (30, 49),
        (28, 48), (26, 47), (24, 46), (21, 45), (19, 44), (18, 43),
    ],
    "04_stumble": [
        (17, 44), (22, 44), (24, 45), (32, 46), (34, 45), (41, 46),
        (41, 48), (40, 49), (38, 50), (36, 51), (34, 52), (29, 52),
        (27, 51), (25, 50), (22, 49), (20, 48), (18, 47), (17, 45),
    ],
    "05_kneel": [
        (17, 49), (22, 49), (24, 50), (31, 51), (33, 50), (38, 50),
        (38, 52), (37, 53), (35, 54), (33, 55), (31, 56), (25, 56),
        (23, 55), (21, 54), (19, 53), (17, 52),
    ],
    "06_catch": [
        (11, 49), (16, 49), (18, 50), (24, 52), (27, 51), (34, 51),
        (34, 53), (32, 54), (30, 55), (28, 56), (26, 57), (21, 56),
        (19, 55), (17, 54), (14, 53), (12, 52), (11, 51),
    ],
    "07_fallen": [
        (16, 51), (22, 51), (24, 52), (32, 54), (35, 52), (41, 52),
        (42, 54), (41, 55), (40, 56), (38, 57), (36, 58), (33, 59),
        (27, 59), (25, 58), (23, 57), (21, 56), (19, 55), (17, 54),
        (16, 52),
    ],
}

FRONT_WAISTS: dict[str, list[tuple[int, int]]] = {
    "00_walk_left": [(22, 40), (28, 40), (30, 41), (39, 41), (41, 40), (46, 40)],
    "01_walk_center": [(20, 40), (26, 40), (28, 41), (37, 41), (39, 40), (45, 40)],
    "02_walk_right": [(20, 40), (26, 40), (28, 41), (37, 41), (39, 40), (45, 40)],
    "03_overstep": [(18, 42), (23, 42), (25, 43), (34, 44), (36, 43), (42, 43)],
    "04_stumble": [(17, 44), (22, 44), (24, 45), (32, 46), (34, 45), (41, 46)],
    "05_kneel": [(17, 49), (22, 49), (24, 50), (31, 51), (33, 50), (38, 50)],
    "06_catch": [(11, 49), (16, 49), (18, 50), (24, 52), (27, 51), (34, 51)],
    "07_fallen": [(16, 51), (22, 51), (24, 52), (32, 54), (35, 52), (41, 52)],
}

# Back waistbands are one pixel higher and do not dip at the standing center.
# The seat below the waist remains the same size so the two views still read as
# one garment rather than unrelated front/back sprites.
BACK_POLYGONS: dict[str, list[tuple[int, int]]] = {
    "00_walk_left": [(22, 39), (46, 39)] + FRONT_POLYGONS["00_walk_left"][6:],
    "01_walk_center": [
        (20, 39), (45, 39), (45, 42), (44, 43), (43, 44), (42, 45),
        (40, 46), (39, 47), (37, 49), (30, 49), (28, 48), (27, 47),
        (25, 46), (24, 45), (22, 44), (21, 43), (20, 42),
    ],
    "02_walk_right": [(20, 39), (45, 39)] + FRONT_POLYGONS["02_walk_right"][6:],
    "03_overstep": [(18, 41), (23, 41), (35, 43), (42, 42)] + FRONT_POLYGONS["03_overstep"][6:],
    "04_stumble": [(17, 43), (22, 43), (33, 44), (41, 45)] + FRONT_POLYGONS["04_stumble"][6:],
    "05_kneel": [(17, 48), (22, 48), (32, 50), (38, 49)] + FRONT_POLYGONS["05_kneel"][6:],
    "06_catch": [(11, 48), (16, 48), (27, 50), (34, 50)] + FRONT_POLYGONS["06_catch"][6:],
    "07_fallen": [(16, 50), (22, 50), (33, 53), (41, 51)] + FRONT_POLYGONS["07_fallen"][6:],
}

BACK_WAISTS: dict[str, list[tuple[int, int]]] = {
    "00_walk_left": [(22, 39), (46, 39)],
    "01_walk_center": [(20, 39), (45, 39)],
    "02_walk_right": [(20, 39), (45, 39)],
    "03_overstep": [(18, 41), (23, 41), (35, 43), (42, 42)],
    "04_stumble": [(17, 43), (22, 43), (33, 44), (41, 45)],
    "05_kneel": [(17, 48), (22, 48), (32, 50), (38, 49)],
    "06_catch": [(11, 48), (16, 48), (27, 50), (34, 50)],
    "07_fallen": [(16, 50), (22, 50), (33, 53), (41, 51)],
}


def rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    digest.update(path.read_bytes())
    return digest.hexdigest()


def boundary(mask: Image.Image) -> set[tuple[int, int]]:
    px = mask.load()
    result: set[tuple[int, int]] = set()
    for y in range(mask.height):
        for x in range(mask.width):
            if px[x, y] == 0:
                continue
            if any(
                nx < 0
                or ny < 0
                or nx >= mask.width
                or ny >= mask.height
                or px[nx, ny] == 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
            ):
                result.add((x, y))
    return result


def make_overlay(pose: str, view: str) -> Image.Image:
    body = rgba(BODY_ROOT / f"{pose}.png")
    allowance = body.getchannel("A").filter(ImageFilter.MaxFilter(3))
    points = FRONT_POLYGONS[pose] if view == "front" else BACK_POLYGONS[pose]
    waist = FRONT_WAISTS[pose] if view == "front" else BACK_WAISTS[pose]

    polygon = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(polygon).polygon(points, fill=255)
    fitted = ImageChops.multiply(polygon, allowance)

    overlay = Image.new("RGBA", (64, 64), TRANSPARENT)
    px = overlay.load()
    min_y = fitted.getbbox()[1]
    for y in range(64):
        for x in range(64):
            if fitted.getpixel((x, y)):
                px[x, y] = WHITE

    for x, y in boundary(fitted):
        if y >= min_y + 3:
            px[x, y] = SHADOW

    draw = ImageDraw.Draw(overlay)
    draw.line(waist, fill=SEAM, width=1)

    # Two restrained side gathers.  They provide diaper construction without
    # making the garment wider or covering more of the belly.
    left = waist[0]
    right = waist[-1]
    for x, y in ((left[0] + 1, left[1]), (left[0] + 1, left[1] + 2)):
        if fitted.getpixel((x, y)):
            px[x, y] = HIGHLIGHT
    for x, y in ((right[0] - 1, right[1]), (right[0] - 1, right[1] + 2)):
        if fitted.getpixel((x, y)):
            px[x, y] = HIGHLIGHT

    # Never let seam strokes escape the fitted cloth silhouette.
    overlay.putalpha(ImageChops.multiply(overlay.getchannel("A"), fitted))
    return overlay


def tint_body(body: Image.Image) -> Image.Image:
    tint = Image.new("RGBA", body.size, (*SKIN, 255))
    colored = ImageChops.multiply(body, tint)
    colored.putalpha(body.getchannel("A"))
    return colored


def font(size: int, bold: bool = False) -> ImageFont.ImageFont:
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    path = Path("/usr/share/fonts/truetype/dejavu") / name
    if path.exists():
        return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def proof_sheet(fronts: dict[str, Image.Image], backs: dict[str, Image.Image]) -> Image.Image:
    scale = 8
    cell_w, cell_h = 520, 600
    sheet = Image.new("RGB", (cell_w * 4, cell_h * 4), (9, 19, 33))
    draw = ImageDraw.Draw(sheet)
    title_font = font(30, True)
    label_font = font(22, True)

    for row, (view, layers) in enumerate((("FRONT", fronts), ("BACK", backs))):
        for index, pose in enumerate(POSE_NAMES):
            grid_row = row * 2 + index // 4
            grid_col = index % 4
            x = grid_col * cell_w
            y = grid_row * cell_h
            body = tint_body(rgba(BODY_ROOT / f"{pose}.png"))
            body.alpha_composite(layers[pose])
            zoom = body.resize((64 * scale, 64 * scale), Image.Resampling.NEAREST)
            sheet.paste(zoom.convert("RGB"), (x + 4, y + 52))
            draw.text((x + 18, y + 12), f"{view}  {pose}", font=label_font, fill=(190, 241, 250))

    draw.rectangle((0, 0, sheet.width - 1, sheet.height - 1), outline=(42, 201, 221), width=3)
    draw.text((sheet.width - 430, 12), "APPROVED SMALL FIT", font=title_font, fill=(255, 255, 255))
    return sheet


def main() -> None:
    FRONT_ROOT.mkdir(parents=True, exist_ok=True)
    BACK_ROOT.mkdir(parents=True, exist_ok=True)
    PREVIEW_ROOT.mkdir(parents=True, exist_ok=True)

    source_hashes = {pose: sha256(BODY_ROOT / f"{pose}.png") for pose in POSE_NAMES}
    fronts: dict[str, Image.Image] = {}
    backs: dict[str, Image.Image] = {}
    report: dict[str, object] = {"poses": {}, "body_source_sha256": source_hashes}

    for pose in POSE_NAMES:
        body = rgba(BODY_ROOT / f"{pose}.png")
        body_allowance = body.getchannel("A").filter(ImageFilter.MaxFilter(3))
        front = make_overlay(pose, "front")
        back = make_overlay(pose, "back")
        front.save(FRONT_ROOT / f"{pose}.png")
        back.save(BACK_ROOT / f"{pose}.png")
        fronts[pose] = front
        backs[pose] = back

        pose_stats: dict[str, object] = {}
        for view, layer in (("front", front), ("back", back)):
            alpha = layer.getchannel("A")
            if layer.size != (64, 64) or alpha.getbbox() is None:
                raise AssertionError(f"{pose} {view}: invalid layer")
            outside = ImageChops.subtract(alpha, body_allowance)
            if outside.getbbox() is not None:
                raise AssertionError(f"{pose} {view}: cloth leaves body allowance")
            if any(pixel[:3] == (0, 0, 0) and pixel[3] for pixel in layer.getdata()):
                raise AssertionError(f"{pose} {view}: black outline introduced")
            area = sum(1 for value in alpha.getdata() if value)
            pose_stats[view] = {"alpha_bbox": alpha.getbbox(), "opaque_pixels": area}
        report["poses"][pose] = pose_stats

    # Required transparent 43x64 standing layers.  The animated versions keep
    # their native 64x64 canvases so the stumble/fallen poses cannot be cropped.
    idle_crop = (11, 0, 54, 64)
    fronts["01_walk_center"].crop(idle_crop).save(ASSET_ROOT / "diaper_front_43x64.png")
    backs["01_walk_center"].crop(idle_crop).save(ASSET_ROOT / "diaper_back_43x64.png")

    proof = proof_sheet(fronts, backs)
    proof.save(PREVIEW_ROOT / "toddler_diaper_all_poses_front_back.png")

    unchanged = {
        pose: sha256(BODY_ROOT / f"{pose}.png") == source_hashes[pose]
        for pose in POSE_NAMES
    }
    if not all(unchanged.values()):
        raise AssertionError("body source changed while building diaper")
    report["body_files_unchanged"] = unchanged
    report["standing_layers"] = {
        "front": "assets/clothing/diaper/diaper_front_43x64.png",
        "back": "assets/clothing/diaper/diaper_back_43x64.png",
    }
    (ASSET_ROOT / "validation_report.json").write_text(
        json.dumps(report, indent=2) + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
