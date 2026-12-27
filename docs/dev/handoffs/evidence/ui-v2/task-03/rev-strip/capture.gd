extends SceneTree
## Capture three meter readings using the production drivetrain on a repeatable Shin-Kawa pose.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Day = preload("res://scripts/lighting/time_of_day.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const STEP := 1.0/120.0

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    Style.profile_override = "mobile"
    Tokens.simulated_insets = Vector4.ZERO
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/shin_kawa_v2.json")
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race._apply_time_of_day(Day.Preset.GOLDEN_HOUR)
    race.set_camera_mode(1,false)
    var points: PackedVector2Array = race.track.centerline
    var i := floori(points.size()*0.34)
    var forward := (points[i+1]-points[i]).normalized()
    var heading := atan2(forward.x,-forward.y)
    var engine: NitroEngineSynth = race.sfx.synth
    Input.action_press("throttle")
    for sample in [["cruise",88.4,5.0],["red",engine.gear_top[1]-1.0,32.0],["upshift",engine.gear_top[1]+5.0,5.0]]:
        # Hold the road pose, not RPM. Each tick updates the race, car sound, scorer and HUD.
        for tick in 180:
            race.model.reset(points[i],heading)
            race.model.velocity = forward.rotated(deg_to_rad(sample[2]))*float(sample[1])/3.6
            race._physics_process(STEP)
        race._snap_cameras()
        for frame in 18:
            await process_frame
        await RenderingServer.frame_post_draw
        var hud = race.hud
        var meter: Rect2 = root.get_final_transform()*Rect2(hud._instrument_layout().speed)
        var fraction: float = hud._rev_fraction()
        var hot: bool = engine.rpm >= engine.gear_end_rpm
        var key: String = sample[0]
        var frame := root.get_texture().get_image()
        var ok := frame.save_png(OS.get_environment("OUT_DIR").path_join(key+".png"))
        print("READING ",key," ",JSON.stringify({"kmh":hud.speed,"angle":hud.drift_degrees,"rpm":engine.rpm,
            "gear":engine.gear,"red_start":engine.gear_end_rpm,"limiter":engine.limit_rpm,
            "fill":fraction,"threshold":engine.gear_end_rpm/engine.limit_rpm,"rect":[meter.position.x,meter.position.y,meter.size.x,meter.size.y]}))
        if hud._dial.visible or ok != OK or hot != (key=="red") or not is_equal_approx(fraction,engine.rpm/engine.limit_rpm):
            quit(1)
            return
    Input.action_release("throttle")
    race.queue_free()
    await process_frame
    print("PASS: cruise, approach to limiter, and upshift")
    quit()
