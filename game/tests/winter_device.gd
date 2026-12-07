extends Node
## Debug-only device probe started by the existing adb marker convention.
## Samples wall-clock rendered frame intervals; the emulator is a software GPU.
const Season = preload("res://scripts/winter/season.gd")
const Race = preload("res://scenes/race.tscn")
const Dev = preload("res://scripts/dev_settings.gd")
const Park = preload("res://scripts/park/park_layout.gd")
var report := {}
var passed := true

func _ready() -> void:
    run.call_deferred()

func run() -> void:
    var previous := Season.selected()
    var previous_quality := Dev.render_quality()
    Dev.set_render_quality(Dev.RENDER_QUALITY_NAMES.find("LOW"))
    var boot := get_tree().current_scene
    boot.hide()
    for path: String in [Park.TRACK_PATH,"res://tracks/event_workshop_29.json"]:
        var hashes := []
        for id in [Season.Id.SUMMER,Season.Id.WINTER]:
            Season.select(id)
            ProjectSettings.set_setting("nitro/selected_track",path)
            ProjectSettings.set_setting("nitro/park_mode","free")
            print("WINTER_DEVICE ",path," ",Season.LABELS[id])
            var race = Race.instantiate()
            get_tree().root.add_child(race)
            while not race.track.pending_terrain.is_empty() or (id == Season.Id.WINTER and race.winter_fx == null):
                await get_tree().process_frame
            race._apply_time_of_day(1)
            race.set_camera_mode(1,false)
            race.set_physics_process(false)
            race._snap_cameras()
            if race.winter_fx != null:
                race.winter_fx.weather(race.car_root.position,12.0,race.race_environment.snow_quality())
            for i in 10:
                await RenderingServer.frame_post_draw
            var intervals := PackedFloat64Array()
            for i in 40:
                var start := Time.get_ticks_usec()
                await RenderingServer.frame_post_draw
                intervals.append((Time.get_ticks_usec()-start)*0.001)
            intervals.sort()
            var key: String = path.get_file().get_basename()+"-"+Season.LABELS[id]
            var file: String = "user://"+key+".png"
            var img := get_viewport().get_texture().get_image()
            passed = passed and img.save_png(file) == OK and race.season == id and img.get_height()>img.get_width()
            hashes.append(FileAccess.get_sha256(file))
            report[key] = {"median_ms":intervals[20],"p95_ms":intervals[37],"sha256":hashes.back(),
                "size":str(img.get_size()),"renderer":RenderingServer.get_video_adapter_name(),
                "quality":race.race_environment.describe().resolved}
            if path == Park.TRACK_PATH and id == Season.Id.WINTER:
                var cost: Dictionary = await _measure_drift(race)
                report["park_drift_spray_low"] = cost
                passed = passed and int(cost.pixel_ab.changed_stable_pixels) > 0 and bool(cost.get("overdraw",{}).get("valid",false))
            race.queue_free()
            await get_tree().process_frame
        passed = passed and hashes[0] != hashes[1]
    Season.select(previous)
    Dev.set_render_quality(previous_quality)
    report["pass"] = passed
    var verdict := FileAccess.open("user://winter-device.tmp",FileAccess.WRITE)
    verdict.store_string(JSON.stringify(report,"  "))
    verdict.close()
    DirAccess.rename_absolute("user://winter-device.tmp","user://winter-device.json")
    boot.show()
    queue_free()

## Follow a prescribed body trajectory through previously untouched Park snow to
## compare identical rendered wheels, car, and real contact emissions on the APK.
func _measure_drift(race) -> Dictionary:
    race.set_process(false)
    for child in race.get_children():
        if child is CanvasLayer:
            child.hide()
    Input.action_press("throttle",0.89)
    var delta := 1.0/120.0
    for tick in 192:
        race.model.position = Vector2(25.0,48.0-float(tick)*delta*14.0)
        race.model.heading = deg_to_rad(27.0)
        race.model.velocity = Vector2(0,-14.0)
        race.model.slide_hold = 0.5
        race._physics_process(delta)
        if tick%5 == 0:
            race._process(5.0*delta)
    Input.action_release("throttle")
    var car: Vector3 = race.car_root.position
    var cam: Camera3D = race.chase
    cam.position = car+Vector3(2.5,3.5,8)
    cam.look_at(car+Vector3(0,0.45,1))
    cam.make_current()
    race.race_environment.restore_atmosphere_state({"phase_seconds":12.0},true)
    var result: Dictionary = await preload("res://tests/winter2_spray_probe.gd").compare(race,cam)
    result["map"] = race.race_environment.winter.snow_map.stats()
    result["engine_static_bytes"] = int(Performance.get_monitor(Performance.MEMORY_STATIC))
    result["device"] = RenderingServer.get_video_adapter_name()
    result["window_px"] = str(cam.get_viewport().get_texture().get_size())
    result["speed_mps"] = race.model.speed_mps()
    result["drift_degrees"] = race.model.drift_angle
    return result
