extends RefCounted
## Single main-thread writer. Only generated names inside the recorder root
## are ever rotated. One active segment plus three older segments.
const DIR := "user://black_box/sessions/"
const KEEP := 3
var segment_bytes := 1260 * 1024
var session := ""
var directory := ""
var segment := 0
var pending := PackedStringArray()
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
    if pending.size() >= 512:
        drop_count += 1
        return
    pending.append(JSON.stringify(row))

func flush() -> Error:
    if pending.is_empty():
        return storage_error
    while not pending.is_empty():
        var path := directory + "%09d.jsonl" % segment
        var available := segment_bytes - (FileAccess.get_size(path) if FileAccess.file_exists(path) else 0)
        var count := 0
        for line in pending:
            var length := line.to_utf8_buffer().size() + 1
            if length > available:
                break
            available -= length
            count += 1
        if count == 0:
            if pending[0].to_utf8_buffer().size() + 1 > segment_bytes:
                pending.remove_at(0)
                drop_count += 1
            else:
                var obsolete := directory + "%09d.jsonl" % (segment + 1 - 4)
                if segment >= 3 and FileAccess.file_exists(obsolete):
                    storage_error = DirAccess.remove_absolute(obsolete)
                    if storage_error != OK:
                        return storage_error
                segment += 1
            continue
        var data := ("\n".join(pending.slice(0,count)) + "\n").to_utf8_buffer()
        storage_error = _append_bytes(path,data)
        if storage_error != OK:
            return storage_error
        pending = pending.slice(count)
    return OK

func _append_bytes(path: String, data: PackedByteArray) -> Error:
    var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
    if f == null:
        storage_error = FileAccess.get_open_error()
        return storage_error
    f.seek_end()
    var start_at := f.get_position()
    if not f.store_buffer(data):
        f.resize(start_at)
        storage_error = ERR_FILE_CANT_WRITE
        return storage_error
    f.flush()
    if f.get_error() != OK or f.get_length() != start_at + data.size():
        f.resize(start_at)
        storage_error = ERR_FILE_CANT_WRITE
        return storage_error
    f.close()
    return OK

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
