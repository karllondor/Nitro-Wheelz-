# Issue #109 · Engine Synth 2.0 parts 7 + 8: starter v6, idle v8, revs, F40-style profile (Claude Code handoff)

Owner feedback on 2026-12-06, after listening to part 6 (summarised from Polish):
- the idle is better but needs work; the start is still not acceptable; revs and load need refinement and
  consistency; no acceptance;
- "8-bit / plastic" is what is heard, not a bitrate / codec / sample-rate diagnosis;
- diagnose the causes and change the method where it limits the result. Do not mask with bass, volume, distortion,
  reverb or more hiss: every layer must have a function. Keep the noise reduction and the useful mechanical
  sounds;
- find references (Japanese where possible), the whole cycle from crank to lift-off, high revs in scope now;
- make an F40-style reusable profile (no vehicle);
- deliver KAIJU_START_AB, KAIJU_IDLE_AB, KAIJU_REVS_LOAD_AB and F40_FULL_CYCLE.

Earlier handoffs: `issue-109-20261206-claude-engine-synth-v6-noise-starter.md` and the ones it lists. Evidence:
`docs/review/issue-109/03_engine_synth/README.md` (Parts 7 + 8) and `analysis/v8_starter_idle_f40.json`.

```text
ISSUE / CLAIM / OWNER: #109, claude-opus-5.5, branch feat/a86-engine-synth-v2-audio, draft PR #123 -> qa-channel.
MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5), Claude Code 2.1.337; Godot 4.7.2.stable.official.ed1daf0bf.
  Offline analysis (scratch, not in the repo): Python 3.12.3, numpy 2.5.5, scipy 1.18.1, soundfile 0.14.0,
  matplotlib (spectrogram images, not committed).
BASE BRANCH + SHA:
  PR base qa-channel, now 7bf780e (PR #124, v0.1.68, merged 18:24). This branch still sits on the part-6 base;
  a read-only `git merge-tree` of this branch into 7bf780e is clean.
WORK BRANCH + HEAD SHA: feat/a86-engine-synth-v2-audio. Part 7a = 00f14a3 (code only); part 8 = the next commit
  (code, docs, listening files).
OTHER OPEN PRs REVIEWED:
  #125 (8a71505, base agent/nitro-v0168-merge-prep): read-only merge-tree with this branch is clean. After this
    lands, #125 must re-join this branch and rerun its tests (its golden digests / fingerprint follow ours).
  #127 (HOLD, another agent's noise review): read, not modified. Still do not merge it on top of this.
PATHS TOUCHED:
  game/scripts/audio/engine_synth.gd:
    - part 7a (00f14a3): sample-by-sample speed / level glide; turbo whistle with flow FM/AM, air flutter and
      whoosh; valve-tick clusters; starter v5 mesh wavetable;
    - part 8: starter v6 (START_BREATH, START_WHINE, start_breath / start_breath_hz / start_breath_hp /
      start_whine, breath state in _cr), idle v8 pulse defaults (low_pulse, low_attack_s, low_ring, lv_bass,
      lv_body, LV_NOTE), drifting muffler / tail-pipe modes (muffle_wobble, _fdm, fractional chamber reads,
      fractional tail read updated at half rate), reset_state() clears _fdm.
  game/cars/a86_kaiju.json: low_voice ring 1.2 -> 1.5, body 0.25 -> 1.5 (+ _why).
  game/cars/ryu32_v8.json: low_voice body 0.25 -> 1.5 (ring stays 1.2), start.breath 0.75 (+ _why).
  game/tests/audio_synth_golden_test.gd: 3 low-rpm digests (reason in the comment).
  game/tests/car_profiles_test.gd: AUDIO_GOLDEN fingerprint (reason in the comment).
  game/tests/engine_wav_demo.gd (developer tool, not in run_godot_checks.sh): traces 15_revs_load, 16_full_cycle.
  docs/review/issue-109: 03_engine_synth/README.md (Parts 7 + 8), analysis/v8_starter_idle_f40.json,
    profiles/f40_style_flat_plane_v8_twin_turbo.json, listen_v8/ (4 OGG), REVIEW_GALLERY.md; this handoff.
PATHS NOT TOUCHED:
  drive_audio.gd, engine_start.gd, race.gd, net code; every test threshold; the other car JSONs.
  Release files: VERSION, export presets, tools/channels.env, CHANGELOG.md, root HANDOFF.md, WORK_STATE.json.
WHY THIS FIX / USER EVIDENCE (measured; Claude cannot hear):
  - Start: three modern starts (GS F V8, S13, 330i; Wikimedia Commons, analysis only) are mostly cranking BREATH
    (centroid 0.36-0.85 kHz, 250 Hz-1 kHz up to 44 %); ours was a starter whine (77-89 % at 1-4.5 kHz,
    centroid 1.9-2.2 kHz) copied from the owner's one older carburetted V8. The catch jumped +22-26 dB under
    250 Hz (real +2.4-15).
  - Idle: 69-78 % under 100 Hz (real 1-38 %; the 1UZ-FE 53 % at 100-200 Hz); one-sided pulse train on the fours.
  - Fixed muffler-chamber modes rang 14-17 dB over the floor (real idles 7-12.5 dB); muting the chambers removes
    them; the part-6 noise removal had exposed them.
  - Revs: per-block speed / level steps = zipper sidebands (v7 fix); a pure steady turbo sine.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  engine_synth.gd render(): breath = noise -> 2-pole LP (breath_hz) -> 1-pole HP (by cylinder count) shaped per
    compression stroke, added to the exhaust input x while starting; whine x START_WHINE (mesh x0.7 within it);
    chamber reads interpolated at q = 1 + fdm (random walk +-muffle_wobble, new target every 256 half-rate
    samples, 25 ms glide); tail read interpolated with fdm*lw (fixed from the hand-over up). Header drift was tried,
    measured no change, removed.
  F40 profile: tuned with ENGINE_OVERRIDE renders against the F40 reference (steady 6,000 / 4,500 rpm windows and
    idle). Spec verified except firing order and boost (marked in the JSON).
TESTS: PASS / FAIL / NOT RUN
  Each with a fresh profile, on the final code:
    audio_synth_golden_test PASS (after the digest update), car_profiles_test PASS (after the fingerprint update),
    engine_audio_test PASS (V8 burble 0.58, threshold 0.45; even banks 0.11), engine_start_test PASS,
    engine_build_test PASS (RYU-32 race cams CV 0.139 -> 0.213, needs x1.3), audio_regression_test PASS,
    garage_audio_test PASS, audio_lifecycle_test PASS.
  On the way (fixed in the synth / profile, not in the tests): engine_start_test failed for 13B and N20 (running
    vs cranking 5.9 / 4.9 dB, needs > 6) -> breath level follows the cylinder count; engine_build_test failed for
    RYU-32 (race cams 0.193 vs stock 0.187) -> RYU-32 ring kept at 1.2.
  Full tools/run_godot_checks.sh (Godot 4.7.2, fresh profiles) on the final synth: PASS, exit 0, 123 PASS lines
    (as in part 6), 0 FAIL: every Godot test, the creative tools, the LAN race rounds, Park LAN in all four roles
    and --damage. engine_audio in that run: V8 burble 0.58 (even 0.11). The 34 WARNING lines are ObjectDB leak
    notices at exit and one UI focus notice, not failures for the runner.
  GitHub CI on d8884a1 (the PR merge ref with qa-channel 7bf780e): foundation, desktop and android PASS; godot
    FAIL in replay/recording_test ("Independent live pose / wheel / RPM / lamp at 0.05"). Reproduced on a scratch
    copy of the merge tree: at t = 0.05 s the recording interpolates 1,761 rpm, the live synth reads 1,823
    (tolerance 2); pose and wheel are within tolerance. Cause: qa-channel's test (from #124) witnesses at
    tick % 120 == 119. After this branch's 0.95 s engine start-up (parts 1-3) that is 0.05 s into the run clock,
    mid rpm rise, between two 30 Hz samples. The part-3 synth (the one #125 joined) fails the same way, so parts
    4-8 did not cause it. #125 (e7ee41f) already witnesses at whole run-clock seconds; with that test this branch
    passes. Not changed here: the test lives on qa-channel and its adaptation belongs to #125's join.
    Plain merge with qa-channel (scratch copy, the replay test swapped for #125's): 90 PASS, then
    audio_lifecycle_test failed in its budget section (c) ("fill 848, over 4"). Repeated alone: on that merge 3 of 4
    PASS (the fourth failed another section-(c) check), on this branch 3 of 3 PASS. Same drive_audio.gd and test as
    on this branch: a race with the mixer thread during the measurement; #125 (8a71505) holds AudioServer.lock()
    for those reads.
    This branch joined into #125 (read-only merge-tree of d8884a1 with 8a71505: clean; scratch copy,
    pre-imported): full tools/run_godot_checks.sh PASS, exit 0, 133 PASS lines, 0 FAIL, on v0.1.68 with #125's two
    adapted tests.
  CPU (desktop, per 368-frame block, two runs each, v6 -> v8): idle / low revs x1.0-1.44, cranking x1.2-1.5,
    above 3,600 rpm x0.92-1.10; 1.9-3.5 ms of the 16.7 ms block. v6 alone varies +-15 % between runs.
ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop headless only. NOT RUN: phone CPU and speaker (adb: no device), Web, a LAN round on two devices, owner
  listening.
APP VERSION / ARTIFACT LINK:
  None: no APK, no version bump (needs the owner's authorisation; 0.1.68 / code 68 is taken by #124).
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - Below 3,600 rpm and at start-up the sound changes on purpose; the owner must listen (ART_LOCK).
  - Above 3,600 rpm only part 7 (glide, turbo) changes; every PINNED_HIGH digest equals v7.
  - Idle K-level v6 -> v8 -1.1...+1.5 dB, 1,200-2,500 rpm -1.8...+1.1 dB; idle peaks 0.27-0.33 (< 0.5).
  - CPU +15-40 % at low revs / cranking on desktop; the phone budget is unmeasured.
  - car_sha256 of KAIJU and RYU-32 changes: their old replays / ghosts are refused (as for any profile change).
  - Strongest idle peak: KAIJU 13.7 dB and 13B 13.2 dB, still above the real 7-12.5 dB (each car's header mode).
  - 13B crank tonal share 0.36 (real 0.09-0.34; no rotary start in the reference set).
  - Start-up timing, the state machine and the tap / held behaviour are unchanged (engine_start_test).
WHAT REMAINS / WHY:
  - Owner listening to listen_v8/ (4 files). Subjective acceptance is the owner's.
  - Clean licensed starts of the real 1UZ-FE, 3S-GE, 13B and an F40 cold start would let the starter be tuned per
    engine; wind-free on-board pulls for load.
  - The phone CPU budget (and whether native code is allowed) is the owner's decision.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  1. Wait for the owner's verdict on listen_v8/.
  2. Revert paths if needed: START_BREATH = 0, START_WHINE = 1 and the mesh / whirr factors 0.7 / 1.3 back to 1
     give the v5 starter; muffle_wobble = 0 gives fixed modes; the old low-voice defaults are given in the v8
     comments (low_pulse 0.3, low_attack_s 0.002, low_ring 1.5, lv_bass 1, lv_body 1, no LV_NOTE).
  3. Do not merge #127 on top of this. Re-join #125 after this lands and rerun its tests; its e7ee41f replay-test
     adaptation is what the qa-channel merge needs (godot CI on #123 fails without it, see TESTS).
  4. No APK / version bump without the owner. Never add recordings to the game (A86_WORKSHOP_MASTER section 3).
```
