#!/usr/bin/env python3
"""Install locally acquired Modern Interiors atlases without redistributing them."""
import argparse
from pathlib import Path
import zipfile

REQUIRED = [
    "Animated_Objects/!$Bathtub.png",
    "Animated_Objects/!$Bathtub2.png",
    "Animated_Objects/!$Doors1.png",
    "Animated_Objects/!$Kitchen_fridge.png",
    "Animated_Objects/!$Kitchen_oven.png",
    "Animated_Objects/$Sink.png",
    "Animated_Objects/$Treadmill.png",
    "Theme_Sorter_MV/Basement_02.png",
    "Theme_Sorter_MV/Bathroom_01.png",
    "Theme_Sorter_MV/Bathroom_02.png",
    "Theme_Sorter_MV/Bathroom_03.png",
    "Theme_Sorter_MV/Bedroom_01_Revamped.png",
    "Theme_Sorter_MV/Bedroom_02_Revamped.png",
    "Theme_Sorter_MV/Bedroom_03_Revamped.png",
    "Theme_Sorter_MV/Bedroom_kid_01.png",
    "Theme_Sorter_MV/Bedroom_kid_02.png",
    "Theme_Sorter_MV/Classroom_and_Library_01.png",
    "Theme_Sorter_MV/Generic_01.png",
    "Theme_Sorter_MV/Japanese_Interiors_01.png",
    "Theme_Sorter_MV/Living_Room_01.png",
    "Theme_Sorter_MV/Living_Room_02.png",
    "Theme_Sorter_MV/Television_and_Film_Studio_01.png"
]
PNG = b"\x89PNG\r\n\x1a\n"

def install(source, project):
    target = project / "assets" / "modern_interiors" / "licensed"
    if not (project / "project.godot").is_file():
        raise ValueError("Project directory must contain project.godot.")
    staged = {}
    archive = zipfile.ZipFile(source) if source.is_file() else None
    try:
        if archive:
            names = [n for n in archive.namelist() if not n.endswith("/")]
        elif source.is_dir():
            names = [p.relative_to(source).as_posix() for p in source.rglob("*") if p.is_file()]
        else:
            raise ValueError("Supply your legally acquired ZIP or extracted directory.")
        for rel in REQUIRED:
            destination = target / rel
            matches = [n for n in names if n == rel or n.endswith("/" + rel)]
            if len(matches) != 1:
                raise ValueError("Expected exactly one matching source file: " + rel)
            data = archive.read(matches[0]) if archive else (source / matches[0]).read_bytes()
            if not data.startswith(PNG):
                raise ValueError("Not a PNG: " + rel)
            if destination.exists():
                if destination.read_bytes() != data:
                    raise ValueError("Existing asset differs; refusing to overwrite: " + rel)
            else:
                staged[destination] = data
    finally:
        if archive:
            archive.close()
    for path, data in staged.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("xb") as output:
            output.write(data)
    print(f"Installed {len(staged)} new local atlas files. Do not commit these assets.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Your licensed Modern Interiors archive or extracted directory")
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    try:
        install(args.source.resolve(), args.project.resolve())
    except (ValueError, OSError, zipfile.BadZipFile) as error:
        parser.exit(1, str(error) + "\n")
