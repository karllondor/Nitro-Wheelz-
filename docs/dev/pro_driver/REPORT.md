# NITRO PRO DRIVER 1.0 — performance and quality report (issue #157)

Branch `experiment/nitro-pro-driver-v1`. Driver code under test: controller `pd-controller-1.1`,
profiles `pd-profiles-1.1`, metrics `pd-metrics-1.0` (thresholds unchanged since 1.0, see
`METRICS.md`). Matrix: 7 cars × 4 courses × 3 profiles × seeds 1, 2, 3 = 252 trials with the
anticipatory strategy (`mpc`) plus 84 PRO trials with the feedback baseline. Every number below
comes from `results/matrix_results.json` (all 336 trials, failures included) or from the
benchmark files named in the text; per-group tables are in `RESULTS.md`.

Short verdict: **SAFE works; PRO is partly there; CONTENT fails.** Do not read this as a
Drift Masters-level driver: the Owner judges style from the films, and the machine gate already
rejects most PRO runs.

## 1. Results at a glance (`mpc`, 84 trials per profile)

| Profile | completed | clean | accepted | groups PASS / PARTIAL / FAIL (28 groups) |
|---|---|---|---|---|
| SAFE DRIVER | 84 | 81 | 81 | 25 / 3 / 0 |
| PRO DRIFTER (default) | 80 | 39 | 5 | 0 / 5 / 23 |
| CONTENT DRIVER | 75 | 0 | 0 | 0 / 0 / 28 |

PRO per course (completed / clean / accepted of 21): Sweepers 21 / 19 / 4 · Fuji Speedway Short
21 / 0 / 0 · Cargo Crossover V6 17 / 7 / 1 · Touge `route_7` 21 / 13 / 0.

Accepted PRO runs (5): `sweepers_{red,white,blue,flame}_PRO_mpc_s3`, `cargo_white_PRO_mpc_s1`.

34 of the 39 clean PRO runs are rejected **only** by the PRO style floor (median angle >= 22°,
drift fraction >= 0.70, transitions >= 0.75). Typical misses: Sweepers e30 / a86 median angle
20.6–21.6°; Cargo red 21.0–21.7°; Touge median angle 18–21.5° with drift fraction 0.59–0.69.
The floors were set before the first matrix and **were not lowered** after these results.

## 2. Root causes of the failing groups

Contacts are classified by the planner zone the car was in and its speed relative to the plan
(`rootcause` over the per-trial `contact_events` and telemetry; zone 0 grip, 1 drift,
2 transition, 3 release, 4 jump). In this section "contacts" are recorded contact **events**.
A trial records only its first 20 contact events and first 20 recovery events
(`pro_metrics.gd:62–65`). That cap is reached in 14 Fuji CONTENT trials, 2 Cargo CONTENT trials
and 1 Cargo PRO trial (`a86_kaiju` seed 1), so those counts are lower bounds. The `contacts`
column of `RESULTS.md` and `matrix_results.json` is different: it counts telemetry samples in
contact, so one long stall is one event but thousands of samples.

| Group | What fails | Evidence |
|---|---|---|
| Fuji PRO (21/21 rejected) | Wall contacts inside drift zones; the drift collapses before the wall | 185 contacts, 125 of them in drift zones, median speed 47 km/h, 34 km/h **below** the plan; 32 of 185 had no or wrong-side angle 0.5 s before contact (failed initiation or transition); 21 recoveries (spin / reverse travel). The planned speed/angle pair is not held through Fuji's long, fast bends. Clip: `fuji-e30-pro-wall-contact-REJECTED`. |
| Cargo PRO (7 clean, 1 accepted) | Style floor, off-paint driving and light impacts; `a86_kaiju` stalls | Without `a86_kaiju` (18 trials): no sampled contacts, but 10 trials leave the 7 m paint lanes (11–49 m), 9 have 1–5 game-reported impacts (`contact` rejection) and `a86_kitsune` seed 1 misses a gate. Over all 21 trials the median angle is below 22° in 15 and the drift fraction below 0.70 in 12. `a86_kaiju` (very high power) has no valid Cargo run in PRO or CONTENT. Seed 1 stalls against one container (s ≈ 546 m) until the timeout: it holds all 20 recorded contact events of the group (grip zone, 0 km/h), 76 recoveries (of the 20 recorded, 19 are "stalled" and 1 a spin), 5 239 sampled contacts and 595 m off the paint. Seeds 2 and 3 reach the finish but miss 1–3 gates, with 8–16 game-reported impacts and 69–268 m off the paint. The exact cause was not isolated. |
| Cargo SAFE PARTIAL (blue, flame, kitsune) | One seed each is not clean | 3 trials rejected for contact (the 2 recorded contact events are in jump zones at 69 km/h, on plan speed) and 2 trials off the paint. |
| Touge PRO (13 clean, 0 accepted) | Style floor, not safety | 19 trials median angle < 22°, 18 drift fraction < 0.70: on 12 m roads with R 20 m linked bends the angle the cars actually hold at the planned speed (median 14–21.5°) stays below the PRO floor. |
| Sweepers PRO (19 clean, 4 accepted) | Style floor | e30 / a86 cars hold 20.6–21.6° median; blue/flame hold 23° but drift fraction 0.66–0.67 on two seeds. |
| CONTENT, every course | Deep-angle plan costs too much speed | Sweepers: 102 contacts, 93 in drift zones at 37 km/h (31 below plan). Fuji: 408 contacts, 310 in drift zones, 98 without the planned angle, 125 recoveries. Touge: 70 contacts spread over grip, drift and release zones. Cargo: stalls (30) and spins (46). CONTENT keeps its 1.0 parameters. Three CONTENT variants were measured against the baseline (`TUNING.md`): some gave a few clean runs (at most 4 of 21 on Touge), none an accepted one, all with 33–102 contacts. The shared hold-law change of 1.1 made CONTENT slightly worse on Sweepers (2 → 0 clean, 95 → 102 contacts); it was kept because it is shared with PRO and CONTENT had no accepted run either way. |

## 3. Feedback baseline vs anticipatory policy search (PRO, same 84 trials)

| | feedback | `mpc` |
|---|---|---|
| completed / clean / accepted | 65 / 0 / 0 | 80 / 39 / 5 |
| contacts (sum of trials) | 22 930 | 5 441 (5 239 of them in one trial: Cargo a86_kaiju seed 1, stalled against a container) |
| recoveries (sum) | 1 087 | 107 |
| controller p95 per tick (median of trials) | 74 µs | 5 886 µs |

The feedback policy alone drives every circuit but touches walls in every run (Sweepers 27–58
contacts per car, Fuji 127–200). The anticipatory search (short forward rollouts of the
predictor, a private copy of the race model whose fingerprint equals the race's in every trial)
removes almost all of them. `mpc` is therefore the evaluated strategy, at a real CPU cost (§4).

## 4. Performance — driver OFF vs ON (`pd_bench.gd`)

Same scene, same settings, one process, headless, 4800 physics ticks at 120 Hz, nothing else
running on the machine (Intel Xeon 2.30 GHz cloud container, 4 cores; Godot 4.7.2-stable).
Frame ms = wall time of the whole engine frame per tick (race simulation + driver); rendering is
not part of the headless number. In `off` nobody drives, so the car stays parked at the start:
the OFF→ON frame difference includes simulating a moving car; the controller column is the
driver's own cost. Files: `results/bench_sweepers_red.json`, `results/bench_touge_red.json`.

| Course | Mode | frame ms p50 / p95 / p99 / max | ticks over 8.33 ms | controller µs mean / p95 | replan µs mean / max | static memory MB | objects |
|---|---|---|---|---|---|---|---|
| Sweepers | off | 0.451 / 0.795 / 1.100 / 5.238 | 0 | — | — | 123.8 | 2340 |
| Sweepers | feedback | 1.084 / 1.539 / 3.327 / 6.889 | 0 | 44 / 71 | — | 139.6 | 2505 |
| Sweepers | mpc | 1.095 / 7.221 / 9.080 / 15.660 | 76 (1.58 %) | 986 / 6033 | 5678 / 9400 | 139.7 | 2505 |
| Touge | off | 0.548 / 0.632 / 0.902 / 3.156 | 0 | — | — | 134.3 | 3102 |
| Touge | feedback | 1.516 / 2.281 / 4.182 / 9.489 | 2 (0.04 %) | 52 / 81 | — | 149.3 | 3259 |
| Touge | mpc | 1.513 / 7.460 / 9.757 / 19.205 | 100 (2.08 %) | 955 / 5711 | 5448 / 16 858 | 150.5 | 3267 |

One-off plan build per run: 0.32 s (Sweepers), 0.82–0.89 s (Touge). Memory: about +16 MB static
for route, plan and predictor. In the matrix (4 trials in parallel on the same 4 cores) the
controller p95 was 5.9 ms median and up to 10.4 ms per trial; those numbers include CPU contention.

**Real-time limitation.** `mpc` replans every 6 ticks (50 ms; `replan_every` in `pro_controller.gd`) and the replan (~5.5 ms) runs on
the main thread inside one tick, so 1.6–2.1 % of ticks exceed the 8.33 ms budget on this desktop
CPU. A phone CPU is slower; the strategy as implemented is **not** expected to hold 120 Hz on
Android. The fix is mechanical (spread the candidate rollouts over the 6 ticks between replans,
or run them on `WorkerThreadPool`), but it was not implemented: the task stops feature expansion
at the delivered matrix. The feedback strategy stays well inside the budget (p95 < 0.1 ms).

**Android: NOT RUN.** No physical device was available to this session; nothing here proves
phone performance or stability.

## 5. Determinism and reproducibility

* The full 252-trial `mpc` matrix was run twice: at `31b8fb1` and again at `9a49817` (only the
  trial runner changed: ghost archiving). All 252 trials are identical in ticks, run time,
  odometer, contacts, reported impacts, drift fraction, angle distribution, banked score, clean,
  accepted, recoveries, reversals, off-track, clearance, laps and Cargo time.
* Replay files from two runs of the same trial: the motion block (car frames), impacts and skid
  marks are **byte-identical**. Two fields differ: the header's `created` wall-clock time and the
  visuals block's atmosphere phase (the sky/cloud animation clock follows process time, not
  physics ticks). Car motion in a replay is therefore reproducible from code SHA + seed.
* Every trial records the course file SHA-256, car profile hash and physics fingerprint
  (`COURSES.md`); all were identical across workers, seeds and both runs.

## 6. Ghost Factory and Content Quality Gate

* 252 / 252 `mpc` trials produced a replay through the production `ReplayStore.save` in the
  isolated LAB profile; the trial runner then archives it next to the trial (`ghost_file`,
  `ghost_sha256`) and erases it from the LAB library so the 8-slot library never refuses a save.
  Before `9a49817` the archive copy failed silently (empty files, and the library filled up after
  8 trials per worker); that matrix's results are unaffected but its replays are not delivered.
* Five full runs were filmed start to finish through the real Replay Studio (`pd_render.gd`,
  AUTO director, 1280×720, 30 fps): Sweepers white PRO s3 (accepted), Touge red PRO s2 (clean,
  rejected: median angle 21.3°), Cargo white PRO s1 (accepted), Cargo e30 CONTENT s2 (rejected:
  off-track and style) and Fuji e30 PRO s3 (rejected: contact, recovery, reversal; kept as failure
  evidence). Short selections cover transitions, near-wall/clipping and the Fuji wall contact.
* **Gate finding — Cargo camera occlusion.** An automatic flat-frame scan plus frame inspection
  found the AUTO director's cameras (Front Drone, Side Profile, Trackside, High Rear 3/4) placed
  behind or inside containers on Cargo (scan step 0.25 s, video clock of the film, which begins
  with the ~19.7 s drive from the Park spawn to the CARGO START box): the frame is filled by one
  container colour at 37.0–37.8 s and 94.8–97.8 s (Cargo white PRO) and at 39.0–39.5, 44–45.5, 91–91.5, 96–97 and 98.5–99.3 s
  (Cargo e30 CONTENT). This is the existing Replay Studio camera behaviour in the dense container
  yard, not car motion. Those ranges are REJECTED for content use; the clip
  `cargo-white-auto-camera-occlusion-REJECTED` documents it. The accepted Cargo run was filmed
  again from the same replay with the Replay Studio CHASE mode: the scan and frame check found one
  occlusion of about 1 s at the tunnel entry (58.75–59.75 s, camera inside the tunnel roof after
  the director's cut back to CHASE); the rest of the 115.9 s film follows the car above the
  containers. That film is the Cargo full-run source; 58.75–59.75 s is REJECTED. Circuit films
  showed no occlusion (their flagged frames were asphalt-dominated overhead shots).
* Machine checks cannot judge drift style, image quality or camera taste: every source stays
  `SOURCE_QUALITY = REVIEW_REQUIRED` until the Owner watches it in full.

## 7. What was tuned and how (integrity)

Two measured iterations after the first matrix (`TUNING.md`): PRO's plan angle margin
(`beta_extra` 6° → 2°, so the planned angle is one the car can hold at the planned speed) and a
gentler angle-shedding law. Nine PRO variants (e1–e9) were compared with the baseline on
7 cars × 3 seeds each before choosing.
No threshold, metric definition, course, car, physics, input or scoring code was changed.

## 8. Limitations and next actions

1. PRO: Fuji fails everywhere (wall contacts in fast drift zones); Touge and most Sweepers runs
   are clean but below the angle/drift floor. Next: a speed-aware angle target per corner (hold
   less angle at Fuji speeds instead of losing the drift), then re-run the same matrix.
2. CONTENT: no clean run. Its style target (26° median angle, drift fraction >= 0.75, 0.6 m
   clearance) is one the controller cannot hold without contact on these courses; it needs its own
   plan (for example lower speed targets and a wider line), measured the same way.
3. Cargo: `a86_kaiju` has no valid PRO/CONTENT run (stalls against containers or misses gates).
4. Real-time: `mpc` must spread its rollouts before any Android test (§4).
5. Replay Studio AUTO cameras are occluded on Cargo — an existing-camera issue for the
   post-QA backlog, not fixed here.
6. Full-quality masters (AVI, 111–767 MB) exceed the Drive connector's upload limit and wait for
   an uploader; Drive holds clips, proxies, replays and telemetry (see the handoff).
