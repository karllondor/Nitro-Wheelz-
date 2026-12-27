extends SceneTree
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Day = preload("res://scripts/lighting/time_of_day.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var out := OS.get_environment("OUT_DIR")
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/shin_kawa_v2.json")
    for scenario in ["mobile","mobile-safe","pc","web"]:
        var profile: String = "mobile" if scenario.begins_with("mobile") else scenario
        Style.profile_override = profile
        root.size = Vector2i(720,1280) if profile == "mobile" else Vector2i(1280,720)
        Tokens.simulated_insets = Vector4(0,56,0,42) if scenario == "mobile-safe" else Vector4.ZERO
        await process_frame
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        race._apply_time_of_day(Day.Preset.GOLDEN_HOUR)
        var line: PackedVector2Array = race.track.centerline
        var i := floori(line.size()*0.34)
        var forward := (line[i+1]-line[i]).normalized()
        var heading := atan2(forward.x,-forward.y)
        race.set_camera_mode(1,false)
        Input.action_press("throttle")
        for tick in 100:
            race.model.reset(line[i],heading)
            race.model.velocity = forward.rotated(deg_to_rad(26))*23.0
            race._physics_process(1.0/120.0)
        Input.action_release("throttle")
        race._snap_cameras()
        for frame in 15:
            await process_frame
        for mode in [1,0,2]:
            race.set_camera_mode(mode,false)
            race._snap_cameras()
            for f in 5:
                await process_frame
            await RenderingServer.frame_post_draw
            var tex := root.get_texture().get_image()
            var hud = race.hud
            var file_name: String = scenario+"-"+str(hud.mode).to_lower().replace(" ","-")+".png"
            if tex.get_size()!=root.size or tex.save_png(out.path_join(file_name))!=OK or hud.drift_score<=0:
                printerr("FAIL capture ",file_name)
                quit(1)
                return
            print("FRAME ",file_name," map ",hud._instrument_layout().map," progress ",hud.track_progress," chain ",hud.drift_score," heading ",race.model.forward())
        if scenario == "mobile":
            race.set_camera_mode(1,false)
            race._snap_cameras()
            var touch = race.touch
            var point: Vector2 = touch._layout().drift.get_center()
            var evt := InputEventScreenTouch.new()
            evt.index = 7
            evt.position = point
            evt.pressed = true
            root.push_input(evt,true)
            for frame in 4:
                await process_frame
            await RenderingServer.frame_post_draw
            if touch.handbrake != 1.0 or root.get_texture().get_image().save_png(out.path_join("mobile-held.png"))!=OK:
                quit(1)
                return
            evt.pressed = false
            root.push_input(evt,true)
        race.queue_free()
        await process_frame
    print("PASS production capture")
    quit()
