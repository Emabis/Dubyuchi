# Dubyuchi

| Character customization | Baby sitting and crawling |
| :---: | :---: |
| ![Original character layers with four combinations of age, skin tone and hair](docs/media/character-appearance-review.gif) | ![Original baby sprite layers showing sitting and crawling animation](docs/media/baby-sprite-review.gif) |

| WorldCalendar | Day and night lighting concept |
| :---: | :---: |
| ![Interactive WorldCalendar preview showing October 31 and its events](docs/media/worldcalendar-review.gif) | ![Lighting concept preview showing daylight, sunset, nighttime and a warm local light in the baby test room](docs/media/lighting-test-room-preview.gif) |

*Visual previews — not Godot runtime recordings. Character customization uses the game's actual carrier and baby appearance options and sprite-layer output; baby movement uses original sprite layers and animation frames; the calendar is captured from the interactive browser review. The lighting GIF demonstrates a proposed day/night and local-light effect using original room and character artwork; the lighting system is not implemented yet.*

[Baby test room controls](BABY_CRAWLING.md) · [WorldCalendar preview instructions](docs/WorldCalendar.md) · [Original title screen artwork](assets/dubyuchi_intro.png)

**Live a life in a fantasy world that doesn't revolve around you.**

Dubyuchi is an independent 2D pixel-art fantasy life simulator built in Godot. The vision is a persistent world where characters grow up, build families, pursue education and careers, and live across distinct nations, cultures and supernatural clans. Other inhabitants are intended to have lives of their own, and the world's history continues beyond the player's lifetime.

**Status:** Early development · Experimental test rooms · PC first · No announced release date

[Explore the public test rooms](#try-dubyuchi) · [Development roadmap](ROADMAP.md) · [Support Dubyuchi](https://github.com/sponsors/Emabis)

## Support Dubyuchi

**First funding goal: $100/month.** Help cover development tools, AI-assisted programming, testing and documentation as Dubyuchi grows.

[Become a sponsor](https://github.com/sponsors/Emabis) · [Sponsor recognition and policies](SPONSORS.md)

Confirmed sponsors can opt in to public recognition in [SPONSORS.md](SPONSORS.md) now. You can also support the game for free by starring the repository, sharing it, or reporting a bug.

| Monthly | Recognition |
| ---: | --- |
| $1 | Community Supporter |
| $3 | Dubyuchi Supporter |
| $5 | Development Supporter |
| $10 | Project Sponsor |
| $25 | Founding Sponsor — featured name |
| $50 | Studio Sponsor — optional approved logo and link |
| $100 | Lead Sponsor — featured logo and link |

All seven monthly tiers are live on [GitHub Sponsors](https://github.com/sponsors/Emabis). You can also choose a custom monthly amount.

### Fair sponsorship policies

Sponsorship is voluntary; source code remains public, and sponsorship does not buy gameplay advantages, ownership, creative control, guaranteed features or release dates. Future game-credit and early-access benefits depend on development progress. Read the full [fair sponsorship policies](SPONSORS.md#fair-sponsorship-policies).

## What exists today

- Layered pixel-art character bases, facial customization, hairstyles, clothing, footwear and accessories.
- Baby sitting, crawling, pose changes and directional movement prototypes.
- Toddler and child movement and age-stage previews.
- A world date, birthday aging, annual events, school calendars and personal schedules.
- Needs, inventory, clothing equipment, storage, household interactions, furniture and toddler toy/minigame foundations.
- Save/load foundations, test rooms, development tests and early Merfolk wardrobe assets.

These are experimental systems at different stages of development, not a finished continuous life simulation; not every system is available in the public test build.

## Try Dubyuchi

**Calendar browser preview (no Godot required):** [Download the HTML review](https://github.com/Emabis/Dubyuchi/raw/refs/heads/main/docs/Dubyuchi-WorldCalendar-UI-Review.html), then open it in a browser. It works offline. On October 31, Mira turns ten, alongside Halloween, the Festival of Spirits and a wedding reception. Select the day to see all four entries.

**Godot test rooms:** Follow the [first-launch instructions](#first-launch). The title, New Life menu, Baby Movement Test and WorldCalendar preview can run before asset installation.

- [Baby Movement Test](BABY_CRAWLING.md): sitting, crawling, lying down, sleeping and carrying controls.
- [WorldCalendar v37](docs/WorldCalendar.md): open [world_calendar.tscn](scenes/test_rooms/world_calendar.tscn) in Godot 4.7, press F6, click the paper under the year, and press M twice from 23:58 to advance to November 1.
- [Sitting baby integration notes](SITTING_BABY_INTEGRATION.md): details of the earlier implementation.

## Roadmap

| Focus | Direction |
| --- | --- |
| Current | Calendar integration, aging, life-stage artwork, movement and household systems |
| Next | Life-stage transitions, skills, hobbies and cooking |
| Long-term | Autonomous NPCs, relationships, generations, education, careers and a persistent fantasy society |

The internal roadmap covers 39 phases and 82 major tasks; see the [public roadmap](ROADMAP.md) for the full condensed outline. This is the intended direction, not a release commitment.

## Built with Godot and AI assistance

AI is used extensively to generate and revise code and artwork, troubleshoot problems and help implement game systems; the project owner directs the design, reviews outputs, approves assets and maintains the project. Dubyuchi explores how independent creators can use these tools responsibly through iterative development, transparent documentation and respect for creative rights — [read the full development philosophy](AI_DEVELOPMENT.md).

## Community and contributions

Star this repository to follow development. [GitHub Issues](https://github.com/Emabis/Dubyuchi/issues) welcomes reproducible bug reports and suggestions. Include the Godot version, steps to reproduce and relevant errors or screenshots. Discuss substantial code changes before opening a pull request, and do not include assets that cannot legally be redistributed.

## First launch

1. [Download the current ZIP](https://github.com/Emabis/Dubyuchi/archive/refs/heads/main.zip) and extract it to a new folder. Use a short path such as `C:\Games\Dubyuchi` on Windows.
2. Close Godot. Double-click **Install-assets.cmd** on Windows or run **sh Install-assets.sh** in the project directory on macOS or Linux. The installer checks all 17 parts of the game archive and leaves existing files alone.
3. Import the root **project.godot** into Godot 4.7. Wait for the initial import to finish and press **F5**.

The title, New Life menu, [Baby Movement Test](BABY_CRAWLING.md) and [WorldCalendar preview](docs/WorldCalendar.md) can run before asset installation. Install the archive for Hospital Preview, Mouth Test Room, Interaction Test Room, Character Base Test Room and Child Movement Test Room.

The public project excludes the LimeZu Modern Interiors pack. Home Bedroom and loading its saves are unavailable. The Child Movement Test Room retains movement and age switching with its furniture layout turned off. The separate toddler interaction room retains Dubyuchi toys and toddler items.

## Testing

After import, run `godot --headless --fixed-fps 60 --script res://tests/public_baby_room.gd` to exercise title startup, New Life, baby movement and return to the menu. Use a disposable Godot user profile for testing since New Life generates a character.

## Licensing

Dubyuchi uses separate licensing for code and creative assets. The [MIT License](LICENSE) applies only to original source code and associated technical documentation that the Dubyuchi project owner has the right to license. It does not apply to the game's creative content or third-party materials.

Original artwork, sprites, character designs, clothing, hairstyles, music, audio, narrative, lore, constructed languages, logos and branding, including such content embedded in scenes or asset archives, are excluded from the MIT grant and remain all rights reserved where owned by the project owner. No trademark rights are granted.

Third-party code and assets, including materials in `addons/`, `assets/` and `asset-pack/`, retain their respective licenses and copyright notices. This repository's MIT license does not grant additional rights to third-party material or permission to redistribute restricted assets. See [asset licensing](ASSET_LICENSE.md) and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

See [the asset inventory](asset-pack/README.md) for the public archive and legacy history warning.
