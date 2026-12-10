# NITRO PRO DRIVER 1.0 — Autonomous professional drift driver

Owner direction: 2026-12-10, including the final correction retaining all three profiles. Status: OWNER-APPROVED ISOLATED R&D / POST-QA70 BACKLOG; production integration forbidden until separate Owner GO. Executor: Claude Opus, highest available effort. Branch: `experiment/nitro-pro-driver-v1`. Frozen starting QA baseline: `fbde76f4fc6caa185086f651c07773963959dcf7` (qa-channel v0.1.70, merged #156; physical Owner QA not assumed). Related #27 (demonstration ghost / future academy), #126 (Content Lab), #155 (Cargo Crossover V6).

## 1. Objective and non-negotiables

One reusable autonomous driver/controller, three selectable parameter/strategy profiles sharing trajectory planning, state estimation, vehicle adaptation, input contract, safety and recovery. Professional drifting is the central deliverable, not optional polish. The visual target is a highly skilled real drift competition driver (Drift Masters level): decisive initiation, fast stable approach, sustained controlled angle, clean countersteering, high momentum, outside-wall proximity with clearance, accurate clipping, smooth fast transitions, natural throttle/brake/handbrake modulation and convincing exits. A slow centerline follower is not a successful PRO or CONTENT result. Never chase score or smoke at the expense of line quality. Respect sections where grip driving, braking, recovery or jumping is physically appropriate.

Actual car motion must come entirely from the existing driving simulation and its real steering, throttle, brake and handbrake input contract (and existing gear input if applicable). No transform/velocity overrides, spline animation, teleporting during measured runs, invisible assist forces, fake physics, artificial grip/power, score or smoke injection, hidden retries/cuts, or fake replay samples. Initial placement must use normal race start/reset. Preserve production player physics, tuning, score, input, AI-free paths, tracks, saves and protected art.

## 2. Three profiles — one shared controller

- **SAFE DRIVER** — repeatable, clean, conservative margin/speed targets; stable grip or controlled drift as appropriate; intended for QA, endurance and route validation. Not the visual standard for PRO. Must still use the real controls.
- **PRO DRIFTER (primary/default LAB profile)** — high sustainable angle and pace, linked corners, clipping, close but contact-free wall runs, confident transitions. Optimize for actual skilled driving. Use route-specific feasible limits, not a single fixed slip-angle target.
- **CONTENT DRIVER** — same professional controller, with a spectacle-oriented objective: expressive but feasible initiation, long controlled slides, strong natural smoke, visually compelling lines and transitions. No intentional collisions, stunts outside the chosen route, exaggerated physics or recording tricks. Reject unsafe or failed footage rather than weakening quality gates. It may share the PRO trajectory where it is already best.

Profiles are tunable configurations/strategies, not separate implementations or duplicated vehicle models. Expose the three in isolated LAB controls; no production menu changes. Safe recovery is shared by all three and logged; a recovered crash is not an accepted showcase run.

## 3. Owner-selected track matrix and complete roster

Discover real IDs and geometry from the pinned QA tree. Record IDs, direction, surface, track hashes, car profile/physics hashes and availability. No silent substitutions or invented tracks. If a named track is missing, document the blocker, finish available work, and propose an explicit resolution.

| Track | Driving target |
|---|---|
| Sweepers | Fast linked sweepers, sustained angle/momentum, confident transitions. |
| Fuji Speedway Short | High-speed initiation, clipping, outside line and controlled exits on the actual existing short layout. |
| Drift Park — track between containers | Use QA70 Cargo Crossover V6 and the actual between-container section/route (#155). Identify whether it has a distinct course; if not, use the existing Cargo Run and report coverage of the requested section. Respect checkpoint order, actual deck/road elevations, walls, jumps and landing speed envelopes. Do not redesign/widen the track. Tight hairpins may require slower grip manoeuvres; reversals/recovery are not a clean showcase pass. |
| Touge | Select and identify one existing representative technical mountain ROAD/ROUTE with elevation, connected corners and narrow boundaries. Full legal start-to-finish route, not a fabricated loop. Record chosen ID and rationale. |

**Every currently playable car in the QA70 catalog**, including selectable materially different powertrain variants, not just LADA/KITSUNE/KAIJU. Enumerate actual game data and use existing default tuning. Begin with low-, medium- and high-power representatives for development, then qualify the complete roster across all four routes and all three profiles. Test fixtures may select locked cars without writing player unlocks. SUMMER/dry is the initial controlled baseline. Winter, multiplayer, tandem opponents and tutorial UI are future integrations, not required in this LAB.

## 4. Audit and architecture

Read AGENTS.md, coordination protocol, WORK_STATE, existing open issues/PRs, current QA70 code, replay/ghost/input/physics/scoring/track/park and diagnostics. Read current canonical Content Lab workflow and quality policy on main before work and handoff. Claim the issue and report exact model and branch. Detect existing controllers, scripted test drivers, track samplers and replay facilities; reuse appropriate modules rather than duplicate them. Pin and report actual route and car inventories. Do not pull pending work into this branch without approval.

Compare a lightweight feedback baseline with at least one meaningful anticipatory/planning approach (e.g. curvature/speed planning + lookahead with closed-loop slip/yaw control, or bounded predictive optimization). Choose based on evidence and runtime cost; no mandatory heavyweight ML, online services, or expensive dependency. Use distance-along-route, curvature, road width/elevation, collision envelopes and surface/car capabilities to produce feasible entry/exit speed, lateral line, yaw/slip targets and transition timing. Separate planning from fast input control; preserve fixed simulation step and deterministic seeds. Account for wheelbase, steering limits, power/torque, braking, available grip and different handling; no per-car hand-authored fixed transform path. Track-specific route/clipping metadata or tuning is allowed when clearly versioned and justified; no geometry modification.

Use actual body footprint and swept clearance, not just centerline distance. Support closed circuits, open routes and ordered Cargo checkpoints/height context. Include no-input/driver-disabled regression, manual takeover or STOP, pause/resume, reset and lifecycle tests. Prefer new isolated files/tests and a narrow opt-in adapter. No production UI or unrelated refactors; no edits on qa-channel, main or other agents' branches. Do not integrate audio LAB, Winter, renderer or other pending tasks.

## 5. Measurable verification

Before implementing, define metric definitions and per-route/car feasibility thresholds. Use actual game telemetry and geometry; record chosen drift angle/pace/clearance bands, driftable segments, clipping windows and transition targets. Do not lower thresholds after seeing poor results without transparently documenting why. Prefer offline headless batch trials for fast iteration, then actual rendered runs and replay verification. For every available track × car × profile, report multiple reproducible attempts (target at least three independent controlled starts/seeds where supported), completion, ordered checkpoint/lap validity, collisions including light contacts, off-road time/distance, spins/reversals/recoveries, drift fraction on driftable segments, angle distribution, speed distribution, clipping error, wall clearance, transition timing/smoothness, banked score (diagnostic, not sole objective), CPU time and p95. Record exact settings and seeds and keep failure evidence, not cherry-picked wins.

SAFE prioritizes valid repeatable completion; PRO/CONTENT require clean complete runs AND convincing linked drift on appropriate segments. Accepted showcase runs: zero wall/obstacle collisions, zero uncontrolled spins/off-track failures, no forced resets or cuts, valid checkpoint order and replay. Do not promise success on every physically incompatible car/route combination: record FAIL/BLOCKED with root cause rather than fabricate a pass. Report coverage matrix, best/median/worst metrics and repeatability; a single successful run is not sufficient proof. Owner is final judge of style; deliver no claims of Drift Masters quality without visual evidence and Owner QA.

Benchmark with driver OFF vs ON on identical scenes/settings; report controller planning/input cost separately from frame cost, memory, p95, real-time stability, and Android results only if tested on physical hardware. Keep actual game physics unchanged; do not sacrifice mobile stability.

## 6. Ghost Factory and Content Quality Gate

Produce actual replay files from valid autonomous runs using existing recording APIs; preserve real telemetry, camera compatibility, route/car identity and playback fidelity. Store demonstration/driver replays in isolated namespace; never award stars, unlock cars, overwrite personal bests or add to player records/leaderboards. No new replay format unless explicitly justified and separately approved; use adapters where feasible. Academy integration and AI tandem deferred.

Validate candidate Content Lab sources: reject collisions, uncontrolled spins, off-track failures, broken rendering/geometry, invalid replay, skipped checkpoints or hidden resets. Automated checks for telemetry failures and visible anomalies where feasible; explicitly require human visual review for anything not reliably detectable, including drift style and image quality. Keep raw failed attempts for evidence, never publish them as clean showcase footage. Supply genuine uninterrupted full-run recordings and shorter selections; use real Replay Studio cameras, not fabricated motion. Do not publish social content.

## 7. Delivery and gates

1. Audit and baseline report; exact roster/track IDs; approach/metrics; CONTENT_PLAN.
2. Implement one controller and three profiles; establish development-car baseline; test full matrix; optimize only with measurements.
3. Deliver actual rendered evidence for each selected track and representative cars, including full uninterrupted PRO/CONTENT runs; provide replay files and machine-readable complete roster × track × profile results. Preserve media in configured private Drive according to latest workflow. Include clear visual evidence of near-wall, clipping and transitions, not merely screenshots.
4. Run relevant existing Godot checks, new automated tests, regression tests, check_project and protected-art gate. Record real PASS/FAIL/NOT RUN. Demonstrate no driver side effects when OFF.
5. Provide isolated LAB entry (Linux first for evidence); use existing approved LAB distribution if Android build is required, no new app installations without approval. Owner must be able to select track, any car, SAFE/PRO/CONTENT, start/stop, reset and view saved replay. No signed release publication without explicit authorization.
6. Deliver technical handoff, architecture, performance/quality report, STORY/MANIFEST, WORKFLOW_REF, CONTENT_STATUS, SOURCE_QUALITY and OWNER_QA_PACKET with controls and exact tested SHA. Push only this owner-authorized experiment branch; no merge, no QA70 code changes, no production release. A draft PR may be prepared for review only; target qa-channel, explicitly DO NOT MERGE until separate Owner GO. Report remaining limitations and next action.

Stop feature expansion once the three profiles, full matrix, tests and evidence are delivered. Any new scope goes to post-QA backlog. The current QA70 Owner QA remains independent.
