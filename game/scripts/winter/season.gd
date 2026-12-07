extends RefCounted
enum Id { SUMMER, WINTER }
const LABELS := ["SUMMER","WINTER"]
const PATH := "user://nitro_season.cfg"
const Surface = preload("surface.gd")

static func selected() -> int:
    var cfg := ConfigFile.new()
    if cfg.load(PATH) == OK and cfg.get_value("conditions","season","SUMMER") == "WINTER":
        return Id.WINTER
    return Id.SUMMER

static func select(value: int) -> void:
    if value not in [Id.SUMMER,Id.WINTER]:
        return
    var cfg := ConfigFile.new()
    cfg.set_value("conditions","season",LABELS[value])
    var error := cfg.save(PATH+".tmp")
    if error == OK:
        error = DirAccess.rename_absolute(PATH+".tmp",PATH)
    if error != OK:
        push_warning("Season preference: "+error_string(error))

static func snapshot(value: int) -> Dictionary:
    var winter := value == Id.WINTER
    return {"revision":1,"season":LABELS[value],"surface":Surface.NAMES[1 if winter else 0],
        "weather":"SNOWFALL" if winter else "CLEAR"}

static func valid_snapshot(data: Variant) -> bool:
    if not data is Dictionary or data.get("season") not in LABELS:
        return false
    var expected := snapshot(LABELS.find(data.season))
    return data.get("revision") == 1 and data.get("weather") == expected.weather and data.get("surface") == expected.surface
