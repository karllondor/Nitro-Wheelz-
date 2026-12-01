# Task 01D · Image quality (render scale, anti-aliasing, clarity)

**MODEL / EFFORT:** Claude Sonnet 5.5, exact ID `claude-sonnet-5-5` (session record: configured and last-served model both `claude-sonnet-5-5`), effort `high`, Claude Code 2.1.333 in a cloud container. One agent, no subagents. Godot 4.7.2.stable.official.ed1daf0bf (the pinned build, downloaded from the official `godot-builds` release).
**BASE / BRANCH:** base `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a` (head of draft PR #83, unchanged when checked). Work branch `feat/v0164-task01d-image-quality` (tip = the PR head). Draft PR targets `fix/v0164-shadow-receivers`.
**OTHER OPEN PRs REVIEWED:** #83 (01B, base), #84 (coordinator Web QA: only `.github`, `tools/qa_*`, its handoff; no overlap), #15/#30/#32/#35/#36/#38 (old integration lines; no shared files). Astra's 01C branch did not exist yet; the patch was checked against the base only.

## Implemented (module) vs pending (production)

**Implemented and tested in this PR, not connected to the game:** `game/scripts/lighting/image_quality.gd` with the agreed contract (`settings`, `apply_profile`, `restore`, `describe`, plus `compute_scale`, `capabilities`, `probe_coverage_levels`). It only changes `Viewport.msaa_3d`, `scaling_3d_mode`, `scaling_3d_scale`; a test asserts its code contains no shadow/sun identifiers.
**Pending, coordinator:** apply `docs/dev/integration/task01d-image-quality-hook.patch` after reviewing Astra's `render_quality.gd`. Until then the shipped game behaves exactly as v0.1.63 (`render_quality.gd` still does its own viewport handling). **Not hardware-accepted:** nothing here ran on a phone, a GPU or a browser.

## Backend audit (requested vs observed, Godot 4.7.2 gl_compatibility, Mesa llvmpipe)

| Requested | Observed | Consequence |
| --- | --- | --- |
| MSAA 2x / 4x / 8x | all implemented; video memory 21.1 / 31.0 / **31.0** MB (no MSAA 11.3 MB): 8x is **silently clamped to 4x**. Edge coverage levels 5 for all three (llvmpipe rasterises one sample pattern) | 2x vs 4x vs 8x quality is **not distinguishable here**; the module reports requested samples and never claims the clamp did not happen |
| 3D scale 0.5 … 2.0, bilinear | works below and above 1.0; 2.0 allocates a larger buffer (31.0 vs 11.3 MB) | supersampling is real; 2.0 is the clean 2x2 box on a bilinear blit |
| FSR1 / FSR2 scaling | engine warning "only available when using Forward+"; property reads back as set; image unchanged | never set; request recorded under `fallbacks` |
| Screen-space FXAA | warning "Forward+ or Mobile only"; reads back as set; image unchanged | same |
| TAA | warning "Forward+ only"; reads back as set | same |

Setter readback therefore proves nothing for those modes; the module keeps its own record. The probes are `evidence/probes/*.txt` (1280x540 window, simple unshaded quad).

## Profile table (final, image-only; shadows untouched)

| Profile | MSAA | 3D resolution | Change from v0.1.63 |
| --- | --- | --- | --- |
| LOW | off | pixel budget: mobile 1.6 MP, web 1.2, desktop 2.1, web_mobile 1.2 | none |
| MEDIUM | off | budget: mobile 3.7, web 2.1, desktop native, web_mobile 1.2 | none |
| HIGH | 2x | **native on every platform** | web/mobile budgets (3.7 MP; web_mobile 1.2) removed |
| ULTRA | 4x | native on every platform. **Desktop builds only**: 2.0x supersample with 2x MSAA while the 3D buffer is at most 8.4 MP (windows up to about 1080p, any orientation); above that native 4x | desktop extra added; mobile and web unchanged (already native 4x) |
| AUTO (direct call) | as the resolved profile | desktop HIGH, mobile/web MEDIUM, web_mobile LOW, **with** the old AUTO budgets (HIGH on mobile/web 3.7 MP) | documented; `render_quality.gd` normally passes `resolved_id`, i.e. the explicit rows |

Sharpening: **not used** (`sharpen` is always 0.0, no shader). 1.5x supersampling: evaluated and **rejected** (below).

## Evidence (all software GL; `evidence/`)

Method: one real race process per track (Touge seed-1 Club loop, Fuji Speedway Short), shadow state fixed by the HIGH render-quality profile and never touched, physics/sway/clouds frozen, TOP-DOWN and CHASE, DAY and GOLDEN HOUR, tree shadows off. The only variable is msaa/scale. Reference = 16 sub-pixel-jittered frames at 2.0x with 4x MSAA, averaged (256 samples/pixel). Error is measured against it; the HUD corner is masked. Per-row numbers are in [matrix.csv](v0164-task01d-evidence/matrix.csv); raw manifests and metrics JSON in `evidence/data/`; 1:1 crop strips and labelled 4x zooms in `evidence/crops/` (car, wheels/gantry, kerbs, distant asphalt, barrier, parking paint, trees).

**Still images, mean over 8 views at 1280x720 (edge error = mean absolute grey error on reference-edge pixels, 0-255; lower is better):**

| Config | Edge error | Frame error | Edge sharpness vs ref | Median ms (software GL) |
| --- | --- | --- | --- | --- |
| baseline MEDIUM (no AA, native) | 12.01 | 1.290 | 1.116 | 132 |
| 0.75x, no AA (phone LOW-like) | 10.82 | 1.265 | 0.987 | 109 |
| baseline HIGH (2x MSAA) | 5.39 | 0.671 | 1.039 | 274 |
| baseline ULTRA (4x MSAA) = 8x | 5.39 | 0.671 | 1.039 | 274 / 269 |
| 2.0x, no MSAA | 6.40 | 0.704 | 1.054 | 245 |
| 1.5x + 4x MSAA | 3.81 | 0.485 | 1.020 | 437 |
| **2.0x + 2x MSAA (= new desktop ULTRA)** | **3.73** | **0.448** | 1.034 | 641 |

Reading: MSAA halves edge error vs no AA (1:1 crops: broken lane dashes and stair-stepped kerbs become continuous). HIGH, ULTRA and 8x are identical here, so no 2x/4x/8x claim is made. Supersampling without MSAA is worse than MSAA alone. 2.0x+MSAA gives about a further 30% lower edge error than HIGH; in the 1:1 crops thin distant dashes and barrier edges are slightly cleaner and flat paint is unchanged. This is a modest, real, not dramatic improvement. The final `iq-LOW/MEDIUM/HIGH/ULTRA` configs (`evidence/data/*final-iq-profiles*`) reproduce these rows exactly (iq-HIGH 0.599/5.68, iq-ULTRA 0.387/4.19 on Touge chase GOLDEN HOUR), with no fallbacks.

**Motion stability** (camera slides 0.25 px per frame for 16 frames, 480x270 crop around the car; `pop` = share of edge pixels jumping >48 grey levels between frames, `flicker` = mean second difference; lower is better). Two views only (Touge CHASE/GOLDEN, Fuji TOP-DOWN/DAY):

| Config | Touge chase pop / flicker | Fuji top pop / flicker |
| --- | --- | --- |
| MEDIUM (no AA) | 2.72 / 8.26 | 4.43 / 12.90 |
| HIGH | 3.22 / 5.59 | 2.87 / 4.31 |
| 1.5x + MSAA | 1.85 / 3.95 | 2.71 / **5.60** |
| 2.0x + 2x MSAA | 2.28 / 3.23 | 2.47 / 3.62 |

1.5x was rejected because its motion is not consistently better than HIGH (Fuji flicker is about 30% worse); 2.0x+MSAA is better than HIGH on both views and both metrics.

**Portrait 1080x2400 TOP-DOWN** (the owner's phone aspect; 2 views): edge error HIGH 4.55/4.92, no-AA 10.94/10.27, 1.5x 2.85/3.29, 2.0x+MSAA 3.16/3.58 (Touge/Fuji). At this size the new ULTRA is native 4x MSAA by budget (10.4 MP supersampled would exceed 8.4 MP), so the supersample rows here show the option, not the shipped ULTRA.

**Sharpening** ([data](v0164-task01d-evidence/data/sharpening-probe.txt)): offline unsharp mask at matched scale (0.75x, plus HIGH and MEDIUM), strengths 0.25-1.0, vs the reference. Frame and edge error rose at every strength (0.75x Touge edge error 10.55 -> 11.72 at 0.25 and 16.75 at 1.0) and overshoot (halo) pixels rose from 0 to 1-21%; on un-antialiased frames it amplified stair-steps (halo 13-44%). Not justified, so no pass or shader. Limitation: this is an offline emulation of a post-pass on the upscaled frame, not an in-engine shader.

**HUD stays native:** [hud-native-vs-3d-scale.png](v0164-task01d-evidence/hud-native-vs-3d-scale.png), same frame at 3D scale 1.0 and 0.5: button text identical and crisp, 3D visibly soft.

**Resize / orientation in a live race** (`evidence/data/manifest-resize-touge.json`): ULTRA desktop 1280x720 -> 2.0x (2560x1440 buffer, 2x MSAA); 540x1170 -> 2.0x; 1080x2400 -> native, 4x MSAA; 2400x1080 -> native, 4x; back to 1280x720 -> 2.0x. LOW with `platform=mobile`: 1.0 / 1.0 / 0.8 (864x1920) / 0.8 (1920x864) / 1.0. Output image always native size. Method note: Xvfb has no window manager, so `DisplayServer.window_set_size` did not update `Window.size`; the runner sets `Window.size`, which drives the same `size_changed` path. A real WM or device rotation is NOT RUN.

## Measured cost (software GL, NOT hardware)

Mesa llvmpipe (LLVM 20.1.2, 256-bit), OpenGL 4.5 core, Linux x86-64, 4 cores, 1280x720, 6 warm-up + 20 sampled frames, sequential runs. Draw calls and primitives are equal across configs (Touge chase 160 draw calls, Fuji top 85). Run-to-run noise: identical renders (HIGH/ULTRA/8x) differ by about 2% on the 8-view mean and up to about 10% on a single view.

| Config (median / p90 / p95 ms; video MB) | Touge chase GOLDEN | Fuji top DAY |
| --- | --- | --- |
| MEDIUM no AA | 130 / 152 / 152; 69 | 126 / 158 / 167; 79 |
| HIGH (2x) | 286 / 319 / 326; 83 | 238 / 274 / 286; 93 |
| 1.5x + MSAA | 487 / 590 / 618; 141 | 413 / 432 / 432; 151 |
| 2.0x + 2x MSAA (ULTRA desktop) | 726 / 774 / 808; 149 | 619 / 652 / 666; 156 |

So HIGH costs about 1.9-2.2x MEDIUM here (software MSAA resolve; real GPUs differ) and desktop ULTRA about 2.5x HIGH, with +65 MB video memory at 720p. Portrait 1080x2400 native HIGH: 415 / 548 ms median (Touge/Fuji). The module's ULTRA extra is explicit and optional by profile choice; it applies only on desktop builds and within the 8.4 MP budget. Mobile/web cost is unchanged for LOW/MEDIUM/ULTRA; HIGH on large phones and web now renders native (was 3.7 MP / 1.2 MP budgets): its Android/Web cost is **unmeasured**. The owner's phone shot shows about 28 fps / 29.6 ms with the diagnostics overlay on a profile reported as ULTRA; per-file profile assignment is uncertain and that is not a benchmark.

## Tests

| Check | Result |
| --- | --- |
| `task01d_image_quality_test` headless (CI mode) | **PASS** |
| same with display, Mesa llvmpipe (adds MSAA coverage probe and buffer-size checks) | **PASS** |
| existing `render_quality_test` on this branch | **PASS** |
| In a scratch checkout of the base **with the hook patch**: `render_quality_test`, `task01d_integration_test`, `task01d_image_quality_test`, `production_lighting_test` | **PASS** (4/4) |
| `task01d_integration_test` negative control on the unhooked branch | **FAIL as intended** ("hook applied") |
| `tools/check_project.py` | PASS (Godot/Android items NOT RUN there) |
| Android device, Xiaomi, RTX/real GPU, Web browser, Windows | **NOT RUN** |
| Owner's original HEVC recording (not accessible to this session) | **NOT RUN**; the contact sheet was inspected and does not replace motion validation |

The tests exercise behaviour: profile table and AUTO determinism; native HIGH/ULTRA at 3200x1440 on every platform; budget scales; supersample limits (720p/1080p yes, 1440p/4K/portrait no, mobile/web never); FSR/FXAA/TAA requests reported and never applied; override clamps; restore returns the pre-first-apply state and a second cycle remembers the new state; resize hook (landscape 2400x1080 and portrait 1080x2400 give the same decision, shrinking removes it, restore disconnects it); 200 apply/restore cycles with no object/resource/node growth after warm-up (the first cycle allocates one engine object once); sun properties unchanged; a real race scene. The tests found and I fixed one real bug (the applied scale overwrote the remembered original under the same key, so restore was wrong).

## Files

New: `game/scripts/lighting/image_quality.gd` (+ `.uid`); `game/tests/task01d_image_quality_test.gd`, `game/tests/task01d_capture.gd` (+ `.uid`); `tools/task01d_metrics.py`, `tools/task01d_sharpen_probe.py`; this handoff; `docs/dev/handoffs/v0164-task01d-evidence/`; `docs/dev/integration/task01d-image-quality-hook.patch`. **Not touched:** `render_quality.gd`, `race_environment.gd`, other tests/captures, UI/runtime scripts, project settings, workflows, version, CHANGELOG/HANDOFF/QA matrix, WORK_STATE.

## Integration patch (coordinator)

`git apply --check` passes on this branch (the three files it touches are identical to the base). It changes `render_quality.gd` only in `apply_global` (viewport part -> `IQ.apply_profile(viewport, int(s.resolved_id), str(s.platform))`, then `s.msaa`, `s.pixel_budget`, `s.render_scale` and `s.image` follow what was applied), `restore_viewport` (-> `IQ.restore`), `describe` (adds `image`; `render_scale`, `render_3d_px`, `msaa_3d` unchanged) and removes the now-unused `_viewport_defaults`/`_remember_viewport`. `race_environment.gd` is unchanged. Shadow diagnostics are not touched. It also (a) **changes one existing assertion** in `render_quality_test.gd`: a web HIGH profile at 2880x1800 used to be asserted as downscaled; it is now native by design, and MEDIUM keeps the downscale assertion; (b) adds `task01d_integration_test.gd`, which enters real races on HIGH/ULTRA/LOW and a legacy option, checks the diagnostics and that leaving the race restores the window with no direct module call.
After applying: add `task01d_image_quality_test` and `task01d_integration_test` to the spec list in `tools/run_godot_checks.sh` (coordinator-owned, not edited here), let Godot generate the `.uid` for the integration test, and re-run `render_quality_test`. If Astra changed `apply_global`'s viewport block, merge by hand: only the lines that set `msaa_3d`/`scaling_3d_*` and the restore function are affected. The AUTO frame-time governor calls `apply_global` again with the stepped profile; that path is supported (the original is remembered once) but was **not exercised** under real frame pressure.

## Reproduction

```sh
# Stills (software GL needs a display)
OUT_DIR=/abs/out TRACK=touge CAMS=chase,top PRESETS="DAY,GOLDEN HOUR" BENCH_FRAMES=6 BENCH_WARMUP=3 \
CONFIGS="base-MEDIUM;base-HIGH;base-ULTRA;m8:msaa=3,scale=1;ss15:msaa=2,scale=1.5;ss2:msaa=0,scale=2;ss2m2:msaa=1,scale=2;s075:msaa=0,scale=0.75" \
XDG_DATA_HOME=/abs/xdg xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
  --resolution 1280x720 --audio-driver Dummy --script res://tests/task01d_capture.gd      # TRACK=fuji for Fuji
# Motion + cost: add MOTION=1 BENCH_FRAMES=20 BENCH_WARMUP=6, CAMS=chase PRESETS="GOLDEN HOUR" (Touge) / CAMS=top PRESETS=DAY (Fuji)
# Portrait: xvfb screen and --resolution 1080x2400, CAMS=top, MOTION=0
# HUD native + live resize: add HUD=1 RESIZE=1 (xvfb screen large enough for 2400x2400)
python3 -I tools/task01d_metrics.py /abs/out touge
python3 -I tools/task01d_metrics.py /abs/out touge --crops evidence/specs/crops-landscape-touge.json --evidence /abs/crops --only base-MEDIUM,base-HIGH,ss15,ss2m2
python3 -I tools/task01d_sharpen_probe.py /abs/out touge s075 base-HIGH base-MEDIUM
# Tests
godot --headless --audio-driver Dummy --path game --script res://tests/task01d_image_quality_test.gd
```

## Owner QA evidence (v0.1.63, commit f019c4b)

Inspected: the stills and the contact sheet. They are portrait, 691x1536 WebP (aspect matches a 1080x2400 phone scaled by 0.64; I infer only the aspect, not the device resolution or profile). The per-file profile assignment is unresolved and I did not infer profile, resolution or tree shadows from filenames. What changed my work: portrait phone top-down is the primary view, so I measured 1080x2400; one image shows about 28 fps with the diagnostics overlay on, so I added **no** supersampling on mobile or web and kept their ULTRA cost unchanged; the fine detail visible is kerb stripes, tyre marks and barrier text, which I included in crops. The stepped vehicle shadows are 01C's and were not addressed. The Drift It still was a reference only. The recording was inaccessible, so motion on the device is **NOT RUN**; my motion numbers come from my own sequences.

## Limits and blockers

- Everything measured is software GL (llvmpipe): no claim about Xiaomi, RTX or browser frame rates; 2x vs 4x MSAA could not be told apart.
- The reference and error metrics are my own; they favour smooth edges and are not a perceptual study. The motion test covers two views at a quarter-pixel step.
- HIGH is now native on web and large phones: Android/Web cost **unmeasured**; web_mobile AUTO is unaffected (it resolves LOW).
- No real window-manager resize, device rotation, Android or Web run.
- `render_quality.gd`'s `PROFILES.msaa/budget` and `render_scale()` become unused data after the hook (left for Astra/coordinator to tidy).

## Next safe action

1. Review Astra's `render_quality.gd`, apply the patch (`git apply --3way docs/dev/integration/task01d-image-quality-hook.patch`), run the four tests above and the specs list change.
2. Android/Web/desktop-GPU acceptance with `NITRO_RENDER` output (it now includes `image`): compare HIGH and ULTRA on the owner's phone at its real resolution, and measure HIGH's native cost on a 3200x1440-class phone before release.
3. If the owner wants a visible HIGH vs ULTRA difference on phones, that is a separate cost decision (this PR deliberately leaves phone ULTRA cost unchanged).
