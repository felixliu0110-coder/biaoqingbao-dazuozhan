# Village Exit Threshold — Graybox Implementation

## Purpose

The village footprint and the village-to-echo trail previously met only through ground geometry. Although the route was physically continuous, there was no strong visual moment that told the player they had left the village and entered the wider forest path.

## Implementation

- Added `scenes/encounters/village_exit_threshold_graybox.tscn` to the shared first-chapter world.
- A low-contrast ground strip marks the village's southern boundary at world z=3.
- Two wooden posts and a simple lintel frame the existing walking trail near x=11.2.
- The opening remains wider than 3.2 metres. All pieces are visual-only and have no collision.
- The route, player movement, camera, village footprint and encounter triggers are unchanged.

## Validation

- A dedicated runtime scene test checks the threshold's integration, boundary alignment, opening width, visual geometry, route proximity and absence of collision nodes.
- The test is registered in Godot Runtime Validation.
- This is a graybox readability improvement, not final environment art. Actual Android camera readability still needs device review.
