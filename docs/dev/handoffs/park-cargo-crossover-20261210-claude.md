# Drift Park · Cargo Crossover V6 (container yard rebuild)

```text
ISSUE / CLAIM / OWNER: owner request in a Claude Code session (no GitHub issue): rebuild the container-yard
  part of Drift Park (old CARGO RUN) into the "Drift Park – Cargo Crossover V6" concept sheet (2-page PDF),
  keep the carton boxes on corners, wall the yard with containers, ramps + jump over the tunnel.
  Revision 2 (owner notes, same day): no walls — wide broken lines; containers mark the straights, corners
  are paint; a START button for a scored run to the finish; ramps closer, landing ramp at roof height so a
  slow car drops onto the roof and drives down.
MODEL / TOOL VERSIONS: Claude Code cloud session (model id reported in chat only); Godot 4.7.2-stable official
  (ed1daf0bf, pinned by .godot-version), headless + xvfb/opengl3 for stills.
BASE BRANCH + SHA: origin/qa-channel 634836da (v0.1.69, "Merge PR #129"). main (7a96eea) is older and is
  not an ancestor of qa-channel, so this branch starts from qa-channel.
WORK BRANCH + HEAD SHA: claude/stoic-planck-absjy3 (revision 1 = c1b9e08c; head = the commit carrying this file).
OTHER OPEN PRs REVIEWED: all open PRs listed 2026-12-10. Only #136 (Winter LAB, base qa-channel) touches
  the same files (net_protocol.gd +5/-1, park_controller.gd +2/-2 in setup(), park_environment.gd +3 in
  build()); its hunks are outside the code changed here, so a textual conflict is unlikely but must be
  checked when either lands.
PATHS TOUCHED: game/scripts/park/{park_site,park_air,park_environment,park_controller,park_stunt_world}.gd,
  new game/scripts/park/park_cargo_run.gd, game/scripts/race/race.gd (one line: wall hit -> run scorer),
  game/scripts/net/net_protocol.gd, game/tests/{park_site_test,net_park_peer}.gd,
  new game/tests/capture_cargo_crossover.gd, docs (this handoff + evidence, QA_MATRIX).
PATHS NOT TOUCHED: drive model, drift scorer, other Park areas (PAVED/plaza/loop/stunt lanes), Android export,
  version/CHANGELOG (no version bump requested).
```

## What is in the game now (revision 2)

**Layout (park_site.gd, LAN layout revision 5).** The old CARGO RUN is replaced by the concept's route,
traced from the PDF vectors (0.1909 m/px; the INDUSTRIAL rect 172 × 168 m is exactly the concept's yard):

- `CARGO_ROUTE_IN` (gate → north run → east serpentine → run-up) and `CARGO_ROUTE_OUT` (roof / landing →
  west slalom → lower south section → back north through the tunnel → G2 finish), 7 m road, 1314 m.
- **No concrete on the ground.** The road is marked by wide broken edge lines (0.45 m, 6 m paint / 1.6 m
  gap). Guard rails remain only where the road is raised: along both ramps and along the tunnel roof (those
  hang from the deck, so the lower road under the roof stays open).
- **Containers mark the straights:** 44 new containers (`CARGO_ROAD_CONTAINERS`) stand 0.75 m off the edge
  of every straight where they fit without touching another lane; corners are paint only. With the 80 sheet
  containers, 2 tunnel walls and the 49-container perimeter ring: 175 ground containers (+ stacked tops).
- **The crossover:** approach ramp 12.8 m up to 4.5 m; lip 2.5 m from the roof's edge; the tunnel roof
  (3.0 m, 12.8 m long) continues as the landing ramp (15.8 m down to the road) — one descending deck with a
  level start (`"flat"`). Measured with the Lada: ≤ ~11 km/h falls into the gap → "SHORT JUMP · TRY AGAIN"
  before the ramp; 20–44 km/h lands on the roof and drives down; 45–68 km/h flies over the roof onto the
  landing ramp; ≥ ~70 km/h lands on the road beyond it.
- Carton pyramids (9) on the outside of corners; gatehouse, pallets, lamps, chequered G1 / G2 lines, arrows,
  "JUMP", "TUNNEL", 10/20/30 m board, "CARGO CROSSOVER" sign.

**CARGO RUN (new park_cargo_run.gd).** Stop in the start box before the G1 line → **START CARGO RUN** button
(tap; E on keyboard, X on a controller). The panel shows time, banked points + live chain ×multiplier and
checkpoint n/26. Drift points use the standard `NitroDriftScorer` (angle × speed × combo, transitions, edge
proximity); drifting outside the lines scores nothing; a wall/container contact or spin loses the open
chain; a short jump loses it too and the clock keeps running. 26 checkpoints (every ~45 m, none in the jump
zone) must be passed in order: a skipped one is announced at once and the finished run shows **RUN NOT
COUNTED**. Leaving the yard, RESTART or recovery cancels the run. Best score / time are kept in
`user://park_cargo_run.cfg` (only valid runs).

## Tests (this container, Godot 4.7.2 headless, Linux)

See the final report for the full-suite result of this revision. Run individually after the final code:
`park_site_test`, `park_stunt_test`, `park_layout_test`, `task05_camera_skid_test`, `park_damage_test`,
`park_tutorial_test`, `park_navigation_test`, `tools/test_net_rounds.py --park` — all PASS.

`park_site_test` (Cargo part) now checks: lips meet the route; the landing deck begins as the roof at roof
height; the lip is 1.5–4 m from the roof and clearly above it; length ~1.3 km; containers inside bounds,
stacked tops resting on solids, none on the road; every road container 0.6–1.2 m off the edge; **no ground
barrier** (every rail piece runs along a raised deck); roof rails keep a car on the roof and do not block
the lower road; tunnel bore 7–8.5 m; 26 checkpoints on the road and outside the jump zone; cartons not inside
containers. Drives: 7 km/h roll off the lip → gap → reset before the ramp; 30 km/h → lands on the roof
and drives down to the road; START button only in the start box; a skipped checkpoint is counted; the full
scored run G1 → jump at 60 km/h → G2 (`CARGO_RUN score=322 time=123.7 s checkpoints=26 missed=0`, 2 bot
reversals at hairpins, 4 container contacts).

The LAN tour (`net_park_peer.gd`) passes the yard gates on the open apron since revision 1; the Crossover
itself is covered single-player.

**North wall (owner, same day):** the north straight had three container rows; the two sheet rows were
removed and one row stands along the road, two containers high (12 boxes + their tops, in
`CARGO_ROAD_CONTAINERS`, 6th element `true` = stacked). The outer ring stays single.

Full `tools/run_godot_checks.sh` for revision 2 (head 381e9a72, Godot 4.7.2, Linux container): all 111 steps
ran to the end, SUITE_EXIT 0, including the three LAN net rounds (race, park, damage). Known warnings
unchanged (ObjectDB leaks, desktop_hud_layout_test audio-thread exit hang). Android, phone touch/feel/
performance and two-device LAN remain NOT RUN (not possible in this container).

## Honest limits / owner decisions

- Without walls a player can cut across between lanes; such a run is not counted (checkpoints), but free
  driving there is open. If that feels wrong, more containers between close lanes is the next step.
- The three tightest hairpins of the sheet (centre radius 4.2–5.3 m) remain; the bot still needs 2
  reversals. Owner to drive them; widening is a data change in `CARGO_ROUTE_*`.
- Jump speed window, ramp heights and the 45–68 km/h landing window are first values; tune on the phone.
- The START button position (top centre) and its tap on a phone: NOT RUN on a device.
- Phone / Android performance, touch feel and two-device LAN: NOT RUN.

## Dev Log

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 7a96eea7453bc14135943d0c47546584bcced777
CONTENT_PLAN: show the yard before (old CARGO RUN) and after (Cargo Crossover) from the same plan camera,
  plus the jump over the tunnel and the lower road, as offline renders from the real scene; v002 adds the
  owner's notes (paint lines, container-lined straights, roof landing, CARGO RUN button and panel).
CONTENT_STATUS: READY_FOR_EDIT (v001 14 + v002 15 originals uploaded and size-verified); SOURCE_QUALITY: REVIEW_REQUIRED
STORY: docs/dev/handoffs/park-cargo-crossover-20261210-claude-evidence/STORY.md (staged; collector moves it to content-lab)
MANIFEST: docs/dev/handoffs/park-cargo-crossover-20261210-claude-evidence/manifest-v002.json (v001: manifest.json)
DRIVE: 90_INBOX/2026-12-10_Park-Cargo-Crossover_claude-stoic-planck
  https://drive.google.com/drive/folders/1D_uhyHn7KemjVnUXVVnUyhqGaFYD_1NH (v002 subfolder 1F_5WTSQhoSSZVFHlzdQ1T6RDmjOfK-jG)
BRAKI: no video clip and no phone capture; "before" is a reconstructed render of 634836da made today;
  no PR folder in 01_STORIES yet (package waits in 90_INBOX).
```
