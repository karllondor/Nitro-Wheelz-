# v0.1.63 Task 04 — Web audio performance and engine audio lifecycle

```text
ISSUE / CLAIM / OWNER:     Task 04 (owner QA: Web engine audio stutters at idle, engine audible + stuttering during LOADING TRACK,
                           native Linux frame drops). Owner: Lead Developer integrates. No GitHub issue claimed (none provided).
MODEL / TOOL VERSIONS:     Claude Sonnet 5.5 (claude-sonnet-5-5). Godot 4.7.2.stable.official.ed1daf0bf (pinned version, Linux x86_64,
                           Web no-threads release template 4.7.2). Chromium 158.0.8127.36 headless (Playwright), SwiftShader WebGL.
BASE BRANCH + SHA:         qa-channel @ ff2926944f0d76a8df63368ef9394c743e6846b8 (v0.1.62)
WORK BRANCH + HEAD SHA:    fix/v0163-audio-performance @ see the final line of this file / the delivery message
OTHER OPEN PRs REVIEWED:   not reviewable here (gh pr/issue list needs GraphQL, refused in this environment). Paths touched are only
                           audio / overlay / audio tests / this handoff; race.gd, boot.gd, HUD, rendering, physics, terrain NOT touched.
```

## 1. Summary (read this first)

| Owner symptom | Finding | Fixed here? |
|---|---|---|
| Engine audible + stuttering during LOADING TRACK | Confirmed. Playback started in `_ready()`; the main thread then built the scene and generated terrain for seconds, so the engine played over a starved driver. Measured: baseline Web, engine audible 18/18 frames while the real output was **93.8 % gaps** (longest 1678 ms); native, 132 generator underruns in the loading phase. | **Yes.** The engine is created silent and starts on `activate()`. Even with the unchanged race.gd it now waits for the terrain (auto-gate). New code: audible 0/17 (Web) and 0/12 (native) frames while loading. |
| Web engine audio stutters even at idle | Root cause measured, and it is **not** the synth or the generator buffer. In the single-threaded Web export the audio driver is mixed on the main thread, **once per frame and only ~23 ms of audio per frame** (default `output_latency.web`). Any frame longer than ~25 ms leaves a gap in the output, while the generator ring never underruns (0 underruns in every run). | **Partly.** Cannot be fixed from `scripts/audio/`. One project setting fixes it (below). Diagnostics now show it live. |
| Native Linux frame-rate drops | Audio is **not** the cause: 0.36–0.49 ms per 60 fps frame (2.1–2.9 % of one core). Overlay on the real race scene (software GL, 10 fps): audio 2.7 ms/frame of a 107 ms frame, process 111 ms, 217 draw calls, 1347 objects, 209k primitives. | n/a (rendering) |

**Recommendation for the Lead (needs owner approval, file not mine): add to `game/project.godot`**

```ini
[audio]

driver/output_latency.web=150
```

Measured effect (new code, isolated audio + artificial main-thread load, real browser output tapped):

| frame time | default (50 ms) silent output | `output_latency.web=150` silent output |
|---|---|---|
| 16.7 ms (60 fps) | 0 % | 0 % |
| ~34 ms (30 fps) | **31.5 %** | **0 %** |
| ~65 ms (15 fps) | **63.7 %** | **0 %** |
| ~105 ms (10 fps) | **77.8 %** | **14.2 %** |

Cost: about +100 ms output latency for **all** Web audio (music included). The engine ring already queues 186 ms, so the engine is the least sensitive sound. Not applied by me; headless Chromium evidence only (see limitations).

## 2. Integration instructions for Lead Developer (race.gd)

Two lines are the whole change. The old behaviour is kept if you do nothing (auto-gate, below), so this is optional but recommended.

```gdscript
# race.gd _ready(), where the audio node is created (currently ~line 156)
sfx = AUDIO.new()
sfx.name = "Car audio"
sfx.auto_activate = false                         # NEW: stay silent until we say so
add_child(sfx)
sfx.configure_engine(CARS.engine(CARS.selected())) # same as sfx.synth.apply_profile(...), the old call also still works
...
if not track.pending_terrain.is_empty():
    await _load_terrain()
sfx.activate()                                    # NEW: engine starts cleanly here (idempotent)
if net != null:
    net.report_scene_ready()
```

* Hook point: **immediately after `await _load_terrain()` returns** (race.gd ~line 202), before `net.report_scene_ready()`. For tracks without terrain loading the line runs straight away.
* `activate()` queues the idle engine, then fades the volume in over 0.35 s (so no click, and a long first frame after loading is covered). It is idempotent, returns `true` only on the call that started the engine, and emits `activated`.
* **Without any race.gd change** (auto-gate): the node starts itself on the first frame where its parent has no `track.pending_terrain`. So the unchanged race.gd already stays silent during LOADING TRACK. It reads exactly one property of the parent (`track.pending_terrain`); a parent without it (tests, garage) starts on the first frame.
* Put `activate()` as late as is natural: the first frame after the loading card closes can be very long. In the native probe that one frame (377 ms, software GL) caused 33 underruns, after which the adaptive fill grew (4095 → 6142 frames) and the count stayed flat.

### Lifecycle verified (code reading + tests; see section 5)

| Situation | Behaviour |
|---|---|
| Created / configured | Silent: player registered but volume −60 dB, nothing synthesised or queued (test: zero blocks, ring empty). |
| LOADING TRACK | Silent (auto-gate or `auto_activate=false`). |
| Pause menu (`race.gd _toggle_pause` → `pause_audio`) | Player paused, synthesis stops, state kept; resume continues seamlessly (existing regression test passes unchanged). |
| Restart (`_reset_run` → `reset()`) | Quiet idle, transients cleared, un-muted; engine stays active. |
| Results screen (`_show_results` → `silence()`) | Muted, synthesis stops. A later `drive_tick`/`reset()` un-mutes (unchanged). |
| Leave to menu / garage (`change_scene_to_file`) | Node leaves the tree: player stopped, stream released, freed (test: player freed). |
| Multiplayer (`net`) | One synth for the local car only; no remote-car audio exists. Engine idles during the countdown as before (activate before `report_scene_ready()`). `net_race_test` passes; `tools/test_net_rounds.py` NOT RUN. |
| `deactivate()` / `activate()` again | New explicit API: back to silent with an empty ring, restartable. |

## 3. API (all additions; nothing removed)

`NitroDriveAudio` (game/scripts/audio/drive_audio.gd):

* `activate() -> bool`, `deactivate()`, `is_active() -> bool`, `var state` (`State.CONFIGURED` / `State.ACTIVE`), signals `activated`, `deactivated`
* `var auto_activate: bool = true` (set `false` for fully explicit control), `configure_engine(profile: Dictionary)`
* `var activation_delay_s` (creation → engine start), `var perf` (`NitroAudioPerf`), `perf_report() -> String`
* **Tyre slip (read-only, no physics change):**
  * `var tyre_slip: float` (getter only), 0..1, updated by `drive_tick()`
  * `static func tyre_slip_from(speed_kmh, drift_angle_deg, handbrake) -> float` — the exact rule that drives the squeal, usable without a node
  * `func is_tyre_slipping(threshold = SLIP_MARK_THRESHOLD) -> bool`; `const SLIP_MARK_THRESHOLD = 2/30` is the value at |drift angle| = 10°, i.e. where `NitroDriveModel.is_drifting()` starts today
* Unchanged: `drive_tick`, `wall_event`, `wall_contact`, `pause_audio`, `reset`, `silence`, `debug_lines`, `synth`, `synth_player`, `synth_playback`, `synth_muted`, `audio_paused`; one `AudioStreamPlayer` child.

Behaviour changes to know about: `synth_playback` now exists from `_ready()` but is unfed until activation; the player volume starts at −60 dB and ramps to the unchanged −8 dB; the generator ring is 0.30 s (8191 frames) on every platform but the normal fill stays at the legacy 4095 frames (186 ms), so latency is unchanged unless underruns grow it; synthesis is always rendered in 368-frame blocks (see §4.4).

**Tyre marks (investigation, not applied):** race.gd marks use `model.is_drifting()` (forward motion, |drift| ≥ 10°, speed > 4 m/s). The squeal uses `tyre_slip_from()` (|drift| − 8°)/30, plus ≥ 0.6 when the handbrake is > 0.45 above 10 km/h. They agree at 10° but differ on handbrake slides below 10° (squeals, no marks) and on reverse/low speed. To make marks consistent, `_record_marks` can use `NitroDriveAudio.tyre_slip_from(model.speed_kmh(), model.drift_angle, handbrake) >= NitroDriveAudio.SLIP_MARK_THRESHOLD` (static, no audio node needed). That would change when marks appear (handbrake slides) — an owner/Lead decision; I did not touch race.gd.

## 4. Measurements

All raw output: `docs/dev/handoffs/v0163-task04-evidence/results.txt`; driver `web_probe.js`; screenshot `native_overlay.jpg`.

### 4.1 Synthesis cost (item 1)

Native (Xeon 2.3 GHz, Godot 4.7.2 GDScript, headless; `tests/audio_perf_profile.gd`). Cost is linear in block size (0.135 ms @128 frames … 2.55 ms @2646), per-block overhead is negligible.

| scenario (v0.1.62 baseline) | ms per 368-frame (60 fps) block | ms per audio second | share of one core |
|---|---|---|---|
| Lada idle | 0.368 | 22.0 | 2.2 % |
| Lada cruise load .5 | 0.369 | 22.1 | 2.2 % |
| Lada full + squeal | 0.455 | 27.3 | 2.7 % |
| Lada full + squeal + scrape | 0.485 | 29.1 | 2.9 % |
| V8 full / idle | 0.367 / 0.361 | 22.0 / 21.7 | 2.2 % |
| White Lada (turbo) full | 0.437 | 26.2 | 2.6 % |

Web (wasm, Chromium, `SYNTH.benchmark`): **34–41 ms per audio second** for all three profiles (3.4–4.1 % of a core, ≈ 0.57 ms per 60 fps frame; 2–3× native). Under SwiftShader contention the in-game counter read 33–46 ms/s. The synth is a small share of a frame on both platforms.

### 4.2 Optimisation (item 7) — bit-exact, modest

`engine_synth.render()`: Vector3/Vector2i member reads hoisted into locals (~20 per sample) and `absf`/`signf` calls replaced by comparisons. **Output is identical**: 7 golden digests (inline I4, V8, turbo profiles through idle/pull/shifts/limiter/lift-off/squeal/scrape/impact) match the v0.1.62 synth exactly. Interleaved A/B, same process, median of 5: idle 22.0→20.9 ms/s (4.9 %), full+squeal 26.7→25.2 (5.8 %), V8 22.0→21.1 (4.0 %), full+squeal+scrape 29.4→27.8 (5.8 %). **On wasm no gain was measurable** (baseline 33.8–41.0 vs new 34.0–34.7 ms/s, within run-to-run noise). I did not go further: anything larger (noise tables, lower rate, skipping filters) would change the approved sound; the synth is ≈ 2–4 % of a core, so it is not the bottleneck.

### 4.3 Underrun / starvation evidence (items 2, 3, 6)

Isolated audio (`tests/audio_load_sweep.gd`) with an artificial main-thread load, real browser output tapped by an AudioWorklet that counts silent 128-sample quanta. Baseline (v0.1.62) vs new are the same, because the limit is the driver, not the ring:

| extra load / frame time | driver consumption of real time (base / new) | **silent real output** (base / new) | generator underruns |
|---|---|---|---|
| 0 ms / 16.7 ms | 100 % / 100 % | 0 % / 0 % | 0 / 0 |
| 15 ms / 18.8 ms | 99 % / 99 % | 0.2 % / 0.5 % | 0 / 0 |
| 30 ms / 34 ms | 68 % / 68 % | **31.3 % / 31.5 %** | 0 / 0 |
| 60 ms / 64 ms | 36 % / 36 % | **63.7 % / 63.7 %** | 0 / 0 |
| 100 ms / 104 ms | 22 % / 22 % | **77.8 % / 77.8 %** | 0 / 0 |

Consumption is ~512 generator frames (≈ 23 ms) per main-loop frame regardless of frame length, i.e. a fixed chunk per frame. Silent share = 1 − consumption, which cross-validates the in-game metric against the real output. With `output_latency.web=150` see §1.

Real race scene, Web, `fuji_speedway_short` (terrain track), 480×270, SwiftShader (frames 2–5 fps, **not representative of a real GPU**):

| phase | baseline | new |
|---|---|---|
| LOADING TRACK | engine audible 18/18 frames, output 93.8 % silent gaps (longest 1678 ms) | engine **not** audible (0/17) |
| idle / drive | starved (87–97 % silent) because frames are 190–720 ms | same (the frame rate, not the audio code, decides) |

Native (Xvfb + llvmpipe, ~10 fps): baseline loading phase audible 14/14 frames, **132 underruns** (+91 in the next 3 s). New: loading audible 0/12; 33 underruns at the first frame after activation (a 377 ms frame), then the adaptive fill grew to 6142 frames and underruns stayed at 33 for the rest of the 18 s run (with the old 4095-frame ring the count kept climbing 33→50 at ~100 ms frames).

### 4.4 Buffer decisions (item 6)

* **Generator ring size alone does not help Web** (shown above: 0 generator underruns even with 100 ms frames while 78 % of the output is silent). Not a lever.
* Ring is now 0.30 s (8191 frames) everywhere; **normal fill stays at the legacy 4095 frames**, so native low-latency behaviour is unchanged. Extra room is used only after an underrun: target fill × 1.5 per underrun (cap ring − 1 block), shrinking ×0.9 after 30 s without one, never below 4095. Needed because with the old ring a slow-frame device had nowhere to grow. It also pairs with a larger Web driver latency (the driver then takes up to ~2048 generator frames per frame).
* Refill in fixed 368-frame blocks inside a time budget (6 ms native / 8 ms Web, ignored when the ring holds < 50 ms). Fixed blocks make the slow per-block modulation inside `render()` (wander, squeal drift, scrape smoothing) identical at 15, 30 and 60 fps; before it depended on the frame rate. At 60 fps the blocks are as before (~368 frames).
* Side effect: the ring now holds up to one block (16.7 ms) less than "always full" at times.

### 4.5 Diagnostics (item 2)

DEVELOPER > AUDIO DEBUG OVERLAY now shows: lifecycle state + start delay, synth ms/block (avg/p95/max), ms per audio second and core share, ring fill/capacity/target/lowest/ms buffered/growth, underruns (+ gap that caused the last), driver consumption % of real time (current/worst) and ms of audio taken per frame, frame time avg/p95/max and slow-frame counts, audio ms/frame, render stats (fps, draw calls, objects, primitives, process/physics ms), platform/Web/threads/driver latency, a one-line VERDICT (`OK` / `RING UNDERRUN` / `DRIVER STARVED`), and a frame-time graph with the driver quantum line. Redraws at 10 Hz; red lines mark problems. With the overlay on, a `NW_AUDIO …` line is printed every 2 s (browser console on Web). Screenshot: `v0163-task04-evidence/native_overlay.jpg`.

## 5. Tests

| Test | Result |
|---|---|
| `audio_lifecycle_test` (NEW) | PASS: silent+unfed, explicit idempotent activate + fade, auto-gate with pending terrain, pause/resume/silence/restart/deactivate/re-activate/free, 368-frame blocks, budget stop, adaptive fill growth/shrink/floor, perf + overlay lines, tyre-slip rule. **Negative control:** with the loading hold removed it FAILS ("audio must stay silent while the terrain is pending"). |
| `audio_synth_golden_test` (NEW) | PASS (7 digests = v0.1.62 samples). **Negative control:** changing one coefficient (0.55→0.56) FAILS all digests. |
| `engine_audio_test`, `audio_regression_test`, `garage_audio_test` | PASS unchanged |
| `smoke_test`, `loading_screen_test`, `results_screen_test`, `driving_test`, `net_race_test`, `park_tutorial_test`, `android_ux_rescue_test` | PASS (race scene with the new audio) |
| `tools/check_project.py` | PASS |
| Full `tools/run_godot_checks.sh`, CI | NOT RUN |
| Android device, real Web hardware, Firefox/Safari, listening test, multi-hour soak | **NOT RUN** |

**Please register the two new tests** (not my file) by adding `audio_lifecycle_test audio_synth_golden_test` to the spec list in `tools/run_godot_checks.sh`. Both run in a few seconds and print no engine errors. Run manually:

```bash
godot --headless --audio-driver Dummy --path game --script res://tests/audio_lifecycle_test.gd
godot --headless --audio-driver Dummy --path game --script res://tests/audio_synth_golden_test.gd
```

Developer tools (not in the suite): `tests/audio_perf_profile.gd` (cost table; `-- golden` prints digests), `tests/audio_load_sweep.tscn` and `tests/audio_race_probe.tscn` (Web or native; URL/`--` args `levels=`, `secs=`, `idle=`, `drive=`, `bench=1`, `overlay=1`, `shot=`), `v0163-task04-evidence/web_probe.js` (node + Playwright: serves a Web export of those scenes, unlocks audio, taps the real output). They work with both old and new audio code, which is how the baseline was measured. To reproduce on a Web export: set `run/main_scene` of a scratch copy to one of the probe scenes, export Web (no threads), `node web_probe.js <export_dir> 150 "?levels=0,30,60,100&secs=5" 480 270`.

## 6. Limitations and risks

* **All Web numbers are headless Chromium 158 with a null audio sink and SwiftShader.** The mechanism (fixed driver chunk per frame) is solid and cross-validated, but the exact frame times where it bites, and whether Firefox/Safari behave the same, are unverified. Verify the project setting on the owner's real browser/device with the overlay (`DRIVER STARVED` verdict) before promoting.
* `Time.get_ticks_usec()` on Web is coarse (~0.1 ms without cross-origin isolation); synth per-block timings there are statistical.
* The audio code **cannot** stop the Web output gaps at default driver latency; if frames are > ~25 ms the owner will still hear them. Fixes: the project setting above, shorter frames (rendering), or a separate-thread audio path.
* Not adopted (evaluated): worker-thread synth (native needs none: 2 %; Web build has no threads); a bigger generator ring alone (no effect); baked loops / sample playback (changes the sound). **If the latency setting is not enough**, the robust Web fix is porting the synth to a JS AudioWorklet (runs on the browser audio thread, immune to main-thread stalls); that is a reimplementation with sound-character risk and needs owner approval.
* The first frame after loading can be very long; the fade-in hides most of the effect, and any underrun there makes the adaptive fill grow (it shrinks after 30 s).
* Sound character: DSP is sample-identical (golden); the frame-rate-dependent slow modulation is now frame-rate independent (≈ identical at 60 fps). No listening test was run; the owner must confirm by ear.
* Hold-the-engine behaviour in multiplayer is unchanged (engine idles during the countdown).

## 7. Files

Changed/added (all inside ownership): `game/scripts/audio/drive_audio.gd`, `engine_synth.gd`, `audio_perf.gd` (new), `game/scripts/ui/audio_debug_overlay.gd`, `game/tests/audio_lifecycle_test.gd`, `audio_synth_golden_test.gd`, `audio_perf_profile.gd`, `audio_load_sweep.gd/.tscn`, `audio_race_probe.gd/.tscn` (+ `.uid`), this file and `docs/dev/handoffs/v0163-task04-evidence/`.
Not touched: race.gd, boot.gd, HUD, rendering config, physics, terrain, project.godot, version metadata, CHANGELOG/HANDOFF.md/WORK_STATE.json. No APK exported, no PR opened, nothing merged, no release workflow triggered.

## 8. Next safe action

1. Lead: apply the two race.gd lines (§2); decide on `audio/driver/output_latency.web` (§1); register the two tests.
2. Owner: on a real browser/phone, enable DEVELOPER > AUDIO DEBUG OVERLAY, check the VERDICT line at idle and during LOADING TRACK, and confirm by ear that the engine is silent while loading and starts cleanly.
3. Optionally decide whether tyre marks should follow `tyre_slip_from()` (§3).
