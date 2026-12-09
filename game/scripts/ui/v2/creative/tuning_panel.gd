extends RefCounted

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const CURVE = preload("res://scripts/ui/v2/creative/steering_curve.gd")
const STANCE = preload("res://scripts/vehicles/car_stance.gd")

const DIFFERENTIALS: Array = [
    ["BASELINE", "Current arcade handling. The physical differential and final-drive ratio are unknown."],
    ["WELDED", "Future concept. Mechanically couples axle speeds."],
    ["LSD", "Future concept. Partial locking with calibration to be determined."],
    ["SPORT DRIFT", "Future concept. Drift-focused differential calibration to be determined."],
    ["PRO DRIFT", "Future concept. Adjustable final drive and calibration to be determined."]
]

## The steering lock curve of a car (km/h, degrees) with a steering kit fitted (default STANDARD = the game's).
static func steering_anchors(variant: String, kit_id: String = "standard") -> PackedVector2Array:
    var model := DRIVE.new()
    model.apply_profile(CARS.handling(variant))
    var add: Dictionary = STANCE.kit_lock_add(kit_id)
    model.steer_lock_rest_deg += float(add.rest)
    model.steer_lock_mid_deg += float(add.mid)
    model.steer_lock_high_deg += float(add.high)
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

## `hooks` (set by the garage): stance -> Dictionary, step(axle, field, dir), reset(), kit(id), kit_id -> String.
static func comparison(variant: String, layout: Dictionary, category: String, hooks: Dictionary = {}) -> PanelContainer:
    if category == "stance" and not hooks.is_empty():
        return _stance_card(layout, hooks)
    if category == "steering" and not hooks.is_empty():
        return _steering_card(variant, layout, hooks)
    if category == "wheelcolor" and not hooks.is_empty():
        return _wheel_color_card(layout, hooks)
    var panel := UI.card("DIFFERENTIAL", layout, "wrench", "NWGlass")
    var body := UI.body(panel)
    body.add_child(UI.label("COMPARE CONCEPTS  •  GAME PROFILE READ ONLY", "NWKicker", true))
    var options: Array = DIFFERENTIALS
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
    body.add_child(UI.label("Differential concepts cannot be installed yet. Stance and steering kits install as you pick them.", "NWMuted", true))
    return panel

static func _stance_card(layout: Dictionary, hooks: Dictionary) -> PanelContainer:
    var st: Dictionary = (hooks["stance"] as Callable).call()
    var panel := UI.card("STANCE", layout, "wrench", "NWGlass")
    var body := UI.body(panel)
    body.add_child(UI.label("CAMBER AND SPACERS  •  EACH AXLE SEPARATELY  •  SAVED PER CAR", "NWKicker", true))
    body.add_child(UI.label("The camera moves to the axle you change. More negative camber leans the top of the tyre in. A spacer pushes the wheel out of the arch. Both change the grip of that axle: a little negative camber and a few mm of spacer help, a lot of either costs grip. + makes the camber more negative and the spacer thicker.", "NWMuted", true))
    for axle in ["front", "rear"]:
        body.add_child(UI.label("%s AXLE" % axle.to_upper(), "NWCaps"))
        _stance_row(body, layout, hooks, axle, "camber_" + axle, "CAMBER", "%.1f°" % float(st["camber_" + axle]), "−", "+")
        _stance_row(body, layout, hooks, axle, "spacer_mm_" + axle, "SPACER", "%d mm" % int(st["spacer_mm_" + axle]), "−", "+")
        var grip: float = STANCE.grip_factor(axle, st, (hooks["model"] as Callable).call())
        var g := UI.label("%s GRIP  %+.1f%%  •  %s" % [axle.to_upper(), (grip - 1.0) * 100.0, _grip_hint(axle, st)], "NWCaps")
        g.name = "Stance grip " + axle
        body.add_child(g)
    var reset := UI.button("RESET TO CAR DEFAULT", func(): (hooks["reset"] as Callable).call(), layout, "NWTab", "", "Stance reset")
    reset.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.add_child(reset)
    return panel

## Wheel colour: the design's painted parts (face, painted lip, cap) take the chosen colour; polished lips, nuts
## and the tyre stay. Saved per car with the stance, shown in the garage, the race and the replays.
static func _wheel_color_card(layout: Dictionary, hooks: Dictionary) -> PanelContainer:
    var st: Dictionary = (hooks["stance"] as Callable).call()
    var current: String = str(st.get("wheel_color", ""))
    var panel := UI.card("WHEEL COLOUR", layout, "wrench", "NWGlass")
    var body := UI.body(panel)
    body.add_child(UI.label("%s  •  PAINT COLOUR  •  SAVED PER CAR" % str((hooks["wheel_name"] as Callable).call()).to_upper(), "NWKicker", true))
    body.add_child(UI.label("Pick a colour for the painted parts of the wheel. STOCK is the design's own colour. Polished lips, nuts and the tyre keep their finish.", "NWMuted", true))
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", int(6.0 * float(layout.u)))
    grid.add_theme_constant_override("v_separation", int(6.0 * float(layout.u)))
    for entry in STANCE.WHEEL_COLORS:
        var hex: String = str(entry[1])
        var chip := UI.button(("● " if hex == current else "") + str(entry[0]), func(): (hooks["color"] as Callable).call(hex), layout, "NWTab", "", "Wheel colour " + str(entry[0]))
        chip.toggle_mode = true
        chip.button_pressed = hex == current
        chip.icon = _chip_icon(hex)
        chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        chip.clip_text = true
        grid.add_child(chip)
    body.add_child(grid)
    body.add_child(UI.button("NEXT WHEEL DESIGN", func(): (hooks["wheel_next"] as Callable).call(), layout, "NWTab", "", "Wheel colour next design"))
    return panel

static func _chip_icon(hex: String) -> Texture2D:
    var image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
    if hex == "":
        image.fill(Color(0.0, 0.0, 0.0, 0.0))
        for i in range(20):
            image.set_pixel(i, i, Color(0.8, 0.8, 0.85))
            image.set_pixel(19 - i, i, Color(0.8, 0.8, 0.85))
    else:
        image.fill(Color.html(hex))
    return ImageTexture.create_from_image(image)

static func _grip_hint(axle: String, st: Dictionary) -> String:
    var camber: float = float(st["camber_" + axle])
    if camber < STANCE.CAMBER_OPT - 3.0:
        return "too much camber: less grip"
    if camber > STANCE.CAMBER_OPT + 1.5:
        return "little camber: tyre not loaded on its edge"
    return "camber near the grip optimum"

static func _stance_row(body: BoxContainer, layout: Dictionary, hooks: Dictionary, axle: String, field: String, caption: String, value: String, less: String, more: String) -> void:
    var row := UI.hbox(8.0 * float(layout.u), "Stance row " + field)
    var label := UI.label("%s  %s" % [caption, value], "NWBody", true)
    label.name = "Stance value " + field
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    # "+" = more camber (more negative) or a thicker spacer.
    row.add_child(UI.button(less, func(): (hooks["step"] as Callable).call(axle, field, -1), layout, "NWTab", "", "Stance %s less" % field))
    row.add_child(UI.button(more, func(): (hooks["step"] as Callable).call(axle, field, 1), layout, "NWTab", "", "Stance %s more" % field))
    body.add_child(row)

static func _steering_card(variant: String, layout: Dictionary, hooks: Dictionary) -> PanelContainer:
    var installed: String = str((hooks["kit_id"] as Callable).call())
    var panel := UI.card("STEERING KITS", layout, "wrench", "NWGlass")
    var body := UI.body(panel)
    body.add_child(UI.label("A KIT CHANGES THE REAL STEERING LOCK  •  INSTALLS WHEN PICKED", "NWKicker", true))
    body.add_child(UI.label("STEERING LOCK WITH THIS KIT", "NWCaps"))
    body.add_child(CURVE.new(steering_anchors(variant, installed), float(layout.u), bool(layout.mobile)))
    var kits: Dictionary = STANCE.kits()
    var group := ButtonGroup.new()
    for id in STANCE.KIT_ORDER:
        if not kits.has(id):
            continue
        var kit: Dictionary = kits[id]
        var button := UI.button("%s  •  %s" % [kit.name, "INSTALLED" if id == installed else "INSTALL"],
            func(): (hooks["kit"] as Callable).call(id), layout, "NWTab", "", "Steering kit " + id)
        button.toggle_mode = true
        button.button_group = group
        button.button_pressed = id == installed
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        body.add_child(button)
    var anchors: PackedVector2Array = steering_anchors(variant, installed)
    var kit_now: Dictionary = kits.get(installed, {})
    var detail := UI.label("%s\nLOCK %.0f° standing  •  %.0f° at 72 km/h  •  %.0f° at 162 km/h" % [str(kit_now.get("note", "")), anchors[0].y, anchors[1].y, anchors[2].y], "NWBody", true)
    detail.name = "Tuning comparison detail"
    body.add_child(detail)
    return panel
