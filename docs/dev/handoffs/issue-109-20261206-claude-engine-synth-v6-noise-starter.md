# Issue #109 · Engine Synth 2.0 part 6: noise removed at its source, starter v4 (Claude Code handoff)

Owner feedback on 2026-12-06, after listening to parts 4 and 5 (summarised from Polish):
- idle and low revs are better;
- the start sounds like an Atari;
- the new samples are too noisy to judge the engine.

The owner asked for the following:
- isolate the noise (v3, v4 and v4 with each noise layer muted, at the same rpm, load and listening level; raw WAV
  against decoded OGG), and do not assume it comes from the references;
- fix it at the source, keeping the improved low end and the natural mechanical sounds;
- compare the crank with the six-tone layer muted and attenuated, at similar loudness, CRANK and CATCH separately;
- keep the timing and the tap / held throttle behaviour, and leave the high revs alone;
- deliver two short A/B files.

Earlier handoffs: `issue-109-20261206-claude-engine-synth-v5-high-revs.md` (part 5) and the ones it lists. Full
evidence: `docs/review/issue-109/03_engine_synth/README.md` (Part 6) and
`analysis/v6_noise_and_starter.json`.

```text
ISSUE / CLAIM / OWNER: #109, claude-opus-5.5, branch feat/a86-engine-synth-v2-audio, draft PR #123 -> qa-channel.
MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5), Claude Code 2.1.337; Godot 4.7.2.stable.official.ed1daf0bf.
  Offline analysis (scratch, not in the repo): Python 3.12.3, numpy 2.5.5, scipy 1.18.1, soundfile 0.14.0.
BASE BRANCH + SHA: qa-channel 1c4dfbd (QA v0.1.67, code 67).
WORK BRANCH + HEAD SHA: feat/a86-engine-synth-v2-audio. Part 6 is one commit on top of c4328ce (part 5).
OTHER OPEN PRs REVIEWED:
  #124 (v0.1.68 merge preparation, 0913843) and #125 (v0.1.68 audio join, 8a71505): read-only `git merge-tree` of
  part 6 into each: clean, no conflicts. After part 6 lands, #125 must re-join this branch and rerun its tests.
  #127 (another agent's noise review, HOLD, 9e0b325, based on c4328ce): read, not modified. It removes the low-rev
  jet entirely (g_jet *= 1.0-lw). That fails the RYU cross-plane gate (0.42 < 0.45), the golden digests and the
  fingerprint. The merge is textually clean, but the two changes overlap: merged together, the jet's 150-400 Hz
  breath goes too and the gate fails again. Do not merge both.
PATHS TOUCHED:
  game/scripts/audio/engine_synth.gd:
    - low_jet_hz default (120, 1900) -> (120, 650);
    - the cam ticks' head mode 0.8 -> 0.4;
    - starter v4: STARTER_* constants, the whirr in render(), the _wz state;
    - reset_state() also clears _wz and _st_b.
  game/tests/audio_synth_golden_test.gd: three low-rev digests (the reason is in the comment).
  game/tests/car_profiles_test.gd: the AUDIO_GOLDEN fingerprint (the reason is in the comment).
  docs/review/issue-109: 03_engine_synth/README.md (Part 6), analysis/v6_noise_and_starter.json,
    listen_v6/01_KAIJU_IDLE_current_vs_clean.ogg, listen_v6/02_KAIJU_START_current_vs_reworked.ogg,
    REVIEW_GALLERY.md; this handoff.
PATHS NOT TOUCHED:
  Car JSONs, drive_audio.gd, engine_start.gd, race.gd, net code; every test threshold.
  Release files: VERSION, export presets, tools/channels.env, CHANGELOG.md, root HANDOFF.md, WORK_STATE.json.
WHY THIS FIX / USER EVIDENCE:
  Muting each noise layer at the same rpm and load (KAIJU, then every car), bands relative to the A-weighted
  level:
  - At idle the noise layers were 58-100 % of everything above 400 Hz (four-cylinders and rotary: 88-100 %).
    The engines' own pulses barely reach above 400 Hz at idle.
  - Biggest source: the low-rev tail-pipe flow noise (band up to 1.9 kHz, steady). It was 55-75 % of KAIJU's
    0.4-5 kHz at idle and 66-76 % at 1,200 rpm.
  - Next: the v4 cam ticks' metallic head mode. The 5-11 kHz band was as loud as 2.5-5 kHz; real idles sit
    1-14 dB lower.
  - Rasp: 8-12 % at idle, up to 53 % of the top bands at 2,500 rpm.
  - The jet code is the same as in v3, but v4 moved energy to the bass and added the bright ticks. At the same
    listening level, 2.5-5 kHz went from -17.3 to -8.9 dB and 5-11 kHz from -23.8 to -11.0 dB.
  - The steady hiss was a part-3 / v4 design choice tuned toward the real recordings' steady high band, which
    also holds wind, microphone and codec noise.
  - Export: at the default quality the Vorbis error was only 5-9 dB under the signal above 2.5 kHz and added
    0.5-1.5 dB there. That is a small extra, not the cause. listen_v6 uses compression level 0.0: the error is
    22-51 dB under the signal.
  - Starter: in CRANK, 38 % of the 0.7-5 kHz energy sat in tonal peaks; in the owner's Barracuda reference, 19 %.
    Its whine rides on a broadband whirr. Muting our six tones gives a dull crank (centroid 1,447 against
    2,015 Hz, 20 % against 81 % at 1-4.5 kHz). Attenuating them alone makes it bass-heavy and 1.6-2.3 dB quieter.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  Low-rev flow noise: the jet's low-pass corner at idle is lerped by lw, so it moves from 650 Hz at idle back to
    2.4 kHz at 3,600 rpm. Physics: slow tail-pipe gas at idle, turbulent noise peaks low and weak.
  Valve ticks: `ym += ym2*0.4*lw` (v4: 0.8).
  Starter v4:
    - the six tones x 0.76 (STARTER_WHINE 1.9, v3 2.5);
    - plus a whirr: noise2 through a 2-pole band-pass at 2.2 kHz x the motor speed, 1.2 kHz wide, updated with
      the tones every 8 samples;
    - the whirr is 35 % gated by the ring-gear tooth hits (0.6 ms decay), high-passed at 800 Hz, gain 0.8;
    - the whirr's state lives in _wz.
  Tried and not taken: a pulse-synchronous jet (measurably the same), a 450 Hz corner (RYU gate 0.463), muting the
    jet entirely (the RYU gate fails at 0.425).
  Results on all six cars:
  - Idle and 1,200 rpm: 1-2.5 kHz -72...-89 %, 2.5-5 kHz -66...-90 %, 5-11 kHz -73...-90 %, 0.4-1 kHz
    -37...-66 %, 150-400 Hz -3...-6 %, 0-150 Hz within 0.2 dB. At 2,500 rpm: -11...-34 % at 1-2.5 kHz.
  - Above 3,600 rpm: bit-identical.
  - Crank tonal share 0.37-0.45 -> 0.15-0.19 (real 0.19); crank loudness within 0.2 dB; CATCH within 0.3 dB.
    With the part-5 noise layers the starter change alters only 0.51-1.15 s of a start.
TESTS: PASS / FAIL / NOT RUN
  Full tools/run_godot_checks.sh (Godot 4.7.2, fresh profiles) with the final synth: PASS, exit 0,
  123 PASS lines: every Godot test, the creative tools, the LAN race rounds, Park LAN in all four roles and
  --damage. No process killed; the WARNING lines are ObjectDB leak notices at exit (not failures for the runner).
  Before it, each with a fresh profile: audio_synth_golden_test and car_profiles_test PASS after the digest /
  fingerprint update; engine_audio_test PASS (V8 burble 0.48, even banks 0.09); engine_start_test,
  engine_build_test and audio_regression_test PASS (with an earlier whirr level; again PASS in the full run).
  GitHub CI on part 5 (c4328ce): godot, desktop, android (build) and foundation PASS. Part 6 CI: after the push.
ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop headless only.
  NOT RUN: Android, Web, phone CPU / speaker, a LAN round on two devices; owner listening (Claude cannot hear).
APP VERSION / ARTIFACT LINK:
  None: no APK and no version bump. Both need the owner's authorisation, and 0.1.68 / code 68 is reserved by #124.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - Below 3,600 rpm and at start-up the sound changes on purpose; the owner must listen (ART_LOCK). Above
    3,600 rpm nothing changes (PINNED_HIGH, bit-identical). Turbo, tyres, impacts and music are untouched.
  - Idle loudness: K-weighted -0.4 dB; in the 300 Hz-8 kHz phone band -2.7 dB (KAIJU), because the hiss carried
    that energy.
  - Relative to the now lower A level, 80-150 Hz is 2.2-5.6 dB over the real idles' maximum for KITSUNE, N20, E30
    and KAIJU, and the 13B's 150-400 Hz 1.3 dB over. The bass itself is unchanged, and was kept as the owner asked.
  - The top band is now separate valve ticks: kurtosis 20-56 (13B 5.5) against 3-23 in the real clips.
  - RYU-32 cross-plane gate: 0.52 -> 0.48 (even banks 0.09), threshold 0.45 unchanged: less margin than before.
  - Six car sounds change, but no car JSON does, so replay car_sha256 values are unaffected.
WHAT REMAINS / WHY:
  - Owner listening to listen_v6/ (two A/B files). Subjective acceptance is the owner's.
  - The real starter measuring stick is a single carburetted V8 with a direct starter. Every car gets the same
    tone / whirr balance; modern reduction starters may whine less.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  1. Wait for the owner's verdict on listen_v6/.
  2. Revert paths if the owner disagrees: low_jet_hz.y (one number), the head-mode factor (one number), and the
     STARTER_WHINE / STARTER_WHIRR constants (0 whirr + 2.5 tones = starter v3 apart from reset_state()).
  3. Do not merge #127 on top of this.
  4. If accepted, join #123 into #124 / #125 as those PRs describe and rerun their tests.
  5. Bump the version only with the owner's authorisation. Do not add recordings to the game
     (A86_WORKSHOP_MASTER section 3).
```
