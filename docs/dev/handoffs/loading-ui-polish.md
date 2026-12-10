# P3 · Drift Park loading and first profile save

**Scope** Draft #140 on `agent/replay-studio-2-1`, from `3d45ed245b0c326f17d3e22560ec80c69a9af00f`. [Owner QA on POCO M7 Pro](https://github.com/karllondor/Nitro-Wheelz-/pull/140#issuecomment-7587553215).

**WORKFLOW_REF** Media Workflow 2.2 and Drive configuration from `main@7a96eea7453bc14135943d0c47546584bcced777`.

**CONTENT_PLAN** Compare the same Park entry in portrait with a stable graphics profile. Record the loading draw gaps, readiness and three wall-clock seconds of held throttle. Check the real Welcome form through failed persistence and a successful retry.

## Implementation and integration

- One loading card and animation clock follow the Park transition. The packed race scene loads on a worker on native platforms. Park site construction uses the existing budgeted step runner. Containers and planting run in batches with the same build order and random seed. Preserving existing Park layout tests is part of the gate.
- The Park camera first renders with the selected lighting and the car at its spawn. The Park reuses the existing audio generator and primes it before driving. The HUD, touch, tyres, smoke emitters and recorder are set up before release. AUTO graphics measures frames after the venue is ready. Web uses Godot's synchronous resource fallback with the same sliced scene setup.
- Keep Winter #150's `winter_fx.setup`, `snow_pass.place`, shelter tags and `prepare_winter_render()`. The Park awaits that method under its existing card when available. Keep #150's local loading wrapper for standalone non-Park Winter tracks. The Park fallback still primes the existing atlas when the renderer preparation hook is unavailable.
- Keep the existing terrain readiness gate and #131's staged terrain builder. The Park site remains its own fixed scene. The profile action uses the existing control theme and checked atomic persistence after the feedback frame. A failed write keeps the entered name. Replay, Photo Pro and Black Box systems remain in their existing modules.

## Verification

Native Linux Godot 4.7.2, OpenGL Compatibility and Mesa llvmpipe, portrait 405 × 720, **MEDIUM with MSAA off**, separate user data, shared Mesa cache. The probe follows the normal Boot-to-Race scene transition, samples rendered frames, then holds throttle for three wall-clock seconds. The Winter sample uses the P3 code in a scratch combination with #150 at `945ba1309b13134f6831ad23998e1406ab8864ba`. The #131 source comparison used `ecd86069117a72cc59d614d613152a7ad48638a9`.

| Sample | Ready | Covered draw gaps p95 / max | Drive frame time p50 / p95 / max |
| --- | ---: | ---: | ---: |
| SUMMER before | 2.65 s | 1,658 / 1,658 ms | 48 / 65 / 443 ms |
| SUMMER after | 2.86 s | 36 / 869 ms | 43 / 63 / 96 ms |
| WINTER after | 2.62 s | 26 / 936 ms | 43 / 56 / 126 ms |

The native Park card kept the same instance across the scene change and cycled through all three dot states. The largest remaining covered draw gaps were at initial renderer submission. A separate fresh AUTO run also showed much larger software-renderer stalls. The SUMMER sample took 0.22 s longer to reach readiness and reduced the worst first-drive gap from 443 ms to 96 ms. Native probes logged teardown resource warnings after reaching their assertions. Physical Android timing remains unmeasured.

- **PASS** Profile from fresh user storage, pressed/busy feedback, duplicate submission, real failed write, name retention and retry, then successful transition. Native mouse press and headless form paths were exercised.
- **PASS** Targeted driver/player profile, main menu, Park layout, Park site, Park navigation temporary Replay/return, loading screen and audio lifecycle checks. Godot import, 57 Python checks and the protected project asset comparison passed.
- **NOT RUN** Physical Android cold start and touch, actual audio listening, Web runtime, and the combined QA70 binary. The integrator should repeat SUMMER and WINTER from a fresh launch on the Owner's device under QA70, including the reported MSAA profile and a MEDIUM/MSAA OFF control run.

**CONTENT_STATUS** `NO_MEDIA_NEEDED`. The changes are timing and error handling in existing approved UI. Render timing and input assertions are the evidence for this follow-up. **STORY**, **MANIFEST** and **DRIVE** have no new media entries. **BRAKI** Physical QA70 evidence.
