extends RefCounted
## Local collection. Even an empty saved collection has a version, so deletions
## survive upgrades and a new Studio session.
const PATH := "user://replay_camera_presets.cfg"
const VERSION := 1
const Framing = preload("replay_framing.gd")
# Owner reference set v003. These car-local transforms are independent of AUTO.
const STARTERS := [
    ["owner_ref_03", "Touge Overview", Vector3(16,21,23), Vector3(0,0.65,-3.5), 45.0, Vector2(-0.08,0.07)],
    ["owner_ref_06", "Rear Cinematic — Static", Vector3(-2.6,3.8,9.25), Vector3(0,0.9,-0.65), 52.0, Vector2(0.08,0.10)],
    ["owner_ref_08", "High Rear Close", Vector3(2.7,4.4,5.6), Vector3(0,0.75,-0.45), 50.0, Vector2(0.18,0.22)],
    ["owner_ref_09", "Rear Quarter Close", Vector3(3.55,1.8,4.8), Vector3(0,0.77,-0.45), 47.0, Vector2(-0.23,0.15)],
    ["owner_ref_12", "Offset Rear", Vector3(-4.1,2.2,5.65), Vector3(0,0.74,-0.65), 48.0, Vector2(0.25,0.15)],
    ["owner_ref_14", "Wheel & Body Detail", Vector3(-1.72,0.47,2.26), Vector3(-0.86,0.38,1.04), 49.0, Vector2(0.18,-0.01)],
]
var entries: Array[Dictionary] = []
var path: String
var read_only := false

func _init(storage_path := PATH) -> void:
    path = storage_path

func open() -> Error:
    entries.clear()
    read_only = false
    var cfg := ConfigFile.new()
    var error := cfg.load(path)
    if error == ERR_FILE_NOT_FOUND:
        for shot in STARTERS:
            var aim := Framing.aim(shot[2],shot[3],shot[4],9.0/16.0,shot[5])
            var pose := Transform3D(Basis.IDENTITY, shot[2]).looking_at(aim)
            entries.append({
                "id":shot[0], "name":shot[1], "pose":pose, "relative":true,
                "fov":shot[4], "size":14.0, "projection":Camera3D.PROJECTION_PERSPECTIVE,
                "photo":{},
            })
        return _persist(entries)
    if error != OK or cfg.get_value("collection","version",0) != VERSION:
        read_only = true
        return error if error != OK else ERR_FILE_UNRECOGNIZED
    var saved: Variant = cfg.get_value("collection","entries",null)
    if not saved is Array:
        read_only = true
        return ERR_FILE_CORRUPT
    var ids := {}
    for item in saved:
        if not _valid(item) or ids.has(item.id):
            read_only = true
            entries.clear()
            return ERR_FILE_CORRUPT
        ids[item.id] = true
        entries.append(item)
    return OK

static func _valid(item: Variant) -> bool:
    return item is Dictionary and item.get("id") is String and not item.id.is_empty() \
        and item.get("name") is String and not item.name.strip_edges().is_empty() \
        and item.get("pose") is Transform3D and item.pose.is_finite() \
        and absf(item.pose.basis.determinant() - 1.0) < 0.005 \
        and item.get("relative") is bool and typeof(item.get("fov")) == TYPE_FLOAT \
        and item.fov >= 5.0 and item.fov <= 120.0 and typeof(item.get("size")) == TYPE_FLOAT \
        and item.size >= 1.0 and item.size <= 150.0 and item.get("projection") in [0,1] \
        and item.get("photo") is Dictionary

func save(index: int, text: String, frame: Dictionary) -> Error:
    var title := text.strip_edges().left(40)
    if title.is_empty() or index < -1 or index >= entries.size():
        return ERR_INVALID_PARAMETER
    var next := entries.duplicate(true)
    var item := frame.duplicate(true)
    item.name = title
    item.id = entries[index].id if index >= 0 else Crypto.new().generate_random_bytes(12).hex_encode()
    if not _valid(item):
        return ERR_INVALID_DATA
    if index < 0:
        next.append(item)
    else:
        next[index] = item
    return _persist(next)

func remove(index: int) -> Error:
    if index < 0 or index >= entries.size():
        return ERR_INVALID_PARAMETER
    var next := entries.duplicate(true)
    next.remove_at(index)
    return _persist(next)

func _persist(next: Array[Dictionary]) -> Error:
    if read_only:
        return ERR_UNAUTHORIZED
    var cfg := ConfigFile.new()
    cfg.set_value("collection","version",VERSION)
    cfg.set_value("collection","entries",next)
    var temporary := path + ".tmp"
    var error := cfg.save(temporary)
    if error == OK:
        error = DirAccess.rename_absolute(temporary,path)
    if error == OK:
        entries = next
    return error
