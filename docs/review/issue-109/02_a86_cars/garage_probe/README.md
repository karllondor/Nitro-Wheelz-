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

## Session check: ten switches, leave the garage, enter again

Produced by `game/tests/a86_garage_session_probe.gd` in the real garage, after a warm-up (E30 → KITSUNE → KAIJU):
1. ten switches KITSUNE ↔ KAIJU;
2. leave the garage (scene freed), enter again, two more switches;
3. step 2 a second time.

After every step it records texture / video memory, Godot objects and resources, and the sizes of the static caches
(`_scenes`, `_converted`). Results: [session/AUTO](session/AUTO/garage_session.json) ·
[session/MEDIUM](session/MEDIUM/garage_session.json).

**Found and fixed:** at HQ, the static material cache `_converted` grew by 2 entries on every switch and never
shrank (10 → 42 entries over the session; +2 objects per switch).
- Cause: HQ bodies are loaded fresh, so their source materials are new objects each time. The cache key
  (material instance id) never repeated, and the converted copies stayed alive.
- Fix: the materials of an uncached HQ body are no longer stored in that cache (`_no_material_cache` in
  `glb_car.gd`).
- That also removed the extra 12 MB KAIJU used to show (207.2 → 195.2 MB).

**After the fix, values are identical at every step:**
- **AUTO (desktop = HIGH, HQ):**
  - KITSUNE 195.2 MB, KAIJU 195.2 MB texture memory;
  - objects 2 526 / 2 510, resources 346 / 338;
  - `_converted` 6 entries all session;
  - after leaving the garage: 82.4 MB, and the same values on every re-entry.
- **MEDIUM (= Android AUTO, race body):**
  - 161.8 MB with either car;
  - objects 2 519 / 2 513, resources 342;
  - `_converted` 7;
  - after leaving: 157.0 MB. The race bodies stay in the scene cache by design, because the race loads them.

Desktop software GL; NOT a phone measurement.
