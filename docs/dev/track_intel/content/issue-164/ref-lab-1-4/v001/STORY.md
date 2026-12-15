# REF LAB 1.4 — the spike at the Warsaw junction (#164)

**Date:** 2026-12-15 · **Build:** REF LAB 1.4, versionCode 5, LAB code `fa55a9fb` · **Drive:** `01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-4` (https://drive.google.com/drive/folders/1v5vVGva6-aoG84Vk585DG2EMLzzQgLB1)

| beat | what happened | evidence |
|---|---|---|
| Before | The owner accepted the 1.3 invisible-wall fix, but the junction at about (80, 9) on Warsaw still ended in a sharp spike that the original track does not have. 1.3 closed the wedge with two "tip posts". | `junction-noses-1-3-vs-1-4-map` (Drive only: official map) |
| Attempt 1 | A fallback circle at the tip was not tangent to the curved edges, so kerb and wall stepped at the joins. Replaced by a centre at the crossing of the two edges offset by the radius (exact tangency). | union test radius / tangency rows |
| Attempt 2 | A polygon seam left the surface distance near zero along the joins, and the stock point-in-polygon test gave wrong answers there (an invisible contact at (83.19, 5.93)). A simple core polygon, an arc-only inside distance and a custom point-in-polygon fixed both. | union test 144/0 |
| After | Warsaw tip R7 at (80, 9) and R9 at (68.5, −34.7), Mondello R5 at (−40.1, 117.8): one arc for asphalt, verge, kerb, wall and collision. 0 tip posts. 201 real-input drives across the three noses: 0 contacts without a visible wall within 0.35 m. | `junction-noses-1-3-vs-1-4` |

New v14 files only; v13 / v11 stay for old recordings and their golden hashes are unchanged. Not shown: no video — the useful clip is the owner's phone drive through the junction (NOT RUN).
