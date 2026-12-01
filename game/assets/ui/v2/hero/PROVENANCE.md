# UI/UX 2.0 hero art — provenance

Files: `car_<variant>.png` (1280 x 720, RGBA) and `car_<variant>_thumb.png` (400 x 225 crop), variants `red`, `white`,
`blue`, `e30`, `flame` (car_catalog ORDER).

- **Source:** rendered by `game/tests/render_ui_v2_art.gd` in Godot 4.7.2 (GL Compatibility, Mesa llvmpipe under Xvfb,
  2x supersampled, Lanczos downscale) from the **in-game car nodes** (`car_catalog.make(variant)`: the same Car Factory GLB
  / low-poly models the race and the garage spawn, wearing their default Signature look; headlights ON via
  `car_lamps.gd`). No image generator, no external photograph, no mockup pixels.
- **Staging:** night studio lights (key, lavender fill, brand-violet `#8438F5` and action-orange `#FF8200` rims), a
  translucent dark floor disc over a mirrored copy of the car (wet-floor reflection), transparent background. The menus
  compose these PNGs over the native `NWBackdrop`; no control, text, statistic or logo is baked into the art.
- **Not evidence of in-race rendering:** the studio lighting is presentation art; race visuals are produced by the
  unchanged race renderer.
- **The R32 FLAME** body is the existing AI-TEST model (car_catalog note: not for release); its hero inherits that status.
- **Regenerate:** `XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 --script res://tests/render_ui_v2_art.gd`
  (`THUMBS_ONLY=1` re-crops the thumbnails from existing heroes).
- **Licence / ownership:** derived from the project's own car assets; same status as the source models. Not registered in
  `assets/approved_assets.json` (not an owner-approved locked reference); replace freely with an approved render.
