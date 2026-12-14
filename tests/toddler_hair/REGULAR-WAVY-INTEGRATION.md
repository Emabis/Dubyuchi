# Approved regular wavy hairstyles

The user explicitly selected the attached Dubyuchi-Wavy-Shading-and-Edge-Review.html for game implementation. Its exact final `front` and `back` images are the approval source. Historical original/before images and annotation coordinates are not installed.

Installed: Human Girl Short Wavy 01–12; Human Girl Medium Wavy 01–14; Human Boy Wavy 01–10; Elf Girl Medium Wavy 01–09; Elf Boy Wavy 01–10. Existing style indices and six color options remain in place. Original body, eyes, ears and clothing are rendered by their existing game layers. Regular hairstyles have no added fastening.

The native export canvas is 45×64 so the approved Elf medium hair at review x=38 is retained. No pixels are resampled; the original character registration and scale remain unchanged. Original source PNGs are retained. Runtime selection uses code constants, so it adds no JSON export dependency.

Verified: 660 approved FRONT/BACK composites, 990 native imported texture comparisons, 7,931 real-character runtime checks, all 55 appearance records written to disk and reopened, hat/hood compatibility, and existing straight/wavy updo regression suites (5,901 and 10,257 checks). The final approved Elf06 updo and its rear bun are retained.

Run after Godot imports the new textures:

    godot --headless --path . --script tests/toddler_hair/test_regular_wavy.gd
    godot --headless --path . --script tests/toddler_hair/test_regular_wavy_disk.gd -- writer
    godot --headless --path . --script tests/toddler_hair/test_regular_wavy_disk.gd -- reader

These test harnesses use native Godot imports for the approved hair and a source-PNG fallback for unchanged assets, avoiding a full import of the unrelated asset library. The fallback is confined to tests.
