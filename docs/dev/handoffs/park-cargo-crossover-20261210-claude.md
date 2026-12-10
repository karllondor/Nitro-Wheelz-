# Drift Park · Cargo Crossover V6 (container yard rebuild)

```text
ISSUE / CLAIM / OWNER: owner request in a Claude Code session (no GitHub issue): rebuild the container-yard
  part of Drift Park (old CARGO RUN) into the "Drift Park – Cargo Crossover V6" concept sheet (2-page PDF),
  keep the carton boxes on corners, wall the yard with containers, ramps + jump over the tunnel.
MODEL / TOOL VERSIONS: Claude Code cloud session (model id reported in chat only); Godot 4.7.2-stable official
  (ed1daf0bf, pinned by .godot-version), headless + xvfb/opengl3 for stills.
BASE BRANCH + SHA: origin/qa-channel 634836da (v0.1.69, "Merge PR #129"). main (7a96eea) is older and is
  not an ancestor of qa-channel, so this branch starts from qa-channel.
WORK BRANCH + HEAD SHA: claude/stoic-planck-absjy3 (head = the commit carrying this file).
OTHER OPEN PRs REVIEWED: all open PRs listed 2026-12-10. Only #136 (Winter LAB, base qa-channel) touches
  the same files (net_protocol.gd +5/-1, park_controller.gd +2/-2 in setup(), park_environment.gd +3 in
  build()); its hunks are outside the code changed here, so a textual conflict is unlikely but must be
  checked when either lands.
PATHS TOUCHED: game/scripts/park/{park_site,park_air,park_environment,park_controller,park_stunt_world}.gd,
  game/scripts/net/net_protocol.gd, game/tests/park_site_test.gd, game/tests/net_park_peer.gd, new game/tests/capture_cargo_crossover.gd,
  docs (this handoff + evidence, QA_MATRIX).
PATHS NOT TOUCHED: drive model, race.gd, other Park areas (PAVED/plaza/loop/stunt lanes), Android export,
  version/CHANGELOG (no version bump requested).
```

## What changed

**Layout (park_site.gd, LAN layout revision 3 → 4).** The old CARGO RUN (rectangle of containers, central
tunnel roof) is replaced by the concept's route, traced from the PDF vectors (scale 0.1909 m/px; the
INDUSTRIAL rect 172 × 168 m is exactly the concept's yard):

- `CARGO_ROUTE_IN` (gate → north run → east serpentine → run-up) and `CARGO_ROUTE_OUT` (landing → west
  slalom → lower south section → back north through the tunnel → G2 finish), 7 m road, 1314 m open length.
- Continuous 0.55 m concrete barrier on both sides of the whole route, no gaps (`cargo_barriers()`), on the
  ramps it rises with the deck as a rail.
- 80 containers from the sheet + 2 tunnel walls + a 49-container perimeter ring isolating the yard; every
  fifth inner container stacked two high.
- The crossover: approach ramp (12.8 m, +4.5 m) → ~18.9 m gap → landing ramp (15.8 m, from 3.3 m down).
  The lower road passes through a 7.45 m-wide tunnel under the middle of the gap; tunnel roof deck at 3.0 m.
- Carton pyramids (`YARD_BOX_STACKS`, 9) on the outside of corners, where a wide drift clips them.
- Gatehouse, pallets, lamps, paint: edge lines, yellow arrows, chequered G1 start / G2 finish, "JUMP",
  "TUNNEL", 10/20/30 m board, "CARGO CROSSOVER" sign.

**Jump rules (park_air.gd, park_controller.gd).** Ramps are generic (`SITE.ramp()`); a cargo jump fails if
the car is over the tunnel lower than the roof, falls into the gap, or meets the landing ramp face below
its surface. A failed jump puts the car back at `CARGO_RETRY` before the approach ramp with "SHORT JUMP ·
TRY AGAIN" — no shortcut onto the lower road. LAN: recovery is marked like any reset.

**Collision (park_environment.gd).** Oriented, height-limited barrier walls (`_walls`) next to the existing
rect grid; tunnel roof deck hides when the camera is under it (not when the car is above 2 m).

## Tests (this container, Godot 4.7.2 headless, Linux)

PASS after the final code: `park_site_test`, `park_stunt_test`, `park_layout_test`, `task05_camera_skid_test`,
`tools/test_net_rounds.py --park` (both host roles) and `--damage`, `tools/check_project.py`,
`python3 -m unittest discover -s tests`.

Full `tools/run_godot_checks.sh`: every Godot spec PASS and `test_net_rounds.py` (race) PASS; it then FAILED
at `test_net_rounds.py --park` ("KARLL tour timed out at (270.9, 89.7)") because the LAN tour still drove
the old CARGO RUN rectangle, which is now containers and barriers. Fixed in `net_park_peer.gd` (the tour
passes the yard gates on the open apron instead) and both remaining net steps were re-run individually
(PASS). The full suite was not re-run end to end after that fix and after two cosmetic edits (container
tints, paint text rotation); the Park tests above were. Known warnings unchanged (ObjectDB leaks,
desktop_hud_layout_test audio-thread exit hang).

**Coverage note:** the LAN tour no longer drives through the yard. The Crossover route, jump and failed-jump
reset are covered single-player by `park_site_test`; in LAN only the layout fingerprint (revision 4 +
cargo geometry) and the reset recovery mark are exercised.

New assertions in `park_site_test`: lips/gap/open length, containers inside bounds and ≥ 2 m off the
centreline, stacked layer rests on a solid, the road is clear, tunnel bore/walls/deck, lower road clear
under the jump, 109 lane-to-lane shortcut probes all blocked, cartons not inside containers, roof
hide/restore, a 30 km/h negative control (fails → reset at CARGO_RETRY), and a full bot drive G1 → jump → G2
(CARGO_DRIVE launch 72 km/h, top over deck 5.77 m, 1 jump attempt, 5 reversals, 134 s).

Measured jump window (debug sweep, Lada, ARCADE_PLUS): ≤ 50 km/h fails; 53–65 km/h lands on the landing
ramp; ~88–95 km/h overshoots the ramp onto flat road (still a landing). Peak 5.77 m over the deck at 72 km/h.

## Honest limits / owner decisions

- The bot needs 5 reversals at the three tightest hairpins of the sheet (centre radius 5.3 m at (336,92),
  4.9 m at (292,147), 4.2 m at (250,114)). The car's kinematic minimum radius is ~3.5–3.9 m, so they are
  driveable, but they are very tight for a 7 m road with a car. **Owner: drive them; if they feel like a
  3-point turn, widen those three arcs** (the barrier generator follows the route automatically).
- Separate start/finish gates exist as paint only; checkpoints / timer from the sheet's p.2 are NOT
  implemented (not part of the request).
- Ramp heights/lengths and the 53 km/h minimum are first values; tune on the phone.
- Phone / Android performance, touch feel and two-device LAN: NOT RUN.

## Dev Log

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 7a96eea7453bc14135943d0c47546584bcced777
CONTENT_PLAN: show the yard before (old CARGO RUN) and after (Cargo Crossover) from the same plan camera,
  plus the jump over the tunnel and the lower road, as offline renders from the real scene.
CONTENT_STATUS: READY_FOR_EDIT (14 originals uploaded and size-verified); SOURCE_QUALITY: REVIEW_REQUIRED
STORY: docs/dev/handoffs/park-cargo-crossover-20261210-claude-evidence/STORY.md (staged; collector moves it to content-lab)
MANIFEST: docs/dev/handoffs/park-cargo-crossover-20261210-claude-evidence/manifest.json
DRIVE: 90_INBOX/2026-12-10_Park-Cargo-Crossover_claude-stoic-planck
  https://drive.google.com/drive/folders/1D_uhyHn7KemjVnUXVVnUyhqGaFYD_1NH
BRAKI: no video clip and no phone capture; "before" is a reconstructed render of 634836da made today;
  no PR folder in 01_STORIES yet (package waits in 90_INBOX).
```
