# Owner Android visual QA — v0.1.59 — 29 November 2026
Refs #48, #46, PR #77 and #78. QA baseline 3dd341edce40f04fd1946c4c188e79fc9df7330a; QA run 46211520605 completed successfully. Owner reports real phone tests on Touge Circuit / Pro Event. Test version v0.1.59 is conversation context; the recordings themselves do not display app version. No main promotion, no final visual acceptance.

## Results
- SOFT + 4096 in both runs. Video 1 tree sun shadows OFF; video 2 ON. Owner prefers ON: notably more three-dimensional scenery; no perceived stutter or slowdown in either run.
- Tree shadows ON produce long, coherent cast shadows over pavement, zones and terrain; OFF looks flatter. Car shadow is markedly improved but residual comb/stripe edges persist, especially near zone transitions and barriers. Barrier shadows also retain banding. Trees are not proven to cause the remaining artefacts.
- New/revealed transverse/radial road and drift-zone lines look like segment/triangle joins. NIGHT recording shows pronounced dark lines across headlight-lit road and coloured paint, as if illumination is lost along joins. Example: screenshot 1000078382, repeated narrow stripes across pink zone; 1000078384, beam interrupted by dark transverse lines. Daytime screenshot 1000078371 and 1000078355 also show lines. Owner suspects the previous slope-normal/headlight cutoff fix, which changed from flat UP to per-face normals. This is a plausible regression hypothesis, NOT established root cause. Distinguish geometry gaps, z-fighting/overlap, vertex/face normal discontinuity and shader response, shadow acne/aliasing. Night sun shadows are disabled; do not assume all lines are directional shadow-map artefacts.
- Preserve verified improvements: zones receive light and shadows, coherent tree shadows, SOFT + 4096, existing car physics, scoring, camera motion and appearance. Overall visual QA PARTIAL PASS; #48 and #46 remain open. Performance subjective PASS on owner's phone only.

## Performance: manual readings from real in-game TOUCH DIAGNOSTICS
| Video / time from file start | Trees | Camera | FPS | Frame ms | Physics ms | Draw calls |
|---|---|---|---:|---:|---:|---:|
| 1000078373 00:03 | OFF | top-down | 41 | 22.2 | 2.9 | 474 |
| 1000078373 00:28 | OFF | chase | 35 | 28.5 | 3.6 | 428 |
| 1000078373 00:53 | OFF | chase | 30 | 29.4 | 7.7 | 466 |
| 1000078374 00:03 | ON | top-down | 39 | 27.3 | 2.8 | 536 |
| 1000078374 00:28 | ON | top-down | 35 | 24.0 | 6.0 | 449 |
| 1000078374 00:53 | ON | chase | 34 | 27.6 | 8.2 | 484 |

See [overlay crops](fps-samples.jpg). The 00:28 ON sample is **top-down**, correcting earlier chat table. Different driving lines, speed, camera, locations, workload and timing; not a controlled benchmark. Six isolated samples only; no average/minimum/1% low across entire runs. OFF observed 30–41 FPS, ON 34–39 FPS. Near start top-down samples differ by 2 FPS and 62 draw calls, but not identical views. Screen recorder may affect game performance. No demonstrated precise FPS cost or guarantee on other devices. Owner perceives smoothness.
Screen recording metadata: 1080x2400; video1 73.428 s/1780 frames; video2 66.845 s/1621 frames; video3 39.130 s/948 frames. Encoded ~24.2 FPS is **not** game FPS.

## Evidence
Owner screenshots (original uploaded image bytes, WebP encoding): [Golden Hour top-down](owner-golden-topdown.webp), [8372](1000078372.webp), [8371](1000078371.webp), [8355](1000078355.webp), [Night](owner-night-topdown.webp), [8384](1000078384.webp), [8382](1000078382.webp). Night timestamp screenshot and 8384 are byte-identical aliases.
Extracted video stills: [OFF 3s top-down](video-1-t03-trees-off.jpg), [ON 3s top-down](video-2-t03-trees-on.jpg), [OFF 28s chase](video-1-t28-chase.jpg), [ON 28s top-down](video-2-t28-topdown.jpg), [Night 15s](video-3-t15-night.jpg).
Contact sheets (sampled every ~8s for videos 1/2 and ~6s for video 3; sampling offset may differ): [OFF](video-1-contact-sheet.jpg), [ON](video-2-contact-sheet.jpg), [Night](video-3-contact-sheet.jpg). All are actual frame extracts, not generated illustrations. Full source MP4s remain in owner chat. These images are QA documentation only, not game assets.

## Next implementation scope — v0.1.60/code60
Fresh branch from latest verified qa-channel; new PR into qa-channel. Diagnose regression by comparing pre/post slope-normal code (PR #77 follow-up 85db868 and integrated v0.1.58/59); compare stationary identical road/paint sections at day/Golden Hour/Night, with sun OFF and headlamps ON, real normals vs continuous smoothed/interpolated terrain normals, and isolate shader incidence cutoff. Check mesh joins/overlap/gaps, normal continuity, material/vertex normals and depth precision; do not simply revert correct slope lighting or change scoring geometry. Fix confirmed seam cause first. Separately inspect remaining car/barrier directional-shadow combs (caster vs receiver, bias/normal bias, depth precision, contact shadow, cascades/filter); do not conflate with road seams. Retain SOFT + 4096 and both tree options; owner prefers ON, but leave global default decision for approval after controlled performance. Verify both cameras on Touge/Testandori, shadow shape, zones, headlight reach uphill, no new visible seams, no performance regression. Keep narrow scope, no renderer migration, no sky redesign, no new features, no main/STABLE. Report exact changes, comparisons, tests and limitations; provide one QA candidate only after review. Update version fields consistently to 0.1.60/60; current QA delivery metadata must point to actual v0.1.59 APK with verified SHA256 (not ZIP digest). No secrets changes. No extra Claude analysis if already evidenced. Phone acceptance pending.
