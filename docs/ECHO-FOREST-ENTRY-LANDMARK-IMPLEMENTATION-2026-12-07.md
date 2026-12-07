# Echo Forest Entrance Landmark — Graybox Implementation

## Purpose

The village-to-echo route physically reached the forest platform, but its final transition relied only on the incoming trail stones and the forest floor. This made the destination boundary visually weak when approaching from the village.

## Implementation

- Added `scenes/encounters/echo_forest_entry_landmark_graybox.tscn`.
- Two low-poly listening trees frame the south entrance, with inward-facing branches and muted foliage.
- The landmark is placed just beyond the final village route stone, inside the existing EchoForest ground footprint.
- The opening remains at least 3.5 metres wide.
- All geometry is visual-only. No collision, trigger, camera behavior, encounter logic, or player movement has changed.

## Validation

- Added `tests/world/echo_forest_entry_landmark_test.gd` to Godot Runtime Validation.
- The test checks chapter integration, entrance placement, tree silhouettes, clear width, collision-free traversal, proximity to the final route stone, and containment within the forest ground.
- Android camera readability still requires device review; this is a graybox landmark, not final art.
