extends SceneTree

const Race = preload("res://scenes/race.tscn")
const Dev = preload("res://scripts/dev_settings.gd")
const EnvironmentSettings = preload("res://scripts/lighting/race_environment.gd")
const TimeOfDay = preload("res://scripts/lighting/time_of_day.gd")
const SampleCount := 90

func _initialize() -> void:
    call_deferred("measure")

func measure() -> void:
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    Dev.set_value("developer","shadow_quality",EnvironmentSettings.SHADOW_QUALITY_NAMES.find("LOW"))
    var race = Race.instantiate()
    root.add_child(race)
    race.set_camera_mode(1,false)
    race._apply_time_of_day(TimeOfDay.Preset.DAY)
    for frame in 24:
        await process_frame
    var frames: Array[float] = []
    var draws: Array[int] = []
    var prev := Time.get_ticks_usec()
    for frame in SampleCount:
        await process_frame
        var now := Time.get_ticks_usec()
        frames.append((now-prev)/1000.0)
        draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
        prev = now
    var result := {"scene":"res://scenes/race.tscn","track":str(race.track.track_id),"camera":str(race.hud.mode),"state":"solo idle, race process active","time_of_day":TimeOfDay.LABELS[race.time_of_day],"frames_ms":frames.duplicate(),"draw_calls":draws.duplicate(),"render":race.race_environment.describe()}
    frames.sort()
    draws.sort()
    result["p50_ms"] = frames[ceili(0.50*frames.size())-1]
    result["p95_ms"] = frames[ceili(0.95*frames.size())-1]
    result["draws_p50"] = draws[ceili(0.50*draws.size())-1]
    result["video_memory_mib"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0
    var f := FileAccess.open(OS.get_environment("OUT_DIR").path_join("candidate-profile.json"),FileAccess.WRITE)
    f.store_string(JSON.stringify(result,"  "))
    f.close()
    print("PROFILE ",result.p50_ms," ",result.p95_ms," ",result.draws_p50)
    race.queue_free()
    for frame in 4:
        await process_frame
    quit(0)
