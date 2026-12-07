extends SceneTree
## Run in an isolated user-data directory via tools/black_box_endurance.py.
## Uses real scene transitions and engine time; no --fixed-fps acceleration.
const TRACKS := ["res://tracks/benchmark_oval.json","res://tracks/shin_kawa_v2.json"]
var frames := PackedFloat32Array()
var scene_counts := {"races":0,"garages":0,"builders":0,"camera_changes":0}
var teardown := []
var start_ms := 0
var duration := 3600
var cycles := 30
var frame_us := 0

func _initialize() -> void:
    call_deferred("_run")

func _watch_frame() -> void:
    var now := Time.get_ticks_usec()
    if frame_us:
        frames.append(float(now - frame_us) / 1000.0)
    frame_us = now

func _scene(path: String) -> void:
    if change_scene_to_file("res://scenes/" + path + ".tscn") != OK:
        quit(1)
        return
    await scene_changed
    await process_frame

func _run() -> void:
    if not FileAccess.file_exists("user://black-box-test-profile"):
        print("Refusing to run the endurance fixture in a player profile")
        quit(2)
        return
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--duration="):
            duration = maxi(1, arg.get_slice("=",1).to_int())
        if arg.begins_with("--cycles="):
            cycles = maxi(1, arg.get_slice("=",1).to_int())
    seed(130)
    start_ms = Time.get_ticks_msec()
    var recorder = root.get_node("BlackBox")
    var started := FileAccess.open("user://black-box-test-started", FileAccess.WRITE)
    if started == null:
        quit(1)
        return
    started.store_string(recorder.journal.session if recorder.active else "off")
    started.close()
    process_frame.connect(_watch_frame)
    for i in cycles:
        ProjectSettings.set_setting("nitro/selected_track", TRACKS[i % 2])
        ProjectSettings.set_setting("nitro/car_variant", ["red","white","blue"][i % 3])
        await _scene("race")
        scene_counts.races += 1
        if not current_scene.track.track_valid:
            quit(1)
            return
        Input.action_press("throttle", 0.7)
        for change in 4:
            current_scene._toggle_camera(false)
            scene_counts.camera_changes += 1
            await physics_frame
        var until := start_ms + roundi((i + 1.0) * duration * 1000.0 / cycles)
        while Time.get_ticks_msec() < until:
            await process_frame
        Input.action_release("throttle")
        await _scene("terrain_builder")
        scene_counts.builders += 1
        current_scene.terrain_seed = 130
        current_scene.generate_terrain(false)
        current_scene._enter_build()
        current_scene._toggle_pan()
        var center: Vector2 = current_scene.map_rect.get_center()
        current_scene._begin_pan(0,center)
        current_scene._move_pan(center + Vector2(18,12))
        current_scene._end_pan()
        current_scene.zoom_at(center, current_scene.cam_dist * 0.8)
        await process_frame
        current_scene._set_draw()
        await _scene("garage")
        scene_counts.garages += 1
        teardown.append({"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
            "resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
            "heap":Performance.get_monitor(Performance.MEMORY_STATIC)})
        print("BLACK_BOX_CYCLE ", i + 1, "/", cycles)
    process_frame.disconnect(_watch_frame)
    frames.sort()
    var median := float(frames[frames.size()/2])
    var result := {"elapsed_s":(Time.get_ticks_msec() - start_ms)/1000.0,
        "seed":130, "device":DisplayServer.get_name(), "recorder":root.get_node("BlackBox").active,
        "counts":scene_counts, "frames":frames.size(), "median_fps":1000.0/maxf(median,0.001),
        "p95_frame_ms":frames[mini(frames.size()-1,ceili(0.95*frames.size())-1)], "teardowns":teardown}
    var output := FileAccess.open("user://black-box-test-result.json",FileAccess.WRITE)
    if output == null or not output.store_string(JSON.stringify(result)):
        quit(1)
        return
    output.close()
    print("BLACK_BOX_ENDURANCE ",JSON.stringify(result))
    quit()
