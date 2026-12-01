# v0.1.64 Rendering Integration QA candidate

Status: not yet verified or released. Source: PRs #83, #84, #85, #86 and #88; independent experiment #87 reviewed, not merged into game runtime. Model GPT-6.2.

Policy: Opus 4K HIGH and 8K requested ULTRA, with Astra's measured-allocation gate. Unqualified devices stay at or below 4096. Old standalone qualification files are deliberately invalidated; do not assume 8K is active on the owner's device. New schema 2 and policy camera-aware-native-v0164 require a new measurement. No automatic 16K or supersampling. Native explicit HIGH/ULTRA use native resolution with MSAA; AUTO and browser preserve their existing pixel budgets. Legacy options and viewport restoration retained. Shadow fit follows camera and course extent. Web remains a secondary compatibility target, not the limit for future native rendering.

Current checks must pass on the combined commit. Android device QA and native GPU measurement are not yet performed. QA only, do not publish main/stable. Preserve the v0.1.63 signing identity, versionCode 63 -> 64, and verify saved data upgrade using the prior verified APK digest in channels.env.

Renderer Lab follow-up #89: use exact owner-provided Industrial Drift Park and Harbor Drift references. Compare Compatibility, Mobile/Vulkan and Forward+ on the same scene with GPU timings, visual artifacts, heat and memory. Do not port renderer wholesale before results.
