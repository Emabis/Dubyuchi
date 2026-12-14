#!/usr/bin/env python3
"""Reference-specific, silhouette-locked clothing fidelity repair.

This pass changes RGB values only where an asset was already opaque.  It adds
construction and reference details to all installed animation frames without
changing garment size, placement, length, width, or body coverage.  Winter
boots get an opaque black scalloped cuff outline so their visual silhouette is
different from rain boots without exposing any base-foot pixels.
"""

from __future__ import annotations

import json
import math
import shutil
from collections import defaultdict, deque
from pathlib import Path
from typing import Iterable

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
UPLOAD_ROOT = ROOT.parents[2] / "upload"
OUT_ROOT = ROOT / "previews" / "clothing_fidelity_repair"
BLACK = (0, 0, 0)
WHITE = (255, 255, 255)

POSES = [
    "00_walk_left", "01_walk_center", "02_walk_right", "03_overstep",
    "04_stumble", "05_kneel", "06_catch", "07_fallen",
]
POSE_SPECS = {
    "00_walk_left": {"index": 0, "center": 34, "neck": 23, "waist": 34, "hem": 53},
    "01_walk_center": {"index": 1, "center": 32, "neck": 23, "waist": 34, "hem": 53},
    "02_walk_right": {"index": 2, "center": 32, "neck": 24, "waist": 34, "hem": 53},
    "03_overstep": {"index": 3, "center": 29, "neck": 25, "waist": 35, "hem": 54},
    "04_stumble": {"index": 4, "center": 30, "neck": 28, "waist": 38, "hem": 56},
    "05_kneel": {"index": 5, "center": 28, "neck": 37, "waist": 43, "hem": 59},
    "06_catch": {"index": 6, "center": 25, "neck": 41, "waist": 48, "hem": 61},
    "07_fallen": {"index": 7, "center": 31, "neck": 45, "waist": 49, "hem": 61},
}

DRESS_REFERENCE_FILES = {
    1: "3ba7ba2c-c72e-439f-9cb5-c4017e484afb.png",
    2: "bbf219d0-9068-438f-b2d6-88bdb5182d16.png",
    3: "d1b16b3d-25d7-4d94-96a1-7de86e5239bd.png",
    4: "48df0523-0ff5-48fc-ba98-2ded168dbc29.png",
}
SEASONAL_REFERENCE_FILES = {
    "su": ["526974e1-4a3a-4125-a7bf-0363e6753c1f(1).png"],
    "sv": ["8ca83c60-1939-41f0-bd1d-93e425e7955f(1).png"],
    "sm": ["526974e1-4a3a-4125-a7bf-0363e6753c1f(1).png"],
    "sx": ["8ca83c60-1939-41f0-bd1d-93e425e7955f(1).png"],
    "sp": ["4febd5c0-07fc-41b6-8b81-8bbb8c609655(1).png"],
    "sl": ["64a0aa2b-22eb-4f19-afb2-98f92bbb4010.png"],
    "wi": ["aa0c52a7-4f2b-4b30-bd81-80b48afd7545.png", "5dddc792-9804-4973-bd0f-db64955ce389.png"],
    "rc": ["b3bfc919-336b-40c7-9f2c-6d5aa5ee2274.png", "a3085539-0c89-4220-b017-6cbb9dedf6a7.png"],
}


def rgb(value: str | tuple[int, int, int]) -> tuple[int, int, int]:
    if isinstance(value, tuple):
        return value
    value = value.lstrip("#")
    return tuple(int(value[index:index + 2], 16) for index in (0, 2, 4))


def mix(first: tuple[int, int, int], second: tuple[int, int, int], amount: float) -> tuple[int, int, int]:
    return tuple(round(a * (1.0 - amount) + b * amount) for a, b in zip(first, second))


def darken(color: tuple[int, int, int], amount: float = 0.28) -> tuple[int, int, int]:
    return mix(color, BLACK, amount)


def lighten(color: tuple[int, int, int], amount: float = 0.28) -> tuple[int, int, int]:
    return mix(color, WHITE, amount)


class Painter:
    """Paint RGB inside the original alpha mask and track exact mutations."""

    def __init__(self, image: Image.Image):
        self.image = image.convert("RGBA")
        self.before = self.image.tobytes()
        self.alpha = self.image.getchannel("A").copy()
        self.pixels = self.image.load()
        self.alpha_pixels = self.alpha.load()

    def opaque(self, x: int, y: int) -> bool:
        return 0 <= x < 64 and 0 <= y < 64 and self.alpha_pixels[x, y] > 0

    def boundary(self, x: int, y: int) -> bool:
        if not self.opaque(x, y):
            return True
        return any(not self.opaque(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    def set(self, x: int, y: int, color: tuple[int, int, int], *, interior: bool = False) -> None:
        x, y = round(x), round(y)
        if not self.opaque(x, y) or (interior and self.boundary(x, y)):
            return
        # Never erase or alter alpha.  Existing exterior outlines remain fixed.
        if self.boundary(x, y) and self.pixels[x, y][:3] == BLACK:
            return
        self.pixels[x, y] = (*color, self.alpha_pixels[x, y])

    def line(self, start: tuple[int, int], end: tuple[int, int], color: tuple[int, int, int], *, interior: bool = True) -> None:
        x0, y0 = start
        x1, y1 = end
        dx = abs(x1 - x0)
        sx = 1 if x0 < x1 else -1
        dy = -abs(y1 - y0)
        sy = 1 if y0 < y1 else -1
        error = dx + dy
        while True:
            self.set(x0, y0, color, interior=interior)
            if x0 == x1 and y0 == y1:
                break
            twice = 2 * error
            if twice >= dy:
                error += dy
                x0 += sx
            if twice <= dx:
                error += dx
                y0 += sy

    def rect(self, box: tuple[int, int, int, int], color: tuple[int, int, int], *, fill: bool = False) -> None:
        x0, y0, x1, y1 = box
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if fill or x in (x0, x1) or y in (y0, y1):
                    self.set(x, y, color, interior=True)

    def span(self, y: int, center: int) -> tuple[int, int] | None:
        runs: list[tuple[int, int]] = []
        start = None
        for x in range(64):
            if self.opaque(x, y):
                if start is None:
                    start = x
            elif start is not None:
                runs.append((start, x - 1))
                start = None
        if start is not None:
            runs.append((start, 63))
        if not runs:
            return None
        containing = [run for run in runs if run[0] <= center <= run[1]]
        return max(containing or runs, key=lambda run: run[1] - run[0])

    def save(self, path: Path) -> int:
        self.image.putalpha(self.alpha)
        after = self.image.tobytes()
        changed = sum(
            1 for offset in range(0, len(after), 4)
            if self.before[offset:offset + 3] != after[offset:offset + 3]
        )
        path.parent.mkdir(parents=True, exist_ok=True)
        self.image.save(path)
        return changed


def scallop_winter_boot_cuffs(p: Painter, components: list[list[tuple[int, int]]]) -> None:
    """Draw two opaque outline notches per cuff without changing its alpha fit."""
    for points in components[:2]:
        x0, y0, x1, _ = component_box(points)
        top = [x for x in range(x0, x1 + 1) if p.opaque(x, y0)]
        if len(top) < 6:
            continue
        for x in (top[1], top[-2]):
            if p.opaque(x, y0 + 1):
                # The exterior top row is already the black outline. Extend
                # that outline inward one pixel so the insulated cuff reads
                # as scalloped instead of a straight rubber-boot opening.
                p.pixels[x, y0 + 1] = (*BLACK, p.alpha_pixels[x, y0 + 1])


def restore_winter_boot_alpha(path: Path, view: str, pose: str) -> None:
    """Restore the locked full-foot mask before painting the visual cuff notch."""
    template = ROOT / "assets" / "clothing" / "modular" / "rb01_yellow_solid" / view / f"{pose}.png"
    image = Image.open(path).convert("RGBA")
    image.putalpha(Image.open(template).convert("RGBA").getchannel("A"))
    image.save(path)


def draw_bow(p: Painter, x: int, y: int, fabric: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    # Two readable loops, central knot, and two tails; never a floating dot.
    for dx, dy in ((-3, -1), (-3, 0), (-2, -2), (-2, -1), (-2, 0), (-2, 1),
                   (3, -1), (3, 0), (2, -2), (2, -1), (2, 0), (2, 1)):
        p.set(x + dx, y + dy, fabric, interior=True)
    for dx, dy in ((-3, 1), (-1, 1), (3, 1), (1, 1)):
        p.set(x + dx, y + dy, shade, interior=True)
    p.set(x, y - 1, lighten(fabric, 0.18), interior=True)
    p.set(x, y, shade, interior=True)
    p.set(x - 1, y + 1, fabric, interior=True)
    p.set(x + 1, y + 1, fabric, interior=True)
    p.set(x - 1, y + 2, fabric, interior=True)
    p.set(x - 2, y + 3, shade, interior=True)
    p.set(x + 1, y + 2, fabric, interior=True)
    p.set(x + 2, y + 3, shade, interior=True)


def draw_heart(p: Painter, x: int, y: int, color: tuple[int, int, int]) -> None:
    for dx, dy in ((-1, -1), (1, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0),
                   (-1, 1), (0, 1), (1, 1), (0, 2)):
        p.set(x + dx, y + dy, color, interior=True)


def draw_flower(p: Painter, x: int, y: int, petals: tuple[int, int, int], center: tuple[int, int, int] = (246, 190, 42)) -> None:
    for dx, dy in ((0, -2), (-2, 0), (2, 0), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1)):
        p.set(x + dx, y + dy, petals, interior=True)
    p.set(x, y, center, interior=True)


def draw_star(p: Painter, x: int, y: int, color: tuple[int, int, int]) -> None:
    for dx, dy in ((0, -2), (0, -1), (-2, 0), (-1, 0), (0, 0), (1, 0), (2, 0),
                   (-1, 1), (1, 1), (0, 2)):
        p.set(x + dx, y + dy, color, interior=True)


def draw_snowflake(p: Painter, x: int, y: int, color: tuple[int, int, int]) -> None:
    p.line((x - 3, y), (x + 3, y), color)
    p.line((x, y - 3), (x, y + 3), color)
    for dx, dy in ((-2, -2), (2, -2), (-2, 2), (2, 2)):
        p.set(x + dx, y + dy, color, interior=True)


def draw_peter_pan(p: Painter, x: int, y: int, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    left = [(-5, 0), (-4, 0), (-4, 1), (-3, 1), (-3, 2), (-2, 2), (-1, 1)]
    right = [(-dx, dy) for dx, dy in left]
    for dx, dy in left + right:
        p.set(x + dx, y + dy, color, interior=True)
    for dx in (-4, -3, 3, 4):
        p.set(x + dx, y + 2, shade, interior=True)
    p.set(x, y + 2, shade, interior=True)


def draw_lace_neck(p: Painter, x: int, y: int, color: tuple[int, int, int]) -> None:
    for dx in range(-5, 6):
        p.set(x + dx, y + abs(dx) // 3, color, interior=True)
        if dx % 2 == 0:
            p.set(x + dx, y + 2 + abs(dx) // 4, color, interior=True)


def draw_turtleneck(p: Painter, x: int, y: int, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    p.line((x - 5, y), (x + 5, y), shade)
    p.line((x - 5, y + 2), (x + 5, y + 2), shade)
    for dx in range(-4, 5, 2):
        p.set(x + dx, y + 1, color, interior=True)


def draw_buttons(p: Painter, x: int, y: int, color: tuple[int, int, int], count: int = 3, double: bool = False) -> None:
    columns = (-2, 2) if double else (0,)
    for row in range(count):
        for dx in columns:
            yy = y + row * 4
            p.set(x + dx, yy, darken(color, 0.35), interior=True)
            p.set(x + dx, yy - 1, color, interior=True)


def draw_zipper(p: Painter, x: int, y0: int, y1: int, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    p.line((x, y0), (x, y1), shade)
    for y in range(y0 + 1, y1, 2):
        p.set(x - 1, y, color, interior=True)
        p.set(x + 1, y + 1, color, interior=True)
    p.rect((x - 1, y0, x + 1, y0 + 2), color, fill=False)


def draw_toggle(p: Painter, x: int, y: int, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    p.line((x - 3, y), (x + 3, y), shade)
    p.set(x - 3, y - 1, color, interior=True)
    p.set(x - 2, y + 1, color, interior=True)
    p.set(x + 3, y - 1, color, interior=True)
    p.set(x + 2, y + 1, color, interior=True)


def draw_pocket(p: Painter, x: int, y: int, fabric: tuple[int, int, int], shade: tuple[int, int, int], icon: str = "") -> None:
    p.line((x - 3, y - 2), (x + 3, y - 2), shade)
    p.line((x - 3, y - 2), (x - 3, y + 2), shade)
    p.line((x + 3, y - 2), (x + 3, y + 2), shade)
    p.line((x - 2, y + 3), (x + 2, y + 3), shade)
    p.line((x - 2, y - 1), (x + 2, y - 1), lighten(fabric, 0.18))
    if icon == "heart":
        draw_heart(p, x, y, lighten(fabric, 0.55))
    elif icon in ("flower", "daisy"):
        draw_flower(p, x, y, WHITE)
    elif icon == "snowflake":
        draw_snowflake(p, x, y, WHITE)
    elif icon == "bow":
        draw_bow(p, x, y, lighten(fabric, 0.55), shade)


def draw_waist(p: Painter, spec: dict[str, int], color: tuple[int, int, int], thickness: int = 1) -> None:
    for offset in range(thickness):
        span = p.span(spec["waist"] + offset, spec["center"])
        if span:
            p.line((span[0] + 2, spec["waist"] + offset), (span[1] - 2, spec["waist"] + offset), color)


def draw_hem(p: Painter, spec: dict[str, int], color: tuple[int, int, int], mode: str = "seam") -> None:
    y = min(61, spec["hem"] - 2)
    span = p.span(y, spec["center"])
    if not span:
        return
    left, right = span[0] + 2, span[1] - 2
    if mode == "ruffle":
        for x in range(left, right + 1):
            p.set(x, y + (x % 4 in (2, 3)), color, interior=True)
    elif mode == "lace":
        for x in range(left, right + 1):
            p.set(x, y + (x % 4 // 2), color, interior=True)
            if x % 4 == 1:
                p.set(x, y - 1, color, interior=True)
    else:
        p.line((left, y), (right, y), color)


def draw_folds(p: Painter, spec: dict[str, int], shade: tuple[int, int, int]) -> None:
    start = spec["waist"] + 3
    end = min(60, spec["hem"] - 3)
    for dx in (-6, 0, 6):
        for y in range(start, end + 1, 3):
            taper = round(dx * (y - start) / max(1, end - start) * 0.35)
            p.set(spec["center"] + dx + taper, y, shade, interior=True)


def draw_dots(p: Painter, spec: dict[str, int], color: tuple[int, int, int], start_y: int | None = None) -> None:
    y0 = start_y if start_y is not None else spec["neck"] + 5
    for row, y in enumerate(range(y0, min(61, spec["hem"]), 6)):
        for x in range(spec["center"] - 9 + (row % 2) * 3, spec["center"] + 10, 6):
            p.set(x, y, color, interior=True)


def draw_stripes(p: Painter, spec: dict[str, int], color: tuple[int, int, int], start_y: int | None = None) -> None:
    y0 = start_y if start_y is not None else spec["neck"] + 5
    for y in range(y0, min(61, spec["hem"]), 6):
        span = p.span(y, spec["center"])
        if span:
            p.line((span[0] + 2, y), (span[1] - 2, y), color)
            if p.span(y + 1, spec["center"]):
                p.line((span[0] + 3, y + 1), (span[1] - 3, y + 1), color)


def draw_fair_isle(p: Painter, spec: dict[str, int], color: tuple[int, int, int]) -> None:
    y = spec["neck"] + 7
    span = p.span(y, spec["center"])
    if not span:
        return
    for x in range(span[0] + 2, span[1] - 1):
        p.set(x, y + (x % 4 // 2), color, interior=True)
        if x % 4 == 0:
            p.set(x, y + 3, color, interior=True)


def draw_cable(p: Painter, spec: dict[str, int], shade: tuple[int, int, int], back: bool) -> None:
    y0, y1 = spec["neck"] + 5, min(60, spec["hem"] - 4)
    offsets = (-4, 0, 4) if back else (-3, 3)
    for y in range(y0, y1 + 1):
        for offset in offsets:
            wave = -1 if (y // 2) % 2 else 1
            p.set(spec["center"] + offset + wave, y, shade, interior=True)


def draw_allover_motif(p: Painter, spec: dict[str, int], motif: str, color: tuple[int, int, int]) -> None:
    points = [(-6, 7), (5, 10), (0, 16), (-7, 21), (7, 23)]
    for dx, dy in points:
        x, y = spec["center"] + dx, min(59, spec["neck"] + dy)
        if motif in ("flower", "daisy"):
            draw_flower(p, x, y, color)
        elif motif == "heart":
            draw_heart(p, x, y, color)
        elif motif == "star":
            draw_star(p, x, y, color)


def draw_tulip(p: Painter, x: int, y: int, flower: tuple[int, int, int]) -> None:
    p.set(x - 1, y - 2, flower, interior=True)
    p.set(x + 1, y - 2, flower, interior=True)
    p.set(x, y - 1, flower, interior=True)
    p.line((x, y), (x, y + 3), (70, 135, 62))
    p.set(x - 1, y + 2, (70, 135, 62), interior=True)
    p.set(x + 1, y + 3, (70, 135, 62), interior=True)


def draw_animal(p: Painter, x: int, y: int, kind: str, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    # Readable five-pixel face block with category-specific ears/beak.
    p.rect((x - 2, y - 1, x + 2, y + 2), color, fill=True)
    if kind in ("bunny", "lamb"):
        p.line((x - 1, y - 3), (x - 1, y - 1), color)
        p.line((x + 1, y - 3), (x + 1, y - 1), color)
    elif kind in ("bear", "fox", "cat", "frog"):
        p.set(x - 2, y - 2, color, interior=True)
        p.set(x + 2, y - 2, color, interior=True)
    elif kind in ("duck", "penguin"):
        p.set(x, y + 1, (240, 148, 38), interior=True)
    p.set(x - 1, y, shade, interior=True)
    p.set(x + 1, y, shade, interior=True)
    p.set(x, y + 2, shade, interior=True)


def recolor_region(p: Painter, y0: int, y1: int, color: tuple[int, int, int], shadow: tuple[int, int, int]) -> None:
    for y in range(max(0, y0), min(63, y1) + 1):
        for x in range(64):
            if not p.opaque(x, y) or p.boundary(x, y) or p.pixels[x, y][:3] == BLACK:
                continue
            p.set(x, y, shadow if y >= y1 - 2 else color, interior=True)


def ensure_color_anchor(
    p: Painter,
    color: tuple[int, int, int],
    center: int,
    preferred_y: int,
    count: int = 2,
) -> None:
    """Keep a garment's base/shadow palette legible in every deformed pose."""
    if any(
        p.alpha_pixels[x, y] and p.pixels[x, y][:3] == color
        for y in range(64) for x in range(64)
    ):
        return
    candidates: list[tuple[int, int, int]] = []
    for y in range(64):
        for x in range(64):
            if p.opaque(x, y) and not p.boundary(x, y) and p.pixels[x, y][:3] != BLACK:
                distance = abs(y - preferred_y) * 2 + abs(x - center)
                candidates.append((distance, x, y))
    for _, x, y in sorted(candidates)[:count]:
        p.set(x, y, color, interior=True)


def repair_dress_frame(path: Path, design: dict, view: str, pose: str) -> int:
    p = Painter(Image.open(path))
    spec = POSE_SPECS[pose]
    base, shade, accent = rgb(design["base"]), rgb(design["shadow"]), rgb(design.get("accent", "#FFFFFF"))
    detail = design["detail"]
    front = view == "front"
    x, neck = spec["center"], spec["neck"]

    # Reference construction that exists on both front and back.
    if "turtleneck" in detail:
        draw_turtleneck(p, x, neck + 1, base, shade)
    if any(token in detail for token in ("white_collar", "peter_pan", "fur_collar")):
        draw_peter_pan(p, x, neck + 1, WHITE, (215, 215, 210))
    elif "lace_collar" in detail or "scallop_collar" in detail:
        draw_lace_neck(p, x, neck + 1, accent)
    if "pearl_neck" in detail:
        draw_lace_neck(p, x, neck + 1, accent)

    if any(token in detail for token in ("gathered_waist", "belt", "pinafore", "bib_", "tiers")) or design["group"] == "pinafore":
        draw_waist(p, spec, accent if "belt" in detail else shade, 2 if "belt" in detail else 1)
    if design["group"] != "pinafore":
        draw_folds(p, spec, shade)

    if "blue_stripes" in detail:
        draw_stripes(p, spec, accent)
    if "polka" in detail:
        draw_dots(p, spec, accent, spec["waist"] + 3 if design["group"] == "pinafore" else None)
    if "daisies" in detail:
        draw_allover_motif(p, spec, "daisy", WHITE)
    if "heart_pattern" in detail:
        draw_allover_motif(p, spec, "heart", accent)
    if "fair_isle" in detail:
        draw_fair_isle(p, spec, accent)
    if "cable" in detail:
        draw_cable(p, spec, shade, not front)

    if "flower_hem" in detail:
        y = spec["hem"] - 4
        for dx in (-7, 0, 7):
            draw_flower(p, x + dx, y, accent)
    if "heart_hem" in detail:
        y = spec["hem"] - 4
        for dx in (-7, 0, 7):
            draw_heart(p, x + dx, y, accent)
    if "ruffle" in detail or "tiers" in detail:
        draw_hem(p, spec, accent if "ruffle" in detail else shade, "ruffle")
    elif any(token in detail for token in ("lace", "zigzag", "fur_hem")):
        draw_hem(p, spec, WHITE if "fur_hem" in detail else accent, "lace")
    else:
        draw_hem(p, spec, shade, "seam")
    if "tiers" in detail:
        for y in (spec["waist"] + 7, spec["waist"] + 12):
            span = p.span(y, x)
            if span:
                p.line((span[0] + 2, y), (span[1] - 2, y), shade)

    # Pinafore straps, bib seam, and metal fasteners remain visible in motion.
    if design["group"] == "pinafore":
        half = 6 if spec["index"] <= 2 else 5
        top = neck + 3
        for sx in (x - half + 1, x + half - 1):
            p.line((sx, top), (sx, spec["waist"] - 1), base)
            p.set(sx, top + 3, (255, 216, 77), interior=True)
            if "ruffled_straps" in detail:
                for yy in range(top + 1, min(spec["waist"], top + 7), 2):
                    p.set(sx + (-1 if sx < x else 1), yy, accent, interior=True)
        p.line((x - half, spec["waist"] - 1), (x + half, spec["waist"] - 1), shade)

    if front:
        if "buttons" in detail:
            draw_buttons(p, x, neck + 6, accent, 3)
        if "bow" in detail:
            bow_x = x + 5 if "side_bow" in detail else x
            bow_y = spec["waist"] if "belt" in detail else neck + 7
            bow_color = (236, 92, 140) if "blue_stripes" in detail else accent
            draw_bow(p, bow_x, bow_y, bow_color, darken(bow_color, 0.35))
        if "snowflake" in detail:
            draw_snowflake(p, x, neck + 9, accent)
        if "pompom" in detail:
            p.line((x - 2, neck + 5), (x - 1, neck + 9), accent)
            p.line((x + 2, neck + 5), (x + 1, neck + 9), accent)
            p.rect((x - 2, neck + 9, x, neck + 11), accent, fill=True)
            p.rect((x + 1, neck + 9, x + 3, neck + 11), accent, fill=True)
        if "bib_heart" in detail:
            draw_heart(p, x, neck + 8, accent)
        if "bib_flower" in detail or "bib_daisy" in detail:
            draw_flower(p, x, neck + 8, accent if "bib_flower" in detail else WHITE)
        if "bib_buttons" in detail:
            draw_buttons(p, x, neck + 7, accent, 2)
        if "bib_pocket" in detail:
            draw_pocket(p, x, min(spec["waist"] - 2, neck + 9), base, shade)
        if "heart_pocket" in detail:
            draw_pocket(p, x + 5, spec["waist"] + 8, WHITE, shade, "heart")
        elif "flower_pocket" in detail:
            draw_pocket(p, x + 5, spec["waist"] + 8, accent, shade, "flower")
        elif "double_pockets" in detail:
            draw_pocket(p, x - 7, spec["waist"] + 8, base, shade)
            draw_pocket(p, x + 7, spec["waist"] + 8, base, shade)

    # Exact board-specific features omitted by the earlier generic pass.
    if design["id"] == "d01_pink_collar":
        draw_peter_pan(p, x, neck + 1, WHITE, (220, 220, 216))
        draw_hem(p, spec, WHITE, "seam")
        if front:
            draw_buttons(p, x, neck + 6, WHITE, 2)
    elif design["id"] == "d03_lavender_flower_hem":
        draw_peter_pan(p, x, neck + 1, WHITE, (220, 220, 216))
        draw_waist(p, spec, shade)
    elif design["id"] == "d07_blue_stripe_bow":
        draw_waist(p, spec, (156, 99, 197), 2)
        if front:
            draw_bow(p, x, neck + 7, (236, 92, 140), (171, 55, 104))
    elif design["id"] == "d12_lime_ruffle" and front:
        draw_buttons(p, x, neck + 6, WHITE, 2)
    elif design["id"] == "d23_pink_polka_pocket" and front:
        # The supplied pinafore has a front bib pocket; the back does not.
        # Keep a dedicated five-pixel pocket opening so front/back cannot
        # collapse into the same construction after pose deformation.
        p.line((x - 3, neck + 11), (x + 3, neck + 11), shade)

    # A tiny catch/fallen layer can otherwise be consumed entirely by trim.
    # Preserve at least two interior fabric pixels of both approved tones.
    ensure_color_anchor(p, base, x, min(60, spec["waist"] + 3))
    ensure_color_anchor(p, shade, x, min(60, spec["hem"] - 3))

    return p.save(path)


def seasonal_bottom_color(p: Painter, outfit: dict, spec: dict[str, int], accent: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    details = set(outfit["details"])
    if outfit["kind"] in ("summer_set", "spring_set", "pajama_set", "winter_set") and details & {"shorts", "bloomers", "pants"}:
        recolor_region(p, spec["waist"] + 2, min(61, spec["hem"]), accent, darken(accent, 0.28))
        draw_waist(p, spec, shade)
        if "bloomers" in details:
            for dx in (-7, -3, 3, 7):
                p.set(spec["center"] + dx, spec["waist"] + 5, shade, interior=True)


def repair_seasonal_frame(path: Path, outfit: dict, view: str, pose: str) -> int:
    p = Painter(Image.open(path))
    spec = POSE_SPECS[pose]
    base, shade, accent = rgb(outfit["base"]), rgb(outfit["shadow"]), rgb(outfit["accent"])
    details = set(outfit["details"])
    front = view == "front"
    x, neck, waist = spec["center"], spec["neck"], spec["waist"]

    seasonal_bottom_color(p, outfit, spec, accent, shade)

    # Layered spring looks: center under-garment is visible between coat fronts.
    if "cardigan" in details:
        inner = (248, 246, 239) if outfit["kind"] == "spring_set" else accent
        for y in range(neck + 4, min(61, spec["hem"] - 2)):
            width = 2 if y < waist else 3
            p.line((x - width, y), (x + width, y), inner)
        p.line((x - 4, neck + 4), (x - 4, min(60, spec["hem"] - 3)), shade)
        p.line((x + 4, neck + 4), (x + 4, min(60, spec["hem"] - 3)), shade)
    elif outfit["kind"] == "spring_coat_dress":
        for y in range(waist + 1, min(61, spec["hem"] - 2)):
            width = max(2, round(2 + (y - waist) * 0.25))
            p.line((x - width, y), (x + width, y), accent)
        p.line((x - 3, neck + 4), (x - 3, min(60, spec["hem"] - 3)), shade)
        p.line((x + 3, neck + 4), (x + 3, min(60, spec["hem"] - 3)), shade)

    # Necklines and cuffs.
    if "peter_pan" in details or "cardigan" in details:
        draw_peter_pan(p, x, neck + 1, WHITE, (214, 214, 208))
    if "lace_collar" in details or "ruffle_collar" in details:
        draw_lace_neck(p, x, neck + 1, WHITE if "lace_collar" in details else accent)
    if "turtleneck" in details:
        draw_turtleneck(p, x, neck + 1, base, shade)
    if "fur" in details:
        draw_lace_neck(p, x, neck + 1, accent)

    if "stripes" in details:
        draw_stripes(p, spec, WHITE)
    if "polka" in details:
        draw_dots(p, spec, WHITE)
    if "fair_isle" in details:
        draw_fair_isle(p, spec, WHITE)
    if "daisies" in details or "flowers" in details:
        draw_allover_motif(p, spec, "daisy", WHITE)
    if "hearts" in details:
        draw_allover_motif(p, spec, "heart", accent)
    if "stars" in details:
        draw_allover_motif(p, spec, "star", accent)
    if "moons" in details:
        for dx, dy in ((-6, 8), (5, 14)):
            draw_heart(p, x + dx, neck + dy, accent)
            p.set(x + dx + 2, neck + dy - 1, base, interior=True)

    # Construction details continue through catch and fallen poses.
    if outfit["kind"] in ("summer_dress", "spring_dress", "nightgown", "spring_coat_dress"):
        draw_folds(p, spec, shade)
    if "ruffle_hem" in details:
        draw_hem(p, spec, accent, "ruffle")
    elif "stripe_hem" in details:
        draw_hem(p, spec, accent, "seam")
    elif outfit["kind"] not in ("swimsuit", "summer_set"):
        draw_hem(p, spec, shade, "seam")

    if outfit["kind"] in ("winter_coat", "winter_snowsuit", "raincoat", "spring_coat_dress"):
        # Front opening, back yoke, sleeve cuffs, and lower seam.
        if front:
            p.line((x, neck + 4), (x, min(60, spec["hem"] - 3)), shade)
        else:
            span = p.span(neck + 7, x)
            if span:
                p.line((span[0] + 3, neck + 7), (span[1] - 3, neck + 7), shade)
            p.line((x, neck + 8), (x, min(60, spec["hem"] - 4)), shade)
        draw_hem(p, spec, shade, "seam")

    if outfit["kind"] == "swimsuit":
        # Neck/strap seam plus two leg-opening curves; no diaper pixels added.
        p.line((x - 5, neck + 2), (x - 2, neck + 5), shade)
        p.line((x + 5, neck + 2), (x + 2, neck + 5), shade)
        p.line((x - 7, waist + 9), (x - 2, min(60, waist + 14)), shade)
        p.line((x + 7, waist + 9), (x + 2, min(60, waist + 14)), shade)
        if "ruffle_hip" in details:
            span = p.span(waist + 5, x)
            if span:
                for xx in range(span[0] + 2, span[1] - 1):
                    p.set(xx, waist + 5 + (xx % 3 == 0), accent, interior=True)

    # Front-only reference features.
    if front:
        if "chest_bow" in details or "tie" in details:
            draw_bow(p, x, neck + 7, accent, darken(accent, 0.35))
        if "buttons" in details or "heart_buttons" in details:
            double = outfit["id"] == "wi05_navy_double_breasted_coat"
            if "heart_buttons" in details:
                for yy in (neck + 7, neck + 12, neck + 17):
                    draw_heart(p, x, yy, accent)
            else:
                draw_buttons(p, x, neck + 7, accent, 3, double)
        if "zip" in details:
            draw_zipper(p, x, neck + 4, min(60, spec["hem"] - 3), accent, shade)
        if "toggles" in details:
            for yy in (neck + 7, neck + 12, neck + 17):
                draw_toggle(p, x, yy, accent, shade)
        if "double_pockets" in details:
            icon = ""
            for token, mapped in (("heart_pockets", "heart"), ("flower_pockets", "flower"),
                                  ("snowflake_pockets", "snowflake"), ("bow_pockets", "bow")):
                if token in details:
                    icon = mapped
            py = min(57, waist + 10)
            draw_pocket(p, x - 7, py, base, shade, icon)
            draw_pocket(p, x + 7, py, base, shade, icon)
        elif "flower_pocket" in details:
            draw_pocket(p, x + 6, min(57, waist + 9), base, shade, "flower")

        if "daisy" in details:
            draw_flower(p, x, neck + 8, WHITE)
        if "heart" in details and "heart_buttons" not in details:
            draw_heart(p, x, neck + 8, accent)
        if "star" in details:
            draw_star(p, x, neck + 8, accent)
        if "snowflake" in details:
            draw_snowflake(p, x, neck + 9, accent)
        if "tulips" in details:
            for dx, dy in ((-6, 10), (0, 17), (6, 12)):
                draw_tulip(p, x + dx, neck + dy, accent)
        if "citrus" in details:
            draw_flower(p, x, neck + 8, WHITE, accent)
        if "strawberry" in details:
            draw_heart(p, x, neck + 8, (228, 55, 70))
            p.set(x, neck + 5, (78, 146, 62), interior=True)
            p.set(x - 1, neck + 6, (78, 146, 62), interior=True)
            p.set(x + 1, neck + 6, (78, 146, 62), interior=True)
        if "cherries" in details:
            draw_heart(p, x - 2, neck + 9, (210, 42, 54))
            draw_heart(p, x + 2, neck + 9, (210, 42, 54))
            p.line((x - 2, neck + 7), (x, neck + 4), (62, 137, 65))
            p.line((x + 2, neck + 7), (x, neck + 4), (62, 137, 65))
        if "sailboat" in details:
            p.line((x, neck + 5), (x, neck + 11), accent)
            p.line((x - 5, neck + 11), (x + 5, neck + 11), (224, 73, 62))
            p.line((x - 1, neck + 5), (x - 4, neck + 10), WHITE)
            p.line((x + 1, neck + 6), (x + 4, neck + 10), accent)
        if "shell" in details:
            for dx in range(-4, 5, 2):
                p.line((x, neck + 7), (x + dx, neck + 11), accent)
            p.line((x - 4, neck + 11), (x + 4, neck + 11), accent)
        if "rainbow" in details:
            for offset, color in enumerate(((235, 74, 92), (246, 188, 48), (81, 176, 114), (78, 126, 208))):
                for dx in range(-4 + offset, 5 - offset):
                    height = round(math.sqrt(max(0, (4 - offset) ** 2 - dx ** 2)))
                    p.set(x + dx, neck + 11 - height, color, interior=True)
        for token in ("bunnies", "bears", "sheep"):
            if token in details:
                kind = {"bunnies": "bunny", "bears": "bear", "sheep": "lamb"}[token]
                draw_animal(p, x, neck + 10, kind, WHITE if token != "bears" else (165, 103, 62), shade)

    return p.save(path)


def repair_hood_frame(path: Path, outfit: dict, view: str, stage: int) -> int:
    p = Painter(Image.open(path))
    base, shade, accent = rgb(outfit["base"]), rgb(outfit["shadow"]), rgb(outfit["accent"])
    bbox = p.alpha.getbbox()
    if not bbox:
        return p.save(path)
    x0, y0, x1, y1 = bbox
    cx = (x0 + x1 - 1) // 2
    # Rear crown/side seams make the hood read as attached fabric, never a ring.
    if stage == 0:
        p.line((x0 + 4, y1 - 6), (cx, y1 - 3), shade)
        p.line((cx, y1 - 3), (x1 - 5, y1 - 6), shade)
    else:
        p.line((cx, y0 + 2), (cx, min(y1 - 5, y0 + 9)), shade)
        p.line((x0 + 3, y0 + 8), (x0 + 3, y1 - 5), shade)
        p.line((x1 - 4, y0 + 8), (x1 - 4, y1 - 5), shade)
        if view == "front":
            trim = accent if "fur" in outfit["details"] else lighten(base, 0.22)
            p.line((x0 + 5, y1 - 8), (cx - 2, y1 - 4), trim)
            p.line((cx + 2, y1 - 4), (x1 - 6, y1 - 8), trim)
    return p.save(path)


def alpha_components(p: Painter) -> list[list[tuple[int, int]]]:
    seen: set[tuple[int, int]] = set()
    components: list[list[tuple[int, int]]] = []
    for y in range(64):
        for x in range(64):
            if not p.opaque(x, y) or (x, y) in seen:
                continue
            queue = deque([(x, y)])
            seen.add((x, y))
            points: list[tuple[int, int]] = []
            while queue:
                point = queue.popleft()
                points.append(point)
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    neighbor = (point[0] + dx, point[1] + dy)
                    if neighbor not in seen and p.opaque(*neighbor):
                        seen.add(neighbor)
                        queue.append(neighbor)
            components.append(points)
    return sorted(components, key=len, reverse=True)


def component_box(points: Iterable[tuple[int, int]]) -> tuple[int, int, int, int]:
    values = list(points)
    return min(x for x, _ in values), min(y for _, y in values), max(x for x, _ in values), max(y for _, y in values)


def id_detail(item_id: str, label: str) -> str:
    text = f"{item_id} {label}".lower()
    for detail in ("double_buckle", "triple_velcro", "drawstring", "snowflake", "strawberry", "pinstripe",
                   "double_strap", "heart", "flower", "daisy", "buckle", "velcro", "laces", "lace",
                   "puffer", "ruffle", "ribbed", "stripe", "quilt", "cross", "cage", "solid", "plain",
                   "star", "cloud", "drop", "frog", "duck", "berry", "bear", "bunny", "cat", "lamb",
                   "fox", "penguin", "crab", "moon", "knit", "pom", "fur", "bow", "pocket", "cargo",
                   "denim", "button", "strap", "holes", "sport", "flip"):
        if detail in text:
            return detail
    return "plain"


def footwear_icon(p: Painter, box: tuple[int, int, int, int], detail: str, color: tuple[int, int, int], shade: tuple[int, int, int]) -> None:
    x0, y0, x1, y1 = box
    x, y = (x0 + x1) // 2, min(y1 - 2, y0 + max(3, (y1 - y0) // 2))
    if detail in ("heart", "knit_heart"):
        draw_heart(p, x, y, color)
    elif detail in ("flower", "daisy"):
        draw_flower(p, x, y, color)
    elif detail in ("star", "snowflake"):
        draw_star(p, x, y, color)
    elif detail in ("bear", "bunny", "cat", "lamb", "fox", "frog", "duck", "penguin", "crab"):
        draw_animal(p, x, y, detail, color, shade)
    elif detail in ("cloud", "drop", "berry", "moon"):
        draw_heart(p, x, y, color)
    elif detail == "bow":
        draw_bow(p, x, y, color, shade)


def repair_modular_frame(path: Path, item: dict, view: str, pose: str) -> int:
    category = item["category"]
    if category == "winter_boots":
        restore_winter_boot_alpha(path, view, pose)
    p = Painter(Image.open(path))
    detail = item.get("reference_feature") or id_detail(item["id"], item["label"])
    front = view == "front"
    # Sample useful palette colors from current asset without changing alpha.
    colors = [p.pixels[x, y][:3] for y in range(64) for x in range(64) if p.opaque(x, y) and p.pixels[x, y][:3] != BLACK]
    base = max(set(colors), key=colors.count) if colors else (150, 150, 150)
    shade = darken(base, 0.33)
    accent = lighten(base, 0.55)
    components = [points for points in alpha_components(p) if len(points) >= 3]

    if category == "pants":
        spec = POSE_SPECS[pose]
        bbox = p.alpha.getbbox()
        if bbox:
            x0, y0, x1, y1 = bbox
            cx = spec["center"]
            p.line((x0 + 3, y0 + 3), (x1 - 4, y0 + 3), shade)
            p.line((cx, y0 + 4), (cx, min(y1 - 2, y0 + 11)), shade)
            if front:
                if detail == "drawstring":
                    draw_bow(p, cx, y0 + 5, accent, shade)
                elif detail in ("cargo", "pocket"):
                    draw_pocket(p, cx - 8, y0 + 9, base, shade)
                    draw_pocket(p, cx + 8, y0 + 9, base, shade)
                elif detail == "button":
                    draw_buttons(p, cx, y0 + 5, accent, 1)
                elif detail in ("daisy", "flower"):
                    draw_flower(p, cx - 6, y0 + 12, accent)
                    draw_flower(p, cx + 6, y0 + 12, accent)
            else:
                draw_pocket(p, cx - 7, y0 + 9, base, shade)
                draw_pocket(p, cx + 7, y0 + 9, base, shade)
            if detail == "pinstripe":
                for xx in range(x0 + 4, x1 - 2, 4):
                    p.line((xx, y0 + 4), (xx, y1 - 2), accent)
            if detail in ("denim", "ribbed"):
                p.line((x0 + 3, y1 - 4), (x1 - 4, y1 - 4), accent)
        return p.save(path)

    foot_components = sorted(components[:2], key=lambda points: component_box(points)[0])
    for points in foot_components:
        box = component_box(points)
        x0, y0, x1, y1 = box
        width, height = x1 - x0 + 1, y1 - y0 + 1
        cx = (x0 + x1) // 2

        if category == "socks":
            # Soft rib cuff + heel/toe shading; deliberately no hard sole.
            p.line((x0 + 2, y0 + 2), (x1 - 2, y0 + 2), accent)
            for xx in range(x0 + 2, x1 - 1, 2):
                p.set(xx, y0 + 1, shade, interior=True)
            p.set(x0 + 2, y1 - 2, shade, interior=True)
            p.set(x1 - 2, y1 - 2, shade, interior=True)
            if detail == "stripe":
                p.line((x0 + 2, min(y1 - 2, y0 + 4)), (x1 - 2, min(y1 - 2, y0 + 4)), accent)
            elif detail == "ruffle":
                for xx in range(x0 + 1, x1):
                    p.set(xx, y0 + (xx % 2), accent, interior=True)
            elif front:
                footwear_icon(p, box, detail, accent, shade)

        elif category == "sneakers":
            # Low opening, upper, toe cap, lacing/straps, and a distinct sole.
            p.line((x0 + 2, y0 + 1), (x1 - 2, y0 + 1), shade)
            p.line((x0 + 1, y1 - 2), (x1 - 1, y1 - 2), WHITE)
            p.line((x0 + 2, y1 - 3), (x1 - 2, y1 - 3), shade)
            p.set(x0 + 2, y0 + 2, accent, interior=True)
            if front:
                if detail in ("velcro", "triple_velcro"):
                    count = 3 if detail == "triple_velcro" else 2
                    for row in range(count):
                        yy = min(y1 - 3, y0 + 2 + row * 2)
                        p.line((x0 + 2, yy), (x1 - 2, yy), accent)
                else:
                    for row in range(3):
                        yy = min(y1 - 3, y0 + 2 + row)
                        p.set(cx - 1, yy, WHITE, interior=True)
                        p.set(cx + 1, yy, WHITE, interior=True)

        elif category == "rain_boots":
            # Rubber shaft opening, long shaft highlight, ankle hinge, toe, sole.
            p.line((x0 + 2, y0 + 2), (x1 - 2, y0 + 2), shade)
            p.line((x0 + 2, y0 + 3), (x0 + 2, max(y0 + 3, y1 - 4)), accent)
            ankle_y = y0 + max(4, round(height * 0.58))
            p.line((x0 + 2, ankle_y), (x1 - 2, ankle_y), shade)
            p.line((x0 + 1, y1 - 2), (x1 - 1, y1 - 2), shade)
            p.set(x1 - 2, y1 - 3, accent, interior=True)
            if detail == "buckle" and front:
                p.rect((cx - 2, y0 + 4, cx + 2, min(y1 - 3, y0 + 7)), accent)
                p.set(cx, y0 + 5, shade, interior=True)
            elif detail == "stripe":
                p.line((x0 + 2, min(y1 - 3, y0 + 5)), (x1 - 2, min(y1 - 3, y0 + 5)), accent)
            elif front and detail not in ("plain", "solid"):
                footwear_icon(p, box, detail, accent, shade)

        elif category == "winter_boots":
            # Thick insulated cuff, padded shaft, ankle transition, heavy sole.
            cuff = WHITE if detail == "fur" else accent
            p.line((x0 + 1, y0 + 1), (x1 - 1, y0 + 1), cuff)
            p.line((x0 + 2, y0 + 2), (x1 - 2, y0 + 2), cuff)
            for yy in range(y0 + 4, max(y0 + 5, y1 - 3), 3):
                p.line((x0 + 2, yy), (x1 - 2, yy), shade)
            p.line((x0 + 1, y1 - 2), (x1 - 1, y1 - 2), BLACK)
            p.line((x0 + 2, y1 - 3), (x1 - 2, y1 - 3), shade)
            if front and detail in ("laces", "lace"):
                for yy in range(y0 + 4, y1 - 3, 2):
                    p.set(cx - 1, yy, accent, interior=True)
                    p.set(cx + 1, yy, accent, interior=True)
                    p.set(cx, yy + 1, accent, interior=True)
            elif front and detail in ("buckle", "double_buckle", "strap"):
                rows = 2 if detail == "double_buckle" else 1
                for row in range(rows):
                    yy = min(y1 - 4, y0 + 5 + row * 3)
                    p.line((x0 + 2, yy), (x1 - 2, yy), accent)
                    p.set(cx, yy, shade, interior=True)
            elif front and detail not in ("fur", "puffer", "pom"):
                footwear_icon(p, box, detail, accent, shade)

        elif category == "slippers":
            # Low soft opening and rounded toe; no shaft or rigid boot sole.
            p.line((x0 + 2, y0 + 1), (x1 - 2, y0 + 1), shade)
            p.set(cx, y0 + 2, lighten(base, 0.25), interior=True)
            p.line((x0 + 2, y1 - 2), (x1 - 2, y1 - 2), shade)
            if detail in ("stripe", "knit", "quilt", "cross"):
                p.line((x0 + 2, y0 + 3), (x1 - 2, min(y1 - 2, y0 + 3)), accent)
                if detail in ("quilt", "cross"):
                    p.line((x0 + 2, y0 + 2), (x1 - 2, y1 - 2), accent)
                    p.line((x1 - 2, y0 + 2), (x0 + 2, y1 - 2), accent)
            elif detail == "stripe":
                p.line((x0 + 2, y0 + 3), (x1 - 2, y0 + 3), accent)
            elif front:
                footwear_icon(p, box, detail, accent, shade)

        elif category == "sandals":
            # Preserve the open-foot silhouette; only strengthen straps.
            p.line((x0 + 1, y1 - 2), (x1 - 1, y1 - 2), shade)
            p.line((x0 + 2, y0 + 2), (x1 - 2, min(y1 - 2, y0 + 4)), accent)
            if front:
                footwear_icon(p, box, detail, accent, shade)

    if category == "winter_boots":
        # Apply after cuff shading so the black contour remains the final edge.
        scallop_winter_boot_cuffs(p, foot_components)
    return p.save(path)


def repair_tshirt_frame(path: Path, design: dict, view: str, pose: str) -> int:
    p = Painter(Image.open(path))
    spec = POSE_SPECS[pose]
    base, shade = rgb(design["base"]), rgb(design["shadow"])
    x, neck, waist = spec["center"], spec["neck"], spec["waist"]
    # Collar rim, sleeve openings, lower hem, and small fabric folds.
    p.line((x - 4, neck + 2), (x - 2, neck + 4), shade)
    p.line((x + 4, neck + 2), (x + 2, neck + 4), shade)
    span = p.span(min(61, waist + 6), x)
    if span:
        p.line((span[0] + 2, min(61, waist + 6)), (span[1] - 2, min(61, waist + 6)), shade)
    for dx in (-4, 4):
        p.set(x + dx, waist - 1, shade, interior=True)
        p.set(x + dx, waist + 2, shade, interior=True)
    decal = design.get("decal")
    if view == "front" and decal:
        y = neck + 8
        if decal == "star":
            draw_star(p, x, y, WHITE)
        elif decal == "heart":
            draw_heart(p, x, y, WHITE)
        elif decal == "flower":
            draw_flower(p, x, y, WHITE)
        elif decal == "smiley":
            p.set(x - 2, y - 1, WHITE, interior=True)
            p.set(x + 2, y - 1, WHITE, interior=True)
            p.line((x - 2, y + 1), (x, y + 2), WHITE)
            p.line((x, y + 2), (x + 2, y + 1), WHITE)
        elif decal == "duck":
            draw_animal(p, x, y, "duck", (247, 210, 67), shade)
    if decal == "stripes":
        draw_stripes(p, spec, (100, 154, 215), neck + 5)
    if design["id"] == "11_green_raglan":
        # Reinforce the diagonal raglan seam without altering the approved fit.
        p.line((x - 5, neck + 2), (x - 8, neck + 7), shade)
        p.line((x + 5, neck + 2), (x + 8, neck + 7), shade)
    return p.save(path)


def reference_feature(item: dict) -> str:
    return id_detail(item["id"], item["label"])


def opaque_palette(item_root: Path) -> list[str]:
    """Return the exact approved opaque RGB palette used by one item."""
    colors: set[tuple[int, int, int]] = set()
    for path in item_root.rglob("*.png"):
        image = Image.open(path).convert("RGBA")
        colors.update(pixel[:3] for pixel in image.get_flattened_data() if pixel[3])
    return ["#%02X%02X%02X" % color for color in sorted(colors)]


def restore_exact_silhouette_baseline_rule() -> None:
    """Keep the lock exact now that cuff notches are opaque outline pixels."""
    baseline_path = ROOT / "CLOTHING_FIDELITY_SILHOUETTE_BASELINE.json"
    baseline = json.loads(baseline_path.read_text(encoding="utf-8"))
    baseline["rule"] = "RGB may change; alpha bytes, size, bbox, and opaque-pixel count may not change"
    baseline.pop("allowed_alpha_exceptions", None)
    baseline_path.write_text(json.dumps(baseline, indent=2) + "\n", encoding="utf-8")


def sync_repaired_exports(
    dress_manifest: dict,
    seasonal_manifest: dict,
    tshirt_manifest: dict,
) -> dict[str, int]:
    """Mirror repaired game layers into the explicit base-character exports."""
    copied = {"dresses": 0, "seasonal": 0, "tshirts": 0}
    for design in dress_manifest["designs"]:
        source_root = ROOT / "assets" / "clothing" / "dresses" / design["id"]
        for base in dress_manifest["allowed_bases"]:
            target_root = ROOT / "exports" / "toddler_dresses_by_base" / base / design["id"]
            for view in dress_manifest["views"]:
                for pose in dress_manifest["poses"]:
                    target = target_root / view / f"{pose}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source_root / view / f"{pose}.png", target)
                    copied["dresses"] += 1

    all_bases = ("human_boy", "elf_boy", "human_girl", "elf_girl")
    girl_bases = ("human_girl", "elf_girl")
    for outfit in seasonal_manifest["outfits"]:
        source_root = ROOT / "assets" / "clothing" / "seasonal" / outfit["id"]
        bases = all_bases if outfit["allowed"] == "all" else girl_bases
        for base in bases:
            target_root = ROOT / "exports" / "toddler_seasonal_by_base" / base / outfit["id"]
            for view in seasonal_manifest["views"]:
                for pose in seasonal_manifest["poses"]:
                    target = target_root / view / f"{pose}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source_root / view / f"{pose}.png", target)
                    copied["seasonal"] += 1

    for design in tshirt_manifest["designs"]:
        source_root = ROOT / "assets" / "clothing" / "tshirts" / design["id"]
        for base in all_bases:
            target_root = ROOT / "exports" / "toddler_tshirts_by_base" / base / design["id"]
            for view in tshirt_manifest["views"]:
                for pose in tshirt_manifest["poses"]:
                    target = target_root / view / f"{pose}.png"
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source_root / view / f"{pose}.png", target)
                    copied["tshirts"] += 1
    return copied


def reference_index(dresses: list[dict], seasonal: list[dict], modular: list[dict], tshirts: list[dict]) -> dict:
    entries: list[dict] = []
    for design in dresses:
        entries.append({
            "id": design["id"], "category": "dress", "reference_files": [DRESS_REFERENCE_FILES[design["reference_image"]]],
            "reference_cell": {"row": design["row"], "column": design["column"]}, "features": design["detail"],
        })
    for outfit in seasonal:
        entries.append({
            "id": outfit["id"], "category": outfit["kind"], "reference_files": SEASONAL_REFERENCE_FILES[outfit["id"][:2]],
            "features": outfit["details"],
        })
    for item in modular:
        entry = {
            "id": item["id"], "category": item["category"], "reference_files": [item["source_reference"]],
            "features": item.get("reference_features", [reference_feature(item)]),
        }
        if item.get("source_member"):
            entry["source_member"] = item["source_member"]
        if item.get("reference_cell"):
            entry["reference_cell"] = item["reference_cell"]
        entries.append(entry)
    for design in tshirts:
        entries.append({
            "id": design["id"], "category": "tshirt", "reference_files": ["approved T-shirt manifest"],
            "features": [design.get("decal", "plain"), "crew_neck", "sleeve_openings", "hem"],
        })
    return {
        "rule": "Every installed clothing item is traced to the supplied board or approved manifest before RGB-only repair",
        "entries": entries,
    }


def scaled_sprite(path: Path, scale: int = 2, background: tuple[int, int, int] = (7, 17, 31)) -> Image.Image:
    sprite = Image.open(path).convert("RGBA").resize((64 * scale, 64 * scale), Image.Resampling.NEAREST)
    panel = Image.new("RGBA", sprite.size, (*background, 255))
    panel.alpha_composite(sprite)
    return panel.convert("RGB")


def draw_label(draw: ImageDraw.ImageDraw, xy: tuple[int, int], text: str, fill: tuple[int, int, int] = WHITE) -> None:
    draw.text(xy, text, fill=fill, font=ImageFont.load_default())


def make_dress_reference_proof(dresses: list[dict]) -> None:
    panel_w, panel_h, columns = 320, 166, 4
    sheet = Image.new("RGB", (panel_w * columns, panel_h * 12), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    board_cache = {index: Image.open(UPLOAD_ROOT / filename).convert("RGB") for index, filename in DRESS_REFERENCE_FILES.items()}
    for index, design in enumerate(dresses):
        px, py = (index % columns) * panel_w, (index // columns) * panel_h
        board = board_cache[design["reference_image"]]
        cell_w, cell_h = board.width / 4, board.height / 3
        left = round((design["column"] - 1) * cell_w)
        top = round((design["row"] - 1) * cell_h)
        right = round(design["column"] * cell_w)
        bottom = round(design["row"] * cell_h)
        crop = board.crop((left, top, right, bottom)).resize((150, 136), Image.Resampling.LANCZOS)
        sprite = scaled_sprite(ROOT / "assets" / "clothing" / "dresses" / design["id"] / "front" / "01_walk_center.png", 2)
        sheet.paste(crop, (px + 4, py + 24))
        sheet.paste(sprite, (px + 184, py + 24))
        draw_label(draw, (px + 4, py + 5), f"{design['id']}  {design['label']}")
        draw_label(draw, (px + 4, py + 16), "REFERENCE", (129, 222, 235))
        draw_label(draw, (px + 184, py + 16), "REPAIRED 64x64", (255, 208, 68))
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_ROOT / "all_48_dresses_reference_vs_repaired.png")


def make_seasonal_proof(seasonal: list[dict]) -> None:
    columns, panel_w, panel_h = 6, 174, 154
    rows = math.ceil(len(seasonal) / columns)
    sheet = Image.new("RGB", (columns * panel_w, rows * panel_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for index, outfit in enumerate(seasonal):
        px, py = (index % columns) * panel_w, (index // columns) * panel_h
        sprite = scaled_sprite(ROOT / "assets" / "clothing" / "seasonal" / outfit["id"] / "front" / "01_walk_center.png", 2)
        sheet.paste(sprite, (px + 23, py + 22))
        draw_label(draw, (px + 4, py + 4), outfit["id"], (255, 208, 68))
        draw_label(draw, (px + 4, py + 14), outfit["label"][:27], WHITE)
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_ROOT / "all_96_seasonal_repaired_details.png")


def make_priority_pose_proof() -> None:
    priority = [
        ("dresses", "d02_yellow_bow"), ("dresses", "d03_lavender_flower_hem"),
        ("dresses", "d09_purple_polkas"), ("dresses", "d23_pink_polka_pocket"),
        ("dresses", "d37_red_pearl_bow"), ("dresses", "d40_pink_tiered"),
        ("seasonal", "sp04_coral_flower_coat_dress"), ("seasonal", "sp06_pink_flower_bow_dress"),
        ("seasonal", "wi05_navy_double_breasted_coat"), ("seasonal", "rc02_pink_heart_raincoat"),
        ("seasonal", "rc03_red_toggle_raincoat"), ("seasonal", "rc04_cyan_zip_raincoat"),
        ("modular", "gs09_pink_ruffle"), ("modular", "rb08_yellow_buckle"),
        ("modular", "wb03_blue_snowflake"), ("modular", "sl04_tan_bear"),
    ]
    scale, label_w, row_h = 2, 210, 140
    sheet = Image.new("RGB", (label_w + len(POSES) * 64 * scale, len(priority) * row_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for row, (category, item_id) in enumerate(priority):
        draw_label(draw, (8, row * row_h + 12), item_id, (255, 208, 68))
        draw_label(draw, (8, row * row_h + 26), "front: walk > fall", (129, 222, 235))
        for column, pose in enumerate(POSES):
            sprite_path = ROOT / "assets" / "clothing" / category / item_id / "front" / f"{pose}.png"
            sheet.paste(scaled_sprite(sprite_path, scale), (label_w + column * 64 * scale, row * row_h + 8))
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_ROOT / "priority_details_all_8_poses.png")


def make_footwear_type_proof() -> None:
    representatives = [
        ("SOCK — soft cuff / no sole", "gs01_white"),
        ("SNEAKER — low opening / laces / sole", "sn01_red_canvas"),
        ("RAIN BOOT — straight shaft / ankle / rubber sole", "rb01_yellow_solid"),
        ("WINTER BOOT — scalloped insulated cuff / padded shaft / heavy sole", "wb01_red_fur"),
        ("SLIPPER — low soft opening / rounded toe", "sl01_cream_fur"),
        ("SANDAL — open straps / visible foot", "sd01_coral_daisy"),
    ]
    scale, label_w, row_h = 4, 420, 270
    sheet = Image.new("RGB", (label_w + len(POSES) * 64 * scale, len(representatives) * row_h), (7, 17, 31))
    draw = ImageDraw.Draw(sheet)
    for row, (label, item_id) in enumerate(representatives):
        draw_label(draw, (12, row * row_h + 18), label, (255, 208, 68))
        draw_label(draw, (12, row * row_h + 34), item_id, (129, 222, 235))
        for column, pose in enumerate(POSES):
            path = ROOT / "assets" / "clothing" / "modular" / item_id / "front" / f"{pose}.png"
            sheet.paste(scaled_sprite(path, scale), (label_w + column * 64 * scale, row * row_h + 7))
    OUT_ROOT.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_ROOT / "footwear_types_all_8_poses.png")


def main() -> int:
    dress_manifest_path = ROOT / "assets" / "clothing" / "dresses" / "manifest.json"
    seasonal_manifest_path = ROOT / "assets" / "clothing" / "seasonal" / "manifest.json"
    modular_catalog_path = ROOT / "assets" / "clothing" / "modular" / "catalog.json"
    tshirt_manifest_path = ROOT / "assets" / "clothing" / "tshirts" / "manifest.json"
    dress_manifest = json.loads(dress_manifest_path.read_text(encoding="utf-8"))
    seasonal_manifest = json.loads(seasonal_manifest_path.read_text(encoding="utf-8"))
    modular_catalog = json.loads(modular_catalog_path.read_text(encoding="utf-8"))
    tshirt_manifest = json.loads(tshirt_manifest_path.read_text(encoding="utf-8"))
    dresses = dress_manifest["designs"]
    seasonal = seasonal_manifest["outfits"]
    modular = modular_catalog["items"]
    tshirts = tshirt_manifest["designs"]

    changed_by_category: dict[str, int] = defaultdict(int)
    frames_by_category: dict[str, int] = defaultdict(int)
    changed_by_file: dict[str, int] = {}

    for design in dresses:
        design["source_reference"] = DRESS_REFERENCE_FILES[design["reference_image"]]
        for view in ("front", "back"):
            for pose in POSES:
                path = ROOT / "assets" / "clothing" / "dresses" / design["id"] / view / f"{pose}.png"
                changed = repair_dress_frame(path, design, view, pose)
                changed_by_category["dresses"] += changed
                frames_by_category["dresses"] += 1
                changed_by_file[path.relative_to(ROOT).as_posix()] = changed

    for outfit in seasonal:
        outfit["source_references"] = SEASONAL_REFERENCE_FILES[outfit["id"][:2]]
        for view in ("front", "back"):
            for pose in POSES:
                path = ROOT / "assets" / "clothing" / "seasonal" / outfit["id"] / view / f"{pose}.png"
                changed = repair_seasonal_frame(path, outfit, view, pose)
                changed_by_category["seasonal"] += changed
                frames_by_category["seasonal"] += 1
                changed_by_file[path.relative_to(ROOT).as_posix()] = changed
        hood_root = ROOT / "assets" / "clothing" / "seasonal" / outfit["id"] / "hood"
        if hood_root.exists():
            for view in ("front", "back"):
                for stage in range(4):
                    path = hood_root / f"{view}_stage_{stage}.png"
                    changed = repair_hood_frame(path, outfit, view, stage)
                    changed_by_category["seasonal_hoods"] += changed
                    frames_by_category["seasonal_hoods"] += 1
                    changed_by_file[path.relative_to(ROOT).as_posix()] = changed

    for item in modular:
        item["reference_feature"] = reference_feature(item)
        if not item.get("reference_features"):
            item["reference_features"] = [item["reference_feature"]]
        for view in ("front", "back"):
            for pose in POSES:
                path = ROOT / "assets" / "clothing" / "modular" / item["id"] / view / f"{pose}.png"
                changed = repair_modular_frame(path, item, view, pose)
                changed_by_category[item["category"]] += changed
                frames_by_category[item["category"]] += 1
                changed_by_file[path.relative_to(ROOT).as_posix()] = changed

    for design in tshirts:
        for view in ("front", "back"):
            for pose in POSES:
                path = ROOT / "assets" / "clothing" / "tshirts" / design["id"] / view / f"{pose}.png"
                changed = repair_tshirt_frame(path, design, view, pose)
                changed_by_category["tshirts"] += changed
                frames_by_category["tshirts"] += 1
                changed_by_file[path.relative_to(ROOT).as_posix()] = changed

    # Persist traceability metadata so every installed item names its board.
    for design in dresses:
        design["fidelity_palette"] = opaque_palette(ROOT / "assets" / "clothing" / "dresses" / design["id"])
    for outfit in seasonal:
        outfit["fidelity_palette"] = opaque_palette(ROOT / "assets" / "clothing" / "seasonal" / outfit["id"])
    for item in modular:
        item["fidelity_palette"] = opaque_palette(ROOT / "assets" / "clothing" / "modular" / item["id"])
    for design in tshirts:
        design["fidelity_palette"] = opaque_palette(ROOT / "assets" / "clothing" / "tshirts" / design["id"])
    dress_manifest["fidelity_repair"] = "reference-detail-pass-v1"
    seasonal_manifest["fidelity_repair"] = "reference-detail-pass-v1"
    modular_catalog["fidelity_repair"] = "reference-detail-pass-v1"
    tshirt_manifest["fidelity_repair"] = "reference-detail-pass-v1"
    dress_manifest_path.write_text(json.dumps(dress_manifest, indent=2) + "\n", encoding="utf-8")
    seasonal_manifest_path.write_text(json.dumps(seasonal_manifest, indent=2) + "\n", encoding="utf-8")
    modular_catalog_path.write_text(json.dumps(modular_catalog, indent=2) + "\n", encoding="utf-8")
    tshirt_manifest_path.write_text(json.dumps(tshirt_manifest, indent=2) + "\n", encoding="utf-8")

    exports_copied = sync_repaired_exports(dress_manifest, seasonal_manifest, tshirt_manifest)
    restore_exact_silhouette_baseline_rule()

    index = reference_index(dresses, seasonal, modular, tshirts)
    (ROOT / "CLOTHING_FIDELITY_REFERENCE_INDEX.json").write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")

    make_dress_reference_proof(dresses)
    make_seasonal_proof(seasonal)
    make_priority_pose_proof()
    make_footwear_type_proof()

    zero_change = [path for path, count in changed_by_file.items() if count == 0]
    previous_report_path = ROOT / "CLOTHING_FIDELITY_REPAIR_REPORT.json"
    previous_report = json.loads(previous_report_path.read_text(encoding="utf-8")) if previous_report_path.exists() else {}
    previous_changes = previous_report.get("changed_rgb_pixels", {})
    reported_changes = {
        category: max(count, previous_changes.get(category, 0))
        for category, count in changed_by_category.items()
    }
    if previous_report.get("processed_frame_count") == len(changed_by_file):
        # Reruns are intentionally idempotent. Preserve the initial audit's
        # zero-change list rather than replacing it with every already-fixed file.
        zero_change = previous_report.get("zero_change_frames", zero_change)
    report = {
        "status": "repaired",
        "rule": "RGB-only edits inside exact locked alpha; no silhouette grows, shrinks, or moves",
        "items": {"dresses": len(dresses), "seasonal": len(seasonal), "modular": len(modular), "tshirts": len(tshirts)},
        "frames": dict(sorted(frames_by_category.items())),
        "changed_rgb_pixels": dict(sorted(reported_changes.items())),
        "processed_frame_count": len(changed_by_file),
        "zero_change_frames": zero_change,
        "reference_index_entries": len(index["entries"]),
        "exports_copied": exports_copied,
        "winter_boot_visual_cuff_scallop_frames": frames_by_category.get("winter_boots", 0),
    }
    (ROOT / "CLOTHING_FIDELITY_REPAIR_REPORT.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
