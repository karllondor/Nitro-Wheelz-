# Issue #109 · the garage with the A86 cars: loaded body and texture memory (desktop measurement)

Produced by `game/tests/a86_garage_probe.gd` (developer tool):
- it opens the **real `garage.tscn`**;
- it selects E30 (reference), then KITSUNE, then KAIJU;
- for each car it records which body GLB was loaded and the renderer's texture / video memory, and saves the
  screenshot the player sees.

Platform: Linux, Godot 4.7.2 GL Compatibility on Xvfb (software GL), 1280×720.

**This is NOT a phone measurement.** The frame times in the JSON come from software rendering and say
nothing about a Xiaomi.

## Which body the garage loads

The rule is `NitroGlbCar.showroom_hq_allowed()`, and it follows the existing RENDER QUALITY setting:
- HIGH / ULTRA load the HQ body. Desktop AUTO resolves to HIGH.
- MEDIUM / LOW keep the race body. The Android app's AUTO resolves to MEDIUM, the owner-approved phone default.

On the phone, choosing HIGH in Settings → Graphics shows the HQ garage body. The race always uses the
race body.

| render quality | car | body loaded | texture memory after selecting (MB) | first load (ms) |
|---|---|---|---:|---:|
| AUTO (desktop = HIGH) | E30 | e30_blessed.glb | 84.5 | 257 |
| | KITSUNE | **a86_kitsune_hq.glb** (4096 px) | 195.2 | 1 760 |
| | KAIJU | **a86_kaiju_hq.glb** (4096 px) | 207.2 | 1 381 |
| MEDIUM (= Android AUTO) | E30 | e30_blessed.glb | 112.5 | 346 |
| | KITSUNE | a86_kitsune.glb (2048 px) | 161.8 | 681 |
| | KAIJU | a86_kaiju.glb (2048 px) | 161.8 | 472 |

The first measurement, before the fixes below, was:
- the HQ scene stayed in the static cache, so KITSUNE then KAIJU raised texture memory to 410 MB;
- the HQ albedo was uncompressed, so the first load of KITSUNE took 3.0 s.

Two changes in `glb_car.gd` and the texture imports fix that:
- HQ bodies are no longer kept in the static scene cache, so switching cars frees the previous one;
- the HQ albedo is VRAM-compressed: ETC2 / ASTC on Android, S3TC on desktop.

The HQ mask stays lossless, because its blue channel carries the lamp tags.

Files: [AUTO/garage_probe.json](AUTO/garage_probe.json) · [MEDIUM/garage_probe.json](MEDIUM/garage_probe.json) ·
HQ garage screenshots `AUTO/garage_<car>.jpg`.

![KITSUNE HQ garage](AUTO/garage_a86_kitsune.jpg)
![KAIJU HQ garage](AUTO/garage_a86_kaiju.jpg)
