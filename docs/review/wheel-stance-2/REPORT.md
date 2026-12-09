# Wheel stance 2 — stretched tyres, drift camber, wheels out of the arches, steering kits (2026-12-09)

Owner brief (photos 1-4 and the phone screenshots): stretched tyres like photo 1 on every car with new rims, the
old rims made to look like the new ones, drift camber like photos 2 and 3, steering like photo 4 (tuning tiers:
STANDARD = what the game had, Odessa CNC = sport, WiseFab angle kit = pro), the wheels out of the arches on all
cars, and the black strips on a bumper. All of it is cosmetic: handling, scoring, saves, progression and
multiplayer are untouched.

## What changed
- Wheel Factory 2.0 (`wheel_factory2.py`, `build_wheels_v2.py`): five stretched fitments (tyre section 35-60 mm
  narrower than the rim, so the lip stands proud and the sidewall leans in) and two new designs, MESH SILVER and
  TRI-03 GUNMETAL (atlas slots 4-5). The A86 cars share two sizes (185/55 R16 on 9.5J front, 215/45 R17 on 11J rear;
  KITSUNE's rear is scaled 0.96). E30 195/45 R16 9J, Lada 185/35 R18 9J, RYU-32 215/35 R20 10J.
- The five legacy wheel ids (signature E30, Lada 5-spoke, Lada mesh, RYU 5-spoke, NW deep dish) now ALIAS a v2
  design in `wheels_v2.json` (`ALIASES` in `build_wheels_v2.py`). Ids, saves and the signature presets are unchanged;
  the legacy GLBs stay on disk. Delete an alias entry to bring the old wheel back.
- Existing v2 GLBs are byte-identical; only the atlas PNGs and `wheels_v2.json` changed (new slot content).
- Car data (`game/cars/*.json`, `models/*.json`): camber F/R KAIJU -5/-7, KITSUNE -4.5/-6, E30 -4/-6, Lada -3.5/-5,
  RYU-32 -4/-6; `wheel_out_m` (visual hub offset, 15-30 mm); the A86 fitment keys.
- `glb_car.gd`: `wheel_out_m`, the steering kits (`game/cars/steering_kits.json`: STANDARD gain 1.0 / Odessa CNC
  1.3, cap 48 deg, kingpin 4 deg / WiseFab angle kit 1.6, cap 58 deg, kingpin 7 deg), `set_steering_kit(id)`,
  `visual_steer()`. The kingpin lean puts more negative camber on the OUTSIDE wheel and less on the inside one.
  The drawn angle of the kits exceeds the drive model's 36 deg lock: the physics lock is NOT changed, so the kits
  are a look until the owner decides on a handling change.

## Tests (desktop, headless, measured)
PASS: wheel_stance_test (new), wheel_factory_v2_test, factory_models_test, e30_factory_car_test, a86_cars_test,
tools/check_project.py. Budgets raised on purpose, because the v2 wheels are heavier than the flat legacy ones:
factory_models_test 42 000 -> 51 500 triangles (RYU-32 47.8 k, the AI FLAME body 50.6 k) and 8 -> 20 draw calls,
e30_factory_car_test 10 -> 22 draw calls and 42 000 -> 52 000 triangles. The width checks allow the stance poke.
NOT RUN: the full `run_godot_checks.sh`, any phone, APK, frame time, owner acceptance.

## Evidence
`stance_all_cars.jpg` (front and rear of the five cars, Blender, the game's mount order and data) and
`new_wheels_stretched.jpg`. Renders of models, not photos.

## Open
- The black strips on a bumper: no stray black geometry found in the A86 renders; need the exact car and spot.
- Replay Studio sets the front wheels directly (`replay_stage.gd`), so replays show STANDARD steering, no kingpin.
- The kits are not wired to the tuning UI (its APPLY is unavailable) or to the saves.
- Camber/out values are my reading of the photos; tune in the car JSON.
- Phone check of the poke and the draw-call increase (about +4 visible calls per non-A86 car).
