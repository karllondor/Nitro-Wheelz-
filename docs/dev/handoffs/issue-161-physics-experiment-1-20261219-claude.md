# Handoff: #161 driver / PHYSICS EXPERIMENT 1.0 (REF LAB 1.9). Claude Code, 2026-12-19

```text
ISSUE / CLAIM / OWNER:
  #161 PRO driver (Phase D follow-up) with #164 REF LAB 1.9 and #157. Owner authorisation "EXTENDED PHYSICS RESEARCH —
  3 HOUR SPRINT" (2026-12-18). No V4 training. Owner: karllondor.

MODEL / TOOL VERSIONS:
  Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official.

BASE BRANCH + SHA:
  claude/gracious-pascal-148eed @ ede73a91 (V3 checkpoints, REF LAB 1.8).

WORK BRANCH + HEAD SHA:
  claude/physics-lab-ref19 (isolated experimental branch). APK game source c0e4e0aa; HEAD follows this handoff.

OTHER OPEN PRs REVIEWED:
  None opened or changed.

PATHS TOUCHED:
  See issue-164-1.9-physics-20261219-claude.md.
  Driver-side changes:
    - nti_style_controller.gd: predictor mirror of LAB physics; STOCK unchanged, same hash;
    - ref_train.gd: --physics, plus columns gate / stock ceiling.

PATHS NOT TOUCHED:
  The V3 checkpoints (frozen, no optimisation); the #157 pro_driver files; drive_model.gd; production scoring; Mondello
  / Warsaw (no runs).

WHY THIS CHANGE / USER EVIDENCE:
  The V3 verdict: every transition at the production yaw ceiling, initiation 4.5–9.5 m late. Physics or driver?

IMPLEMENTATION + EXACT FILE/FUNCTION:
  - Measurement only, with the frozen V3 checkpoints:
    - closed loop (ref_train --mode theta --physics X), 3 profiles × seeds 1–3;
    - open loop (tools/track_intel/physics/open_loop.gd, identical recorded inputs);
    - Academy manoeuvres (manoeuvres.gd);
    - held-angle envelope (vehicle_envelope.gd --physics).
  - Driver findings:
    1. The trained entry look-ahead st_entry_lead_s is 0.00–0.02 s, so the initiation starts at the zone entry. The
       4.5–9.5 m is the time to build 15° of slide. That is planning, not physics.
    2. The STOCK-trained θ over-rotate and then straighten with a higher static ceiling (B / C: straightening ×2.1–2.3).
    3. With D, the gate opens in 14 of 16 KAIJU transitions, but the frozen policy does not shorten KAIJU's closed-loop
       changes. KITSUNE −12 %, LADA −22 %.

TESTS:
  - STOCK reproduces the V3 checkpoint hash b2077ba8f5968bdd.
  - nti_ai_driver_test 34/0, nti_driver_test 16/0, nti_physics_lab_test 61/0 (local and CI run 50427106534).

ANDROID / WEB / DESKTOP DEVICE PROOF:
  NOT RUN.

APP VERSION / ARTIFACT LINK:
  REF LAB 1.9, versionCode 10, APK SHA-256 281068a09f43a795d4a5626a58bc4caf4b3a7503af2386484a542e0f018a1cb1:
  https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50427106534

STATUS:
  No driver profile ACCEPTED (unchanged from V3). Physics decision pending.

REGRESSION RISKS:
  None for STOCK. Variants are LAB-only and visible on screen.

WHAT REMAINS / WHY:
  The OWNER PHYSICS DECISION GATE. Recommendation G2: V4 trained under D ADAPTIVE (LAB), with a pre-registered
  initiation look-ahead target. Not started.

NEXT SAFE ACTION:
  Wait for the owner's G1–G4 choice. If G2: write a pre-registered amendment 3 (physics D, θ incl. st_entry_lead_s and
  flick, same budget and seeds as V3, Mondello / Warsaw held out) before any training run.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at the task start and before this handoff
CONTENT_PLAN: #164 comment 7831713349 (one shared Dev Log package for #164 / #161)
CONTENT_STATUS: see issue-164-1.9-physics-20261219-claude.md
STORY: docs/dev/track_intel/content/issue-164/physics-experiment-1/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/physics-experiment-1/v001/manifest.json
DRIVE: see issue-164-1.9-physics-20261219-claude.md
BRAKI: see issue-164-1.9-physics-20261219-claude.md
```
