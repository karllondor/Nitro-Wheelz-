# Issue #109 · Engine Synth 2.0 part 3: low voice v3, start-up v2, sound builds (Claude Code handoff)

Owner feedback on 2026-12-06, after listening to parts 1 and 2 (summarised from Polish):
- the ignition, the idle and the low revs sound unnatural;
- no rev flare right after the start unless the throttle is held;
- high revs and the turbo already sound good;
- the synth must sound like real engines of different types, both stock and tuned with installed upgrades;
- learn from how the top games make engine sound.

Earlier handoffs: `issue-109-20261205-claude.md`, `issue-109-20261205-claude-review-checkpoint.md` and
`issue-109-20261205-claude-v0167-apk.md`. Full evidence: `docs/review/issue-109/03_engine_synth/README.md`
(Part 3).

```text
ISSUE / CLAIM / OWNER: #109, claude-opus-5.5, branch feat/a86-engine-synth-v2-audio, draft PR #123 -> qa-channel.
MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5), Claude Code 2.1.337; Godot 4.7.2.stable.official.ed1daf0bf.
  Offline analysis (scratch, not in the repo): Python 3.12.3, numpy 2.5.5, scipy 1.18.1, soundfile 0.14.0.
BASE BRANCH + SHA: qa-channel 1c4dfbd (QA v0.1.67, code 67).
WORK BRANCH + HEAD SHA: feat/a86-engine-synth-v2-audio. Part 3 is three commits:
  - 7c9f658: low voice v3 + start-up v2;
  - ad4dcd3: sound builds, benchmark, tests;
  - the commit that adds this handoff (docs, listening files, metrics).
OTHER OPEN PRs REVIEWED:
  #124 (v0.1.68 merge preparation) waits for this PR. It edits boot.gd, race.gd, CHANGELOG.md, HANDOFF.md and
  VERSION. Read-only `git merge-tree` of this branch into origin/agent/nitro-v0168-merge-prep (0913843): clean, no
  conflicts (checked at ad4dcd3 and again at the final head).
  #115-#121 are inside #124. No open PR touches engine_synth.gd, drive_audio.gd or the engine blocks of the
  car JSONs.
PATHS TOUCHED:
  game/scripts/audio/engine_synth.gd: low voice v3, start-up v2, BUILD_PARTS / _apply_build, benchmark arguments.
  game/cars/{a86_kitsune,a86_kaiju,lada_13b,lada_n20,e30_blessed,ryu32_v8}.json: engine.low_voice only.
  game/scripts/boot.gd: audio_benchmark() text only.
  game/tests: engine_build_test (new), engine_start_test, engine_audio_test, audio_synth_golden_test,
    car_profiles_test, engine_wav_demo.
  tools/run_godot_checks.sh: adds engine_build_test.
  docs/review/issue-109: 03_engine_synth/README.md, analysis/v3_idle_vs_real.json, listen_v3/*.ogg,
    REVIEW_GALLERY.md; this handoff.
PATHS NOT TOUCHED:
  Code: drive_audio.gd, engine_start.gd, race.gd, net code, garage UI.
  Release files: VERSION, export presets, tools/channels.env, CHANGELOG.md, root HANDOFF.md, WORK_STATE.json.
  #124 edits several of these, so leaving them alone keeps the join clean.
WHY THIS FIX / USER EVIDENCE:
  The owner's listening feedback above. Measured cause:
  - v0.1.66 idles had 93-96 % of their energy below 150 Hz;
  - they had 0.1-0.4 % in 400 Hz-2.5 kHz, where real idles have 8-34 %;
  - so only the 30-60 Hz thumps were left, which is the "flapping" the owner heard.
  The real recordings are 12 Wikimedia Commons clips (CC BY 3.0 / public domain), analysed locally as measuring
  sticks only and never committed or shipped. Sources and their use: analysis/v3_idle_vs_real.json.
IMPLEMENTATION + EXACT FILE/FUNCTION (engine_synth.gd):
  render(): low voice v3, weighted 1 at idle down to 0 at low_voice_end_rpm (3,600 rpm).
    - blow-down pulse; its length never exceeds the idle value below idle;
    - muffler: 4-line feedback delay network at half rate, with Hadamard mix, in-loop absorption and DC leak;
    - tail-pipe radiation with a load-dependent corner, then air absorption;
    - flow noise, valvetrain ticks, slow-burn cycles ("lope").
    Above 3,600 rpm the output is v0.1.66 bit for bit (PINNED_HIGH golden cases).
  _fire(): start-up first combustions, lope, crackle factor.
  _start_state(): throttle released -> no rev flare; throttle held -> idle + 2,200 rpm x throttle.
  Starter: ring-gear tooth impacts through two housing resonances, plus brush hiss, hum and compression strain.
  reset_state(): clears every voice state; this fixed a restart thump.
  apply_profile() -> _apply_build(): engine.build = {exhaust, cam, intake}, values from BUILD_PARTS.
    - No car ships a build yet. An all-stock build reproduces the approved sound sample for sample (tested).
    - Re-applying a profile neither compounds nor keeps a build (tested).
TESTS: PASS / FAIL / NOT RUN
  Full tools/run_godot_checks.sh (Godot 4.7.2, fresh profiles). It ran before the last _apply_build fix, which
  changes nothing without a build.
  - 110 PASS lines: every Godot test, the creative tools and the LAN race rounds (GO skew 0-3 ms).
  - It stopped at `test_net_rounds.py --park`. In the round with KEVIN as host, the guest saw the host's stunt
    jump at 0.00 m (the check needs more than 1.9 m).
  - `--damage` did not run there. Run separately: PASS (both host roles, collisions on and off).
  Park LAN investigation (the stunt step: the guest's view of the host's jump):
  - It fails intermittently on this machine (4 cores, desktop apps running) with both old and new code.
  - Interleaved runs: part-2 code passed 1 of 3, this code 2 of 3. Base qa-channel passed 3 of 3, this code
    3 of 3.
  - All runs together: this synth 8 of 16, older code 11 of 13. The older-code runs were bunched in a calmer
    period.
  - Frame times (max 19 ms) and physics (5.50 s per 5.50 s of wall clock) are the same with both synths.
  - In the failing runs the guest's newest host snapshot was 440-500 ms old, with the view delay at its 340 ms
    cap. This points at the LAN view / clock-offset handling, not the audio path.
  - Hypothesis, not proven: a host hitch before the stunt puts the sender clock behind, and the 3 s offset
    window recovers too slowly. For the owner of the LAN code.
  After the final fix, each with a fresh profile, all PASS:
    engine_build_test (its new re-apply checks fail without the fix), engine_start_test,
    audio_synth_golden_test, car_profiles_test, engine_audio_test, audio_regression_test, garage_audio_test,
    audio_lifecycle_test, main_menu_test, a86_drive_test.
ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop headless only.
  NOT RUN: Android, Web, phone CPU / underruns, listening on a phone speaker, LAN round on two devices.
APP VERSION / ARTIFACT LINK:
  None: no APK and no version bump. Both need the owner's authorisation, and 0.1.68 / code 68 is reserved by #124.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - Below 3,600 rpm and at start-up the sound changed on purpose: the owner must listen (ART_LOCK).
  - Above 3,600 rpm nothing changed (bit-identical, tested). Turbo, tyres, impacts and music are untouched.
  - Synth CPU on desktop: idle x1.33-1.38, 2,500 rpm x1.55, high revs x1.07-1.15. Phone headroom is unmeasured.
  - audio_lifecycle_test is timing-sensitive. It flaked once ("fill 848, over 4") and then passed three reruns.
  - Six car JSONs changed (engine.low_voice), so the replay car_sha256 of those cars changes after the #124
    join. Replays recorded before the join on those cars are refused by the existing check. That is by design;
    do not delete them.
WHAT REMAINS / WHY:
  - Owner listening to listen_v3/: subjective acceptance is the owner's.
  - Phone CPU: read Developer -> Audio benchmark on the Xiaomi.
  - A garage UI for installing parts: the sound side is ready, the gameplay / UI side is not designed.
  - Known differences from the real clips:
    - our cranking rhythm is more regular;
    - our V8 idles are brighter than the one real V8 clip;
    - the phone continuity of KITSUNE, N20 and 13B sits just under the real range.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  1. Wait for the owner's verdict on listen_v3/.
  2. If accepted, join #123 into #124 as that PR describes: rerun engine_start, replay and full CI, and produce
     the KAIJU replay evidence.
  3. Bump the version only with the owner's authorisation.
  4. Do not tune by ear without the owner, and do not add recordings to the game (A86_WORKSHOP_MASTER section 3).
```
