extends "res://tests/ui_v2_hud_states.gd"
## Exercise long content and instrument width through the production HUD paint path.
## Run once on each revision with -- --digital-meter and an existing OUT_DIR.
func run() -> void:
    Style.profile_override = "mobile"
    Tokens.simulated_insets = Vector4(10,48,10,34)
    for size_px in [Vector2i(390,844),Vector2i(691,1536)]:
        root.size = size_px
        await process_frame
        start("res://tracks/benchmark_oval.json")
        race.set_process(false)
        race.hud.track_name = "TOUGE MOUNTAIN INTERNATIONAL CIRCUIT — EASTERN APPROACH"
        race.hud.score = 123456789
        # Let the normal banked-score animation settle before measuring long text.
        race.hud._process(1.0)
        race.hud.race_time = 123.45
        race.hud.lap = 2
        race.hud.lap_limit = 3
        for speed_kmh in [123,-18]:
            race.hud.speed = absf(speed_kmh)
            race.hud.reversing = speed_kmh < 0
            race.hud.drift_degrees = 38
            race.hud.queue_redraw()
            for frame in 3:
                await process_frame
            await RenderingServer.frame_post_draw
            var img := root.get_texture().get_image()
            if img.get_size() != size_px or img.save_png(out.path_join("%d-%d.png" % [size_px.x,speed_kmh])) != OK:
                errors.append("viewport or write")
        race.free()
    quit(int(not errors.is_empty()))
