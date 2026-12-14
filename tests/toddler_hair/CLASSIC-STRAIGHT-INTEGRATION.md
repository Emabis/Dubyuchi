# Approved Classic and Straight hairstyles

The user approved the six-color Dubyuchi-Classic-Straight-Preview.html and requested game integration. The exact review source is retained in docs/approved_hair. Only its corrected artwork is installed. Historical reference images and earlier rejected connection images are not installed.

Includes 21 Classic styles (11 Human Girl and 10 Elf Girl) and 46 Straight styles (12 Human Girl short, 14 Human Girl medium, 10 Human Boy and 10 Elf Boy). All six colors retain the approved highlights, midtones, shadows and outlines. Classic variants use the exact five-level palette substitution demonstrated in the approved HTML. Straight variants use the supplied color-specific corrected images.

Each style retains its original selection index and save reference. The 45×64 export is a padded native canvas, with no stretching or resampling. Head, skin, eyes, ears and clothing are not baked into the new hair. Existing approved wavy hair and straight/wavy updos remain installed, including the Elf06 rear bun. Hat and hood behavior uses the existing style mappings.

Validation: 804 exact approved FRONT/BACK reconstructions, 1,206 native imported texture comparisons, 9,659 real-character runtime checks, 67 appearance dictionaries written to disk and reopened, and existing wavy/straight-updo/wavy-updo regression suites (7,931/5,901/10,257 checks). Actual Godot renders show all 67 styles and selected Human/Elf styles in every hair color.

After new assets import in Godot:

    godot --headless --path . --script tests/toddler_hair/test_classic_straight.gd
    godot --headless --path . --script tests/toddler_hair/test_classic_straight_disk.gd -- writer
    godot --headless --path . --script tests/toddler_hair/test_classic_straight_disk.gd -- reader
    godot --headless --path . --script tests/toddler_hair/test_regular_wavy.gd
    godot --headless --path . --script tests/toddler_hair/test_straight_source.gd
    godot --headless --path . --script tests/toddler_hair/test_wavy_source.gd

Tests load the new approved hair through native Godot texture imports. Their source-PNG fallback applies only to unchanged legacy artwork when testing without a full import of the unrelated asset library. Production code uses ordinary texture loading.
