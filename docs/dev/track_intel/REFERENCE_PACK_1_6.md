# NITRO REFERENCE DRIFT PACK — REF LAB 1.6 (versionCode 7, 2026-12-17)

REF LAB 1.6 is 1.5 (versionCode 6) plus one fix from the owner's phone check of 1.5 (#164, 2026-12-16). It uses
the same package, `com.karllondor.nitrowheelz.lab.ref`, and the same signer, so it installs as an update. QA70,
STABLE and main are not changed.

Owner's words: „Wygląda ok trochę przycina na początku a tak to jest ok powinna się trasa załadować zanim skończymy
ładowanie i dojdzie do możliwości pierwszego przejazdu.”

## The fix: the track is complete and warm before the first drive (`35faed90`)

**Cause, measured with the start-up probe** (`tools/track_intel/perf/startup_probe.gd`; desktop, xvfb, Mesa
llvmpipe, fresh shader cache). In 1.5, three things happened only after the loading screen closed and the car could
already be driven:
- The overlay, HUD and recorder were built.
- Materials were compiled the first time each one was drawn.
- The AUTO render-quality governor made its quality decisions, from the slow first frames of driving.

On REF-05, the AUTO steps down to MEDIUM and then LOW both came after the car was drivable
(`startup_auto_quality_order_1_5.txt`).

**What 1.6 does:**
1. The hub opens the LOADING TRACK screen and keeps it up across the scene change.
2. The reference session stops the race tick from its own `_ready`. As soon as the race's `_ready` returns, before
   the first frame is drawn, it builds the overlay, HUD and recorder.
3. Under the screen it draws every material once:
   - a whole-track overview with every overlay part;
   - a skid strip;
   - both race cameras.
4. The AUTO quality decisions are made there, through the governor's own `_govern()`.
5. Only then does the screen close, and the tick and pedals come back.

The production race, the drive model and the save files are not touched.

**Result** (same probe, same machine; `ref_lab_1_6/startup_before_1_5.json` and `startup_after_1_6.json`):

| | REF-01 Ferropolis 1.5 | REF-01 1.6 | REF-05 Warsaw 1.5 | REF-05 1.6 |
|---|---|---|---|---|
| first frame after the car can be driven | 233 ms | 38 ms | 247 ms | 28 ms |
| frames 2–12 | 40–57 ms | 36–43 ms | 63–82 ms | 29–39 ms |
| worst frame while driving | 467 ms | 256 ms (17 s into the drive) | 1628 ms | 137 ms |
| frames over 50 ms | 4 in 14 s | 8 in 20 s | 58 in 14 s | 1 in 20 s |
| AUTO quality decisions | 1 before, 1 after drivable | both under the screen | both after drivable | both under the screen |
| time from load to drivable | 14.5 s | 26.3 s | 4.1 s | 12.9 s |

- **The stutter at the start has moved under the loading screen.** The cost is a longer load on this software
  renderer. The phone's GPU compiles much faster, so the phone load time will be different.
- **On REF-01 the probe recorded more frames over 50 ms in 1.6 (8 vs 4).** The 1.6 probe drove 20 s, the 1.5 probe
  14 s. The 1.6 worst frame came 17 s into the drive, not at the start.
- This is not a phone measurement. The owner's phone check decides.

## Tests

- **CI run 49941211289** (workflow commit `6818dd99`, game tree = `a320f85f`), each test in an isolated profile:
  - `nti_reference_test` PASS
  - `nti_ref_vehicle_setup` PASS
  - `nti_reference_union_test` PASS
  - `nti_academy_test` PASS
  - scope check PASS
  - APK identity check PASS (same package, same certificate, versionCode not lower)
- **Local, on the 1.6 code before the driver files:**
  - `nti_reference_test` 677/0
  - union 156/0
  - academy 57/0
  - setup 64/0

## APK

| | |
|---|---|
| file | `NITRO-REF-LAB_v0.1.70-lab-ref.7_code7_a320f85.apk` |
| SHA-256 | `898442b946fe4b7fcb924d5c6199f83032f1f6e52e51ca54c42a7ddc13e32432` |
| package / versionCode | `com.karllondor.nitrowheelz.lab.ref` / 7 (1.5 = 6) |
| signer SHA-256 | `cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2` (unchanged) |
| CI | run 49941211289, artifact `NITRO-REF-LAB-7-6818dd99da9a4c90fa5529fde79b1474516ff7bb` (id 17066221234, zip SHA-256 `cce1a7be…0992`) |
| source | `a320f85f` game tree, built by `.github/workflows/nti-ref-lab-apk.yml` @ `6818dd99` |

The `a320f85f` tree also contains early files of the #161 Phase D driver (`game/scripts/track_intel/driver`).
Nothing in the app loads them: there is no hub entry and no AI DRIVER view.

## Open

- The owner's phone check of 1.6: does the first drive start without the stutter, and how long does loading take on
  the phone?
- #161 Phase D (PRO driver) results: `docs/dev/track_intel/driver/PHASE_D_REF01_RESULTS.md`. These are not part of
  the app.
