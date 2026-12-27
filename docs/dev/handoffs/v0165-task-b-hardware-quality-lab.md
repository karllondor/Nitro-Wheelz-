# v0.1.65 Task B — Hardware, Quality and LAB Lifecycle

Base `qa-channel` at `49a888eaec43a7689fd55853491ec5d61917da88` (v0.1.64). Branch `fix/v0165-hardware-quality-lab`. Requested execution profile GPT-6.2 Sol / High, Codex. The runtime identifies itself as Codex based on GPT-6. [Owner scope](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7346434759) · [Rendering claim and UI coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7347338596)

## B1 — Application session

`552133a7c94048218a9971c5fd6348882dfd2839` moves LAB ownership from a race instance to the existing Developer settings API. Selecting LAB stages and reads back AUTO, atomically replaces the Developer config and reads AUTO from its final path before enabling the experiment in memory. A failed write rejects the new selection. Ordinary selections save normally. Selecting any ordinary profile or resetting Developer defaults ends LAB. A cold process ignores LAB indices saved by earlier builds. Each race reads the session choice on bind, including after returning through the main menu. Scene teardown can release large render resources while preserving the selected experiment for the next race.

The focused test drove a race restart, all cameras and time presets, application pause/resume notifications, a return to Boot, a different track and car, and Park free drive. Separate Godot processes read back AUTO after LAB and all five persistent profiles. A directory at the staging path denied the AUTO write and the next race used the prior production profile. [Focused log](evidence/v0165-task-b/focused-godot.log)

## B2 — Hardware and diagnostics

`8774778cc348f1a17936573cd2b125ba40be148c` checks Android `Os.sysconf(_SC_PHYS_PAGES)` and multiplies by the OS page size. Bionic reads `sysinfo.totalram`, the RAM addressable by the system. Fallback reads only `MemTotal` from `/proc/meminfo` and converts KiB to bytes. Neither source adds swap, zram or Android memory expansion. Godot 4.7.2 on Android inherits Unix's procfs reader, which returns `physical=-1` when the read or expected tokenization fails. The specific failure on the owner phone still needs a fresh device log. The QA baseline combined unavailable and below-threshold readings in one error message. [Godot Android inheritance](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/platform/android/os_android.h) · [Godot Unix memory reader](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/unix/os_unix.cpp#L546) · [Android Os.sysconf](https://developer.android.com/reference/android/system/Os#sysconf(int)) · [Bionic page counters](https://github.com/aosp-mirror/platform_bionic/blob/master/libc/bionic/sysinfo.cpp)

The native Compatibility policy retains D16, the physical RAM floors, live viewport limits, independent mobile 16K qualification, and the 8.4 MP supersampling budget. GPU qualification incorporates texture limits, source renderbuffer limits for supersampling, a depth storage allowance, a complete shadow framebuffer, observed MSAA and a race p95 at or below 33.3 ms. The record must match the engine, game version, OS, device, adapter and driver context. Explicit HIGH can reach 8192 with a matching HIGH record. ULTRA can reach 8192, or 16384 with an ULTRA 16384 record. AUTO retains its baseline. The LAB atlas-only and supersampling variants use separate workloads.

Logged fields include the selected option, resolved profile, requested and submitted atlas, prior verified atlas size, current observed atlas, physical memory and source, live viewport limit, recorded texture/renderbuffer limits, qualification result and fallback reason. GLES Compatibility lacks public getters for the live directional depth attachment or the 3D framebuffer's samples. In-game diagnostics show the configured 3D dimensions and AA request and leave current native observations null. Godot-tracked video allocations exclude the directional atlas. [Stock LAB fallback screenshot](evidence/v0165-task-b/lab-fallback.webp) · [Native observations and timing](evidence/v0165-task-b/native-gl-and-timing.json)

## Native capture results

Godot `4.7.2.stable.official.ed1daf0bf` on Debian 13 x86-64, X11 dummy screen, Mesa 25.0.7 llvmpipe, 960 × 540. Fixed white Lada, Fuji Speedway Short, CHASE, Golden Hour. The atlas ladder uses the same kerb station and tree shadows. The supersampling ladder uses the same spawn and fixed 4096 atlas, with tree shadows off. Each row has 24 wall-clock frame intervals after warmup. Native observations were taken at the real GL depth texture and renderbuffer calls. `GL_MAX_TEXTURE_SIZE`, `GL_MAX_RENDERBUFFER_SIZE` and both `GL_MAX_VIEWPORT_DIMS` were 16384.

| Atlas-only run | D16 framebuffer | D16 storage allowance | Process peak RSS | Median / p95 |
| --- | --- | ---: | ---: | ---: |
| 4096 | Complete | 32 MiB | 1031.8 MiB | 278.0 / 345.3 ms |
| 8192 | Complete | 128 MiB | 742.9 MiB | 341.6 / 722.8 ms |
| 16384 | Complete | 512 MiB | 1128.2 MiB | 374.4 / 477.8 ms |

RSS is whole-process host memory. Godot separately reported about 79.3 MiB in tracked render allocations across this ladder. The timing variance and RSS variation are software-run observations. Each row exceeds the qualification frame-time budget. [Matched atlas screenshots](evidence/v0165-task-b/shadow-atlas.webp)

| Supersampling-only run | Observed 3D MSAA buffer | AA requested / observed | Godot-tracked render memory | Median / p95 |
| --- | ---: | ---: | ---: | ---: |
| 100% | 960 × 540 | 2× / 4× | 81.3 MiB | 352.4 / 440.3 ms |
| 150% | 1440 × 810 | 2× / 4× | 96.1 MiB | 564.5 / 590.2 ms |
| 200% | 1920 × 1080 | 2× / 4× | 116.9 MiB | 798.5 / 923.4 ms |

At the reported phone resolution of 1080 × 2400, 150% requests 1620 × 3600 (5.832 MP) and passes the pixel-budget check. 200% would request 2160 × 4800 (10.368 MP) and falls back to 100% under the 8.4 MP budget. This is a policy result. The owner's v0.1.64 screenshots show 34–41 FPS in individual samples and 4096/16384 submitted. Sustained phone frame times, thermal behavior, physical RAM readback, GPU limits and actual allocation are pending. [Matched supersampling screenshots](evidence/v0165-task-b/supersampling.webp) · [Owner baseline](https://github.com/karllondor/Nitro-Wheelz-/blob/892bf215825e8f861da19913767ffd579d14b399/docs/dev/owner-qa/v0164-mobile-quality-20261201/README.md)

## Reproduce and qualify

Run captures in a disposable Godot user-data directory. Set up the pinned Godot engine, a native GL display and the existing `observe_gl.c` GLX observer as in the previous shadow handoff. Keep timing intervals separate from screenshots and GL trace writes. The atlas capture accepts an explicit testing override. Establish the smaller allocation and the device's independent storage allowance before testing a larger tier. The supersampling capture holds shadow state fixed and accepts `CONFIGS='native:msaa=1,scale=1;ss150:msaa=1,scale=1.5;ss200:msaa=1,scale=2'` with `BENCH_FRAMES=24 BENCH_WARMUP=8`. [Atlas capture commands and GL observer](v0164-task01c-evidence/reproduction.md) · [Image capture entry point](../../../game/tests/task01d_capture.gd)

Collect Android limits and attachments on the handset's actual GLES driver with native instrumentation. For an atlas observation record GL depth width, height, format, framebuffer completeness, viewport/texture/renderbuffer limits, and the 3D MSAA storage dimensions and sample count. Pair these with a matching completed race capture. Use the same fixture logic at the native phone resolution with trees on and overlays off. For performance, add repeated motion runs and compare warm and sustained frame-time and memory behavior. The historical importer writes the older schema. Use the Task B importer for the current policy.

```bash
python3 tools/qualify_render_hardware.py \
  --run /path/to/capture.json /path/to/native-observations.log \
  --budget-mib 128 \
  --output '/path/to/godot-user-data/nitro_shadow_qualification_v0164.json'
```

The budget in this example is the D16 8192 allowance. Supply the device's independently determined allowance. Repeat `--run` to merge matching pairs. `LAB/16384` uses the atlas-only 2× AA request. `ULTRA/16384` uses the ULTRA 4× request and needs its own measurements. The report retains the worst tested p95 and is kept local to the installation. The importer rejects the llvmpipe evidence included here.

## Check status and integration

| Check | Evidence |
| --- | --- |
| Foundation and protected assets | **PASS** locally against `origin/main`. |
| Focused Godot lifecycle, cold processes, failed persistence, Android byte conversion, missing and insufficient RAM, failed or stale GL qualification | **PASS** on the pinned headless Linux runtime. |
| Native Linux Compatibility allocation and AA instrumentation | **PASS** on llvmpipe for the observed allocations and dimensions. **FAIL** against the 33.3 ms performance budget. |
| Full Godot, Android export and Linux/Windows export plus Linux runtime | Follow the Checks tab of the Task B draft PR for the exact-head CI outcomes. |
| Owner Android lifecycle, physical GLES qualification, thermal and host/GPU memory behavior | **NOT RUN**. No handset available to this session. |
| Hardware-backed desktop GPU, Windows runtime, Web | **NOT RUN**. Web remains skipped on PRs. |

The approved menus can keep calling `DEV.set_value("developer", "shadow_quality", index)` and reading `RENDER.shadow_quality()`. The setter now returns an `Error`. On a failed LAB write, the UI should resync its existing selection control from `RENDER.shadow_quality()` and give a concise save error in the existing status area. The existing LAB help can say “Until the app closes. Restarting the app restores AUTO.” The owner-coordinated UI branch owns those changes. [UI handoff](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7347338596)

Task C should fetch the approved integration SHA and confirm ownership before touching race environment or render quality. Match the owner's submitted 4096 workload for the first shadow continuity comparison, and capture the actual submitted atlas and any native allocation evidence. The owner-approved DAWN and GOLDEN HOUR angles are tracked by Task C. [Task C owner direction](https://github.com/karllondor/Nitro-Wheelz-/issues/48#issuecomment-7346433853)
