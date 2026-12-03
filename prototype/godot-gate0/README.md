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
Source files have been authored and statically reviewed only. They have **not** been opened by Godot, parsed by the engine, exported, installed or tested on an Android device. Treat all results as NOT TESTED until real evidence is recorded.

## Known limitations
- This is a movement/camera/input smoke test, not the final controller.
- No jump button is included intentionally; Gate 0 isolates the editor/build/input chain.
- Touch input is handled by a full-screen Control. If the Android editor or a device intercepts gestures unexpectedly, record the exact behavior before changing the implementation.
- Renderer compatibility and sustained performance must be measured on the actual device.
