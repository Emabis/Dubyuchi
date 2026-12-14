# Approved toddler wavy updos

Human Girl and Elf Girl WAVY 01–10 use the user-approved review artwork (review version 11). All six colors and three fastenings are supported. Existing style slots are preserved. Front/rear/back hair and front/back fastenings remain separate native 43×64 layers, with the original body, eyes and ears supplied by the character scene.

Elf 06 includes the approved existing BACK hair and central bun behind the FRONT head and pointed ears. Its substantial original FRONT side hair remains in front of that rear hair; the FRONT fastening remains hidden. Every approved BACK image is preserved pixel for pixel.

Fastening choices persist separately for straight and wavy styles. Old saves use the reviewed teal default. The existing straight-updo selector now supports both sets.

Validation commands (from the project folder, after Godot import):

    godot --headless --path . --script tests/toddler_hair/test_wavy_updos.gd
    godot --headless --path . --script tests/toddler_hair/test_straight_updos.gd
    godot --headless --path . --script tests/toddler_hair/test_saved_fastenings.gd -- writer
    godot --headless --path . --script tests/toddler_hair/test_saved_fastenings.gd -- reader

The asset manifest records the approval source and all 360 variants. Export validation reconstructs all 720 FRONT/BACK composites exactly before game import.

Results: 10,257 wavy runtime checks, 5,901 straight regression checks, disk write/reopen and old-save defaults passed. All 1,800 native imported PNGs match their source pixels. Runtime checks used the real player scene, with a source-PNG test loader for unchanged assets to avoid importing the unrelated asset library. New wavy assets used native CompressedTexture2D imports. The test loader is confined to tests and is not loaded by the game.
