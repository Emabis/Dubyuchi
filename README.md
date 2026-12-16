# Dubyuchi

**An early-development 2D pixel-art fantasy life simulator built with Godot.**

Dubyuchi explores what it means to live a life in a world that does not revolve around the player. The long-term goal is a persistent open world in which characters grow older, form relationships, build families, pursue education and careers, and experience the consequences of living in different societies. The player controls their current character; other inhabitants are intended to have lives of their own, and the world's history is intended to continue beyond the player's lifetime.

The game combines everyday household life with an original fantasy setting, distinct nations, cultures and supernatural clans.

**Development status:** Early development / experimental test rooms. PC is the first release target. There is no announced release date.

## WorldCalendar and birthdays · v37

On October 31, Mira turns ten. Halloween, the Festival of Spirits and a wedding reception also fall on that Saturday. Select the date to see all four entries. The grid shows two icons and a **+2** so the other events are easy to find.

- **Browser** — Open [Dubyuchi-WorldCalendar-UI-Review.html](docs/Dubyuchi-WorldCalendar-UI-Review.html) on GitHub, choose **Download raw file**, then open the saved file in a browser. It works offline.
- **Godot** — Open [world_calendar.tscn](scenes/test_rooms/world_calendar.tscn) in Godot 4.7, press **F6** and click the paper under the year. Press **M** twice to move from 23:58 to November 1.

Both previews use a sample household and run without the asset archive. The project now calculates birthdays and life stages from one world date. The calendar interface stays in a separate review scene while its design is under review.

[Read the update notes, controls and test instructions](docs/WorldCalendar.md)

## Current development

The repository contains gameplay foundations and experimental systems, including:

- Layered pixel-art character bases, body variants, facial customization, hairstyles, clothing, footwear and accessories.
- Baby sitting and crawling prototypes, including pose changes and directional movement ([sitting baby](SITTING_BABY_INTEGRATION.md), [crawling baby](BABY_CRAWLING.md)).
- Toddler and child movement and age-stage character previews.
- A shared world date, birthday aging, annual events, school calendars and personal schedules.
- Character data, needs, inventory, clothing equipment, object pickup and storage foundations.
- Household interaction and furniture systems, toddler toys and minigames.
- Save/load foundations, test rooms and development tests.
- Early Merfolk clothing assets and modular wardrobe development.

These are development features, not a finished continuous life simulation. Individual systems vary in maturity and are not all available in the public test build.

## Development roadmap

The internal master roadmap contains 39 phases and 82 major development tasks. The following is a condensed overview of the intended direction, not a completion checklist or a release promise.

| Stage | Planned work |
| --- | --- |
| Current foundations | Test calendar events, birthday aging and save compatibility. Refine life-stage artwork, movement, clothing and household interactions. |
| Next systems | Connect the calendar interface and game clock to everyday play. Expand life-stage transitions, skills, hobbies and cooking. |
| Social simulation | Relationships, memories, family formation, households, autonomous NPC behavior and off-screen simulation. |
| Everyday life | Education, careers, money, shopping, housing, transportation and health. |
| Fantasy world | Nine nations, thirteen supernatural clans, cultures, languages, neighborhoods, cities and migration. |
| Society and generations | Law and justice, government, politics, economic and demographic simulation, persistent family history and a world that continues across generations. |
| Release preparation | Integration, performance testing, accessibility, balancing, bug fixes and PC release preparation. |

Development priorities may change as features are tested and integrated. Future systems listed here should not be interpreted as already playable.

## Why Dubyuchi exists: making creative development more accessible

Dubyuchi is more than an attempt to build a life simulation game. It is also an ongoing experiment in how artificial intelligence can make ambitious creative projects more accessible to independent creators, particularly people who have ideas but lack the technical experience, resources, or team needed to bring them to life.

Game development requires many different skills: programming, illustration, animation, writing, interface design, sound design, and testing. Learning all of them takes considerable time. For someone working independently, the distance between imagining a world and being able to build it can be enormous. AI can help narrow that distance without taking away the need for creative direction, judgment, patience, or responsibility.

### Beyond the "AI slop" label

AI-generated work is a controversial subject, especially in art and gaming communities. Some of that criticism concerns real problems: low-effort mass-produced content, unreliable outputs, artists' rights, consent, attribution, and the displacement of creative workers. These concerns deserve serious discussion rather than dismissal.

At the same time, the use of AI alone should not determine whether a creative project is worth engaging with. A project made with AI assistance can still have an intentional design, a distinctive world, carefully considered mechanics, and years of development ahead of it. Conversely, using AI does not automatically make a project good.

Dubyuchi aims to demonstrate a different approach: iterative, transparent development in which generated work is reviewed, rejected, revised, tested, and integrated into a coherent creative vision. The goal is not to prove that AI can replace artists or programmers. It is to explore what people can create when technical barriers are reduced, and to encourage creative communities to evaluate projects on their actual design, execution, originality, and responsible development rather than on a label alone.

### Learning alongside AI in a changing creative landscape

We are living in an era in which artificial intelligence is developing rapidly. As these tools become more capable and influence how people create software, art, stories, and games, Dubyuchi takes the position that this is an important time to engage with the technology, understand it, and learn how to use it responsibly.

Rather than waiting for AI to mature before exploring its creative possibilities, Dubyuchi is being developed alongside that evolution. The project is a learning experience in itself: discovering what AI can and cannot accomplish, identifying its mistakes, improving how creative ideas are communicated, and learning how to turn generated work into functional, cohesive systems.

This means developing two things at once: the game itself and a better understanding of AI-assisted creation. As AI tools evolve, the project's development methods can evolve with them. The aim is not to accept every technological change uncritically, but to participate in that change with curiosity, critical judgment, and a willingness to learn.

Through open-source development, Dubyuchi hopes to make that learning process accessible to others, especially aspiring artists, writers, game developers, and independent creators who may not know where to begin. By sharing practical experiences, limitations, mistakes, and discoveries, the project aims to help others develop their own creative workflows instead of feeling excluded from the opportunities that emerging technologies may offer.

### Development principles

- **Accessibility:** Explore how AI-assisted tools can enable beginners and independent creators to pursue projects that might otherwise be beyond their current technical abilities.
- **Creative direction:** Keep decisions about the game's world, characters, systems, aesthetics, and priorities with the creator. Generated outputs are proposals to be evaluated, not automatically accepted.
- **Quality through iteration:** Review generated code and artwork, address defects, preserve visual consistency, and test systems rather than treating a first output as a finished product.
- **Transparency:** Be open about the project's extensive use of AI in programming and asset development, as well as its limitations and unfinished systems.
- **Respect for creative work:** Preserve applicable licenses and attribution, respect redistribution restrictions, and distinguish original project material from third-party contributions. AI assistance is not an exemption from these responsibilities.
- **Open learning:** Share the source code and, where practical, document development decisions, mistakes, and lessons so that others can learn from both the successes and failures.

### A wider creative community

The hope is that Dubyuchi can contribute to a creative environment where people with different levels of experience can experiment with game development without feeling that they must hide their use of AI. Artists, programmers, writers, traditional developers, and AI-assisted creators can have different workflows without needing to devalue one another's work.

The project is not intended to settle the debate about generative AI or speak for all creative communities. Its contribution is a concrete, evolving example of AI-assisted independent development. Constructive criticism of its code, artwork, design, and development practices is welcome, including criticism from people who are skeptical of AI.

## AI-assisted development and community

Dubyuchi is an AI-assisted independent game project. AI is used extensively to generate and revise code and artwork, troubleshoot problems and help implement game systems. The project owner directs the game design, reviews outputs, approves assets and maintains the project.

The public source offers a work-in-progress reference for Godot developers interested in layered pixel-art characters, clothing systems, needs, household interactions and life-simulation mechanics. These systems are not yet packaged as standalone plugins.

Feedback, reproducible bug reports and suggestions are welcome. Use [GitHub Issues](https://github.com/Emabis/Dubyuchi/issues) to report a problem, including the Godot version, steps to reproduce it and relevant errors or screenshots. Contributions to the code are welcome; please discuss substantial changes before submitting a pull request and do not include assets that cannot legally be redistributed.

## Support Dubyuchi

Help sustain the development of Dubyuchi through [GitHub Sponsors](https://github.com/sponsors/Emabis). Contributions support development tools, AI-assisted programming, testing, documentation and ongoing maintenance. Contributions of any amount are welcome.

### Sponsorship tiers

These are the planned monthly sponsorship tiers. Benefits will become available as the sponsorship setup and relevant game features are ready. Early access means packaged playable development builds, when available, rather than restricted access to the public source code.

| Monthly contribution | Tier | Benefits |
| --- | --- | --- |
| $1 | Community Supporter | Early access to development builds when available, sponsor-only development updates and community polls. |
| $3 | Dubyuchi Supporter | All previous benefits, optional permanent recognition in the game's supporter credits and experimental gameplay previews when available. |
| $5 | Development Supporter | All previous benefits, recognition under Development Supporters in the game credits and opportunities to participate in feature testing and provide feedback. |
| $10 | Project Sponsor | All previous benefits, permanent recognition under Project Sponsors in the game credits, optional recognition in this README and opportunities to submit future feature suggestions. |

### Fair sponsorship policies

- **No pay-to-win:** Sponsorship does not provide unfair gameplay advantages.
- **No permanent gameplay exclusivity:** Early-access gameplay is intended to become available to everyone when ready.
- **Permanent credits:** One paid month at an eligible tier ($3 or above) qualifies for optional permanent recognition in the corresponding game credits, even after cancellation. Supporters may choose a display name, username or pseudonym, or remain anonymous. Higher-tier recognition replaces the lower-tier listing.
- **No pressure:** Sponsorship is voluntary and can be canceled at any time.
- **Open-source commitment:** Public source code remains accessible without sponsorship.
- **Equal consideration:** Larger contributions do not purchase ownership, voting control over creative direction, guaranteed features or release dates.

Dubyuchi is in early development. Build availability, testing opportunities and credit implementation depend on development progress. Feedback, bug reports and code contributions are welcome from everyone, regardless of sponsorship.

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
