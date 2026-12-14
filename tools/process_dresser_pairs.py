#!/usr/bin/env python3
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "furniture" / "toddler_dressers"
SOURCE = OUT / "source_pairs"
PREVIEW = OUT / "previews"
CANVAS = (192, 192)
MARGIN = 8

PAIRS = {
    "classic_wood": ROOT.parents[2] / "generated_images" / "exec-7b717d53-053e-480f-bde7-e05a74a28e5b.png",
    "white": ROOT.parents[2] / "generated_images" / "exec-255117a7-bbe8-44fe-8909-83cb7bd3b948.png",
    "cubby_bins": ROOT.parents[2] / "generated_images" / "exec-9e55a61a-7ce1-4446-99fe-586f81fb3cbf.png",
    "cute_bear": ROOT.parents[2] / "generated_images" / "exec-7dc5abf1-62d0-40c3-a3a9-5c0229e6957a.png",
}


def remove_connected_light_background(image: Image.Image) -> Image.Image:
    rgba = np.asarray(image.convert("RGBA")).copy()
    rgb = rgba[:, :, :3].astype(np.float32) / 255.0
    maximum = rgb.max(axis=2)
    minimum = rgb.min(axis=2)
    saturation = (maximum - minimum) / np.maximum(maximum, 1e-6)
    candidate = (maximum > 0.78) & (saturation < 0.12)
    height, width = candidate.shape
    visited = np.zeros((height, width), dtype=bool)
    queue: deque[tuple[int, int]] = deque()

    for x in range(width):
        for y in (0, height - 1):
            if candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                queue.append((x, y))
    for y in range(height):
        for x in (0, width - 1):
            if candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                queue.append((x, y))

    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < width and 0 <= ny < height and candidate[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                queue.append((nx, ny))

    rgba[visited, 3] = 0
    return Image.fromarray(rgba, "RGBA")


def opaque_bounds(image: Image.Image) -> tuple[int, int, int, int]:
    alpha = np.asarray(image.getchannel("A"))
    ys, xs = np.where(alpha > 8)
    if not len(xs):
        raise RuntimeError("No opaque dresser pixels found")
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def process_pair(name: str, path: Path) -> dict[str, Image.Image]:
    raw = Image.open(path).convert("RGBA")
    SOURCE.mkdir(parents=True, exist_ok=True)
    raw.save(SOURCE / f"{name}_generated_pair.png")
    midpoint = raw.width // 2
    halves = {
        "closed": raw.crop((0, 0, midpoint, raw.height)),
        "open": raw.crop((midpoint, 0, raw.width, raw.height)),
    }
    cleaned = {state: remove_connected_light_background(half) for state, half in halves.items()}
    bounds = {state: opaque_bounds(image) for state, image in cleaned.items()}
    sizes = {
        state: (box[2] - box[0], box[3] - box[1])
        for state, box in bounds.items()
    }
    scale = min(
        (CANVAS[0] - MARGIN * 2) / max(size[0] for size in sizes.values()),
        (CANVAS[1] - MARGIN * 2) / max(size[1] for size in sizes.values()),
    )
    result: dict[str, Image.Image] = {}
    for state, image in cleaned.items():
        cropped = image.crop(bounds[state])
        resized = cropped.resize(
            (max(1, round(cropped.width * scale)), max(1, round(cropped.height * scale))),
            Image.Resampling.NEAREST,
        )
        canvas = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
        x = (CANVAS[0] - resized.width) // 2
        y = CANVAS[1] - MARGIN - resized.height
        canvas.alpha_composite(resized, (x, y))
        output_path = OUT / f"dresser_{name}_{state}.png"
        canvas.save(output_path)
        result[state] = canvas
    return result


def build_preview(all_pairs: dict[str, dict[str, Image.Image]]) -> None:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = 224, 232
    proof = Image.new("RGB", (cell_w * 2, cell_h * len(all_pairs)), (10, 20, 32))
    draw = ImageDraw.Draw(proof)
    font = ImageFont.load_default()
    for row, (name, states) in enumerate(all_pairs.items()):
        for col, state in enumerate(("closed", "open")):
            sprite = states[state]
            x = col * cell_w + (cell_w - sprite.width) // 2
            y = row * cell_h + 24
            proof.paste(sprite, (x, y), sprite)
            label = f"{name.replace('_', ' ').title()} - {state.title()}"
            draw.text((col * cell_w + 8, row * cell_h + 7), label, fill=(210, 240, 255), font=font)
    proof.save(PREVIEW / "toddler_dresser_states_proof.png")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    all_pairs = {name: process_pair(name, path) for name, path in PAIRS.items()}
    build_preview(all_pairs)
    print(f"Created {len(all_pairs) * 2} dresser state sprites in {OUT}")


if __name__ == "__main__":
    main()
