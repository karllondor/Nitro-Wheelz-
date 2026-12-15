# Owner QA failed the reference tracks, so all seven were rebuilt as proper Nitro circuits

- Story ID / revision: issue-164-reference-drift-pack-1-1 / v001
- Series: Dev Log
- Producer: agent
- CONTENT_PLAN: https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648632445
- Workflow: 2.2 / workflow_commit_sha: 92e369e318fede5aaf5156c71b98988e1121fed6, read from main 7a96eea at task start and again before this handoff
- Metadata branch: content-lab. The collector updates the shared index; this package is staged on the task branch.
- Task: https://github.com/karllondor/Nitro-Wheelz-/issues/164 · Owner QA FAIL spec https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648584640 · branch claude/gracious-pascal-148eed · LAB code 44d8aee6536b49a5335b9d1adad28975ff0413b1
- Event / record dates: 2026-12-12 08:46 – 10:55 UTC · Europe/London
- Pillar: Drift
- Feature state: lab (NITRO REF LAB 0.1.70-lab-ref.2, own package, not a release)
- Owner test: not_run. The repeated Owner Feasibility Gate is pending.
- Materials: WAITING_FOR_UPLOADER. 26 stills and an 18 s review preview of the Warsaw clip are on Drive, verified by ID and size. The 2 full-quality clip files (Movie Maker original 279 MB, CRF 14 edit master 128 MB) follow the **central uploader** route (Owner decision 2026-12-12). They are kept unchanged with SHA256SUMS and TRANSFER.md; see `transfer` in the manifest. Small thumbnails are in this folder.
- Manifest: [manifest.json](manifest.json)
- Drive folder: 01_STORIES/2026-12-12_ISSUE-164_REF-PACK-1-1_44d8aee · `1j62QJbQs3taH_TY4zIBuQNhX8rrYR_Op` · https://drive.google.com/drive/folders/1j62QJbQs3taH_TY4zIBuQNhX8rrYR_Op
- Related: the 1.0 story `issue-164-reference-drift-pack-1-0` v001 (../../v001/). It is not superseded: it documents the build the Owner rejected, and its V1 video masters stay WAITING_FOR_UPLOADER as diagnostics.

## Goal

The seven reference tracks should look and drive like Nitro circuits:
- constant width, smooth edges, and real kerbs before the walls;
- one honest piece of asphalt where a route crosses itself;
- a guide line you can follow;
- a HUD that stays out of the way.

## Progress

| Stage / date | What we did and what really came out | Feedback / decision / source | Asset ID |
|---|---|---|---|
| Before · 2026-12-12 08:46 | The Owner installed REF LAB 0.1.70-lab-ref.1 and failed it with ten phone screenshots. Track width varied between 12 and 23 m. The polyline edges had kinks. Approach and runout were about 14 m. At Warsaw and Mondello each visit of the shared asphalt had its own walls, so invisible walls stood inside the road. The reference line was jagged and the diagnostic HUD covered the screen. | Owner QA spec 7648584640: rebuild all seven to the Nitro circuit standard; keep the official zone order and the NTI architecture | the left (V1) half of `issue164-ref11__before-after__ref0N-…-v1-vs-v11-topdown__v001` |
| Attempt · geometry | We smoothed the route with a curvature-continuous fit. Width became a constant 24 m, kerbs are 1.25 m with 0.42 m to the wall, approach is 25 m and runout ≥ 38 m. At Warsaw the V1 start stub sat 13.5 m beside the later pass over the same road. | The passes were joined into one surface (0.0 m gap). Zones kept their order and sides (moved 0–13 m along the longer route). | fit plots in Git (docs/dev/track_intel/v11/fit/) |
| Attempt · collision | The first union build still had bare wall bands of 14 m² (Warsaw) and 11 m² (Mondello). Near-identical passes deferred their wall to each other, and a disc behind Mondello's route start produced a wall face inside the road. Some poses missed the one-sided mesh. | Tie-tolerant ownership: the earlier pass owns the wall; a straight cut at the route ends; corner posts; a two-sided collision shape. The re-test was 0.25 m² / 0.00 m². | test numbers only, in the union report (no stills of the failing builds were kept) |
| Attempt · overlay | On Mondello's first visit the finish mark on the shared straight looked like "the finish". | Lines, marks and labels follow the current visit: from 10 m behind to 150 m ahead at full strength, the rest faded; labels only for the next two zones | `issue164-ref11__after__race-ref04-mondello-14s-shared-straight__v001` |
| Finding · validator | Five V1 TURN_MISMATCH / BEYOND_HARD findings cleared. One new finding: Warsaw IZ3 is drawn as a right turn on the map, but the smooth road bends gently left. ~~V1 only passed because of a 10 m digitising flick.~~ **Correction 2026-12-15:** wrong cause. The 1.1 road ran with half its width behind the official wall at IZ3; V1 only got a STRAIGHT WARN there (road nearly straight, R ≈ 725 m). Fixed in REF LAB 1.3 (road moved onto the wall). | Reported, not tuned away; the zone stays where the map puts it. Owner decision needed. | REFERENCE_PACK_1_1.md |
| After · 2026-12-12 10:11 | All seven 1.1 tracks; one physical union at Warsaw and Mondello. Sweeps at every Owner screenshot spot, on every visit, at 7 headings, found 0 false hits and 0 misses, and mesh and analytic contact agree. Real-input drives at −6/0/+6 m made 0 wall contacts. The hub uses the Nitro UI kit; the HUD is a compact LAB card; DEBUG is off and lives in a drawer. The full production regression suite passes. The APK 0.1.70-lab-ref.2 is signed as an update. | Stop at the repeated Owner Feasibility Gate | `…before-after…` (right halves), `…union-spot-…`, `…hub-…`, `…race-…`, `issue164-ref11__after__ref05-warsaw-live-topdown-18s__v001` |

## Provenance and conditions

- `archive_commit_sha`: null (the media are not stored in Git).
- `depicted_code_sha`:
  - race stills and clip: 44d8aee6 (final LAB code);
  - top-down pairs and union spots: 63e675dc;
  - hub: f7aea416.
  - The game tree at 63e675dc and f7aea416 differs from 44d8aee6 only in the overlay-emphasis code, which these views do not use.
- Source kind: offline_render, all of it real in-game rendering of the LAB venue and scenes:
  - QA orthographic top-down camera for the pairs and spots;
  - production TOP-DOWN race camera for the race stills and clip;
  - UI viewport for the hub.
- Driving: **LAB scripted test driver** (pure pursuit on the reference line, grip only, speed cap). It is not Owner driving, not drifting skill and not a drift AI.
- Renderer: Godot 4.7.2 gl_compatibility on Mesa llvmpipe (software) under xvfb, in a cloud container with no GPU. 1080 × 1920 portrait. Production quality profile HIGH, pinned. Rendering speed says nothing about phone FPS.
- Car: A86 KITSUNE (stills) and A86 KAIJU (clip).
- Audio (clip): the game's own engine, tyre and ambience mix as rendered. No music, no gain change.
- **Clip note:** the Content Lab capture driver is faster than the test drivers (up to 17 m/s).
  - ~~It slides wide on the outside line into Warsaw OZ1 and touches the visible outer wall twice: at s 128 m, hard, 11 m/s, after a 52° slide; and at s 237 m, light.~~
  - **Correction 2026-12-15:** there was no slide: the drift angle at impact was about 2°. The car crossed the road at 45–68° to it and hit the visible outer wall nose-first at s 128 m (52 km/h, impact 11 m/s); the 52° on the HUD is the spin after the hit. Cause: the 1.1 guide crosses the road too steeply there (−5.3 → +9.3 m in about 30 m, because the 1.1 mapping stretches the official line with the road width; the official line moves 7 m, V1 11 m), and the capture's pure-pursuit driver cut that crossing even more. The second, light contact (t 18.05 s) is not driving: the capture releases every input at its 16 s limit and the car coasts into the right wall.
  - The test drivers finish Warsaw with 0 contacts.
  - The contact is with the real boundary wall behind the kerb, not an invisible wall, as the union sweeps predict.
  - The clip is kept unedited.
- A first clip attempt without the 1080 × 1920 override came out 1280 × 720 CHASE without the portrait HUD. It was discarded as a capture error, not a design attempt.
- No official-map imagery is in this package.

## Result

All seven reference tracks are now constant-width Nitro circuits with kerbs, run-offs and smooth edges. Warsaw and Mondello are one physical road where the route crosses itself: tests found no invisible walls at any of the Owner's spots. The guide fades everything except the stretch you are driving, and the LAB HUD is small, with DEBUG hidden by default.

- This material shows: before/after geometry on all seven tracks, the shared asphalt at the Owner's screenshot spots, the new hub, the compact HUD, the LAB drawer, and a short real drive through Warsaw.
- This material does not prove: Owner driving or drifting, phone rendering or FPS, the update-in-place on a phone, or 1:1 track dimensions (scale is APPROXIMATE).
