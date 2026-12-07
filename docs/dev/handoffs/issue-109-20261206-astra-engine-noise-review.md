# Issue #109 — excessive engine hiss: review proposal, 6 December 2026

**Status: HOLD. This is a listening proposal, not merge-ready or owner-approved sound.**

## Scope and ownership

- Model: GPT-6 Astra Pro. Godot: `4.7.2.stable.official.ed1daf0bf`, Linux headless / Dummy audio.
- Base: source audio PR #123, `feat/a86-engine-synth-v2-audio` at `c4328cee49244647fbca5c189ea6c7a8929fc435` (parts 4 and 5).
- Work branch: `agent/nitro-audio-noise-review-20261206`. Commit: review branch head; no version bump.
- Owner requested removal of masking noise in the new samples, specifically `kaiju_1_idle__v3_NEW.ogg`. This is not acceptance of the sound. The separately rejected Atari-like starter remains unresolved.
- Existing Claude audio branch is preserved. The isolated proposal does not alter PR #124/#125, QA or main. Open PRs/issues reviewed before editing; source #123 remained c4328ce immediately before publication.
- Runtime path touched: `game/scripts/audio/engine_synth.gd`, `render()` exhaust jet gain. No profile/handling/startup-state/assets/version/approved fingerprint changes. Review tools and evidence documentation only elsewhere.

## Diagnosis and change

The generator adds filtered random flow noise through `(jh2-jl)*g_jet`. The v4 longer pulse and smoothed flow envelope feed a continuous bed, boosted by profile-specific `low_jet`. Real reference recordings are not embedded or replayed in the synth; any influence on chosen parameters is distinct from copying their recorded noise.

Deterministic KAIJU ablations separated jet noise from random mechanical ticks. Jet off reduces the 400–2500 Hz output band by 4.50 dB and 2500–8000 Hz by 3.92 dB at idle; muting random ticks alone reduces those bands by only 0.05/0.25 dB. Therefore the mechanical ticks remain.

One gain multiplication inside the existing low-voice branch, `g_jet *= 1.0-lw`, removes jet at idle and fades it back along the existing smooth blend toward 3600 RPM. The RNG and jet filters still advance, preserving deterministic state. Combustion, body, bass, cam ticks, random mechanical ticks, turbo, tyre/impact effects and the current 13B 8 cm bank lag are retained. The low-jet build scaling still applies through the transition.

The starter resonances/design are unchanged, but the reduced low-RPM jet can change cranking samples slightly; do not describe the complete startup waveform as identical. This proposal does not resolve startup quality.

## Measured scope

Reproduce the six-profile comparison with `python tools/audio_noise_review.py --out /absolute/new/output-directory` (NumPy, SciPy, pinned Godot). The review tool's KAIJU idle smoke reproduced both original float32 files byte for byte, including all measured deltas; repeated fresh-instance renders were exact. This manual evidence tool does not replace the approval gates.

Six seconds per trace, 22050 Hz stereo, 512-frame blocks, `set_state()` with speed/slip zero then pinned RPM; identical profiles, seeds and control inputs. The first second is discarded. Band analysis uses a sixth-order Butterworth bandpass per channel and discards another 0.2 s of filter settling; RMS is over both channels. These are fixed-RPM DSP comparisons, not phone recordings or subjective listening.

Idle delta in dB, candidate minus current source. Band-energy changes are not a direct measurement of isolated noise or perceived quality.

| Profile | Overall RMS | 40–150 Hz | 400–2500 Hz | 2500–8000 Hz |
| --- | ---: | ---: | ---: | ---: |
| a86_kaiju | -0.177 | +0.013 | -4.504 | -3.920 |
| a86_kitsune | -0.438 | -0.065 | -11.202 | -5.909 |
| ryu32_v8 | -0.393 | +0.019 | -5.796 | -5.160 |
| e30_blessed | -0.214 | +0.014 | -6.839 | -3.731 |
| lada_13b | -0.432 | -0.014 | -10.124 | -10.455 |
| lada_n20 | -0.530 | -0.048 | -11.681 | -7.242 |

All six actual profiles at 4500 RPM/load 1 render identical float32 samples from identical initial states. The actual 13B also remains sample-identical at 6000 and 7500 RPM/load 1. This does not imply bit identity immediately after an altered low-RPM passage: DC/room histories can briefly differ.

KAIJU 1800/2500 RPM was also checked at load 0 and 0.5, and the straight exhaust at idle/2500/4500. Jet suppression at intermediate RPM is partial, not a promise of zero noise throughout the range. The transition measurements are preserved in `issue-109-20261206-astra-engine-noise-metrics.json`.

## Validation — do not replace these failures with a green summary

The unmodified c4328ce baseline passed engine_audio, engine_build, engine_start and audio_synth_golden with code 0 before comparison.

| Candidate check | Result |
| --- | --- |
| Godot import | PASS, code 0 |
| `python3 tools/check_project.py` | PASS: structure, version agreement, asset hashes |
| `smoke_test` | PASS, code 0 |
| `engine_build_test` | PASS, code 0: stock/sport/straight, cams/intake, no clipping |
| `engine_start_test` | PASS, code 0: state/controls for all cars and headroom |
| `audio_regression_test` | PASS, code 0; existing ObjectDB shutdown warning |
| `engine_audio_test` | **FAIL, code 1**: RYU cross-plane ratio 0.42 < 0.45 |
| `audio_synth_golden_test` | **FAIL, code 1**: three changed low-RPM sample digests |
| `car_profiles_test` | **FAIL, code 1**: intentional low-audio fingerprint change |
| Six fixed high golden cases + four dynamic high cases | Unchanged digests, compared with baseline `-- print` |
| Listening, physical Android/phone, Web, two-device LAN | NOT RUN |
| Full suite / integration with PR #125 / release builds | NOT RUN for this proposal |

The RYU test's between-firing/firing power ratio changes 0.52 → 0.42; the even-bank negative control changes 0.12 → 0.06. Relative bank-pattern contrast rises, but the existing absolute requirement still fails. This can reflect removal of noise power from the metric; it does not prove a subjective loss or justify ignoring the gate. No threshold, golden expectation or approval rule was relaxed. The remainder of engine_audio after its early failure is not claimed passed.

Changed dynamic low digests: i4 idle `85551604 → 1617724464`; i4 cruise `1422498511 → 1729827137`; v8 idle `1682210954 → 1147427537`. Historical expectations remain intact pending review. Physics constants are untouched; the car_profiles early audio failure is not a complete physics-suite PASS claim.

## Listening deliverables

- `01_KAIJU_IDLE_PROBA_CZYSTA.wav`: five seconds of the candidate only.
- `02_KAIJU_IDLE_PRZED_PO.wav`: 0–5 s current source, 5–6 s silence, 6–11 s candidate.
- `NITRO_MNIEJ_SZUMU_PROBA_2026-12-06.zip`: 13 PCM WAVs: KAIJU candidate plus six profiles at idle and 2500 RPM before/after, README, manifest and measurements.

**PRZED is the noisy new v4/v5 source, not the old v3 segment of the owner's earlier file.** Both halves use the same gain (1.0), same trace, no EQ/denoising/independent normalization. Identical 20 ms edge fades prevent cut clicks. WAV PCM16 stereo avoids OGG encoding overshoots. Decoded package peak 0.810608, zero clipped samples; ZIP CRC passes. Files are new reconstructed renders; prior listening archives are untouched.

Saved user delivery: [KAIJU candidate](https://chatgpt.com/library?file_id=libfile_29578455c6b08191b85796b60c8428e0&account_id=personal), [KAIJU before/after](https://chatgpt.com/library?file_id=libfile_c62efe2cc38881918c6e8f3ce798110f&account_id=personal), [complete listening package](https://chatgpt.com/library?file_id=libfile_223449dcbd5c819196773b4b3879fa62&account_id=personal). Access follows the owner's saved-file permissions; these are not public media assets.

## Next action / merge boundary

1. Review the concrete KAIJU proposal for whether the remaining engine note is now judgeable; startup still requires separate design work.
2. Resolve the RYU tonal/proxy discrepancy using an appropriate noise-separated analysis and listening. Do not add masking hiss back solely to satisfy a number.
3. Only after the new sound is accepted, version the intentional audio snapshot changes with explicit provenance; retain the high expectations.
4. Integrate the accepted audio with PR #125's startup/control/lifecycle fixes and rerun its exact combined gates before any merge/release.

Approved assets remain unchanged. No APK, version bump, merge, auto-merge or release is part of this proposal.
