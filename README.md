# Dubyuchi

Dubyuchi opens at the original title screen in Godot 4.7. Press a key or click to start a new life.

## First launch

1. [Download the current ZIP](https://github.com/Emabis/Dubyuchi/archive/refs/heads/main.zip) and extract it to a new folder. Use a short path such as `C:\Games\Dubyuchi` on Windows.
2. Close Godot. Double-click **Install-assets.cmd** on Windows or run **sh Install-assets.sh** in the project directory on macOS or Linux. The installer checks all 17 parts of the game archive and leaves existing files alone.
3. Import the root **project.godot** into Godot 4.7. Wait for the initial import to finish and press **F5**.

The title, New Life menu and [Baby Movement Test](BABY_CRAWLING.md) can run before asset installation. Install the archive for Hospital Preview, Mouth Test Room, Interaction Test Room, Character Base Test Room and Child Movement Test Room.

The public project excludes the LimeZu Modern Interiors pack. Home Bedroom and loading its saves are unavailable. The Child Movement Test Room retains movement and age switching with its furniture layout turned off. The separate toddler interaction room retains Dubyuchi toys and toddler items.

## Testing

After import, run `godot --headless --fixed-fps 60 --script res://tests/public_baby_room.gd` to exercise title startup, New Life, baby movement and return to the menu. Use a disposable Godot user profile for testing since New Life generates a character.

## Licensing

Dubyuchi uses separate licensing for code and creative assets. The [MIT License](LICENSE) applies only to original source code and associated technical documentation that the Dubyuchi project owner has the right to license. It does not apply to the game's creative content or third-party materials.

Original artwork, sprites, character designs, clothing, hairstyles, music, audio, narrative, lore, constructed languages, logos and branding, including such content embedded in scenes or asset archives, are excluded from the MIT grant and remain all rights reserved where owned by the project owner. No trademark rights are granted.

Third-party code and assets, including materials in `addons/`, `assets/` and `asset-pack/`, retain their respective licenses and copyright notices. This repository's MIT license does not grant additional rights to third-party material or permission to redistribute restricted assets. See [asset licensing](ASSET_LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

See [the asset inventory](asset-pack/README.md) for the public archive and legacy history warning.
