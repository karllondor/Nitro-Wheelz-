# REF LAB 1.3 — the invisible wall and Warsaw IZ3 (#164)

**Date:** 2026-12-15 · **Build:** REF LAB 1.3, versionCode 4, LAB code `11839b6e` · **Drive:** `01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-3_11839b6` (https://drive.google.com/drive/folders/1ez0tKNNcI92qoLGD9iDnZhHZsgQiS8Eg)

| beat | what happened | evidence |
|---|---|---|
| Before | The owner circled a corner on Warsaw where the car hit something that wasn't there. A real-scene drive test confirmed it: 9 of 258 contacts stopped the car in open asphalt about 2 m short of the infield tip. | `warsaw_junction_1_1_vs_1_3` |
| Attempt 1 | Measuring true distance inside the shared asphalt removed 7 of the 9. The last 2 came from the sharp wedge tip. | test log, REFERENCE_PACK_1_3.md §1 |
| After | Tip posts closed the wedge: 0 of 255 contacts there, 0/333 at the top tip, 0/269 at Mondello. Every real boundary still stops the car. | union test 83/0 |
| Before | Warsaw IZ3: the 1.1 road ran half its width behind the official wall, so the zone sat 9.6 m from the official box. Two of my earlier explanations were wrong; they are corrected in place. | `warsaw_iz3_v11_vs_v13` (map version on Drive only) |
| After | New v13 Warsaw road with its edge on the traced wall: the target is 0.5 m from the box, and the validator FAIL is gone. The 1.1 files stay for old recordings. | REFERENCE_PACK_1_3.md §3 |
| Attempt | True-scale racing line on all 7 tracks: smoother, but further from the zone targets on 6 of 7. It is used only in the Warsaw wall stretch. | `guide_true_scale_test` |

Not shown: no video. 1.3 changes geometry and collision only. The useful clip is the owner's phone drive through the junction and IZ3, which is still NOT RUN.
