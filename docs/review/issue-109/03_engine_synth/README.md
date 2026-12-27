# Issue #109 · Stage 3 · Live Engine Synth 2.0 + engine startup — status

Status: **IN PROGRESS: baseline recorded.** The "before" WAVs below come from the current, unchanged
synth (`engine_synth.gd` as of `b382d2b`). Synth 2.0, the startup state machine and the "after" WAVs
are not done yet.

### Before (current synth): [wav/before/](wav/before/) · [metrics.json](wav/before/metrics.json)
Rendered by `game/tests/engine_wav_demo.gd`, which uses the game's own `set_state()` → `render()`
path, deterministic, 22 050 Hz, 16-bit stereo:
`OUT_DIR=<abs dir> godot --headless --audio-driver Dummy --path game --script res://tests/engine_wav_demo.gd`.
Cars: `a86_kitsune` (3S-GE turbo I4), `a86_kaiju` (1UZ-FE turbo V8), `white` (N20 I4 turbo,
regression) and `blue` (4.0 V8 ITB, regression). Ten traces each: `01_idle`,
`02/03/04_steady_1200/1800/2500_load`, `05_sweep_gradual`, `06_sweep_fast`, `07_throttle_off`,
`08_gear_changes` (driven through the drive model, 0→190 km/h), `09_limiter`, `10_boost_blowoff`.
No sample clips. Peak ≤ 0.972; RMS −23.7 to −9.8 dBFS (per file in metrics.json).

To re-render "before" later from history: `git show b382d2b:game/scripts/audio/engine_synth.gd`
into a scratch file, remove its `class_name` line, then pass `SYNTH=<that file>`.

Not done yet: no change to `engine_synth.gd` / `drive_audio.gd`, no "after" WAVs, no startup demo,
no FFT analysis. Nothing is presented here as if it existed.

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
