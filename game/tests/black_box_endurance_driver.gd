extends Node
## Run in an isolated user-data directory via tools/black_box_endurance.py.
## Uses real scene transitions and engine time; no --fixed-fps acceleration.
const TRACKS := ["res://tracks/benchmark_oval.json","res://tracks/shin_kawa_v2.json"]
const DevSettings = preload("res://scripts/dev_settings.gd")
var frames := PackedFloat32Array()
var scene_counts := {"races":0,"garages":0,"builders":0,"camera_changes":0}
var teardown := []
var render_states: Array[Dictionary] = []
var start_ms := 0
var duration := 3600
var cycles := 30
var frame_us := 0
var native_paused := false
var native_resumed := false

@onready var tree: SceneTree = get_tree()

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    call_deferred("_run")

func _watch_frame() -> void:
    var now := Time.get_ticks_usec()
    if frame_us:
        frames.append(float(now - frame_us) / 1000.0)
    frame_us = now

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED:
        native_paused = true
    elif what == NOTIFICATION_APPLICATION_RESUMED and native_paused:
        native_resumed = true

func _fail(reason: String) -> void:
    # Only fixed fixture phase names are emitted.
    var result := FileAccess.open("user://black-box-test-failed", FileAccess.WRITE)
    if result != null:
        result.store_string(reason)
        result.close()
    tree.quit(1)

func _scene(path: String) -> bool:
    var expected := "res://scenes/" + path + ".tscn"
    if tree.change_scene_to_file(expected) != OK:
        _fail("change_" + path)
        return false
    await tree.scene_changed
    await tree.process_frame
    if not is_instance_valid(tree.current_scene) or tree.current_scene.scene_file_path != expected:
        _fail("unexpected_" + path)
        return false
    return true

func _signal_ready(recorder) -> bool:
    var started := FileAccess.open("user://black-box-test-started", FileAccess.WRITE)
    if started == null:
        _fail("write_readiness")
        return false
    started.store_string(recorder.journal.session if recorder.active else "off")
    started.close()
    return true

func _run() -> void:
    if not FileAccess.file_exists("user://black-box-test-profile"):
        print("Refusing to run the endurance fixture in a player profile")
        tree.quit(2)
        return
    duration = int(ProjectSettings.get_setting("black_box_test/seconds", duration))
    cycles = int(ProjectSettings.get_setting("black_box_test/cycles", cycles))
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--quality="):
            var wanted := arg.get_slice("=", 1)
            if wanted not in ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"] or DevSettings.set_render_quality(DevSettings.RENDER_QUALITY_NAMES.find(wanted)) != OK:
                tree.quit(2)
                return
        if arg.begins_with("--duration="):
            duration = maxi(1, arg.get_slice("=",1).to_int())
        if arg.begins_with("--cycles="):
            cycles = maxi(1, arg.get_slice("=",1).to_int())
    seed(130)
    start_ms = Time.get_ticks_msec()
    var recorder = tree.root.get_node("BlackBox")
    tree.process_frame.connect(_watch_frame)
    for i in cycles:
        ProjectSettings.set_setting("nitro/selected_track", TRACKS[i % 2])
        ProjectSettings.set_setting("nitro/car_variant", ["red","white","blue"][i % 3])
        if not await _scene("race"):
            return
        # In an exported game the terrain loader spans several rendered frames.
        # The source-script runner uses a synchronous scene tree.
        while not tree.current_scene.is_physics_processing():
            await tree.process_frame
        scene_counts.races += 1
        if not tree.current_scene.track.track_valid:
            tree.quit(1)
            return
        Input.action_press("throttle", 0.7)
        for change in 4:
            tree.current_scene._toggle_camera(false)
            scene_counts.camera_changes += 1
            await tree.physics_frame
        if i == 0:
            native_paused = false
            native_resumed = false
            if not _signal_ready(recorder):
                return
            if OS.get_name() == "Android":
                # Hold this real driving scene across HOME. Gameplay and frame
                # measurement continue until the actual lifecycle callback.
                while not native_resumed:
                    await tree.process_frame
        var until := start_ms + roundi((i + 1.0) * duration * 1000.0 / cycles)
        while Time.get_ticks_msec() < until:
            await tree.process_frame
        # Sample the configured viewport at the same point in each race for both legs.
        # This lets reviewers detect adaptive AUTO changes without touching game quality.
        var config: Dictionary = tree.current_scene.race_environment._cfg
        var viewport := tree.root
        render_states.append({"profile":config.get("resolved_id"), "scale_3d":viewport.scaling_3d_scale,
            "msaa_3d":viewport.msaa_3d, "atlas_px":config.get("atlas_submitted_px"),
            "width":viewport.size.x, "height":viewport.size.y})
        Input.action_release("throttle")
        if not await _scene("terrain_builder"):
            return
        scene_counts.builders += 1
        var builder = tree.current_scene
        while builder.busy_running:
            await tree.process_frame
        builder.terrain_seed = 130
        builder.generate_terrain(false)
        while builder.busy_running:
            await tree.process_frame
        builder._enter_build()
        if builder.generated_key != "%s/130" % builder.archetype or builder.stage != "build":
            _fail("builder_not_ready")
            return
        tree.current_scene._toggle_pan()
        var center: Vector2 = tree.current_scene.map_rect.get_center()
        tree.current_scene._begin_pan(0,center)
        tree.current_scene._move_pan(center + Vector2(18,12))
        tree.current_scene._end_pan()
        tree.current_scene.zoom_at(center, tree.current_scene.cam_dist * 0.8)
        await tree.process_frame
        tree.current_scene._set_draw()
        if not await _scene("garage"):
            return
        scene_counts.garages += 1
        teardown.append({"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
            "resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
            "heap":Performance.get_monitor(Performance.MEMORY_STATIC)})
        print("BLACK_BOX_CYCLE ", i + 1, "/", cycles)
    tree.process_frame.disconnect(_watch_frame)
    frames.sort()
    var median := float(frames[frames.size()/2])
    var result := {"elapsed_s":(Time.get_ticks_msec() - start_ms)/1000.0,
        "seed":130, "device":DisplayServer.get_name(), "recorder":tree.root.get_node("BlackBox").active,
        "requested_quality":DevSettings.RENDER_QUALITY_NAMES[DevSettings.render_quality()],
        "counts":scene_counts, "frames":frames.size(), "race_render_states":render_states, "median_fps":1000.0/maxf(median,0.001),
        "p95_frame_ms":frames[mini(frames.size()-1,ceili(0.95*frames.size())-1)], "teardowns":teardown}
    var output := FileAccess.open("user://black-box-test-result.json",FileAccess.WRITE)
    if output == null or not output.store_string(JSON.stringify(result)):
        tree.quit(1)
        return
    output.close()
    print("BLACK_BOX_ENDURANCE ",JSON.stringify(result))
    tree.quit()
