extends SceneTree
## Native portrait comparison. Use a disposable user profile, LAB_SEASON,
## FIXTURE and OUT_DIR. CLIP=1 writes six seconds of fixed-input 24 fps frames.
const Race = preload("res://scenes/race.tscn")
const Season = preload("res://scripts/winter/season.gd")
const Dev = preload("res://scripts/dev_settings.gd")
var folder := ""
var race

func _initialize() -> void:
    capture.call_deferred()

func capture() -> void:
    var season := OS.get_environment("LAB_SEASON")
    var path := OS.get_environment("FIXTURE")
    folder = OS.get_environment("OUT_DIR")
    if DisplayServer.get_name() == "headless" or season not in ["summer","winter"] or folder.is_empty() or not FileAccess.file_exists(path):
        printerr("Use a display, summer/winter, an existing track and an output directory")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(folder)
    seed(134)
    Season.select(int(season == "winter"))
    Dev.set_render_quality(Dev.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/selected_track",path)
    ProjectSettings.set_setting("nitro/park_mode","free")
    ProjectSettings.set_setting("nitro/car_variant","red")
    race = Race.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_process(false)
    race.set_physics_process(false)
    for child in race.get_children():
        if child is CanvasLayer:
            child.hide()
    race.set_camera_mode(1,false)
    race._snap_cameras()
    if OS.get_environment("CLIP") == "1":
        await motion()
        quit()
        return
    var results := {}
    for preset in 4:
        race._apply_time_of_day(preset)
        race.race_environment.restore_atmosphere_state({"phase_seconds":12.0},true)
        if race.winter_fx != null:
            race.winter_fx.weather(race.car_root.position,12.0,race.race_environment.snow_quality())
        for n in 8:
            await RenderingServer.frame_post_draw
        var samples := PackedFloat64Array()
        for n in 40:
            var t := Time.get_ticks_usec()
            await RenderingServer.frame_post_draw
            RenderingServer.force_sync()
            samples.append((Time.get_ticks_usec()-t)*0.001)
        var ordered := samples.duplicate()
        ordered.sort()
        var image := root.get_texture().get_image()
        if image.save_png(folder.path_join(str(preset)+".png")) != OK:
            quit(1)
            return
        results[race.TIME.LABELS[preset]] = {"samples_ms":Array(samples),"median_ms":(ordered[19]+ordered[20])*0.5,
            "p95_ms":ordered[37],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
    var file := FileAccess.open(folder.path_join("measurements.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify({"quality":race.race_environment.describe(),"track":race.track.track_id,
        "season":season,"cases":results},"  "))
    file.close()
    quit()

func motion() -> void:
    race._apply_time_of_day(2)
    race.model.velocity = race.model.forward()*12.0
    var peak := 0.0
    for frame in 144:
        for tick in 5:
            var t := (frame*5+tick)/120.0
            for action in ["steer_left","steer_right","handbrake","throttle","brake"]:
                Input.action_release(action)
            Input.action_press("throttle",0.9 if t<3.7 else 0.3)
            if t > 0.7 and t < 2.4:
                Input.action_press("steer_right",0.76)
            if t > 1.2 and t < 1.46:
                Input.action_press("handbrake",1.0)
            if t >= 2.4 and t < 3.25:
                Input.action_press("steer_left",0.35)
            if t > 4.75:
                Input.action_press("brake",0.65)
            race._physics_process(1.0/120)
            peak = maxf(peak,race.powder)
        race._process(1.0/24)
        race.race_environment.restore_atmosphere_state({"phase_seconds":float(frame)/24},true)
        await RenderingServer.frame_post_draw
        if root.get_texture().get_image().save_png(folder.path_join("%04d.png" % frame)) != OK:
            push_error("Frame write failed")
            quit(1)
            return
    print("MOTION frames=144 peak_powder=",peak," ribbon_chunks=",race.skid_node.chunks.size())
