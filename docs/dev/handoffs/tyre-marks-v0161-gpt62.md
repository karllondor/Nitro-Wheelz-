# v0.1.61 — Tyre mark visual polish

Model: GPT-6.2. Base QA: 3e994994d7a27fd68c03d1137b81209caf4debec. Owner request 2026-11-29: restore broad older skid marks, 10% less opacity, slightly softer only at sides. Historical change bc6edf20d1fe747d1793f593ecd11821fd52f2d9 reduced width from 0.30 m to 0.24 m and added broad fade.

Implementation: half-width 0.15 m, original tint, 0.45 center alpha, core 0.85 (2.25 cm feather per side), no squared falloff, age multiplier 0.85–1.0. No generation/physics/scoring/lighting/terrain changes. Added regression assertions for width and effective material parameters; existing retry cleanup test remains.

Verification: exact source replacements checked; actual Godot and device runs not performed in this chat. CI on PR required. Compare Android and Web with v0.1.60, both cameras, fresh and aged marks, day/night, reset; verify FPS and unchanged handling. No QA merge or STABLE promotion without review. Existing last-installed QA metadata retained pending verified owner installation.
