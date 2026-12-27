# UI/UX 2.0 Track Select previews — provenance

Files: `<track id>.jpg` (960 x 540, JPEG q86), one per built-in circuit in `scripts/boot.gd` TRACKS:
`shin_kawa_v2`, `shin_kawa_full_circuit`, `benchmark_oval`, `benchmark_sweepers`, `driftwood_circuit`,
`testandori_raceway`, `fuji_speedway_short`.

- **Source:** rendered by `game/tests/render_ui_v2_tracks.gd` in Godot 4.7.2 (GL Compatibility, Mesa llvmpipe under Xvfb)
  from the **actual race scene** (`scenes/race.tscn`: the same road, kerbs, walls, terrain and scenery a race builds) for
  each circuit, under the game's own GOLDEN HOUR time-of-day preset, from an elevated camera outside the circuit's
  sharpest corner. HUD / touch layers hidden. No image generator, no mockup pixels, nothing painted over.
- **Use:** cached stills only; Track Select cards and the inspector show them cover-cropped with the compiled outline
  over the corner (`boot.gd _track_art`). The menus never build a 3D track to show a card. Player tracks have no still
  and keep the outline.
- **Not evidence of race performance or of the in-race camera.**
- **Regenerate:** `XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/render_ui_v2_tracks.gd`
  (`TRACKS=a,b` limits the set). Re-render when a circuit's geometry or scenery changes.
- **Licence / ownership:** derived from the project's own track and scenery assets; same status as those sources.
