extends RefCounted
## One replaceable last take and eight explicitly saved takes. A full shelf
## requires the player's delete confirmation; corrupt entries are preserved.
const Take = preload("replay_take.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
const DIR := "user://cinematic_replays"
const LAST := "last.nwr"
const CAPACITY := 8
const VERSION := 4
const SUPPORTED_VERSIONS := [1, 2, 3, VERSION]
const MAX_BYTES := 10 * 1024 * 1024
const MAGIC := "NWRP"
static var last_error := ""

static func saved() -> PackedStringArray:
    var files := PackedStringArray()
    if DirAccess.dir_exists_absolute(DIR):
        for file in DirAccess.get_files_at(DIR):
            if valid_name(file) and file != LAST:
                files.append(file)
    files.sort()
    files.reverse()
    return files

static func valid_name(file: String) -> bool:
    return file == LAST or (file.begins_with("take-") and file.ends_with(".nwr") and
        file.trim_prefix("take-").trim_suffix(".nwr").is_valid_int() and file == file.get_file())

static func track_matches(meta: Dictionary) -> bool:
    var path := str(meta.get("track_path", ""))
    return (path.begins_with("res://tracks/") or path.begins_with("user://")) and path.ends_with(".json") and not ".." in path and FileAccess.file_exists(path) and FileAccess.get_sha256(path) == meta.get("layout_sha256", "")

static func _meta_ok(meta: Dictionary) -> bool:
    for key in ["track_path","layout_sha256","track_id","title","car","game_version","car_kind","car_sha256"]:
        if not meta.get(key) is String:
            return false
    if not Cars.ORDER.has(meta.car) or meta.car_kind not in ["factory","coupe","lada"]:
        return false
    if not meta.get("cosmetics") is Dictionary or typeof(meta.get("preset")) not in [TYPE_INT,TYPE_FLOAT]:
        return false
    if typeof(meta.get("scale")) not in [TYPE_FLOAT,TYPE_INT] or not meta.get("created") is String:
        return false
    for key in meta.cosmetics:
        if key not in Cars.COSMETICS.SAVE_FIELDS or not meta.cosmetics[key] is String:
            return false
    if meta.has("ref_lab_setup") and not preload("res://scripts/track_intel/reference/nti_vehicle_setup.gd").valid_snapshot(meta["ref_lab_setup"]):
        return false
    if meta.has("conditions") and not preload("res://scripts/winter/season.gd").valid_snapshot(meta.conditions):
        return false
    if meta.has("smoke_edges_120") and not meta.smoke_edges_120 is String:
        return false
    if meta.has("spin_radius") and (typeof(meta.spin_radius) not in [TYPE_INT,TYPE_FLOAT]
            or not is_finite(float(meta.spin_radius)) or absf(meta.spin_radius) < 0.05 or absf(meta.spin_radius) > 2.0):
        return false
    if meta.has("snow_phase") and (typeof(meta.snow_phase) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(meta.snow_phase)) or meta.snow_phase < 0):
        return false
    if meta.has("atmosphere"):
        if not meta.atmosphere is Dictionary:
            return false
        var atmosphere: Dictionary = meta.atmosphere
        for key in ["seed","phase_seconds"]:
            if typeof(atmosphere.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(atmosphere[key])):
                return false
        if atmosphere.phase_seconds < 0.0 or not atmosphere.get("clouds") is bool:
            return false
    return int(meta.preset) in range(4) and meta.layout_sha256.length()==64 and meta.car_sha256.length()==64

static func save(take: Take, last := false) -> String:
    last_error = ""
    if not take.error.is_empty() or not take.validate() or not _meta_ok(take.meta):
        last_error = take.error if not take.error.is_empty() else "Incomplete recording."
        return ""
    if not last and saved().size() >= CAPACITY:
        last_error = "Library full. Delete a saved replay to make room."
        return ""
    var metadata := take.meta.duplicate()
    if not take.smoke_edges.is_empty():
        # One bit per simulation tick. Even ten minutes of alternating smoke
        # fits the 16 KiB header shared by the QA and Winter readers.
        var bits := PackedByteArray()
        bits.resize(roundi(take.smoke_edges[-1]*120.0)/8+1)
        var previous_tick := -1
        for edge in take.smoke_edges:
            var tick := roundi(edge*120.0)
            if tick <= previous_tick:
                last_error = "Invalid smoke clock."
                return ""
            bits[tick/8] |= 1 << (tick % 8)
            previous_tick = tick
        metadata["smoke_edges_120"] = Marshalls.raw_to_base64(bits)
    var header := JSON.stringify(metadata).to_utf8_buffer()
    if not take.source_header.is_empty() and JSON.parse_string(take.source_header.get_string_from_utf8()) == metadata:
        header = take.source_header
    if header.size() > 16384:
        last_error = "Replay metadata exceeds recording limits."
        return ""
    var err := DirAccess.make_dir_recursive_absolute(DIR)
    var id := int(Time.get_unix_time_from_system() * 1000000)
    var file := LAST if last else "take-%d.nwr" % id
    while not last and FileAccess.file_exists(DIR.path_join(file)):
        id += 1
        file = "take-%d.nwr" % id
    var path := DIR.path_join(file)
    var out := FileAccess.open(path+".tmp", FileAccess.WRITE) if err == OK else null
    if not out:
        last_error = "Replay storage is unavailable."
        return ""
    var payload := PackedByteArray()
    var blocks := [header, take.frames.to_byte_array(), take.impacts.to_byte_array(), take.marks.to_byte_array(), take.visuals.to_byte_array()]
    var version := 2
    if not take.rear_spin.is_empty():
        version = 3
        blocks.append(take.rear_spin.to_byte_array())
        if take.dynamic_snow:
            version = VERSION
            blocks.append(take.snow_events)
    for block in blocks:
        var offset := payload.size()
        payload.resize(offset+4)
        payload.encode_u32(offset, block.size())
        payload.append_array(block)
    var ok := out.store_buffer(MAGIC.to_ascii_buffer()) and out.store_32(version) and out.store_buffer(_digest(payload)) and out.store_buffer(payload)
    out.flush()
    ok = ok and out.get_error() == OK
    out.close()
    if not ok or DirAccess.rename_absolute(path+".tmp", path) != OK:
        last_error = "Could not finish writing the replay."
        return ""
    return file

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
    var hash_context := HashingContext.new()
    hash_context.start(HashingContext.HASH_SHA256)
    hash_context.update(bytes)
    return hash_context.finish()

static func read(file: String) -> Take:
    last_error = "Recording missing, damaged or incompatible."
    if not valid_name(file):
        return null
    var input := FileAccess.open(DIR.path_join(file), FileAccess.READ)
    if not input or input.get_length() < 56 or input.get_length() > MAX_BYTES:
        return null
    if input.get_buffer(4).get_string_from_ascii() != MAGIC:
        return null
    var version := input.get_32()
    if version not in SUPPORTED_VERSIONS:
        return null
    var checksum := input.get_buffer(32)
    var payload := input.get_buffer(input.get_length()-40)
    if _digest(payload) != checksum:
        return null
    var offset := 0
    var blocks: Array[PackedByteArray] = []
    var limits := [16384, Take.MAX_FRAMES*Take.WIDTH*4, Take.MAX_SECONDS*120*8, (Take.MAX_SECONDS*120+2)*Take.MARK_WIDTH*4]
    if version >= 2:
        limits.append(Take.MAX_FRAMES*Take.VISUAL_WIDTH*4)
    if version >= 3:
        limits.append((Take.MAX_SECONDS*120+2)*4)
    if version >= 4:
        limits.append(Take.Journal.MAX_STAMPS*Take.Journal.TIMED_ROW)
    for limit in limits:
        if offset+4 > payload.size():
            return null
        var n := payload.decode_u32(offset)
        offset += 4
        if n > limit or offset+n > payload.size() or (blocks.size() in range(1,6) and n % 4 != 0):
            return null
        blocks.append(payload.slice(offset, offset+n))
        offset += n
    var metadata = JSON.parse_string(blocks[0].get_string_from_utf8())
    if offset != payload.size() or not metadata is Dictionary or not _meta_ok(metadata):
        return null
    var take := Take.new()
    take.source_header = blocks[0]
    take.meta = metadata
    take.frames = blocks[1].to_float32_array()
    take.impacts = blocks[2].to_float32_array()
    take.marks = blocks[3].to_float32_array()
    if version >= 2:
        take.visuals = blocks[4].to_float32_array()
    if version >= 3:
        # Unreleased Studio prototypes used block 5 for pulse times. They
        # predate conditions; recordings have spin_radius and migrated v1/v2
        # copies from that build can have an empty block without spin_radius.
        if version == 3 and not metadata.has("conditions") and (metadata.has("spin_radius") or blocks[5].is_empty()):
            take.smoke_edges = blocks[5].to_float32_array()
        else:
            take.rear_spin = blocks[5].to_float32_array()
            if take.rear_spin.size() != take.count():
                return null
    if version >= 4:
        take.dynamic_snow = true
        take.snow_events = blocks[6]
    if metadata.has("smoke_edges_120"):
        if not take.smoke_edges.is_empty() or take.count() < 2:
            return null
        var encoded: String = metadata.smoke_edges_120
        var bits := Marshalls.base64_to_raw(encoded)
        if bits.is_empty() or bits.size() > Take.MAX_SECONDS*120/8+1 or Marshalls.raw_to_base64(bits) != encoded:
            return null
        for i in bits.size():
            if bits[i] == 0:
                continue
            for bit in 8:
                if bits[i] & (1 << bit):
                    take.smoke_edges.append(float(i*8+bit)/120.0)
        metadata.erase("smoke_edges_120")
    if not take.validate():
        return null
    take.format_version = version
    last_error = ""
    return take

static func erase_saved(file: String) -> Error:
    if not valid_name(file) or file == LAST:
        return ERR_INVALID_PARAMETER
    return DirAccess.remove_absolute(DIR.path_join(file))

## Cheap list preview. Playback always verifies the entire file in read().
static func summary(file: String) -> Dictionary:
    if not valid_name(file):
        return {}
    var input := FileAccess.open(DIR.path_join(file),FileAccess.READ)
    if not input or input.get_length()<44 or input.get_length()>MAX_BYTES:
        return {}
    if input.get_buffer(4).get_string_from_ascii()!=MAGIC or input.get_32() not in SUPPORTED_VERSIONS:
        return {}
    input.seek(40)
    var length := input.get_32()
    if length>16384 or length>input.get_length()-44:
        return {}
    var value = JSON.parse_string(input.get_buffer(length).get_string_from_utf8())
    return value if value is Dictionary and _meta_ok(value) else {}
