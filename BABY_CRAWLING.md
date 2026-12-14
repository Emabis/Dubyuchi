# Baby crawling

Run the Godot project, enter **New Life**, and select **Baby Movement Test** to try crawling in the Bedroom immediately. The test uses a temporary copy of your character at age one. In the regular Bedroom, select a household member who is one year old to use the same movement.

- **Arrows or WASD** move. Hold a direction while sitting to get onto hands and knees, then crawl. Release the keys to stop on all fours.
- **Space** or the **Crawl / Sit** button changes posture.
- **View Back / View Front** turns the Baby while stationary. Vertical movement also updates facing.

The Baby starts seated on room entry. The existing Bedroom save records the world position. Loading restores that position and starts the Baby seated.

The new artwork is in `assets/characters/crawling_baby`. The Bedroom uses `scripts/characters/foundation/crawling_baby.gd` for layered poses and collision-aware movement. The approved sitting PNGs supply the seated pose and transition endpoint.
