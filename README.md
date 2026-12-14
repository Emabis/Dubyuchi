# Dubyuchi

Dubyuchi is a pixel-art life simulation built in Godot 4.7. The project opens at [the title screen](scenes/title_screen.tscn).

## Licensing

Dubyuchi uses separate licensing for code and creative assets. The [MIT License](LICENSE) applies only to original source code and associated technical documentation that the Dubyuchi project owner has the right to license. It does not apply to the game's creative content or third-party materials.

Original artwork, sprites, character designs, clothing, hairstyles, music, audio, narrative, lore, constructed languages, logos and branding, including such content embedded in scenes or asset archives, are excluded from the MIT grant and remain all rights reserved where owned by the project owner. No trademark rights are granted.

Third-party code and assets, including materials in `addons/`, `assets/` and `asset-pack/`, retain their respective licenses and copyright notices. This repository's MIT license does not grant additional rights to third-party material or permission to redistribute restricted assets. See [asset licensing](ASSET_LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

## First launch

**Asset redistribution notice:** The legacy split asset pack has not yet been cleared for public redistribution. Do not redistribute it pending review and replacement. Developers must obtain Modern Interiors separately from [LimeZu](https://limezu.itch.io/moderninteriors) under its own terms; use `python tools/install_local_modern_interiors.py /path/to/licensed-pack.zip` to install the required atlases locally. The existing installation steps below are for an authorized local copy, not permission to share the legacy asset pack.

1. Clone the repository or download and extract the entire GitHub ZIP. On Windows, use a short path such as `C:\Games\Dubyuchi`.
2. Close Godot and install the art and audio once. On Windows, double-click **Install-assets.cmd**. On macOS or Linux, run `sh Install-assets.sh` in the project folder.
3. In Godot 4.7, import **project.godot**. Allow time for the first import of roughly 49,000 images. Press F5 to play.

The installer combines the 17 files in [asset-pack](asset-pack), checks their SHA-256 digest, and extracts the assets locally. It leaves existing files in place. If you already have a modified assets folder, use a fresh checkout for this version.

## Project files

- [Scripts](scripts) include character behavior, needs, wardrobe, time, and persistence.
- [Scenes](scenes) include the title screen, furniture, and test rooms.
- [Resources](resources) contain clothing catalogs, hair fits, and hats.
- [Tests](tests) and [tools](tools) cover individual systems.

This v33 update includes the Merfolk wardrobe, the [sitting Baby](SITTING_BABY_INTEGRATION.md) and the [crawling Baby](BABY_CRAWLING.md). Choose **New Life → Baby Movement Test** to try crawling in the Bedroom. Move with WASD or the arrow keys and press Space to switch between sitting and crawling.

The new files in `assets/` work alongside the original v30 asset pack. The packed assets are a snapshot. Only explicitly approved, redistributable original art may be force-added; never force-add licensed third-party atlases or archives containing them. Do not distribute the legacy pack pending review.
