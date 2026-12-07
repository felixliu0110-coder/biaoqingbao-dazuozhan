# Echo Forest Exploration Route — Graybox Implementation

## Purpose

The forest's first two observation positions were connected, but the route toward the wrong hollow and its opposite-side observation point was visually weak. Players could reach the later experiment without a clear spatial continuation from the delayed-echo viewpoint.

## Implementation

- Added `HollowApproachPath` to `scenes/encounters/echo_forest_graybox.tscn`.
- Five low-profile graybox stones guide the player from the delayed-echo observation pad toward the hollow observation pad.
- The stones bend around the hollow tree rather than crossing its trunk silhouette.
- The route remains inside the existing forest platform footprint.
- Stones are visual-only MeshInstance3D nodes. No collision, trigger, player guidance lock, camera behavior, or encounter logic was added.
- The existing optional quiet seed remains off the main route, preserving it as a side discovery rather than turning it into a mandatory waypoint.

## Validation

- Added `tests/world/echo_forest_exploration_route_test.gd` to Godot Runtime Validation.
- Checks route endpoints, five stone markers, spacing, low profile, platform containment, visual-only collision behavior, and clearance around the hollow tree.
- This validates authored graybox geometry only. Mobile readability and actual player navigation still require device review.
