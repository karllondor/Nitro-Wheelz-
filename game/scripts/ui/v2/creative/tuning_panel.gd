extends RefCounted

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const CURVE = preload("res://scripts/ui/v2/creative/steering_curve.gd")

const DIFFERENTIALS: Array = [
    ["BASELINE", "Current arcade handling. The physical differential and final-drive ratio are unknown."],
    ["WELDED", "Future concept. Mechanically couples axle speeds."],
    ["LSD", "Future concept. Partial locking with calibration to be determined."],
    ["SPORT DRIFT", "Future concept. Drift-focused differential calibration to be determined."],
    ["PRO DRIFT", "Future concept. Adjustable final drive and calibration to be determined."]
]
const STEERING_KITS: Array = [
    ["STANDARD", "Current game steering lock depends on speed."],
    ["SPORT KIT", "Future concept. Steering curve to be determined."],
    ["PRO KIT", "Future concept. Steering curve to be determined."]
]

static func steering_anchors(variant: String) -> PackedVector2Array:
    var model := DRIVE.new()
    model.apply_profile(CARS.handling(variant))
    var points := PackedVector2Array()
    for speed in [0.0, 20.0, 45.0]:
        points.append(Vector2(speed * 3.6, rad_to_deg(model._max_steer_for_speed(speed))))
    return points

static func profile(variant: String, layout: Dictionary) -> PanelContainer:
    var panel := UI.card("VEHICLE PROFILE", layout, "stats", "NWGlass")
    var body := UI.body(panel)
    var entries := _profile_stats(variant)
    if layout.mobile:
        for entry in entries:
            body.add_child(UI.stat_row(entry.icon, entry.label, entry.value, entry.tag, layout))
    else:
        var row := UI.hbox(12.0 * float(layout.u))
        body.add_child(row)
        for entry in entries:
            if entry.label == "POWER / WEIGHT":
                continue
            var stat := UI.vbox(0.0)
            stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            stat.add_child(UI.label(entry.label, "NWSmall", true))
            stat.add_child(UI.label(entry.value, "NWData", true))
            stat.add_child(UI.label(entry.tag, "NWSmall", true))
            row.add_child(stat)
    body.add_child(UI.label(DATA.car_source(variant), "NWSmall", true))
    if CARS.real_power_active():
        body.add_child(UI.label("Real Power diagnostic active • test drives do not record ranked results.", "NWMuted", true))
    elif CARS.baseline_physics_forced():
        body.add_child(UI.label("Game handling • shared baseline override", "NWMuted", true))
    else:
        body.add_child(UI.label("Game handling • Arcade Plus", "NWMuted", true))
    return panel

static func _profile_stats(variant: String) -> Array[Dictionary]:
    var id: String = str(CARS.profile(variant).get("id", ""))
    var entries: Array[Dictionary] = []
    for entry in DATA.car_stats(variant):
        if entry.label in ["POWER", "MASS", "POWER / WEIGHT"]:
            if id == "lada_n20" and entry.label == "POWER":
                entry.tag = "ESTIMATE"
            entries.append(entry)
    var torque_tag: String = str({"e30_blessed": "PUBLISHED", "lada_13b": "PUBLISHED",
        "lada_n20": "ESTIMATE", "ryu32_v8": "OWNER SPEC"}.get(id, "UNKNOWN"))
    var torque: float = 0.0
    for sample in CARS.real_power(variant).get("torque_table", []):
        torque = maxf(torque, float(sample[1]))
    entries.append({"icon": "bolt", "label": "PEAK TORQUE",
        "value": "%.0f Nm" % torque if torque > 0.0 else "Unknown", "tag": torque_tag})
    return entries

static func comparison(variant: String, layout: Dictionary, category: String) -> PanelContainer:
    var steering: bool = category == "steering"
    var panel := UI.card("STEERING KITS" if steering else "DIFFERENTIAL", layout, "wrench", "NWGlass")
    var body := UI.body(panel)
    body.add_child(UI.label("COMPARE CONCEPTS  •  GAME PROFILE READ ONLY", "NWKicker", true))
    if steering:
        body.add_child(UI.label("CURRENT STEERING LOCK", "NWCaps"))
        body.add_child(CURVE.new(steering_anchors(variant), float(layout.u), bool(layout.mobile)))
    var options: Array = STEERING_KITS if steering else DIFFERENTIALS
    var detail := UI.label(options[0][1], "NWBody", true)
    detail.name = "Tuning comparison detail"
    var group := ButtonGroup.new()
    for i in range(options.size()):
        var option: Array = options[i]
        var button := UI.button("%s  •  %s" % [option[0], "CURRENT" if i == 0 else "FUTURE"],
            func(): detail.text = option[1], layout, "NWTab", "", "Tuning concept " + str(option[0]))
        button.toggle_mode = true
        button.button_group = group
        button.button_pressed = i == 0
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        body.add_child(button)
    body.add_child(detail)
    body.add_child(UI.label("Upgrade installation is unavailable.", "NWMuted", true))
    return panel
