from __future__ import annotations

import importlib.util
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parents[1]
OUTPUT_PATH = (
    PROJECT_ROOT
    / "previews"
    / "mouth_test_room_all_mouths_fixed.png"
)
WIDTH = 1280
HEIGHT = 720


def load_eye_builder():
    path = PROJECT_ROOT / "tools" / "build_eye_blink_atlas.py"
    spec = importlib.util.spec_from_file_location("eye_builder", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def font(size: int, bold: bool = False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    path = Path("/usr/share/fonts/truetype/dejavu") / name
    if path.exists():
        return ImageFont.truetype(str(path), size)
    return ImageFont.load_default()


def centered_text(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    text: str,
    text_font,
    fill: tuple[int, int, int, int],
) -> None:
    left, top, right, bottom = box
    bounds = draw.textbbox((0, 0), text, font=text_font)
    text_width = bounds[2] - bounds[0]
    text_height = bounds[3] - bounds[1]
    draw.text(
        (
            left + (right - left - text_width) / 2,
            top + (bottom - top - text_height) / 2 - bounds[1],
        ),
        text,
        font=text_font,
        fill=fill,
    )


def draw_button(
    draw: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    label: str,
) -> None:
    draw.rounded_rectangle(
        box,
        radius=8,
        fill=(18, 60, 82, 255),
        outline=(36, 190, 210, 255),
        width=2,
    )
    centered_text(
        draw,
        box,
        label,
        font(17, bold=True),
        (238, 252, 255, 255),
    )


def render_character() -> Image.Image:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    skin_tone = (169, 104, 66)
    character = eye_builder.render_character_frame(
        eye_atlas,
        sequence_column=0,
        skin_tone=skin_tone,
    )
    mouth_skin = Image.open(
        PROJECT_ROOT
        / "assets"
        / "mouths"
        / "skin_frames"
        / "mouth_skin_23.png"
    ).convert("RGBA")
    mouth_details = Image.open(
        PROJECT_ROOT
        / "assets"
        / "mouths"
        / "detail_frames"
        / "mouth_detail_23.png"
    ).convert("RGBA")

    tinted_skin = Image.new("RGBA", mouth_skin.size, (0, 0, 0, 0))
    source_pixels = mouth_skin.load()
    tinted_pixels = tinted_skin.load()
    for y in range(mouth_skin.height):
        for x in range(mouth_skin.width):
            red, green, blue, alpha = source_pixels[x, y]
            tinted_pixels[x, y] = (
                red * skin_tone[0] // 255,
                green * skin_tone[1] // 255,
                blue * skin_tone[2] // 255,
                alpha,
            )

    character.alpha_composite(tinted_skin, (21, 18))
    character.alpha_composite(mouth_details, (21, 18))
    return character.resize((384, 384), Image.Resampling.NEAREST)


def main() -> None:
    preview = Image.new("RGBA", (WIDTH, HEIGHT), (8, 18, 32, 255))
    draw = ImageDraw.Draw(preview)

    draw.polygon(
        [(320, 585), (960, 585), (1080, 720), (200, 720)],
        fill=(20, 189, 209, 23),
    )
    draw.rounded_rectangle(
        (20, 532, 1260, 706),
        radius=12,
        fill=(5, 11, 20, 235),
        outline=(21, 93, 112, 255),
        width=2,
    )

    title_font = font(36, bold=True)
    title_box = (40, 24, 1240, 82)
    centered_text(
        draw,
        title_box,
        "TODDLER MOUTH TEST ROOM",
        title_font,
        (248, 253, 255, 255),
    )
    centered_text(
        draw,
        (40, 83, 1240, 132),
        (
            "PREVIOUS: N   •   NEXT: M   •   BABBLE: SPACE   •   "
            "MOVE: WASD / ARROWS   •   BLINK: B   •   FALL: F"
        ),
        font(17),
        (176, 235, 245, 255),
    )

    character = render_character()
    preview.alpha_composite(character, (448, 138))

    draw.text(
        (48, 546),
        "MOUTH 23 / 27",
        font=font(20, bold=True),
        fill=(248, 253, 255, 255),
    )
    draw_button(draw, (40, 582, 164, 630), "PREVIOUS")
    draw_button(draw, (170, 582, 276, 630), "NEXT")
    draw_button(draw, (282, 582, 460, 630), "START BABBLE")
    draw.text(
        (48, 650),
        "TALK LOOP: 18 → 19 → 20 → 19",
        font=font(16),
        fill=(176, 235, 245, 255),
    )

    draw.text(
        (520, 546),
        "SKIN TONE 4 / 6",
        font=font(18, bold=True),
        fill=(248, 253, 255, 255),
    )
    draw_button(draw, (510, 582, 710, 630), "CHANGE SKIN TONE")
    draw.text(
        (750, 546),
        "HEAD: HUMAN",
        font=font(18, bold=True),
        fill=(248, 253, 255, 255),
    )
    draw_button(draw, (740, 582, 920, 630), "HUMAN / ELF")
    draw_button(draw, (970, 582, 1240, 630), "BACK TO NEW LIFE")

    preview.convert("RGB").save(OUTPUT_PATH)
    print(f"Created {OUTPUT_PATH.relative_to(PROJECT_ROOT)}")


if __name__ == "__main__":
    main()
