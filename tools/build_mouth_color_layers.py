from __future__ import annotations

import importlib.util
from pathlib import Path

from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[1]
MOUTH_DIR = PROJECT_ROOT / "assets" / "mouths"
SOURCE_FRAMES_DIR = MOUTH_DIR / "frames"
SKIN_FRAMES_DIR = MOUTH_DIR / "skin_frames"
DETAIL_FRAMES_DIR = MOUTH_DIR / "detail_frames"
PREVIEWS_DIR = PROJECT_ROOT / "previews"

FRAME_WIDTH = 24
FRAME_HEIGHT = 12
ATLAS_COLUMNS = 4
ATLAS_ROWS = 7
MOUTH_COUNT = 27
BABBLE_FRAME_NUMBERS = (18, 19, 20, 19)

SKIN_ATLAS_PATH = MOUTH_DIR / "mouth_skin_atlas_27.png"
DETAIL_ATLAS_PATH = MOUTH_DIR / "mouth_detail_atlas_27.png"
SKIN_RESOURCE_PATH = MOUTH_DIR / "mouth_skin_frames.tres"
DETAIL_RESOURCE_PATH = MOUTH_DIR / "mouth_detail_frames.tres"

# Fixed mouth colors. Only the outer lip/skin mask is tinted by the character.
# The mouth opening, tongue, teeth, and outline never inherit skin tone.
OUTLINE = (52, 37, 40, 255)
MOUTH_CAVITY = (102, 31, 51, 255)
TONGUE = (211, 82, 111, 255)
TEETH = (247, 235, 220, 255)

SKIN_TONES = (
    (51, 51, 51),
    (255, 244, 230),
    (217, 160, 102),
    (169, 104, 66),
    (112, 69, 47),
    (63, 40, 31),
)

# These frames visibly contain an open mouth with a lower interior shape that
# reads as a tongue in the approved art.
TONGUE_FRAMES = {7, 11, 19, 20, 21, 24}


def luminance(pixel: tuple[int, int, int, int]) -> float:
    red, green, blue, _alpha = pixel
    return 0.299 * red + 0.587 * green + 0.114 * blue


def multiply_tint(
    image: Image.Image,
    tint: tuple[int, int, int],
) -> Image.Image:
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


def column_interior_bounds(
    frame: Image.Image,
) -> dict[int, tuple[int, int]]:
    bounds: dict[int, tuple[int, int]] = {}
    pixels = frame.load()
    for x in range(FRAME_WIDTH):
        opaque_y = [
            y
            for y in range(FRAME_HEIGHT)
            if pixels[x, y][3] >= 160
        ]
        if len(opaque_y) < 2:
            continue
        top = min(opaque_y)
        bottom = max(opaque_y)
        if bottom - top >= 2:
            bounds[x] = (top, bottom)

    # A real mouth opening spans several adjacent columns. Removing isolated
    # columns prevents side decorations from being mistaken for a cavity.
    keep: set[int] = set()
    run: list[int] = []
    for x in range(FRAME_WIDTH + 1):
        if x in bounds:
            run.append(x)
            continue
        if len(run) >= 3:
            keep.update(run)
        run = []
    return {x: bounds[x] for x in keep}


def is_cavity_position(
    x: int,
    y: int,
    bounds: dict[int, tuple[int, int]],
) -> bool:
    if x not in bounds:
        return False
    top, bottom = bounds[x]
    return top < y < bottom


def is_cavity_boundary(
    x: int,
    y: int,
    bounds: dict[int, tuple[int, int]],
) -> bool:
    if x not in bounds:
        return False
    top, bottom = bounds[x]
    if y == top or y == bottom:
        return True
    for neighbor_x in (x - 1, x + 1):
        if neighbor_x not in bounds:
            return True
        neighbor_top, neighbor_bottom = bounds[neighbor_x]
        if not (neighbor_top < y < neighbor_bottom):
            return True
    return False


def skin_mask_value(source_luminance: float) -> int:
    # Neutral grayscale is normalized into a tint mask. The main pixels reach
    # the exact selected skin tone; darker source pixels retain gentle shading.
    normalized = max(0.0, min(1.0, (source_luminance - 78.0) / 150.0))
    smooth = normalized * normalized * (3.0 - 2.0 * normalized)
    return round(178 + (255 - 178) * smooth)


def source_has_inner_teeth(
    source: Image.Image,
    bounds: dict[int, tuple[int, int]],
) -> bool:
    pixels = source.load()
    for x, (top, bottom) in bounds.items():
        for y in range(top + 1, bottom):
            red, green, blue, alpha = pixels[x, y]
            if alpha >= 96 and luminance((red, green, blue, alpha)) >= 178:
                return True
    return False


def add_tongue(
    details: Image.Image,
    bounds: dict[int, tuple[int, int]],
) -> None:
    pixels = details.load()
    columns = sorted(bounds)
    if len(columns) < 3:
        return
    first = columns[1]
    last = columns[-2]
    for x in range(first, last + 1):
        if x not in bounds:
            continue
        top, bottom = bounds[x]
        tongue_y = bottom - 1
        if top < tongue_y < bottom:
            pixels[x, tongue_y] = TONGUE


def add_two_baby_teeth(
    details: Image.Image,
    bounds: dict[int, tuple[int, int]],
) -> None:
    columns = [
        x
        for x, (top, bottom) in sorted(bounds.items())
        if bottom - top >= 2
    ]
    if len(columns) < 5:
        return

    center = (columns[0] + columns[-1]) / 2.0
    candidates = sorted(
        columns,
        key=lambda x: (abs(x - center), x),
    )
    chosen: list[int] = []
    for x in candidates:
        if all(abs(x - other) >= 2 for other in chosen):
            chosen.append(x)
        if len(chosen) == 2:
            break

    pixels = details.load()
    for x in sorted(chosen):
        top, bottom = bounds[x]
        tooth_y = top + 1
        if tooth_y < bottom:
            pixels[x, tooth_y] = TEETH


def split_frame(
    frame: Image.Image,
    frame_number: int,
) -> tuple[Image.Image, Image.Image]:
    source = frame.convert("RGBA")
    source_pixels = source.load()
    skin = Image.new("RGBA", source.size, (0, 0, 0, 0))
    details = Image.new("RGBA", source.size, (0, 0, 0, 0))
    skin_pixels = skin.load()
    detail_pixels = details.load()
    bounds = column_interior_bounds(source)
    has_teeth = source_has_inner_teeth(source, bounds)

    for y in range(FRAME_HEIGHT):
        for x in range(FRAME_WIDTH):
            pixel = source_pixels[x, y]
            red, green, blue, alpha = pixel
            value = luminance(pixel)
            inside = is_cavity_position(x, y, bounds)
            boundary = is_cavity_boundary(x, y, bounds)

            if inside:
                if alpha >= 96 and value < 66:
                    detail_pixels[x, y] = OUTLINE
                else:
                    detail_pixels[x, y] = MOUTH_CAVITY
                continue

            if alpha == 0:
                continue

            # The dark contour stays fixed. Every brighter exterior pixel is a
            # skin/lip pixel, including the bright grayscale highlights from
            # the reference sheet.
            if value < 102 or (boundary and value < 118):
                detail_pixels[x, y] = (*OUTLINE[:3], alpha)
                continue

            mask_value = skin_mask_value(value)
            skin_pixels[x, y] = (
                mask_value,
                mask_value,
                mask_value,
                alpha,
            )

    if frame_number in TONGUE_FRAMES:
        add_tongue(details, bounds)
    if has_teeth:
        add_two_baby_teeth(details, bounds)

    return skin, details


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


def save_frames(
    frames: list[Image.Image],
    directory: Path,
    prefix: str,
) -> None:
    directory.mkdir(parents=True, exist_ok=True)
    for number, frame in enumerate(frames, start=1):
        frame.save(directory / f"{prefix}_{number:02d}.png")


def sprite_frames_resource(texture_path: str) -> str:
    lines = [
        (
            '[gd_resource type="SpriteFrames" '
            f'load_steps={MOUTH_COUNT + 2} format=3]'
        ),
        "",
        (
            '[ext_resource type="Texture2D" '
            f'path="{texture_path}" id="1_atlas"]'
        ),
        "",
    ]
    for index in range(MOUTH_COUNT):
        column = index % ATLAS_COLUMNS
        row = index // ATLAS_COLUMNS
        lines.extend(
            [
                (
                    '[sub_resource type="AtlasTexture" '
                    f'id="AtlasTexture_mouth_{index + 1:02d}"]'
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

    def resource_frame(number: int) -> str:
        return (
            "{\n"
            '"duration": 1.0,\n'
            f'"texture": SubResource("AtlasTexture_mouth_{number:02d}")\n'
            "}"
        )

    expression_frames = [
        resource_frame(number) for number in range(1, MOUTH_COUNT + 1)
    ]
    babble_frames = [
        resource_frame(number) for number in BABBLE_FRAME_NUMBERS
    ]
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


def load_eye_builder():
    path = PROJECT_ROOT / "tools" / "build_eye_blink_atlas.py"
    spec = importlib.util.spec_from_file_location("eye_builder", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def render_character(
    eye_builder,
    eye_atlas: Image.Image,
    skin_frame: Image.Image,
    detail_frame: Image.Image,
    skin_tone: tuple[int, int, int],
) -> Image.Image:
    character = eye_builder.render_character_frame(
        eye_atlas,
        sequence_column=0,
        skin_tone=skin_tone,
    )
    character.alpha_composite(
        multiply_tint(skin_frame, skin_tone),
        (21, 18),
    )
    character.alpha_composite(detail_frame, (21, 18))
    return character


def save_character_grid(
    skin_frames: list[Image.Image],
    detail_frames: list[Image.Image],
) -> None:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    skin_tone = SKIN_TONES[3]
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

    for index, (skin_frame, detail_frame) in enumerate(
        zip(skin_frames, detail_frames)
    ):
        row = index // columns
        column = index % columns
        x = column * (cell_width + gap)
        y = row * (cell_height + gap)
        character = render_character(
            eye_builder,
            eye_atlas,
            skin_frame,
            detail_frame,
            skin_tone,
        )
        preview.alpha_composite(
            character.resize(
                (64 * scale, 64 * scale),
                Image.Resampling.NEAREST,
            ),
            (x, y),
        )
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
        PREVIEWS_DIR / "all_27_mouths_skin_and_pink_fixed.png"
    )


def save_skin_tone_proof(
    skin_frames: list[Image.Image],
    detail_frames: list[Image.Image],
) -> None:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    selected = (1, 7, 11, 19, 20, 24, 27)
    scale = 4
    gap = 8
    cell = 64 * scale
    label_height = 30
    preview = Image.new(
        "RGBA",
        (
            len(selected) * cell + (len(selected) - 1) * gap,
            len(SKIN_TONES) * (cell + label_height)
            + (len(SKIN_TONES) - 1) * gap,
        ),
        (25, 38, 54, 255),
    )
    draw = ImageDraw.Draw(preview)

    for row, skin_tone in enumerate(SKIN_TONES):
        y = row * (cell + label_height + gap)
        for column, number in enumerate(selected):
            x = column * (cell + gap)
            character = render_character(
                eye_builder,
                eye_atlas,
                skin_frames[number - 1],
                detail_frames[number - 1],
                skin_tone,
            ).resize((cell, cell), Image.Resampling.NEAREST)
            preview.alpha_composite(character, (x, y))
            label = f"TONE {row + 1} · MOUTH {number:02d}"
            label_box = draw.textbbox((0, 0), label)
            label_width = label_box[2] - label_box[0]
            draw.text(
                (
                    x + (cell - label_width) // 2,
                    y + cell + 6,
                ),
                label,
                fill=(229, 246, 250, 255),
            )

    preview.convert("RGB").save(
        PREVIEWS_DIR / "mouth_colors_all_skin_tones_proof.png"
    )


def save_babble_preview(
    skin_frames: list[Image.Image],
    detail_frames: list[Image.Image],
) -> None:
    eye_builder = load_eye_builder()
    eye_atlas = eye_builder.build_atlas()
    skin_tone = SKIN_TONES[3]
    scale = 6
    rendered = [
        render_character(
            eye_builder,
            eye_atlas,
            skin_frames[number - 1],
            detail_frames[number - 1],
            skin_tone,
        ).resize((64 * scale, 64 * scale), Image.Resampling.NEAREST)
        for number in BABBLE_FRAME_NUMBERS
    ]
    strip = Image.new(
        "RGBA",
        (len(rendered) * 64 * scale, 64 * scale),
        (25, 38, 54, 255),
    )
    for index, frame in enumerate(rendered):
        strip.alpha_composite(frame, (index * 64 * scale, 0))
    strip.convert("RGB").save(
        PREVIEWS_DIR / "toddler_babble_real_mouth_colors_frames.png"
    )
    rendered[0].save(
        PREVIEWS_DIR / "toddler_babble_real_mouth_colors.gif",
        save_all=True,
        append_images=rendered[1:],
        duration=(220, 110, 160, 110),
        loop=0,
        disposal=2,
    )


def validate_layers(
    source_frames: list[Image.Image],
    skin_frames: list[Image.Image],
    detail_frames: list[Image.Image],
) -> None:
    if not (
        len(source_frames)
        == len(skin_frames)
        == len(detail_frames)
        == MOUTH_COUNT
    ):
        raise ValueError(
            "Expected 27 source, skin, and detail mouth frames"
        )

    for number, (source, skin, details) in enumerate(
        zip(source_frames, skin_frames, detail_frames),
        start=1,
    ):
        if source.size != (FRAME_WIDTH, FRAME_HEIGHT):
            raise ValueError(f"Mouth {number:02d} source size changed")
        if skin.size != source.size or details.size != source.size:
            raise ValueError(f"Mouth {number:02d} layer size mismatch")

        source_alpha = source.getchannel("A")
        union = Image.new("L", source.size, 0)
        union_pixels = union.load()
        skin_alpha = skin.getchannel("A").load()
        detail_alpha = details.getchannel("A").load()
        for y in range(FRAME_HEIGHT):
            for x in range(FRAME_WIDTH):
                union_pixels[x, y] = max(
                    skin_alpha[x, y],
                    detail_alpha[x, y],
                )

        if source_alpha.getbbox() is not None and union.getbbox() is None:
            raise ValueError(f"Mouth {number:02d} lost all pixels")

        skin_alpha = skin.getchannel("A").load()
        detail_pixels = details.load()
        bounds = column_interior_bounds(source)
        tooth_count = 0
        for y in range(FRAME_HEIGHT):
            for x in range(FRAME_WIDTH):
                if is_cavity_position(x, y, bounds) and skin_alpha[x, y] > 0:
                    raise ValueError(
                        f"Mouth {number:02d} has skin inside its opening"
                    )
                if detail_pixels[x, y] == TEETH:
                    tooth_count += 1
        if tooth_count > 2:
            raise ValueError(
                f"Mouth {number:02d} has {tooth_count} tooth pixels"
            )


def main() -> None:
    PREVIEWS_DIR.mkdir(parents=True, exist_ok=True)
    source_frames = [
        Image.open(SOURCE_FRAMES_DIR / f"mouth_{number:02d}.png").convert(
            "RGBA"
        )
        for number in range(1, MOUTH_COUNT + 1)
    ]
    split = [
        split_frame(frame, number)
        for number, frame in enumerate(source_frames, start=1)
    ]
    skin_frames = [pair[0] for pair in split]
    detail_frames = [pair[1] for pair in split]
    validate_layers(source_frames, skin_frames, detail_frames)

    save_frames(skin_frames, SKIN_FRAMES_DIR, "mouth_skin")
    save_frames(detail_frames, DETAIL_FRAMES_DIR, "mouth_detail")
    build_atlas(skin_frames).save(SKIN_ATLAS_PATH)
    build_atlas(detail_frames).save(DETAIL_ATLAS_PATH)
    SKIN_RESOURCE_PATH.write_text(
        sprite_frames_resource(
            "res://assets/mouths/mouth_skin_atlas_27.png"
        ),
        encoding="utf-8",
    )
    DETAIL_RESOURCE_PATH.write_text(
        sprite_frames_resource(
            "res://assets/mouths/mouth_detail_atlas_27.png"
        ),
        encoding="utf-8",
    )

    save_character_grid(skin_frames, detail_frames)
    save_skin_tone_proof(skin_frames, detail_frames)
    save_babble_preview(skin_frames, detail_frames)
    print(
        "Created separate skin-tinted and fixed-color mouth layers for all "
        "27 expressions."
    )


if __name__ == "__main__":
    main()
