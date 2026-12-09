extends RefCounted
const Dev = preload("res://scripts/dev_settings.gd")
const MODES := ["A","B","C"]
const DEPTHS := [55,80,95,120]

static func mode() -> int:
    var name := OS.get_environment("WINTER3_MODE")
    return MODES.find(name) if name in MODES else clampi(int(Dev.get_value("winter3","mode",0 if OS.has_feature("winter_a120") else 2)),0,2)

static func depth_mm() -> int:
    var requested := OS.get_environment("WINTER3_DEPTH").to_int()
    return requested if requested in DEPTHS else DEPTHS[clampi(int(Dev.get_value("winter3","depth",3 if OS.has_feature("winter_a120") else 2)),0,3)]
