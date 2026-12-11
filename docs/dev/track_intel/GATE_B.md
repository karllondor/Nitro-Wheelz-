# NTI 1.0 — Gate B report (Phase B, #159)

Code commit with all Phase B behaviour: `a70e57291a250faa795fe4639cf337815d49393a`. The later
evidence/handoff commit on the same branch adds only docs. Branch `claude/gracious-pascal-148eed`, base =
Gate A head `cd4a658021551a4ce3e632619b92f6d27ea5fcb9`. Godot `4.7.2.stable.official.ed1daf0bf`
(Linux container: headless for the tests, xvfb + Mesa llvmpipe for the screenshots). **Stop here: the
owner approves the UI at Gate B. No Phase C or D work was done.**

Design and limits: `EVENT_INTEL.md`. Per-check list: `evidence/event_checks.txt`. Numbers below are
quoted from it, from `samples/event_report.json` and from the capture metadata (`shots.json` on Drive).

## Verdict per Gate B criterion

| Criterion (#159, coordinator 7629317606, master spec Phase B) | Result | Evidence |
|---|---|---|
| Three event types on **identical geometry** | **PASS** | Practice / Club / Pro of one track and direction share one geometry hash in every capture (authored / reversed: Workshop `7be98fda4f39…` / `6f18f8ed1c8f…`, Fuji `3d5b508faf70…` / `0115eadccdc5…`, Touge `fffcb2921ad4…` / `3fa37b4308a4…`; `shots.json`). Only the judged layout changes with the mode. Screenshots 01–06, 16–20, 24–28 |
| Event mode decides what is judged (not geometry or profile) | **PASS** | Judged layout = unchanged `event_layout.generate()` on the real track node. Practice: 0 judged zones on all 12 fixture × direction cases (legacy rule). The car and profile feed only the validator's reachability and envelope checks; layout generation has no car input (shot 15 with car RYU-32 and profile PRO has the same layout hash `7fccb1e50ba8…` as shots 03 and 09 with the E30 and SAFE) |
| Both driving directions | **PASS** | Reverse = road rebuilt the other way and regenerated (closed: Node Editor REVERSE; open route: chain from the other end). Rebuilt vs Phase A exact reverse view on 6 tracks: position ≤ 0.02 m, legal bounds ≤ 0.007 m, length ≤ 0.003 m difference. Reversed OUTSIDE / CLIP targets land on the outer / inner side of the same physical corner. Screenshots 04–06, 12–13, 19–20, 23, 27–28, 31, 34 |
| No stale mirrored rules | **PASS** | The authored layout placed on the reversed road is caught by the validator: structural FAIL on Sweepers, Driftwood, Fuji, Tiles, Touge (Club and Pro). Workshop: 7 (Club) / 14 (Pro) WARN, because its S-bend zones happen to keep their sides. The LAB never shows a mirrored layout |
| Five lateral bands kept apart from the judged layout | **PASS** | Bands Z1–Z5 (Phase A overlay, unchanged), judged zones (translucent, paint colours) and geometric candidates (dashed) are separate layers with separate toggles and separate legend sections. Screenshots 10 (paint only), 11 (overlay only), 14 (candidates vs judged) |
| Shared INIT / OUTSIDE / CLIP / FLICK zones | **PASS** | Kinds and colours read from `event_paint.gd` / `event_layout.gd` (asserted against the source); candidates use the same kinds plus EXIT |
| Clear zone + boundary legend, separate toggles | **PASS** | Legend: bands, boundaries (hard, soft, virtual, hard face, kerb strip, crossing), judged kinds (= paint), candidates, validator pins, static body, trajectory NOT AVAILABLE. 10 separate toggles. Every screenshot shows the legend |
| Band vs legal edge on curbs | **PASS** | Kerb strip drawn 0.42–1.83 m inside the legal edge (circuit constants of `drift_track.gd`); validator `ON_KERB` / `BEYOND_LEGAL` / `BEYOND_HARD`. Fuji Club bands end ≥ 0.266 m before the kerb strip. Screenshots 21–23, 32 |
| Car / profile selectors | **PASS** | Car picker (catalogue order; judge body formula). SAFE / CONTENT / PRO marked PROPOSED · not validated; envelope comparison only. Screenshot 15 |
| Candidate vs validated trajectory, speed / angle | **NOT AVAILABLE (by design)** | Shown as NOT AVAILABLE (Phase D trajectory, Phase C calibration). No line, target or number is drawn that the game does not compute |
| Footprint / clearance | **PASS (static)** | Static judge-body rectangle at each zone middle, labelled "no pose"; reachability check uses the judge body + 0.12 m probe margin. Screenshot 15 |
| Structural validator with reasons and station | **PASS** | 27 issue codes; station in metres and station id, reason, suggestion. 20 mutation cases each raise their code. All real layouts (36 cases): structural PASS. `edits_made: 0` |
| Dynamic validation | **NOT RUN** | Reported as `DYNAMIC: NOT RUN` everywhere. No car is driven, no AI, no closed-loop proof |
| No AI wall-kiss acceptance | **PASS** | `WALL_KISS` is INFO only, "never part of an AI acceptance"; no acceptance logic exists in Phase B |
| No automatic track editing | **PASS** | The validator and LAB never write track data, layouts or files (nothing written to `user://`, test) |
| Track Builder read-only layered preview | **PARTIAL** | The LAB previews the track the Terrain Builder / Node Editor last **saved** (read-only), screenshots 33–34: the Workshop saved by the Builder in `event_workshop_test` gives the same geometry hash (`7be98fda4f39…`) and Club layout hash (`efc164ed79d5…`) as the LAB fixture. No layer inside the Builder itself: the Builder files are frozen for this phase (owner decision below) |
| Top-down and mobile portrait views | **PASS (render only)** | 1920 × 1080 landscape and 1080 × 1920 portrait (bottom sheet LEGEND / VALIDATOR / DETAILS). Screenshots 30–32. No phone touch test |
| Legacy mode / scoring / save parity | **PASS** | Race path vs LAB: same layout, paint mesh and geometry hashes (Workshop Club, Fuji Pro). Unchanged `event_judge.gd` on the real track, Club and Pro, both directions: claim +20 and complete; WALL KISS +12 (414.58 → 426.58 Club, 246.68 → 258.68 Pro authored; 549.18 → 561.18 Club, 356.52 → 368.52 Pro reversed); Pro wall hit faults, Club does not. No scoring / save / record file changed |
| Phase A preserved | **PASS** | `nti_contract_test` 399 checks, 0 failures, Phase A golden unchanged; Phase A files unchanged since Gate A (scope check 2) |
| Existing regression suite | **PASS** | `tools/run_godot_checks.sh` on `a70e572` (pinned Godot 4.7.2, isolated profile, 18:21–18:38 UTC): exit 0, 130 test entries, 163 PASS lines, 0 FAIL, no shutdown-hang warning. Includes `event_workshop_test` (modes, save/load, vehicle traces, wrong-edge control), `event_results_persistence_test` fresh + cold process (Practice / Club / Pro results, banking, records), `track_records_test`, Builder / Node Editor / touch tests. Summary in `evidence/regression_run_godot_checks_gate_b.txt` |
| QA70 / main / qa-channel | **PASS** | No existing file changed since the planning base (scope check 1); no merge, no PR, no version bump |
| Owner UI approval | **NOT RUN** | Requested on #159 (Gate B) |
| Android / device | **NOT RUN** | LAB tool; no phone, no APK (not requested) |

## Phase B test summary

`tools/track_intel/run_tests.sh` (pinned Godot, isolated profiles): **exit 0**.

| Step | Result |
|---|---|
| Scope check 1 (since `9cc9dd8`: files added only, inside the NTI paths) | PASS |
| Scope check 2 (since Gate A `cd4a658`: only `tools/track_intel/` modified) | PASS |
| `nti_contract_test.gd` (Phase A) | 399 checks, 0 failures — PASS |
| `nti_event_test.gd` (Phase B) | 519 checks, 0 failed — PASS |

`nti_event_test.gd` sections: judge-rule mirror vs source; reversal involution; 6 fixtures × 3 modes ×
2 directions (data untouched, deterministic, Phase A golden layout hashes, structural PASS, dynamic NOT
RUN, candidate rules); reverse rebuild vs exact reverse; stale authored layout on the reversed road;
race path vs LAB; 20 validator mutations; judge parity; read-only overlay; `golden_phase_b.json`
(36 cases + event source SHA-256s); nothing written to `user://`.

| Track (fixture) | Production event | Judged zones Club fwd / rev | Pro fwd / rev | Candidates | Validator (all modes, both directions) |
|---|---|---|---|---|---|
| Event Workshop #29 (open, ROAD) | Club | 9 / 8 | 19 / 19 | 20 / 19 | PASS, 0 WARN |
| Fuji Speedway Short (closed, circuit) | Pro | 27 / 26 | 46 / 42 | 28 | PASS, 2–6 WARN |
| Touge T7/R7 (open, ROAD) | Club | 11 / 11 | 25 / 25 | 24 | PASS, 0 WARN |
| Sweepers (built-in) | — (LAB what-if) | 6 / 8 | 12 / 13 | 20 | PASS, 2–4 WARN |
| Tile Builder seed 5 | — (LAB what-if) | 34 / 33 | 47 / 54 | 60 | PASS, 4–7 WARN |
| Driftwood (built-in) | — (LAB what-if) | 30 / 30 | 57 / 59 | 60 | PASS, 3 WARN |

Every WARN in the table is the `SPACING` heuristic (OUTSIDE → CLIP with little room); no other WARN or
FAIL occurs on a real layout.

## Visual evidence

Full-resolution originals (1920 × 1080 landscape, 1080 × 1920 portrait PNG; offline render, Godot GL
Compatibility / llvmpipe under xvfb, clean commit `a70e572`) are on the private Content Lab Drive, folder
[`2026-12-11_ISSUE-159_Nitro-Event-Intel_a70e572`](https://drive.google.com/drive/folders/1DPr6o8HQZUEv25cegNb348HIpYqwnyYg)
(`1DPr6o8HQZUEv25cegNb348HIpYqwnyYg`). File IDs, sizes, SHA-256 and the per-shot hashes are in
`content/issue-159/v001/manifest.json`; three previews are in `content/issue-159/v001/`. Every LAB shot
shows the legend and the details panel (mode, direction, production event or LAB what-if, judge rules,
validator verdict, car, profile, NOT AVAILABLE lines).

| # | Shot | What to check |
|---|---|---|
| 01 / 02 / 03 | Workshop #29, Practice / Club / Pro, authored | Same road and camera: Practice has no judged zone; Club 9, Pro 19 zones on the bands |
| 04 / 05 / 06 | The same, reversed | Regenerated for the other direction (Club 8, Pro 19), not mirrored; zones sit on the outer side of the same physical corners |
| 07 | Practice detail with candidates | Optional guidance only (dashed, "not scored"); no judged zone |
| 08 / 09 | Club / Pro detail | Judged fills (paint colours) over the bands; Pro bands narrower; labels KIND n · Zx–Zy |
| 10 / 11 | Pro detail: game paint only / overlay only | The translucent overlay matches the game's own painted strips |
| 12 / 13 | Club / Pro detail, reversed | Same place on the map, other direction |
| 14 | Candidates vs judged | Dashed geometric candidates beside the judged zones; bands off |
| 15 | Footprint, car RYU-32 (blue), profile PRO | Static judge body at each zone middle ("no pose"); details panel shows ENVELOPE CONFLICT for PRO |
| 16 / 17 / 18 | Fuji, Practice / Club / Pro, authored | Saved Pro event circuit; same geometry in the three modes |
| 19 / 20 | Fuji Club / Pro, reversed | Regenerated layouts |
| 21 / 22 / 23 | Fuji kerb detail (Club, Pro, Pro reversed) | Dashed kerb strip 0.42–1.83 m inside the legal edge; bands end before it |
| 24 – 28 | Touge (Terrain Builder route), Practice with candidates, Club / Pro both directions | Open route, start and finish swap ends when reversed |
| 29 | Sweepers Club with candidates | LAB what-if on a track without a production event; SPACING WARN pins |
| 30 / 31 / 32 | Phone portrait 1080 × 1920 | Controls on top, map, bottom sheet LEGEND / VALIDATOR / DETAILS |
| 33 / 34 | Track saved by the Terrain Builder (event_workshop_test save), Club authored / Pro reversed | Read-only preview of a Builder save; nothing written back |

Production reference (before): `before__prod_builder_club/pro` (Track Builder 3D with CLUB / PRO EVENT)
and `before__prod_drive_e30/blue` (race scene; the test places the car in the first Club zone and steps 42 physics ticks: OUTSIDE +20) rendered by
`event_workshop_test` at `cd4a658`, and re-rendered by the same test at `a70e572` (`after__prod_*`): the
test's event traces are identical (chain 137 / 138, technical 88.8289972326641 / 91.2519473462946 for E30 /
RYU-32) and all UI / HUD text is identical. The PNG bytes differ only by sub-pixel edge shifts in the 3D view
(0.4–2.2 % of pixels change by more than 16 / 255, outlines only), so this is visual, not byte, parity.

## Unresolved / for the owner

1. **Gate B UI approval** (mandatory before Phase C).
2. **Builder integration.** Decide whether a later phase may add a read-only layer inside the Terrain
   Builder / Node Editor (production files), or whether the separate LAB preview of saved tracks is enough.
3. **PRO profile vs legacy bands.** The legacy Club / Pro bands keep ≥ 0.65 m (road) / 2.1 m (circuit)
   from the legal edge, so the proposed PRO clearance 0.25–0.6 m conflicts on every lateral zone (CONTENT
   also on circuits). Change the envelope, or accept that PRO is an AI-only line outside the judged bands.
4. **Seam.** `event_layout.generate()` scans 0 … L without wrapping, so a corner across the start line
   is seen in two pieces. The candidates are seam-aware; when such a corner has no judged zone the
   validator says so (`UNUSED_CORNER` with a seam note), and a judged zone across the line is `SEAM` WARN
   (mutation test). None of the six fixtures has a judged zone across its start line. Left as the game has it.
5. **SPACING threshold** (0.5 lateral m per m of room) is a heuristic; its WARNs on Fuji, Sweepers, Tiles and
   Driftwood (OUTSIDE → CLIP) need a decision before it becomes a rule.
6. Workshop's stale-layout result is a WARN, not a FAIL (geometric coincidence of the S-bends; documented).
7. Cosmetic UI notes for the owner review: at 1920 × 1080 the track picker and one button truncate their text
   ("EVENT WORKSHOP #2…", "PROFILE CONTE…"); the capture run prints GL texture-leak messages at quit
   after its PASS line (the LAB scene is not freed before exit; images unaffected).
8. Stored-copy SHA-256 of the Drive uploads was not re-verified by download (metadata and size only).
