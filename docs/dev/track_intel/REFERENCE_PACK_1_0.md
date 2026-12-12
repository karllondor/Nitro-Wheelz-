# NITRO REFERENCE DRIFT PACK 1.0 · REF LAB (#164, R1 + R2)

Standalone Android **Owner feasibility** build: the seven official Drift Masters 2026 layouts, rebuilt from the
official **technical maps and briefing PDFs only**, driven with the unchanged production cars, physics, cameras
and NITRO CLASSIC scoring, plus an experimental reference score and the Owner Training Recorder.
Diagnostic only: not a game release, not a production PASS, no autonomous training. Stops at the Owner Feasibility Gate.

| | |
|---|---|
| package | `com.karllondor.nitrowheelz.lab.ref` (separate from STABLE `com.karllondor.nitrowheelz`, QA70 `com.karllondor.nitrowheelz.review.pr45` and NTI LAB `com.karllondor.nitrowheelz.lab.nti`) |
| launcher label | NITRO REF LAB (in-app title NITRO REFERENCE DRIFT PACK 1.0 · REF LAB) |
| versionName / versionCode | `0.1.70-lab-ref.N` / N (own monotonic sequence, `REF_LAB_VERSION_CODE`) |
| build | `tools/track_intel/build_ref_lab_apk.sh` (staging copy; `game/project.godot` and `game/export_presets.cfg` untouched) or workflow `NITRO REF LAB APK` (`.github/workflows/nti-ref-lab-apk.yml`) |
| staging changes | main scene + `scenes/boot.tscn` → REF LAB hub; Music autoload removed (no music); BlackBox + AndroidBack kept; Android preset renamed; `nti_lab_build.json` stamped with the source commit; "REF" badge on the icon |

## The seven tracks (in 2026 round order in the app)

| App | REF | Track | Map | m/px | race scale k | scale uncertainty | ref line | start / scoring / finish (m along the ref line) | official zone order | tight-bend easing | shared asphalt |
|---|---|---|---|---|---|---|---|---|---|---|---|
| R1 | REF-03 | Vallelunga (ITA) | briefing p7 | 0.152 | 1.268 | ±20 % | 1053 m | 15.7 / 177.8 / 1042.3 | OZ1 > IZ2 > OZ3 > OZ4 > IZ5 > OZ6 > OZ7 > OZ8 > OZ9 | 23 knots, max 2.44 m | – |
| R2 | REF-02 | Jarama (ESP) | p5 | 0.225 | 1.268 | ±15 % | 805 m | 13.9 / 169.0 / 781.8 | TG1 > IZ2 > OZ3 > OZ4 > IZ5 > OZ6 > OZ7 > IZ8 > OZ9 | 80 knots, max 2.99 m | – |
| R3 | REF-04 | Mondello Park (IRL) | p6 | 0.145 | 1.15 | ±20 % | 573 m | 15.9 / 22.4 / 566.9 | OZ1 > IZ2 > OZ3 > OZ4 > OZ5 > OZ6 > OZ7 | 17 knots, max 2.57 m | 1 |
| R4 | REF-06 | Ahvenisto (FIN) | p4 | 0.235 | 1.15 | ±15 % | 830 m | 14.0 / 200.7 / 831.6 | OZ1 > IZ2 > OZ3 > IZ4 > OZ5 > OZ6 > IZ7 > OZ8 | none | – |
| R5 | REF-07 | Bikernieki (LAT) | p5 | 0.157 | 1.468 | ±20 % LOW | 641 m | 14.7 / 60.4 / 628.0 | OZ1 > OZ2 > IZ3 > OZ4 > OZ5 > OZ6 | 11 knots, max 2.56 m | – |
| R6 | REF-01 | Ferropolis (GER) | p5 | 0.136 | 1.331 | ±15 % | 682 m | 14.1 / 104.5 / 640.0 | IZ1 > OZ2 > OZ3 > OZ4 > OZ5 > OZ6 > OZ7 > OZ8 | 68 knots, max 3.99 m | – |
| R7 | REF-05 | Warsaw Narodowy (POL) | p6 | 0.072 | 1.208 | ±25 % LOW | 689 m | 16.7 / 128.5 / 629.0 | OZ1 > IZ2 > IZ3 > OZ4 > OZ5 > OZ6 > OZ7 | 45 knots, max 2.48 m | 3 |

**All dimensions are APPROXIMATE**: estimated from the official map graphics, not surveyed; **no 1:1 claim**.
Scale basis per map (objects of known size on the map) is written in each layout's `scale.basis`.
`k` is the production race scale (1.15) raised only where the tightest official bend would otherwise break the
production DNA minimum radius (`max(16, half-width + 2)` m); where k > 1.15 the layout says so in `scale.race_scale_note`.
Tight-bend easing moves centreline knots by at most `max_allowed_m` (3 m; Ferropolis 4.5 m) and is reported per track.

Sources (official PDFs, the same URLs are in every layout's `source.pdf`):
REF-01 `dm26-rd6-germany-qualifying-battle-briefing_web.pdf`, REF-02 `dm26-rd2-spain-qualifying-battle-briefing_page_260516_091859.pdf`,
REF-03 `italy_rnd1_briefing_26.pdf`, REF-04 `dm26-rd3-briefing.pdf`, REF-05 `red-bull_drift-masters_round7_briefing_web.pdf`,
REF-06 `dm26-rd4-finland-qualifying-battle-briefing_www.pdf`, REF-07 `dm26-rd5-latvia-briefing.pdf` (all under `https://dm.gp/media/`).
No video, onboard, broadcast or timestamp analysis was used.

### Editable data
* Map reading (hand-editable input): `tools/track_intel/reference/maps/REF0N.json` (scale, marks, zones, sides, anchors, options).
* Digitiser: `tools/track_intel/reference/digitise_reference.py` → writes, per track,
  * `game/tracks/reference/refNN_<name>.json`: an ordinary editable node track (control points, widths, start) that the
    unchanged production track compiler builds (`nti_reference` block points to the layout), and
  * `game/tracks/reference/refNN_<name>.layout.json` (`nitro.reference_layout/1`): the **official layout, kept separate from
    the procedural track**: marks (start, scoring start, finish), ordered zones (OZ / IZ / TG with station, lateral offset,
    side and its basis, anchor = the briefing's wheel / bumper, never the car centre, `length_estimated`, instruction text),
    the reference line (2 m points) with its accel / decel colours (GREEN / ORANGE / RED / UNKNOWN), shared asphalt, notes.
* In game: `nti_reference_layout.gd` binds the layout to the compiled route by arc length (ordered, never nearest-XY);
  `nti_reference_track.gd` places the in-game start / finish on the official marks.

### Discrepancies and estimates (reported, not tuned away)
* Mondello: the briefing ANGLE text names "IZ3" while the map draws one inner zone (IZ2): the map numbering is used. Start and finish lines are not drawn on the map: ESTIMATED.
* Bikernieki: start / finish outside the map crop: ESTIMATED. IZ3 lateral 1.5 m from the edge, per briefing. Scale has no object of known size: LOW confidence.
* Warsaw: the stadium graphic may not be to scale: LOW confidence. Shared asphalt and the crossing are kept, barriers only where no other part of the route covers the asphalt (no phantom barrier); gates are ordered visits.
* Vallelunga IZ5: wheel not named in the briefing, inside front wheel assumed (UNKNOWN in the briefing).
* Ferropolis: the arena floor beyond the concrete walls has the road's colour, so the colour scan cannot see the walls. Inside each OZ window the edge on the zone side is placed at the official OZ box (drawn at the wall) + 0.5 m. OZ sides were hand-read from the map. The eased U-turn (OZ6 → OZ7) keeps the outer edge.
* OZ lengths without a readable box use a 12 m default (flagged `length_estimated`); estimated OZs never run past finish − 2 m.
* Ahvenisto: the reference line is drawn thin, so its colour reading is the weakest of the seven.
* Phase B Event Validator (pro rules) reports on the official placements, unchanged by design:
  * Jarama OZ6, Mondello OZ1, Ahvenisto OZ5 and Ferropolis IZ1: TURN_MISMATCH (transition / near-straight placements).
  * Mondello OZ3: BEYOND_HARD 0.05 m (band of the adapter).
  * Vallelunga, Bikernieki and Warsaw: structural PASS.

## The app
Hub: **1 REFERENCE PACK · DRIVE** (track, car, mode REFERENCE EVENT / PRACTICE, production camera, toggles: reference line, zones & targets, Phase A bands, live score, debug view, training recorder) ·
**2 RUNS & EXPORT** · **3 VALIDATOR & DEBUG** (six layout checks + Phase B validator + zone list per track) ·
**4 PHASE A TRACK ZONES LAB** · **5 PHASE B EVENT INTELLIGENCE LAB** · CLOSE APP. Android BACK: page → menu; on the menu a second BACK within 2 s closes the app.

In the race (production `race.gd` scene; the LAB copy differs by exactly one line, the track class), the overlay shows:
* the reference line coloured GREEN / ORANGE / RED / UNKNOWN;
* OZ strips (cyan), IZ discs (magenta), Touch & Go discs and posts (yellow, visual only, no collider);
* start, scoring start and finish chequer lines;
* optional Phase A five-band geometry and the judged anchor.

A HUD gives the next zone, the anchor error, live PRO score, NITRO CLASSIC, REC status and a debug line. After the finish, a panel shows the score breakdown, the saved run, GOOD / RETRY / DIFFICULT + note, and EXPORT RUN.

## Scoring
* **NITRO CLASSIC**: the production scorer, unchanged, reported side by side.
* **NITRO PRO SCORE (experimental, `nrs-0.1-experimental`)**: a transparent proxy of the 2026 split. It is not the judges' score, not certification, and not used by the game, progression or saves.
  * **LINE 60**: equal weight per official zone.
    * OZ quality = mean over the zone of `clamp(1 − (edge_gap − 0.5)/2.5)`.
    * IZ / TG quality = `clamp(1 − (closest anchor distance − 0.5)/2.5)`, measured from the briefing's anchor (wheel / bumper).
  * **ANGLE 20**: `20 × mean over the scoring distance of clamp((|angle| − 10)/(45 − 10))`.
  * **STYLE 20**:
    * initiation 5: `5 × (0.6·clamp(angle/35) + 0.4·clamp(1 − (rise − 0.3)/1.2))`.
    * fluidity 10: `5 × clamp(1 − mean|dsteer/dt|/6)` + 5 × the share of coloured metres obeying the map.
    * commitment 5: `2.5 × clamp(mean gas in GREEN/0.8) + 2.5 × clamp((min speed/mean speed)/0.6)`.
  * **Penalty**: −2 per wall contact above 2 m/s.
  * Every report lists what the proxy does **not** model (`not_modelled`).

## Owner Training Recorder (opt-in, LAB only)
* **Effective inputs at 120 Hz**: sampled in the same physics frame just before the race tick, by re-applying the race's own input arbitration (keyboard / controller, then touch: joystick steer replaces the axis, pedals take the max), only on ticks where the race steps the car.
* **Post-state telemetry at 120 Hz**, read right after the race tick.
* **Genuine production NWR replay** (`replay_store.gd` VERSION 4, 30 Hz); Black Box and replay formats are unchanged.
* A run ends on FINISH, RETRY (race restart) or ABORT (leaving the race). Partial runs are kept with their reason.
* Folders are write-once (`.partial` → rename) with unique ids `yyyymmdd-hhmmss_track_car_NN`; nothing is overwritten and nothing is uploaded.
* Storage quota is 400 MB, with a warning at 80 %.

Run folder `user://nti_reference_runs/<run_id>/`:

| file | content |
|---|---|
| `manifest.json` (`nitro.reference_run/1`) | build, game version, car (profile SHA-256), physics config + SHA-256, track / layout SHA-256 + geometry hash, initial state (position, heading, speed, seed, start index), tick alignment rule, completion, scores, rows, file table (bytes + SHA-256) |
| `inputs.csv.gz` | `tick,run_tick,dt_s,run_time_s,race_started,steer,gas,brake,handbrake,source,touch_visible,touch_joystick` |
| `telemetry.csv.gz` | `tick,run_tick,run_time_s,x_m,y_m,vx_mps,vy_mps,speed_mps,heading_rad,yaw_rate_radps,drift_angle_deg,long_accel_mps2,lat_accel_mps2,route_s_m,lateral_d_m,band,progress,colour,in_scoring,next_target,target_error_m,clearance_min_m,contact,impact_mps,wall_hits,front_x,front_y,rear_x,rear_y,wfl_x,wfl_y,wfr_x,wfr_y,wrl_x,wrl_y,wrr_x,wrr_y,finished` |
| `run.nwr` | the production replay take of this run (opens in Replay Studio) |
| `events.json` | ordered gates (`GATE_SCORING_START`, `GATE_FINISH`), `ZONE_ENTER` / `ZONE_RESULT` (coverage, min edge gap / anchor distance, quality), contacts |
| `report.json` | NITRO CLASSIC and the PRO score side by side, with formulas |
| `track.json`, `reference_layout.json` | the exact node track and official layout driven |
| `owner.json` | GOOD / RETRY / DIFFICULT / UNCLASSIFIED + note (editable afterwards; not part of the hashed file table) |

`inputs.tick == telemetry.tick ==` Godot physics frame. `run_tick` counts this run's driven ticks from 0.

**Export**: RUNS & EXPORT → EXPORT RUN or EXPORT ALL writes a ZIP to `user://nti_reference_exports/`. The ZIP holds `<run_id>/<file>` entries, `index.csv` and `EXPORT.json` (bytes + SHA-256 per entry). Android's save dialog (system chooser) then lets the Owner put it anywhere (Downloads, Drive, …); if the chooser is cancelled or unavailable, the ZIP stays in app storage and the app says so.

Check an export on a computer with `python3 -I tools/track_intel/reference/verify_export.py <zip>`.

**Example export**: `docs/dev/track_intel/samples/ref_export/` holds the text parts plus 120-row CSV excerpts of a real export of a scripted LAB drive on REF-04 with A86 KAIJU. The full ZIP is in the Content Lab Drive package; see its README.
That run is a format example only: the **LAB scripted test driver** drove it (`owner.json` says so), so it is not Owner driving and not training data.

## Owner instructions (feasibility gate)
1. Install the APK from the #164 delivery link (it installs next to the game, QA70 and NTI LAB; nothing is overwritten). Check the SHA-256.
2. REFERENCE PACK · DRIVE → pick a track, a car, REFERENCE EVENT, keep **Training recorder** on → DRIVE.
3. First drive **all seven tracks** with **A86 KITSUNE or E30**, **LADA** and **A86 KAIJU** (KAIJU unchanged, no silent #149 change); then the other cars.
4. After each run, classify it **GOOD / RETRY / DIFFICULT** with a short note (results panel or RUNS & EXPORT).
5. RUNS & EXPORT → **EXPORT ALL** → choose where to save the ZIP (e.g. Downloads or Drive) → attach it or its link to #164.
6. Report per track: does the layout read like the official map, are zones / targets where you expect them, is it drivable at all with each car (feasibility), what feels wrong.

No autonomous training starts from this build. Training begins only after the Owner Feasibility Gate.

## Tests
* `game/tests/track_intel/nti_reference_test.gd` (`--drives all|quick|none`) covers:
  * static checks: race copy diff, layouts, order, marks, anchors, Phase B, no phantom barrier, ordered sampling, synthetic gates, score formulas, run store / ZIP, hub pages;
  * scripted LAB drives through the production race scene: saved run, hashes, 120 Hz alignment, NWR match, gate order;
  * every car on REF-05.
* `tools/track_intel/run_tests.sh`: Phase A contract + Phase B event suites + scope check (Phase A / B deliverables unchanged).
* `tools/track_intel/lab_app_test.sh`: the Phase B NTI LAB app test (unchanged).
* On-device (Android chooser, touch driving on a phone): NOT RUN here (no phone or emulator in the build host); that is the Owner gate.
