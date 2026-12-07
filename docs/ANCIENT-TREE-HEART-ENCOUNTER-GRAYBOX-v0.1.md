# Ancient Tree Heart — Encounter Graybox v0.1

## Purpose

This is the first authored playable-space implementation of the bounded mimic prototype, integrated into Chapter 01 rather than remaining a detached controller test.

The player moves to a clear destination. The mimic snapshots that destination and marks it with a ground-level ring. During the visible preparation, the real root landing pad slides sideways with its collision shape. The mimic executes the old destination and records that the landing condition no longer matches.

The mimic only observes player movement inside a local 7-meter radius; it does not monitor the whole chapter. It does not retarget, teleport, damage the player, or lock the camera. The player remains free to move and look around while the sequence plays.

## Graybox composition

- A low-poly tree trunk and root branch identify the encounter.
- A physical root landing pad is an `AnimatableBody3D` with physics synchronization enabled; its mesh and collision shape move together, allowing the player body to inherit platform motion.
- The mimic has a capsule body, head, two pivoted arms and two visible hands. Each hand has a palm, four fingers and an opposing thumb; the arms swing during copied movement so the hands visibly travel with the gesture.
- A ground-level target ring marks the copied destination during preparation.
- The encounter is placed in the north-west open area of the existing first-chapter ground at world position (-9, 0, -7), away from the village, gorge and scare camp footprints.

## Current limits

This is a first playable-space graybox, not final art or a complete puzzle. The pad movement is a scripted authored beat. It does not yet support player grabbing or manually repositioning the root. Android visual readability and the route into this space still require device validation.

## Chapter continuity

When the mimic completes a stale copy whose remembered root-pad condition has moved, the encounter confirms the durable milestone observed_mimic_stale_copy. On a later laugh reaction near A-Xiao, the companion can connect this event with the already witnessed stale echo and applause misunderstanding. The moved root pad is reconstructed from that milestone after scene restoration.

A short discovery toast identifies this first mimic insight as “发现记录 · 旧落点” and states “它记住了位置，却没记住条件。” It reuses the existing discovery feedback presenter and does not add another HUD panel.


## Player resolves the real condition

After witnessing the mimic complete its stale copy, the player can physically jump onto the root landing pad in its new position. The encounter checks the CharacterBody3D's actual floor collision against that exact `AnimatableBody3D`; merely standing nearby or touching the old target does not count. On valid contact it saves found_true_root_landing and reveals the small ochre root-heart core on the pad. The core and shifted pad are reconstructed from saved milestones. A-Xiao can acknowledge the player's own verification rather than simply explaining the mimic's mistake. This remains a graybox interaction; jump reachability, collision feel and visibility still require Android device validation.


## Grove ground footprint (2026-12-07)

- The encounter now instantiates its authored 8 × 8 metre `GroveGround` as a visual-only clearing mesh. The continuous chapter ground already provides collision beneath it, so the clearing deliberately does not add a second coplanar collider.
- The visible mesh top is flush with the chapter ground plane. This makes the clearing boundary readable without introducing duplicate floor contacts or a hidden physical step.
- The scene regression test checks the clearing footprint, top-surface height and absence of duplicate collision geometry. This structural and physics validation does not claim Android visual acceptance.

## Village-to-grove transition (2026-12-07)

- Added `scenes/encounters/village_to_ancient_tree_path_graybox.tscn`, a four-segment, broad, ground-level visual trail from the village's western opening toward the ancient grove.
- The trail is visual-only: it adds no collision, jump requirement, camera behavior or movement constraint. The player can continue walking freely across the shared chapter ground.
- The grove floor now uses a muted earth/leaf material distinct from the tree-bark material, helping its walkable footprint read as a small clearing rather than a large piece of bark.
- The new route is integrated into `first_encounter_graybox.tscn` and covered by a dedicated scene/integration test in Runtime Validation.
- Visual readability and route discovery on Android remain unverified until real-device review.

## Character hand readability pass (2026-12-07)

- The village residents now have explicit four-finger-and-thumb geometry on both hands; A-Xiao's village observer has the same hand detail.
- The main chapter A-Xiao hand silhouette is enlarged and the fingers are brought slightly forward and downward so they do not merge into the arm silhouette at the authored graybox scale.
- The three scare-camp performers retain separate five-digit hands; their finger geometry is enlarged and brought forward to improve silhouette separation during bows.
- Regression coverage now checks all village hand digits and verifies that individual finger meshes follow the resident arm animation. Scare-camp tests already check five digit meshes per hand and moving hand positions.
- These are graybox geometry and motion checks, not proof of visibility on every Android screen size or camera angle. The user's prior on-device report that hands were not visible remains an open visual acceptance item until a real screenshot/device review is performed.

### Finger silhouette correction (2026-12-07)

- The first five-digit pass used finger capsules wide enough to overlap at the graybox hand scale. That can read as a mitten or an undifferentiated palm even when five meshes exist.
- Main A-Xiao fingers are now 0.035 m radius with wider spacing and a more forward palm-facing position; the opposing thumbs sit farther out and rotate away from the finger row.
- Village character fingers are 0.03 m radius; scare-camp performer fingers are 0.028 m radius. Their hand tests now assert the narrower geometry rather than only counting nodes.
- This corrects the known geometric crowding risk. It still does not certify on-device visibility; a screenshot from the actual Android camera remains the final acceptance criterion.

- The ancient-tree mimic's own hands were also checked in this pass: its finger capsules had the same crowding risk. They are now 0.028 m radius, slightly spread apart and brought forward; the encounter test asserts the new digit width.

## Observation threshold correction (2026-12-07)

- The mimic previously reacted to any player displacement above 0.45 m inside its radius. That was too sensitive for ordinary joystick correction and casual traversal, making it possible to trigger the encounter without deliberately engaging with the mimic.
- The authored threshold is now 0.9 m. Small incidental drift is ignored; a deliberate move still starts the copied-action beat. Runtime coverage explicitly checks both a sub-threshold nudge and the subsequent intentional movement.
- This is a trigger-quality correction, not a camera lock or forced approach. Player movement and camera look remain independent.
