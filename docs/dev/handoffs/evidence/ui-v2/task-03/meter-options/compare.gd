extends SceneTree
## Capture the same production race pose for either meter. Pass -- --digital-meter for B.
## Pass -- --drive [--digital-meter] to drive the portrait race interactively on a desktop.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Day = preload("res://scripts/lighting/time_of_day.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/shin_kawa_v2.json")
    Tokens.simulated_insets = Vector4.ZERO
    if OS.get_cmdline_user_args().has("--drive"):
        Style.profile_override = "mobile"
        change_scene_to_packed(Race)
        return
    for scenario: String in ["mobile","mobile-safe","pc","web"]:
        var profile: String = "mobile" if scenario.begins_with("mobile") else scenario
        Tokens.simulated_insets = Vector4(18,56,10,42) if scenario == "mobile-safe" else Vector4.ZERO
        Style.profile_override = profile
        root.size = Vector2i(720,1280) if profile == "mobile" else Vector2i(1280,720)
        await process_frame
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        race._apply_time_of_day(Day.Preset.GOLDEN_HOUR)
        race.set_camera_mode(1,false)
        var step := 1.0/120.0
        while race.scorer.total+roundi(race.scorer.chain_points*race.scorer.multiplier) < 19750:
            race.scorer.update(step,true,36.0,29.0,3.0)
        race.scorer.bank()
        for tick in 260:
            race._physics_process(step)
        var line: PackedVector2Array = race.track.centerline
        var i := floori(line.size()*0.34)
        var forward := (line[i+1]-line[i]).normalized()
        var heading := atan2(forward.x,-forward.y)
        Input.action_press("throttle")
        for tick in 100:
            race.model.reset(line[i],heading)
            race.model.velocity = forward.rotated(deg_to_rad(26))*23.0
            race._physics_process(step)
        Input.action_release("throttle")
        race._snap_cameras()
        # Hold the same race pose through the production bank flight.
        for frame in 52:
            await process_frame
        for mode in [1,0,2]:
            race.set_camera_mode(mode,false)
            race._snap_cameras()
            for frame in 12:
                await process_frame
            await RenderingServer.frame_post_draw
            var snap := root.get_texture().get_image()
            var hud = race.hud
            var m: Dictionary = hud._instrument_layout()
            var t := root.get_final_transform()
            var car: Vector2 = t*root.get_camera_3d().unproject_position(race.car_root.global_position)
            var label: String = scenario+"-"+str(hud.mode).to_lower().replace(" ","-")
            var bar: Rect2 = t*Rect2(m.progress)
            var speed: Rect2 = t*Rect2(m.speed)
            var digital: bool = not hud._dial.visible
            var voice = race.sfx.synth
            print("FRAME ",label," ",JSON.stringify({"bank":hud.score,"drift":hud.drift_score,"speed":hud.speed,
                "timer":hud.race_time,"digital":digital,"rpm":voice.rpm,"limiter":voice.limit_rpm,
                "meter_rect": [speed.position.x,speed.position.y,speed.size.x,speed.size.y],"lap_progress":hud.track_progress,
                "rev_fraction":hud._rev_fraction() if digital else -1.0,"bar_width":bar.size.x,"car_x":car.x,"car_y":car.y,
                "header_h":(t*Rect2(m.header)).size.y,"map_w":(t*Rect2(m.map)).size.x,"bar_h":bar.size.y,"bar_y":bar.position.y,"bar_left":bar.position.x}))
            if digital != (profile == "mobile" and OS.get_cmdline_user_args().has("--digital-meter")):
                quit(1)
                return
            if digital and not is_equal_approx(hud._rev_fraction(),voice.rpm/voice.limit_rpm):
                quit(1)
                return
            if not hud._flights.is_empty() or snap.get_size()!=root.size or hud.score!=19750 or hud.drift_score!=231 or snap.save_png(OS.get_environment("OUT_DIR").path_join(label+".png"))!=OK:
                quit(1)
                return
        race.queue_free()
        await process_frame
    quit()
