# Wheel stance 2 — stretched tyres, drift camber, wheels out of the arches, steering kits (2026-12-09)

Owner brief (photos 1-4 and the phone screenshots): stretched tyres like photo 1 on every car with new rims, the
old rims made to look like the new ones, drift camber like photos 2 and 3, steering like photo 4 (tuning tiers:
STANDARD = what the game had, Odessa CNC = sport, WiseFab angle kit = pro), the wheels out of the arches on all
cars, and the black strips on a bumper. Round 1 was cosmetic only. Round 2 (below) makes camber / spacers / steering kits player-installable and the
kits a real handling upgrade, at the owner's request.

## Round 2 (owner feedback, same day)
- **Tyre profile**: a stretched sidewall is now a straight diagonal from the rim protector to the shoulder with a
  slight OUTWARD bulge (`tyre_half_profile`, `stretch` fitments). The first version had an S-curve that read as a
  concave dent. Only the stretched GLBs changed; non-stretched wheels are byte-identical.
- **Rear camber halved** (rear/front): KAIJU -3.5 / -5, KITSUNE -3 / -4.5, E30 -3 / -4, Lada -2.5 / -3.5, RYU-32 -3 / -4.
- **Black strips**: they were the procedural wheel-well LINER of the A86 (`arch_liner` in `a86_recipe.py`): a 200-degree
  band that reached below the hub line and out to the old tyre face, so it stuck out of the fender outline (rear
  and front arches, both cars). It now covers 15..165 degrees only and its outer edge follows the body skin lip per
  angle (4 mm behind it). A86 KAIJU + KITSUNE GLBs rebuilt (deterministic: the unchanged pipeline reproduced the old
  GLB byte for byte before the change). A tiny amber sliver can still show at the rear top of an arch at a low angle.
- **Player stance** (`car_stance.gd`, new): camber -9..0 deg in 0.5 steps and spacers 0..40 mm in 5 mm steps PER AXLE,
  and the steering kit, saved per car in its OWN file `user://nitro_stance.cfg` (garage / cosmetics saves untouched).
  `CARS.make` fits it to the player's car (not to remote cars); `glb_car.apply_stance` draws it live.
- **Garage**: TUNING & UPGRADES has two new tabs, STANCE (LESS / MORE per axle for camber and spacer, RESET) and
  STEERING (kits install when picked). The preview camera flies to the axle being changed (front or rear); on the
  steering tab it shows the front wheel turned to the kit's lock from above and in front. Dragging orbits round the wheel. The view is one low front-outside three-quarter shot (owner's reference screenshot); the front wheel shown turns OUTWARDS (left).
- **Kits are a real handling upgrade**: `steering_kits.json` `lock_add_deg` (rest / 72 km/h / 162 km/h) is added to
  the player's drive model in `CARS.configure_model` (race, park, events). STANDARD adds nothing, so every
  existing number is unchanged. ODESSA CNC +6.5 / +4 / +1.5 deg (42 / 26 / 10 deg), WISEFAB ANGLE +16.5 / +9 / +3.5 deg
  (52 / 31 / 12 deg). Grip, power and everything else are not touched. The wheels are DRAWN at the real lock.
- **Replay**: `replay_stage.gd` now calls `show_steer` (kit kingpin camber included) and fits the player's installed
  stance; the recording already stores the drawn wheel angle. A take recorded with one kit and viewed after
  installing another shows the new kit's camber on the recorded angle (replay meta not changed).

## What changed
- Wheel Factory 2.0 (`wheel_factory2.py`, `build_wheels_v2.py`): five stretched fitments (tyre section 35-60 mm
  narrower than the rim, so the lip stands proud and the sidewall leans in) and two new designs, MESH SILVER and
  TRI-03 GUNMETAL (atlas slots 4-5). The A86 cars share two sizes (185/55 R16 on 9.5J front, 215/45 R17 on 11J rear;
  KITSUNE's rear is scaled 0.96). E30 195/45 R16 9J, Lada 185/35 R18 9J, RYU-32 215/35 R20 10J.
- The five legacy wheel ids (signature E30, Lada 5-spoke, Lada mesh, RYU 5-spoke, NW deep dish) now ALIAS a v2
  design in `wheels_v2.json` (`ALIASES` in `build_wheels_v2.py`). Ids, saves and the signature presets are unchanged;
  the legacy GLBs stay on disk. Delete an alias entry to bring the old wheel back.
- Existing v2 GLBs are byte-identical; only the atlas PNGs and `wheels_v2.json` changed (new slot content).
- Car data (`game/cars/*.json`, `models/*.json`): camber F/R (round 1; the rear was halved in round 2, see below) KAIJU -5/-7, KITSUNE -4.5/-6, E30 -4/-6, Lada -3.5/-5, RYU-32 -4/-6; `wheel_out_m` (visual hub offset, 15-30 mm); the A86 fitment keys.
- `glb_car.gd`: `wheel_out_m`, the steering kits (`game/cars/steering_kits.json`: STANDARD gain 1.0 / Odessa CNC
  1.3, cap 48 deg, kingpin 4 deg / WiseFab angle kit 1.6, cap 58 deg, kingpin 7 deg), `set_steering_kit(id)`,
  `visual_steer()`. The kingpin lean puts more negative camber on the OUTSIDE wheel and less on the inside one.
  The drawn angle of the kits exceeds the drive model's 36 deg lock: the physics lock is NOT changed, so the kits
  are a look until the owner decides on a handling change.

## Tests (desktop, headless, measured)
PASS: wheel_stance_test (extended: saved stance, clamps, live apply, replay `show_steer`, kit tiers in the drive model,
reset), garage_stance_test (new: the garage tabs, per-axle steps, camera at the wheel, kit install, other cars
untouched, camera returns), creative_tools_test GARAGE_ONLY=1, wheel_factory_v2_test, factory_models_test,
e30_factory_car_test, a86_cars_test, tools/check_project.py. creative_tools_test without GARAGE_ONLY fails at
"empty terrain enables Drive" in the TERRAIN editor, which this work does not touch (not checked on main).
Budgets raised on purpose, because the v2 wheels are heavier than the flat legacy ones:
factory_models_test 42 000 -> 51 500 triangles (RYU-32 47.8 k, the AI FLAME body 50.6 k) and 8 -> 20 draw calls,
e30_factory_car_test 10 -> 22 draw calls and 42 000 -> 52 000 triangles. The width checks allow the stance poke.
NOT RUN: the full `run_godot_checks.sh`, any phone, APK, frame time, owner acceptance.

## Evidence
`stance_all_cars.jpg` (round 1 values, rear camber now halved; front and rear of the five cars, Blender, the game's mount order and data) and
`new_wheels_stretched.jpg`. Renders of models, not photos.

## Open
- NOT RUN: any phone, APK, frame time, the full `run_godot_checks.sh`, owner acceptance.
- Kits change lap times: a WISEFAB car turns in much harder and holds deeper angles. If scores or leaderboards must
  stay comparable, the kit needs a score class or a cap; decision for the owner. Multiplayer: each player's own
  kit applies to their own sim only; the other player's car is drawn with STANDARD.
- New wheel designs from the old ones (more patterns): the wheel atlas (1024 px) has no free 256 px slot left for a new
  face bake; more designs need a bigger atlas, which rebuilds all 24 wheel GLBs.
- Camber/out values are my reading of the photos; tune in the car JSON, or let the player tune in the garage.

## Round 3: grip from stance (owner request)
`car_stance.gd` `grip_factor`: camber grips best near -3 deg (square-law cost away from it), a spacer adds grip up to
20 mm and less beyond. The car's own stance = exactly 1.0, so nothing changes until the player moves a value. Applied
to the player's front_grip / rear_grip / rear_slide_grip in `CARS.configure_model`; the garage shows the per-axle
grip % and a hint. The coefficients (0.004 per deg squared, 0.08 % per mm) are tuning estimates. Buttons are - / +.
