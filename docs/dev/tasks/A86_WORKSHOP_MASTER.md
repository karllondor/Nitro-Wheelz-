# A86 WORKSHOP | KITSUNE, KAIJU, WHEEL FACTORY 2.0 AND LIVE ENGINE SYNTH 2.0

MODEL: Claude Opus, High effort. NO SUBAGENTS.
ROLE: Senior Blender Python / automotive asset engineer, Godot vehicle engineer, procedural DSP engineer, QA lead.
Owner has authorized the following design and tuning targets. Implement one coordinated task, in the order below. Keep work independently reviewable by committing at each gate. Do not wait for intermediate approvals; continue to the next gate when its technical checks pass. Do not auto-merge or publish a release.

## 0. Baseline and source assets

Repository: https://github.com/karllondor/Nitro-Wheelz-
Working branch: feat/a86-workshop-engine-synth-v2
Verified QA base on 2026-12-05: qa-channel @ 84637c852740b5c3f50bee6a7d788e3371ace203 (v0.1.66).
Fetch current refs, inspect coordination docs, AGENTS.md if present, other agents' active work, and the current QA head. If QA has moved, reconcile and document the exact base before changes. Preserve existing changes, approved driving behavior, portrait mobile controls, editors, track system, signed upgrade identity and audio lifecycle. No unrelated redesign. Use local pinned Godot and Blender/bpy versions.

Original input files are in the owner's local A86_WORKSHOP_INPUTS ZIP, not in this Git branch. Locate extracted files using A86_WORKSHOP_ASSETS or ask the owner only if they cannot be found. Verify SHA-256 before processing. The task can begin with wheel and audio code inspection even if inputs are not yet available, but never fabricate asset results.

| File | Purpose | Triangles | Bytes | SHA-256 |
| --- | --- | ---: | ---: | --- |
| kitsune_source.glb | white/black, red tri-spoke, closed pop-ups | 499578 | 52329188 | 747b36e6c76b75b28853945e7bac2e60e626217b60ffde1b0c69355a6bbc35ae |
| kaiju_source.glb | grey, turquoise mesh, fixed yellow lamps | 1497408 | 94788188 | 00a9de8ff4aad41aa78d8f1edd18c26da5320d10b147c20c36ada9ef285b46a4 |
| wheel_highpoly_source.glb | latest 1.5M five-spoke wheel, tyre reference | 1499132 | 78846916 | 4908bfc586e945e3043779e7ca1518841f1241b0b7d0bf386ea66948227d7089 |

Each GLB has one fused mesh, one material, three embedded 4096x4096 PBR textures. The latest wheel has 910938 raw vertices; after positional seam welding at 1e-6 source units: 749526 vertices, one connected component. The generated rear/tread is imperfect. Its sidewall/profile and front are the reference, not a perfect CAD object. Do not use the rejected 50K wheel. Do not modify the source files. Asset provenance is recorded; keep unconfirmed third-party audio out of the public repo; no commercial release authorization is implied by this workshop task.

## 1. WHEEL FACTORY 2.0 (FIRST, REQUIRED GATE)

Inspect tools/car_factory/README.md, blender/build_wheels.py, blender/nwcf.py, reports/wheels_build_report.json, game/assets/cars/wheels/wheels.json, game/scripts/vehicles/glb_car.gd, car_cosmetics.gd, catalog and existing wheel tests. Existing wheel assets are visually rejected by owner. Preserve API/IDs/legacy fallback as needed, not their geometry or aesthetic.

Use the new high-poly wheel to measure cross-section, bead/rim boundary, shoulder rounding, sidewall bulge, outer diameter and width. Inspect in true orthographic front, rear, side and three-quarter views. Separate tyre region using geometry/UV/color and radial cross sections; do not assume Separate by Loose Parts will work. Recover a robust radial profile from clean regions, reject malformed tread sections and rebuild a periodic, closed, mathematically symmetric tyre. Use source tyre details where clean: transfer/bake suitable tread/sidewall relief onto new UVs; reconstruct or author a seamless procedural tread where source is distorted. No baked studio reflections or lettering. Physical tyre sizing: rim bead diameter in inches, section width, aspect ratio, measured rolling radius and width. Do not simply shrink the original mesh or decimate 1.5M tris blindly.

Separate reusable tyre, barrel, face/spokes, polished lip, centre cap/lugs, rotor and non-rotating caliper in authoring model. Correct tire/rim fit, hub origin, radial symmetry, offset/ET, concavity, step lip and bolt circle. Match existing runtime conventions: axle +X, outer face +X, metre units, wheels attached at wheel_FL/FR/RL/RR; caliper belongs to steering upright, not spinning mesh. Preserve wheel swap functionality. Allow optimized merging/atlasing for game runtime, not loss of source modularity.

Build three designs:
- TRI-03 Crimson: white KITSUNE's deep-dish red 3-spoke, exact 120-degree repetition, authentic rounded/beveled spoke form, four-lug hub.
- MESH Cyan: KAIJU's vivid saturated turquoise cross-laced mesh face and polished deep step lip, actual open lace geometry and exact periodic repetition, four-lug hub or documented chosen conversion.
- FIVE-05: new source wheel's five-spoke look, correct 72-degree repetition, match source bolt pattern (five visible lugs), polished lip and black/silver variants if useful.
No new AI generations. Do not substitute a generic wheel. Keep tread detail from the high-poly reference when it is clean; fix the rear by construction. No requirement to preserve malformed AI spokes.

Build independently controllable quality: garage/detail high-quality LOD plus race LOD0 target ~3000 tris per complete rotating wheel, lower LODs for distance. Increase angular segments and bevel/normal quality as required for smooth close-up silhouettes; prove by measured comparison, not arbitrary polygon ceiling. Budget separately for brake rotor/caliper and runtime draw calls. Avoid visible facet edges, jagged spokes, distorted circular openings or painted-on brake details. Provide clear actual Blender and Godot renders, close-up rotating wheel test, wheel fit/no intersections/ground contact, repeated identical builds, topology and per-LOD budgets. First commit only this stage; do not integrate the cars before wheel gate passes.

## 2. A86 CARS (SECOND)

Working display names KITSUNE and KAIJU, common fictional family A86, stable IDs a86_kitsune and a86_kaiju. Keep names configurable; no real manufacturer badges or logos. Owner may later decide whether the UI appends A86. Separate mechanical cars, NOT cosmetics of one car. Do not build a third stock car in this task.

Extend tools/car_factory/blender/import_ai_car.py and current Car Factory, not another parallel system. Preserve the approved reference silhouette, roofline, glass, wheelbase, hood, wing, splitter, diffuser and distinctive widebody; avoid generic replacement/reconstruction. Reference images in ZIP are AI concepts, sometimes inconsistent: use source GLB as geometry starting point, correct against reliable landmarks, report discrepancies instead of forcing all inconsistent views to agree. Start with nominal AE86 chassis wheelbase 2.400 m; verify dimensions and modified overall width/length from the actual asset and reference. Preserve proportions; no arbitrary non-uniform bounding box stretch. Document all model dimensions including aero, track and hub height, orientation, steering clearance, collision envelope. Remove fused wheels using controlled cutters/retopo, clean arch openings, fill underside/wells as appropriate. Fix gross distortion, wing supports, headlights, mirrors, glass, false text and jagged panels. Keep source high-poly and reusable deterministic scripts; make optimized game body with 3 material conventions NW_Paint/NW_Atlas/NW_Glass, or explicitly justified compatible extension. Independent paint, glass, metal, rubber and controllable light regions. Rebuild clean PBR materials: no baked reflections, no photo lighting, logos or gibberish; paint change in garage must work. Use geometry and normal maps appropriately. A target of ~42000 tris for full car including four race wheels, with evidence-based exceptions and lower LODs. Garage high-quality variant where useful. Maintain existing runtime budgets and mobile performance.

KITSUNE: panda white/black, red TRI-03, closed pop-up geometry as base; owner explicitly requires WHITE xenon-style main headlamps, not yellow. Implement a genuine independent main light region; if feasible, functional separate left/right pop-up housings with correct hinge pivots, closed while off, open when headlights enabled. If current source cannot support reliable articulation, preserve silhouette, implement correct light behavior and document remaining limitation, never fake emission through an opaque cover. Fog lamps yellow as prior accepted proposal, independent from main xenon lights. Classic rear lamp arrangement (red tail/brake, amber indicator, white reverse). Independent main, high beam if supported, rear/brake/reverse/indicators and fog emission plus mobile-safe illumination. Do not make both cars use the same lighting preset.

KAIJU: cool light primer/Nardo-style grey, black aero/hood, vivid cyan mesh with polished lip. Smooth integrated widebody rather than added bolt-on rivets. Fixed low-profile yellow headlamps in the original pop-up zone, not generic modern angular headlamps, and yellow lower fog lamps. Modern rear dual horizontal RED LED strips, correct AI's orange rear. Independent tail/brake, indicator and reverse regions; left-side exhaust and appropriate afterfire. Do not replace with pop-ups.

Owner approved tuning targets (PS = metric horsepower, NOT wheel hp). Published engine architecture is separate from chosen game calibration; mass, tuning torque, revs, boost and gear ratios are estimates/targets, not measured dyno data.

| Parameter | KITSUNE | KAIJU |
| --- | --- | --- |
| engine | 3S-GE BEAMS Blacktop turbo | 1UZ-FE turbo |
| displacement | 1998 cc | 3969 cc |
| layout | I4 DOHC 16V | 90-degree crossplane V8 DOHC 32V |
| bore x stroke | 86 x 86 mm | 87.5 x 82.5 mm |
| firing order | 1-3-4-2 | 1-8-4-3-6-5-7-2 |
| peak output | 420 PS @ 7800 rpm | 650 PS @ 6800 rpm |
| peak torque | 480 Nm | 780 Nm |
| idle / limiter | 1000 / 8500 rpm | 900 / 7400 rpm |
| nominal boost gauge | 1.2 bar | 1.2 bar |
| mass | 1050 kg | 1150 kg |
| power-to-weight | 400 PS/t | 565.2 PS/t |
| drivetrain | RWD, 2-way LSD | RWD, competition 2-way LSD |
| gearbox | 6-speed sequential, game shifts | 6-speed sequential, game shifts |
| front tyre | 225/45 R16 | 235/45 R16 |
| rear tyre | 245/40 R16 | 265/40 R17 |

KITSUNE torque_table = [[1000,110],[2000,155],[3000,260],[3500,390],[4000,460],[4500,480],[5500,460],[6000,445],[6500,430],[6800,418],[7100,398],[7400,391],[7800,378],[8500,330]]
KAIJU torque_table = [[900,240],[1000,260],[2000,350],[3000,500],[3500,680],[4000,760],[4500,780],[5500,750],[6000,720],[6500,700],[6800,671],[7100,640],[7400,600]]

Validate sampled/interpolated peak PS = Nm * RPM * 2*pi/60 / 735.49875. Note tolerances/rounding, avoid overclaiming. Use existing game/cars profile schema and real_power.gd. Establish gearing and acceleration with current project calibration, coherent audio RPM / gears; no arbitrary 0-100 or top speed. Existing ARCADE_PLUS and REAL_POWER_TEST semantics preserved. KITSUNE agile and precise; KAIJU violent torque/power, heavier, more throttle-sensitive and harder to recover, not universally superior. Preserve other cars' accepted physics. Use correct wheel sizing and separate garage selections, save IDs, thumbnail/preview and network-compatible selections as supported. Lights, collision, shadow mesh, wheel rotation/steering, brake response and effects all functional. No new GUI redesign. Verify nine renders (front/rear/left/right/top + four 45-degree views) with one physical model and fixed orthographic scale, report overlays and actual triangle counts, no fake screenshots. Run appropriate headless, native, Android and supported platform tests; only claim runs actually executed. Commit this stage after QA.

## 3. LIVE ENGINE SYNTH 2.0 (THIRD)

Owner feedback: the current engine responsiveness and high-RPM sweeps are fairly good; idle and low RPM sound artificial, like a synth. Preserve the good dynamic response. Owner explicitly REJECTS sample-based or hybrid runtime audio, prerecorded engine loops and replacing the current procedural engine with samples. Improve existing NitroEngineSynth (game/scripts/audio/engine_synth.gd) and drive_audio.gd in place, keep all combustion/exhaust/turbo/tyre features and profile-driven architecture. Read audio_perf.gd, docs/dev/handoffs/v0163-task04-audio.md, existing tests and current actual drive-state interface. No wholesale physics rewrite.

### Acoustic investigation
Create identical deterministic RPM/load/gear traces for old and new synth. Export before/after original procedural WAVs at idle, 1200/1800/2500 RPM steady load, gradual sweep, fast sweep, throttle off, gear changes, limiter, boost spool and blow-off. Focus first on idle and low-speed load transitions, not just full throttle. Inspect waveform, FFT, spectrogram and engine-order tracks; firing fundamental I4 = RPM/30, V8 = RPM/15, crossplane V8 bank firing irregularities (odd/even cylinder banks map to [0,1,1,0,1,0,0,1] in stated firing order), mechanical harmonics, broad noise and spectral envelope. Compare against real engine references below. Do not claim recordings were heard or analyzed if not actually accessible.

Investigate exact causes of tonal/buzzy/oscillator quality: over-regular pulse train, excessively resonant fixed narrow bands, synthetic hiss/whistle, mechanical layers, crank-speed inertia, low-load pulse pressure and exhaust decay, bank routing, fractional-delay propagation/reflections and changing gas temperature, load-dependent intake/exhaust, cycle-to-cycle variation bounded by RPM/load, controlled compression/saturation, DC removal, antialiasing. Optimize for natural transients and acoustic texture, not exaggerated random jitter or louder noise. Test higher internal sample rate or oversampling only if measured realism and performance justify it. Keep CPU and latency under real-device constraints. Realistic turbo whistle/noise and spool linked to RPM and load, pressure release on lift-off, not a constant sine; anti-lag and ignition cut not excessive. Profile-specific true I4 and crossplane V8 characters, not pitch-shifted copies of one tone.

References for listening and analysis, not redistributable game assets:
- 3S-GE Turbo: https://www.hpacademy.com/blog/in-car-lap-430hp-at-17psi-the-worlds-cleanest-ae86-tech-tour/ (320 kW, 1.17 bar documented).
- 3S-GE Turbo drift/onboard: https://nzperformancecar.co.nz/2016-11-15-the-dk-drifting-beau-yates-ae86/
- 1UZ Turbo: https://www.youtube.com/watch?v=mjXsQn7eJG0 (Fast Car, 700 bhp; chapter 03:09 engine, 14:25 anti-lag/exhaust, 19:19 driving discussion; exact usable engine-only passages not yet verified).
Find owner-supplied or redistribution-authorized original recordings if available. Reference-only local WAV extraction via ffmpeg from legitimately accessible video; no ripping/publishing third-party recordings without permission, no falsely claiming an exact acoustic match. Compare real recordings only if obtainable and note source/conditions/RPM uncertainty. All shipped sound must remain 100% generated in real time. Commit original procedural WAV demos/metrics as test evidence (not runtime engine samples).

### NEW FEATURE: engine startup
Race starts with engine OFF, silent engine/turbo/exhaust, RPM 0; other allowed audio/UI stays active. First intentional gas press when race controls are enabled triggers ignition and a physically inspired procedural starter sequence: short starter solenoid click, cranking motor load/whir, low uneven compression/firing pulses, catch, brief RPM flare, settle to profile-specific idle; transition smoothly into held throttle. Proposed duration 0.7-1.2 s, tune by car. State machine OFF -> CRANKING -> CATCH -> RUNNING. Engine sound and physical drive torque are gated until RUNNING; no auto-launch if gas was released. Subsequent gas presses do not restart. No new manual start button. No stalling/fuel system in this task. No playing behind loading or blocked countdown; reset/restart returns to OFF for each fresh run, pause/resume preserves state, results/menu stop and free audio, garage preview may start on existing deliberate preview input, no surprise playback. Multiplayer: don't change readiness/countdown protocol, deterministic start behavior without desync; document any launch-latency implications and test. Preserve input handling, pause, mute, audio sliders, existing loading lifecycle and no runaway buffers. Test repeat press, gas release while cranking, startup through pause, reset, exit, countdown, different FPS, both profiles and existing cars. State and startup sound may be data-driven per car. No recording-based starter sound.

### Acceptance
Deliver before/after WAV sets for KITSUNE and KAIJU, plus existing I4/V8 regression sample and startup demo. Provide comparable loudness, no clipping, consistent RPM response, no audible discontinuity, verified startup state. Test deterministic sample output (update golden fixtures only with explanation), audio lifecycle/perf and real playback, frame rate/CPU/underruns/latency on available hardware. Do not make unsupported claims of real phone QA. Subjective audio acceptance belongs to owner: deliver audible evidence, not just passing tests. New engine module must remain procedural. Commit separately, report known limitations.

## DELIVERY
One branch, one task, three ordered implementation commits/gates (or smaller commits clearly grouped). Do not modify production code until baseline and assets are verified. If asset delivery is blocked, complete independent code investigation/fixtures and report exact missing input rather than inventing geometry. Keep raw GLBs out of game import directories; use local staging and documented hashes. Use existing QA/versioning protocol, no release or merge without approval. Draft PR to latest compatible QA branch at completion; include exact commands, before/after renders, measurements, WAV demos, tested devices, unresolved issues and changed paths. Run tests against exact final commit. Owner is offline: use reasonable implementation defaults within approved scope; don't stop for cosmetic minor questions or request routine confirmation. Never claim publication or implementation that has not occurred.
