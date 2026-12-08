# Drift Park and Replay Studio UX

**WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Media Workflow 2.1. Model GPT-6.2-Sol.

**CONTENT_PLAN** Capture the production Park vertically from above. Keep the complete site, the container yard, and separate meter-scale derivatives. Check the pause panel, temporary replay, file isolation, return to the same running session and timeline responsiveness.

## Integration

Base `816af05ca19823a502e7f4aab2ea1d99df5c7b0b` from Replay Studio draft #140. Solo Park adds **REPLAY** to the pause panel after it has a playable take. The Studio opens a copy through the last complete sample, borrows the current venue and restores the same paused session. The player can resume from the same car pose, clock and score. **SAVE REPLAY** is independent. Shared LAN Park continues to use its existing session behavior. The take format and venue geometry are unchanged. Park props display their live positions at the point of entry. Moving props have no historical stream.

The loading card appears before the Park builds and closes after venue, player, lighting, recorder and required spawn setup are available. The race waits one rendered frame before lifting the card. Compare Winter #150 at `ee31b497f5f375730e0dfcc6473cfe31cd38bdbd`. It already owns Winter Free Drive capture and the separate `save_park_clip` path. In the combined source, keep #150's season selection, `WinterFX.setup`, `snow_pass.place()` and its existing snow journal. Call `_prepare_park_snow()` after `snow_pass.place()` and before enabling the driver or declaring the venue ready. The hook calls #150's existing `WinterWorld.update_snow_view` with its configured `snow_quality`. Its snow journal supplies the time bound when taking a snapshot. Retain #150's snow playback effects and the Park ribbon and smoke changes when resolving the shared replay effects file. A scratch checkout of #150 exercised the hook at the real spawn. Fresh snow had no dirty atlas pages to upload. The combined #140, #150 and Black Box runtime still needs integration coverage.

## Targeted QA

- Linux Godot 4.7.2, portrait 405 × 720 in native GL, plus headless. Verified no file on open, explicit saving, original Park clock, pose and score on return, the same recorder continuing, deterministic rewind and seek, and Photo Pro with Car Swap. Native process teardown reported resource warnings after assertions.
- Native rendered Park loading card appeared before readiness and was removed once the venue and recorder were ready. Existing Studio regression framed 1,800 samples with zero blocked, offscreen or unscheduled frames on its fixture. Photo Pro regression passed.
- An 81.575-second saved Oval take produced median first-stage setup of **237 → 169 ms** over three headless runs. Opening no longer plans both FPV flights. A cold direct 72 s jump measured **45 → 54 ms** because it now also builds the needed FPV plan. A dragged seek avoids rebuilding effects for every slider change and prepares intervening AUTO shots one per update before committing the selected frame. Sixteen repeated direct reconstructions originally cost 35.6 ms median. The final reconstruction after a drag cost 1.9 ms median, apart from cold AUTO shot preparation. These are CPU measurements on Cloud Linux, separate from device rendering time.
- Android and a complete combined Winter/Black Box build were not exercised.

## Orthographic survey

Production Park scene, DAY grade, camera straight down, screen top points toward world −Z. The clean frames have no driving HUD or player car. Both are PNG 4096 × 4096. The full square covers **930 × 930 m** at world center X/Z **4, −210**. The container square covers **196 × 196 m** at **260, 115**. The scale images carry 100 m and 25 m bars respectively.

**CONTENT_STATUS** `READY_FOR_EDIT`. [Private verified PNGs](https://drive.google.com/drive/folders/1JzGQmNGQI9h_JksV8Z2nJu4qD85nW8gi). STORY and manifest are included separately in the integration handoff. No Park layout assets are part of the patch.
