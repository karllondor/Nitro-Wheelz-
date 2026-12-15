# NITRO REFERENCE DRIFT PACK — REF LAB 1.3 (#164, Owner QA 2026-12-15)

REF LAB 1.3 is versionCode 4. It is built on REF LAB 1.2 (versionCode 3, `agent/gpt-ref-lab-1-2` @ `b21a06ad`):
- WiseFab / ODESSA kits, the wheel and stance setup, and KAIJU #149 ORIGINAL/REVISED are kept unchanged.
- The recorder setup snapshot is kept unchanged.

What the Owner asked for, in chat on 2026-12-15:
1. Fix the invisible wall at the marked corner of Warsaw.
2. Correct the two wrong explanations in the 1.1 report.
3. Fix Warsaw's geometry at IZ3.
4. Test the true-scale reference line on all seven tracks.
5. Keep WiseFab, the wheel settings and the KAIJU handling.
6. Keep old recordings compatible.

## 1. Invisible wall at Warsaw's waist junction (Owner-marked corner)

**Cause.** On the shared-asphalt union (Warsaw, Mondello), the car-centre clearance (production: the centre stays 1.18 + 0.10 m from the barrier face) used the minimum over the route's segments of each segment's signed distance.
- Inside the union, that number is only the depth inside the **deepest single pass**.
- At a junction, the edges of two passes cross inside the asphalt. There the code measured the car to an edge that the other pass covers, and stopped it 1.3 m short of nothing.
- The owner-marked corner is the waist junction next to the tip of the right infield (world ≈ 80, 9).
- The same thing happens at the mirror tip at the top of the waist (≈ 77, −45) and at one Mondello junction (≈ −41.6, 117.5).
- The body probes (corners, bumpers, doors) were correct: a probe outside every pass is outside the union.

**Fix** (`nti_reference_track.gd`):
- `union_true_sdn(q, rmax)` gives the true signed distance to the union's boundary.
  - If the nearest single-pass edge is a real boundary, it returns that edge directly.
  - Otherwise it sphere-traces 48 rays from the point. This is exact to 5 mm and only runs at junctions.
- `_u_resolve_wall` uses it for the car centre.
- `wall_clearance` (recorder telemetry) uses it up to 6 m.
- Sharp infield tips also get a **tip post**: the corner-join post now follows the barrier-face contour out to the solid tip, so no part of the tip collides without a visible wall.
- Body probes, walls elsewhere and the 1.0 tracks are unchanged.

| measure | 1.1 | 1.3 |
|---|---|---|
| Real-scene drives through the marked corner from 37 start points × 12 headings at 14 m/s: contacts with no visible wall within 0.35 m of the body | **9** of 258 contacts | **0** of 255 |
| Same at the top-of-waist tip (Warsaw) / Mondello junction | not measured before the fix | 0 of 333 / 0 of 269 |
| Area where the car centre was stopped at a covered edge (0.5 m grid): Warsaw / Mondello (union test, negative control) | 1.25 m² / 0.75 m² | 0 still stopped |
| Car centre still stopped at every real boundary | — | Warsaw 3988/3988, Mondello 5297/5297 |
| Tip posts | 0 | Warsaw 2, Mondello 1 |

Evidence: `v13/evidence/warsaw_junction_invisible_wall_before_after.png`.

## 2. Corrections to the 1.1 report

Both explanations in the 1.1 report (#164 comment 7650217911, `REFERENCE_PACK_1_1.md`, the 1.1 handoff, the 1.1 Dev Log story and manifest) were wrong. They are corrected in place: the original text is struck through and the correction is dated.

**IZ3.** There was no "10 m digitising flick that let V1 pass".
- The 1.1 road at the IZ3 box ran with about half its width **behind the official wall**. The 1.0 digitising put the centreline along the wall, and 1.1 kept that.
- V1's road over the validator window (s 253.8–259.8 m) was nearly straight: mean curvature −0.00138, R ≈ 725 m, bending left. That is under the validator's straight limit (1/300), so it got only a STRAIGHT WARN. V1's right kink lies 14–19 m after the window.
- 1.1 bends left more firmly there (R ≈ 151 m), so it FAILs.

**Clip wall contacts.** There was no slide; the drift angle at impact was about 2°.
- The capture car crossed the road at 45–68° to it and hit the visible outer wall nose-first at s 128 m (52 km/h, impact 11 m/s). The 52° on the HUD is the spin after the hit.
- Cause: the 1.1 guide crosses the road too steeply there, from −5.3 to +9.3 m in about 30 m. The 1.1 mapping stretches the official line with the road width; the official line itself moves 7 m there, and V1 moved 11 m. The capture's pure-pursuit driver then cut that crossing even more sharply.
- The second, light touch (t 18.05 s) is not driving: the capture releases every input at its 16 s limit and the car coasts into the wall.

## 3. Warsaw IZ3 geometry (new v13 files; the accepted 1.1 files are unchanged)

**The official wall.** The asphalt side of the official wall at the top of the waist was traced from the official map, from the OZ4 side to past the crossing:
- `tools/track_intel/reference/maps/REF05_wall_iz3.json`, 213 points;
- traced per pixel column, with the IZ3 hatched box masked;
- registered as world = (map_px − origin) × 0.08694 m/px. The origin was fitted by ordered nearest-point refinement of REF05 `line_px` against the 1.0 raw line (residual mean 4.2 px, max 12.7 px).

**The fit.** `fit_circuit_v11.py --rev 1.3` moves the 1.0 path sideways before the fit:
- the road's edge, with the barrier face at +0.10 m, goes on the traced wall wherever the wall lay inside the 24 m road;
- smooth 30 m ramps, maximum shift 13.8 m at 1.0 station 255.5 m.

In that stretch the road is now registered to the map, so the official line keeps its **true map position** there, blended over 45 m. Everywhere else it keeps the 1.1 mapping.

| Warsaw | 1.1 (accepted, kept for old runs) | 1.3 |
|---|---|---|
| road at the IZ3 box | half the width behind the official wall | edge on the official wall |
| in-game IZ3 target to the official box | 9.6 m | **0.5 m** |
| guide line to the IZ3 target | 17.8 m (wrong side of the road) | 5.1 m |
| Phase B validator | FAIL TURN_MISMATCH IZ3, WARN 4 | **no FAIL**, WARN 1 |
| zone ids / order / sides | OZ1 IZ2 IZ3 OZ4 OZ5 OZ6 OZ7 | unchanged |
| width / kerbs / approach / runout | 24 m / 1.25 m / 25.0 m / 38.4 m | 24 m / 1.25 m / 25.1 m / 39.0 m |
| geometry hash (golden) | `7b28960a…` | `48255b27…` |

The track file is `game/tracks/reference/v13/ref05_warsaw_v13.json` with its `.layout.json`.
- New id `ref05_warsaw_v13`, `nti_reference.revision` = "1.3".
- It records SHA-256 links to the 1.0 and 1.1 files it comes from.
- The hub drives Warsaw on v13 and keeps the v11 file, so runs recorded on 1.1 keep the geometry they were driven on.
- The other six tracks use their accepted 1.1 files, byte-identical.

The scope guard now checks:
- no existing file under `game/tracks/reference`, `game/assets` or `game/cars` is modified, renamed or deleted;
- new files are allowed only as `game/tracks/reference/v13/ref0N_<name>_v13(.layout).json`.

Evidence: `v13/evidence/warsaw_iz3_v11_vs_v13.png`.

## 4. True-scale reference line: tested on all seven tracks, not adopted

`fit_circuit_v11.py --rev 1.3 --guide true` keeps the official line at its true map position on the 24 m road (ordered projection of the raw map points), with the road width only as the upper limit. It was compared with the 1.1 mapping (lateral fraction of the 1.0 half width × 12 m).

| track | largest sideways move in 30 m (m), 1.1 → true | mean gap line → zone target (m), 1.1 → true | spans past the wall limit, 1.1 → true |
|---|---|---|---|
| Ferropolis | 15.09 → 8.93 | 2.79 → 4.26 | 7 → 2 |
| Jarama | 10.41 → 6.34 | 5.35 → 6.83 | 1 → 0 |
| Vallelunga | 12.84 → 7.96 | 5.19 → 7.03 | 3 → 0 |
| Mondello | 14.56 → 11.92 | 3.37 → 5.96 | 2 → 0 |
| Warsaw (1.3 road) | 15.61 → 10.28 | 6.19 → 5.00 | 10 → 3 |
| Ahvenisto | 11.32 → 6.24 | 7.11 → 8.38 | 1 → 0 |
| Bikernieki | 12.94 → 8.59 | 3.50 → 5.91 | 1 → 0 |

**Result.** True scale gives gentler crossings on every track, and the line almost never needs to pass the wall limit.

**Why it is not adopted.** On six tracks it moves the line 1.5–2.6 m further from the zone targets on average. The official roads are narrower than the constant 24 m road, so at outer zones the true line stays 2–4 m inside the edge, where the zone targets are.
- The judge scores an outer zone at full quality only when the rear is within 0.5 m of the edge, and at zero from 3 m.
- So a driver following the true line exactly would score almost nothing at the outer zones.

**A third variant was also rejected.** "True scale between zones, the 1.1 line over each zone" made sharp bends: line radius down to 3–5 m.

**What ships.** The six tracks keep the 1.1 line. Warsaw uses true scale only where its road is now registered to the map (IZ3).

Evidence: `v13/evidence/guide_true_scale_test.png` and `v13/evidence/fit_report_1_3_*.json`.

## 5. Kept from 1.2

- CAR SETUP: steering kits, wheels, camber/spacers and KAIJU #149 A/B.
- The setup snapshot in the run manifest and the NWR stance metadata.
- Recorder, run store, export, PRO SCORE, CLASSIC, replay formats, physics and cars.
- The only 1.3 changes to existing code:
  - the union collision functions in `nti_reference_track.gd`, which are used only by the physical-union tracks Warsaw and Mondello;
  - the hub's Warsaw path and label.

Old runs replay on the geometry they were recorded on. 1.0 and 1.1 files are unchanged; replays store poses.

## 6. Tests

See the handoff `docs/dev/handoffs/issue-164-1.3-20261215-claude.md` for the exact runs, commit and counts.
