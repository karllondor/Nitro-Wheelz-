# NITRO REFERENCE DRIFT PACK 1.1 · REF LAB 1.1 (#164, Owner QA FAIL correction)

Correction specification: https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648584640
Claim / CONTENT_PLAN: https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648632445
Final LAB code: `44d8aee6536b49a5335b9d1adad28975ff0413b1` · branch `claude/gracious-pascal-148eed` (not merged, no PR).
Previous pack: [REFERENCE_PACK_1_0.md](REFERENCE_PACK_1_0.md), kept unchanged as the V1 baseline.

## What changed

| Area | 1.0 (rejected) | 1.1 |
|---|---|---|
| Tracks | digitised polylines, width 12–23 m varying, approach/runout ~14 m | fitted smooth circuits, **constant 24 m**, kerbs 1.25 m + 0.42 m strip to the wall, approach ≥ 25 m and runout ≥ 38 m |
| Shared asphalt (Warsaw, Mondello) | separate route ribbons with their own walls, so phantom walls sat inside the shared road | **one physical union**: asphalt, kerbs, lines, walls and collision all come from the union boundary; the ordered route and scoring stay separate |
| Reference line | raw map line drawn directly | raw line kept unchanged; a separate smooth **guide** is drawn, and a **feasible trajectory** is used for scoring; stretches where the swept body limits the line are listed |
| Overlay | everything at full strength | current window (10 m behind, 150 m ahead) at full strength, the rest faded; route chevrons every 18 m; labels only for the next two zones and the next mark |
| Hub | custom panels | Nitro UI kit (NWTokens/NWTheme/NWUI): DRIVE, RUNS & EXPORT, VALIDATOR, PHASE A, PHASE B, CLOSE APP |
| HUD | large diagnostic panel | compact LAB card under the production header: next zone, kind, PRO/CLASSIC, REC, legend. A **LAB ▾** drawer holds the LINE/ZONES/BANDS/SCORE/DEBUG toggles. **DEBUG is off by default** and resets to off every session |

The 1.1 tracks are **new files** (`game/tracks/reference/v11/*_v11.json` + `.layout.json`). Each carries `nti_reference.version = "1.1"` and the SHA-256 of its V1 track and layout. V1 files, old runs and their identities are untouched, so an old run is never re-read on 1.1 geometry. A 1.1 run id contains `-v11`.

Preserved and unchanged: official zone order, sides and anchors; the five-zone NTI architecture; the judge; PRO SCORE; CLASSIC; the Training Recorder; replay and export; Phase A and B labs; production code; and all vehicle physics.

## Geometry (fit report: [v11/fit/fit_report.json](v11/fit/fit_report.json))

Fit tool: `tools/track_intel/reference/fit_circuit_v11.py` (deterministic penalised least squares on the 1.0 in-game centreline, curvature-continuous). Per-track top-down and curvature plots are in [v11/fit/](v11/fit/). Before/after sheet: [v11/evidence/before_after_sheet.jpg](v11/evidence/before_after_sheet.jpg).

| Track | Length V1 → 1.1 (m) | Width V1 → 1.1 (m) | Max (p95) deviation from V1 (m) | Min radius (m) | Max curvature jump V1 → 1.1 (1/m per 2 m) | Approach / runout V1 → 1.1 (m) | Line limited / unresolved |
|---|---|---|---|---|---|---|---|
| REF-01 Ferropolis | 654 → 676 | 14.8–23.2 → 24 | 0.75 (0.53) | 20.0 | 0.0125 → 0.0066 | 14/14 → 25/39 | 196 m / 7 |
| REF-02 Jarama | 805 → 827 | 14.5–17.5 → 24 | 0.94 (0.47) | 24.5 | 0.0144 → 0.0074 | 14/23 → 25/42 | 14 m / 1 |
| REF-03 Vallelunga | 1066 → 1088 | 13.3–18.9 → 24 | 1.15 (0.41) | 18.9 | 0.0165 → 0.0056 | 16/24 → 25/42 | 40 m / 3 |
| REF-04 Mondello | 591 → 615 | 12.1–17.6 → 24 | 3.21 (2.16) | 16.7 | 0.0123 → 0.0090 | 16/24 → 25/42 | 42 m / 2 |
| REF-05 Warsaw | 643 → 668 | 16.5 → 24 | 13.26 (6.28) | 16.5 | 0.0114 → 0.0104 | 17/14 → 25/38 | 221 m / 10 |
| REF-06 Ahvenisto | 857 → 884 | 12.0–17.3 → 24 | 0.68 (0.41) | 28.8 | 0.0102 → 0.0048 | 14/25 → 25/42 | 0 m / 1 |
| REF-07 Bikernieki | 650 → 674 | 12.6–19.5 → 24 | 0.52 (0.36) | 23.0 | 0.0082 → 0.0052 | 15/22 → 25/42 | 74 m / 1 |

- The deviations above 2 m are all in shared asphalt:
  - **Warsaw:** V1 s 0–18 m, up to 13.3 m. The V1 start stub lay 13.5 m from the later pass over the same road (measured on the V1 control points); 1.1 joins both passes into one surface with a 0.0 m sample gap. Further spans: V1 s 176–224 m (8.2 m), 406–432 m (3.5 m) and 498–544 m (4.5 m).
  - **Mondello:** V1 s 126–144 m (3.2 m) and 504–514 m (2.5 m).
- **Shared pairs in 1.1:**
  - Warsaw has two: s 0–58 m with s 362–420 m (same direction), and s 92–201 m with s 559–668 m (opposite direction).
  - Mondello has one: s 155–231 m with s 539–616 m (same direction).
- The scale is still **APPROXIMATE**: estimated from the official maps, not surveyed, about ±20 %, as in 1.0.
- 24 m is the production circuit width. Lengths grew by about 3–4 % from the longer approach and runout.
- Zone stations moved by 0–13 m because the route got longer and smoother. Order and sides are unchanged and asserted by the test.
- "Line limited" means the smooth guide wanted more lateral offset than the swept car body allows inside the walls. The feasible trajectory is clamped there, and the stretch is listed as `unresolved_constraints` in the layout. In DEBUG these stretches are labelled `LINE LIMITED a–b m`. They are not hidden.

## Shared asphalt: Warsaw and Mondello (report: [v11/evidence/union_test_report.json](v11/evidence/union_test_report.json))

`nti_reference_union_test.gd --drives all` at 44d8aee6: **55 checks, 0 failed**.

| Check | REF-05 Warsaw | REF-04 Mondello |
|---|---|---|
| Edge audit: wall footprints outside the drivable union (min face sd, needs ≥ 0.07 m) | 0.079 m | 0.080 m |
| Uncovered wall band (needs ≤ 0.5 m²) | 0.25 m² of 202 m² (one sample at 75.4, −43.7) | 0.00 m² of 281 m² |
| Off-centre sweep: lateral −20…+20 m, headings 0/±30/±60/90°, every visit of every named spot and every shared station | clear 9365 · wall 8903 · edge 428 | clear 3516 · wall 3214 · edge 158 |
| Clear pose that hits a wall / wall pose that misses | 0 / 0 | 0 / 0 |
| Mesh vs analytic contact parity (phantom / missing) | 0 / 0 | 0 / 0 |
| Negative control: the same poses against per-visit route walls (1.0 style) | 646 phantom hits (3 at named spots) | 267 phantom hits |
| Positive control: walk outward until outside, expect hit, mesh hit, no teleport | pass | pass |
| Wall pieces / corner joins | 1138 / 10 | 1450 / 4 |

- Named spots, from the Owner screenshots: Warsaw START, SCORING START, FINISH, OZ1, OZ7, IZ2, OZ6; Mondello FINISH, OZ3. Sheet: [v11/evidence/union_spots_sheet.jpg](v11/evidence/union_spots_sheet.jpg).
- Real-input traversals use the race scene with production physics; inputs go through `Input` actions. The LAB scripted driver is grip only.
  - REF-05 at offsets −6/0/+6 m: finished in 53.4/55.4/57.6 s with 0 wall contacts and a max per-step move of 0.12 m (no teleport).
  - REF-04 at the same offsets: finished in 43.8/46.9/50.1 s with 0 contacts.
  - Deliberate into-wall drive on REF-04: 1 contact registered, no teleport.
- The five single tracks have no near-self overlap. The closest non-neighbouring edges are Ferropolis 5.2 m, Jarama 16.9 m, Vallelunga 6.4 m, Ahvenisto 18.6 m and Bikernieki 16.0 m.
- Mondello's painted start/finish line sits on the shared straight, so the first visit drives over it, as on the real circuit. The LAB finish **mark** there is faded and unlabelled until the last visit.

## Phase B triage (V1 → 1.1, no blanket bypass)

| Track | V1 finding | 1.1 |
|---|---|---|
| REF-02 Jarama | TURN_MISMATCH OZ6 | cleared |
| REF-04 Mondello | TURN_MISMATCH OZ1, BEYOND_HARD OZ3 | cleared |
| REF-06 Ahvenisto | TURN_MISMATCH OZ5 | cleared |
| REF-01 Ferropolis | TURN_MISMATCH IZ1 | cleared |
| REF-05 Warsaw | none | **new: TURN_MISMATCH IZ3** at s ≈ 270 m |

REF-05 IZ3 explained:
- The official map expects a right-hand turn here; the 1.1 road bends left with R ≈ 151 m.
- ~~V1 passed only because its digitised road had a ~10 m right flick (curvature +0.018 at s ≈ 272 m), which the smooth fit removes.~~
  **Correction 2026-12-15 (this explanation was wrong):** the 1.1 road at the IZ3 box ran with about half its width behind the official wall (the 1.0 digitising put the centreline along the wall, and 1.1 kept it). V1 did not pass because of a flick: its road over the IZ3 window (s 253.8–259.8 m) was nearly straight (mean curvature −0.00138, R ≈ 725 m, left), under the validator's straight limit (1/300), so it got only a STRAIGHT WARN; its right kink lies 14–19 m after the window. 1.1 bends left more firmly there (R ≈ 151 m), so it FAILs. Fixed in REF LAB 1.3 (`REFERENCE_PACK_1_3.md`): the Warsaw road is moved onto the official wall at IZ3 (new v13 file), and the finding is gone.
- The zone stays where the map puts it: it was not moved to make the validator pass.
- The test asserts the exact list of known findings per track (`PHASE_B_KNOWN`). Any new or missing finding fails.
- **Owner decision needed:** accept it, or move or re-side IZ3.

## Hashes (no silent golden refresh)

[game/tests/track_intel/golden_reference_v11.json](../../../game/tests/track_intel/golden_reference_v11.json) holds both sets:
- **"1.0":** copied from the 1.0 evidence report and asserted unchanged.
- **"1.1":** set once from the first 1.1 run. A geometry change fails the test until the golden file is edited in a reviewed commit.

1.1 hashes:

| Track | Hash |
|---|---|
| REF-01 | 94310dd1… |
| REF-02 | f5b2d8b7… |
| REF-03 | a701ee27… |
| REF-04 | 10247fee… |
| REF-05 | 7b28960a… |
| REF-06 | ef1556d3… |
| REF-07 | 3bf6e006… |

## UI

Portrait 1080 × 1920 stills: [v11/evidence/ui_portrait_sheet.jpg](v11/evidence/ui_portrait_sheet.jpg). They show the hub menu, DRIVE (track and car cards), Warsaw at 4 s, Mondello at 14 s on the shared straight, and the LAB drawer with DEBUG on.
- DEBUG is off by default: `cfg.debug` is forced off unless the `nitro/ref_lab/debug_session` setting is set (asserted in `nti_reference_test`).
- Toggling DEBUG in the drawer lasts only for that session.
- Label3D text uses the Nitro bold font. Zone labels show only for the next two zones; the mark label only for the next mark inside the current window.
- ~~Content Lab clip (Warsaw, faster capture driver, up to 17 m/s): the car slides wide on the outside line into OZ1 and touches the visible outer wall at s 128 m (hard, 11 m/s, 52° slide), then lightly at IZ2 (s 237 m). The contact is with the real boundary wall behind the kerb, consistent with the sweeps. The slower test drivers make 0 contacts.~~
  **Correction 2026-12-15 (this explanation was wrong):** in the Content Lab clip (faster capture driver, up to 17 m/s) there was no slide: the drift angle at impact was about 2°. The car crossed the road at 45–68° to it and hit the visible outer wall nose-first at s 128 m (52 km/h, impact 11 m/s); the 52° on the HUD is the spin after the hit. Cause: the 1.1 guide crosses the road too steeply there (−5.3 → +9.3 m in about 30 m, because the 1.1 mapping stretches the official line with the road width; the official line moves 7 m, V1 11 m), and the capture's pure-pursuit driver cut that crossing even more. The second, light contact (t 18.05 s) is not driving: the capture releases every input at its 16 s limit and the car coasts into the right wall. The wall is the real, visible boundary wall. The slower test drivers make 0 contacts.
- Known cosmetic issue: with DEBUG on, a world-space `LINE LIMITED` label can sit behind the open drawer.

## Tests at the final code (44d8aee6 unless stated)

| Suite | Result |
|---|---|
| `nti_reference_test.gd --drives quick` | 357 checks, 0 failed |
| `nti_reference_test.gd --drives all` at 63e675dc (game diff to 44d8aee6: session overlay emphasis only) | 422 checks, 0 failed; all 7 tracks FINISHED (table below) |
| `nti_reference_union_test.gd --drives all` | 55 checks, 0 failed |
| `tools/track_intel/run_tests.sh` | EXIT 0: scope PASS, contract 399/0, event 519/0 |
| `tools/run_godot_checks.sh` (full production regression suite) | EXIT 0, 163 PASS lines, "PASS: Godot import, real scenes, input and driving regressions". Only ObjectDB-leak warnings. Its own NOT RUN line: Xbox controller, Android, Windows export, physical device performance |
| `tools/track_intel/lab_app_test.sh` (Phase B NTI LAB app, xvfb, synthetic touch) | PASS: 70 checks, 0 failed; 15 portrait/landscape shots |
| CI `NITRO REF LAB APK` run 48962061481 | success: reference test 357/0 and union test (quick) 46/0 inside the build job |

`--drives all` (LAB scripted test driver, grip only, real `Input` actions):

| Track | Car | Time | PRO | CLASSIC |
|---|---|---|---|---|
| REF-03 | kitsune | 73.8 s | 10.4 | 0 |
| REF-02 | red | 55.9 s | 10.7 | 0 |
| REF-04 | kaiju | 42.9 s | 8.4 | 0 |
| REF-06 | e30 | 58.4 s | 8.7 | 0 |
| REF-07 | kitsune | 44.7 s | 8.4 | 0 |
| REF-01 | red | 51.0 s | 11.1 | 0 |
| REF-05 | kaiju | 50.7 s | 9.0 | 0 |

The low PRO scores and CLASSIC 0 are expected: the scripted driver does not drift.

Export example: run `20261212-095448_ref03-vallelunga-v11_a86-kitsune_01`, ZIP 1 065 170 bytes, sha256 `109280742e17…`. Report: [v11/evidence/reference_test_report_all_drives.json](v11/evidence/reference_test_report_all_drives.json).

**NOT RUN**
- **Drifting:** no Owner phone session, and a scripted drift would be a driver model, which is out of scope ("no autonomous driver training"). Every drive above is labelled grip-only LAB scripted.
- **Phone / device tests, Android BACK, touch on hardware:** Owner Feasibility Gate.

## APK (signed update)

| Field | Value |
|---|---|
| Package | `com.karllondor.nitrowheelz.lab.ref` (own LAB package; QA/STABLE untouched) |
| Label | NITRO REF LAB |
| versionCode / versionName | 2 / `0.1.70-lab-ref.2` (1.0 was 1) |
| Signer | `CN=Nitro Wheelz Debug`, cert SHA-256 `cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2`, the same as 1.0. v2 + v3 schemes verified locally with apksigner 35.0.1 |
| File | `NITRO-REF-LAB_v0.1.70-lab-ref.2_code2_44d8aee.apk`, 154 270 217 bytes |
| SHA-256 | `c8f5ad3260e3b40a97bdc28601c7a0597b37a3acd4e108fa2e7f40e4bee19360` |
| Built from | source 44d8aee6 by workflow run 48962061481 on 3b18c694 |
| Artifact | 16610884029 `NITRO-REF-LAB-2-3b18c69…`, zip sha256 `72e31937…a816`, expires 2027-01-11T10:19:28Z |

Same package, same signer and a higher versionCode mean it installs as an **update**. The app's `user://` data (Training Recorder runs, exports, settings) is kept by Android. Old V1 runs stay listed with their V1 track identity.

## Owner Feasibility Gate (stop here)

1. Install the update over 0.1.70-lab-ref.1, without uninstalling. Check that the earlier runs are still in RUNS & EXPORT.
2. Drive Warsaw and Mondello through every crossing. Check that there are no invisible walls, the guide stays readable, and the next zone is clear.
3. Drive the five single tracks. Judge width, kerbs, approach and runout.
4. Decide on Warsaw IZ3 (see Phase B triage).
5. Open the LAB ▾ drawer; DEBUG should be off until you turn it on.

No production merge, no training, QA70 untouched.
