# Portrait layout and full screen review

[Download the screen gallery](nitro-wheelz-ekrany.zip). Extract the ZIP and open `index.html`, or browse the folders `telefon` and `komputer` directly. The ZIP contains 55 matched screen states and 110 runtime captures, along with two comparison images. Settings, Developer, Garage, Livery, Tuning, the map editors, saved-track dialogs, Park, multiplayer and the race are included.

The portrait main menu shows all six illustrated routes and both shortcuts at 720×1280. All eight actions stay on screen at the three portrait sizes in the automated polish test. The existing touch rectangles extend around the smaller button faces. Settings, Developer and the Creative Tools share the existing Exo 2 design system. Developer's control column aligns with its option descriptions. The switch face is 45 design units high within an 88-unit touch target. Long option lists retain an independent scroll area and keep Back visible. The portrait driver look can still be saved using the same four controls.

- [Main Menu visual reference, previous implementation and current runtime](porownanie-menu.jpg)
- [Developer Graphics before and after, including its render profile list](porownanie-developer.jpg)

## Capture context

- Common owner-approved Task 01 base `650760cd585efb0309b6bcb65b61f2440a2524ef`
- Previous menu and Developer code `8710ed0eff4528e4b15cd2c30cbf3317ca6ddc6f`
- Captured production source `7c4812b793ebefa1dcc8a40647982d41c10c7b1e`
- Approved reference on `design/ui-ux-v2` at `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`
- Godot 4.7.2, OpenGL Compatibility, Mesa 25.0.7 llvmpipe, Xorg on Debian 13
- 720×1280 with simulated top and bottom safe areas of 54 and 42 design units, 1280×720 desktop
- Native game scenes with isolated QA records and tracks. The race captures use Shin-Kawa, the multiplayer room uses a loopback connection, and host adapter addresses are masked in the gallery. The editors use the existing Shin-Kawa and generated-terrain test fixtures.

Physical Android, controller hardware and two-device LAN were not exercised. The 9:16 portrait screenshots show the real Godot layout in a simulated viewport.

## Runtime checks
- [Shared Godot runner](logs/godot-suite.txt) covered the entire registry and the three loopback LAN runs in two phases. The first phase stopped at a Vehicle control test written for the earlier Developer menu. The revised test asserts the option, the effect and the existing no-records condition.

- [Focused verification](logs/focused.txt) covers the layout at seven window sizes, desktop input and focus, Android touch and Back behavior, avatar editing and persistence, loading and Creative Tools. Native portrait and landscape captures exercised the full Developer setup including selecting a renderer choice with Enter and closing the chooser with Back.
- [Project and protected asset gate](logs/project.txt) and [Python negative controls](logs/python.txt) passed.
- [Local Linux export runtime](logs/linux-runtime.txt) and [23 OCR tests](logs/linux-ocr.txt) record the automated desktop run, the fresh-frame retry check and its negative control.
- [Frame samples](logs/frame-samples.txt) record 180 frames per page, after a 35-frame warm-up, at 720×1280 on the same software-rendered host. The samples describe this host only. No measurements were made on a phone.

| Page | Frame p50 before → after | Frame p95 before → after | Peak draw calls before → after | Approx. texture MiB before → after |
|---|---:|---:|---:|---:|
| Main Menu | 27.50 → 19.36 ms | 44.55 → 30.46 ms | 112 → 95 | 27.09 → 25.89 |
| Developer Diagnostics | 32.03 → 26.65 ms | 47.80 → 40.89 ms | 149 → 118 | 26.86 → 25.54 |

Both frame probes printed the same two remaining resources warning during shutdown. The [checksum file](SHA256SUMS.txt) covers the downloadable ZIP and the evidence files.
