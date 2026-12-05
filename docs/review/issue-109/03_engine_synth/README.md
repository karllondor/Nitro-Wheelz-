# Issue #109 · Stage 3 · Live Engine Synth 2.0 + engine startup — status

Status at this review checkpoint: **NOT STARTED.**

There are no WAV files, no before/after comparison and no startup demonstration yet. Nothing in
`game/scripts/audio/engine_synth.gd` or `game/scripts/audio/drive_audio.gd` has been changed on this
branch. Nothing is presented here as if it existed.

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
