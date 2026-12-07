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
