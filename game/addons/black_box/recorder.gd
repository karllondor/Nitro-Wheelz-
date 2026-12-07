extends Node
## Reusable recorder. Subclass the three hooks for build identity, activation
## policy and game context. Provide only fixed IDs and measured numbers.
const Journal = preload("journal.gd")
const Reports = preload("reports.gd")
const EngineLog = preload("engine_log.gd")
const LEVELS := ["DEBUG", "INFO", "WARN", "ERROR", "FATAL"]
var journal := Journal.new()
var reports := Reports.new()
var engine_log: Logger
var active := false
var sequence := 0
var sample_interval_ms := 1000
var recent: Array[Dictionary] = []
var latest_metrics := {}
var system := {}
var _next_sample := 0
var _next_flush := 0
var _next_drain := 0
var _drained_frame := -1
var _frame_count := 0
var _last_sample := 0
var _scene_instance := 0
var _prior_state := {}

func enabled_for_build() -> bool:
    return OS.has_feature("editor") or OS.has_feature("black_box_dev")

func build_identity() -> Dictionary:
    return {"version":ProjectSettings.get_setting("application/config/version"), "channel":"development", "commit":null, "version_code":null}

func game_context() -> Dictionary:
    return {}

func _ready() -> void:
    active = enabled_for_build() and not "--black-box-off" in OS.get_cmdline_user_args()
    set_process(active)
    if not active:
        return
    sample_interval_ms = clampi(int(ProjectSettings.get_setting("black_box/sample_interval_ms",1000)),250,10000)
    journal.segment_bytes = clampi(int(ProjectSettings.get_setting("black_box/segment_bytes",journal.segment_bytes)),16384,journal.segment_bytes)
    reports.limit_bytes = clampi(int(ProjectSettings.get_setting("black_box/incident_bytes",reports.limit_bytes)),16384,reports.limit_bytes)
    process_mode = Node.PROCESS_MODE_ALWAYS
    system = {"godot":Engine.get_version_info().string, "os":OS.get_name(), "os_version":OS.get_version(),
        "android_api":null, "renderer":RenderingServer.get_current_rendering_method(),
        "driver":RenderingServer.get_current_rendering_driver_name(), "gpu":null, "graphics_api":null}
    if DisplayServer.get_name() != "headless":
        system.gpu = RenderingServer.get_video_adapter_name()
        system.graphics_api = RenderingServer.get_video_adapter_api_version()
    if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
        var version = Engine.get_singleton("JavaClassWrapper").wrap("android.os.Build$VERSION")
        if version != null:
            system.android_api = version.SDK_INT
    var identity := build_identity()
    identity.system = system
    journal.start(identity)
    reports.recover_staging()
    engine_log = EngineLog.new()
    engine_log.wake_main_thread = _drain_on_wakeup
    OS.add_logger(engine_log)
    get_tree().root.child_entered_tree.connect(_scene_entered)
    get_tree().scene_changed.connect(_scene_started)
    _scene_started.call_deferred()
    _record("INFO", "session", "started")
    journal.flush()

func _scene_entered(node: Node) -> void:
    if not node.scene_file_path.is_empty():
        _record("DEBUG", "scene", "entering tree", {"scene":scene_id(node)})

func _scene_started() -> void:
    var scene := get_tree().current_scene
    if scene == null or _scene_instance == scene.get_instance_id():
        return
    _scene_instance = scene.get_instance_id()
    var id := scene_id(scene)
    scene.tree_exiting.connect(_scene_ended.bind(id), CONNECT_ONE_SHOT)
    _record("INFO", "scene", "started", {"scene":id})
    _sample()

func scene_id(_scene: Node) -> String:
    return "game"

func _scene_ended(id: String) -> void:
    _record("INFO", "scene", "teardown", {"scene":id, "resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)})

func _row(type: String) -> Dictionary:
    sequence += 1
    return {"seq":sequence, "mono_ms":Time.get_ticks_msec(), "utc":Journal.utc(), "session":journal.session, "type":type}

# Internal typed adapters call this with allowlisted fields only. No logger
# API accepting arbitrary game-generated or player strings is exposed to UI.
func _record(level: String, category: String, message: String, fields: Dictionary = {}) -> void:
    if not active:
        return
    var row := _row("event")
    row.merge({"level":level if level in LEVELS else "INFO", "category":category, "message":message, "fields":fields})
    recent.append(row)
    if recent.size() > 256:
        recent.pop_front()
    journal.append(row)

func _drain_on_wakeup() -> void:
    # A failing disk operation can itself emit an engine error. Defer that
    # batch to the next frame instead of recursively scheduling more writes.
    if Engine.get_process_frames() != _drained_frame:
        _drain()

func _drain() -> void:
    if engine_log == null:
        return
    _drained_frame = Engine.get_process_frames()
    var faults: Array[Dictionary] = engine_log.take()
    for entry in faults:
        _record("WARN" if entry.kind in ["warning", "overflow"] else "ERROR", entry.kind, entry.fault,
            {"site":entry.site, "line":entry.line, "count":entry.count,
            "first_mono_ms":entry.get("first_ms"), "last_mono_ms":entry.get("last_ms")})
    if not faults.is_empty():
        journal.flush()

func _process(_delta: float) -> void:
    var now := Time.get_ticks_msec()
    _frame_count += 1
    if now >= _next_drain:
        _next_drain = now + 100
        _drain()
    if now >= _next_sample:
        _sample()
    if now >= _next_flush:
        _next_flush = now + 2000
        journal.flush()

func _sample() -> void:
    var now := Time.get_ticks_msec()
    var context := game_context()
    var cam := get_viewport().get_camera_3d()
    if is_instance_valid(cam):
        context.camera = {"position":[cam.global_position.x, cam.global_position.y, cam.global_position.z],
            "rotation_rad":[cam.global_rotation.x, cam.global_rotation.y, cam.global_rotation.z],
            "projection":cam.projection, "near":cam.near, "far":cam.far, "fov":cam.fov, "size":cam.size}
    var headless := DisplayServer.get_name() == "headless"
    var memory := int(Performance.get_monitor(Performance.MEMORY_STATIC))
    var vmem := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) if not headless else 0
    latest_metrics = {"fps":Engine.get_frames_per_second(), "frame_mean_ms":(float(now - _last_sample) / _frame_count) if _last_sample > 0 and _frame_count > 0 else null,
        "physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
        "draw_calls":null if headless else int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
        "objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
        "resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "godot_heap_bytes":memory if memory > 0 else null,
        "godot_render_alloc_bytes":vmem if vmem > 0 else null, "process_rss_bytes":null, "queue_drops":journal.drop_count}
    var row := _row("metric")
    row.values = latest_metrics
    row.context = context
    journal.metadata.context = context
    journal.append(row)
    var state: Dictionary = context.get("state", {})
    if state != _prior_state:
        _record("INFO", "game", "state changed", state)
        _prior_state = state
    _frame_count = 0
    _last_sample = now
    _next_sample = now + sample_interval_ms

func mark(previous_id: String = "", screenshot_status: String = "excluded by default") -> String:
    _drain()
    if previous_id.is_empty():
        _record("WARN", "incident", "player marked incident")
        _sample()
    var err := journal.flush()
    var snap := Journal.snapshot(journal.session if previous_id.is_empty() else previous_id)
    if previous_id.is_empty():
        if snap.is_empty():
            snap = {"metadata":journal.metadata.duplicate(true), "events":PackedStringArray(),
                "metrics":PackedStringArray(), "partial":true}
        for line in journal.pending:
            var row: Dictionary = JSON.parse_string(line)
            snap["metrics" if row.type == "metric" else "events"].append(line)
        snap.metadata.context = journal.metadata.context.duplicate(true)
        snap.metadata.termination = "active"
        snap.partial = snap.partial or err != OK or journal.drop_count > 0
    return reports.create(snap, screenshot_status if previous_id.is_empty() else "unavailable for previous session")

func _notification(what: int) -> void:
    if not active or engine_log == null:
        return
    if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED]:
        _drain()
        _record("INFO", "lifecycle", "background" if what == NOTIFICATION_APPLICATION_PAUSED else "foreground")
        journal.flush()

func _exit_tree() -> void:
    if engine_log != null:
        OS.remove_logger(engine_log)
        _drain()
        _record("INFO", "session", "shutdown")
        if journal.flush() == OK:
            journal.metadata.termination = "clean"
            journal.save_meta()
        engine_log = null
