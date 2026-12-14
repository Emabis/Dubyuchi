# Dubyuchi Life-Stage and Furniture Scale Plan

Status: planning baseline. This document does **not** resize the current toddler,
toddler bed, collisions, or furniture.

## Fixed world rule

- The world uses one physical scale. Furniture never changes size because a
  different character interacts with it.
- Character art is authored at a life-stage-specific native height, then shown
  with the same integer Godot display multiplier (`4x` for the current test
  character).
- Pixel art uses nearest filtering. Avoid fractional display scaling.
- Measure visual height from the standing foot baseline to the top of the head;
  transparent canvas padding is not part of the measurement.

## Character size ladder

The current toddler is the locked `1.00` reference. Future stages should be
authored to the ladder instead of enlarging the toddler sprite.

| Life stage | Relative visual height | Design-height target | At 4x in world | Notes |
|---|---:|---:|---:|---|
| Toddler | 1.00 | 64 px | 256 world px | Current reference; no resize in this pass |
| Child | 1.22 | 78 px | 312 world px | Taller limbs, still childlike head/body ratio |
| Teen | 1.50 | 96 px | 384 world px | Uses standard furniture |
| Adult | 1.625 | 104 px | 416 world px | Primary standard-world reference |
| Elder | 1.56 | 100 px | 400 world px | Same adult furniture; posture may lower visible height |

Allowed production tolerance is approximately ±3% for hairstyle, footwear, and
posture. Collision size follows the body/feet, not hair volume.

## Furniture size classes

| Class | Intended users | Bed target | Dresser/counter rule |
|---|---|---|---|
| Toddler | Toddler | Current toddler bed remains toddler-only; usable sleeping length must be at least 1.35× toddler visual height | Top should land around standing toddler chest/shoulder height, not adult waist height |
| Child | Child | Child bed may be between toddler and standard length | Child-height storage may be used, but standard storage can remain reachable through interaction anchors |
| Standard | Teen, adult, elder | Sleeping length target 1.30–1.45× adult visual height | Standard dresser/counter dimensions are authored against adult height |
| Large | Multiple occupants / premium furniture | Wider than standard; length does not depend on current actor | Keeps its own collision, anchor, and use positions |

The current toddler bed is not promoted to a universal bed. A future standard
bed must be a separate asset/scene with its own physical dimensions.

## Scene configuration contract

Every scalable furniture scene should expose these independently of its PNG:

- `size_class`
- `display_scale` (integer-friendly, configured per asset—not per actor)
- `collision_size`
- `interaction_position`
- use markers such as `sleep_position`, `sit_position`, or `open_position`
- `object_id`

Changing a furniture display scale requires checking its collision and markers
in the same scene. Clean/open/messy variants of one object must share the same
canvas, origin, scale, and baseline.

## Approval gates before broader furniture production

1. Build one child, teen, and adult standing silhouette at the target heights.
2. Place all five life stages on the same floor baseline beside the current
   toddler bed, one planned standard bed, a door, and a standard dresser.
3. Confirm the adult:toddler ratio visually before changing existing assets.
4. Lock standard door, counter, chair-seat, and bed dimensions.
5. Only then author large batches of non-toddler furniture.

This prevents the current toddler or toddler bed from silently becoming the
world-wide scale standard.
