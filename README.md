# Dubyuchi

Dubyuchi is a pixel-art life simulation built in Godot 4.7. The project opens at [the title screen](scenes/title_screen.tscn).

## Licensing

Dubyuchi uses separate licensing for code and creative assets. The [MIT License](LICENSE) applies only to original source code and associated technical documentation that the Dubyuchi project owner has the right to license. It does not apply to the game's creative content or third-party materials.

Original artwork, sprites, character designs, clothing, hairstyles, music, audio, narrative, lore, constructed languages, logos and branding, including such content embedded in scenes or asset archives, are excluded from the MIT grant and remain all rights reserved where owned by the project owner. No trademark rights are granted.

Third-party code and assets, including materials in `addons/`, `assets/` and `asset-pack/`, retain their respective licenses and copyright notices. This repository's MIT license does not grant additional rights to third-party material or permission to redistribute restricted assets. See [asset licensing](ASSET_LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

## First launch (source-only checkout)

The public repository does not ship the legacy split asset archive. It was withheld because its third-party redistribution rights have not been verified. This checkout is not a standalone playable build until the required art and audio have been installed locally.

1. Clone this repository. On Windows, use a short path such as `C:\Games\Dubyuchi`.
2. If you already have an authorized full local Dubyuchi project, copy its locally authorized `assets/` directory into the checkout without overwriting newer files. Never publish restricted assets or an archive containing them.
3. Obtain Modern Interiors separately from [LimeZu](https://limezu.itch.io/moderninteriors) under its own terms. Install the required atlases with `python tools/install_local_modern_interiors.py /path/to/licensed-pack.zip`.
4. Once all required local assets are available, import `project.godot` into Godot 4.7 and press F5.

There is currently no cleared replacement for the legacy full asset pack. The public source remains available for development and review. The owner's complete private project is unaffected.

## Project files

- [Scripts](scripts) include character behavior, needs, wardrobe, time, and persistence.
- [Scenes](scenes) include the title screen, furniture, and test rooms.
- [Resources](resources) contain clothing catalogs, hair fits, and hats.
- [Tests](tests) and [tools](tools) cover individual systems.

This v33 update includes the Merfolk wardrobe, the [sitting Baby](SITTING_BABY_INTEGRATION.md) and the [crawling Baby](BABY_CRAWLING.md). Choose **New Life → Baby Movement Test** to try crawling in the Bedroom. Move with WASD or the arrow keys and press Space to switch between sitting and crawling.

Only explicitly approved, redistributable original art may be force-added. Never force-add licensed third-party atlases or archive files containing them.
