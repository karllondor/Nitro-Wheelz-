# OPUS Engine System 2.1: technical report (experimental, 2026-12-08)

- **Branch:** `experiment/opus-engine-synth-2-1`.
- **Base:** `agent/developer-quick-panel` 602af330e442b820fe745dc046c012c3f3f06ec8 (the panel of PR #135).
- **Status:** an experiment for the owner's A/B on a phone. It is not for merge. The phone, the APK, a version bump and the owner's PASS were **NOT RUN**.
- **Sound:** 100% procedural. No recordings, samples or loops are used at runtime or anywhere in this branch.
- **Tools:**
  - Claude Opus 5.5 (`claude-opus-5-5`) in Claude Code on local Ubuntu.
  - Godot 4.7.2.stable.official.ed1daf0bf.
  - Python 3.12 with numpy, scipy and matplotlib in a scratch venv, used for the analysis only.
- **References read (not copied):**
  - OPUS 2.0: PR #123 at 9bd0239a84ae660ff0610a4c9e389fc11332976d.
  - The research findings in the brief.
- **ASTRA:** its code (2.0 and 2.1) was not read. The panel takes ASTRA 2.1 through the same adapter contract.

All numbers below are **measured** (renders, traces, probes) on this desktop. Claude cannot hear: the
listening comparison is the owner's.

## 1. What was built

The sound comes from the mechanics. Each layer is a separate file under `game/scripts/audio/variants/opus21/`:

1. **Engine (`nitro_powertrain.gd`).**
   - **Air path.**
     - An electronic throttle with its own time constant.
     - An idle bypass with a PI idle governor (start air, a dashpot while the wheels hold the revs).
     - The manifold filling with a time constant that scales with revs.
     - Turbo spool with a wastegate boost table.
   - **Torque.** Combustion torque comes from the car's WOT torque curve, scaled by manifold pressure. Losses are friction (FMEP) and pumping (PMEP).
   - **Separate quantities.** Pedal, throttle, fill (manifold pressure), torque and load are separate, and each is traced.
   - **Fuel cut and limiter.** Overrun fuel cut (DFCO), plus one of three limiter strategies per car: `FUEL_HARD`, `SPARK_HARD` or `SOFT`. Unburnt fuel is passed to the voice.
   - **Starter.** The starter motor turns the crank against compression. The phases are OFF → CRANK → CATCH → RUN.
   - **Firings.**
     - Crank angle is integrated, so each firing happens at its crank angle in the car's firing order.
     - The firings are queued to the voice.
     - Each firing carries its work per cycle, its load and any unburnt fuel.
2. **Driveline (same file).**
   - The clutch is modelled as stick-slip: it locks when the speeds meet, conserving momentum.
   - **Gearbox.** The gearbox uses each car's real ratios and final drive.
   - **Shifts.** An upshift goes through RELEASE → SELECT → ENGAGE, with a per-car shift time and a torque gap.
     - The flat-shift / lift lead and the rev-matched downshift are per car.
     - Kickdown is modelled.
   - **Engine braking** is modelled.
   - **Shaft.** A compliant drive shaft between two inertias (engine and flywheel, wheels):
     - the stiffness comes from each car's 2nd-gear shuffle frequency, with damping and backlash;
     - taking up the backlash gives a clunk event.
   - **Rear tyres** use a linear longitudinal tyre while gripping and a sliding force otherwise.
     - **Capacity.** The tyre capacity comes from the driving model's rear traction and lateral force use (friction circle).
     - **Regrip.** Grip returns when the slip fits the capacity again or the slip changes sign. A regrip is an event.
3. **Driver (same file).** The automatic driver works the clutch and gears.
   - **Launch.** The clutch bite window moves with the pedal.
   - **Shifts.** Upshifts and downshifts with rev match, kickdown and lift lead.
   - **Wheelspin.** In wheelspin the gear is held; after dwelling at the limiter it shifts up.
   - **Stopping.** In 1st it declutches when rolling to a stop.
4. **Voice (`opus21_engine_synth.gd`).** A copy of OPUS 2.0 with two switches, so A/B/C use the same DSP base:
   - `dynamics`: the powertrain decides the drive state;
   - `acoustic21`: adds the 2.1 sounds:
     - crank response per firing from the work per firing, `rough_k = W/(J·ω²)`;
     - combustion phasing scatter;
     - unburnt-fuel pops at cuts;
     - driveline clunk (140 Hz body and 1.1 kHz metal) and an engage click (2.6 kHz).
5. **Data (`opus21_params.gd`, `profiles.gd`).**
   - Per-car sections: engine, flywheel, cams, turbo, intake, exhaust, gearbox, clutch, differential, driveline, limiter, tyre and starter.
   - Each estimate carries a `_why`.
   - Everything is ready for tuning; there is no tuning UI.
6. **Coupling (`opus21_telemetry.gd`, `opus21_adapter.gd`).** One-way only.
   - A read-only frame of `NitroDriveModel` is taken after its step. Nothing is written back.
   - Handling, scoring, saves, progression and multiplayer are untouched.

Integration into the shared panel is documented in `docs/dev/integration/opus21/OPUS21_INTEGRATION.md`. It is
delivered as a patch plus a test; this branch changes no shared file.

## 2. The research findings, verified

- **KAIJU "3600 vs 5130-6067 rpm": confirmed.**
  - **What 2.0 does.** KAIJU's catalog data gives `shift_floor_rpm` 3600, `gear_end_rpm` 7100 and gear tops 93.5 / 129.4 / 163.5 / 197.8 / 233.3 / 273.0 km/h.
    - The 2.0 speed map restarts every gear at 3600 rpm.
    - The real ratio steps from 7100 rpm are 5130, 5619, 5869, 6020 and 6067 rpm.
    - What the listener hears in 2.0 (A, full-throttle pull, lowest revs after each upshift): 5428, 5314, 5267, 5017 and 4593 rpm.
    - The drop grows with the gear (1107 → 2239 rpm), which is the opposite of real gearing.
  - **What 2.1 does.**
    - The ratio step at the moment of the 1→2 change is 7373 → 5387 rpm.
    - The clutch locks at about 6026-6092 rpm because the unchanged driving model keeps accelerating (about 18 m/s²) through the torque gap. This is a limitation of one-way coupling (§8).
    - In 2.1 the drop is largest at 1→2, then stays at about 1000-1100 rpm: 1595, 1119, 1077, 1023 and 1084 rpm with the compliant shaft; 1296, 995, 882, 849 and 902 rpm with the rigid shaft.
- **"280-600 ms drops": measured, depends on the definition.**
  - **2.0 (A).** In the KAIJU and KITSUNE pulls the fall lasts 192-283 ms. The revs reach their lowest point 0.33-0.89 s after the shift, because the QA synth chases its 3600 rpm target slowly.
  - **2.1.**
    - Clutch open to locked takes the per-car `shift_s` plus the re-engagement. The shift times are KAIJU 0.20 s, KITSUNE 0.18 s and the heavier cars 0.30 s.
    - Measured falls: 158-175 ms with the compliant shaft and 108-125 ms with the rigid shaft for KAIJU and KITSUNE; 208-350 ms for E30, 13B, N20 and RYU.
    - The lowest point comes 0.17-0.21 s after the shift. The one exception is KAIJU 2→3 (0.76 s): the analyser's window minimum there falls on a later, equally low dip. I did not investigate it further.
    - Shorter is not taken as better. The time comes from each car's shift character.
- **"A 3.3 Hz limiter on all six cars": confirmed** (`game/tests/opus21_limiter20_probe.gd`, `evidence/limiter20_probe.txt`).
  - **The probe.** The QA synth and OPUS 2.0's own `set_state()` were both forced over the limit (full throttle, full wheelspin, end of 2nd).
  - **Result.**
    - All six cars give 3.25 Hz (13 cuts in 4 s).
    - The band is limit − 225 to limit − 30 rpm.
    - QA synth and OPUS 2.0 give identical results.
  - **Analytic period.** A 75 ms cut, then an exponential approach at 9/s: 0.075 + ln(225/30)/9 = 0.299 s.
  - **What the rate depends on.** Only on those constants, not on the engine.
  - **When 2.0 reaches it.** Its standstill ceiling is idle + 2200 rpm, so it never reaches the limiter there. In gear it reaches it only with wheelspin at the end of a gear.
  - **2.1 rates.** In 2.1 the rate follows from the cut strategy, the inertias and the torque balance:

    | Car | Strategy | Free rev | Held in 2nd |
    |---|---|---|---|
    | KAIJU | spark-hard | 21.4 Hz | 25.8 Hz |
    | KITSUNE | fuel-hard | 18.8 Hz | 22.0 Hz |
    | 13B | spark-hard | 24.8 Hz | 22.1 Hz |
    | RYU V8 | fuel-hard, light flywheel | 31.2 Hz | 34.8 Hz |
    | E30, N20 | soft | steady hold, 50-70 rpm band | — |

  - **Soft limiter in gear.** It holds 6374-6402 rpm with about half of the firings cut (E30). The analyser's "1.2 Hz" for these runs comes from its window, which includes the run-up to the limit.
  - **Torsion and the in-gear rate.** With the shaft rigid, the in-gear rate drops to 8.9 Hz (KAIJU) and 10.7 Hz (KITSUNE). The rigid shaft adds the wheel inertia to the crank for every cut. The compliant shaft lets the crank bounce on the shaft spring, as on a real car.

Charts: `charts/shift_drops.png`, `charts/limiter.png`, `charts/revs_a86_kaiju.png`,
`charts/revs_a86_kitsune.png`.

## 3. Mandatory experiments

- **Regrip at constant throttle and gear.**
  - **Setup.** 2nd gear held, throttle 0.85, a power slide, then grip returns. Charts: `charts/regrip_a86_kaiju.png`, `charts/regrip_a86_kitsune.png`.
  - **KAIJU.**
    - At the regrip the revs fall 1177 rpm from 7397 rpm.
    - They settle 3.3% above the road revs (the driving tyre's slip).
    - Compliant shaft: a 96 rpm undershoot of the settled revs and about 1.5 decaying shuffle cycles.
    - Rigid shaft: −1046 rpm, 4 rpm undershoot, no crossings.
  - **KITSUNE.** −1210 rpm, 18 rpm undershoot.
  - **Other cars.** RYU V8 shows 2 crossings and a 76 rpm undershoot; E30, 13B and N20 show 0-10 rpm.
- **Clutch-open control.** Same input, with the clutch held open from 2.5 s.
  - The crank trace is identical with and without the slide.
  - The clutch torque is 0 Nm.
  - The rear tyre capacity still differs by up to 23979 N (KAIJU) and 16155 N (KITSUNE).
  - So the crank's response in the regrip test comes from the wheels.
- **Drift angle is not wheel spin.**
  - The drift angle enters only as lateral force use, which reduces the longitudinal capacity.
  - The wheel slip is whatever the torque balance gives.
  - Example, KAIJU: the driving model's traction loss is 0.44, while the powertrain's wheel slip settles at about 0.22-0.24. The limiter sets that slip, not the angle.
- **Torsion on/off.** B and C were rendered with the rigid shaft too (`__rigid` rows in `evidence/lab_metrics_summary.txt`).
  - **Shaft step.** The shaft's step response decays. KAIJU: first overshoot 0.448 rad, 8 peaks, residual 0.014 rad.
  - **Stability.** It stays stable on all six cars with 30 Hz frames and with a 4× stiffer shaft (`opus21_powertrain_test`).

## 4. Start sequence

- **Lab (all six cars).**
  - Starter crank at 143-206 rpm, then catch, a flare of 1118-1573 rpm, and idle settled after 2.02-2.42 s.
  - Held-throttle starts all keep running.
- **Standstill blips** come from the dynamics, not from a ceiling.
  - KAIJU, 0.12 / 0.3 / 0.6 / 1.8 s throttle: 4589 / 6300 / 7426 / 7438 rpm (the last two reach the limiter).
  - 2.0 stops at about 3100 rpm, its speed-map ceiling.
- **Real game, PR #123's race scene** (scratch copy; `evidence/real_scene_start_pr123.txt`). The race's own `NitroEngineStart` keeps the drive torque gated until RUNNING. The 2.1 voice gets the raw pedal.
  - **KAIJU, held throttle:**
    1. crank at about 288 rpm;
    2. catch with the throttle open at 0.60 s;
    3. 4542 rpm at RUNNING (0.95 s);
    4. a clutch-slip launch holding about 3240 rpm;
    5. the clutch locks at 1.5 s, then upshifts at about 7160 rpm.
  - **KAIJU, tap:** catch, 1445 rpm, then idle 899 rpm with no launch.
  - **KITSUNE:** same pattern.
- **Fixed in this pass.**
  - **Problem.** Rolling hard to a stop (the arcade car sheds about 40 km/h a second), KAIJU's revs sagged to 711 rpm (idle 900).
  - **Causes.**
    1. The idle integrator wound the bypass shut during off-throttle downshifts, far above idle.
    2. The driver declutched only once the crank fell below idle.
  - **Fix.** The integrator now learns only in the idle zone and holds while the wheels carry the revs (a dashpot), and the driver declutches in 1st while the road revs are still above 1.15 × idle.
  - **Result.**
    - The dip is now 853 rpm.
    - After full blips the return to idle is shallower: KAIJU 828 instead of 776 rpm, RYU V8 684 instead of 592 rpm.
    - All other renders are bit-identical before and after (273 of 288 files; the 15 that changed are all blip renders).

## 5. A/B/C comparison

- **Variants.**
  - A = OPUS 2.0 on the QA synth revs.
  - B = 2.1 dynamics with the 2.0 acoustics.
  - C = full 2.1.
  - B0, the 2.1 voice with both switches off, is sample-for-sample OPUS 2.0 (3 cars × 3 scenarios, `opus21_voice_test`).
  - B and C share the mechanics exactly: 60 of 60 trace pairs are identical.
- **Matrix.** 288 renders:
  - KAIJU and KITSUNE: 10 scenarios × A, B, C × seeds 1-3;
  - the rigid shaft runs for B and C;
  - the other four cars: A and C, seed 1.
- **Listening set.** Loudness-matched to −20 LUFS (BS.1770-4 with gating). No clips. Peaks −0.2 to −2.3 dBFS before matching.
- **Spectral centroid.** It follows the revs: KAIJU pull A 302 Hz, B 392 Hz, C 386 Hz.
- **C vs B.**
  - C is lower than B at the limiter and in blips (KAIJU free-rev limiter: 139-145 Hz vs 157-161 Hz). C adds unburnt pops and combustion scatter there.
  - Measured on its own, the clunk sat 15-28 dB under the engine. Its levels were doubled (+6 dB).
- **Pedal is not revs.** KAIJU lift scenario, throttle re-applied at 0.35 in 5th at 127 km/h:
  - 2.1 holds 3900 rpm while the boost builds (0.05 → 1.57 bar in 1 s);
  - A jumps to 6700 rpm, because its revs follow the pedal.

The listening files and the full metrics are in the content package (§9). The judgement is the owner's.

## 6. Performance and latency

These numbers are from this desktop, measured while a browser was using about 2.7 cores of 4. They are not
from a phone.

- **Render cost** per second of sound, 4500 rpm, full load (`opus21_voice_test`). The powertrain step itself is not included:
  - A: 105 ms;
  - B: 110 ms;
  - C: 113 ms.
- **Powertrain step.** 202-294 µs per 120 Hz tick (8 substeps at 960 Hz), which is 2.4-3.5% of one core. One measurement taken while four renders ran in parallel gave 841 µs.
- **Real-time race loop with the panel's refill path** (Dummy audio driver, 60 fps, 12 s per configuration, throttle 1.5 s on and off; `evidence/latency_desktop_dummy_driver.txt`):

  | Configuration | Block render p50 / p99 (368-frame block = 16.7 ms of audio) | Render per audio second |
  |---|---|---|
  | STOCK | 1.5-1.8 / 4.6-5.2 ms | 107-142 ms |
  | OPUS 2.0, ACOUSTIC | 3.4 / 6.4 ms | 205 ms |
  | OPUS 2.1, ACOUSTIC | 3.3 / 7.1 ms | 184 ms |
  | OPUS 2.1, DYNAMICS | 3.1-3.2 / 8.0-10.0 ms | 196-202 ms |

  - The render per audio second includes the QA synth, which keeps running.
  - Frame times p50 / p99 were 16.6 / 20-25 ms.
  - **Underruns.** There were 0 underruns in every steady-state window.
  - **Session start.** In the first 12 s after the scene loaded (STOCK) there were 11 underruns. They pushed the adaptive target from 186 ms (legacy 4095 frames) to 355 ms, so the default comparison then queued 264-317 ms of audio.
- **First switch to a generator.** The first time a generator is selected in a session, the main thread blocks:
  - 149 ms for OPUS 2.0;
  - 277 ms for OPUS 2.1 (loading its scripts and building the first voice);
  - later switches take 0-1.2 ms.
  - No underrun occurred, because the target was 355 ms.
- **Safe experimental latency correction** (`docs/dev/integration/opus21/opus21_latency_experiment.patch`, opt-in, default OFF).
  - **How it works.** It replaces the fixed legacy fill with this device's measured floor: p99 frame + the driver's largest pull + 2 blocks + 10 ms, clamped to [4 blocks, legacy]. The floor is applied only after 30 s without an underrun; an underrun still grows the target by ×1.5.
  - **Measured here (Dummy driver).** Target 160-162 ms, mean fill 124-131 ms (−150 to −190 ms against the grown default), minimum fill 49-51 ms, 0 underruns.
  - **Dummy driver caveat.** The floor of about 160 ms implies that the Dummy driver pulls about 100 ms per frame (derived from the measured floor), and that pull dominates it. A phone driver's pull decides the real number.
  - **Panel load.** With a lower target, the first-switch stall above could underrun once. The coordinator can load the adapters when the panel opens.
  - **Status.** NOT RUN on a phone.

## 7. Panel

The patch adds the following to the panel:

- **Generators.** Five generators: STOCK, OPUS 2.0 and ASTRA 2.0 on the first row; OPUS 2.1 and ASTRA 2.1 on the second.
- **Modes.**
  - ACOUSTIC: all voices get the QA synth's revs and load.
  - DYNAMICS: nothing is copied. The 2.0 voices run their own `set_state()` and the 2.1 voices run their own powertrain from the telemetry.
- **Switching.** Generators switch while driving without a restart. Only one generator is alive at a time.
- **Unchanged.** STARTUP, LIVE, TRACE and the hidden 800 ms top-right hold.
- **Trace.** Rows carry 10 telemetry fields appended after the 13 legacy fields; legacy rows still replay.
- **ASTRA 2.1.** The button stays disabled until its adapter is in the build.

Checks in a patched scratch copy of 602af33, all PASS: `opus21_panel_integration_test`, the existing `dev_quick_panel_test` (switch stress: bounded objects), `opus21_powertrain_test` and `opus21_voice_test`.

## 8. Limitations and open items

- **One-way coupling.**
  - The driving model does not feel the clutch, the torque gap, engine braking or the limiter. The road speed keeps its arcade accelerations; the powertrain only reads it.
  - So the revs at clutch lock after an upshift sit above the pure ratio step.
  - At an in-game top speed above a gear's limiter speed, the 2.1 engine stays on the limiter. That is physically consistent, but it will be heard.
- **Regrip.** It is as gradual as the driving model's traction recovery (about 0.2 s ramp). The powertrain does not sharpen it.
- **No phone data.** No measurement was made on a phone, so the CPU cost on ARM, the real driver latency, the APK and the owner's listening are all NOT RUN.
- **Estimated car data.** Where no data sheet was available, the per-car powertrain data (inertias, shift times, limiter strategies) are estimates, each with a `_why` in `profiles.gd`.

## 9. Evidence, files and reproduction

- **Tests.**
  - `game/tests/opus21_powertrain_test.gd` and `opus21_voice_test.gd`: PASS (`evidence/test_notes_desktop.txt`).
  - `opus21_panel_integration_test.gd`: PASS on the patched copy.
- **Lab.**
  - Render: `godot --headless --audio-driver Dummy --path game --script res://tests/opus21_lab.gd -- out=<dir> cars=... variants=A,B,C seeds=1,2,3 [torsion=0]`.
  - Analyse: `python3 -I tools/opus21_lab_analyze.py <dir> <out> --plots` (needs numpy, scipy and matplotlib).
- **2.0 limiter probe:** `game/tests/opus21_limiter20_probe.gd`.
- **Content package.** The listening WAVs (288 originals plus 80 loudness-matched A/B/C files), all charts and traces are staged for the Drive uploader. See the handoff `docs/dev/handoffs/issue-109-20261208-claude-opus-engine-2-1.md` (CONTENT_STATUS `WAITING_FOR_UPLOADER`).
