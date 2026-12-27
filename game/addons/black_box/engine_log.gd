extends Logger
## Logger callbacks may run on a rendering/worker thread. Never call the tree,
## emit a log, inspect a backtrace object or perform I/O inside the lock.
const LIMIT := 128
const TYPES := ["engine", "warning", "script", "shader"]
const FAULTS := ["out of memory", "shader compilation", "parse error", "invalid call",
    "null instance", "failed loading resource", "framebuffer", "texture", "buffer", "uniform"]
const SITES := ["race.gd", "race_environment.gd", "race_atmosphere.gd", "terrain_builder.gd",
    "track_builder.gd", "rendering_device.cpp", "texture_storage.cpp", "shader_gles3.cpp",
    "renderer_scene_render_rd.cpp", "variant_utility.cpp"]
var wake_main_thread: Callable
var _mutex := Mutex.new()
var _queue: Array[Dictionary] = []
var _dropped := 0

func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
        _notify: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
    var kind: String = TYPES[clampi(error_type, 0, TYPES.size() - 1)]
    var detail := (code.left(256) + " " + rationale.left(256)).to_lower()
    var fault := "unspecified"
    for term: String in FAULTS:
        if term in detail:
            fault = term
            break
    # The site is classified before enqueueing. Arbitrary file/function names,
    # strings printed by game scripts and absolute paths never enter the queue.
    var site := "game script" if file.begins_with("res://") else "engine"
    var filename := file.get_file()
    if filename in SITES:
        site = filename
    _enqueue(kind, fault, site, clampi(line, 0, 1000000))

func _log_message(_message: String, error: bool) -> void:
    if error:
        _enqueue("engine", "stderr", "engine", 0)

func _enqueue(kind: String, fault: String, site: String, line: int) -> void:
    var now := Time.get_ticks_msec()
    _mutex.lock()
    var first := _queue.is_empty()
    if not _queue.is_empty() and _queue.back().kind == kind and _queue.back().fault == fault and _queue.back().site == site and _queue.back().line == line:
        _queue.back().count += 1
        _queue.back().last_ms = now
    elif _queue.size() < LIMIT:
        _queue.append({"kind":kind, "fault":fault, "site":site, "line":line, "count":1, "first_ms":now, "last_ms":now})
    else:
        _dropped += 1
    _mutex.unlock()
    if first and wake_main_thread.is_valid():
        wake_main_thread.call_deferred()

func take() -> Array[Dictionary]:
    _mutex.lock()
    var batch := _queue
    _queue = []
    if _dropped:
        batch.append({"kind":"overflow", "fault":"queue full", "site":"logger", "line":0, "count":_dropped})
        _dropped = 0
    _mutex.unlock()
    return batch
