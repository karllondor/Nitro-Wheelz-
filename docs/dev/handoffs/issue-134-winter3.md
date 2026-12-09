# Winter 3.0 · Hybrid Dynamic Snow

Astra, gpt-6.2-astra. Branch `agent/winter-3-hybrid`. Base PR #136 at `3d401fe29074c01e95214d77c608190b68fe19bd`. Sol reference PR #143 at `fe8b22fc915356c36ff3fc7923839c129fe8cb75`. Replay research PR #140 at `48420c44e0726c89f92c3cb8fd69a63e05cb8975`.

WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Dev Log 2.1.

CONTENT_PLAN. Preserve the original Park frame, repeat the four-wheel trajectory and fixed cameras across A/B/C and snow depths. Record close, overhead and driving views, including failures and scene boundaries. Keep original PNG and portrait motion frames for the private Winter workflow folder. Measure LOW against an independent Winter 2.0 checkout.

## CONTENT_HANDOFF

**STORY.** The flat tyre traces of Winter 2 and the jagged voxel banks of #143 motivated three independent experiments. The local mesh reached approximately 2.6 GiB in the initial design. Clipping the existing road triangles bounded the geometry footprint. A later 5.13 MB multiplayer checkpoint delayed recovery. The final version restores coarse gameplay first and streams optical tiles within the original packet ceiling.

**Results.** A, B and C ran on Godot 4.7.2 GL Compatibility. The preferred candidate is C, 95 mm visual cover. On LOW, combined p95 was 107.97 ms against 119.31 ms for the base. One of two paired runs exceeded the +10% budget. After 30 real minutes the four-hub map passed restore at 144,000 contacts. The source-verified gallery contains 157 controlled screenshots plus additional LAN, bridge, tunnel and replay evidence. Physical Android, heat, battery and hardware GPU counters are NOT RUN.

**WORKFLOW_REF.** Dev Log 2.1, `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`. Runtime `2f79f5c1a5d1391746218fa1578b5d6fac3e3aef`. Protected asset comparison and the two-package release audit passed. Neither the stable nor QA channel was promoted.

**DRIVE.** [Private media](https://drive.google.com/drive/folders/19HWSaZkTS31cOBQjMgOIcq_98pJuxBMt) · [Full-size original photos](https://drive.google.com/drive/folders/1xj2_b4K7laRwdjoTvFeOZ5MNzfny_hvG) · [All three technologies](https://drive.google.com/file/d/1ibjXzcJoWedumnpEmzPoc-FuaQAA6J7k/view).

**APK.** [Exact emulator-tested owner build](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704355/artifacts/16175509365) · [Signature and Android measurements](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704355/artifacts/16175294820).

**BRAKI.** Physical handset testing and owner visual acceptance remain open. Native desktop GL emitted texture teardown diagnostics in the baseline and candidate replay jobs. [Technical report](../../../WINTER_3_0_TECHNICAL_REPORT.md)

**Regression.** Complete Godot suite PASS at [branch SHA](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080704380) and [PR check](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48080717267). The local sampled physical maps and both cross-version host roles matched.

**CONTENT_STATUS · READY_FOR_EDIT.** The full control gallery, the optical comparisons, replay and all 120 native portrait frames have verified Drive source copies. [STORY](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/devlog-134-winter3/docs/content-events/2026-12-08/task-134/2f79f5c1a5d1391746218fa1578b5d6fac3e3aef/v001/STORY.md) · [MANIFEST](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/devlog-134-winter3/docs/content-events/2026-12-08/task-134/2f79f5c1a5d1391746218fa1578b5d6fac3e3aef/v001/manifest.json)
