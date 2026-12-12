# Seven official 2026 drift layouts become drivable reference tracks

- Story ID / revision: issue-164-reference-drift-pack-1-0 / v001
- Series: Dev Log
- Producer: agent
- CONTENT_PLAN: https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7638281601
- Workflow: 2.2 / workflow_commit_sha: 92e369e318fede5aaf5156c71b98988e1121fed6 (read from main 7a96eea at task start and again before this handoff)
- Metadata branch: content-lab (shared index updated by the collector); this package is staged on the task branch
- Task: https://github.com/karllondor/Nitro-Wheelz-/issues/164 · branch claude/gracious-pascal-148eed · LAB code 460609d09b0998babc223d4dee14aca8ce4b687b
- Event / record dates: 2026-12-11 23:12 – 2026-12-12 01:35 UTC · Europe/London
- Pillar: Drift
- Feature state: lab (NITRO REF LAB APK, own package, not a release)
- Owner test: not_run (Owner Feasibility Gate pending)
- Materials: WAITING_FOR_UPLOADER. 24 stills and data files are on Drive, verified by ID and size. The 12 video files (6 H.264 edit masters + 6 Movie Maker originals, 2.6 GB) follow the **central uploader** route (Owner decision 2026-12-12). They are kept unchanged in one package with SHA256SUMS and TRANSFER.md, but no retained artifact exists yet: see `transfer` in the manifest.
- Manifest: [manifest.json](manifest.json)
- Drive folder: 01_STORIES/2026-12-12_ISSUE-164_REF-DRIFT-PACK_460609d · `1NahyxWFgn0HmDub58I3cvHW_YCYr5M9R` · https://drive.google.com/drive/folders/1NahyxWFgn0HmDub58I3cvHW_YCYr5M9R
- Supersedes: none

## Goal

The player can drive the seven Drift Masters 2026 qualifying layouts as reference tracks with their own cars. The official line, zones and targets are drawn on the road, and each run is recorded and exported as training data.

## Progress

| Stage / date | What we did and what really came out | Feedback / decision / source | Asset ID |
|---|---|---|---|
| Before · 2026-12-11 | Seven official technical maps (briefing PDFs). No reference tracks in the game; the Phase A/B labs read procedural events only. | Owner V3 trigger: maps only, no video analysis, mark estimates | `issue164__before__ferropolis-official-map-oz4-oz5-walls__v001` |
| Attempt · Ferropolis | The colour scan crossed the concrete walls, because the arena floor has the road's colour. Outer Zone sides came out wrong. White-line mode was worse (smoke hides the paint). | Edge on the Outer Zone side placed at the official OZ box + 0.5 m; OZ sides hand-read; eased knots respaced; outer edge kept at the U-turn | `issue164__attempt__ferropolis-first-digitisation__v001`, `issue164__attempt__ferropolis-white-line-mode__v001` |
| Finding · validator | The Phase B validator flags official zones on transitions: Jarama OZ6, Mondello OZ1, Ahvenisto OZ5, Ferropolis IZ1, and Mondello OZ3 (0.05 m past the hard edge). | Reported, not tuned away | `issue164__evidence__phase-b-turn-mismatch-jarama-oz6-mondello-oz1-ahvenisto-oz5__v001` |
| After · 2026-12-12 | All seven layouts pass the six layout checks; every map overlay is side by side with the official map. The REF LAB hub, validator and runs pages work. Scripted test laps finish on all seven tracks with production physics. Live drive with overlay, HUD and recorder. Genuine NWR replays through Graphic Overhead, Aerial Establishing, Rear Drone, Front Drone and Trackside. | Stop at the Owner Feasibility Gate | `issue164__after__ref-0N-official-map-vs-digitised__v001`, `issue164__after__hub-*`, the video masters, `issue164__evidence__ref-0N-content-run-recorder-data__v001` |

Failed attempts are documented as overlay images only. A separate "before" video was not recorded: there were no reference tracks to film.

## Provenance and conditions

- `archive_commit_sha`: null (the media are not stored in Git). `depicted_code_sha`:
  - after renders: LAB code 460609d;
  - map overlays: the layouts as committed in 460609d;
  - Ferropolis attempt overlays: uncommitted R1 digitiser iterations (WIP) before 65f3658a.
- Source kind:
  - offline_render (hub, live drive);
  - replay_studio (five cameras: the production Replay Studio on the genuine NWR of the same run);
  - other (digitiser overlays on the official map);
  - replay_data (recorder ZIPs).
- Driving: **LAB scripted test driver** (pure pursuit on the official reference line, grip only, speed cap). It is not Owner driving, not drifting skill, and not a drift AI. Every run's `owner.json` says so.
- Renderer: Godot 4.7.2 gl_compatibility on Mesa llvmpipe (software) under xvfb, in a cloud container with no GPU.
  - Movie Maker at 1080 × 1920 native portrait, fixed 60 fps, MJPEG q0.95 + PCM 48 kHz.
  - Production quality profile HIGH, pinned through the DEVELOPER render-quality setting (AUTO would step down on slow offline frames).
- Rendering speed was about 2 % of real time. It says nothing about phone FPS.
- Cars and cameras: Warsaw A86 KAIJU and Ferropolis LADA RED. Live clips use the production CHASE camera; replays use the five production director cameras.
- Audio: the game's own engine, tyre and ambience mix as rendered. No music (the LAB build has no Music autoload, and the race plays none). No gain changes.
- Edit masters are ffmpeg libx264 CRF 14 (preset slow, yuv420p, 1080 × 1920, 60 fps) with the PCM kept, trimmed to the CLIP_START..CLIP_END markers. The Movie Maker originals are kept separately.
- Observed in the clips:
  - Graphic Overhead frames the car closely rather than the whole layout.
  - Zone labels become very large when a camera passes close to them.
  - At Warsaw the start, scoring-start and finish labels overlap where the route shares asphalt.

### Re-render (deterministic, from 460609d)
`STAGE_ONLY=1 tools/track_intel/build_ref_lab_apk.sh <dir>` stages the APK project in `<dir>/stage`. Add an `override.cfg` with `display/window/size/window_width_override=1080`, `window_height_override=1920` and `[editor] movie_writer/mjpeg_quality=0.95`, then import the stage. Then:

```
xvfb-run -a -s "-screen 0 1200x2000x24" godot --path <stage> --write-movie <out>.avi --fixed-fps 60 \
  --script res://tests/track_intel/nti_reference_capture.gd -- <args>
```

- hub tour: `--mode hub --per 3`
- genuine runs (headless, no movie): `--mode drive --track REF-05 --car a86_kaiju --seconds 80` and `--track REF-01 --car red`
- replays: `--mode replay --track REF-0N --take <run.nwr> --per 8 --from 7 --overlay on`
- live: `--mode drive --track REF-0N --car <car> --seconds 22`

## Result

The seven official layouts are drivable in the REF LAB APK with the unchanged production cars, physics and cameras. The official reference line, Outer Zones, Inner Zones, Touch & Go targets, start, scoring start and finish are drawn on the road. The recorder writes 120 Hz inputs and telemetry plus the genuine NWR, and the replays play through all five cinematic cameras.

The material is verified by renders and tests in a cloud container. Phone behaviour and Owner driving are still open.

- This material shows: the official layouts in game, the overlay, the HUD and live scores, the recorder, the five replay cameras on a genuine run, the validator and hub pages, and the map-versus-digitised comparison.
- This material does not prove: Owner driving or drifting, phone rendering or FPS, the Android save chooser, judges' scoring, or 1:1 track dimensions.
