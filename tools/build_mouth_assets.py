from __future__ import annotations

import importlib.util
from pathlib import Path

from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = PROJECT_ROOT / "assets" / "mouths" / "source"
OUTPUT_DIR = PROJECT_ROOT / "assets" / "mouths"
FRAMES_DIR = OUTPUT_DIR / "frames"
PREVIEWS_DIR = PROJECT_ROOT / "previews"

SOURCE_38 = SOURCE_DIR / "image38_reference.png"
SOURCE_39 = SOURCE_DIR / "image39_side_pieces_removed_reference.png"

FRAME_WIDTH = 24
FRAME_HEIGHT = 12
ATLAS_COLUMNS = 4
ATLAS_ROWS = 7
DISPLAY_SCALE = 10
MOUTH_COUNT = 27

# Locked crop positions from the two approved four-column mouth sheets after
# one nearest-neighbor 10% reduction. No mouth pixels are redrawn.
SHEET_38_X = (22, 50, 78, 107)
SHEET_38_Y = (17, 40, 62, 82)
SHEET_39_X = (20, 48, 78, 109)
SHEET_39_Y = (39, 58, 78)

# The accepted corrected second sheet contains a natural four-step progression:
# closed, half-open, wide-open, half-open.
BABBLE_FRAME_NUMBERS = (18, 19, 20, 19)

# Mouth 23 is the approved placement reference. Every expression is centered
# on the same x position and begins on the same top row as Mouth 23. The target
# sizes preserve the supplied expression shapes while keeping them inside both
# the Human and Elf toddler jaws.
MOUTH_TARGET_SIZES = {
    1: (10, 4),
    2: (10, 4),
    3: (10, 5),
    4: (10, 5),
    5: (9, 3),
    6: (9, 3),
    7: (8, 6),
    8: (10, 5),
    9: (9, 3),
    10: (9, 3),
    11: (8, 5),
    12: (10, 5),
    13: (9, 3),
    14: (9, 3),
    15: (9, 3),
    16: (10, 4),
    17: (8, 3),
    18: (8, 3),
    19: (8, 4),
    20: (9, 5),
    21: (8, 4),
    22: (8, 2),
    23: (6, 3),
    24: (10, 6),
    25: (8, 4),
    26: (7, 2),
    27: (8, 2),
}
MOUTH_REFERENCE_TOP = 3


def nearest_tenth(image: Image.Image) -> Image.Image:
    return image.resize(
        (round(image.width / 10), round(image.height / 10)),
        Image.Resampling.NEAREST,
    )


def extract_frames(
    sheet: Image.Image,
    x_positions: tuple[int, ...],
    y_positions: tuple[int, ...],
) -> list[Image.Image]:
    frames: list[Image.Image] = []
    for y in y_positions:
        for x in x_positions:
            frame = sheet.crop(
                (x, y, x + FRAME_WIDTH, y + FRAME_HEIGHT)
            )
            frames.append(frame)
    return frames


def normalize_all_mouth_frames(
    frames: list[Image.Image],
) -> list[Image.Image]:
    corrected: list[Image.Image] = []
    for frame_number, source in enumerate(frames, start=1):
        target_size = MOUTH_TARGET_SIZES[frame_number]
        bounds = source.getchannel("A").getbbox()
        if bounds is None:
            raise ValueError(f"Mouth {frame_number:02d} is empty")

        cropped = source.crop(bounds)
        resized = cropped.resize(target_size, Image.Resampling.NEAREST)
        resized_pixels = resized.load()
        for y in range(resized.height):
            for x in range(resized.width):
                red, green, blue, alpha = resized_pixels[x, y]
                if alpha < 64:
                    resized_pixels[x, y] = (0, 0, 0, 0)
                else:
                    resized_pixels[x, y] = (red, green, blue, 255)
        cleaned_bounds = resized.getchannel("A").getbbox()
        if cleaned_bounds is None:
            raise ValueError(
                f"Mouth {frame_number:02d} vanished while resizing"
            )
        resized = resized.crop(cleaned_bounds)

        centered = Image.new(
            "RGBA",
            (FRAME_WIDTH, FRAME_HEIGHT),
            (0, 0, 0, 0),
        )
        left = round((FRAME_WIDTH - resized.width) / 2)
        centered.alpha_composite(
            resized,
            (left, MOUTH_REFERENCE_TOP),
        )
        corrected.append(centered)
    return corrected


def build_atlas(frames: list[Image.Image]) -> Image.Image:
    atlas = Image.new(
        "RGBA",
        (ATLAS_COLUMNS * FRAME_WIDTH, ATLAS_ROWS * FRAME_HEIGHT),
        (0, 0, 0, 0),
    )
    for index, frame in enumerate(frames):
        atlas.alpha_composite(
            frame,
            (
                (index % ATLAS_COLUMNS) * FRAME_WIDTH,
                (index // ATLAS_COLUMNS) * FRAME_HEIGHT,
            ),
        )
    return atlas


def save_frames(frames: list[Image.Image]) -> None:
    FRAMES_DIR.mkdir(parents=True, exist_ok=True)
    for number, frame in enumerate(frames, start=1):
        frame.save(FRAMES_DIR / f"mouth_{number:02d}.png")


def sprite_frames_resource() -> str:
    lines = [
        (
            "[gd_resource type=\"SpriteFrames\" "
            f"load_steps={MOUTH_COUNT + 2} format=3]"
        ),
        "",
        (
            "[ext_resource type=\"Texture2D\" "
            "path=\"res://assets/mouths/mouth_atlas_27.png\" id=\"1_atlas\"]"
        ),
        "",
    ]

    for index in range(MOUTH_COUNT):
        column = index % ATLAS_COLUMNS
        row = index // ATLAS_COLUMNS
        lines.extend(
            [
                (
                    f"[sub_resource type=\"AtlasTexture\" "
                    f"id=\"AtlasTexture_mouth_{index + 1:02d}\"]"
                ),
                'atlas = ExtResource("1_atlas")',
                (
                    f"region = Rect2({column * FRAME_WIDTH}, "
                    f"{row * FRAME_HEIGHT}, {FRAME_WIDTH}, {FRAME_HEIGHT})"
                ),
                "filter_clip = true",
                "",
            ]
        )

    expression_frames = []
    for number in range(1, MOUTH_COUNT + 1):
        expression_frames.append(
            "{\n"
            '"duration": 1.0,\n'
            f'"texture": SubResource("AtlasTexture_mouth_{number:02d}")\n'
            "}"
        )

    babble_frames = []
    for number in BABBLE_FRAME_NUMBERS:
        babble_frames.append(
            "{\n"
            '"duration": 1.0,\n'
            f'"texture": SubResource("AtlasTexture_mouth_{number:02d}")\n'
            "}"
        )

    lines.extend(
        [
            "[resource]",
            "animations = [{",
            f'"frames": [{", ".join(babble_frames)}],',
            '"loop": true,',
            '"name": &"babble",',
            '"speed": 8.0',
            "}, {",
            f'"frames": [{", ".join(expression_frames)}],',
            '"loop": false,',
            '"name": &"expressions",',
            '"speed": 1.0',
            "}]",
            "",
        ]
    )
    return "\n".join(lines)


def checkerboard(size: tuple[int, int], tile: int) -> Image.Image:
    checker = Image.new("RGBA", size, (226, 229, 232, 255))
    draw = ImageDraw.Draw(checker)
    for y in range(0, size[1], tile):
        for x in range(0, size[0], tile):
            if (x // tile + y // tile) % 2:
                draw.rectangle(
                    (
                        x,
                        y,
                        min(x + tile - 1, size[0] - 1),
                        min(y + tile - 1, size[1] - 1),
                    ),
                    fill=(188, 193, 198, 255),
                )
    return checker


def save_atlas_preview(atlas: Image.Image) -> None:
    enlarged = atlas.resize(
        (
            atlas.width * DISPLAY_SCALE,
            atlas.height * DISPLAY_SCALE,
        ),
        Image.Resampling.NEAREST,
    )
    preview = checkerboard(enlarged.size, 20)
    preview.alpha_composite(enlarged)
    preview.convert("RGB").save(
        PREVIEWS_DIR / "mouth_atlas_all_27_approved.png"
    )


def load_eye_builder():
    path = PROJECT_ROOT / "tools" / "build_eye_blink_atlas.py"
    spec = importlib.util.spec_from_file_location("eye_builder", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def render_character_with_mouth(
    eye_builder,
    eye_atlas: Image.Image,
    mouth: Image.Image,
) -> Image.Image:
    character = eye_builder.render_character_frame(
        eye_atlas,
        sequence_column=0,
        skin_tone=(169, 104, 66),
    )
    character.alpha_composite(mouth, (21, 18))
    return character


def save_character_grid(frames: list[Image.Image]) -> None:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    scale = 4
    columns = 7
    rows = 4
    cell_width = 64 * scale
    cell_height = 64 * scale + 28
    gap = 8
    preview = Image.new(
        "RGBA",
        (
            columns * cell_width + (columns - 1) * gap,
            rows * cell_height + (rows - 1) * gap,
        ),
        (25, 38, 54, 255),
    )
    draw = ImageDraw.Draw(preview)

    for index, mouth in enumerate(frames):
        row = index // columns
        column = index % columns
        x = column * (cell_width + gap)
        y = row * (cell_height + gap)
        character = render_character_with_mouth(
            eye_builder,
            eye_atlas,
            mouth,
        )
        enlarged = character.resize(
            (64 * scale, 64 * scale),
            Image.Resampling.NEAREST,
        )
        preview.alpha_composite(enlarged, (x, y))
        label = f"MOUTH {index + 1:02d}"
        label_box = draw.textbbox((0, 0), label)
        label_width = label_box[2] - label_box[0]
        draw.text(
            (
                x + (cell_width - label_width) // 2,
                y + 64 * scale + 6,
            ),
            label,
            fill=(229, 246, 250, 255),
        )

    preview.convert("RGB").save(
        PREVIEWS_DIR / "all_27_mouths_on_toddler.png"
    )


def save_babble_preview(frames: list[Image.Image]) -> None:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    scale = 6
    sequence = [
        frames[number - 1] for number in BABBLE_FRAME_NUMBERS
    ]
    rendered = [
        render_character_with_mouth(eye_builder, eye_atlas, mouth).resize(
            (64 * scale, 64 * scale),
            Image.Resampling.NEAREST,
        )
        for mouth in sequence
    ]

    strip = Image.new(
        "RGBA",
        (len(rendered) * 64 * scale, 64 * scale),
        (25, 38, 54, 255),
    )
    for index, frame in enumerate(rendered):
        strip.alpha_composite(frame, (index * 64 * scale, 0))
    strip.convert("RGB").save(
        PREVIEWS_DIR / "toddler_babble_cycle_frames.png"
    )

    rendered[0].save(
        PREVIEWS_DIR / "toddler_babble_cycle.gif",
        save_all=True,
        append_images=rendered[1:],
        duration=(220, 110, 160, 110),
        loop=0,
        disposal=2,
    )


def validate_frames(frames: list[Image.Image]) -> None:
    if len(frames) != MOUTH_COUNT:
        raise ValueError(
            f"Expected {MOUTH_COUNT} mouth frames, got {len(frames)}"
        )
    for number, frame in enumerate(frames, start=1):
        if frame.size != (FRAME_WIDTH, FRAME_HEIGHT):
            raise ValueError(
                f"Mouth {number:02d} is {frame.size}, "
                f"expected {(FRAME_WIDTH, FRAME_HEIGHT)}"
            )
        alpha = frame.getchannel("A")
        if alpha.getbbox() is None:
            raise ValueError(f"Mouth {number:02d} is empty")


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    PREVIEWS_DIR.mkdir(parents=True, exist_ok=True)

    sheet_38 = nearest_tenth(Image.open(SOURCE_38).convert("RGBA"))
    sheet_39 = nearest_tenth(Image.open(SOURCE_39).convert("RGBA"))
    sheet_38.save(OUTPUT_DIR / "image38_game_scale.png")
    sheet_39.save(OUTPUT_DIR / "image39_side_pieces_removed_game_scale.png")

    frames = extract_frames(sheet_38, SHEET_38_X, SHEET_38_Y)
    frames += extract_frames(sheet_39, SHEET_39_X, SHEET_39_Y)
    frames = frames[:MOUTH_COUNT]
    frames = normalize_all_mouth_frames(frames)
    validate_frames(frames)
    save_frames(frames)

    atlas = build_atlas(frames)
    atlas.save(OUTPUT_DIR / "mouth_atlas_27.png")
    (OUTPUT_DIR / "mouth_frames.tres").write_text(
        sprite_frames_resource(),
        encoding="utf-8",
    )

    save_atlas_preview(atlas)
    save_character_grid(frames)
    save_babble_preview(frames)

    print("Created 27 approved mouth frames and the four-frame babble cycle.")


if __name__ == "__main__":
    main()
