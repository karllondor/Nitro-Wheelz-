# Pulse source experiment

The two source-only trials used the frozen starter, exhaust, turbulence settings and turbo oscillator. The archive `source_tuning_01__raw.zip` contains the first 16 stereo PCM16 WAVs and their original renderer manifest. The final source-only trial is the `source` variant of the comparison renderer.

Every firing queues its bank, strength and crank angle. The pressure event at the exhaust starts 118 shaft degrees after the firing marker, or 182 eccentric-shaft degrees for the rotary. Both timings are design assumptions. The two-rotor profile retains two firings per shaft revolution. The head of the queue is triggered from shaft angle, including the change in speed during a catch. Three cubic segments describe valve/port opening, initial pressure unloading and residual displacement. Knot slopes meet continuously. Weak burns stretch the rise and shift the peak later. A seeded stream supplies independent variation in rise, unloading, displacement and shoulder height. Pulses add into one future-sample ring per bank.

For the first trial the nominal piston rise was 10° closed, 4.4° loaded and the unloading span was 43° closed, 34° loaded. The rotary rise was 13°. This raised KITSUNE idle peaks to 0.636 on the default render seed. The 13B also exceeded the existing in-game idle gate of 0.5. The retained shape gives the low-speed jet longer to develop: 34°/19° piston rise (closed/loaded), 44° rotary rise and 77°/60° initial unloading. From 1,400 through 4,000 rpm these spans transition smoothly to 4.4° piston rise, 13° rotary rise and 34° unloading. Each event has its own rise duration and secondary displacement. All values approximate effective gas flow. The actual cam and port dimensions are unknown.

Each event uses the frozen attack/decay cascade's exact isolated energy. We divide by the integrated squared cubic shape before exciting the pipes. Pre-header RMS below sums the separately measured powers of the two banks, including real overlaps within each bank. At five operating points for both priority cars, over three seeds, the final source differed from the frozen input by −0.163 to +0.281 dB. The complete exhaust and mix respond differently to the changed spectrum.

| Profile, seed 2106 | Trace | First full-mix RMS Δ dB | Retained source-only full-mix RMS Δ dB |
|---|---|---:|---:|
| KITSUNE | idle | +3.31 | -0.50 |
| KITSUNE | rpm1200 | +4.05 | +0.94 |
| KITSUNE | rpm1800 | +1.16 | +0.65 |
| KITSUNE | rpm2500 | -0.36 | -0.41 |
| KITSUNE | sweep_high | +0.21 | +0.05 |
| KITSUNE | lift_shift | +0.16 | -0.04 |
| KITSUNE | start_tap | +3.12 | -0.56 |
| KITSUNE | start_held | +0.03 | -0.01 |
| KAIJU | idle | +1.36 | -2.57 |
| KAIJU | rpm1200 | +2.03 | -0.10 |
| KAIJU | rpm1800 | +0.75 | +0.20 |
| KAIJU | rpm2500 | -0.08 | -0.31 |
| KAIJU | sweep_high | +0.06 | -0.10 |
| KAIJU | lift_shift | -0.12 | -0.27 |
| KAIJU | start_tap | +1.21 | -2.78 |
| KAIJU | start_held | -0.29 | -0.34 |

Both columns use the full raw trace with no playback gain. RMS can change even when the integrated source energy matches, especially near muffler and body modes. A separate constant-speed fixture measured the discrete event clock at 803 openings. Beginning the shape at the first sample after a crossing would give up to 0.999 sample of delay. The cubic is evaluated at its fractional age on that sample. The remaining clock residual was below 5 × 10⁻¹⁰ sample in this fixture.

To reproduce the final measurements run from the repo root with `OUT_JSON=/tmp/source_energy.json godot --headless --path game --script res://tests/astra_source_probe.gd`. [First-trial measurements](source_energy_first_trial.json) · [Retained-source measurements](source_energy.json)

To reproduce the discarded shape, use an isolated checkout at code commit `84819d1535e003b44db5b5df02d8ab47de26a0ab`, apply [the small patch](first_trial_shape.patch) with `git apply`, then run the comparison renderer with `VARIANT=source SEEDS=2106` and a fresh `OUT_DIR`. A replay reproduced the SHA-256 of all 16 original WAVs. The first-archive SHA-256 is `bc7f7569960278e2c88fcb098a8f084e5844a8a0208de212b1244e3b9a36e489`.
