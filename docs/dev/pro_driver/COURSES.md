# NITRO PRO DRIVER 1.0 — course and car roster (issue #157)

Resolved by `game/scripts/labs/pro_driver/pro_fixtures.gd`. No course is invented, edited or
substituted; every trial records the course file's SHA-256 (`track_sha256`), the car profile hash
(`car_profile_sha256`) and the race model fingerprint (`physics_sha256`). Values below were
identical in every trial of the matrix (all workers, all seeds).

Conditions: SUMMER, dry asphalt, physics mode `ARCADE_PLUS` (the isolated profile's defaults,
recorded per trial as `env.season` / `env.physics_mode`), Godot 4.7.2-stable, 120 Hz physics.

## Courses

| Key | Course (real ID) | Kind / direction | Length | Width | Min radius | Elevation | File SHA-256 |
|---|---|---|---|---|---|---|---|
| `sweepers` | `res://tracks/benchmark_sweepers.json` (`benchmark_sweepers`) | closed circuit, 3 laps, the course's own direction from its start line | 294.6 m | 23 m | 19.4 m | 0 m | `cac5993771854b66de51a246f838647fdc46971c330891bffcb0aa477d70eb0d` |
| `fuji` | `res://tracks/fuji_speedway_short.json` (`fuji_speedway_short`) | closed circuit, 3 laps, own direction | 1286.0 m | 24 m | 19.1 m | 9.5 m | `b3e39f47462c54893fd9c1c446240fa6e37a5b639aca06fc7036c221a1ae2227` |
| `cargo` | Drift Park `res://tracks/nitro_wheelz_park.json`, QA70 **Cargo Crossover V6** (`nitro_wheelz_park/cargo_crossover_v6`) | open, ordered gates (28), decks and jumps, the Park's own START CARGO RUN / finish | 1314.3 m | 7 m paint lanes | 4.7 m | 4.2 m | `1a6d4532e8cef53086941efa83dedd99cb221185f0bf4edac5ba39d0cf43ef64` |
| `touge` | TOUGE MOUNTAIN route `route_7` (see below) | open route, start → finish | 767.5 m | 12 m | 20.0 m | 44.6 m | `d4e2f517cc7b43edc271c3225a561b2f3ec73364c80943e1b0395c21799cfd40` |

### Cargo Crossover V6

The Park venue is loaded normally (Park mode `free`). The measured run is the game's own CARGO
RUN: the driver drives the car from the Park spawn to the CARGO START box (`NitroProTransfer`,
real inputs, A* over the Park's own contact geometry — not part of the measured run), stops, and
presses the real START CARGO RUN action. Validity, gate order, missed gates and score come from
the Park's own `cargo_run` (`run_finished`), never from the driver. Decks, walls, containers and
jumps are the unchanged V6 layout; nothing is redesigned.

### Touge — choice and rationale

The repository has no built-in touge circuit file; Touge routes are produced by the production
terrain-first generator. The LAB therefore uses the route the production generator
(`terrain_track.gd` `generate_route`, the same function the Track Builder's AUTO uses for a ROUTE
on TOUGE MOUNTAIN with the 12 m ROAD surface) produces for terrain `jp_touge` seed 7 and route
seed 7 — the seeds the repository already uses for its Touge open-route evidence
(`game/tests/capture_route_minimap.gd`, owner issue #18). It is a representative technical
mountain road: 767 m, 44.6 m of elevation, 539° of total turn, linked bends down to R 20 m, a
full legal start-to-finish with walls on both sides. The generated JSON is stored exactly as the
generator returns it, only inside the LAB profile (`user://nitro_pro_driver/`), and was
byte-identical (SHA-256 above) in every worker profile and run.

## Cars

All seven playable QA70 cars. Fixtures select a car through the `nitro/car_variant` project
setting for the running process only; no unlock, garage choice or save is written.

| Car | Driving class (identified, see ARCHITECTURE.md) | Physics fingerprint (`physics_sha256`, first 12) |
|---|---|---|
| `red` | low power | `f98c2d27a790` |
| `white` | low power | recorded per trial |
| `e30` | low power | recorded per trial |
| `blue` | medium power | `d01a5787b2fa` |
| `flame` | medium power (same driving profile as blue) | recorded per trial |
| `a86_kitsune` | high power | recorded per trial |
| `a86_kaiju` | very high power | `9ab9a5498ccd` |

The predictor's private model copy carries the race model's tunables; its fingerprint
(`predictor_physics_sha256`) equalled `physics_sha256` in every trial (`predictor_exact`).
