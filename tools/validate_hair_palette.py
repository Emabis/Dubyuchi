#!/usr/bin/env python3
"""Validate the six-color pixel hair shader without launching Godot."""

from __future__ import annotations

import re
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]

EXPECTED_NAMES = (
    "Blond",
    "Strawberry Blond",
    "Dark Brown",
    "Black",
    "Light Brown",
    "Ginger",
)
EXPECTED_HEX = (
    "d9b45b",
    "c97852",
    "3a2118",
    "1b1c22",
    "8a5a3a",
    "b94f28",
)
HAIR_NODE_NAMES = (
    "HumanHairBack",
    "HumanHairFront",
    "ElfHairRear",
    "ElfHairFront",
)


def validate_shader() -> None:
    shader = (ROOT / "shaders" / "hair_palette.gdshader").read_text()
    assert "shader_type canvas_item;" in shader
    assert "render_mode unshaded;" in shader
    assert "instance uniform vec4 hair_base_color : source_color" in shader
    assert "vec3 pixel_color = hair_base_color.rgb * brightness;" in shader
    assert "COLOR = vec4(pixel_color, source.a);" in shader


def node_block(scene: str, node_name: str) -> str:
    marker = f'[node name="{node_name}"'
    start = scene.index(marker)
    end = scene.find("\n[node ", start + len(marker))
    return scene[start:] if end == -1 else scene[start:end]


def validate_scene_and_scripts() -> None:
    scene = (ROOT / "scenes" / "player_character.tscn").read_text()
    character = (ROOT / "scripts" / "player_character.gd").read_text()
    test_script = (ROOT / "scripts" / "player_test.gd").read_text()
    test_scene = (ROOT / "scenes" / "player_test.tscn").read_text()

    assert 'path="res://shaders/hair_palette.gdshader"' in scene
    for node_name in HAIR_NODE_NAMES:
        block = node_block(scene, node_name)
        assert 'material = SubResource("ShaderMaterial_hair_palette")' in block
        assert "texture_filter = 1" in block

    for name, color_hex in zip(EXPECTED_NAMES, EXPECTED_HEX):
        assert f'"{name}"' in character
        assert f'Color("{color_hex}")' in character
        assert f'"{name}"' in test_script

    assert "ELF_HAIR_STYLE_COUNT: int = 10" in character
    assert "@export_range(0, 9, 1) var elf_hair_style_index" in character
    assert character.count("_rear_layer.png") == 10
    assert character.count("_front_layer.png") == 10
    assert "func set_elf_hair_style(new_index: int)" in character
    assert "human_hair_back.visible = not is_elf" in character
    assert "human_hair_front.visible = not is_elf" in character
    assert "elf_hair_rear.visible = is_elf" in character
    assert "elf_hair_front.visible = is_elf" in character
    assert "ElfSelectedHair" not in character
    assert "ElfSelectedHair" not in scene
    assert "full_bob_selected" not in character
    assert "full_bob_selected" not in scene
    assert 'set_instance_shader_parameter(' in character
    assert '&"hair_base_color"' in character
    assert "KEY_H" in test_script
    assert "KEY_J" in test_script
    assert "if not _is_elf:" in test_script
    assert '$Interface/HairButton' in test_script
    assert '$Interface/HairLabel' in test_script
    assert '$Interface/ElfHairStyleButton' in test_script
    assert '$Interface/ElfHairStyleLabel' in test_script
    assert '[node name="HairButton" type="Button"' in test_scene
    assert '[node name="HairLabel" type="Label"' in test_scene
    assert '[node name="ElfHairStyleButton" type="Button"' in test_scene
    assert '[node name="ElfHairStyleLabel" type="Label"' in test_scene
    assert "ELF HAIR: J" in test_scene
    assert "disabled = true" in node_block(test_scene, "ElfHairStyleButton")


def validate_hair_assets_unchanged_shape() -> None:
    paths = [
        ROOT / "assets" / "hair" / "hair_style_01_back.png",
        ROOT / "assets" / "hair" / "hair_style_01_front.png",
    ]
    elf_root = ROOT / "assets" / "hair" / "elf_only"
    for style_number in range(1, 11):
        paths.extend(
            [
                elf_root
                / "front_view"
                / "rear_layer"
                / f"elf_hair_style_{style_number:02d}_rear_layer.png",
                elf_root
                / "front_view"
                / "front_layer"
                / f"elf_hair_style_{style_number:02d}_front_layer.png",
                elf_root
                / "rear_view"
                / f"elf_hair_style_{style_number:02d}_rear_view.png",
            ]
        )
    assert len(paths) == 32
    for path in paths:
        image = Image.open(path)
        assert image.size == (43, 64), (path.name, image.size)
        assert image.mode == "RGBA", (path.name, image.mode)
        alpha_values = set(image.getchannel("A").tobytes())
        assert alpha_values.issubset({0, 255}), (
            path.name,
            sorted(alpha_values),
        )


def validate_resource_paths() -> None:
    missing: set[str] = set()
    pattern = re.compile(
        r'res://[^"\s)]+\.(?:gdshader|png|gd|tscn|tres|godot)(?=["\s)])'
    )
    for path in ROOT.rglob("*"):
        if path.suffix not in {".gd", ".tscn", ".tres", ".godot"}:
            continue
        text = path.read_text(errors="replace")
        for resource in pattern.findall(text):
            if not (ROOT / resource.removeprefix("res://")).exists():
                missing.add(resource)
    assert not missing, sorted(missing)


def validate_preview() -> None:
    previews = (
        "elf_only_10_styles_ACTUAL_GAME.png",
        "elf_hair_species_isolation_ACTUAL_GAME.png",
        "hair_shader_six_colors_human_elf.png",
    )
    for filename in previews:
        preview = ROOT / "previews" / filename
        assert preview.exists(), filename
        image = Image.open(preview)
        assert image.width >= 800, (filename, image.size)
        assert image.height >= 400, (filename, image.size)
        assert image.getbbox() is not None


def main() -> None:
    validate_shader()
    validate_scene_and_scripts()
    validate_hair_assets_unchanged_shape()
    validate_resource_paths()
    validate_preview()
    print("Elf-only ten-style game integration validation passed.")


if __name__ == "__main__":
    main()
