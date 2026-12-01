# UI/UX 2.0 — Task 01 owner visual polish (2026-12-01)

Target v0.1.65; PR #95; verified prior code 9472ed0; delivered head 0b37199450201af9687596dce07bc711dbb2813b. Continue on the current task branch after fetching the latest HEAD. Claude Opus 5.5 High, no subagents. This document records owner decisions and acceptance criteria; it does not authorize merging or publishing a build.

## 1. Primary buttons — APPROVED
Dark orange fill around #B34D00, bright orange #FF8200 border/accent, automotive gradient, restrained edge glow, Ice White #F8F9FC text. Verify actual worst-case background contrast under the text >=4.5:1 for normal text, with focus, pressed, selected, disabled states independently distinguishable. Preserve native hit targets. More strongly slanted/angular silhouettes like the approved reference, not flat rectangular buttons.

## 2. Hero direction — APPROVED
Use an underground night motorsport garage, purple accent lighting, Nitro Wheelz flags/branding, wet asphalt with light reflections, subtle smoke and tyre marks. Keep actual approved in-game car models (selected vehicle, actual paint/wheel choices). The generated red Lada scene is a visual direction reference, not a replacement vehicle or game screenshot. The generated empty garage background is approved for use as the backdrop: no baked car or vehicle reflection; environmental reflections remain. Layer actual vehicle and its corresponding restrained contact shadow/reflection separately with matching perspective and lighting. Do not use the car-containing concept as the functional background; no baked UI. Desktop and portrait crop/layout must keep the car visible and buttons readable. Prefer static/cached artwork and existing efficient preview. Use official branding assets when compositing; generated lettering is not authoritative. No production renderer or car asset changes.

Expected transfer directory (binary files are pending transfer from owner's workstation; do not mistake this note for uploaded images):
`docs/dev/handoffs/evidence/ui-v2/task-01/owner-review-20261201/`
- art/garage-background.png (approved empty plate)
- art/garage-hero-direction.png (concept with red Lada)
- screenshots/01-main-desktop.webp
- screenshots/02-main-phone.webp
- screenshots/03-track-select-crop.webp
- screenshots/04-track-select-comparison.webp
- screenshots/05-pause-crop.webp
- screenshots/06-settings-crop.webp
- SHA256SUMS.txt

The existing repository comparisons are available now in [comparisons](evidence/ui-v2/task-01/comparisons/), including A1_main_desktop.jpg, A2_main_phone.jpg, B1_track_select_desktop.jpg. Owner screenshots include cropped excerpts; do not infer viewport dimensions or claim actual clipping of a full screen from an excerpt alone. Reproduce in full runtime.

## 3. Layout and typography — FIX NOW
Owner reports clipped buttons across screens, insufficient breathing room and insufficient slant. Audit every Task 01 screen, not just 800x600. Inspect parent Control/ScrollContainer clipping, custom style/draw extents, container minimum sizes and margins, focus/glow outline extents, safe-area padding, and text ellipsis. These are candidate causes, not confirmed diagnoses. Increase external padding and internal spacing; strengthen the angled silhouette while keeping the entire face, icon, label and outline within the viewport/visible scroll area. Use responsive width/height, accessible touch targets, wrapping or intentional information prioritization for secondary card text; no shrinking into illegibility. Preserve functional hit rectangles and scroll behavior. Verify normal layouts at 800x600, 1280x720, 1920x1080, ultrawide and portrait 720x1280/1080x1920/1080x2400, including simulated safe areas. Mobile is PORTRAIT ONLY. No mobile landscape.

## 4. Track Select, Pause, Settings, Results
Owner highlights the difference between the cinematic track-selection mockup and current outline-only cards. Improve atmosphere and actual track previews (real in-game track renders/cached imagery), retain compiled track outlines and real stats, do not invent tracks/features. Review pause/settings spacing and angled buttons as part of the same theme. Results must be recomposed closer to approved PC AND portrait mobile references, with cinematic hero, clear score hierarchy and functional actions. Keep real lap stats, scores, records and three-star rules; no fictional currency/XP/rewards. Existing tests must protect functional contracts, not freeze the old visual layout.

## 5. Car presentation — investigate overexposure
Owner observes cars appear too bright/overexposed in the current UI. Reproduce on actual hero art and garage preview using same selected vehicles/materials. Inspect local studio lighting, exposure/tonemapping where supported, light energy, environment ambient/reflection, material response, color-space/import and compositing. These are hypotheses, not proven causes. Correct UI-specific art/preview lighting with balanced highlights and preserved red paint texture, body contours, wheel detail and toy/die-cast identity. Avoid global brightness changes or material edits to approved models; gameplay lighting/renderer remains protected. Provide before/after runtime evidence for representative cars.

## 6. Missing original references
Current design/ui-ux-v2 at 3bb0b2489510d9f46dc1ce192c193d48ff539cce has 15/32 PNGs. Missing nine original references:
- references/pc-main.png, pc-garage.png, pc-track-select.png, pc-chase-hud.png, pc-results.png
- references/mobile-main-portrait.png, mobile-garage-portrait.png, mobile-chase-hud-portrait.png, mobile-results-portrait.png

Missing all eight Sprint 01 PNGs:
- sprint-01/01-pc-pause.png, 02-mobile-pause.png, 03-pc-settings.png, 04-mobile-settings.png
- sprint-01/05-pc-loading.png, 06-mobile-loading.png, 07-pc-profile.png, 08-mobile-profile.png

They are in the existing Nitro-Wheelz-UI-UX-2.0-assets.zip; prepared and verified locally according to the previous handoff. Import exact originals to design/ui-ux-v2 using the normal permission approval mechanism; do not bypass permissions. Verify SHA-256 against transfer manifest, preserve existing files, confirm actual remote paths. All 8 Sprint 02, all 6 Sprint 03 and mobile-track-select-portrait.png already present. Owner asks what is missing; this is the exact list. Do not regenerate them.

## 7. QA and delivery
Physical two-device Ready Room test deferred until Task 04, after owner-authorized APK is available. Do not claim physical Android QA. Complete this polish on Task 01 only, capture full screenshots and comparisons of modified screens from normal game, verify all navigation and relevant regression/CI on final code SHA. Preserve HUD/touch/handbrake, driving, scoring, saves, networking, renderer, identity/version. Commit implementation and evidence. Keep PR #95 draft until owner acceptance; no merge to QA/main, APK publication, or version stamp. Record deviations/blockers honestly.
