# MemeBattle Gate 0 — Godot Android starter

This is a disposable technical-validation project, not the production game.

## Scope
- Godot 4.x / GDScript
- Mobile renderer as the first test
- A flat 3D ground, capsule player and third-person spring-arm camera
- Left-side virtual joystick movement
- Right-side camera drag
- No jump, abilities, NPCs, save system, final assets or chapter content

## Open
Open this folder as a Godot project. The project entry is `project.godot`.

## Device test order
1. Open and save the project in Godot Android Editor.
2. Run the scene inside the editor.
3. Confirm left-side touch moves the capsule and right-side touch rotates the camera.
4. Export a debug APK using the non-Gradle Android export path.
5. Install and launch the APK; repeat the touch test.
6. Back up the project, restore it to a clean folder, reopen and export again.

## Important status
Validation status (2026-12-03): this exact Gate 0 project has been imported, opened and run on an iQOO 13 using Godot Android Editor 4.8 RC1. The main scene, left movement touch, right camera drag, simultaneous two-finger control, standalone non-Gradle APK export/install/launch, restart, and clean-directory recovery/re-export have been user-tested successfully. The APK was also run for about 10 minutes without obvious issues (FPS and temperature were not measured). These results apply only to the tested 4.8 RC1 build and this minimal smoke-test project; they do not establish stable-version compatibility, long-session editor stability, production controller quality, or full-game readiness. See `docs/GATE-0-IQOO13-TEST-RECORD-v0.1.md` for itemized evidence.

## Known limitations
- This is a movement/camera/input smoke test, not the final controller.
- No jump button is included intentionally; Gate 0 isolates the editor/build/input chain.
- Touch input is handled by a full-screen Control. If the Android editor or a device intercepts gestures unexpectedly, record the exact behavior before changing the implementation.
- Renderer compatibility and sustained performance must be measured on the actual device.
