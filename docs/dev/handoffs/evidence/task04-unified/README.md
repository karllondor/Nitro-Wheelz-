# Task 04 · Local viewport evidence

Godot 4.7.2 `ed1daf0bf`, Linux x86-64, X11 and Mesa llvmpipe. The portrait results use simulated viewports. The capture matrix contains 48 native-size frames from the actual Home, Track Select, Settings, Developer, race HUD and Pause scenes.

- [Capture matrix](viewport-verification.csv)
- [Portrait Home, 720 × 1280](portrait-menu-720x1280.png)
- [Desktop gameplay, 1920 × 1080](desktop-hud-1920x1080.png)
- [Digital portrait gameplay, 1080 × 2400](portrait-digital-hud-1080x2400.png)
- [Five simulated portrait touch traces](portrait-touch-traces.json)
- [13 rendered digital-HUD states with measured RPM](digital-portrait-states.json)

The trace harness used the digital portrait view and matched all 55 steering, GAS, BRAKE and handbrake transitions and the full hit-geometry dictionaries from Task 03's most recent trace. The newer pause/restart check covers neutral contacts when pausing and while restarting with GAS and handbrake held.
