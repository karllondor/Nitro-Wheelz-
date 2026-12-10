extends RefCounted
## One ordered writer. Only generated names inside the recorder root
## are ever rotated. One active segment plus three older segments.
const DIR := "user://black_box/sessions/"
const KEEP := 3
var segment_bytes := 1260 * 1024
var session := ""
var directory := ""
var segment := 0
# The producer transfers immutable data-only rows to one writer at a time.
class Batch:
    var rows: Array[Dictionary]
    var segment: int
    var consumed := 0
    var dropped := 0
    var error := OK

var pending: Array[Dictionary] = []
var _batch: Batch
var _task := -1
var drop_count := 0
var storage_error := OK
var metadata := {}

static func utc() -> String:
    return Time.get_datetime_string_from_system(true) + "Z"

static func new_id() -> String:
    return "%013d-%s" % [roundi(Time.get_unix_time_from_system() * 1000), Crypto.new().generate_random_bytes(8).hex_encode()]

static func valid_id(id: String) -> bool:
    return id.length() == 30 and id.substr(0,13).is_valid_int() and id[13] == "-" and id.substr(14).is_valid_hex_number()

static func sessions() -> PackedStringArray:
    var ids := PackedStringArray()
    if DirAccess.dir_exists_absolute(DIR):
        for id in DirAccess.get_directories_at(DIR):
            if valid_id(id):
                ids.append(id)
    ids.sort()
    ids.reverse()
    return ids

static func read_meta(id: String) -> Dictionary:
    if not valid_id(id):
        return {}
    var path := DIR + id + "/session.json"
    if FileAccess.file_exists(path):
        var parsed := JSON.new()
        if parsed.parse(FileAccess.get_file_as_string(path)) == OK and parsed.data is Dictionary:
            var m: Dictionary = parsed.data
            if m.get("session") == id and m.get("build") is Dictionary and m.get("context") is Dictionary and m.get("termination") in ["clean","interrupted/unknown"]:
                return m
    return {"session":id, "termination":"interrupted/unknown", "build":{}, "context":{}, "metadata_missing":true}

func start(build: Dictionary) -> Error:
    _batch = Batch.new()
    session = new_id()
    directory = DIR + session + "/"
    metadata = {"schema":1, "session":session, "started_utc":utc(), "termination":"interrupted/unknown", "build":build, "context":{}}
    storage_error = DirAccess.make_dir_recursive_absolute(directory)
    if storage_error != OK:
        return storage_error
    storage_error = save_meta()
    if storage_error == OK:
        var older := sessions()
        older.remove_at(older.find(session))
        for id in older.slice(KEEP - 1):
            for file in DirAccess.get_files_at(DIR + id):
                if file in ["session.json", "session.tmp"] or is_segment(file):
                    DirAccess.remove_absolute(DIR + id + "/" + file)
            DirAccess.remove_absolute(DIR + id)
    return storage_error

static func is_segment(file: String) -> bool:
    return file.ends_with(".jsonl") and file.trim_suffix(".jsonl").is_valid_int()

func save_meta() -> Error:
    var path := directory + "session.tmp"
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        return FileAccess.get_open_error()
    var bytes := JSON.stringify(metadata).to_utf8_buffer()
    var good := f.store_buffer(bytes)
    f.close()
    if not good or FileAccess.get_file_as_bytes(path) != bytes:
        return ERR_FILE_CANT_WRITE
    return DirAccess.rename_absolute(path, directory + "session.json")

func append(row: Dictionary) -> void:
    var reserved := _batch.rows.size() if _task >= 0 else 0
    if pending.size() + reserved >= 512:
        drop_count += 1
        return
    pending.append(row)

func _begin_batch() -> void:
    # Swap empty producer and writer buffers only after joining the old task.
    # One Batch object lives for the entire active session.
    var spare := _batch.rows
    _batch.rows = pending
    pending = spare
    _batch.segment = segment
    _batch.consumed = 0
    _batch.dropped = 0
    _batch.error = OK

func _accept(batch: Batch) -> void:
    segment = batch.segment
    drop_count += batch.dropped
    storage_error = batch.error
    if batch.consumed < batch.rows.size():
        var retry := batch.rows.slice(batch.consumed)
        retry.append_array(pending)
        pending = retry
    batch.rows.clear()

func _join() -> void:
    if _task >= 0:
        WorkerThreadPool.wait_for_task_completion(_task)
        _task = -1
        _accept(_batch)

func flush_background() -> void:
    if _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
        return
    _join()
    if pending.is_empty():
        return
    if OS.has_feature("web") and not OS.has_feature("threads"):
        flush()
        return
    _begin_batch()
    _task = WorkerThreadPool.add_task(_write_batch.bind(_batch, directory, segment_bytes))

# At a mark, error, lifecycle edge or shutdown, wait for the older batch
# before writing newer rows. A failed prefix is retried exactly once here.
func flush() -> Error:
    _join()
    if not pending.is_empty():
        _begin_batch()
        _write_batch(_batch, directory, segment_bytes)
        _accept(_batch)
    return storage_error

static func _write_batch(batch: Batch, folder: String, limit: int) -> void:
    var encoded := PackedByteArray()
    var next := 0
    while batch.consumed < batch.rows.size():
        var path := folder + "%09d.jsonl" % batch.segment
        var used := FileAccess.get_size(path) if FileAccess.file_exists(path) else 0
        var bytes := PackedByteArray()
        while next < batch.rows.size():
            if encoded.is_empty():
                encoded = (JSON.stringify(batch.rows[next], "", false) + "\n").to_utf8_buffer()
            if used + bytes.size() + encoded.size() > limit:
                break
            bytes.append_array(encoded)
            encoded = PackedByteArray()
            next += 1
        if not bytes.is_empty():
            batch.error = _append_bytes(path, bytes)
            if batch.error != OK:
                return
            batch.consumed = next
        if encoded.size() > limit:
            next += 1
            batch.dropped += 1
            batch.consumed = next
            encoded = PackedByteArray()
        elif not encoded.is_empty():
            var obsolete := folder + "%09d.jsonl" % (batch.segment + 1 - 4)
            if batch.segment >= 3 and FileAccess.file_exists(obsolete):
                batch.error = DirAccess.remove_absolute(obsolete)
                if batch.error != OK:
                    return
            batch.segment += 1

static func _append_bytes(path: String, data: PackedByteArray) -> Error:
    var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
    if f == null:
        return FileAccess.get_open_error()
    f.seek_end()
    var start_at := f.get_position()
    if f.store_buffer(data):
        f.flush()
        if f.get_error() == OK and f.get_length() == start_at + data.size():
            f.close()
            return OK
    f.resize(start_at)
    return ERR_FILE_CANT_WRITE

static func snapshot(id: String) -> Dictionary:
    var meta := read_meta(id)
    if meta.is_empty() or not DirAccess.dir_exists_absolute(DIR + id):
        return {}
    var result := {"metadata":meta, "events":PackedStringArray(), "metrics":PackedStringArray(), "partial":bool(meta.get("metadata_missing",false))}
    var parser := JSON.new()
    for file in DirAccess.get_files_at(DIR + id):
        if not is_segment(file):
            continue
        var f := FileAccess.open(DIR + id + "/" + file, FileAccess.READ)
        if f == null:
            result.partial = true
            continue
        while f.get_position() < f.get_length():
            var line := f.get_line()
            if parser.parse(line) != OK or not parser.data is Dictionary or parser.data.get("session") != id:
                result.partial = true
                break
            var row: Dictionary = parser.data
            if row.get("type") == "metric":
                result.metrics.append(line)
                if row.has("context"):
                    meta.context = row.context
            else:
                result.events.append(line)
    return result
