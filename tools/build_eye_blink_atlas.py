from pathlib import Path

from PIL import Image


PROJECT_ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = PROJECT_ROOT / "assets" / "eyes" / "source"
OUTPUT_PATH = PROJECT_ROOT / "assets" / "eyes" / "image_24be5e.png"
DETAILS_OUTPUT_PATH = PROJECT_ROOT / "assets" / "eyes" / "image_24be5e_details.png"
SKIN_MASK_OUTPUT_PATH = PROJECT_ROOT / "assets" / "eyes" / "image_24be5e_skin_mask.png"
PREVIEW_PATH = PROJECT_ROOT / "previews" / "eyes_blink_atlas_preview.png"
CHARACTER_PREVIEW_PATH = (
    PROJECT_ROOT / "previews" / "toddler_eyes_blink_skin_match_preview.png"
)
BLINK_GIF_PATH = PROJECT_ROOT / "previews" / "toddler_eyes_blink.gif"

EYE_COLORS = (
    "blue",
    "brown",
    "dark_brown",
    "green",
    "hazel",
)

FRAME_WIDTH = 16
FRAME_HEIGHT = 8
EYE_DISPLAY_SCALE = 1.5

# Exact crops from the approved 64x43 game sheet.
# The open and half-closed eye pixels are copied without resampling.
WIDE_OPEN_BOX = (22, 6, 27, 10)
HALF_CLOSED_BOX = (13, 32, 18, 35)


def make_eye_pair(single_eye: Image.Image) -> Image.Image:
    pair = Image.new("RGBA", (FRAME_WIDTH, FRAME_HEIGHT), (0, 0, 0, 0))
    y = (FRAME_HEIGHT - single_eye.height) // 2
    pair.alpha_composite(single_eye, (1, y))
    pair.alpha_composite(
        single_eye.transpose(Image.Transpose.FLIP_LEFT_RIGHT),
        (FRAME_WIDTH - single_eye.width - 1, y),
    )
    return pair


def make_fully_closed(half_closed: Image.Image) -> Image.Image:
    # Keep the approved eyelid/shadow and outline rows, then remove the iris row.
    # This creates the one missing fully-closed blink pose without redrawing the eye.
    return half_closed.crop((0, 0, half_closed.width, 2))


def build_atlas() -> Image.Image:
    atlas = Image.new(
        "RGBA",
        (FRAME_WIDTH * 5, FRAME_HEIGHT * len(EYE_COLORS)),
        (0, 0, 0, 0),
    )

    for row, color_name in enumerate(EYE_COLORS):
        source_path = SOURCE_DIR / f"eyes_{color_name}_64x43.png"
        source = Image.open(source_path).convert("RGBA")
        if source.size != (64, 43):
            raise ValueError(f"{source_path.name} must remain 64x43, got {source.size}")

        wide_open = source.crop(WIDE_OPEN_BOX)
        half_closed = source.crop(HALF_CLOSED_BOX)
        fully_closed = make_fully_closed(half_closed)

        sequence = (
            make_eye_pair(wide_open),
            make_eye_pair(half_closed),
            make_eye_pair(fully_closed),
            make_eye_pair(half_closed),
            make_eye_pair(wide_open),
        )
        for column, frame in enumerate(sequence):
            atlas.alpha_composite(
                frame,
                (column * FRAME_WIDTH, row * FRAME_HEIGHT),
            )

    return atlas


def save_preview(atlas: Image.Image) -> None:
    scale = 12
    enlarged = atlas.resize(
        (atlas.width * scale, atlas.height * scale),
        Image.Resampling.NEAREST,
    )
    checker = Image.new("RGBA", enlarged.size, (228, 228, 228, 255))
    tile = 12
    for y in range(0, checker.height, tile):
        for x in range(0, checker.width, tile):
            if (x // tile + y // tile) % 2:
                checker.paste(
                    (190, 190, 190, 255),
                    (x, y, min(x + tile, checker.width), min(y + tile, checker.height)),
                )
    checker.alpha_composite(enlarged)
    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    checker.convert("RGB").save(PREVIEW_PATH)


def split_skin_layer(atlas: Image.Image) -> tuple[Image.Image, Image.Image]:
    details = atlas.copy()
    skin_mask = Image.new("RGBA", atlas.size, (0, 0, 0, 0))
    detail_pixels = details.load()
    mask_pixels = skin_mask.load()

    for y in range(atlas.height):
        local_y = y % FRAME_HEIGHT
        for x in range(atlas.width):
            red, green, blue, alpha = detail_pixels[x, y]
            if alpha == 0 or local_y >= FRAME_HEIGHT // 2:
                continue
            brightest = max(red, green, blue) / 255.0
            darkest = min(red, green, blue) / 255.0
            saturation = brightest - darkest
            luminance = (
                0.299 * red / 255.0
                + 0.587 * green / 255.0
                + 0.114 * blue / 255.0
            )
            if saturation < 0.055 and 0.18 < luminance < 0.74:
                normalized = max(0.0, min(1.0, (luminance - 0.18) / 0.56))
                smooth = normalized * normalized * (3.0 - 2.0 * normalized)
                multiplier = 0.55 + (1.15 - 0.55) * smooth
                mask_value = min(255, round(255 * multiplier))
                mask_pixels[x, y] = (
                    mask_value,
                    mask_value,
                    mask_value,
                    alpha,
                )
                detail_pixels[x, y] = (0, 0, 0, 0)

    return details, skin_mask


def multiply_tint(image: Image.Image, tint: tuple[int, int, int]) -> Image.Image:
    output = Image.new("RGBA", image.size, (0, 0, 0, 0))
    source_pixels = image.load()
    output_pixels = output.load()
    for y in range(image.height):
        for x in range(image.width):
            red, green, blue, alpha = source_pixels[x, y]
            output_pixels[x, y] = (
                red * tint[0] // 255,
                green * tint[1] // 255,
                blue * tint[2] // 255,
                alpha,
            )
    return output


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


def render_character_frame(
    atlas: Image.Image,
    sequence_column: int,
    skin_tone: tuple[int, int, int],
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    body_path = (
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    )
    body = multiply_tint(Image.open(body_path).convert("RGBA"), skin_tone)
    canvas.alpha_composite(body)

    part_dir = PROJECT_ROOT / "assets" / "body_parts"
    ear_left = Image.open(part_dir / "02_ear_small_left.png").convert("RGBA")
    ear_right = Image.open(part_dir / "03_ear_small_right.png").convert("RGBA")
    head = Image.open(part_dir / "01_head_round_human.png").convert("RGBA")

    ear_left = multiply_tint(
        ear_left.resize((7, 10), Image.Resampling.NEAREST),
        skin_tone,
    )
    ear_right = multiply_tint(
        ear_right.resize((7, 10), Image.Resampling.NEAREST),
        skin_tone,
    )
    head = multiply_tint(
        head.resize((29, 41), Image.Resampling.NEAREST),
        skin_tone,
    )

    # Scene-space centers translated into the 64x64 preview canvas.
    paste_centered(canvas, ear_left, (18.1, 15.0))
    paste_centered(canvas, ear_right, (47.0, 15.0))
    paste_centered(canvas, head, (32.5, 13.5))

    details_atlas, skin_mask_atlas = split_skin_layer(atlas)
    crop_box = (
        sequence_column * FRAME_WIDTH,
        0,
        (sequence_column + 1) * FRAME_WIDTH,
        FRAME_HEIGHT,
    )
    eye_details = details_atlas.crop(crop_box)
    eye_skin = multiply_tint(skin_mask_atlas.crop(crop_box), skin_tone)
    eye_frame = Image.new("RGBA", (FRAME_WIDTH, FRAME_HEIGHT), (0, 0, 0, 0))
    eye_frame.alpha_composite(eye_skin)
    eye_frame.alpha_composite(eye_details)
    eye_frame = eye_frame.resize(
        (
            round(FRAME_WIDTH * EYE_DISPLAY_SCALE),
            round(FRAME_HEIGHT * EYE_DISPLAY_SCALE),
        ),
        Image.Resampling.NEAREST,
    )
    paste_centered(canvas, eye_frame, (32.5, 15.0))
    return canvas


def save_character_preview(atlas: Image.Image) -> None:
    skin_tones = (
        (51, 51, 51),
        (169, 104, 66),
        (255, 244, 230),
    )
    frames = [
        [render_character_frame(atlas, column, tone) for column in range(5)]
        for tone in skin_tones
    ]

    scale = 4
    gap = 10
    width = 5 * 64 * scale + 4 * gap
    height = 3 * 64 * scale + 2 * gap
    preview = Image.new("RGBA", (width, height), (204, 208, 212, 255))
    for row, tone_frames in enumerate(frames):
        for column, frame in enumerate(tone_frames):
            enlarged = frame.resize(
                (64 * scale, 64 * scale),
                Image.Resampling.NEAREST,
            )
            preview.alpha_composite(
                enlarged,
                (
                    column * (64 * scale + gap),
                    row * (64 * scale + gap),
                ),
            )
    preview.convert("RGB").save(CHARACTER_PREVIEW_PATH)

    gif_frames = [
        render_character_frame(atlas, column, skin_tones[0]).resize(
            (384, 384),
            Image.Resampling.NEAREST,
        )
        for column in range(5)
    ]
    gif_frames[0].save(
        BLINK_GIF_PATH,
        save_all=True,
        append_images=gif_frames[1:],
        duration=(700, 85, 85, 85, 700),
        loop=0,
        disposal=2,
        transparency=0,
    )


def main() -> None:
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    atlas = build_atlas()
    details, skin_mask = split_skin_layer(atlas)
    atlas.save(OUTPUT_PATH)
    details.save(DETAILS_OUTPUT_PATH)
    skin_mask.save(SKIN_MASK_OUTPUT_PATH)
    save_preview(atlas)
    save_character_preview(atlas)
    print(f"Created {OUTPUT_PATH.relative_to(PROJECT_ROOT)}: {atlas.size[0]}x{atlas.size[1]}")


if __name__ == "__main__":
    main()
