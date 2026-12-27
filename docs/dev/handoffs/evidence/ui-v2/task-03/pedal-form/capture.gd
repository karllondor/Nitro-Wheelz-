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
            var geo: Dictionary = touch._layout()
            var active_points := [Vector2(geo.joystick_center)-Vector2(geo.joystick_radius*0.7,0),
                Rect2(geo.brake).get_center(),Rect2(geo.gas).get_center()]
            for id in active_points.size():
                var finger := InputEventScreenTouch.new()
                finger.index = id
                finger.position = active_points[id]
                finger.pressed = true
                root.push_input(finger,true)
            for frame in 30:
                await process_frame
            await RenderingServer.frame_post_draw
            if touch.steer >= -0.5 or touch.throttle != 1.0 or touch.brake != 1.0 or touch.handbrake != 1.0:
                printerr("FAIL four independent contacts")
                quit(1)
                return
            print("HELD controls ",[touch.steer,touch.throttle,touch.brake,touch.handbrake]," travel ",touch.gas_press)
            if root.get_texture().get_image().save_png(out.path_join("mobile-controls-held.png")) != OK:
                quit(1)
                return
            for id in active_points.size():
                var finger := InputEventScreenTouch.new()
                finger.index = id
                finger.position = active_points[id]
                root.push_input(finger,true)
            evt.pressed = false
            root.push_input(evt,true)
        if scenario in ["pc","mobile"]:
            race.set_camera_mode(1,false)
            var hud: NitroRaceHUD = race.hud
            var rect: Rect2 = hud._instrument_layout().map
            var original: float = race.model.heading
            for turn in [-45,0,45]:
                race.model.heading = original+deg_to_rad(turn)
                await process_frame
                await RenderingServer.frame_post_draw
                var crop := Rect2i(root.get_final_transform()*rect)
                root.get_texture().get_image().get_region(crop).save_png(out.path_join("%s-heading-%d.png" % [scenario,turn]))
            race.model.heading = original
            # Exercise a real bank at a fixed car pose. The scorer computes the
            # chain, multiplier, and award. Advance the race once to publish it.
            var target := floori((hud.star_tiers[1]+hud.star_tiers[2])*0.5)
            while race.scorer.total+roundi(race.scorer.chain_points*race.scorer.multiplier)<target:
                race.scorer.update(1.0/120.0,true,36.0,29.0,3.0)
            race.scorer.bank()
            race._physics_process(1.0/120.0)
            race._snap_cameras()
            for frame in 110:
                await process_frame
            await RenderingServer.frame_post_draw
            if hud.score<hud.star_tiers[1] or hud.score>=hud.star_tiers[2]:
                printerr("FAIL: two-star bank ",hud.score)
                quit(1)
                return
            print("BANK ",scenario," ",hud.score," ",hud.star_tiers)
            root.get_texture().get_image().save_png(out.path_join(scenario+"-bank.png"))
        race.queue_free()
        await process_frame
    print("PASS production capture")
    quit()
