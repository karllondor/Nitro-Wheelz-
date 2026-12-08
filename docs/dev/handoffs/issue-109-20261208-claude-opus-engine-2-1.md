# Issue #109 · OPUS Engine System 2.1 · handoff (Claude, 2026-12-08)

```text
ISSUE / CLAIM / OWNER:
  #109 engine sound, task "NITRO WHEELZ — ENGINE SYSTEM 2.1" (owner brief, 2026-12-08).
  OPUS side of the OPUS 2.1 / ASTRA 2.1 comparison. Owner: karllondor.
  The final acceptance is the owner's phone comparison of ASTRA 2.1 and OPUS 2.1.

MODEL / TOOL VERSIONS:
  Claude Opus 5.5 (claude-opus-5-5) in Claude Code, local Ubuntu.
  Godot 4.7.2.stable.official.ed1daf0bf.
  Python 3.12 + numpy / scipy / matplotlib (scratch venv, analysis only).

BASE BRANCH + SHA:
  agent/developer-quick-panel 602af330e442b820fe745dc046c012c3f3f06ec8 (PR #135).

WORK BRANCH + HEAD SHA:
  experiment/opus-engine-synth-2-1, draft PR https://github.com/karllondor/Nitro-Wheelz-/pull/151.
  Code commit 2beaf74c44ccb7a20fa73ff7c27379e7abd17c98; this handoff and the content package are in the commit after it.

OTHER OPEN PRs REVIEWED:
  #135: the panel this branch is based on and patches. Not modified.
  #123: OPUS 2.0 reference 9bd0239a84ae660ff0610a4c9e389fc11332976d. Read only. Its race scene was used
    in a scratch copy for the real-game start check.
  #147 / #148: ASTRA 2.1 and its Dev Log. Not read, not consulted. The panel takes ASTRA 2.1 through the
    same adapter contract.
  #127: not touched.

PATHS TOUCHED / PATHS NOT TOUCHED:
  Added (only new paths):
    game/scripts/audio/variants/opus21/
    game/tests/opus21_*.gd
    tools/opus21_lab_*.py
    docs/dev/integration/opus21/
    docs/review/engine-2-1/opus/
    docs/content-events/2026-12-08/issue-109-opus-engine-2-1/
    this handoff
  NOT touched:
    any existing generator (STOCK engine_synth.gd, variants/opus, variants/astra)
    engine_comparison.gd, dev_quick_panel.gd, race.gd, drive_audio.gd
    handling, scoring, saves, progression, multiplayer, version files
  The shared-file changes are delivered as patches for the panel coordinator:
    docs/dev/integration/opus21/opus21_panel.patch
    docs/dev/integration/opus21/opus21_latency_experiment.patch (opt-in, default OFF)

WHY THIS FIX / USER EVIDENCE:
  The owner brief asks for a procedural engine whose sound follows its mechanical work, with:
    - separate pedal, fill, torque and load;
    - crank-phase firings;
    - a real gearbox, clutch, torsion and regrip;
    - verification of the earlier research findings.

IMPLEMENTATION + EXACT FILE/FUNCTION:
  nitro_powertrain.gd
    step / _substep: engine air path, torque, DFCO, limiter strategies, starter phases, crank-angle firings.
    _drive_compliant / _drive_rigid: clutch stick-slip, two-inertia shaft with backlash, linear longitudinal
      tyre with sliding and regrip.
    _gearbox / _clutch_command: the auto driver.
    sync_to_road: a voice joining a moving car.
  opus21_engine_synth.gd
    set_dynamics / set_telemetry / _set_state_dyn, plus the acoustic21 DSP:
      rough_k, phasing scatter, unburnt pops, clunk and engage click.
  opus21_adapter.gd: create / drive / trace_row / telemetry_from_row.
  opus21_params.gd, profiles.gd: per-car data.
  opus21_telemetry.gd: the read-only frame.
  Details: docs/review/engine-2-1/opus/REPORT.md and docs/dev/integration/opus21/OPUS21_INTEGRATION.md.

TESTS: PASS / FAIL / NOT RUN
  PASS: game/tests/opus21_powertrain_test.gd (23 measured notes).
  PASS: game/tests/opus21_voice_test.gd.
  PASS: opus21_panel_integration_test (in a scratch copy of 602af33 with opus21_panel.patch applied).
  PASS: dev_quick_panel_test (same patched copy).
  tools/run_godot_checks.sh on this branch (desktop busy, load average 4-9):
    The import and the first 84 specs: PASS.
    ui_desktop_layout_test: timed out at 150 s in that run. Rerun from that spec on: PASS, as did every
      later Godot spec and the fresh-profile, integration and replay sections (35 PASS lines).
    test_net_rounds.py (race): PASS.
    test_net_rounds.py --park: FAIL in the suite run (the script's 55 s deadline). PASS on a rerun.
    test_net_rounds.py --damage: FAIL once (KARLL printed PASS, then a texture RID leak at exit). PASS
      on a rerun.
    test_black_box.py: PASS.
    Control: under the same load, --park also failed on untouched base 602af33 (a timing assertion), and
      --damage passed there.
    The branch adds no code these tests load. Every spec passed at least once.
  NOT RUN: any test on a phone.

ANDROID / WEB / DESKTOP DEVICE PROOF:
  Desktop only (headless, Dummy audio driver). Android NOT RUN. Web NOT RUN.

APP VERSION / ARTIFACT LINK:
  No version bump, no APK (NOT RUN).

REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  The branch adds files only, so a build without the patch is unchanged.
  With the patch:
    - The panel keeps the hidden 800 ms top-right hold, LIVE / TRACE / STARTUP and the existing buttons'
      names.
    - race.gd gets one read-only telemetry line.
    - Legacy 13-field traces still replay.
  The first selection of OPUS 2.1 in a session blocks the main thread for about 277 ms on the desktop
  (scripts load). It caused no underrun at the default fill.

WHAT REMAINS / WHY:
  - The owner's listening comparison on a phone, ASTRA 2.1 vs OPUS 2.1. Only the owner can do it.
  - Phone CPU and latency measurements: no device in this session.
  - Panel integration by the coordinator: shared files are not this agent's to change.
  - ASTRA 2.1's adapter path in ADAPTERS["ASTRA21"].
  - Two-way coupling (the driving model feeling the torque gap) is out of scope: the accepted physics
    must not change.

NEXT SAFE ACTION FOR THE NEXT AGENT:
  Coordinator:
    1. Follow docs/dev/integration/opus21/OPUS21_INTEGRATION.md (apply opus21_panel.patch, add the tests).
    2. Build a review APK.
    3. Let the owner compare on the phone.
  Do not merge to main without the owner.
```

## Dev Log content handoff

```text
WORKFLOW_REF:
  https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md
  main 3582a3e3307eaa48db19a7dd3d1ab9b8fb166835 (v2.1). drive-config.json read at the same commit.
  Re-read at the final handoff (2026-12-08).

CONTENT_PLAN:
  Goal: the engine you hear follows the car's mechanics.
  Before: OPUS 2.0 (A), a speed map that restarts every gear at shift_floor_rpm and a fixed 3.3 Hz limiter.
  Attempt: 2.1 dynamics with the old acoustics (B), with the torsion on/off control and the clutch-open
    control for the regrip.
  After: full 2.1 (C).
  Capture: offline renders from the A/B/C lab (KAIJU, KITSUNE, 3 seeds, the other four cars on seed 1),
    loudness matched to -20 LUFS, plus the revs / regrip / limiter / shift charts and the real-scene start
    from PR #123's race.
  Source: the code commit above; every render was regenerated from it.

CONTENT_STATUS: WAITING_FOR_UPLOADER

STORY:
  docs/content-events/2026-12-08/issue-109-opus-engine-2-1/2beaf74/v001/STORY.md

MANIFEST:
  docs/content-events/2026-12-08/issue-109-opus-engine-2-1/2beaf74/v001/manifest.json

DRIVE:
  No Drive connector in this execution environment, so nothing was uploaded and nothing is VERIFIED.
  Staged package on the owner's machine, 684 files, 329 MB, original quality:
    /home/karll/NITRO Wheelz/content-staging/2026-12-08/issue-109-opus-engine-2-1/v001/
  Every file's SHA-256 is in SHA256SUMS.txt inside the package
  (sha256 of that list: 10dca33eea7eddb696b070fbc394e6605d6ceca672a20df9becf9424eb03e976).
  Target: Drive root 16kjqT6myF2dVagWOTrdq536Ry8WX8e4R (drive-config.json).

BRAKI:
  - Upload and Drive verification: needs the central uploader or the owner.
  - A phone screen + audio capture of the panel switching OPUS 2.1 / ASTRA 2.1 while driving does not exist
    yet. It needs the integrated build and the owner's phone.
  - The renders are offline (headless): they prove the sound and the mechanics, not phone performance.
```
