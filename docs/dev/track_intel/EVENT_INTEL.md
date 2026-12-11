# NTI 1.0 · Phase B — Event Intelligence, Event Validator, Drift Line Debug View (#159)

Read-only R&D layer on top of the Phase A geometry contract (`CONTRACT.md`). Phase B **adds files only**:
the #29 event code (`event_layout.gd`, `event_judge.gd`, `event_paint.gd`, `event_probe.gd`), `race.gd`,
`drift_track.gd`, the Builders, scoring, records, saves, physics and every Phase A file are byte-for-byte
unchanged (`tools/track_intel/scope_check.sh`). Nothing here is reachable from a production menu.

## 1. Three different things on one road

The debug view keeps three layers apart, because they mean different things:

| Layer | What it is | Who decides it | Scored? |
|---|---|---|---|
| **Lateral bands Z1–Z5** (Phase A) | Five equal bands across the legal width, Z1 = left of travel | Road geometry only | No |
| **Judged event zones** | The INIT / OUTSIDE / CLIP / FLICK strips the game paints and the judge scores | The **event mode** (Practice / Club / Pro) via the unchanged `event_layout.generate()` | Yes (Club / Pro) |
| **Geometric manoeuvre candidates** | Where a corner *could* ask for a manoeuvre: INIT/FLICK on the entry, OUTSIDE on the outer band, CLIP at the apex, EXIT after the corner | Geometry (Phase A corner runs, whole track, across the seam) | **Never**; Practice guidance only |

Geometry and the selected car or profile **never** change what is judged. Only the actual event mode
does: Practice has no judged zones (legacy rule), Club and Pro use the legacy bands and judge rules.

## 2. Modules (`game/scripts/track_intel/event/`)

| File | Class / contract | Role |
|---|---|---|
| `nti_event_intel.gd` | `NitroEventIntel`, `nitro-event-intel` 1.0.0 | Builds the **real** `NitroDriftTrack` for a mode and direction (the same path `race.gd` uses: `event_mode` set, `rebuild_from_data()`, real event paint). Reads the judged layout (`track.event_layout`), samples geometry through the Phase A contract, generates candidates, links judged zones to corner groups and runs the validator. |
| `nti_event_validator.gd` | `NitroEventValidator`, `nitro-event-validator` 1.0.0 | Structural validator. Station in metres, reason and suggestion per issue. Never edits. `dynamic: NOT RUN`. |
| `nti_drift_profiles.gd` | `NitroDriftProfiles` | SAFE / CONTENT / PRO envelopes from the master spec, marked **PROPOSED · not validated**. |
| `nti_event_overlay.gd` | `NitroEventOverlay` | Read-only meshes: judged fills (translucent, same colours as the event paint), dashed candidate rails, kerb strip, validator pins, static body footprint, labels. No collision objects. |
| `lab/nti_event_lab.gd` + `scenes/labs/event_intel_lab.tscn` | DRIFT LINE DEBUG VIEW | LAB UI: track, mode, direction, car, profile, separate layer toggles, legend, validator list, details; landscape and phone portrait. |

## 3. Directions

The reversed direction is the **road rebuilt the other way and regenerated**, never a mirror of the
authored rules:

- **Closed loop:** the Node Editor's own `TrackEditTools.reverse_direction()` (knot 0 stays the start).
- **Open route:** the knot chain is driven from its other end (`TrackEditTools._permute` with the
  reversed order), so the finish becomes the start. The Node Editor's REVERSE keeps knot 0 and would
  produce a different road for an open route, so it is not used there.
- `event_layout.generate()` then runs on the rebuilt track. The test checks that the rebuilt reverse
  matches the Phase A exact reverse view (`authored.reversed()`): position deviation ≤ 0.02 m, legal
  bounds ≤ 0.007 m, length within 0.5 m.
- In the world, a reversed OUTSIDE zone must lie on the outer side of the **same physical corner** and
  CLIP on the inner side. This is checked by projecting each reversed target onto the authored geometry.
- The stale authored layout placed on the reversed road is detected by the validator: structural FAIL
  on 5 of 6 fixtures (Club and Pro). On Workshop's S-bends the stale zones happen to keep their sides,
  so they give 7 (Club) / 14 (Pro) WARN instead of a FAIL. The LAB never shows a mirrored layout.

## 4. Event Validator

`validate(geometry, layout, mode, candidates, opts)` returns
`{structural: PASS|FAIL, dynamic: "NOT RUN", dynamic_reason, counts, issues, zones, stations_checked,
checks, profiles, cars, edits_made: 0}`. **Structural PASS ≠ drivable**: nothing is driven, no
trajectory exists before Phase D.

Each issue is `{severity, code, zone_id, kind, s_m, s_to_m, station_id, reason, suggestion}`.
`s_m` is arc length in the **direction shown**. Sorting is FAIL → WARN → INFO, then by station.

| Code | Severity | Meaning |
|---|---|---|
| `GEOMETRY` | FAIL | The Phase A contract rejected the road |
| `PRACTICE_ZONES` / `PRACTICE` | FAIL / INFO | Practice must have no judged zones (legacy) / note that candidates are guidance only |
| `NO_ZONES` | WARN | Club / Pro without any judged zone: no technical points possible |
| `GENERATOR_NOTE` | INFO | A warning from `event_layout.gd`, at its station |
| `KIND`, `INVERTED`, `ORDER` | FAIL | Unknown kind; zone ends before it starts; zone list not in arc order (the judge visits zones in list order) |
| `OUT_OF_ROUTE` | FAIL | Open route: zone outside start … finish |
| `SEAM` | WARN | Closed loop: zone crosses the start line (the judge measures 0 … L per lap) |
| `SIDE` | FAIL | OUTSIDE not on the outer edge, CLIP not on the inner edge, INIT / FLICK not centred |
| `STRAIGHT` | WARN (OUTSIDE/CLIP) / INFO | Mean curvature below 1/300 m⁻¹ along the zone |
| `TURN_MISMATCH` | FAIL | The zone's `turn` disagrees with the road's bend direction |
| `OVERLAP` | FAIL / WARN | Zones overlap; FAIL if the remaining part is below the mode's fill share (Club 0.33, Pro 0.55) |
| `SPACING` | WARN | **Heuristic**: the lateral shift to the next zone is larger than 0.5 m per metre of room (gap + unjudged part of the next zone) |
| `SEQUENCE` | WARN | Direction change OUTSIDE → OUTSIDE without a transition within 36 m, or INIT / FLICK not leading into a same-hand zone within 40 m |
| `BEYOND_HARD` | FAIL | Band reaches past the wall / barrier face |
| `BEYOND_LEGAL` | WARN | Band reaches past the legal (painted) edge |
| `ON_KERB` | INFO | Band overlaps the circuit kerb strip (0.42–1.83 m inside the edge) |
| `UNREACHABLE` | FAIL / WARN | The car's body centre (judge body half-width + 0.12 m probe margin) cannot reach the band at some stations; FAIL if the reachable share is below the fill |
| `NARROW` | FAIL | Road narrower than the widest reference body plus margins |
| `JUMP` | WARN | Zone covers an airborne / jump station |
| `CROSSING` | INFO | Another strand of the route overlaps in plan (layer check for the judge projection) |
| `WALL_KISS` | INFO | OUTSIDE zone with a hard face: the player's WALL KISS +12 is possible here. **Never part of an AI acceptance.** Collapsed into one line in the LAB list |
| `NO_CORNER` | WARN | Judged zone not inside any geometric corner window of its hand |
| `UNUSED_CORNER` | INFO | A geometric corner has no judged zone (with the seam note where the generator split it). Owner decision; never added automatically |
| `GUIDANCE` | INFO | Practice: number of geometric candidates available as optional guidance |

The judge rules quoted by the validator (angle 10° Club / 14° Pro … 83°, fill 0.33 / 0.55, reach
2.4 m / 1.4 m, claim +20, WALL KISS +12, Pro fault on impact ≥ 2.0 m/s or spin ≥ 115°) are a **mirror**
of `event_judge.gd` / `drift_scorer.gd`. The test asserts each constant against the production source
text, so a production change breaks the test instead of silently diverging.

### Profiles (proposed, not validated)

| Profile | Bands | Angle | Pace | Clearance to the legal edge |
|---|---|---|---|---|
| SAFE | Z3, Z2, Z4 | 12–22° | 65–75 % | 1.5–2.5 m |
| CONTENT | Z2, Z4, Z1, Z5 | 25–38° | 75–88 % | 0.6–1.2 m |
| PRO | Z1, Z5 | 32–45° | 88–98 % | 0.25–0.6 m |

The validator compares each lateral zone's band-to-legal-edge clearance with the profile envelope and
reports `COMPATIBLE`, `ENVELOPE CONFLICT n/m` or `N/A`. This is geometry only: it says nothing about
whether a car or the AI can drive that line. Pace has no unit yet (NOT AVAILABLE before Phase C
calibration).

## 5. Drift Line Debug View (LAB)

Start: `GODOT_BIN=… tools/track_intel/event_lab.sh [--track workshop]`. It runs with its own profile
folder. Set `NTI_LAB_PROFILE` to the game's user-data folder to preview **your last saved Terrain
Builder or Node Editor track** (entries MY TERRAIN BUILDER TRACK / MY NODE EDITOR TRACK). Those files are
read and never written.

| Control | Key | Effect |
|---|---|---|
| PRACTICE / CLUB / PRO | M | Rebuilds the real track in that event mode (same geometry, other judged layout) |
| AUTHORED / REVERSED | D | Rebuilds the road in the other direction and regenerates |
| Car picker | — | Static footprint and reachability use the car's judge body (`length·0.575−0.095`, `width·0.575−0.048`) |
| PROFILE SAFE / CONTENT / PRO | — | Envelope comparison in the details panel |
| BANDS · EDGES | B · E | Phase A bands Z1–Z5 / boundaries (hard, soft, virtual, hard face) |
| KERBS | K | Kerb strip (circuits only) |
| CANDIDATES | C | Dashed geometric candidates |
| EVENT | J | Judged zones (translucent, same colours as the paint) |
| PAINT | P | The game's own painted event strips (visibility only) |
| VALIDATOR | V | Pins: FAIL red (left of the zone), WARN orange (right of it), INFO small blue (further left) |
| FOOTPRINT | O | Static body rectangle at each zone's middle, zero drift angle, labelled "no pose" |
| LABELS · LEGEND | L · G | Labels decluttered at a fixed on-screen size; legend panel |
| FIT · next track | F · N | |

Clicking a validator line moves the camera to its station. **Trajectory (candidate / validated)** and
**speed / angle readouts** are shown as NOT AVAILABLE. No line, target or number is drawn that the game
does not compute.

Phone portrait (1080 × 1920): the controls are at the top, the map in the middle, and a bottom sheet
with LEGEND / VALIDATOR / DETAILS tabs.

## 6. Parity guarantees (tested by `nti_event_test.gd`)

- The authored Club / Pro layouts of 6 fixtures have the same hash as the Phase A golden file, and
  regenerating gives the same hash.
- The race path (`race.gd` → `track_data_path` → `NitroDriftTrack`) and the LAB give the same layout,
  paint mesh and geometry hashes on Workshop and Fuji. Practice paint has no zone colours.
- The unchanged `event_judge.gd` on the real track, Club and Pro, both directions: a clean pass claims
  +20 and completes; a light outside wall touch adds WALL KISS +12; a Pro wall hit faults; a Club wall
  hit does not.
- Overlays add no collision objects and leave geometry, paint and layout unchanged.
- Nothing is written to `user://` (file listing before and after).
- `golden_phase_b.json` pins the event source SHA-256s and every case's layout, zones, candidates,
  validation and verdict.

## 7. Limits (honest)

- **Dynamic validation NOT RUN.** No car is driven, there is no closed-loop proof and no AI. Speed and
  angle are not calibrated (Phase C); trajectories do not exist (Phase D).
- **No Track Builder integration.** The production Builder and Node Editor files are frozen for this
  phase. The LAB previews their **saved** tracks read-only instead of adding a layer to the Builder.
- **Seam.** `event_layout.generate()` scans 0 … L without wrapping, so a corner that crosses the start
  line is seen as two pieces (validator `UNUSED_CORNER` with a seam note when that corner has no judged
  zone). The candidates are seam-aware; the judged layout is left as the game has it.
- **SPACING** is a heuristic threshold (0.5 lateral metres per metre of room). It is the only WARN on the
  real layouts (Fuji, Sweepers, Tiles, Driftwood: OUTSIDE → CLIP) and needs an owner decision.
- **PRO envelope vs legacy bands.** The legacy Club / Pro bands keep at least 0.65 m (road) and 2.1 m
  (circuit) from the legal edge, so the proposed PRO clearance of 0.25–0.6 m conflicts on every lateral
  zone. Either the envelope or the bands need an owner decision; nothing was changed.
- The static footprint has no pose and no drift angle; it shows only the body size against the band.
