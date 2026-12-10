# Nitro Black Box 1.1

## On the phone

1. In a QA or LAB build, open **Developer Mode → Diagnostics → Black Box recording**, select **ON** and relaunch. Recording starts with the next session. To stop it, select **OFF** and relaunch. A fresh profile starts with recording OFF. The diagnostics panel shows the current session's state.
2. In race pause, either Track Builder or paused Replay Studio, tap **REPORT BUG**. During cinematic playback, hold the lower-left corner for 650 ms, press F8 or use the left shoulder button. The recorder freezes recent game history and saves a verified local ZIP immediately. In Developer → Diagnostics → Diagnostics Center the same action is available.
3. Inspect the game screenshot. Attaching it requires switching **INCLUDE SCREENSHOT** on. Check what is visible, including any names drawn by the game. The optional note shows the exact diagnostic words it will retain. Other words become `[…]`.
4. Tap **EXPORT ZIP**, select **Downloads** (or another local destination) in Android's document picker, then tap **Save**. Wait for **Export verified**. Open the selected ZIP in Files and use Files' Share action to choose a recipient yourself.
5. **Saved Reports** reopens incidents after relaunch with recording ON. Selecting a previous session creates a report from its last readable history. A session without a clean shutdown is labeled **interrupted/unknown**. The older incident ZIPs remain available as the rolling session history rotates.

Desktop builds with recording enabled support save-as and **Open local folder**. Browser delivery is unavailable. Standard stable exports suppress recording regardless of the saved preference. The side-by-side Android LAB has separate app data and carries the existing v0.1.69 versionCode.

## Investigating a visual incident

Open `manifest.json` and check the build, session, incident time, capture status and missing fields. Verify the file lengths and SHA-256 digests against the uncompressed members. The manifest inventories the payload. Its own ZIP entry has a ZIP CRC.

Read `events.jsonl` and `metrics.jsonl` in sequence order within that session. Match the last good and first affected frames to the camera mode, projection, position/rotation, near/far, track, scene, atmosphere, cloud state, configured viewport settings and shadow atlas request/submission. Look for scene teardown and discontinuities in node and resource counts. In Builder, compare tool, view, terrain seed, zoom/pan, rebuild counters and generation/adaptation times. A viewport image is a single observation. A rendering cause needs a separate reproduction on the affected renderer.

The **Event Log** searches the most recent 256 events, filters severity/category, displays up to 80 matching items, freezes scrolling and copies one sanitized selection. The live view samples while the diagnostic panel is closed and while the tree is paused. **System Info** also presents the existing System Back Log and touch overlay status. Its separate developer-preset action uses the existing developer tool and clipboard. The report does not contain that preset.

Recovery first saves another incident. Camera reset goes through the scene's camera controls. The safe profile selects LOW for the life of this process and restores the requested quality on toggle or relaunch. Outside a race a reversible viewport override reduces 3D scale and disables MSAA. Restore developer defaults uses the game's developer-settings store. Reload and Close warn about losing the current run or unsaved edits. In Replay Studio, reset restores the camera, Safe Graphics reapplies lighting, and reload rebuilds the player around the open take. On the qualified Android host, **Restart Game Process** requests a new process after saving an incident. **Close Game to Relaunch** gives launcher instructions.

## Archive and history schema

| Entry | Contents |
| --- | --- |
| `manifest.json` | Schema `black-box/1`, incident and session IDs, UTC timestamp, build identity, termination at capture, partial-history flag, capture status, unavailable build fields and counters from the latest sample, and per-member size/checksum |
| `events.jsonl` | One record per event. `seq`, `mono_ms`, UTC, session, severity, category, fixed message and typed fields. Engine records carry the safe site classification, line and occurrence count. Script and shader diagnostics use the types exposed by Godot Logger. |
| `metrics.jsonl` | One sample per interval, with the same sequence and clocks, measured values and game context. A metric can be null. |
| `context.json` | Context at marking, or the last readable context of a previous session |
| `screenshot.png`, `user_note.txt` | Explicit optional attachments |
| `README.txt` | Standalone agent triage instructions |

`fps` is the engine estimate. `frame_mean_ms` uses elapsed monotonic time and observed frame count. `physics_ms` measures Godot's physics work. Object, node and resource counts are engine counters. `godot_heap_bytes` is the tracked Godot heap where provided. `godot_render_alloc_bytes` is tracked rendering allocation. Zero/unavailable allocation counters and headless rendering measurements are exported as null. Process RSS, total VRAM, driver health, actual shadow allocation and observed MSAA sample count are unavailable. The viewport scaling and MSAA settings and shadow atlas requests describe configuration. App version, versionCode, channel and source commit come from the build stamp when available. Android API level uses the public SDK constant.

`user://black_box/sessions/<id>/` contains atomic session metadata and four numbered JSONL segments of up to 1,290,240 bytes each. Three sessions fit below the 15 MiB history ceiling. Routine serialization and writes run in a single ordered worker batch roughly every two seconds. Errors, explicit marking, backgrounding and shutdown wait for older batches and synchronously flush the remaining records. A hard process kill can lose the in-flight batch. Recovery reads a valid prefix of each segment. The engine queue allows 128 distinct pending errors, coalesces adjacent repeats and accounts for overflow. The disk queue allows 512 records and exposes its drop count.

`user://black_box/incidents/` holds standalone ZIPs outside rotating history. Each is staged and verified by reopening and hashing every member before rename. A verified unfinished stage can be recovered on startup. The 50 MiB incident limit reserves room for a staged ZIP and its headers. When capacity runs out, the player can export saved reports and explicitly confirm deletion. The game keeps existing verified copies on write or verification failure.

In Replay Studio, `context.json` includes `state.playback` and a `replay` object. It records the wire-format version, seconds, speed, camera mode and resolved camera, original and displayed catalog IDs, season where available, numeric time-of-day preset and typed effects. Time-of-day IDs are 0 dawn, 1 day, 2 golden hour and 3 night. The Studio also reports its allowlisted track, active render profile, shadow configuration and viewport scale/MSAA. These correspond to the playhead at the time of marking. The recording bytes, title, filename and cosmetic data stay with the player. Closing review resumes a previously playing take.

## Privacy boundary

The collector accepts game-context fields chosen by the adapter and explicit engine error classifications. Stock track/car IDs are allowlisted. A custom track is represented as `custom`. Raw engine text, arbitrary stack strings, printed output, input streams, private track titles, local personal paths and credentials are excluded from recording. Structured faults preserve useful classifications and safe numeric line numbers. PC raw Godot file logging is disabled to avoid a second persistent copy of unsanitized stdout. OS and rendering/API identity come from Godot and the Android SDK constant. No system-wide log reader, network uploader or additional Android permission is used. Android's native save dialog uses `ACTION_CREATE_DOCUMENT`. Godot 4.7.2 returns a document URI. The exporter writes the verified local bytes and reads the selected destination back for equality.

## Reusing the module

Copy `game/addons/black_box/` to a Godot 4.7.2 project. Register an early autoload extending `recorder.gd`. Implement `enabled_for_build()`, `build_identity()`, `scene_id()` and `game_context()` with fixed IDs and numeric values. Override `recording_requested()` for a host opt-in. The recorder owns the logger, process-always sampling, lifecycle and session writers. The host defines its UI, platform policy and reversible recovery actions. Nitro's adapter and UI are in `game/scripts/diagnostics/`. The collector neither loads Nitro scenes nor reads Nitro save files.

The project settings `black_box/sample_interval_ms`, `black_box/segment_bytes` and `black_box/incident_bytes` adjust the sampling interval and budgets. Values are clamped in the recorder. Defaults are 1000 ms, 1260 KiB per segment and 50 MiB for incidents.

## Reproducing the checks

Run from the repository root after importing the pinned project. Point XDG data/config paths at disposable directories for the general project suite. The Black Box Python runners isolate their own data.

```sh
godot --headless --editor --path game --import
python3 tools/test_black_box.py
python3 tools/black_box_endurance.py --mode both --seconds 3600 --cycles 30 --out /tmp/nitro-bb-endurance
python3 tools/black_box_endurance.py --display --quality MEDIUM --max-fps 0 --mode both --seconds 120 --cycles 18 --out /tmp/nitro-bb-render
bash tools/run_godot_checks.sh
```

The endurance driver uses the actual race, garage and terrain Builder, a fixed seed, alternating Oval/Shin-Kawa and three car IDs. It drives with throttle, changes cameras four times per race, tears scenes down, exercises MOVE/DRAW and zoom/pan, and takes comparable garage samples. The ON/OFF comparison reports median FPS and p95 frame-time changes. The 1.1 limits are at most 2% median FPS loss and 5% p95 increase. For at least twelve cycles the trend check compares post-warm-up medians over complete car rotations. Excess growth thresholds over the OFF run are zero nodes, two resources and one MiB of Godot heap. A failed trend identifies a follow-up measurement. It does not establish a leak's cause.

The LAB builder reads the committed Git tree and uses the installed pinned Android templates, SDK and local debug keystore. The two tests below use a separate test package and a disposable app profile. The ordinary LAB APK opens the normal game.

```sh
python3 tools/build_black_box_lab.py --out /tmp/nitro-bb-apk
python3 tools/build_black_box_lab.py --picker --out /tmp/nitro-bb-picker
python3 tools/android_black_box_picker.py --serial DEVICE --apk /tmp/nitro-bb-picker/*.apk --out /tmp/nitro-bb-picker-proof
python3 tools/android_black_box_endurance.py --serial DEVICE --out /tmp/nitro-bb-device
```

The Android picker verifier is intended for a disposable English-language emulator with Downloads selected. It confirms the synthetic filename, activates the native Save button, then independently reads Downloads and verifies the ZIP against the private copy. On this emulator it also selects the saved ZIP in Files, opens the Android Sharesheet and backs out before choosing a recipient. The release-policy test uses the pinned Linux release executable with `python3 tools/test_black_box_channels.py --template /path/to/linux_release.x86_64`.

The Android endurance runner installs each test APK, backgrounds/resumes the target and retrieves its private structured result. Source, seed, renderer and device should match for a performance comparison. Native sharing, graphics endurance and handset acceptance should be recorded separately from headless functionality.

The desktop runner's `--game-entry` option starts the normal game SceneTree with the fixture as an autoload in a disposable copy. This exercises the asynchronous Builder. Use `--display --game-entry --quality MEDIUM --max-fps 0 --seconds 600 --cycles 30` with the same renderer for all four legs. Run `--mode off` then `--mode on` into `--out /tmp/bb-perf/pair-1`. Reverse those modes into `/tmp/bb-perf/pair-2`, then run `python3 tools/black_box_endurance.py --balanced-only --out /tmp/bb-perf`.

The Android Debug workflow also accepts the opt-in `black_box_hour` input on manual dispatch. The dry run prebuilds the isolated fixtures, exercises native Downloads, then runs a 60-minute recording and order-balanced OFF/ON then ON/OFF trials on the same API 35 emulator (12 cycles, 120-second minimum each). It archives synthetic measurement JSON. Each runtime is checked against its actual wall clock, camera count, scene counts and lifecycle. The native harness sends HOME only after the first race is drivable and brings the same running game back before its next scene change. It waits for the normal Builder generation and verifies the map seed and build stage before interacting. The GitHub job preserves its measured result if the performance gate fails. Set `black_box_pairs=true` for the same four 12-cycle legs after a short preflight. New results also record the effective render profile, viewport dimensions, 3D scale, MSAA and submitted atlas at each race exit. A graphics mismatch prevents qualifying that comparison.

```sh
gh workflow run android-debug.yml --ref agent/astra/issue-130-black-box -f channel=qa -f black_box_hour=true
```

## Phone acceptance

Install the LAB APK linked in the issue handoff and turn recording ON as described above. Start an Oval or Shin-Kawa run, change camera and press **Pause → REPORT BUG**. Review the preview, leave it off for a private report, and save to Downloads. Confirm that Files opens the ZIP and offers Share. In Track Builder, mark a second incident and return to the existing edits. Relaunch the app and open the first ZIP from Saved Reports. Turn recording OFF, relaunch and verify that the current session is OFF and the reporting shortcuts are hidden. Record the LAB commit, Android version, picker result and observed visual behavior. A synthetic report is sufficient for this check.
