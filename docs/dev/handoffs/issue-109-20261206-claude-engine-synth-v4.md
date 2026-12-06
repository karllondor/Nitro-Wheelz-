# Issue #109 · Engine Synth 2.0 part 4: starter v3, low voice v4 (Claude Code handoff)

Owner feedback on 2026-12-06, after listening to `listen_v3/` (summarised from Polish; a reference recording of a
real V8 start was attached):
- it still sounds synthetic, most of all the start-up;
- idle and low revs are a little better, but the bass and the mechanics of a real engine are missing;
- "listen to how a starter really sounds".

Earlier handoffs: `issue-109-20261205-claude.md`, `issue-109-20261205-claude-review-checkpoint.md`,
`issue-109-20261205-claude-v0167-apk.md` and `issue-109-20261206-claude-engine-synth-v3.md`. Full evidence:
`docs/review/issue-109/03_engine_synth/README.md` (Part 4).

```text
ISSUE / CLAIM / OWNER: #109, claude-opus-5.5, branch feat/a86-engine-synth-v2-audio, draft PR #123 -> qa-channel.
MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5), Claude Code 2.1.337; Godot 4.7.2.stable.official.ed1daf0bf.
  Offline analysis (scratch, not in the repo): Python 3.12.3, numpy 2.5.5, scipy 1.18.1, soundfile 0.14.0.
BASE BRANCH + SHA: qa-channel 1c4dfbd (QA v0.1.67, code 67).
WORK BRANCH + HEAD SHA: feat/a86-engine-synth-v2-audio. Part 4 is one commit on top of 583dfbc (part 3):
  synth, car JSONs, tests, listening files, analysis, README part 4 and this handoff.
OTHER OPEN PRs REVIEWED:
  #124 (v0.1.68 merge preparation) waits for this PR. Read-only `git merge-tree` of part 4 into
  origin/agent/nitro-v0168-merge-prep (0913843): clean, no conflicts.
  #125 (v0.1.68 audio join, agent/nitro-v0168-audio-preflight-20261206, head 8a71505) joined part 3 (583dfbc).
  In every path part 4 touches it equals 583dfbc, except engine_start_test.gd (#125 added held-CATCH audio and
  brake checks). Read-only `git merge-tree` of part 4 into 8a71505: clean, no conflicts.
  That trial merge, extracted to a scratch folder (fresh profiles; #125 itself untouched), all PASS:
    engine_start_test (with #125's checks), audio_synth_golden_test, car_profiles_test, engine_audio_test,
    audio_regression_test, engine_build_test, audio_lifecycle_test, replay/recording_test.
  After part 4 lands, #125 must re-join this branch and rerun its tests (engine_start_test included).
  No open PR touches engine_synth.gd, drive_audio.gd or the engine blocks of the car JSONs.
PATHS TOUCHED:
  game/scripts/audio/engine_synth.gd: starter v3, low voice v4 (render, _fire, _compute_coefs, apply_profile,
    reset_state, set_engine_phase, _sync_ticks).
  game/cars/{ryu32_v8,a86_kaiju,e30_blessed}.json: engine.low_voice only.
  game/tests: audio_synth_golden_test (3 low-rpm digests), car_profiles_test (Lada fingerprint).
  docs/review/issue-109: 03_engine_synth/README.md (Part 4), analysis/v4_vs_real.json, listen_v4/*.ogg,
    REVIEW_GALLERY.md; this handoff.
PATHS NOT TOUCHED:
  drive_audio.gd, engine_start.gd, race.gd, net code, garage UI, boot.gd.
  Release files: VERSION, export presets, tools/channels.env, CHANGELOG.md, root HANDOFF.md, WORK_STATE.json.
WHY THIS FIX / USER EVIDENCE:
  The owner's feedback above, and the owner's reference recording (a real carburetted V8 start, Plymouth
  Barracuda, Pixabay), analysed locally as a measuring stick only: not committed, not shipped.
  Measured on v3:
  - the starter was a broadband whir with no whine (the real starter is an inharmonic whine around 2.4 kHz that
    swings +-8 % with every compression stroke);
  - every band of the idle clicked with every firing (firing-locked share of the band envelopes 0.3-0.8; real
    0.00-0.22);
  - the V8 idles had 48-61 % of their energy below 150 Hz (real 91-96 %);
  - no distinct mechanical ticks (high-band kurtosis 3.7-8.0; real 8-73).
IMPLEMENTATION + EXACT FILE/FUNCTION (engine_synth.gd):
  render():
    - starter v3: six noise-driven resonances at the measured whine ratios, pitch on the asymmetric compression
      cycle, level dip at the slowest point; gone ~40 ms after the catch. The cranking is 4.0-7.4 dB louder
      than v3 (all of it the whine; the old layers play 6-15 dB quieter under it), and the running engine is
      7.8-12.2 dB over it (v3 13.3-16.8 dB; the owner's reference 11.6 dB);
    - longer blow-down pulse (0.3 of the firing interval, 2 ms rise), slower flow smoothing (6);
    - muffler boom (72 Hz Helmholtz, driven by the radiated flow, added after the saturation) and pipe body
      (f_pipe), both fading with revs and load, barely ringing while cranking;
    - cam-synchronous valvetrain tick table (fixed per layout) plus a second metallic head mode;
    - crank speed answering each combustion at its physical size (0.1-0.3 % per firing at idle), idle hunting
      +-0.2 % near idle with a closed throttle;
    - low-voice output trim (LV_OUT 0.84 at idle, none at 3,600 rpm) for idle headroom.
    Above 3,600 rpm: v0.1.66 bit for bit (PINNED_HIGH).
  _fire(): records each combustion's strength deviation (_fire_dev).
  _compute_coefs(): boom, body and mech2 resonators; the tick table; _sync_ticks().
  apply_profile(): engine.low_voice keys bass, bass_hz, bass_q, body, ticks, rough, hunt, kick;
    engine.start.whine_hz.
  New randomness uses its own generator (_rng_lv), so the high-rpm voice keeps its random sequence.
TESTS: PASS / FAIL / NOT RUN
  Full tools/run_godot_checks.sh (Godot 4.7.2, fresh profiles), on this code with the V8 valve ticks at 1.6:
  - 108 PASS lines: every Godot test, the creative tools and the LAN race rounds;
  - it stopped at the Park LAN stunt step (test_net_rounds.py --park): the host waited at `stunt_end` for the
    guest, which never got there (the harness prints only the host's log). This is the intermittent step
    described in the part 3 handoff;
  - test_net_rounds.py --park alone, four more runs, each with fresh profiles: FAIL, PASS, PASS, PASS (3 of 5
    with the suite run). Part 4 does not touch the net code, the game loop or drive_audio.gd;
  - --damage alone: PASS (both host roles, collisions on and off).
  After the last per-car value (V8 valve ticks 1.6 -> 1.3, car JSON only), each with a fresh profile, all PASS:
    audio_synth_golden_test, engine_start_test, engine_audio_test, audio_regression_test, engine_build_test,
    car_profiles_test, garage_audio_test, audio_lifecycle_test, main_menu_test, a86_drive_test.
  engine_audio_test's cross-plane check: burble 0.52 against 0.12 with even banks (floor 0.45), the same over six
  seeds of the new random generator.
  Changed on purpose: audio_synth_golden_test (i4 idle, i4 cruise and v8 idle digests; every PINNED_HIGH case
  unchanged), car_profiles_test (Lada fingerprint). No check was loosened.
ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop headless only.
  NOT RUN: Android, Web, phone CPU / underruns, listening on a phone speaker, LAN round on two devices.
  NOT RUN: owner listening; Claude cannot hear. A YAMNet classifier run was refused by the environment's safety
  check and was not worked around.
APP VERSION / ARTIFACT LINK:
  None: no APK and no version bump. Both need the owner's authorisation, and 0.1.68 / code 68 is reserved by #124.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - Below 3,600 rpm and at start-up the sound changed on purpose: the owner must listen (ART_LOCK).
  - Above 3,600 rpm nothing changed (bit-identical, tested). Turbo, tyres, impacts and music are untouched.
  - Phone speaker: the V8 idles are 4.1 dB (RYU-32) and 6.1 dB (KAIJU) quieter than v3 through the phone model
    (their energy moved into the bass). A per-car `body` / `jet` value can bring them back if the owner prefers.
  - Synth CPU on desktop: against v3 idle x1.08-1.28, 2,500 rpm x1.14-1.19, high revs x1.00-1.06, cranking
    x1.36-1.42; against v0.1.66 idle x1.55-1.79. Phone headroom is unmeasured.
  - Three car JSONs changed (engine.low_voice), so the replay car_sha256 of RYU-32, KAIJU and E30 changes again
    after the #124 join. Older replays on those cars are refused by the existing check, by design.
WHAT REMAINS / WHY:
  - Owner listening to listen_v4/: subjective acceptance is the owner's.
  - Known differences from the real clips: the idle engine cycle repeats more (0.67-0.87 against 0.06-0.66), and
    the 150-400 Hz band still follows each firing (0.33-0.71 against 0.04-0.22).
  - Phone CPU: read Developer -> Audio benchmark on the Xiaomi.
  - The owner also asked whether the high revs can be improved. High revs are still v0.1.66 bit for bit, as
    approved; any change there needs its own measurement, A/B listening files and the owner's approval.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  1. Wait for the owner's verdict on listen_v4/.
  2. If the V8s are too quiet on the phone, raise their `body` (with the cross-plane check in engine_audio_test)
     or `jet` in the car JSON, not the synth defaults.
  3. If accepted, join #123 into #124 as that PR describes: rerun engine_start, replay and full CI.
  4. Bump the version only with the owner's authorisation. Do not add recordings to the game
     (A86_WORKSHOP_MASTER section 3).
```
