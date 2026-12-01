# Final design review — 22 screen concepts + 10 original references
Status: visual approval required. All three sprint designs exist as 22 separate PNGs; 14 (S02+S03) are in design branch with six new S03 and one recovered reference added by this commit. Remaining 8 S01 PNGs and 9 original refs are preserved in local transfer package; connector could not retrieve their blob IDs (404). No placeholders. Recovered tenth original mobile track-select is a portrait reference only, not approved landscape layout. Verify exact original hashes before upload. This review uses existing screen index, S01/S02 review records and locally available design images; no fresh Godot execution.
Consistency audit:
| Area | Finding | Required correction |
|---|---|---|
| Brand | ImageGen crown variants inconsistent; S02 uses original icon | immutable actual logo, unified lockup, no generated logo |
| Colour | purple/orange/gold generally shared; some overglow | semantic tokens; separate scoring palette, restrained effects |
| Typography | S01/S03 cinematic lettering vs S02 default Exo outlines; missing colon glyph | runtime Exo weights, tabular numeric formatting and real colon |
| Icons/buttons | varying corner angles, icon sizes, spacing | native component inventory, consistent focus/disabled states |
| Navigation | initial portrait mobile main/garage/track select/chase/results are style only | adapt five to landscape, unify routes and Back |
| Focus/touch | static images cannot prove accessible targets | 48dp physical targets, safe insets, modal focus and touch tests |
| Pause | PC omits camera/ghost; mobile missing lights and contextual edit; global ghost unverified | exact actual options, disable unsupported, correct restart/leave confirmation |
| Settings | corrected S01 graphics values, proposed tabs not all implemented | retain ten real choices and config separation, no TAA/fake settings |
| HUD | S02 enlarged old QA capture, sample telemetry and 5 stars; transition text illustrative | high-res real capture, true event +0.25x, 3 live stars until migration, no gear/RPM until bound |
| Handbrake | signature preserved in S02 visual/spec | original NW mask, 6% visual movement, fixed target, no new gesture |
| Multiplayer | PC sample missing ready toggle/cycle arrows; mobile guest read-only | preserve real host/guest, IP and port, no room codes |
| My Tracks | sample map outlines schematic | compile real geometry, editor save context, protected ownership and trash |
| Tuning | original AI renders mislabeled implemented and invented gain/ratio; corrected final concept | all parts future, reference values and unknown ratio, no active Apply |
| Livery | generated car body/decals not current GLB; future tools | real preset palette, actual GLB, disable layers, preserve autosave |
| Track Builder | original user images have red nodes with green valid and active drive | corrected final PNG invalid sample, disable invalid actions; actual validator authoritative; no fake bridge slider |
| Graphics | cinematic assets are not live Godot rendering | separate controlled graphics lab, no engine migration implied |
| Loading/performance | static artwork preferred; no permanent bar | lightweight native controls, one preview viewport, cache, QA |
Approval gates: resolve visuals and missing binaries, choose exact logo/typography, verify landscape on phone, approve feature matrix, separately authorize implementation. No release/merge. 
