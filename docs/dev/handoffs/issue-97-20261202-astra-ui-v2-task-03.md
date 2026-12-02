# Gameplay HUD and controls · Task 03 · #97

Prepared for owner review on 2026-12-02. The owner explicitly approved Task 01 commit `650760cd585efb0309b6bcb65b61f2440a2524ef` as the common base. Task 03 branches directly from that commit. PR #95 is the stack parent on `feat/v0165-ui-v2-main-experience`. The working branch is `feat/v0165-ui-v2-gameplay-hud`. The production and capture revision for the initial review was `9377173ed54cffc96dc2ad00b5eb351342e3a1a2`. Subsequent commits package evidence and this handoff. The PR supplies the review head.

The task specification and the 32 original reference images were read at `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`. The four comparisons include actual baseline and final engine frames. The landscape phone concept supplies styling only. The implementation follows the existing portrait driving geometry. The executor was Codex, GPT-6, working alone. The dispatch requested Astra and High. The runtime does not expose the precise model variant or an independently verifiable effort setting.

## Developer button on the Home screen

The secondary DEVELOPER button pairs the terminal glyph with a visible caption and the same angled face as QUIT. It sits beside QUIT on PC and below PARK in portrait. Both screenshots show the complete opening menu at its initial scroll position.

[PC at 1920 × 1080](evidence/ui-v2/task-03/developer-button/pc-1920x1080.png) · [Simulated Android portrait at 1080 × 2400](evidence/ui-v2/task-03/developer-button/android-1080x2400.png) · [Runtime checks](evidence/ui-v2/task-03/developer-button/runtime.json)

Godot 4.7.2 source and packed runs opened Developer with a mouse click on PC and a screen-touch event in the portrait layout. Both returned to Home. Chromium also opened Developer and returned with Escape in the Web release. The reviewed implementation is `afac1276e29047abeef1914d474bff6251b9286e`.

## Owner revision · digital speed and redline strip

Portrait option B now stacks the speed in km/h, a live rev line and the drift angle in degrees above the joystick. The reverse prefix follows the race flag. The horizontal backing extends from the left edge and fades continuously to clear at the middle of the safe viewport. At 720 × 1280 the measured opacity was 80% at the left edge, 45% at x=180 and zero at x=359. Three pixel rows across the strip produced the same fade.

The red tip marks the active car’s shift RPM. The live fill warms from orange to red over the last 10% of the RPM scale before that point. Arcade uses the engine profile’s gear-end RPM. REAL_POWER_TEST uses the current drivetrain’s shift-up RPM. On Shin-Kawa the 13B displayed 88 km/h and 5° at 5,169 rpm. Its red range begins at 8,800 rpm and ends at its 9,200 rpm limiter. The bar rendered red at 9,040 rpm and returned to orange at 4,988 rpm in third gear. Both the source project and the exported PCK reproduced all three readings. The evidence fixture holds a repeatable road pose and advances the production driving and sound code for each sample.

[Matched earlier and revised meter, red range and upshift](evidence/ui-v2/task-03/rev-strip/przed-po-obroty.png) · [Full 1080 × 1920 race frame](evidence/ui-v2/task-03/rev-strip/licznik-1080.png) · [Capture fixture](evidence/ui-v2/task-03/rev-strip/capture.gd) · [Runtime measurements](evidence/ui-v2/task-03/rev-strip/runtime.json)

Implementation `c06729d6f43bb543c2903e88ac60680b445cad4f` follows `db16b69649772126dbc9e51a769cdfb86ab0e3dc`. A remains the normal analog launch. Use the existing portrait launcher with `--drive --digital-meter` for B. QA covered both 15-layout contracts, all three race cameras, the 13 packed gameplay states, the shared LAN countdown and restart, and the [55 driving touch transitions](evidence/ui-v2/task-03/rev-strip/geometry-and-input.json). PC and Web flat HUD samples matched their prior frames byte for byte. The software-rendered 90-frame benchmark returned p50/p95 of 128.95/156.68 ms before and 129.29/167.08 ms after, with 142 and 141 median draw calls respectively. The moving HUD draw callback measured 409/819 µs before and 387/746 µs after. These runs use desktop Godot and simulated phone dimensions. Hardware acceptance remains with Task 04.

## Owner revision · Developer shortcut and portrait track title

The main menu uses a rounded terminal prompt for Developer in its portrait and desktop/Web layouts. The control retains its native Button focus, tooltip, accessible name and route. Its square target measures 88 × 88 px in the 720 × 1280 phone simulation and 44 × 44 px at 1280 × 720. The portrait race header now uses Exo 2 ExtraBold Italic for the track name in both meter variants. Its height and baseline match the previous frame. PC and Web race cards already use this weight.

[Before and after](evidence/ui-v2/task-03/terminal-shortcut/przed-i-po.png) · [Terminal SVG](evidence/ui-v2/task-03/terminal-shortcut/terminal.svg) · [Runtime checks](evidence/ui-v2/task-03/terminal-shortcut/runtime.json)

Implementation `c092a422645830a90b5a45ea553a804103b859b9` follows `80907a8819895682b53bf4fc7a7a3bf2ab3d32cb`. Source and Linux PCK runs opened Developer through touch, mouse and keyboard and returned to the main menu. Chromium 156 also passed a mouse click and Escape return in the release WebGL2 export. The Shin-Kawa captures cover all three cameras. The menu, SVG rasterization, Android UI and HUD layout checks passed. Physical phone verification remains with Task 04.

## Owner revision · two portrait speed meters

[Analog and digital on the same Shin-Kawa corner](evidence/ui-v2/task-03/meter-options/liczniki-a-b.png) · [Header and bank changes](evidence/ui-v2/task-03/meter-options/panel-i-bank.png) · [Full-size analog](evidence/ui-v2/task-03/meter-options/a-analogowy-1080.png) · [Full-size digital](evidence/ui-v2/task-03/meter-options/b-cyfrowy-1080.png)

Implementation `533c84b467639d84237e412b7f9619a3459bcd38` follows `db042fc6a59c113687a48c520e82aaa2cd7a46a8`. The normal portrait launch uses A, the compact analog speed/angle dial below Camera. B returns the digital speed, reverse indication and drift angle to the former instrument position above the joystick. Its dark radial gradient fades to zero around the outside. A thin line follows the active car’s live engine speed divided by its limiter. The arcade car supplies the same engine simulation used by the audio diagnostics. REAL_POWER_TEST supplies its own drivetrain RPM. With no engine bound, the readout omits the rev line. The comparison frame shows 82 km/h and 26° of drift, with 5,343 / 9,200 rpm and 85 of 147 pixels lit.

Both variants share the revised portrait header. On 720 × 1280, the segmented lap strip is 720 px wide and 6.4 px high. With simulated side insets it uses all 692 safe pixels. The star thresholds and their bank progress bar sit above it. The 19,750 total has 13 px of clear space above the visible digits and 12 px to their right. The white drift points keep their baseline with the smaller orange multiplier. In the reference frame its visible height fell from 38 to 27 px. BANKING, BANKED and the points flight use the same yellow as the earned bank. The full PC/Web HUD on light and dark test frames matched the preceding revision pixel for pixel.

The [runtime record](evidence/ui-v2/task-03/meter-options/runtime.json) covers TOP-DOWN, CHASE and CHASE CLOSE. Both meters passed 15 live layouts and 13 packed race states through drift, banking, loss, reverse, restart, route and Park. The [touch trace](evidence/ui-v2/task-03/meter-options/geometry-and-input.json) matched all 55 approved driving transitions. The two-peer countdown and restart passed. The isolated 90-frame portrait benchmark measured p50/p95 of 140.28/224.48 ms and 159 median draw calls for A and 133.86/181.99 ms and 142 median draw calls for B. These runs used Godot 4.7.2 on software Mesa. Physical phone, controller and two-device LAN acceptance remains with Task 04. Both meter runs emitted the previously recorded audio-resource teardown diagnostics.

To drive either variant on a desktop, launch from repository root. Append `--digital-meter` after `--drive` for B. The review launcher opens Shin-Kawa with portrait input and the normal race loop. The choice lasts for that launch.

```sh
fixture="$PWD/docs/dev/handoffs/evidence/ui-v2/task-03/meter-options/compare.gd"
godot --path game --resolution 720x1280 --script "$fixture" -- --drive
godot --path game --resolution 720x1280 --script "$fixture" -- --drive --digital-meter
```

## Owner revision · portrait score and multiplier

The portrait track name, lap value and banked total now use 25% larger type targets in the existing header. The track name stays centred over the timer and the yellow total aligns to the right. On the 720 × 1280 Shin-Kawa frame, the visible lap digits grew from 27 to 33 pixels high, the track name from 11 to 14 and the total from 26 to 33. Font fitting still accommodates long names and large point totals.

During a drift, the white points and yellow multiplier share an Exo 2 baseline. The cached gradient reaches 32% opacity behind the text and falls to zero at each end. During the scoring grace period the orange BANKING label and bar appear below the pair. Once the scorer confirms a deposit, BANKED displays the actual amount with the full bar. The portrait payout preview has been removed. The existing points flight still travels to the banked total. A real transition produced 113 ×1.25, the partial bar covered 93 of 200 px, then the scorer banked 141. A later loss dismissed the old confirmation.

[Portrait before/after](evidence/ui-v2/task-03/portrait-scoreline/telefon.png) · [Four moments from the same drift](evidence/ui-v2/task-03/portrait-scoreline/punkty-i-bank.png) · [Full native 1080 × 1920 frame](evidence/ui-v2/task-03/portrait-scoreline/telefon-1080.png) · [PC before/after](evidence/ui-v2/task-03/portrait-scoreline/pc.png)

Production commit `251be0a1307420ded5bdec026dd57b87c73a2ab4` follows `b67d9b2a640297de936fadd2339681409ddde0a9`. Matched race captures cover all three cameras and four viewport profiles. Full PC/Web HUD renders matched pixel for pixel on light and dark backgrounds. The long-score fixture also fit 12,345,678 ×4.75 at 360 and 720 pixels wide. All 55 driving touch transitions matched the approved Task 01 base. The source and Linux PCK state runs agreed across drift, bank, loss, pause/resume, restart, open route and Park. The loopback LAN countdown and restart passed. Physical Android, gamepad and two-device LAN remain Task 04 checks.

The 90-frame software-rendered portrait comparison measured 126.83/149.02 ms before and 127.53/149.87 ms after at p50/p95, with 159 median draw calls in each run. The active-chain HUD drawing callback measured 462/1210 μs before and 373/650 μs after. Both trees emitted the previously recorded engine shutdown resource diagnostics. [Measurements and rendered pixel bounds](evidence/ui-v2/task-03/portrait-scoreline/runtime.json) · [Input traces](evidence/ui-v2/task-03/portrait-scoreline/geometry-and-input.json)

## Owner revision · compact portrait driving HUD

Implementation `4c0cb684b7ce5e9ac8bc9524e129b6a6e86ee261` follows `fe4e61176d9f6ed9245b78af25eb15ebf67c4e6d` on the approved Task 01 stack. The compact layout applies to phone portrait. On a 720 × 1280 viewport the header fell from 118.8 to 106.9 px and the analog speed/drift dial from 182.2 to 154.8 px in diameter. The track name uses smaller, muted semibold type, and the timer keeps the centre column. The map kept its 154.8 px diameter. The raised row still aligns the camera and pause artwork with each touch target.

[Phone before/after](evidence/ui-v2/task-03/compact-portrait/telefon.png) · [Native 1080 × 1920 capture](evidence/ui-v2/task-03/compact-portrait/telefon-1080.png) · [Three live drift states](evidence/ui-v2/task-03/compact-portrait/punkty.png) · [PC before/after](evidence/ui-v2/task-03/compact-portrait/pc.png)

Portrait shows a floating white chain score and orange combo with a small drop shadow. The amount to bank appears only when it differs from the displayed chain. The readout consumes the scorer's payout after multiplication and rounding. During the existing grace period, BANKING and its progress bar explain the transition. A real drift produced 111 points at ×1.0, then 113 at ×1.25 with a payout of 141. The engine subsequently banked exactly 141. The standalone rounding regression also covers a 9.49-point raw chain at ×1.25.

The outside joystick disk now uses 32% opacity. The fixed target, movable hub and steering response retain their original geometry. Pixel comparisons on two backdrops matched both the entire PC/Web HUD and the portrait handbrake/pedal region. The [measurements](evidence/ui-v2/task-03/compact-portrait/runtime.json) include all three cameras and a simulated status bar. The [captured input](evidence/ui-v2/task-03/compact-portrait/geometry-and-input.json) matched the approved base for all 55 driving transitions. The HUD and touch tests, packed race states, Park and two-peer countdown/restart passed. This run used desktop Godot with a simulated portrait viewport. Physical phone, controller and two-device LAN verification remain with Task 04.

The paired 90-frame portrait Benchmark Oval test on software Mesa returned p50/p95 of 131.07/152.14 ms and 159 draws before and 126.75/152.76 ms and 159 draws after. The raw data also includes moving-chain script timings. For the visual check, run the [Shin-Kawa capture fixture](evidence/ui-v2/task-03/edge-review/capture.gd) at fixed 60 Hz on both revisions. For scoring events use `NW_PROFILE=mobile` with a writable `OUT_DIR` and `--resolution 720x1280 --fixed-fps 60 --script res://tests/ui_v2_hud_states.gd`.

## Owner revision · pedal edge smoothing

Production commit `e901c96818e01a5cb5c9bab325bbe9638e8f3ca6` follows `efa1437e6b162b37ca1b4836d344c2de50e1f71d`. Both pedal silhouettes previously ended at a hard textured-polygon boundary in the framebuffer. The previous detail board enlarged a 720 × 1280 capture by 1.6×. The new cached mesh blends approximately one physical pixel across each silhouette and shares its geometry with the fixed heel. The two pedal artworks use higher-resolution raster imports and local mipmapped filtering for the diagonal vents. Hit targets and press travel use their original geometry.

[Native crop and 4× corner comparison](evidence/ui-v2/task-03/pedal-edges/pedaly-przed-po.png) · [Full 1440 × 2560 game frame](evidence/ui-v2/task-03/pedal-edges/telefon-1440.png) · [Measurements](evidence/ui-v2/task-03/pedal-edges/runtime.json)

Actual Godot 4.7.2 portrait windows rendered both sizes at the same Shin-Kawa CHASE pose. All scanned side crossings contained an intermediate-coverage pixel at both resolutions, at rest and held. The preceding renderer produced zero such crossings. The packaged and editor runs passed 216 framebuffer checks each. Running the new test against the prior revision failed all 16 silhouette assertions. The full input capture, including five portrait sizes and 55 pointer transitions, is byte-identical to the [previous validated capture](evidence/ui-v2/task-03/edge-review/geometry-and-input.json).

To reproduce the pixel regression checks, run graphical Godot 4.7.2 with `--path game --resolution 720x1280 --audio-driver Dummy --fixed-fps 60 --script res://tests/ui_v2_hardware_apertures.gd`. On the software renderer, the 90-frame Benchmark Oval p50/p95 sample measured 121.05/141.24 ms, 159 draws and 67.37 MiB previously and 122.17/139.28 ms, 159 draws and 69.79 MiB with smoothing. Physical phone appearance remains for owner review.

## Owner revision · edge-to-edge portrait header, relocated dial and full pedal faces

Production commit `8e88071769055520f2fafab02ffb38b6422d62b4` follows `750f3946486fe79451ef53d176e55d641e8a79c3`. The two screen comparisons use the same Shin-Kawa pose, camera, 82 km/h readout, 231-point chain and 19,750-point bank. The portrait run uses a simulated phone window in Godot 4.7.2 on Linux.

| View | Actual Godot frames |
| --- | --- |
| Phone portrait, 720 × 1280 | [Before and after](evidence/ui-v2/task-03/edge-review/telefon.png) · [Three cameras](evidence/ui-v2/task-03/edge-review/kamery.png) |
| Native PC, 1280 × 720 | [Before and after](evidence/ui-v2/task-03/edge-review/pc.png) |
| Pedals at the same scale | [Accepted Task 01, previous review, current appearance](evidence/ui-v2/task-03/edge-review/pedaly.png) |
| Measurements | [Rendered pixels, states, input checks and performance](evidence/ui-v2/task-03/edge-review/runtime.json) · [Actual touch events](evidence/ui-v2/task-03/edge-review/geometry-and-input.json) |

Portrait places the speed and drift-angle dial below Camera/Pause on the right. At this pose the distance from the projected vehicle origin to the nearest dial edge changed from 98 to 537 px in CHASE, 125 to 441 px in TOP-DOWN and 86 to 611 px in CHASE CLOSE. The reduced radius leaves room for a live chain. The car-relative scoring messages retain their previous vertical clamp. A Park lesson uses the lower-left position while its teaching card is open. Free Drive restores the upper dial. Multiplayer reserves the opponent name and link rows.

The square portrait background reaches both outermost top pixels. Stats stay inside the safe area. The original metal meshes now clip the complete pedal faces, with four open vents, a slightly lighter grey brake and the existing amber gas. At 720 × 1280 the gas face encloses 29,795 px² and the brake face 14,833 px². In horizontal scanlines over the main body both now span 100% of their original width, up from about 87%. The probe compares the raster against the approved geometry at rest and fully pressed. The 200 framebuffer samples passed against the project and the release pack. The previous artwork failed the new perimeter checks.

PC uses the pre-UX 0.09 shear, nine-unit card radius and five-unit lap progress height. The previous progress height was two units. The browser retains its existing card shape and active Camera/Pause buttons. Chromium WebGL2 exercised both controls at 1280 × 720 and 800 × 600. All 55 pointer transitions across five portrait sizes matched the approved base.

Full-scene p50/p95 samples on the same llvmpipe renderer were 125.14/147.50 ms (149 draws) before and 124.25/143.56 ms (149 draws) after on PC. Portrait measured 124.19/141.45 ms (159 draws) before and 132.25/147.03 ms (159 draws) after. The raw samples include draw-call, memory and script-cost measurements. These runs use a software renderer. Physical phone, controller and two-device LAN testing remain with Task 04. The independent restart diagnostic still reproduces its two previously documented touch lifecycle failures.

To reproduce the paired captures, run the [same capture script](evidence/ui-v2/task-03/edge-review/capture.gd) on each revision with an isolated data directory, a writable `OUT_DIR`, a graphical Godot 4.7.2 runtime, `--path game --resolution 720x1280 --fixed-fps 60 --audio-driver Dummy --script <absolute-capture-script-path>`.

## Owner revision · graphite lever, pedal faces and steering wheel

The artwork revision is `523757da2aabbde2d49a2e7c3f997ce3e5fe00ca`. The matched before frame is from `c876eaba2b0a6850eb7e708ecefea4f2554ae1b9`. The comparison uses the approved mobile CHASE image on the design branch. Driving captures use the production Shin-Kawa scene at 720 × 1280 with a simulated phone profile.

| Review | Evidence |
| --- | --- |
| Reference and actual pedal shapes | [Original design and Godot](evidence/ui-v2/task-03/pedal-form/pedaly-wzorzec-gra.jpg) |
| Complete portrait HUD | [Before and after on the same corner](evidence/ui-v2/task-03/pedal-form/telefon-przed-po.jpg) |
| Steering and pedals | [Neutral and four contacts held](evidence/ui-v2/task-03/pedal-form/joystick-i-pedaly.jpg) |
| Hydraulic shaft | [Previous finish, graphite over asphalt and grass](evidence/ui-v2/task-03/pedal-form/reczny.jpg) |
| Scoring typography and colour | [Real transition, bank and wall events in daylight and at night](evidence/ui-v2/task-03/pedal-form/komunikaty-dzien-noc.jpg) |
| Tests and measurements | [Runtime data](evidence/ui-v2/task-03/pedal-form/runtime.json) · [Captured input](evidence/ui-v2/task-03/pedal-form/geometry-and-input.json) |

The handbrake shaft keeps its six open bores. Across its solid bridges, mean screen luma fell from 166 to 75 on an 8-bit scale under the same light. Both translucent stamped pedal faces have four diagonal through-vents, shorter end cuts, a tinted heel facet and a stationary depth plate. The tapered silhouette fits the original pedal targets. Brake feedback changes from graphite-violet to amber when pressed. The authored three-spoke SVG travels with the joystick knob. Its outer glyph measured 59 × 59 px both at neutral and after a 55 px move left. The second frame fired four independent touches and reached full gas travel with the handbrake and service brake both held.

The callouts and the other HUD numerals already use the same Exo 2 ExtraBold Italic font. The final images show the gold bank, red penalty and violet transition against both skies. The freshly awarded transition is included separately because the older transition in the stacked view is fading. All three fresh glyph bounds matched between light presets.

On the paired 720 × 1280 CHASE benchmark the full-scene median was 159 draw calls on both revisions. Frame p50/p95 was 131.57/154.23 ms before and 128.74/156.23 ms after on Mesa llvmpipe. In 100 animated control redraws, the touch drawing callback measured 385/519 µs before and 338/500 µs after. These are software renderer measurements. Physical Android remains a Task 04 check.

Godot 4.7.2 passed 152 framebuffer probes on two contrasting backdrops with all controls released and held, including a run against the exported resource pack. The previous artwork failed the revised vent-location test. Input traces matched the accepted base for all 55 transitions across five phone sizes. The dedicated restart diagnostic reproduced the same two existing lifecycle failures on the preceding review and this revision. An interrupted pause can retain a neutral pointer and a direct solo restart can retain physically held controls. The input lifecycle finding below remains applicable.

For the matched capture, set `OUT_DIR` to an existing directory and run the pinned Godot editor with `--path game --fixed-fps 60 --resolution 720x1280 --script "$PWD/docs/dev/handoffs/evidence/ui-v2/task-03/pedal-form/capture.gd"`. Use `res://tests/ui_v2_hardware_apertures.gd` with the same display and resolution for the rendered aperture checks. Run `python3 docs/dev/handoffs/evidence/ui-v2/task-03/verify_touch.py` to compare the captured contacts with the approved base.

## Owner revision · portrait scoreboard and perforated controls

The owner requested the original portrait stat order and the original bank and impact callouts. Driving code for this pass is at `252a11788d730a0e7b3b762782fea5cfed2adc98`. Before frames use `75e43f0b074a351b27ee1dde99c401c8e664df79`. The event reference and handbrake housing dimensions come directly from the approved pre-UX base `650760cd585efb0309b6bcb65b61f2440a2524ef`.

| Review | Actual Godot frames |
| --- | --- |
| Portrait and PC at the same bank of 19,750 on Shin-Kawa | [Phone before/after](evidence/ui-v2/task-03/owner-fit/mobile-przed-po.jpg) · [PC before/after](evidence/ui-v2/task-03/owner-fit/pc-przed-po.jpg) |
| CHASE alongside the original design image | [Phone](evidence/ui-v2/task-03/owner-fit/mobile-wzorzec-gra.jpg) · [PC](evidence/ui-v2/task-03/owner-fit/pc-wzorzec-gra.jpg) |
| Controls and scoring events | [Idle and pulled handbrake](evidence/ui-v2/task-03/owner-fit/reczny.jpg) · [Pedal faces](evidence/ui-v2/task-03/owner-fit/pedaly.jpg) · [PC callouts against pre-UX](evidence/ui-v2/task-03/owner-fit/komunikaty-pc.jpg) |
| Measurements and reproduction | [Runtime results](evidence/ui-v2/task-03/owner-fit/runtime.json) · [Touch traces](evidence/ui-v2/task-03/owner-fit/geometry-and-input.json) · [Shin-Kawa capture script](evidence/ui-v2/task-03/heading-up/capture.gd) |

The portrait strip places LAP on the left, track and timer in the middle, and the gold bank value at the right inset. The earned stars, thresholds and progress bar sit below the value. NEXT is removed. Genuine route and multiplayer cues retain space under the lap. At 720 × 1280 the gauge moved down 28.8 screen pixels. At 1280 × 720 the native PC right card grew from 217.60 × 66.88 to 239.36 × 73.57 pixels. The map and speedometer both have a vertical centre of 567.68 px. The rightmost gold pixel is identical for 0 and 19,750 on each profile (x = 695 on the phone, x = 1250 on PC). Web retains its own card geometry and clickable controls. The heading-up projection, fixed arrow and all three camera modes use the same driving data as before.

The shaft is centred on both the grip and the housing. Six openings span the visible metal and the shaft ends at the top of the base. The housing covers the original 90% of the drift target width and 28.5% of its height. The gas and brake use evenly spaced, round-ended openings through both their face and backing plate. The pedal UVs share the moving face origin throughout depression. A rendered test sampled 120 points across two background colours and both input states. The old artwork failed the same test. All 55 baseline pointer transitions and all protected steering, pedal and lever hit areas matched on five portrait sizes.

BANKED and WALL use the pre-UX font, baseline, pop, rise, stack spacing and semantic colours. At matched scorer ages, bright glyph bounds were identical to pre-UX on both PC and phone. The check used a real bank, a subsequent wall impact, and the original render from the approved base.

The isolated sessions ran on Linux, Godot 4.7.2 stable, OpenGL Compatibility and Mesa llvmpipe. Phone results are simulated portrait windows including safe-area cases. The local tests cover the active race, Park, open routes, loopback LAN and real exported Linux and Chromium controls. Physical Android, controller and two-device LAN acceptance belong to Task 04. The output is a draft for owner review.

The paired benchmark used the idle CHASE view on Benchmark Oval. Each run used the same Godot build, scene settings and software renderer. Times are in milliseconds for the full frame and microseconds for the HUD draw callback.

| Run order | Frame p50 / p95 (ms) | Median draw calls | PC HUD draw p50 / p95 (µs) | Portrait HUD draw p50 / p95 (µs) |
| --- | --- | --- | --- | --- |
| 1 · Before | 132.0 / 162.1 | 149 | 520 / 712 | 405 / 646 |
| 2 · Current | 124.2 / 141.8 | 149 | 408 / 506 | 386 / 570 |
| 3 · Current | 127.3 / 163.6 | 149 | 432 / 796 | 398 / 753 |
| 4 · Before | 127.4 / 145.5 | 149 | 413 / 618 | 410 / 516 |

Reproduce on an imported checkout with the pinned editor. The framebuffer test requires a display and an active renderer.

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/ui_v2_hud_contract.gd
godot --path game --fixed-fps 60 --resolution 720x1280 --script res://tests/ui_v2_hardware_apertures.gd
mkdir -p /tmp/nitro-hud-review
OUT_DIR=/tmp/nitro-hud-review godot --path game --fixed-fps 60 --script "$(pwd)/docs/dev/handoffs/evidence/ui-v2/task-03/heading-up/capture.gd"
python3 docs/dev/handoffs/evidence/ui-v2/task-03/verify_touch.py
```

## Owner revision · fixed cursor, score milestones and open hydraulic lever

Gameplay revision `292dfb5ea9808c713cde5a246c698445711950ec` follows review `a8ce490e8fa0f159b25ae3ab70957ada7b70f8de`. All three race cameras and PC, Web and portrait use a heading-up perspective map. The arrow stays vertical at 36% of the radius below centre. Vehicle yaw drives the projection even at fixed track progress, so drifting or reversing preserves the direction of the car's nose. Movement translates the authored centreline and its true timing gates. The compass and frame trim have been removed. Native PC increases both instrument diameters by 20%. At 1280×720 the map is 211.68 px across and the dial is 216 px.

The portrait strip places banked points and the star bar on the left, the clock below the track name, and the lap and next target on the right. Camera and Pause start 3.6 px below the strip at 720×1280. The racetime card on PC/Web stacks the track name, flagged lap and timed race. The score strip uses each track's existing three bank thresholds from the results system, exact compact k/m labels and a linear banked-points fill. Pending points and LAN sessions follow the original award rules. The controlled Shin-Kawa bank earned 19,750 against 6,600, 14,800 and 24,700. Both profiles light two stars and fill 79.96% of the same bar.

Touch hardware uses a standalone perforated lever, dark ribbed grip, narrow accent crown and a black NW housing in front of the lower chrome cylinder. The two pedals use translucent metal with different tread directions. A real Godot touch at 720×1280 moved the three-pixel accent band from rows 628–630 to 651–653. The handbrake travel is 6% of the original 384 px target. All five driving layouts and all 55 pointer transitions matched the approved base. The raised action targets keep their original widths, heights and horizontal positions in all five captures. Six input, hit-test and pedal functions match the approved source byte for byte. The new lever is the single equipped appearance for this task.

| Evidence | Comparison |
| --- | --- |
| Full CHASE screens at the same race pose | [Phone portrait](evidence/ui-v2/task-03/heading-up/mobile-przed-po.jpg) · [Native PC](evidence/ui-v2/task-03/heading-up/pc-przed-po.jpg) |
| Direction under yaw | [Three headings on PC and portrait](evidence/ui-v2/task-03/heading-up/kierunek.jpg) · [64 Godot frames following the real Shin-Kawa centreline](evidence/ui-v2/task-03/heading-up/minimapa-w-ruchu.gif) |
| Two-star bank on the same track | [Score panels](evidence/ui-v2/task-03/heading-up/punkty.jpg) |
| Hydraulic travel | [Previous lever, new idle and held](evidence/ui-v2/task-03/heading-up/reczny.jpg) |

The projection matrix loaded eight shipped race tracks, one editor-generated open Tōge and Park on PC, Web and simulated portrait. It sampled seven distances on each race track, checked both ends of open courses and verified that Park hides the race map. Regression fixtures exercised stationary yaw, scored progress, the live vehicle, timing gates, 15 safe-area/layout combinations, 11 desktop/Web sizes, five portrait inputs, scored and lost chains, and two-peer countdown/restart. The WebGL2 export received real Chromium clicks in both window sizes. Physical handset and gamepad verification remains a Task 04 integration item. The exact [runtime data](evidence/ui-v2/task-03/heading-up/runtime.json) and [touch trace](evidence/ui-v2/task-03/heading-up/geometry-and-input.json) accompany the captures.

To reproduce the motion sequence and comparisons, run the graphical Godot scripts [capture.gd](evidence/ui-v2/task-03/heading-up/capture.gd) and [minimap_motion.gd](evidence/ui-v2/task-03/heading-up/minimap_motion.gd) with `--path game --audio-driver Dummy --fixed-fps 60 --script <absolute-script-path>` and set `OUT_DIR` to a writable directory. The motion sequence uses controlled positions along the production track. The three-heading board rotates the model in place, holding progress constant. Set `NW_TRACK` and `OUT_DIR` when running `game/tests/ui_v2_map_projection_test.gd` to preview any saved track in all three profiles.

On the same 1280×720 benchmark oval, DAY/CHASE and llvmpipe adapter, 90 full-scene frame times measured p50/p95 of 139.54/176.57 ms before and 129.92/168.02 ms after this revision. Median draw calls changed from 183 to 149 and reported video memory from 65.16 to 65.01 MiB. In the separate moving portrait HUD fixture the root draw p50/p95 changed from 530/844 µs to 414/831 µs. These are software-renderer samples. The shipped Linux test reads KM/H in the enlarged dial's unit row and sends a single pause toggle while waiting for the modal.

## Earlier owner revision · portrait stats, perspective map and hydraulic lever

Gameplay commit `c089140f2a8f115262b0625cd0943b6a532bea85` revises the previous review head `2bb33167acd3247469b75abcc1389ca439811962`. Comparison frames use the same Shin-Kawa CHASE pose, lighting and live scorer at 231 points. On a 720×1280 fullscreen phone the single stats panel begins 3.6 px below the top. It restores the lap on the left, track and next bank target in the centre, and banked points, three stars and time on the right. The separate map and drift readout share the row immediately below the panel. With a system bar, text clears the reported safe area. A reported local cutout reserves space only in affected columns. The map stays at the lower left on PC/Web. Camera and Pause are available on Web and mobile.

| Compare | Real game frames |
| --- | --- |
| Portrait before and after | [Complete CHASE frame](evidence/ui-v2/task-03/portrait-polish/mobile-porownanie.jpg) · [Top 370 px](evidence/ui-v2/task-03/portrait-polish/gora-hud.jpg) · [Same simulated 56 px system inset](evidence/ui-v2/task-03/portrait-polish/bezpieczny-obszar.jpg) |
| Design and game | [Portrait IMG 1](evidence/ui-v2/task-03/portrait-polish/img1-godot.jpg) · [Desktop IMG 2](evidence/ui-v2/task-03/portrait-polish/img2-godot.jpg) · [All three camera modes by profile](evidence/ui-v2/task-03/portrait-polish/kamery.jpg) |
| Projected track geometry | [Overview and pursuit on four different tracks](evidence/ui-v2/task-03/portrait-polish/mapy.jpg) |
| Hydraulic lever | [Previous lever, new rest position and actual held touch](evidence/ui-v2/task-03/portrait-polish/reczny.jpg) |

The HUD projects each loaded track's centreline directly into the minimap. PC and Web fit the entire course, with orientation derived from the timing gate. Portrait follows the upcoming road with a pitched near-to-far scale, while the vehicle arrow independently follows its yaw. The ribbon ends at the display rim or the actual route endpoint. Authored track data and editor saves use the same path. Eight shipped race tracks and a saved, generated Tōge route were checked at seven distances in both profiles. Both Park profiles kept the race map hidden.

To preview another saved track, set `NW_TRACK` to its `user://` JSON path using its normal Godot user profile, or point it at a shipped `res://tracks/` JSON. Set `OUT_DIR` to a writable directory, and run `godot --path game --audio-driver Dummy --script res://tests/ui_v2_map_projection_test.gd` in a graphical session. This writes one PNG per profile. Omitting `NW_TRACK` runs the complete track matrix. The [race capture script](evidence/ui-v2/task-03/portrait-polish/capture.gd) uses the same invocation pattern as the earlier CHASE capture.

Godot 4.7.2 exercised the closed and open races, Park, ENet countdown/restart, scoring, yaw, 15 live layouts and 11 window sizes per desktop/Web profile. The PNGs show both ends of the pull on a 720×1280 portrait viewport. The coloured cap moved 23 px in the frame buffer, consistent with 6% of the 384 px target. The five target layouts, 55 input transitions and seven protected source methods matched the approved Task 01 base. Chromium 156 exercised the exported WebGL2 race and both buttons at 1280×720 and 800×600. Portrait evidence uses a simulated viewport. Physical Android and gamepad acceptance belongs to Task 04.

Matched software-rendered PC CHASE runs measured 90 frames on each revision. Frame p50/p95 were 148.17/170.52 ms on the previous review and 146.21/164.36 ms here. Median scene draw calls rose from 179 to 183. Reported video memory rose from 65.13 to 65.16 MiB. Across 91 moving portrait samples, the root HUD draw callback p50/p95 rose from 462/759 to 522/822 µs. Callback measurements cover the HUD root only. The standalone remote-car interpolation assertion also failed in fresh runs on this revision (0.96 m in 6 ms) and the approved Task 01 tree (0.71 m in 4 ms). The two-peer race countdown/restart test passed. The [runtime record](evidence/ui-v2/task-03/portrait-polish/runtime.json) includes the individual frame times, regression results, browser clicks and camera captures.

The visual identity fixture now checks the actual round overview. An elongated course must fit inside the disc, retain at least a 2:1 ratio along its real axes, and reach 65% of the radius. The shipped-platform camera harness polls the first visible changed frame and persisted mode after each single input. Its regressions cover a stale first frame and a camera that never changes.

## Earlier owner revision · CHASE reference minimap and drift readout

Gameplay commit `654ea8dde3356238bd36c27cac7e24cd5c4a9eca` introduces the round north-up map from the supplied CHASE references. On the 1280×720 desktop frame its square is 176.4 px wide at (32.0, 523.4). On the simulated 720×1280 phone it is 154.8 px wide beneath the lap card. The geometry comes from the loaded track. The checkered gate marks the timing line, the orange ribbon highlights the preceding course section, and the arrow reads the vehicle model's actual forward vector. The marker stays on the scored centreline. Open routes preserve their separate start and finish. The face and course cache their draw commands. The active ribbon and arrow update independently. The owner's new directional marker supersedes the red dot in the earlier #28 visual contract.

The active drift readout now gives the points their own line and the exact multiplier an orange badge. Portrait stacks the multiplier below the value. Banking, the pending amount, loss and payout use the existing scorer. Camera and Pause follow the preceding platform decision. The touch controls retain the Task 01 geometry and input logic.

| Side by side | Images |
| --- | --- |
| Desktop CHASE at 1280×720 | [IMG 2 and the Godot race](evidence/ui-v2/task-03/minimap-reference/pc-side-by-side.jpg) |
| Minimap at 2× | [Identical 220×220 px crops from the desktop frames](evidence/ui-v2/task-03/minimap-reference/minimap-side-by-side.jpg) |
| Portrait CHASE at 720×1280 | [IMG 1 and the Godot race](evidence/ui-v2/task-03/minimap-reference/mobile-side-by-side.jpg) |
| All three camera modes | [PC, Web profile and simulated portrait in Godot](evidence/ui-v2/task-03/minimap-reference/cameras.jpg) |

The left images use the original reference PNGs from design commit `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`. The right images come from the pinned engine rendering Shin-Kawa at Golden Hour. The fixture seeds a drift pose and runs the production vehicle and scorer for 100 physics ticks. The screenshot's 231 drift points and 26° slip come from that run. The full frames retain the game's scenery, vehicle and camera. The zoom uses the same screen coordinates in both images.

The marker test exercises north, vehicle yaw at fixed progress, three scale factors, six accents, course bounds and the finish gate. Its rendered-pixel check verifies the orange fill and light outline. The route test covers a real generated open road and a closed circuit. In addition, 15 window layouts, 11 desktop resolutions per profile, scoring events, target transitions and the portrait/PC race scenarios passed. Chromium 156 ran the updated WebGL2 export, rendered the marker at 1280×720 and 800×600, and accepted Camera and Pause at both sizes. The marker fixture can report the previously documented Ogg music resource during engine shutdown. Physical Android and gamepad acceptance remains with Task 04.

The matched 1280×720 DAY/CHASE software-renderer run compared the approved Task 01 with this revision. Frame p50/p95 were 157.32/216.77 ms on Task 01 and 155.30/241.28 ms here. Median scene draw calls rose from 156 to 179 and reported video memory from 64.50 to 65.13 MiB. Root HUD draw p50/p95 were 780/1,557 µs and 444/1,034 µs respectively. The raw 90-frame runs and 91 callback samples are in the runtime record. Hardware frame times remain unmeasured.

To reproduce the CHASE boards' source frames, create a writable directory, set `OUT_DIR` to its absolute path and use an isolated Godot user profile. From the repository root run `godot --path game --audio-driver Dummy --fixed-fps 60 --script "$(pwd)/docs/dev/handoffs/evidence/ui-v2/task-03/minimap-reference/capture.gd"`. The [runtime record](evidence/ui-v2/task-03/minimap-reference/runtime.json) includes capture names, measured inputs and the source image hashes.

## Owner revision · race controls by platform

Implementation commit `8a307841755cf9be6f1a200e448e471a62d7f800` supersedes the PC/Web control placement in the initial review. The native PC HUD places the banked score against the top-right inset. The mouse action layer creates no buttons on PC, including after pause, results and restart. Keyboard C / Esc and the Xbox Y / Menu bindings still route through the game. Web places its Camera and Pause buttons in the row directly below the score card. Portrait already placed its two touch targets below the score.

The Godot layout check covered 11 window sizes per PC/Web profile, including narrow and ultrawide layouts, actual Web button hit rectangles, clicks in unused PC space, keyboard events and synthetic gamepad events. Across all five portrait sizes, the recorded target geometry and all 55 input transitions matched the approved Task 01 baseline. The shipped Linux binary passed the full X11 test. Driving started the lap clock, Esc opened the pause menu, Resume returned to the track, and Restart reset the clock. In Park, C cycled TOP-DOWN, CHASE and CHASE CLOSE. The lighting and brake checks also passed. The [Linux export results](evidence/ui-v2/task-03/owner-controls/linux-export.json) include the actual camera transitions and confirmation presses. The updated export harness passed 23 OCR and navigation tests. Actual Chromium 156 WebGL2 clicks cycled the camera and opened and closed Pause at 1280×720 and 800×600. The mobile screenshot uses a simulated portrait viewport. The [platform comparison and full-resolution frames](evidence/ui-v2/task-03/owner-controls/) show this revision.

## Implementation

| Checkpoint | Commit | Changes and evidence |
| --- | --- | --- |
| A | `2b78d95` | Recorded race, geometry, control state and the original static-road performance sample on the approved tree. |
| B | `64c57de` | Desktop/Web race card, lap and time, bank/target, minimap, mouse actions and responsive 200 km/h dial. Fixed dial print and dynamic readout use separate canvas items. |
| C | `c97b331` | Portrait instruments, actual viewport safe area, mechanical GAS/BRAKE, joystick and icon buttons. The brake face fits above the gesture inset while its hit rectangle keeps its original extent. Idle touch hardware retains its draw list. |
| D | `d10209b` | Original NW engraving, bolts and 12 ribs. Pressing the full rectangle switches the cap to action orange and translates the moving parts by exactly 6% of lever height. The base remains fixed. |
| E | `80b88bb` | Live chain, exact multiplier, grace progress, secured score, three banked-only targets, bounded score flights, pulse and semantic callouts. Restart clears transient score feedback. |
| F | `e9de78a`, `9377173` | Cross-profile assertions, deliberate negative controls, callback timing, two-peer LAN captures. Runtime review identified a portrait LAN name/map overlap. The HUD now reserves the existing multiplayer label rectangles. |

Production changes are confined to `race_hud.gd`, `hud_style.gd`, `race_touch.gd`, the desktop action layer's button styling and platform check in `race_desktop_actions.gd`, and the two drawing scripts under `game/scripts/ui/v2/hud/`. Driving, scoring, progression, camera, networking, Park logic, shared theme, settings persistence, assets, orientation and release identities retain their base bytes. The asset check also validates hashes against `origin/main`. The user's accent styles the idle hardware. Action, loss, bank and bonus feedback use fixed colours. The map uses actual track points, preserves open endpoints and invalidates both caches on track replacement. Park draws speed and angle, leaves the race cards hidden, and keeps its existing controls and lesson gate.

## Runtime evidence

The [evidence directory](evidence/ui-v2/task-03/) contains full-resolution JPEGs derived from live frame buffers, trace JSON, logs, comparison sheets and checksums. Native captures use the official Godot 4.7.2 stable `ed1daf0bf`, Linux x86-64, OpenGL Compatibility on Debian 13, Mesa llvmpipe LLVM 19.1.7. User data for every run is isolated.

| Scenario | Verification |
| --- | --- |
| Desktop and Web geometry | 800×600, 1280×720, 1920×1080, 2560×1440 and 3440×1440 desktop. Live anchor tests run at every size for PC and Web. The matrix includes all three camera frames on PC/Web at 1280×720. |
| Portrait | 720×1280, 1080×1920, 1080×2160, 1080×2400 and 1440×3200. All three camera frames at 720×1280. Simulated top/bottom insets of 56/42 design units plus a horizontal-inset anchor test. The runtime driver records the resolved units and stretch. |
| Touch | Five exact matches against the approved base, 11 pointer transitions per size. The trace covers steering + GAS + handbrake, drag off the lever, two fingers, staggered release, finger reuse and BRAKE + handbrake. The seven protected source method bodies also match by hash. |
| Solo scoring | `states-{pc,mobile,web}` exercise the production Oval, real drive inputs and real race physics/scorer at 120 Hz. For repeatability, the driver seeds vehicle poses for the signed drifts and the wall hit. A 113-point chain at ×1.25 banks 141 once. Wall loss leaves 141 secured. The manifest records actual event ages, grace progress and flight amount. |
| Modes and lighting | Acceleration, reverse, NIGHT, pause, resume, restart, Park Free and a saved open Touge generated from seed 7. Route endpoint assertions use the compiled centerline. Park's solo internal clock advances with throttle but is hidden. |
| Multiplayer | Host + independent guest ENet session over 127.0.0.1, actual shared countdown, zero timer and drive freeze, movement after GO, synchronized restart. The cyan world marker and remote name are visible. The LAN score card carries no local star/PB claim. |
| Negative controls | The same live geometry/scoring assertions reject an injected clipped header and a red transition under every personal accent. Both runs exit 1 as intended. The unchanged run exits 0. |

The state directory named `states-web` is the native engine exercising its Web layout. The separate Chromium evidence comes from executing the exported WebAssembly game with pointer and keyboard input. The F5 evidence uses the normal project boot and menu navigation. The saved route was seeded into an isolated player profile before selecting Drive. All three camera modes are the production modes.

## Local QA results

- Pinned import, trusted-base art/structure gate, large-file gate, eight project Python tests and 36 OCR/release-tool Python tests passed. All 16 explicitly rerun gameplay checks passed, including both HUD layouts, touch input, both pedal tests, score palette, map topology/marker, three circuits, Android UX, Park tutorial/layout/stunts and pause. The Android UX check runs in Godot on Linux.
- The full repository runner completed import and the preceding tests, then stopped at the network interpolation assertion. Running its remaining 28 entries separately yielded 27 immediate passes and one desktop menu timeout at the existing 150 s budget. Isolated reruns at that same limit passed on the approved tree in 33.45 s and on Task 03 in 30.60 s.
- The unmodified headless interpolation test failed on Task 03 at 0.64 m, then at 0.62 m and 0.61 m on focused reruns. The matched unmodified base run passed. A scratch diagnostic added timing observations around the original assertion, leaving its threshold intact. This reproduced the same failure on the approved base (0.79 m) and Task 03 (0.48 m). Both sampled a roughly 1.6 ms wall interval after a much longer engine frame. The test remains red on Task 03. The probe diff and logs are included for a networking follow-up.
- The two-process scored round and damage scenarios passed with each peer as host. The first shared-Park scenario timed out under load. A separate unchanged-budget rerun passed with both hosts. The native Task 03 LAN capture independently passed countdown, GO and restart in both layouts.
- Normal project boot passed on the built-in circuit, the saved open route and Park. Each run drove with the OS keyboard, switched through all three cameras, opened the pause modal and resumed. Real Chromium 156.0.8078.79 ran the local WebGL2 export, keyboard/mouse driving and cameras, pause/resume/restart, and a live 800×600 resize. The earlier extended browser run also passed the four lighting presets, headlights and brake signals.
- The full logs include software-driver V-Sync warnings. Some runs printed resource diagnostics at engine shutdown. A verbose reproduction identifies the existing music playback and Ogg packet sequence for `night_drift.ogg`. The callback fixture also reports retained resources on the base.

## Performance

Matched sequential measurements ran after the local rendering checks exited, on the same software GPU. Both drivers use the production Oval, DAY, CHASE, 1280×720 and LOW shadows for the full-scene measurement. Each run warms up for 24 frames and measures 90. Callback figures are a separate 91-sample active HUD fixture. They measure CPU time in the HUD root's process/draw methods. Separate child draw callbacks and GPU work fall outside that CPU measurement.

| Measurement | Approved base | Task 03 |
| --- | ---: | ---: |
| Full-scene frame p50 / p95 | 166.75 / 229.91 ms | 165.99 / 213.35 ms |
| Median scene draw calls | 156 | 166 |
| Reported video memory | 64.50 MiB | 65.02 MiB |
| HUD root process p50 / p95 | 10 / 13 µs | 9 / 27 µs |
| HUD root draw p50 / p95 | 806 / 2,093 µs | 531 / 1,567 µs |

The final scene uses ten additional draw calls and about 0.52 MiB more reported video memory. The single pair showed a lower frame p95 and a shorter median root draw. The initial approved-base sample at checkpoint A recorded 302.34 / 369.21 ms, illustrating variation on this software renderer. Device FPS and physical GPU performance remain unmeasured. Raw series and engine descriptions are in [performance evidence](evidence/ui-v2/task-03/final/performance/).

## Input lifecycle findings for separate owner review

The same diagnostic was run against the approved tree and Task 03. A canceled screen-touch event releases precisely its own pointer. A synthetic focus-out/focus-in pair without an OS cancel leaves a held handbrake at 1. A genuine backend cancel after focus restoration returns it to 0. Physical Android focus delivery is unverified.

Touching Pause clears all driving axes immediately. The pause press returns from its signal and stores its own neutral pointer after the layer disabled input. If the finger is released during the modal, solo restart can retain that pause-zone entry. Both trees report `contacts[6].zone == "pause"` with all four axes at zero. A direct solo restart with GAS and the lever still physically held also retains both values on both revisions. The results handoff clears both contacts and hides the controls. Restart from results restores the HUD with zero contacts. The strict empty-contact and held-restart assertions remain red on both trees. See the [final lifecycle logs](evidence/ui-v2/task-03/final/logs/).

## Reproduction

Use an isolated `XDG_DATA_HOME` and a render display. Create /tmp/nw03 first. Replace the absolute output path with a writable local directory.

```sh
git fetch origin
git switch feat/v0165-ui-v2-gameplay-hud
git merge-base --is-ancestor 650760cd585efb0309b6bcb65b61f2440a2524ef HEAD
godot --version
godot --headless --path game --editor --import
OUT_DIR=/tmp/nw03 TESTED_SHA="$(git rev-parse HEAD)" godot --path game --audio-driver Dummy --resolution 1280x720 --script res://tests/ui_v2_hud_capture.gd
NW_PROFILE=mobile OUT_DIR=/tmp/nw03 godot --path game --audio-driver Dummy --resolution 720x1280 --fixed-fps 60 --script res://tests/ui_v2_hud_states.gd
NW_PROFILE=mobile OUT_DIR=/tmp/nw03 godot --path game --audio-driver Dummy --resolution 720x1280 --script res://tests/ui_v2_hud_lan.gd
godot --path game --audio-driver Dummy --script res://tests/ui_v2_hud_contract.gd
python3 docs/dev/handoffs/evidence/ui-v2/task-03/verify_touch.py
python3 tools/check_project.py --base-ref origin/main
python3 tools/check_large_files.py
python3 -m unittest discover -s tests -p 'test_*.py' -v
bash tools/run_godot_checks.sh
```

Use `NEGATIVE=clip` and `NEGATIVE=semantic` to exercise rejection. The separate lifecycle reproduction is `ui_v2_touch_contract.gd` at 720×1280. Whole-race timings use `ui_v2_hud_perf.gd` at 1280×720. Root callback timings use `ui_v2_hud_cost.gd --fixed-fps 60`. For a fresh baseline, put the same measurement scripts into a detached worktree of the approved SHA.

Task 04 owns integrated acceptance, physical Android multitouch, a real Xbox controller, two phones on Wi-Fi, final builds and stamping. The task-local checks are ready for Task 04 to register after integration. The shared suite, ledger and changelog retain their existing contents.
