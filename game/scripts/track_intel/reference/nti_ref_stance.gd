extends RefCounted
class_name NitroRefStance
## The player's stance and steering hardware per car (owner brief 2026-12-09): camber and wheel spacers per
## axle, and the steering kit. Saved in its OWN file (user://nitro_stance.cfg), never in the garage /
## progression saves. Camber and spacers are looks. The steering kit also widens the player's steering
## lock (kit_lock_add -> car_catalog.configure_model); STANDARD adds nothing, so a car with no saved choice
## drives exactly as before.

const PATH: String = "user://nitro_stance.cfg"
const KITS_PATH: String = "res://scripts/track_intel/reference/steering_kits.json"
const KIT_ORDER: Array[String] = ["standard", "odessa_cnc", "wisefab_angle"]
const CAMBER_MIN: float = -9.0
const CAMBER_MAX: float = 0.0
const CAMBER_STEP: float = 0.5
const SPACER_MAX_MM: int = 40
const SPACER_STEP_MM: int = 5
## Wheel colour presets [label, hex]. "" = the design's own colour. The garage shows them as chips; any #rrggbb
## stored in the file also works (sanitize keeps a valid hex).
const WHEEL_COLORS: Array = [["STOCK", ""], ["WHITE", "#E8E8EC"], ["SILVER", "#C3C6CB"], ["GUNMETAL", "#3A3D44"],
    ["BLACK", "#18181B"], ["GOLD", "#C6A04A"], ["BRONZE", "#8D5E32"], ["RED", "#B30F1D"], ["ORANGE", "#E0661A"],
    ["YELLOW", "#E8C21A"], ["GREEN", "#1E8E4A"], ["TEAL", "#0FB2B6"], ["BLUE", "#1F4FBF"],
    ["VIOLET", "#6F54B8"], ["PINK", "#E0508F"]]
static var _kits: Dictionary = {}

static func kits() -> Dictionary:
    if _kits.is_empty():
        var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(KITS_PATH))
        _kits = (raw.get("kits", {}) as Dictionary) if raw is Dictionary else {}
    return _kits

## The car's own stance from its model block (no spacers, STANDARD kit).
static func defaults(model: Dictionary) -> Dictionary:
    var cam: Dictionary = model.get("camber_deg", {})
    return {"camber_front": float(cam.get("front", 0.0)), "camber_rear": float(cam.get("rear", 0.0)),
        "spacer_mm_front": 0, "spacer_mm_rear": 0, "steering_kit": "standard", "wheel_color": ""}

static func sanitize(raw: Dictionary, model: Dictionary) -> Dictionary:
    var out: Dictionary = defaults(model)
    for key in ["camber_front", "camber_rear"]:
        if raw.has(key):
            out[key] = snappedf(clampf(float(raw[key]), CAMBER_MIN, CAMBER_MAX), CAMBER_STEP)
    for key in ["spacer_mm_front", "spacer_mm_rear"]:
        if raw.has(key):
            out[key] = clampi(roundi(float(raw[key]) / SPACER_STEP_MM) * SPACER_STEP_MM, 0, SPACER_MAX_MM)
    if raw.has("steering_kit") and kits().has(str(raw["steering_kit"])):
        out["steering_kit"] = str(raw["steering_kit"])
    if raw.has("wheel_color"):
        out["wheel_color"] = valid_color(str(raw["wheel_color"]))
    return out

## "#rrggbb" (lower case) or "" for the design's own colour.
static func valid_color(hex: String) -> String:
    var h: String = hex.strip_edges().to_lower()
    if h.length() == 7 and h.begins_with("#") and h.substr(1).is_valid_hex_number():
        return h
    return ""

static func current(variant: String, model: Dictionary) -> Dictionary:
    var raw: Dictionary = {}
    var cfg := ConfigFile.new()
    if cfg.load(PATH) == OK and cfg.has_section("stance_" + variant):
        for key in cfg.get_section_keys("stance_" + variant):
            raw[key] = cfg.get_value("stance_" + variant, key)
    return sanitize(raw, model)

static func save(variant: String, stance: Dictionary, model: Dictionary) -> void:
    var clean: Dictionary = sanitize(stance, model)
    var cfg := ConfigFile.new()
    cfg.load(PATH)
    for key in clean.keys():
        cfg.set_value("stance_" + variant, key, clean[key])
    cfg.save(PATH)

## Reset to the car's own stance (also removes the saved section).
static func reset(variant: String) -> void:
    var cfg := ConfigFile.new()
    if cfg.load(PATH) == OK and cfg.has_section("stance_" + variant):
        cfg.erase_section("stance_" + variant)
        cfg.save(PATH)

## Grip of one axle relative to the car's OWN stance (the default stance = exactly 1.0).
## Camber: the tyre grips best near CAMBER_OPT; every degree away costs grip (square law), so a little negative
## camber helps and a lot hurts. Spacers: a wider track adds grip up to SPACER_GOOD_MM, past that the wheel is
## over-hung and the gain shrinks. Both numbers are tuning estimates, not measurements.
const CAMBER_OPT: float = -3.0
const CAMBER_COST: float = 0.004
const SPACER_GAIN_PER_MM: float = 0.0008
const SPACER_GOOD_MM: float = 20.0

static func _camber_grip(deg: float) -> float:
    return -CAMBER_COST * (deg - CAMBER_OPT) * (deg - CAMBER_OPT)

static func _spacer_grip(mm: float) -> float:
    return SPACER_GAIN_PER_MM * minf(mm, SPACER_GOOD_MM) - SPACER_GAIN_PER_MM * 0.5 * maxf(mm - SPACER_GOOD_MM, 0.0)

static func grip_factor(axle: String, stance: Dictionary, model: Dictionary) -> float:
    var def: Dictionary = defaults(model)
    var camber: float = _camber_grip(float(stance.get("camber_" + axle, 0.0))) - _camber_grip(float(def["camber_" + axle]))
    var spacer: float = _spacer_grip(float(stance.get("spacer_mm_" + axle, 0)))
    return 1.0 + camber + spacer

## Steering-lock additions (degrees at rest / 72 km/h / 162 km/h) of the installed kit; zeros for STANDARD.
static func kit_lock_add(kit_id: String) -> Dictionary:
    var kit: Dictionary = kits().get(kit_id, {})
    var add: Dictionary = kit.get("lock_add_deg", {})
    return {"rest": float(add.get("rest", 0.0)), "mid": float(add.get("mid", 0.0)), "high": float(add.get("high", 0.0))}
