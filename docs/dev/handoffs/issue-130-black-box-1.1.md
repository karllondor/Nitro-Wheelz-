# Black Box 1.1 · coordinator review

HOLD · performance, Replay completion and physical Android acceptance. Codex (GPT-6), branch `agent/astra/issue-130-black-box`, starting head `6f8de20be4e5a06f362704fb36c5505c2380f5c6`. QA69 base `634836da509bf833c24d3d9f1f8c7696a07d659c`. WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, canonical Dev Log workflow v2.1.

CONTENT_PLAN · Capture the same disposable synthetic Replay Studio take before the change and after using REPORT BUG during playback. Preserve clean cinematic frames, the paused action and incident review. Compare measured collector hot paths on the old and candidate source; keep performance failures. Use the verified private #130 Dev Log destination.

## Measurement plan

Retain the original 60-minute stress scenario, matched seed 130, stock camera changes, quality, 1 Hz metrics, session budgets and Android lifecycle. Primary measurements are end-to-end median FPS loss (≤2%) and p95 frame-time increase (≤5%). On Linux software GL use 540 × 960 fixed MEDIUM, uncapped, 30 cycles/600 s per run. Android uses the existing API 35 emulator with the same AVD, AUTO, 12 cycles/120 s per leg. Use two order-balanced pairs per platform, OFF/ON then ON/OFF. Publish each raw leg and the arithmetic mean of the two signed percentage changes as the order-balanced estimate. Keep the prior single-pair gates visible. Bound optimization to two candidates within the recorder, journal, logger and Nitro adapter; do not change graphics fidelity or the scenario to obtain a pass. Evaluate privacy and retention separately.
