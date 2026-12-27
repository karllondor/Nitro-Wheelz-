# UI/UX 2.0 hero art — provenance

Files: `car_<variant>.png` (1600 x 900, RGBA) and `car_<variant>_thumb.png` (400 x 225 crop), variants `red`, `white`,
`blue`, `e30`, `flame` (car_catalog ORDER).

- **Source:** rendered by `game/tests/render_ui_v2_art.gd` in Godot 4.7.2 (GL Compatibility, Mesa llvmpipe under Xvfb,
  2x supersampled, Lanczos downscale) from the **in-game car nodes** (`car_catalog.make(variant)`: the same Car Factory GLB
  / low-poly models the race and the garage spawn, wearing their default Signature look; headlights ON via
  `car_lamps.gd`). No image generator, no external photograph, no mockup pixels.
- **Staging (owner polish 2026-12-01):** lit to sit on the approved garage plate (`../backdrop/`): low violet ambient,
  balanced warm key + violet fill, violet tube and orange practical omnis, AgX tone mapping and a per-paint exposure in the
  render SubViewport's OWN Environment (no project / renderer setting). The car casts its own contact shadow; a mirrored
  pass (shadow hidden) gives a restrained wet-floor reflection (alpha 0.34, fading over 60 % of the car height from the
  tyre line). Transparent background; no control, text, statistic or logo is baked in. `hero_boxes.json` records each
  car's body box (fraction of the image) so the menus stand the car on the plate's floor.
- **Overexposure fix (owner §5):** the previous studio (omni energies 16 / 12, lavender ambient, no tone mapping) clipped
  the paint; measured on opaque car pixels, blown highlights (all channels >= 245) on the pearl white went from 23.1 % to
  7.9 %, and the red body regained its panel shading. Before / after images and numbers are in the Task 01 owner-polish
  evidence. The E30 uses a neutral key and a weak orange lamp so its "Blessed Yellow" stays golden (median body hue 39 deg; 43 deg in
  the neutral garage preview; the violet scene light accounts for the rest).
- **Not evidence of in-race rendering:** the studio lighting is presentation art; race visuals are produced by the
  unchanged race renderer.
- **The R32 FLAME** body is the existing AI-TEST model (car_catalog note: not for release); its hero inherits that status.
- **Regenerate:** `XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 --script res://tests/render_ui_v2_art.gd`
  (`THUMBS_ONLY=1` re-crops the thumbnails from existing heroes, `BOXES_ONLY=1` rewrites `hero_boxes.json`, `CARS=a,b`
  limits the set).
- **Licence / ownership:** derived from the project's own car assets; same status as the source models. Not registered in
  `assets/approved_assets.json` (not an owner-approved locked reference); replace freely with an approved render.
