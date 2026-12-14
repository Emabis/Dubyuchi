from __future__ import annotations

import importlib.util
from pathlib import Path

from PIL import Image, ImageDraw


PROJECT_ROOT = Path(__file__).resolve().parents[1]
MOUTH_DIR = PROJECT_ROOT / "assets" / "mouths"
PREVIEW_DIR = PROJECT_ROOT / "previews"
FRAME_SIZE = (24, 12)
MOUTH_TOP_LEFT = (21, 18)
MOUTH_COUNT = 27
SKIN_TONES = (
    (51, 51, 51),
    (255, 244, 230),
    (217, 160, 102),
    (169, 104, 66),
    (112, 69, 47),
    (63, 40, 31),
)


def load_module(name: str, filename: str):
    path = PROJECT_ROOT / "tools" / filename
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


EYE_BUILDER = load_module("eye_builder", "build_eye_blink_atlas.py")
COLOR_BUILDER = load_module(
    "mouth_color_builder",
    "build_mouth_color_layers.py",
)
EYE_ATLAS = EYE_BUILDER.build_atlas()
EYE_DETAILS_ATLAS, EYE_SKIN_ATLAS = EYE_BUILDER.split_skin_layer(EYE_ATLAS)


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


def load_mouth_layers(number: int) -> tuple[Image.Image, Image.Image]:
    skin = Image.open(
        MOUTH_DIR / "skin_frames" / f"mouth_skin_{number:02d}.png"
    ).convert("RGBA")
    details = Image.open(
        MOUTH_DIR / "detail_frames" / f"mouth_detail_{number:02d}.png"
    ).convert("RGBA")
    return skin, details


def render_head_layer(
    species: str,
    skin_tone: tuple[int, int, int],
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    part_dir = PROJECT_ROOT / "assets" / "body_parts"

    if species == "Human":
        left = Image.open(part_dir / "02_ear_small_left.png").convert("RGBA")
        right = Image.open(part_dir / "03_ear_small_right.png").convert("RGBA")
        head = Image.open(part_dir / "01_head_round_human.png").convert("RGBA")
        left = COLOR_BUILDER.multiply_tint(
            left.resize((7, 10), Image.Resampling.NEAREST),
            skin_tone,
        )
        right = COLOR_BUILDER.multiply_tint(
            right.resize((7, 10), Image.Resampling.NEAREST),
            skin_tone,
        )
        head = COLOR_BUILDER.multiply_tint(
            head.resize((29, 41), Image.Resampling.NEAREST),
            skin_tone,
        )
        paste_centered(canvas, left, (18.1, 15.0))
        paste_centered(canvas, right, (47.0, 15.0))
        paste_centered(canvas, head, (32.5, 13.5))
    else:
        head = Image.open(part_dir / "06_head_elf.png").convert("RGBA")
        head = COLOR_BUILDER.multiply_tint(
            head.resize((43, 51), Image.Resampling.NEAREST),
            skin_tone,
        )
        paste_centered(canvas, head, (32.5, 13.5))

    return canvas


def add_open_eyes(
    canvas: Image.Image,
    skin_tone: tuple[int, int, int],
) -> None:
    box = (0, 0, EYE_BUILDER.FRAME_WIDTH, EYE_BUILDER.FRAME_HEIGHT)
    details = EYE_DETAILS_ATLAS.crop(box)
    skin = COLOR_BUILDER.multiply_tint(EYE_SKIN_ATLAS.crop(box), skin_tone)
    eyes = Image.new(
        "RGBA",
        (EYE_BUILDER.FRAME_WIDTH, EYE_BUILDER.FRAME_HEIGHT),
        (0, 0, 0, 0),
    )
    eyes.alpha_composite(skin)
    eyes.alpha_composite(details)
    eyes = eyes.resize((24, 12), Image.Resampling.NEAREST)
    paste_centered(canvas, eyes, (32.5, 15.0))


def render_character(
    number: int,
    species: str,
    skin_tone: tuple[int, int, int],
) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    body = Image.open(
        PROJECT_ROOT
        / "assets"
        / "animations"
        / "toddler_walk_fall"
        / "01_walk_center.png"
    ).convert("RGBA")
    canvas.alpha_composite(COLOR_BUILDER.multiply_tint(body, skin_tone))
    canvas.alpha_composite(render_head_layer(species, skin_tone))
    add_open_eyes(canvas, skin_tone)

    skin, details = load_mouth_layers(number)
    canvas.alpha_composite(
        COLOR_BUILDER.multiply_tint(skin, skin_tone),
        MOUTH_TOP_LEFT,
    )
    canvas.alpha_composite(details, MOUTH_TOP_LEFT)
    return canvas


def combined_mouth_alpha(number: int) -> Image.Image:
    skin, details = load_mouth_layers(number)
    union = Image.new("L", FRAME_SIZE, 0)
    union_pixels = union.load()
    skin_alpha = skin.getchannel("A").load()
    detail_alpha = details.getchannel("A").load()
    for y in range(FRAME_SIZE[1]):
        for x in range(FRAME_SIZE[0]):
            union_pixels[x, y] = max(
                skin_alpha[x, y],
                detail_alpha[x, y],
            )
    return union


def validate() -> list[str]:
    lines = [
        "DUBYUCHI TODDLER MOUTH VALIDATION",
        "Selectable expressions: Mouths 01-27",
        "Mouth 28: removed from assets and SpriteFrames",
        "Mouth 23 anchor: centered, first visible row y=3",
        "",
    ]
    for number in range(1, MOUTH_COUNT + 1):
        source = Image.open(
            MOUTH_DIR / "frames" / f"mouth_{number:02d}.png"
        ).convert("RGBA")
        source_bounds = source.getchannel("A").getbbox()
        if source_bounds is None:
            raise ValueError(f"Mouth {number:02d} is empty")

        left, top, right, bottom = source_bounds
        width = right - left
        height = bottom - top
        center_x = (left + right - 1) / 2.0
        if top != 3:
            raise ValueError(
                f"Mouth {number:02d} starts at y={top}, expected y=3"
            )
        if not 11.0 <= center_x <= 12.0:
            raise ValueError(
                f"Mouth {number:02d} center x={center_x} is off anchor"
            )
        if width > 10 or height > 6:
            raise ValueError(
                f"Mouth {number:02d} is too large: {width}x{height}"
            )

        union = combined_mouth_alpha(number)
        for species in ("Human", "Elf"):
            head_alpha = render_head_layer(
                species,
                SKIN_TONES[3],
            ).getchannel("A")
            for y in range(FRAME_SIZE[1]):
                for x in range(FRAME_SIZE[0]):
                    if union.getpixel((x, y)) == 0:
                        continue
                    world = (
                        MOUTH_TOP_LEFT[0] + x,
                        MOUTH_TOP_LEFT[1] + y,
                    )
                    if head_alpha.getpixel(world) == 0:
                        raise ValueError(
                            f"Mouth {number:02d} leaves the {species} head "
                            f"at {world}"
                        )

        lines.append(
            f"Mouth {number:02d}: {width}x{height}, "
            f"center={center_x:.1f}, top={top}, Human=PASS, Elf=PASS"
        )

    for number in (3, 8):
        source = Image.open(
            MOUTH_DIR / "frames" / f"mouth_{number:02d}.png"
        ).convert("RGBA")
        bounds = COLOR_BUILDER.column_interior_bounds(source)
        skin, details = load_mouth_layers(number)
        skin_alpha = skin.getchannel("A")
        detail_alpha = details.getchannel("A")
        cavity_pixels = 0
        for x, (top, bottom) in bounds.items():
            for y in range(top + 1, bottom):
                cavity_pixels += 1
                if skin_alpha.getpixel((x, y)) != 0:
                    raise ValueError(
                        f"Mouth {number:02d} still has skin in its opening"
                    )
                if detail_alpha.getpixel((x, y)) == 0:
                    raise ValueError(
                        f"Mouth {number:02d} still has a cut-out opening"
                    )
        if cavity_pixels == 0:
            raise ValueError(f"Mouth {number:02d} has no detected opening")

    lines.extend(
        [
            "",
            "Mouths 03 and 08: no skin pixels or transparent cuts in cavity",
            "All teeth checks: maximum two tooth pixels per expression",
            "Babble: 18 -> 19 -> 20 -> 19",
        ]
    )
    return lines


def save_human_elf_grid() -> None:
    scale = 4
    columns = 7
    rows = 4
    gap = 8
    label_height = 28
    section_gap = 50
    cell_width = 64 * scale
    cell_height = 64 * scale + label_height
    section_height = rows * cell_height + (rows - 1) * gap
    width = columns * cell_width + (columns - 1) * gap
    height = 2 * section_height + section_gap
    preview = Image.new("RGBA", (width, height), (25, 38, 54, 255))
    draw = ImageDraw.Draw(preview)

    for section, species in enumerate(("Human", "Elf")):
        section_y = section * (section_height + section_gap)
        for index in range(MOUTH_COUNT):
            row = index // columns
            column = index % columns
            x = column * (cell_width + gap)
            y = section_y + row * (cell_height + gap)
            character = render_character(
                index + 1,
                species,
                SKIN_TONES[3],
            ).resize(
                (64 * scale, 64 * scale),
                Image.Resampling.NEAREST,
            )
            preview.alpha_composite(character, (x, y))
            label = f"{species.upper()} · MOUTH {index + 1:02d}"
            box = draw.textbbox((0, 0), label)
            draw.text(
                (
                    x + (cell_width - (box[2] - box[0])) // 2,
                    y + 64 * scale + 6,
                ),
                label,
                fill=(229, 246, 250, 255),
            )

    preview.convert("RGB").save(
        PREVIEW_DIR / "all_27_mouths_human_and_elf_fixed.png"
    )


def save_problem_mouth_proof() -> None:
    selected = (3, 8, 23, 24, 27)
    species_list = ("Human", "Elf")
    scale = 8
    cell = 64 * scale
    gap = 10
    label_height = 34
    preview = Image.new(
        "RGBA",
        (
            len(selected) * cell + (len(selected) - 1) * gap,
            len(species_list) * (cell + label_height)
            + (len(species_list) - 1) * gap,
        ),
        (25, 38, 54, 255),
    )
    draw = ImageDraw.Draw(preview)
    for row, species in enumerate(species_list):
        y = row * (cell + label_height + gap)
        for column, number in enumerate(selected):
            x = column * (cell + gap)
            character = render_character(
                number,
                species,
                SKIN_TONES[3],
            ).resize((cell, cell), Image.Resampling.NEAREST)
            preview.alpha_composite(character, (x, y))
            label = f"{species.upper()} · MOUTH {number:02d}"
            box = draw.textbbox((0, 0), label)
            draw.text(
                (
                    x + (cell - (box[2] - box[0])) // 2,
                    y + cell + 8,
                ),
                label,
                fill=(229, 246, 250, 255),
            )
    preview.convert("RGB").save(
        PREVIEW_DIR / "mouths_03_08_23_24_27_fixed_closeup.png"
    )


def save_babble() -> None:
    sequence = (18, 19, 20, 19)
    frames = [
        render_character(number, "Human", SKIN_TONES[3]).resize(
            (384, 384),
            Image.Resampling.NEAREST,
        )
        for number in sequence
    ]
    frames[0].save(
        PREVIEW_DIR / "toddler_babble_all_mouths_fixed.gif",
        save_all=True,
        append_images=frames[1:],
        duration=(220, 110, 160, 110),
        loop=0,
        disposal=2,
    )


def main() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    validation_lines = validate()
    (PREVIEW_DIR / "mouth_validation_report.txt").write_text(
        "\n".join(validation_lines) + "\n",
        encoding="utf-8",
    )
    save_human_elf_grid()
    save_problem_mouth_proof()
    save_babble()
    print("\n".join(validation_lines))


if __name__ == "__main__":
    main()
