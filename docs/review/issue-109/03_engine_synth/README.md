# Issue #109 · Stage 3 · Live Engine Synth 2.0 + engine startup — status

Status: **IN PROGRESS.**
- Part 1 is **done**: the limiter harness fix and the low-rpm voicing (owner: "idle and low revs sound like
  flapping, not an engine").
- Part 2 is in progress: the start-up sequence OFF → CRANKING → CATCH → RUNNING.
- The v0.1.67 QA APK keeps the old sound.

## Part 1a · Limiter test: control path vs DSP

The old `09_limiter` trace pinned the RPM, so the limiter never fired (0 hits in every "before" file). It is now:
- **`09_dsp_high_rpm_pinned`**: a fixed-RPM DSP test of the sound near the cut-off. It has no control logic.
- **`11_limiter_control_path`**: the real `set_state()` path. Pull away, then wheelspin at the end of 1st gear.
  The limiter **fires 8 times** for every car, and the harness exits 1 if it fires 0 times.
- **`12_lift_off_control_path`**: lift-off after real upshifts.

## Part 1b · Low-rpm voicing (`engine_synth.gd`)

**Measured cause:**
- At idle **93–96 % of the energy was below 150 Hz**: the muffler boom plus the ~30 Hz firing of an I4 at
  idle.
- Every blow-down pulse lasted 1–2 ms, followed by ~30 ms of near silence.
- A phone speaker (nothing below ~300 Hz) therefore played isolated clicks: through a phone-speaker model the
  idle was at −38 to −41 dBFS with a "continuity" of 0.06–0.17.
- Above ~3500 rpm the firing itself is in the speaker's range and the pulses merge. That is the part the
  owner already liked.

**Change.** Every value is weighted by `lw`: 1 at idle, falling to 0 at `low_voice_end_rpm` (3600). From 3600
rpm up the sound is the v0.1.66 synth bit for bit.
- **Pulse length:** the blow-down pulse lasts a fraction of the firing interval (0.20), with a rounded onset
  (0.7 ms). This weight is lw², so it applies mostly at idle.
- **Exhaust body:** a broad 140–900 Hz band of the collector signal carries every firing harmonic. It is not
  a new fixed narrow resonance, so the timbre follows the revs. A cross-plane V8 voices it at 320–1600 Hz
  (profile `low_voice`), where the later bank keeps the burble.
- **Muffler chambers:** three short all-pass diffusers (3.0 / 4.9 / 7.4 ms) smear every pulse in time
  without colouring the spectrum.
- **Tail-pipe flow:** the jet noise follows a smoothed pulse envelope, so the flow never stops between
  pulses. Exhaust reflections ring longer (cooler, slower gas).
- **Levels and scatter:** the muffler boom is lower at idle and the pipe body higher; the random
  pulse-strength scatter is smaller.
- Per-car overrides: `engine.low_voice` in `game/cars/*.json`.

**Result** (idle, phone-speaker model, before → after;
[all numbers](analysis/low_rpm_phone_metrics.json)):
- KITSUNE: −39.3 → −30.6 dBFS, continuity 0.09 → 0.31.
- KAIJU: −37.4 → −30.9 dBFS, continuity 0.16 → 0.25.
- LADA N20: −41.4 → −33.0 dBFS, continuity 0.06 → 0.24.
- RYU-32 V8: −38.1 → −32.3 dBFS, continuity 0.16 → 0.24.
- LADA 13B: −37.9 → −29.3 dBFS, continuity 0.09 → 0.28.
- E30 I6: −38.4 → −29.9 dBFS, continuity 0.17 → 0.44.

On full-band speakers the low revs are 2–5 dB louder; idle stays well below 2500 rpm.

Across all 72 "after" files:
- no sample clips (peak ≤ 0.973);
- there are far fewer sharp sample-to-sample spikes than before, e.g. KITSUNE's gradual sweep goes from
  717 to 14;
- no new discontinuity appears at the 3600 rpm hand-over.

**Locked by tests:**
- `audio_synth_golden_test`:
  - New PINNED_HIGH cases (I4 3600 / 5200 / 7000 rpm, V8 3800 / 6500, turbo 5500), recorded from the
    v0.1.66 synth, must match bit for bit. They do.
  - Every old full-load case keeps its v0.1.62 digest.
  - Only the three low-rpm digests (i4 idle, i4 cruise, v8 idle) changed. That change is intentional, and the
    owner's listening approval is pending.
- `engine_audio_test` (cycle-to-cycle variation, V8 cross-plane burble, overrun misfires, valvetrain tick)
  passes unchanged.

**CPU:** desktop GDScript on a loaded machine.
- At idle: +25–40 % (KITSUNE 63 → 90 ms per audio second, KAIJU 60 → 77).
- At high revs: about the same.
- Earlier calm measurements of this synth were ~21 ms/s (2–4 % of a core).
- **Phone CPU / underruns: NOT RUN.**

### WAVs (22 050 Hz, 16-bit stereo, procedural; same harness and traces)
- [wav/before/](wav/before/) and [wav/before_control_path/](wav/before_control_path/): the v0.1.66 synth.
- [wav/after/](wav/after/) and [wav/after_control_path/](wav/after_control_path/): Synth 2.0 part 1.
- Cars:
  - `a86_kitsune` (3S-GE turbo I4) and `a86_kaiju` (1UZ-FE turbo V8);
  - regression engines `white` (N20 I4 turbo) and `blue` (4.0 V8 ITB);
  - `red` (13B rotary) and `e30` (M52 I6): key traces only (01, 02, 03, 05, 08, 11).
- Render command:
  `OUT_DIR=<abs dir> [SYNTH=<synth.gd>] [CARS=...] [TRACES=...] godot --headless --audio-driver Dummy --path game --script res://tests/engine_wav_demo.gd`.
- To re-render "before": `git show 0212182:game/scripts/audio/engine_synth.gd` into a scratch file, remove its
  `class_name` line, then pass `SYNTH=<that file>`.

**Not done yet:** the start-up sequence and its demo; spectrogram plots (band / continuity numbers only);
listening on a phone.
**Not claimed:** no real engine recording was compared, and subjective acceptance is the owner's.

## Plan (from `docs/dev/tasks/A86_WORKSHOP_MASTER.md` §3)

1. An offline render harness: the game's own `engine_synth.gd`, driven headless with scripted rpm /
   load / throttle / gear traces, writing 16-bit WAVs. It is procedural, with no third-party audio.
2. **Before** WAVs from the current synth with the same traces: idle; 1200 / 1800 / 2500 rpm under
   load; full sweeps; throttle off; gear changes; limiter; boost; blow-off. Recorded for KITSUNE
   (I4 turbo) and KAIJU (V8 turbo), plus I4 / V8 regression cars.
3. Synth 2.0 improves the existing files in place: firing-order pulse train, engine orders,
   intake / exhaust paths, turbo spool / blow-off, afterfire for KAIJU.
4. Startup state machine OFF → CRANKING → CATCH → RUNNING on the first gas press (0.7–1.2 s). It
   gates both the sound and the drive torque.
5. **After** WAVs with the same traces, plus a startup demo. FFT / engine-order analysis plots
   before vs after.
6. Headless tests (state machine timing, torque gating, no NaN / clipping, CPU budget). These go
   in a separate commit.

WAVs and plots will be published in this folder (`03_engine_synth/wav/before`, `wav/after`,
`analysis/`) and linked from `../REVIEW_GALLERY.md`.
