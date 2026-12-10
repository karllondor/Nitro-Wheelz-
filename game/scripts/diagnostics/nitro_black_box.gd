extends "res://addons/black_box/recorder.gd"
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const STAMP := "res://black_box_build.json"
const SCENES := ["race","terrain_builder","track_builder","track_editor","boot","garage","library","studio","multiplayer_lobby",
    "input_monitor","forest_lab_designer","crossover_pass","touge_markings_barriers_lab"]
const TRACKS := ["benchmark_oval","benchmark_sweepers","driftwood_circuit","event_workshop_29","fuji_speedway_short",
    "nitro_wheelz_park","shin_kawa_full_circuit","shin_kawa_v2","testandori_raceway"]
var _scene_key := 0
var _cached_scene_id := ""
var _stock_paths := {}
var _replay: Node
var stamp := {}
var panel: CanvasLayer
var safe_profile := false
var capture_pending := false
var _viewport_before_safe := {}

func enabled_for_build() -> bool:
    if FileAccess.file_exists(STAMP):
        var parsed := JSON.new()
        if parsed.parse(FileAccess.get_file_as_string(STAMP)) == OK and parsed.data is Dictionary:
            stamp = parsed.data
    return stamp.get("channel") in ["qa", "lab"] or (OS.has_feature("editor") and not OS.has_feature("template"))

func recording_requested() -> bool:
    return ProjectSettings.get_setting("black_box_test/enable_recording", false) == true or (
        OS.has_feature("editor") and "--black-box-on" in OS.get_cmdline_user_args()) or DEV.black_box_requested()

func _ready() -> void:
    super()
    if active:
        for id in TRACKS:
            _stock_paths["res://tracks/" + id + ".json"] = id

func build_identity() -> Dictionary:
    return {"version":ProjectSettings.get_setting("application/config/version"), "channel":stamp.get("channel","editor"),
        "commit":stamp.get("commit"), "version_code":stamp.get("version_code")}

func scene_id(scene: Node) -> String:
    if scene == null:
        return "loading"
    var key := scene.get_instance_id()
    if key != _scene_key:
        var path := scene.scene_file_path
        var id := path.get_file().get_basename()
        _cached_scene_id = id if id in SCENES and path.begins_with("res://scenes/") else "other"
        _scene_key = key
    return _cached_scene_id

func _scene_started() -> void:
    super()
    var scene := get_tree().current_scene
    if safe_profile and scene_id(scene) != "race":
        _safe_viewport(true)
    if scene != null and scene.has_signal("diagnostic_camera_changed") and not scene.is_connected("diagnostic_camera_changed", _camera_changed):
        scene.connect("diagnostic_camera_changed", _camera_changed)

func _scene_ended(id: String) -> void:
    _safe_viewport(false)
    super(id)

func _safe_viewport(enable: bool) -> void:
    var vp := get_viewport()
    if enable and _viewport_before_safe.is_empty():
        _viewport_before_safe = {"scale":vp.scaling_3d_scale,"msaa":vp.msaa_3d}
        vp.scaling_3d_scale = minf(vp.scaling_3d_scale,0.75)
        vp.msaa_3d = Viewport.MSAA_DISABLED
    elif not enable and not _viewport_before_safe.is_empty():
        vp.scaling_3d_scale = _viewport_before_safe.scale
        vp.msaa_3d = _viewport_before_safe.msaa
        _viewport_before_safe.clear()

func _camera_changed(mode: int) -> void:
    _record("INFO", "camera", "switch", {"mode":mode})

func bind_replay(studio: Node) -> void:
    if not active:
        return
    var bridge := preload("res://scripts/diagnostics/replay_diagnostics.gd").new()
    _replay = bridge
    studio.add_child(bridge)
    bridge.tree_exiting.connect(func():
        if _replay == bridge:
            _replay = null, CONNECT_ONE_SHOT)

# Replay Studio 2.1 may supply its effective catalog ID and seasonal enum
# after applying Car Swap / season. Arbitrary replay metadata is never accepted.
func set_replay_presentation(studio: Node, displayed_vehicle_id: String, season: String) -> void:
    if is_instance_valid(_replay) and _replay.get_parent() == studio:
        _replay.set_presentation(displayed_vehicle_id, season)

func hold_replay() -> void:
    if is_instance_valid(_replay):
        _replay.hold()

func release_replay() -> void:
    if is_instance_valid(_replay):
        _replay.release()

func game_context() -> Dictionary:
    if is_instance_valid(_replay):
        return _replay.context()
    var scene = get_tree().current_scene
    var id := scene_id(scene)
    var state := {"scene":id}
    var ctx := {"state":state}
    if id == "race" and is_instance_valid(scene.track):
        var track = scene.track
        state.track = _stock_paths.get(track.track_data_path, "custom")
        state.car = CARS.valid(str(ProjectSettings.get_setting("nitro/car_variant","red")))
        state.seed = track.terrain.field.terrain_seed if is_instance_valid(track.terrain) and track.terrain.field != null else null
        if scene.sfx != null and scene.sfx.comparison != null:
            state.engine_variant = scene.sfx.comparison.active_variant()
        state.race_started = scene.race_started
        state.race_paused = scene.paused
        state.camera_mode = scene.camera_mode
        state.time_of_day = scene.time_of_day
        var env = scene.race_environment
        state.profile_option = env._bound_option
        state.resolved_profile = env._cfg.get("resolved_id")
        state.atlas_requested_px = env._cfg.get("atlas_requested_px")
        state.atlas_submitted_px = env._cfg.get("atlas_submitted_px")
        state.shadow_enabled = env._sun.shadow_enabled if is_instance_valid(env._sun) else null
        state.clouds = env._atmosphere.clouds_enabled if is_instance_valid(env._atmosphere) else null
        ctx.viewport_configured = {"scale_3d":scene.get_viewport().scaling_3d_scale, "msaa":scene.get_viewport().msaa_3d}
    elif id in ["track_builder","terrain_builder"]:
        var terrain := id == "terrain_builder"
        state.tool = "move" if terrain and scene.pan_mode else ("erase" if scene.mode == "erase" else "draw")
        state.seed = scene.terrain_seed if terrain else scene.world_seed
        state.view = scene.view_index if terrain else 0
        ctx.builder = {"zoom":scene.cam_dist if terrain else scene.cam_size,
            "pan":[scene.cam_target.x,scene.cam_target.y,scene.cam_target.z]}
        if terrain:
            ctx.builder.merge({"rebuilds":scene.diag_rebuilds, "camera_rebuilds":scene.diag_camera_rebuilds,
                "generate_ms":scene.diag_generate_ms, "adapt_ms":scene.diag_adapt_ms})
    return ctx

func engine_audition(voice: String, mode: int) -> void:
    if voice in ["STOCK","OPUS","ASTRA","OPUS21","ASTRA21"] and mode >= 0 and mode <= 2:
        _record("INFO", "engine", "audition", {"variant":voice, "source":["live","trace","startup"][mode]})

func open_center(tab: String = "LIVE MONITOR") -> void:
    if active and not is_instance_valid(panel):
        var scene = get_tree().current_scene
        if scene_id(scene) == "race" and is_instance_valid(scene.quick_panel):
            scene.quick_panel.close()
        panel = load("res://scripts/diagnostics/diagnostics_center.gd").new()
        panel.initial_tab = tab
        add_child(panel)

func report_bug() -> void:
    if not active or capture_pending:
        return
    var headless := DisplayServer.get_name() == "headless"
    var saved := mark("", "no rendering viewport" if headless else "not included")
    hold_replay()
    if saved.is_empty() or headless:
        open_center()
        panel.review(saved, null)
        return
    capture_pending = true
    var layers: Array[Node] = []
    var scene = get_tree().current_scene
    if scene_id(scene) == "race" and is_instance_valid(scene.pause_layer) and scene.pause_layer.visible:
        layers.append(scene.pause_layer)
    if is_instance_valid(_replay) and _replay.studio.layer.visible:
        layers.append(_replay.studio.layer)
    if is_instance_valid(panel) and panel.visible:
        layers.append(panel)
    for overlay in layers:
        overlay.hide()
    # Snapshot already safely on disk. A suspended graphics backend must not
    # leave the review waiting indefinitely for a rendering signal.
    var complete := _finish_capture.bind(saved,layers)
    var fallback := get_tree().create_timer(1.5, true, false, true)
    var timeout := func():
        if RenderingServer.frame_post_draw.is_connected(complete):
            RenderingServer.frame_post_draw.disconnect(complete)
            _show_review(saved, layers, null)
    fallback.timeout.connect(timeout, CONNECT_ONE_SHOT)
    RenderingServer.frame_post_draw.connect(complete, CONNECT_ONE_SHOT)

func _finish_capture(saved: String, layers: Array[Node]) -> void:
    var tex := get_viewport().get_texture()
    var frame := tex.get_image() if tex != null else null
    _show_review(saved,layers,frame)

func _show_review(saved: String, layers: Array[Node], frame: Image) -> void:
    for overlay in layers:
        if is_instance_valid(overlay):
            overlay.show()
    capture_pending = false
    if frame == null or frame.is_empty():
        reports.attach(saved,PackedByteArray(),"","viewport readback unavailable")
    open_center()
    panel.review(saved, frame)

func can_restart_process() -> bool:
    # Verified Android 15 stock Godot launcher. Other SDKs keep Close / Relaunch.
    return OS.get_name() == "Android" and system.get("android_api") == 35 and Engine.has_singleton("AndroidRuntime")

func _restart_process() -> Error:
    if not can_restart_process():
        return ERR_UNAVAILABLE
    var activity = Engine.get_singleton("AndroidRuntime").getActivity()
    if activity == null:
        return ERR_UNAVAILABLE
    var instance = activity.getGodot()
    if instance == null:
        return ERR_UNAVAILABLE
    _record("INFO", "lifecycle", "process restart requested")
    if journal.flush() != OK:
        return ERR_FILE_CANT_WRITE
    # The pinned GodotActivity posts to the UI thread and hands off to
    # ProcessPhoenix. The following session has a new OS process and journal.
    activity.onGodotRestartRequested(instance)
    return OK

func recover(action: String) -> Error:
    var scene = get_tree().current_scene
    var id := scene_id(scene)
    match action:
        "reload":
            if is_instance_valid(_replay):
                return _replay.reload_studio()
            if scene == null:
                return ERR_UNAVAILABLE
            return get_tree().reload_current_scene()
        "camera":
            if is_instance_valid(_replay):
                _replay.reset_camera()
            elif id == "race":
                scene.set_camera_mode(0, false)
                scene._snap_cameras()
            elif id == "terrain_builder":
                scene._set_view("3D")
                scene._fit()
            elif id == "track_builder":
                scene._fit_camera(true)
            else:
                return ERR_UNAVAILABLE
        "profile":
            safe_profile = not safe_profile
            DEV.recovery_low = safe_profile
            if is_instance_valid(_replay):
                if not safe_profile:
                    _safe_viewport(false)
                _replay.refresh_quality()
            elif scene != null and id == "race":
                scene.race_environment.bind(scene.track)
                scene._apply_time_of_day(scene.time_of_day)
            else:
                _safe_viewport(safe_profile)
        "defaults":
            DEV.reset_defaults()
            safe_profile = false
            DEV.recovery_low = false
            _safe_viewport(false)
            if is_instance_valid(_replay):
                _replay.refresh_quality()
            elif scene != null and id == "race":
                scene.race_environment.bind(scene.track)
                scene._apply_time_of_day(scene.time_of_day)
            if FileAccess.file_exists(DEV.PATH):
                return ERR_FILE_CANT_WRITE
        "restart":
            return _restart_process()
        "close":
            get_tree().quit()
        _:
            return ERR_UNAVAILABLE
    return OK
