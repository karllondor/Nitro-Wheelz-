extends RefCounted
## #164 REF LAB only. Existing #109 grip/lock and exact optional #149 handling.
const STANCE = preload("res://scripts/track_intel/reference/nti_ref_stance.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const PATH := "user://nti_ref_vehicle_setup.cfg"
const ACTIVE := "nitro/ref_lab/vehicle_setup_enabled"
const KAIJU_PATCH := {"slide_drive_accel_limit": 4.6, "powered_handbrake_grip": 0.45, "slide_yaw_damping": 2.35}
const KAIJU_ZERO := {"slide_drive_accel_limit": 0.0, "powered_handbrake_grip": 0.0, "slide_yaw_damping": 0.0}

static func active() -> bool:
    return bool(ProjectSettings.get_setting(ACTIVE, false)) and str(ProjectSettings.get_setting("nitro/selected_track", "")).begins_with("res://tracks/reference/")

static func handling_choice(variant: String) -> String:
    if variant != "a86_kaiju":
        return "original"
    var cfg := ConfigFile.new()
    cfg.load(PATH)
    return "revised" if str(cfg.get_value("handling", variant, "original")) == "revised" else "original"

static func set_handling(variant: String, value: String) -> void:
    if variant != "a86_kaiju":
        return
    var cfg := ConfigFile.new()
    cfg.load(PATH)
    cfg.set_value("handling", variant, "revised" if value == "revised" else "original")
    cfg.save(PATH)

static func apply(model, variant: String, data: Dictionary, baseline_forced: bool) -> void:
    if not active():
        return
    model.apply_profile(KAIJU_ZERO)
    if baseline_forced:
        return
    if variant == "a86_kaiju" and handling_choice(variant) == "revised":
        model.apply_profile(KAIJU_PATCH)
    var st: Dictionary = STANCE.current(variant, data)
    var front: float = STANCE.grip_factor("front", st, data)
    var rear: float = STANCE.grip_factor("rear", st, data)
    if front != 1.0:
        model.front_grip *= front
    if rear != 1.0:
        model.rear_grip *= rear
        model.rear_slide_grip *= rear
    var add: Dictionary = STANCE.kit_lock_add(str(st["steering_kit"]))
    model.steer_lock_rest_deg += float(add["rest"])
    model.steer_lock_mid_deg += float(add["mid"])
    model.steer_lock_high_deg += float(add["high"])

static func snapshot(race) -> Dictionary:
    var m = race.model
    var actual := {}
    for key in DRIVE.TUNABLE + DRIVE.OPTIONAL_SLIDE_TUNABLES:
        actual[key] = float(m.get(key))
    actual["drag_knee_mps"] = float(m.get("drag_knee_mps"))
    actual["drag_high_scale"] = float(m.get("drag_high_scale"))
    var st: Dictionary = race.car_root.ref_lab_stance.duplicate(true) if race.car_root is NitroGlbCar else {}
    var visual: Dictionary = {}
    if race.car_root is NitroGlbCar:
        visual = {"wheel_asset_id": str(race.car_root.cosmetic.get("wheel_asset_id", "")),
            "wheel_fitment": race.car_root.wheel_fitment.duplicate(true),
            "radius_front_m": race.car_root.wheel_radius_front, "radius_rear_m": race.car_root.wheel_radius_rear}
    return {"schema": "nitro.ref_vehicle_setup/1", "enabled": active(),
        "stance": st, "handling": "revised_149" if float(m.get("slide_drive_accel_limit")) > 0.0 else "original",
        "effective_parameters": actual, "visual": visual,
        "effective_sha256": JSON.stringify(actual, "", true).sha256_text()}

static func valid_snapshot(value: Variant) -> bool:
    if not value is Dictionary:
        return false
    var data: Dictionary = value
    if data.get("schema") != "nitro.ref_vehicle_setup/1" or not data.get("stance", {}) is Dictionary:
        return false
    var st: Dictionary = data.get("stance", {})
    for k in ["camber_front", "camber_rear", "spacer_mm_front", "spacer_mm_rear"]:
        if st.has(k) and (typeof(st[k]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(st[k]))):
            return false
    if st.has("steering_kit") and (not st["steering_kit"] is String or not STANCE.kits().has(st["steering_kit"])):
        return false
    return not st.has("wheel_color") or st["wheel_color"] is String
