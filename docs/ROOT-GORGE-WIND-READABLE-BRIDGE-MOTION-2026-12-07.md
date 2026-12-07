# Root Gorge Wind-Readable Bridge Motion — 2026-12-07

## Change

The root bridge now communicates wind pressure through two separate visual signals:

- A small continuous sway communicates that the bridge is physically exposed.
- A directional mean lean follows normalized wind pressure, building as the gust strengthens and easing back toward level during the safe weak-wind window.

The directional lean is deliberately subtle (default maximum 1.2 degrees) and is layered on top of the existing motion amplitude. Stable passage still reduces sway to the authored stable amplitude; it does not erase the wind signal or change passage authority.

## Gameplay intent

Players should be able to read the environmental timing from the bridge itself instead of relying only on a UI prompt or an explanation. The stronger directional lean previews increasing wind load; the return toward level helps communicate the safer crossing window.

## Authority and safety boundaries

- `WindCycleController` remains the source of normalized wind pressure.
- `RootBridgeController` remains the sole authority for passage stability.
- `RootBridgeMotionController` only presents those facts through the existing AnimatableBody3D deck.
- No player movement, tether validity, companion anchor fact, route evidence, or gate acceptance rules are changed.
- Run end clears both sway amplitude and directional lean, then restores the authored rest rotation.

## Verification

The bridge motion test now checks that high pressure produces a directional lean, weak wind eases it nearly flat, a returning gust restores it during the same run, and run end clears the lean. Automated checks do not replace Android visual acceptance; the lean's screen readability and comfort still need real-device observation.
