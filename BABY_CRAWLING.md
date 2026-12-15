# Baby Foundation • Phase 5B.5

Open the project in Godot 4.7 and press F5. Continue through the title to New Life and select **Baby Foundation**. You can also open `scenes/test_rooms/baby_foundation.tscn` directly with F6.

| Input | Action |
| --- | --- |
| Arrows or WASD | Crawl or walk while carrying |
| Space | Switch between sitting and crawling |
| F | Switch between available views |
| L | Lie down or get up. Sitting leads to the back, crawling leads to the tummy. |
| B | Fall asleep from lying on the back, or wake up |
| E | Pick up or put down |
| R | Reset posture and release the baby |
| Esc | Return to New Life |

**Appearance** selects one of eight carriers, separate skin tones, hairstyles, hair colors and baby equipment. **Place** cycles through sitting, back and tummy. The back-lying and sleep sequences have only their supplied front view. Use the isolated test scene for carrying. The room uses temporary CharacterData and leaves the player's saved appearance alone.

The underlying age-one save identifier stays `infant`. No save conversion or Phase 6 progression is included.
