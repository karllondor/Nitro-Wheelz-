# Issue #109 · Engine Synth 2.0 part 5: high revs measured, 13B rotor runner lag (Claude Code handoff)

Owner request on 2026-12-06 (Polish, summarised): also check whether something can be improved at high revs.
In part 3 the owner had called the high revs and the turbo good. Above 3,600 rpm the sound is still v0.1.66 bit
for bit.

Earlier handoffs: `issue-109-20261206-claude-engine-synth-v4.md` (part 4) and the ones it lists. Full evidence:
`docs/review/issue-109/03_engine_synth/README.md` (Part 5).

```text
ISSUE / CLAIM / OWNER: #109, claude-opus-5.5, branch feat/a86-engine-synth-v2-audio, draft PR #123 -> qa-channel.
MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5), Claude Code 2.1.337; Godot 4.7.2.stable.official.ed1daf0bf.
  Offline analysis (scratch, not in the repo): Python 3.12.3, numpy 2.5.5, scipy 1.18.1, soundfile 0.14.0.
BASE BRANCH + SHA: qa-channel 1c4dfbd (QA v0.1.67, code 67).
WORK BRANCH + HEAD SHA: feat/a86-engine-synth-v2-audio. Part 5 is one commit on top of 1087d76 (part 4).
OTHER OPEN PRs REVIEWED:
  #124 (v0.1.68 merge preparation, 0913843) and #125 (v0.1.68 audio join, 8a71505): read-only `git merge-tree` of
  part 5 into each: clean, no conflicts. #125 has part 3's lada_13b.json unchanged; #124 has the one before part 3
  (no low_voice line); neither overlaps the new line. After part 5 lands, #125 must re-join this branch and rerun
  its tests (as after part 4).
PATHS TOUCHED:
  game/cars/lada_13b.json: engine.bank_lag_m 0.08 and engine_notes.rotor_asymmetry (why, with the numbers).
  docs/review/issue-109: 03_engine_synth/README.md (Part 5, and a headroom note under Part 4),
    analysis/v5_high_revs_vs_real.json, listen_v5_high_revs/*.ogg (5 files), 10 re-encoded listen_v4/*.ogg,
    REVIEW_GALLERY.md; this handoff.
PATHS NOT TOUCHED:
  engine_synth.gd (no code change), every other car JSON, drive_audio.gd, engine_start.gd, race.gd, net code.
  Release files: VERSION, export presets, tools/channels.env, CHANGELOG.md, root HANDOFF.md, WORK_STATE.json.
WHY THIS FIX / USER EVIDENCE:
  The owner's request above. Our high revs were measured against the real clips of part 3 (Wikimedia Commons,
  CC BY 3.0 / public domain; analysis only, never committed or shipped), sorted by rev rate:
  - I4 (KITSUNE, N20): inside the real range on every measure, at its clean and bright end. Harmonic share 0.92-0.98
    against real steady-frame medians 0.70-0.86 (S2000 0.86, Civic Type R Tomei 0.81, Mazda3 0.70). The real clips also carry road / wind / room sound, which
    cannot be separated. No change; an option for the owner.
  - I6, V8: too few real high-rpm frames; the V8 firing pitch is also ambiguous. No conclusion, no change.
  - 13B rotary: in the real RX-7 the odd shaft orders sit 3-9 dB under the even ones (2,100-7,200 rpm); at high revs
    they are tones, 4-10 dB over the floor between them. Ours sat 10-17 dB under: no rotary rasp.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  lada_13b.json engine.bank_lag_m 0.08: the rear rotor's pulses reach the collector 8 cm later (4 samples). The
  synth's existing bank lag (_compute_coefs -> _lag, render(): h += hb1[(w-lag) & 511]) does the rest; V8s and
  the I6 already use it.
  Odd re even orders, before -> new (real): 2,200 rpm -12.4 -> -8.9 (-8.6); 3,000 -12.8 -> -7.4 (-6.3);
  4,500 -15.0 -> -7.5 (-4.0); 6,000 -11.8 -> -4.0 (-2.6); 7,500 -9.7 -> -1.7 (-5.4).
  Tried and rejected: lag 0.24 m (a comb, odd orders up to 10 dB over the even ones), a longer second header (helps
  only low revs), lag + header (no better).
  Level: -0.04...+0.09 dB on every render; max peak 0.962 -> 0.961; no clipping; limiter hits 7 -> 7.
TESTS: PASS / FAIL / NOT RUN
  Full tools/run_godot_checks.sh (Godot 4.7.2, fresh profiles) with the 13B change: PASS, exit 0, 123 PASS lines:
    every Godot test, the creative tools, the LAN race rounds, Park LAN (all four roles; the intermittent stunt
    step passed this time) and --damage.
  Before it, each with a fresh profile, all PASS: audio_synth_golden_test (unchanged: no golden case uses the 13B
    profile), car_profiles_test, audio_regression_test (idle peaks under 0.5), engine_start_test (the 13B start
    included), engine_audio_test, garage_audio_test, main_menu_test.
  GitHub CI on part 4 (1087d76): godot, desktop, android (build) and foundation PASS.
  No test file changed in part 5.
ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop headless only.
  NOT RUN: Android, Web, phone listening, a LAN round on two devices; owner listening (Claude cannot hear).
APP VERSION / ARTIFACT LINK:
  None: no APK and no version bump. Both need the owner's authorisation, and 0.1.68 / code 68 is reserved by #124.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - The 13B sound changes at every rpm, most at high revs; the idle is practically unchanged (0.18 ms against a
    52 ms shaft turn). The owner approved the high revs in part 3, so this is the owner's call: listen to
    listen_v5_high_revs/ first. Reverting is one line in lada_13b.json.
  - Every other car is unchanged (no code change; no other profile touched).
  - The red Lada's replay car_sha256 changes: 13B replays recorded before are refused by the existing check,
    by design.
LISTENING FILES (found while assembling part 5):
  The OGG encoder overshot full scale on the loudest passages although the renders never clip (peak <= 0.99).
  Decoded, 7 listen_v4 files went over 1.0 (up to 1.29 in a RYU-32 build demo) and could crackle on playback.
  10 listen_v4 files are re-encoded with one gain per file (-0.1 to -2.5 dB; before / after stay comparable);
  every listen_v4 and listen_v5 file now decodes at <= 0.97. listen_v3 is left as delivered (11 files over 1.0,
  up to 1.52, mostly the build demos). The corrected listen_v4 zip was sent to the owner again.
WHAT REMAINS / WHY:
  - Owner listening to listen_v5_high_revs/ (and listen_v4/ from part 4).
  - Known differences (13B): 3.5 dB under the real clip at 4,500 rpm, 3.7 dB over at 7,500 rpm; the real first
    shaft order (-25 -> -5 dB from 2,100 to 7,200 rpm) is not modelled; only one real rotary clip.
  - I4 "possibly too clean" at high revs: an option, not done.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  1. Wait for the owner's verdict on listen_v4/ and listen_v5_high_revs/.
  2. If the owner prefers the old 13B high revs, remove engine.bank_lag_m from lada_13b.json (nothing else).
  3. If accepted, join #123 into #124 / #125 as those PRs describe and rerun their tests.
  4. Bump the version only with the owner's authorisation. Do not add recordings to the game
     (A86_WORKSHOP_MASTER section 3).
```
