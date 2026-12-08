# OPUS Engine System 2.1 — integration into the Developer Quick Panel

For the one coordinator who integrates the shared panel (PR #135, branch `agent/developer-quick-panel`).
This branch (`experiment/opus-engine-synth-2-1`) adds only its own files. It does not change any shared file.
The changes to the shared files are in `opus21_panel.patch`, next to this file. The patch applies cleanly to
`agent/developer-quick-panel` at 602af33.

## What OPUS 2.1 brings

All of these are new files.

- `game/scripts/audio/variants/opus21/`
  - `nitro_powertrain.gd`: the mechanics, which are independent of the sound. They cover:
    - the engine: air path, turbo, combustion torque, friction and pumping, idle governor, limiter strategies,
      overrun fuel cut and starter;
    - the clutch, gearbox and auto driver;
    - the compliant driveline: shaft stiffness, damping and backlash;
    - the rear tyres: a linear longitudinal tyre and sliding;
    - the firing queue to the synth.
  - `opus21_engine_synth.gd`: the voice. It is an OPUS 2.0 copy with switches:
    - `dynamics` selects whether the powertrain decides the drive state or the panel copies it;
    - `acoustic21` selects the 2.1 combustion phasing, the unburnt-fuel pops and the driveline clunk and engage
      sounds.
  - `opus21_params.gd` and `profiles.gd`: per-car data. The sections are engine, flywheel, cams, turbo, intake,
    exhaust, gearbox, clutch, differential, driveline, limiter, tyre and starter. They are ready for tuning; there
    is no tuning UI.
  - `opus21_telemetry.gd`: the read-only frame taken from `NitroDriveModel`. It holds forward speed, speed, pedal,
    brake, handbrake, rear traction, rear lateral-force use, sliding, offroad and a valid flag.
  - `opus21_adapter.gd`: the only entry point the comparison calls. It provides `create`, `drive`, `trace_row` and
    `telemetry_from_row`.
- `game/tests/`
  - `opus21_powertrain_test.gd`, `opus21_voice_test.gd`: the checks, PASS.
  - `opus21_scenarios.gd`, `opus21_lab.gd`: the A/B/C lab.
- `tools/opus21_lab_analyze.py`, `tools/opus21_lab_plots.py`: the metrics and charts.

The existing generators are untouched. STOCK is `engine_synth.gd`, OPUS 2.0 is `variants/opus/` and ASTRA 2.0 is
`variants/astra/`. The 2.1 voice with `dynamics = false` and `acoustic21 = false` is OPUS 2.0 sample for sample
(checked by `opus21_voice_test.gd`).

## The adapter contract (any 2.1 generator)

```gdscript
static func create(profile: Dictionary, car_key: String)   # -> the voice, the car's patch applied
static func drive(voice, dynamics: bool, telemetry: PackedFloat32Array,
        speed: float, gas: float, slip: float, dt: float) -> bool
        # one control tick; true = the voice computed its own drive state (DYNAMICS): do NOT copy STOCK's
static func trace_row(telemetry) -> PackedFloat64Array      # telemetry fields appended to a trace row
static func telemetry_from_row(row, at: int) -> PackedFloat32Array   # empty for legacy rows
```

The voice also keeps the `engine_voice.gd` interface and `set_engine_phase(phase, progress)`.

If a voice joins a moving car, the powertrain syncs to the road speed. This happens when the voice is selected
or switched to DYNAMICS while driving. The powertrain then picks the gear a driver would hold, locks the clutch
and settles the manifold, turbo and shaft wind-up. There is no restart, no first-gear overspeed and no reset of
the race.

## Steps

1. **Bring in the files.** Merge or cherry-pick this branch's commit. It adds only new paths, including the
   `.uid` files of the new scripts.
2. **Apply `opus21_panel.patch`.** Run `git apply docs/dev/integration/opus21/opus21_panel.patch`. It touches four
   files:
   - `game/scripts/audio/engine_comparison.gd`:
     - `VOICES` grows to STOCK, OPUS, ASTRA, OPUS21, ASTRA21, and `LABELS` give "OPUS 2.0" … "ASTRA 2.1".
     - `ADAPTERS` maps id to adapter path. `available(id)` disables a generator whose adapter is not in the build.
     - `enum Mode {ACOUSTIC, DYNAMICS}`, `set_mode()`, and `telemetry(frame)` called by race.gd.
     - `_drive_voice()`. ACOUSTIC copies the QA synth's drive state, as in 2.0. DYNAMICS never copies it.
     - The trace rows get the 10 telemetry fields appended (`Field.TEL_*`). Legacy 13-field rows still replay.
     - PLAY TRACE in DYNAMICS drives the 2.1 powertrain from the recorded telemetry.
     - STARTUP passes through the adapter in both modes.
   - `game/scripts/ui/dev_quick_panel.gd`:
     - Two rows of generator buttons: 2.0 on the first row, 2.1 on the second. Button names stay the ids, so
       existing tests still find "OPUS".
     - An ACOUSTIC / DYNAMICS row.
     - The status line names the mode.
     - Nothing on the HUD changes. The hidden 800 ms top-right hold stays.
   - `game/scripts/race/race.gd`: one line before `sfx.drive_tick`, which is
     `sfx.comparison.telemetry(DRIVE_TELEMETRY.capture(model, gas, braking, handbrake, offroad))`. It only reads
     the model.
   - `game/tests/dev_quick_panel_test.gd`: the audition loop skips generators that are not in the build.
3. **ASTRA 2.1.** Point `ADAPTERS["ASTRA21"]` at the adapter that ASTRA 2.1 (PR #147) provides, per its own
   integration notes. The OPUS side did not read or copy ASTRA's code. Any adapter with the four functions above
   works unchanged. Until then the ASTRA 2.1 button is disabled and `select("ASTRA21")` is ignored.
4. **Tests.**
   - Copy `opus21_panel_integration_test.gd` to `game/tests/`.
   - Add it to `tools/run_godot_checks.sh` with a fresh `XDG_DATA_HOME`, like `dev_quick_panel_test`.
   - Add `opus21_powertrain_test` and `opus21_voice_test` to the spec list.

   Results in a patched scratch copy of 602af33, measured on 2026-12-08:
   - `opus21_panel_integration_test`: PASS.
   - `dev_quick_panel_test`: PASS. Switch stress: 0 live-object delta.
   - `opus21_powertrain_test`: PASS.
   - `opus21_voice_test`: PASS.
5. **Engine start (PR #123).** If the race gates the throttle until the engine runs
   (`gas *= engine_start.torque_gate()`), capture the telemetry with the RAW pedal taken before the gate. The 2.1
   powertrain models the start and its throttle itself. The drive model still gets no torque before RUNNING.
   This was verified in #123's real race scene (scratch copy, see the report): held throttle → crank → catch
   with open throttle → flare → launch.
6. **Black Box.** `audition_changed(voice, source)` is unchanged. The variant strings are now "OPUS21" and
   "ASTRA21".

## Comparison modes, precisely

- **ACOUSTIC.** Every voice gets the QA synth's revs, target revs, load, gear, throttle history, cut timer,
  boost, afterfire, squeal and scrape every tick, as in 2.0. The 2.1 voices run their own DSP only. In
  ACOUSTIC mode the 2.1 powertrain does not run, so there is no per-firing event queue.
- **DYNAMICS.** Nothing is copied.
  - OPUS 2.0 and ASTRA 2.0 run their own `set_state()` models.
  - The 2.1 voices get the telemetry and compute their own revs, load, phase, clutch, gear and firing events.
    STOCK values never overwrite them.

## Optional latency experiment (not in the main patch)

`opus21_latency_experiment.patch` is separate and opt-in, default OFF. It adds the static
`DriveAudio.measured_fill_experiment`. When it is on, the generator fill target follows this device's measured
main-loop jitter: p99 frame time + the driver's largest pull + two blocks + 10 ms, clamped to [4 blocks, legacy
4095 frames].
- It does not use a fixed smaller buffer.
- It lowers the target only after 30 s without an underrun, the same calm rule as production.
- An underrun still grows the target ×1.5.

Measurements are in `docs/review/engine-2-1/opus/REPORT.md` §6. On the desktop with the Dummy driver, the mean
queued audio fell from 264-317 ms to 124-131 ms with 0 underruns. Only a phone test can decide it; the phone was
NOT RUN.

The first selection of a generator in a session loads its scripts on the main thread. Measured on the desktop,
this took 149 ms for OPUS 2.0 and 277 ms for OPUS 2.1; later switches took about 1 ms. At the default fill this
caused no underrun. With the experiment's lower target it could underrun once. The coordinator can avoid this by
calling `_adapter(id)` for each available id when the panel opens. That moves the load to the panel's opening.
It is not in the patch, because it changes when the panel's cost is paid.
