# Dubyuchi

**An early-development 2D pixel-art fantasy life simulator built with Godot.**

Dubyuchi explores what it means to live a life in a world that does not revolve around the player. The long-term goal is a persistent open world in which characters grow older, form relationships, build families, pursue education and careers, and experience the consequences of living in different societies. The player controls their current character; other inhabitants are intended to have lives of their own, and the world's history is intended to continue beyond the player's lifetime.

The game combines everyday household life with an original fantasy setting, distinct nations, cultures and supernatural clans.

**Development status:** Early development / experimental test rooms. PC is the first release target. There is no announced release date.

## Current development

The repository contains gameplay foundations and experimental systems, including:

- Layered pixel-art character bases, body variants, facial customization, hairstyles, clothing, footwear and accessories.
- Baby sitting and crawling prototypes, including pose changes and directional movement ([sitting baby](SITTING_BABY_INTEGRATION.md), [crawling baby](BABY_CRAWLING.md)).
- Toddler and child movement and age-stage character previews.
- Character data, needs, inventory, clothing equipment, object pickup and storage foundations.
- Household interaction and furniture systems, toddler toys and minigames.
- Save/load foundations, test rooms and development tests.
- Early Merfolk clothing assets and modular wardrobe development.

These are development features, not a finished continuous life simulation. Individual systems vary in maturity and are not all available in the public test build.

## Development roadmap

The internal master roadmap contains 39 phases and 82 major development tasks. The following is a condensed overview of the intended direction, not a completion checklist or a release promise.

| Stage | Planned work |
| --- | --- |
| Current foundations | Expand life-stage artwork and animations, including baby sleeping, lying and waking transitions; refine movement, clothing and household interactions. |
| Next systems | Age system, world calendar, birthdays, life-stage transitions, skills, hobbies and cooking. |
| Social simulation | Relationships, memories, family formation, households, autonomous NPC behavior and off-screen simulation. |
| Everyday life | Education, careers, money, shopping, housing, transportation and health. |
| Fantasy world | Nine nations, thirteen supernatural clans, cultures, languages, neighborhoods, cities and migration. |
| Society and generations | Law and justice, government, politics, economic and demographic simulation, persistent family history and a world that continues across generations. |
| Release preparation | Integration, performance testing, accessibility, balancing, bug fixes and PC release preparation. |

Development priorities may change as features are tested and integrated. Future systems listed here should not be interpreted as already playable.

## AI-assisted development and community

Dubyuchi is an AI-assisted independent game project. AI is used extensively to generate and revise code and artwork, troubleshoot problems and help implement game systems. The project owner directs the game design, reviews outputs, approves assets and maintains the project.

The public source offers a work-in-progress reference for Godot developers interested in layered pixel-art characters, clothing systems, needs, household interactions and life-simulation mechanics. These systems are not yet packaged as standalone plugins.

Feedback, reproducible bug reports and suggestions are welcome. Use [GitHub Issues](https://github.com/Emabis/Dubyuchi/issues) to report a problem, including the Godot version, steps to reproduce it and relevant errors or screenshots. Contributions to the code are welcome; please discuss substantial changes before submitting a pull request and do not include assets that cannot legally be redistributed.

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
