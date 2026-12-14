# Dubyuchi

Dubyuchi is a pixel-art life simulation built in Godot 4.7. The project opens at [the title screen](scenes/title_screen.tscn).

## First launch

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

The new files in `assets/` work alongside the original v30 asset pack. The packed assets are a snapshot. To track later art edits, add the changed files explicitly with `git add -f -- assets/path/to/file`. Keep the original pack together.
