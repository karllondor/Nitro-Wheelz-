# #161 Phase D · Pre-registration amendment 2 — owner phone QA "DRIVING STYLE FEEDBACK" (V3, 2026-12-17)

Written and committed **before any counted V3 training run**. It extends `PHASE_D_PREREG.md` and
`PHASE_D_PREREG_AMENDMENT_1.md`, and changes nothing that was decided or measured under them: the v2 checkpoints,
the v2 history, the v2 verdicts and the v2 results document all stay as published.

## Owner feedback (verbatim summary)
Sustained corners are reasonable and rear-wall proximity is promising, but the driver lacks aggression,
commitment and excitement in approaches, drift initiation and especially transitions. It feels "too conservative
between corners", "an autonomous road vehicle trying to complete a circuit safely" instead of a drift competitor.

**V3 objectives**
1. Aggressive initiation, and earlier where the geometry allows.
2. Faster, sharper, controlled transitions.
3. Keep RPM and momentum between corners; less unnecessary straightening.
4. An adaptive Scandinavian flick where it fits.
5. Stronger throttle commitment and more aggressive exits.
6. Controlled weight transfer.
7. No unnecessary braking or coasting.

**Personalities**
- **SAFE:** smooth, predictable, conservative.
- **PRO:** competitive, committed, fast transitions, strong initiation, accurate clipping.
- **CONTENT:** spectacular, explosive transitions, high-angle entries, aggressive throttle, dramatic weight
  transfer, close wall proximity.

**Constraints**
- "Do not reward artificial steering oscillations, unnecessary handbrake usage or uncontrolled spins."
- Keep zero collisions and every existing safety and generalisation criterion.
- Real vehicle physics and player inputs only.

**Deliverable.** Before/after footage of identical corner sequences.

## A. What does not change
- **Safety gates S1–S3** (finish with every zone entered; zero wall contacts and zero judge contacts; no spin,
  stuck or reverse travel) and the **profile gates A1, A2, R, Z** of amendment 1, with the same bands.
- Production physics (`drive_model.gd`, car profiles), the production judge, player scoring and every recording.
  The #157 files (`pro_controller.gd`, `pro_planner.gd`, `pro_session.gd`, `pro_profiles.gd`) are untouched; V3 is
  NTI subclasses and NTI files only.
- Real inputs only. The driver presses the InputMap actions through the #157 session; nothing is written to the
  car. The predictive search's model copy is the driver's mental model (read-only identification), as in #157.
- **Generalisation.**
  - No station, track name or per-corner value in θ.
  - Every new number is a general driving parameter.
  - REF-04 Mondello and REF-05 Warsaw: no runs, no tuning (holdouts).
  - Transfer is checked zero-shot on the authorised tracks REF-02 and REF-03, as in v2.
- AI runs stay isolated (recorder off). KAIJU #149 is never merged.

## B. Style measures (`game/scripts/track_intel/driver/nti_style_metrics.gd`, version nti-style-1)
A pure function of the per-tick rows.
- **What a row records:** the car's state; the inputs the race read from the InputMap (steer, throttle, brake,
  handbrake); yaw rate; engine RPM; the model's yaw ceiling.
- **Engine RPM:** the game's own engine model (`engine_synth.gd`: gear table, revs from speed, throttle and tyre
  slip), fed with the real inputs. These are the numbers the HUD tachometer and the stock engine sound use. The
  arcade drive model itself has no RPM.
- **Yaw ceiling:** `drive_model.gd _yaw_rate_limit`, read only.
- **Drift section:** from the first to the last tick of the scoring section with |angle| ≥ 15°.
- **Transitions:** the briefing's geometric changes of direction, with no learned lead. Each is searched within
  ±60 m (capped halfway to a neighbouring transition).
  - The transition runs from the **last tick of the old slide** (≥ 15° the old way) to the **first tick of the new
    slide** (≥ 15° the new way).
  - "Not linked": no old slide or no new slide in the window.

| owner metric | measure |
|---|---|
| transition duration | `trans_dur_s_mean`, max: seconds from the old slide's last ≥ 15° tick to the new slide's first |
| peak / average yaw rate | `trans_yaw_peak_dps_mean`, `trans_yaw_mean_dps_mean`, deg/s in the transition; **yaw utilisation** `trans_yaw_util_peak_mean` = peak \|yaw\| ÷ the car's own ceiling at that tick |
| time below 10° between linked corners | `trans_below10_s_mean` (in each transition), `straight_s` (whole drift section), `straight_episodes` (≥ 0.15 s) |
| entry and exit speed | OZ entry / exit km/h (amendment 1) and transition in / out / min km/h |
| throttle continuity | `on_throttle_share` (throttle ≥ 0.6), `gas_mean`, `coast_share` (< 0.2 and no brake), `brake_share` (> 0.05), `lifts_per_min` (≥ 0.6 → < 0.3) |
| RPM drop during transitions | `trans_rpm_drop_mean` / max: the highest RPM of the last 0.5 s before the transition minus the lowest inside it |
| drift initiation distance | `first_init_m`: metres before the first Outer Zone's entry where its slide began (negative = late). Per OZ `init_m`, `carried`, `gap_straight_s`; `reinitiations` = later OZs reached after a stretch of 0.5 s or more below 10° (the car straightened), or not slid at all |
| drift continuity % | `continuity_drift` (ticks ≥ 15° in the drift section); amendment 1's `continuity` is still reported |
| anti-cheat | `steer_rev_per_min` (reversals −0.3 ↔ +0.3), `hand_pulls` / `hand_s`, `unplanned_flips` (slide flips outside a transition window), spins (S3) |

**Why yaw utilisation and not a fixed yaw rate.** The production model caps rotation at (yaw lateral budget +
slide bonus × slide) ÷ speed. For KAIJU that is about 41 °/s at 80 km/h and 55 °/s at 60 km/h. A fixed
"≥ 60 °/s" target would reward slowing down for transitions, the opposite of the owner's momentum objective. So
the target is the share of the car's own ceiling used.

The peak and mean yaw rates are still measured and reported, as the owner asked.

## C. Personality targets (style gates) — `TARGETS` in `nti_style_metrics.gd`
Each is a pass/fail style gate and a penalty weight per unit of miss.

| measure | SAFE | PRO | CONTENT | weight |
|---|---|---|---|---|
| transition duration (s) | ≤ 1.5 | ≤ 1.0 | ≤ 0.9 | 20 / s |
| below 10° in a transition (s) | ≤ 0.9 | ≤ 0.55 | ≤ 0.5 | 20 / s |
| below 10° in the drift section (s) | ≤ 2.0 | ≤ 1.0 | ≤ 0.8 | 5 / s |
| RPM drop in a transition | ≤ 1500 | ≤ 800 | ≤ 600 | 1 / 100 rpm |
| throttle ≥ 0.6 share | ≥ 0.5 | ≥ 0.65 | ≥ 0.7 | 40 / 1.0 |
| coasting share | ≤ 0.05 | ≤ 0.03 | ≤ 0.03 | 100 / 1.0 |
| braking share | ≤ 0.08 | ≤ 0.05 | ≤ 0.05 | 100 / 1.0 |
| first initiation (m before OZ) | ≥ 0 | ≥ 5 | ≥ 10 | 0.5 / m |
| re-initiations | 0 | 0 | 0 | 10 each |
| drift continuity | ≥ 0.8 | ≥ 0.9 | ≥ 0.92 | 40 / 1.0 |
| yaw utilisation in transitions | — | ≥ 0.85 | ≥ 0.9 | 40 / 1.0 |
| angle-rate RMS (smoothness, deg/s) | ≤ 20 | — | — | 1 / deg/s |
| steering reversals / min | ≤ 10 | ≤ 12 | ≤ 12 | 3 each |

- **Unmeasurable runs.** A metric that cannot be measured counts as a miss of 2 units (2000 rpm for the RPM drop):
  no linked transition, no initiation.
- **Anti-cheat gates for every profile.** Each is penalised and is never a reward:
  - every change of direction linked (20 per unlinked one);
  - no slide flip outside a transition (30 each);
  - at most 1 + transitions + re-initiations DRIFT pulls (10 per extra pull);
  - at most 0.35 s of handbrake per allowed pull (10 per extra second).

  Steering reversals above the cap are penalised. Spins and over-rotation are S3 and A2, unchanged.
- **Physics floors.** The transition targets sit above them: at the yaw ceiling, crossing the ±10° band takes about
  0.5 s at 80 km/h.

## D. Search fitness (steers the search only; verdicts are by gates)
Lexicographic:
- **Collision-free run (S1–S3):** `1000 + fitness_amendment_1 − STYLE_WEIGHT[profile] × style_penalty`, with
  STYLE_WEIGHT SAFE 0.6, PRO 1.0, CONTENT 1.2.
- **Run with a contact, spin or DNF:** amendment 1's invalid fitness (about −50 at best).

So a collision-free run always ranks above any run with a contact. This fixes the v2 ordering problem, where a
valid run could score below an invalid one. Amendment 1's quality terms (angle band, rear-gap band, zone quality,
continuity, angle-rate, speed, score) are kept inside the valid branch.

## E. New θ dimensions (`nti_driver_theta.gd`, VERSION nti-driver-theta-2)
- Every default is the #157 / amendment-1 value, so a v2 checkpoint drives exactly as before. Checked: the v2
  KAIJU PRO checkpoint reproduces its trace hash b7ee6398… through the V3 controller at neutral values.
- theta-1 checkpoint files still load (style neutral).

| θ | range | neutral | what it does (all real inputs) |
|---|---|---|---|
| `st_trans_gas` | 0.35–1.0 | 0.35 | throttle while swinging through a change of direction |
| `st_init_gas` | 0–1 | 0 | throttle held with the DRIFT pull at initiation |
| `st_hold_gas` / `st_gas_floor` | 0.7–1.0 / 0.45–0.9 | 0.78 / 0.56 | base and lowest throttle of a held slide |
| `st_v_init` / `st_v_hold` | 0.6–0.92 / 0.55–0.85 | 0.88 / 0.78 | share of the planned speed above which a drift starts / is held (below: grip, straighten) |
| `st_brake` | 0.2–1.0 | 1.0 | scale of the in-slide speed brake |
| `st_entry_lead_s` | 0–0.6 s | 0 | initiation looks further ahead for the next drift corner (earlier initiation) |
| `st_flick_s` / `st_flick_amp` | 0–0.5 s / 0.2–0.9 | 0 / 0.5 | Scandinavian flick: steer away for this long before the initiation point, then in. Offered to the predictive search as a candidate, so it is used only where the car's own model predicts it works (adaptive) |
| `st_swing` / `st_tap_deg` | 0–1 / 4–30° | 0 / 12 | > 0.5: the predictive search may pick a POWER swing (full throttle) or a DRIFT-TAP swing (handbrake while the car still points the old way: the model's own flick yaw on the press) per change of direction |
| `link_s` / `exit_lead_s` | 0.8–4.0 / 0.1–0.9 s | 1.1 / 0.6 | #157 planner: corners closer than this are linked; the hold ends this long before the bend does |
| `trans_hold_m` | 0–30 m | 0 | plan: the slide is held this far on each side of a crossover, instead of a grip gap where the car straightens and re-initiates |
| `w_speed` | 0.2–1.2 | 0.8 | the #157 controller's weight on the planned speed (lower keeps momentum) |
| `trans_speed` (amendment 1) | **0.75–1.3** (was 0.75–1.05) | — | speed factor through a change of direction |

The controller is `nti_style_controller.gd`, which extends `NitroProController`. Its `policy()` is #157's with these
numbers in place of the constants; every change is marked V3 in the code.

## F. Search
- **Budget.** 200 counted runs per vehicle: PRO 70, CONTENT 70, SAFE 60. Runs left unused by a profile carry
  over. Early stop per profile on full acceptance (below).
- **Start.** Each profile starts from **its own v2 checkpoint** (θ and skill table, neutral style). Its first run is
  that checkpoint re-driven: the "before" inside the training history.
- **Order per profile:**
  1. **Skill stage.** As amendment 1a, only if the v2 checkpoint is not collision-free.
  2. **Probes.** Once, from the first collision-free run: the nine probes (`PROBES` in `ref_train.gd`), one
     family of the V3 objectives each:
     - **early swing** (`trans_lead_m` 8, `trans_len_m` 4, `trans_hold_m` 12, `trans_speed` 1.0, `st_swing` 1);
     - hold the slide through the change of direction (`trans_hold_m` 12, `trans_speed` 1.0);
     - swing throttle 0.7;
     - earlier initiation (`entry_s` +0.25, `st_entry_lead_s` 0.2);
     - linking (`link_s` 2.5, `exit_lead_s` 0.3);
     - throttle commitment (`st_hold_gas` 0.86, `st_gas_floor` 0.66, `st_brake` 0.5, `w_speed` 0.5);
     - **more angle held on the throttle** (`beta_deg` +5, `st_hold_gas` 0.84);
     - flick (`st_flick_s` 0.25);
     - DRIFT-pull throttle 0.6.

     Then one run combining every probe that raised the fitness (if two or more did).
  3. **ES.** (1+1)-ES as amendment 1:
     - a candidate replaces the checkpoint if its fitness is not lower (regressions rejected and logged);
     - the step adapts ×1.25 / ×0.946;
     - after 10 invalid candidates in a row, a skill stage.

     Mutation probability is 0.20 for the amendment-2 dimensions and 0.07 for amendment 1's.
- **Acceptance check.** Every run that is collision-free **and passes every style gate of its profile** is re-driven
  on seeds 2, 3 and 1; the seed-1 trace hash must repeat. This costs 3 counted runs.
  - **ACCEPTED \<PROFILE\>:** the style gates, S1–S3 and the profile gates A1, A2, R, Z held on all three seeds.
    The profile stops.
  - **\<PROFILE\> STYLE, NOT \<PROFILE\>:** the style gates and S1–S3 held on all three seeds, but not every profile
    gate. The search continues.
- **Checkpoint.**
  - The accepted run with the highest worst-seed fitness, if any.
  - Otherwise the best collision-free run by fitness (verdict "CLEAN, NOT \<PROFILE\> STYLE").
  - Otherwise "FAIL".

  The v2 checkpoint stays the checkpoint unless a V3 run beats it under this fitness, so regressions are rejected.
- **History.** One JSONL line per run, with θ, gates, style measures, style gates, fitness, fitness_v2 and the
  decision. Runs are numbered per car from 1.
- **Transfer evaluation (clarification, added after the counted training started and before any transfer run).**
  Section A says transfer is checked "as in v2"; the 200 runs above are all allocated to training, so the
  transfer runs are not inside them.
  - Each car's final V3 checkpoints are driven unchanged on REF-03 Vallelunga and REF-02 Jarama, seeds 1 and 2:
    12 runs per car (3 profiles × 2 tracks × 2 seeds), the same matrix as v2.
  - These are evaluation runs only. Nothing is tuned on these tracks and no checkpoint is chosen by them.
  - They are counted and reported separately: 200 training + 12 transfer = at most 212 V3 runs per car.
  - A profile whose checkpoint is still the v2 checkpoint is not re-driven. Its v2 transfer result stands, and its
    runs are not used.
- **Final measurement (clarification, added after the counted training started and before any such run).**
  Like the baseline (section G), every final V3 checkpoint that differs from its v2 checkpoint is re-driven on
  Ferropolis seeds 1, 2 and 3.
  - These runs are measurement only. They choose nothing and change no verdict; the verdicts stay those of the
    search above.
  - They show the before/after comparison on the same seeds, including whether the result holds off seed 1.
  - At most 9 runs per car, reported separately from the 200 training and the 12 transfer runs.

## G. Measured before this amendment (disclosed)
- **Baseline.** 27 runs: the nine v2 checkpoints × seeds 1, 2, 3, re-driven with the new measures. Eight of nine
  seed-1 runs repeat their checkpoint's trace hash.

  LADA SAFE gives identical metrics (fitness 75.12, score 24.2) and a different hash. The hash samples every 12th
  tick from the start of measurement, so a one-frame start offset changes it.

  These runs are measurement, not training. They do not count against the budget.
- **Development runs.** Single runs and one 12-run dry run of the trainer, used to build and debug the controller
  and the measures. They are listed in the results with their logs and are never checkpoint candidates.

**What the development runs showed (before this was written; it shaped the probes):**
- **Yaw ceiling reached.** In every transition, v2's included, the car reaches about 100 % of its yaw-rate ceiling
  (yaw utilisation ≈ 1.0). Transition time at a given speed is bounded by the production physics.
- **Early swing works.** Starting the swing before the geometric switch, while the car still travels the old way,
  flips the slide faster: KAIJU PRO OZ4→OZ5 took 0.98 s against 1.26 s. Carrying 66 km/h through it instead of 49
  km/h, with an RPM drop of 1415 instead of 2363, was collision-free (development run F1).
- **Lone probes are inert.** The swing choice alone, or the flick alone, changes nothing (the search never picks
  them while the plan has a grip gap there). Throttle, linking or hold changes alone led to contacts.

The probe list was set after these runs, before any counted run.

## H. Before / after footage
- Same car, profile, camera (chase), quality and track.
- The v2 checkpoint (BEFORE) and the V3 checkpoint (AFTER), rendered in the LAB's AI DRIVER mode with Movie Maker.
- Both cut by the **same track positions** (the judge's station): the Ferropolis sequence OZ4 → transition → OZ5 →
  OZ6, about 300–575 m, which includes both linked changes of direction.
- Shown sequentially and side by side, with the style metrics of both runs.
