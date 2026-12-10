extends RefCounted
## Marking creates a standalone verified ZIP before the review UI opens.
## Optional attachments can be added to that exact snapshot without re-sampling.
const Journal = preload("journal.gd")
const DIR := "user://black_box/incidents/"
const LIMIT := 50 * 1024 * 1024
const REQUIRED := ["events.jsonl", "metrics.jsonl", "context.json", "README.txt"]
const OPTIONAL := ["screenshot.png", "user_note.txt"]
const NOTE_WORDS := "po przy zmianie kamery szary szara droga znika grafika kamera widok mapa ekran czarny drzewa niebo cienie wyścig zakręt pauza budowniczy na i w jak podczas a after again android artifacts at back before black blue broken builder camera car changed chase clouds crash dark disappears draw drift during editor empty flicker flickers fog frame freezes from garage gray grey green graphics ground had hud in invisible is it lights load loaded map menu missing mode move near night no normal object of on only opaque oval pan pause pink purple race reload render repeats restart road rotated same scene screen shader shadows shin-kawa sky slow startup stops suddenly switch switches switching texture textures the then to top track tree trees view visible when white with without world zoom"
var limit_bytes := LIMIT
var problem := ""
var latest := ""

static func note(text: String) -> String:
    var words := PackedStringArray()
    for token in text.left(240).to_lower().replace("\n"," ").split(" ", false):
        var word := token.trim_suffix(".").trim_suffix(",")
        words.append(word if (" " + word + " ") in (" " + NOTE_WORDS + " ") else "[…]")
    return " ".join(words)

static func digest(bytes: PackedByteArray) -> String:
    var h := HashingContext.new()
    h.start(HashingContext.HASH_SHA256)
    if not bytes.is_empty():
        h.update(bytes)
    return h.finish().hex_encode()

static func files() -> PackedStringArray:
    var found := PackedStringArray()
    if DirAccess.dir_exists_absolute(DIR):
        for file in DirAccess.get_files_at(DIR):
            if file.ends_with(".zip") and Journal.valid_id(file.get_basename()):
                found.append(file)
    found.reverse()
    return found

static func path(name: String) -> String:
    return DIR + name if name.ends_with(".zip") and Journal.valid_id(name.get_basename()) else ""

static func lines(rows: PackedStringArray) -> PackedByteArray:
    return (("\n".join(rows) + "\n") if not rows.is_empty() else "").to_utf8_buffer()

func create(snap: Dictionary, screenshot_status: String) -> String:
    if snap.is_empty():
        problem = "Session unavailable."
        return ""
    var id := Journal.new_id()
    var meta: Dictionary = snap.metadata
    var manifest := {"schema":"black-box/1", "incident":id, "incident_utc":Journal.utc(),
        "session":meta.session, "build":meta.build, "termination_at_capture":meta.termination,
        "history_partial":snap.partial, "missing_fields":[], "screenshot_status":screenshot_status}
    if snap.partial:
        manifest.missing_fields.append("incomplete history")
    if meta.build.is_empty():
        manifest.missing_fields.append("build")
    for key in meta.build:
        if meta.build[key] == null:
            manifest.missing_fields.append("build." + key)
    var system: Dictionary = meta.build.get("system", {})
    for key in system:
        if system[key] == null:
            manifest.missing_fields.append("build.system." + key)
    if meta.context.is_empty():
        manifest.missing_fields.append("context")
    if snap.metrics.is_empty():
        manifest.missing_fields.append("metrics")
    else:
        var latest_sample: Dictionary = JSON.parse_string(snap.metrics[-1])
        var values: Dictionary = latest_sample.get("values", {})
        for key in values:
            if values[key] == null:
                manifest.missing_fields.append("metrics." + key)
    var payload := {"events.jsonl":lines(snap.events), "metrics.jsonl":lines(snap.metrics),
        "context.json":JSON.stringify(meta.context, "  ").to_utf8_buffer(),
        "README.txt":"Read manifest.json first. Order records by seq within session. UTC is wall time. mono_ms is time since process start. Null means unavailable. An interrupted session has unknown termination. Render allocation is Godot-tracked memory. Compare the last good scene/camera with the marked context. In Studio, replay.playback_s is the playhead in seconds. active_camera is the resolved shot, camera_mode is the selected mode and vehicle IDs identify catalog entries. A null season was unavailable. A missing frame is not evidence of a GPU failure.\n".to_utf8_buffer()}
    var name := id + ".zip"
    if not _write(name, manifest, payload):
        return ""
    latest = name
    return name

static func read_manifest(name: String) -> Dictionary:
    var p := path(name)
    var reader := ZIPReader.new()
    if p.is_empty() or reader.open(p) != OK:
        return {}
    var value := JSON.new()
    var parsed := value.parse(reader.read_file("manifest.json").get_string_from_utf8())
    reader.close()
    return value.data if parsed == OK and value.data is Dictionary else {}

static func verify(p: String, expected_manifest := PackedByteArray()) -> bool:
    var reader := ZIPReader.new()
    if reader.open(p) != OK:
        return false
    var manifest_bytes := reader.read_file("manifest.json")
    if not expected_manifest.is_empty() and expected_manifest != manifest_bytes:
        return false
    var parser := JSON.new()
    if parser.parse(manifest_bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
        return false
    var m: Dictionary = parser.data
    if m.get("schema") != "black-box/1" or not m.get("files") is Dictionary:
        return false
    if not Journal.valid_id(str(m.get("session",""))) or not Journal.valid_id(str(m.get("incident",""))):
        return false
    var entries := reader.get_files()
    if entries.size() != m.files.size() + 1:
        return false
    for key in REQUIRED:
        if not m.files.has(key):
            return false
    for key: String in m.files:
        if key not in REQUIRED and key not in OPTIONAL:
            return false
        if key not in entries or not m.files[key] is Dictionary:
            return false
        var bytes := reader.read_file(key)
        if bytes.size() != m.files[key].get("bytes") or digest(bytes) != m.files[key].get("sha256"):
            return false
    return true

func attach(name: String, png: PackedByteArray, user_note: String, capture_status: String = "") -> bool:
    var p := path(name)
    if p.is_empty() or not verify(p):
        problem = "The saved snapshot failed verification."
        return false
    var m := read_manifest(name)
    if png.is_empty() and user_note.strip_edges().is_empty() and capture_status.is_empty() and not m.files.has("screenshot.png") and not m.files.has("user_note.txt"):
        return true
    var reader := ZIPReader.new()
    if reader.open(p) != OK:
        return false
    var payload := {}
    for key: String in REQUIRED:
        payload[key] = reader.read_file(key)
    reader.close()
    if capture_status == "viewport readback unavailable":
        m.screenshot_status = capture_status
    if m.screenshot_status == "included by player":
        m.screenshot_status = "excluded by player"
    if not png.is_empty():
        payload["screenshot.png"] = png
        m.screenshot_status = "included by player"
    if not user_note.strip_edges().is_empty():
        payload["user_note.txt"] = note(user_note).to_utf8_buffer()
    return _write(name, m, payload)

func _write(name: String, manifest: Dictionary, payload: Dictionary) -> bool:
    problem = ""
    var dest := path(name)
    if dest.is_empty() or DirAccess.make_dir_recursive_absolute(DIR) != OK:
        problem = "Cannot open incident storage."
        return false
    var used := 0
    for existing in files():
        used += FileAccess.get_size(path(existing))
    # Bound transient storage as well as committed files. ZIP headers,
    # manifest and DEFLATE expansion fit this bound at the allowed sizes.
    var estimate := 8192
    for bytes: PackedByteArray in payload.values():
        estimate += bytes.size() + ceili(bytes.size() / 100.0)
    if used + estimate > limit_bytes:
        problem = "Incident storage is full. Export and delete a saved report, then retry."
        return false
    var stage := DIR + name + ".tmp"
    var pack := ZIPPacker.new()
    if pack.open(stage) != OK:
        problem = "Cannot create ZIP. Check free storage."
        return false
    manifest.files = {}
    for key in payload:
        manifest.files[key] = {"bytes":payload[key].size(), "sha256":digest(payload[key])}
    payload["manifest.json"] = JSON.stringify(manifest, "  ").to_utf8_buffer()
    var ok := true
    for key in payload:
        if pack.start_file(key) != OK or pack.write_file(payload[key]) != OK or pack.close_file() != OK:
            ok = false
            break
    if pack.close() != OK or not ok or not verify(stage,payload["manifest.json"]):
        problem = "ZIP write or verification failed. Check free storage."
    elif used + FileAccess.get_size(stage) > limit_bytes:
        problem = "Incident storage is full. Export and delete a saved report, then retry."
    elif DirAccess.rename_absolute(stage, dest) != OK:
        problem = "Could not commit the verified ZIP."
    if not problem.is_empty():
        DirAccess.remove_absolute(stage)
        return false
    return true

func recover_staging() -> void:
    if not DirAccess.dir_exists_absolute(DIR):
        return
    for file in DirAccess.get_files_at(DIR):
        if not file.ends_with(".zip.tmp"):
            continue
        var dest := path(file.trim_suffix(".tmp"))
        if dest.is_empty():
            continue
        var stage := DIR + file
        if verify(stage):
            if DirAccess.rename_absolute(stage,dest) != OK:
                problem = "An interrupted incident is waiting for storage recovery."
        else:
            # A partial staged write never replaces a previous verified ZIP.
            DirAccess.remove_absolute(stage)

static func copy_verified(name: String, destination: String) -> Error:
    var source := path(name)
    if source.is_empty() or not verify(source):
        return ERR_FILE_CORRUPT
    if ProjectSettings.globalize_path(destination).simplify_path().begins_with(ProjectSettings.globalize_path("user://black_box/").trim_suffix("/") + "/"):
        return ERR_INVALID_PARAMETER
    var bytes := FileAccess.get_file_as_bytes(source)
    var out := FileAccess.open(destination, FileAccess.WRITE)
    if out == null:
        return FileAccess.get_open_error()
    var ok := out.store_buffer(bytes)
    out.close()
    if not ok or FileAccess.get_file_as_bytes(destination) != bytes:
        return ERR_FILE_CANT_WRITE
    return OK

static func remove(name: String) -> Error:
    var p := path(name)
    return DirAccess.remove_absolute(p) if not p.is_empty() else ERR_INVALID_PARAMETER
