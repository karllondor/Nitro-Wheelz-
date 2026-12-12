extends RefCounted
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · run store for the OWNER TRAINING RECORDER (LAB only).
##
## user://nti_reference_runs/<run_id>/ holds one recorded run. A run folder is WRITE-ONCE: it is written
## under <run_id>.partial and renamed when every file is on disk; an existing run id is never reused or
## overwritten. The owner's GOOD / RETRY / DIFFICULT classification and note live in owner.json next to
## the immutable manifest so classifying never rewrites recorded data.
## Exports are ZIP files built in user://nti_reference_exports/ and then handed to the Android storage
## chooser (system "save as" dialog). Nothing is uploaded anywhere.

const RUNS_DIR := "user://nti_reference_runs"
const EXPORT_DIR := "user://nti_reference_exports"
const QUOTA_MB := 400.0
const WARN_PERCENT := 80.0
const CLASSES := ["UNCLASSIFIED", "GOOD", "RETRY", "DIFFICULT"]
const EXPORT_SCHEMA := "nitro.reference_export/1"
const REQUIRED := ["manifest.json", "track.json", "reference_layout.json", "inputs.csv.gz", "telemetry.csv.gz", "events.json", "report.json"]

static var last_error := ""

static func _dir_bytes(path: String) -> int:
    var total := 0
    var d := DirAccess.open(path)
    if d == null:
        return 0
    for f in d.get_files():
        var fa := FileAccess.open(path.path_join(f), FileAccess.READ)
        if fa != null:
            total += fa.get_length()
    for sub in d.get_directories():
        total += _dir_bytes(path.path_join(sub))
    return total

static func quota() -> Dictionary:
    var used := float(_dir_bytes(RUNS_DIR)) / 1048576.0
    var pct := 100.0 * used / QUOTA_MB
    return {"used_mb": used, "quota_mb": QUOTA_MB, "percent": pct, "full": used >= QUOTA_MB, "warn": pct >= WARN_PERCENT}

static func _safe(s: String) -> String:
    var out := ""
    for c in s.to_lower():
        out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "-"
    return out.substr(0, 24)

## Unique, sortable id: <UTC yyyymmdd-hhmmss>_<track>_<car>_<n>. Never names an existing folder.
static func new_run_id(track_id: String, car: String) -> String:
    var t: Dictionary = Time.get_datetime_dict_from_system(true)
    var stamp := "%04d%02d%02d-%02d%02d%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
    var base := "%s_%s_%s" % [stamp, _safe(track_id), _safe(car)]
    var n := 1
    while DirAccess.dir_exists_absolute(RUNS_DIR.path_join("%s_%02d" % [base, n])) \
            or DirAccess.dir_exists_absolute(RUNS_DIR.path_join("%s_%02d.partial" % [base, n])):
        n += 1
    return "%s_%02d" % [base, n]

static func run_path(run_id: String) -> String:
    return RUNS_DIR.path_join(run_id)

## Write a complete run once. files: {name: PackedByteArray}. The manifest gains a files table with sizes
## and SHA-256 of every file. Returns {ok, run_id, dir, bytes, files} or {ok:false, error}.
static func write_run(run_id: String, manifest: Dictionary, files: Dictionary) -> Dictionary:
    last_error = ""
    if run_id.is_empty() or run_id.contains("/") or run_id.contains(".."):
        return _fail("invalid run id")
    var final_dir := run_path(run_id)
    if DirAccess.dir_exists_absolute(final_dir):
        return _fail("run %s already exists; nothing was overwritten" % run_id)
    var tmp := final_dir + ".partial"
    if DirAccess.dir_exists_absolute(tmp):
        return _fail("an unfinished write of %s exists; nothing was overwritten" % run_id)
    if DirAccess.make_dir_recursive_absolute(tmp) != OK:
        return _fail("cannot create %s" % tmp)
    var table := {}
    var total := 0
    for name in files.keys():
        var bytes: PackedByteArray = files[name]
        var fa := FileAccess.open(tmp.path_join(name), FileAccess.WRITE)
        if fa == null:
            return _fail("cannot write %s (%s)" % [name, error_string(FileAccess.get_open_error())])
        fa.store_buffer(bytes)
        fa.close()
        table[name] = {"bytes": bytes.size(), "sha256": _sha(bytes)}
        total += bytes.size()
    var m := manifest.duplicate(true)
    m["files"] = table
    var mb := JSON.stringify(m, " ").to_utf8_buffer()
    var fm := FileAccess.open(tmp.path_join("manifest.json"), FileAccess.WRITE)
    if fm == null:
        return _fail("cannot write manifest.json")
    fm.store_buffer(mb)
    fm.close()
    _write_owner(tmp, "UNCLASSIFIED", "", str(manifest.get("completion", {}).get("status", "")))
    if DirAccess.rename_absolute(tmp, final_dir) != OK:
        return _fail("cannot finalise %s" % run_id)
    return {"ok": true, "run_id": run_id, "dir": final_dir, "bytes": total + mb.size(), "files": table,
        "manifest_sha256": _sha(mb)}

static func _fail(msg: String) -> Dictionary:
    last_error = msg
    return {"ok": false, "error": msg}

static func _sha(bytes: PackedByteArray) -> String:
    var h := HashingContext.new()
    h.start(HashingContext.HASH_SHA256)
    if not bytes.is_empty():
        h.update(bytes)
    return h.finish().hex_encode()

static func _write_owner(dir: String, cls: String, note: String, reason: String) -> bool:
    var fa := FileAccess.open(dir.path_join("owner.json"), FileAccess.WRITE)
    if fa == null:
        return false
    fa.store_string(JSON.stringify({"classification": cls, "note": note, "end_reason": reason,
        "updated": Time.get_datetime_string_from_system(true) + "Z"}, " "))
    fa.close()
    return true

## GOOD / RETRY / DIFFICULT (or UNCLASSIFIED) plus a free note. Only owner.json changes.
static func set_owner(run_id: String, cls: String, note: String) -> bool:
    if not cls in CLASSES or not DirAccess.dir_exists_absolute(run_path(run_id)):
        return false
    var o := owner(run_id)
    return _write_owner(run_path(run_id), cls, note.substr(0, 500), str(o.get("end_reason", "")))

static func owner(run_id: String) -> Dictionary:
    var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(run_path(run_id).path_join("owner.json")))
    return v if v is Dictionary else {"classification": "UNCLASSIFIED", "note": ""}

static func manifest(run_id: String) -> Dictionary:
    var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(run_path(run_id).path_join("manifest.json")))
    return v if v is Dictionary else {}

## Finished run folders, newest first (partial writes are skipped).
static func list_runs() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    var d := DirAccess.open(RUNS_DIR)
    if d == null:
        return out
    var names := Array(d.get_directories())
    names.sort()
    names.reverse()
    for n in names:
        if str(n).ends_with(".partial"):
            continue
        var m := manifest(n)
        if m.is_empty():
            continue
        var o := owner(n)
        out.append({"run_id": n, "track": m.get("track", {}).get("name", ""), "ref_id": m.get("track", {}).get("ref_id", ""),
            "car": m.get("car", {}).get("variant", ""), "mode": m.get("mode", ""),
            "status": m.get("completion", {}).get("status", ""), "reference_status": m.get("completion", {}).get("reference_status", ""),
            "classic": m.get("scores", {}).get("nitro_classic", 0), "reference": m.get("scores", {}).get("reference_score", 0.0),
            "time_s": m.get("completion", {}).get("time_s", 0.0), "created": m.get("created", ""),
            "classification": o.get("classification", "UNCLASSIFIED"), "note": o.get("note", "")})
    return out

static func delete_run(run_id: String) -> bool:
    var p := run_path(run_id)
    var d := DirAccess.open(p)
    if d == null or run_id.is_empty() or run_id.contains(".."):
        return false
    for f in d.get_files():
        d.remove(f)
    return DirAccess.remove_absolute(p) == OK

## Verify a run folder against its manifest files table: {ok, problems}.
static func verify_run(run_id: String) -> Dictionary:
    var problems: Array[String] = []
    var m := manifest(run_id)
    if m.is_empty():
        return {"ok": false, "problems": ["manifest.json missing or unreadable"]}
    for r in REQUIRED:
        if r != "manifest.json" and not m.get("files", {}).has(r):
            problems.append("%s missing from the manifest" % r)
    for name in m.get("files", {}).keys():
        var bytes := FileAccess.get_file_as_bytes(run_path(run_id).path_join(name))
        if _sha(bytes) != str(m["files"][name]["sha256"]):
            problems.append("%s hash mismatch" % name)
    return {"ok": problems.is_empty(), "problems": problems}

## Build a ZIP of the given runs in EXPORT_DIR. Entries: <run_id>/<file>, plus index.csv and EXPORT.json.
## Returns {ok, path, name, bytes, sha256, runs, entries} or {ok:false, error}.
static func export_zip(run_ids: Array, zip_name := "") -> Dictionary:
    last_error = ""
    if run_ids.is_empty():
        return _fail("no runs to export")
    DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
    if zip_name.is_empty():
        var t: Dictionary = Time.get_datetime_dict_from_system(true)
        zip_name = "nitro_reference_%s_%04d%02d%02d-%02d%02d%02d.zip" % ["run" if run_ids.size() == 1 else "all_%d" % run_ids.size(),
            t.year, t.month, t.day, t.hour, t.minute, t.second]
    var path := EXPORT_DIR.path_join(zip_name)
    var n := 2
    while FileAccess.file_exists(path):
        path = EXPORT_DIR.path_join("%s_%d.zip" % [zip_name.get_basename(), n])
        n += 1
    var zip := ZIPPacker.new()
    if zip.open(path) != OK:
        return _fail("cannot create %s" % path)
    var index := PackedStringArray(["run_id,ref_id,track,car,mode,end_reason,reference_status,nitro_classic,reference_score,time_s,classification,note,created"])
    var entries: Array[Dictionary] = []
    for id in run_ids:
        var dir := run_path(str(id))
        var d := DirAccess.open(dir)
        if d == null:
            zip.close()
            return _fail("run %s not found" % id)
        var files := Array(d.get_files())
        files.sort()
        for f in files:
            var bytes := FileAccess.get_file_as_bytes(dir.path_join(f))
            var entry := "%s/%s" % [id, f]
            zip.start_file(entry)
            zip.write_file(bytes)
            zip.close_file()
            entries.append({"entry": entry, "bytes": bytes.size(), "sha256": _sha(bytes)})
        var m := manifest(str(id))
        var o := owner(str(id))
        index.append(",".join(PackedStringArray([id, m.get("track", {}).get("ref_id", ""), _csv(m.get("track", {}).get("name", "")),
            m.get("car", {}).get("variant", ""), m.get("mode", ""), m.get("completion", {}).get("status", ""),
            m.get("completion", {}).get("reference_status", ""), str(m.get("scores", {}).get("nitro_classic", 0)),
            str(m.get("scores", {}).get("reference_score", 0.0)), str(m.get("completion", {}).get("time_s", 0.0)),
            o.get("classification", "UNCLASSIFIED"), _csv(str(o.get("note", ""))), m.get("created", "")])))
    var idx := ("\n".join(index) + "\n").to_utf8_buffer()
    zip.start_file("index.csv")
    zip.write_file(idx)
    zip.close_file()
    entries.append({"entry": "index.csv", "bytes": idx.size(), "sha256": _sha(idx)})
    var meta := JSON.stringify({"schema": EXPORT_SCHEMA, "created": Time.get_datetime_string_from_system(true) + "Z",
        "runs": run_ids, "entries": entries, "note": "Owner-driven reference runs exported from the NITRO REF LAB. Not uploaded by the app."}, " ").to_utf8_buffer()
    zip.start_file("EXPORT.json")
    zip.write_file(meta)
    zip.close_file()
    zip.close()
    var zb := FileAccess.get_file_as_bytes(path)
    return {"ok": true, "path": path, "name": path.get_file(), "bytes": zb.size(), "sha256": _sha(zb), "runs": run_ids.size(), "entries": entries.size() + 1}

static func _csv(s: String) -> String:
    var t := s.replace("\n", " ").replace("\r", " ")
    return "\"" + t.replace("\"", "\"\"") + "\"" if t.contains(",") or t.contains("\"") else t

static func export_all() -> Dictionary:
    var ids: Array = []
    for r in list_runs():
        ids.append(r["run_id"])
    ids.reverse()   # oldest first inside the archive
    return export_zip(ids)

## Copy bytes to a destination chosen by the Android storage chooser (or any writable path) and read
## them back. Returns {ok, path, verified, error}.
static func copy_to(src: String, dest: String) -> Dictionary:
    var bytes := FileAccess.get_file_as_bytes(src)
    if bytes.is_empty():
        return {"ok": false, "error": "export file is empty or missing"}
    var fa := FileAccess.open(dest, FileAccess.WRITE)
    if fa == null:
        return {"ok": false, "error": "cannot write %s (%s)" % [dest, error_string(FileAccess.get_open_error())]}
    fa.store_buffer(bytes)
    fa.close()
    var back := FileAccess.get_file_as_bytes(dest)
    var verified := back.size() == bytes.size() and _sha(back) == _sha(bytes)
    return {"ok": true, "path": dest, "verified": verified, "bytes": bytes.size(), "sha256": _sha(bytes),
        "note": "" if verified else "written; read-back of the chosen location was not possible or differed"}

## Hand an export to the system storage chooser. callback(result: Dictionary) is called once.
## Without a native dialog the ZIP stays in app storage (result.kept_in_app = true).
static func deliver(zip_path: String, callback: Callable) -> void:
    if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
        var err := DisplayServer.file_dialog_show("Save NITRO reference export", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS),
            zip_path.get_file(), false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.zip ; ZIP archive"]),
            func(status: bool, paths: PackedStringArray, _filter: int) -> void:
                if not status or paths.is_empty():
                    callback.call({"ok": false, "cancelled": true, "kept_in_app": true, "path": zip_path,
                        "error": "save cancelled; the ZIP stays in app storage"})
                else:
                    var r := copy_to(zip_path, paths[0])
                    r["kept_in_app"] = true
                    r["app_path"] = zip_path
                    callback.call(r))
        if err == OK:
            return
    callback.call({"ok": false, "kept_in_app": true, "path": zip_path, "absolute": ProjectSettings.globalize_path(zip_path),
        "error": "no system save dialog on this device; the ZIP is kept in app storage"})
