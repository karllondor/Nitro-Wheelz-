# NTI 1.0 — Gate A report (Phase A, #158)

Code commit with all Phase A behaviour: `b372e8bcc2c4b798cba168dd26619432b29dba9e`. The later
evidence/handoff commit on the same branch changes only test logging and docs. Branch
`claude/gracious-pascal-148eed`, base `9cc9dd83f65990c1d1f831d803e5e27a95ba9576`. Godot
`4.7.2.stable.official.ed1daf0bf` headless (Linux container). **Stop here: owner visual review is
required before Phase B.**

## Verdict per Gate A criterion

| Gate A criterion (master plan) | Result | Evidence |
|---|---|---|
| Correct five zones | **PASS** | Five equal bands span the legal width (error 0.000000 m) on all 18 fixtures; beyond-legal offsets fall outside; u/offset round trip; screenshots 02, 07, 10–25 |
| Signs | **PASS** | Clockwise ring net turn +360 (right-hand), counter-clockwise −360; event_layout `turn` east→south positive; OUTSIDE/CLIP strips of 8 event layouts land on the outer/inner bands of their corner; Park west lobe left-hand, east lobe right-hand |
| Joins and seam | **PASS** | Tangent continuous at every station incl. seam (≤ 0.144 rad, spline/Park sources); seam gap = step; start line rotated into a corner → one corner run across the seam, total turn unchanged (359.3/359.3°); Tile Builder knot joins curvature step 0.0036 1/m; screenshots 04, 05, 17 |
| Widths | **PASS** | Legal width follows compiled variable halfwidths on a 12–34 m ring (worst 0.021 %, band-edge step ≤ 0.081 m incl. seam); Shin-Kawa 23.88–26.00 m read from geometry; no preset hardcoded; screenshot 10 |
| Reverse | **PASS** | Reversed view vs Node Editor REVERSE rebuilt through Track DNA on 6 tracks: positions ≤ 0.019 m, bounds ≤ 0.014 m, curvature ≤ 0.0006 1/m; Z(6−i) == Z(i) in the world (0.000000 m); reverse twice = identity; screenshots 03, 05 |
| Elevation | **PASS** | Heights = Track DNA road heights (0.0000 m) on Workshop, Fuji, Touge; grade sign follows travel; Cargo and layered crossings separated by height |
| Route boundaries / projection | **PASS** | Cursor never jumps strands on Park eights/route (0 lost, 0 layer errors; naive projection jumps 66 times — negative control); crossing points flagged ambiguous with 2 strands; Cargo roof vs road under it and the multilevel bridge vs underpass resolved by height; parallel Tile strand kept |
| Deterministic hashes | **PASS** | Rebuild and export byte-identical (in-process and across two separate runs); golden baseline `game/tests/track_intel/golden_phase_a.json` matches (39 golden checks); 2 mm move changes the hash, 0.1 mm noise does not |
| Cache invalidation, save schema | **PASS** | Hit on identical data; rename keeps; knot move, width change, direction change invalidate; nothing written into track data; no save field added |
| No changed collision geometry | **PASS** | No existing file modified (`tools/track_intel/scope_check.sh`); compiled road-edge hashes pinned in the golden file; hard face == real wall collider 0.0000 m on 240 rays; overlay adds no collision objects and leaves the colliders unchanged |
| No changed event scores / saves | **PASS** | Event layouts (8 cases) hashed in the golden file and unchanged by the overlay; no scoring or save code touched |
| Park geometry and Cargo Crossover intact | **PASS** | Plaza 340 × 260, donuts R10, eights R9/R19, 7 m corridor asserted; painted path lengths equal; Park boundaries VIRTUAL (breach = invalid practice run, not a collision); Cargo read-only |
| Read-only visualization on real geometry | **PASS** | TRACK ZONES LAB renders the real `NitroDriftTrack`/`NitroParkTrack` nodes with `NitroZoneOverlay`; 26 captures |
| Existing regression suite | **PASS** | `tools/run_godot_checks.sh` (pinned Godot 4.7.2, isolated profile): exit 0, 130 test entries, 163 PASS lines, 0 FAIL; 1 WARNING = known headless shutdown hang after `winter_lab_test` printed PASS (handled by the runner). Summary in `evidence/regression_run_godot_checks.txt` |
| Owner visual review | **NOT RUN** | Requested on #158; mandatory before Phase B |
| Android / device | **NOT RUN** | Phase A is a LAB tool; nothing was run on a phone |

The full per-check list (399 checks, 0 failures) is in `evidence/contract_checks.txt`; numbers above
are quoted from it and from `samples/report.json`.

## Visual evidence

Full-resolution originals (1600 × 1600 PNG, offline render, Godot GL Compatibility/llvmpipe under xvfb)
are on the private Content Lab Drive, folder
[`2026-12-11_ISSUE-158_Nitro-Track-Zones_b372e8b`](https://drive.google.com/drive/folders/1zwJ1-pCikOE7zoWpnCkX04KvFdooIrzh)
(`1zwJ1-pCikOE7zoWpnCkX04KvFdooIrzh`); file IDs, sizes and SHA-256 per shot in
`content/v001/manifest.json`. Three 800 px previews are in `content/v001/`.

| # | Shot | What to check |
|---|---|---|
| 01 / 02 | Sweepers, zones off / on | Same camera; Z1 red on the left of travel (outside of this clockwise loop), Z5 blue inside, green start line, chevrons |
| 03 | Sweepers reversed | Colours swap sides; corner hands flip (C03 R → L) |
| 04 / 05 | Seam detail, both directions | Bands continuous through the start line |
| 06 / 07 | Corner C02, off / on | Bands follow the drawn asphalt edge to the barrier |
| 08 / 09 | Driftwood overview, tightest corner (R15) | Long circuit, decluttered labels |
| 10 | Shin-Kawa variable width | Bands widen and narrow with the road |
| 11 / 12 | Workshop #29 (ROAD 12 m, terrain) | The game's own painted OUTSIDE zone shows in Z5 outside the left-hand C02 |
| 13 / 14 | Terrain Builder Touge route | Open route, elevation 91–136 m |
| 15 | Fuji (Node Editor, terrain) | Closed node-edited circuit |
| 16 / 17 | Tile Builder seed 5 | Knot joins |
| 18 / 19 | Park route + crossing | VIRTUAL magenta boundaries, crossing markers (yellow) |
| 20 / 21 / 22 | Park eights R19 / R9, donut R10 | Lobe hands, ring = one left-hand run |
| 23 / 24 | Cargo Crossover overview + crossing | Upper strand with HARD railed deck edges over the SOFT lower road |
| 25 | Testandori | 16 corners |
| 26 | LAB UI | Read-only panel: track picker, ZONES/EDGES/LABELS/REVERSE/FIT, hash |

## Unresolved / for the owner

1. Owner visual review of the captures (Gate A).
2. `NitroProRoute` (#157) keeps its approximate wall distances (up to 0.234 m) and lifts the Cargo lower
   strand by 3.0 m; NTI does not change Pro Driver files (see `AUDIT.md`). Decide whether Phase B or
   #157 should consume NTI bounds instead.
3. Open draft PR #155 changes Cargo geometry; if merged, the Cargo hashes in the golden file must be
   refreshed by an owner-approved commit.
4. Width tier MEDIUM (#51) does not exist; terrain bridge classes and the tunnel bore are not sampled as
   separate hard faces.
5. Stored-copy SHA-256 of the Drive uploads was not re-verified by download (metadata and size only).
