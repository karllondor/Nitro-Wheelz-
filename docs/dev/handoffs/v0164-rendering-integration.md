# v0.1.64 Rendering Integration QA candidate

Status: not yet verified or released. Source: PRs #83, #84, #85, #86 and #88; independent experiment #87 reviewed, not merged into game runtime. Model GPT-6.2.

Policy: Opus 4K HIGH and 8K requested ULTRA, with Astra's measured-allocation gate. Unqualified devices stay at or below 4096. Old standalone qualification files are deliberately invalidated; do not assume 8K is active on the owner's device. New schema 2 and policy camera-aware-native-v0164 require a new measurement. No automatic 16K or supersampling. Native explicit HIGH/ULTRA use native resolution with MSAA; AUTO and browser preserve their existing pixel budgets. Legacy options and viewport restoration retained. Shadow fit follows camera and course extent. Web remains a secondary compatibility target, not the limit for future native rendering.

Current checks must pass on the combined commit. Android device QA and native GPU measurement are not yet performed. QA only, do not publish main/stable. Preserve the v0.1.63 signing identity, versionCode 63 -> 64, and verify saved data upgrade using the prior verified APK digest in channels.env.

Renderer Lab follow-up #89: use exact owner-provided Industrial Drift Park and Harbor Drift references. Compare Compatibility, Mobile/Vulkan and Forward+ on the same scene with GPU timings, visual artifacts, heat and memory. Do not port renderer wholesale before results.

## Continuation — original 01B–01G scope restored

The first combined PR run at c6a8c025 passed all five workflows except Godot PR runtime regression. The Godot push run passed at the same head. The PR failure was the final two-process Park collision round: the peer printed PASS with exit 0, but the dummy renderer logged a leaked texture RID. Retain the strict error detector. Avoid unnecessary headless Window allocation in viewport limit query, release per-race mip-cache ownership at scene exit; this addresses plausible lifecycle causes, not a proven diagnosis. Re-run exact new head. Independent test cases now cover all five guarded LAB modes, saved AUTO recovery, requested vs submitted state and restoration. 16384 is an explicit desktop experiment, not a default; mobile requires real matching qualification. Supersampling is a separate one-race A/B. All trials use the same ULTRA lighting and MSAA 2x. Also change the four frequent pause actions to one press, retain destructive saved-track checks and verify actual arrivals in Web/Linux.

Remaining deliverables: 01E measurable performance optimisation; 01F controlled visual polish; 01G integrate and run native/Web checks, signed QA update over v0.1.63, owner visual and hardware tests. Do not claim sprint closure until those are complete. Renderer Lab #89 starts only after this sprint baseline is accepted.
