# Dubyuchi

## Public baby movement test

Download the [current ZIP](https://github.com/Emabis/Dubyuchi/archive/refs/heads/main.zip), extract it and import the root `project.godot` in Godot 4.7. Press **F5** to open the playroom directly. No installer, furniture pack, account or saved character is needed.

Move with **WASD** or the **arrow keys**. Press **Space** to sit or crawl, **F** to turn and **R** to reset. The room uses the layered Dubyuchi baby sprites and a play mat drawn in Godot. It has no exit into the full game and never loads household saves.

For an automated check after import, run `godot --headless --fixed-fps 60 --script res://tests/public_baby_room.gd`.

## Licensing

Dubyuchi uses separate licensing for code and creative assets. The [MIT License](LICENSE) applies only to original source code and associated technical documentation that the Dubyuchi project owner has the right to license. It does not apply to the game's creative content or third-party materials.

Original artwork, sprites, character designs, clothing, hairstyles, music, audio, narrative, lore, constructed languages, logos and branding, including such content embedded in scenes or asset archives, are excluded from the MIT grant and remain all rights reserved where owned by the project owner. No trademark rights are granted.

Third-party code and assets, including materials in `addons/`, `assets/` and `asset-pack/`, retain their respective licenses and copyright notices. This repository's MIT license does not grant additional rights to third-party material or permission to redistribute restricted assets. See [asset licensing](ASSET_LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

## Full project source

The full game source remains available for review. Its title screen, autoloads, furniture rooms and editor plugin are disabled in the public launch configuration. The old split archive contained Modern Interiors artwork. It has been removed from the current branch but remains in older Git history. Use the current ZIP for testing and sharing.

For maintenance in a separate, authorized private copy only, the previous startup settings and Bedroom test scene are preserved in `tools/private-project.godot.example` and `tools/private-bedroom.tscn.example`. They correspond to `project.godot` and `scenes/test_rooms/baby_movement_test_room.tscn`. The full game needs separately acquired assets. See [third-party notices](THIRD_PARTY_NOTICES.md). Keep restricted artwork and archives out of public commits.
