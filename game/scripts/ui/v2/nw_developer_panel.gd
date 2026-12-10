extends VBoxContainer
## Settings-style Developer workspace. All options use the existing developer configuration and scene routes.

signal touch_diagnostics_changed(enabled: bool)
signal category_changed(category: String)

const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const SCROLL = preload("res://scripts/ui/touch_scroll.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const PHYSICS = preload("res://scripts/world/terrain/physics_dev.gd")
const TERRAIN = preload("res://scripts/world/terrain/terrain_world.gd")
const RENDER = preload("res://scripts/lighting/race_environment.gd")
const FOREST = preload("res://scripts/world/forest_lab/forest_lab_settings.gd")
const AUDIO_OVERLAY = preload("res://scripts/ui/audio_debug_overlay.gd")
const TOUCH_OVERLAY = preload("res://scripts/ui/touch_diagnostics.gd")
const CATEGORIES := {
    "diagnostics": ["DIAGNOSTICS", "Live overlays and input checks", "diagnostics"],
    "vehicle": ["VEHICLE", "Car models, handling and elevation", "vehicle"],
    "graphics": ["GRAPHICS", "Render quality, shadows and terrain", "graphics"],
    "tools": ["TOOLS", "Presets, benchmarks and system information", "tools"],
}

var _layout: Dictionary
var _unit: float
var _mobile: bool
var _rows: VBoxContainer
var _sheet: VBoxContainer
var _scroll: NitroTouchScroll
var _tabs: Dictionary = {}
var _category: String
var _go: Callable
var _open_elevation: Callable
var _benchmark: Callable
var _overlays: Label
var _clear: Button

func build(layout: Dictionary, category: String, go: Callable, open_elevation: Callable, benchmark: Callable) -> void:
    _configure(layout)
    _go = go
    _open_elevation = open_elevation
    _benchmark = benchmark
    var workspace: BoxContainer = UI.vbox(14.0 * _unit, "Developer workspace") if _mobile else UI.hbox(22.0 * _unit, "Developer workspace")
    workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
    add_child(workspace)
    var tabs := GridContainer.new()
    tabs.name = "Developer categories"
    tabs.columns = 2 if _mobile else 1
    tabs.custom_minimum_size.x = 0.0 if _mobile else 252.0 * _unit
    for spacing in ["h_separation", "v_separation"]:
        tabs.add_theme_constant_override(spacing, roundi(8.0 * _unit))
    workspace.add_child(tabs)
    var category_group := ButtonGroup.new()
    for id in CATEGORIES:
        var data: Array = CATEGORIES[id]
        var tab := UI.button(data[0], select_category.bind(id), _layout, "NWTab", "", "Developer tab " + id)
        tab.icon = NitroUiIcons.canonical(str(data[2]))
        tab.expand_icon = true
        tab.toggle_mode = true
        tab.button_group = category_group
        tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
        tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tab.add_theme_constant_override("icon_max_width", roundi(UI.icon_px(_layout)))
        tab.tooltip_text = data[1]
        _tabs[id] = tab
        tabs.add_child(tab)
    _make_sheet(workspace)
    select_category(category if CATEGORIES.has(category) else "diagnostics")

func build_elevation(layout: Dictionary) -> void:
    _configure(layout)
    _make_sheet(self)
    _begin_section("TERRAIN HANDLING", "Applies to terrain tracks", NitroUiIcons.canonical(CATEGORIES.vehicle[2]))
    var state: Dictionary = PHYSICS.load_settings()
    _choice("Grade force", "Slope force along the road. At 0% the car uses flat arcade handling.",
        ["0%", "25%", "50%", "75%", "100%"], PHYSICS.GRADE_STEPS.find(int(state.grade_force)), _set_grade)
    _switch("Camera pitch", "Tilts the camera with the road's slope.", bool(state.camera_pitch), _set_elevation.bind("camera_pitch"))
    _switch("Banking / body roll", "Shows the car leaning with banked terrain.", bool(state.banking), _set_elevation.bind("banking"))
    _switch("Suspension (visual)", "Shows the suspension following the terrain.", bool(state.suspension), _set_elevation.bind("suspension"))
    _switch("Telemetry overlay", "Displays terrain physics readings during a run.", bool(state.telemetry), _set_elevation.bind("telemetry"))
    _choice("Grounding", "Smooth eases the car onto slopes. Snap follows the surface immediately.",
        ["SMOOTH", "SNAP"], 0 if state.grounding == "smooth" else 1, _set_grounding)

func _configure(layout: Dictionary) -> void:
    _layout = layout
    _unit = float(layout.u)
    _mobile = bool(layout.mobile)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL

func _make_sheet(parent: Container) -> void:
    var box := UI.panel("NWGlass", "Developer content")
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    parent.add_child(box)
    _sheet = UI.vbox(12.0 * _unit)
    box.add_child(_sheet)

func select_category(id: String) -> void:
    if id == _category:
        return
    _category = id
    for key in _tabs:
        var tab: Button = _tabs[key]
        tab.set_pressed_no_signal(key == id)
        UI.set_selected(tab, key == id, "NWTab")
        if _mobile:
            UI.portrait_face(tab, _layout, 52.0, 22.0, theme)
    var data: Array = CATEGORIES[id]
    _begin_section(data[0], data[1], NitroUiIcons.canonical(str(data[2])))
    match id:
        "diagnostics": _build_diagnostics()
        "vehicle": _build_vehicle()
        "graphics": _build_graphics()
        "tools": _build_tools()
    category_changed.emit(id)

func _begin_section(title: String, summary: String, texture: Texture2D) -> void:
    for child in _sheet.get_children():
        _sheet.remove_child(child)
        child.queue_free()
    _sheet.add_child(UI.settings_heading(title, summary, _layout, theme, "", texture))
    _scroll = SCROLL.new()
    _scroll.name = "Developer options scroll"
    _scroll.unit = _unit
    _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    # Reserve the scrollbar gutter even when a short category fits, for a shared right edge.
    _scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
    _sheet.add_child(_scroll)
    _rows = UI.vbox(10.0 * _unit, "Developer option rows")
    _rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _scroll.add_child(_rows)

func _row(title: String, summary: String, control: Control) -> Label:
    if _rows.get_child_count() > 0:
        _rows.add_child(UI.rule(_layout))
    var row := UI.hbox((13.0 if _mobile else 20.0) * _unit, title + " row")
    var copy := UI.vbox(3.0 * _unit)
    copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    copy.add_child(UI.label(title, "NWBody", true))
    var details := UI.label(summary, "NWSmall", true)
    copy.add_child(details)
    row.add_child(copy)
    control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    control.custom_minimum_size.x = (202.0 if _mobile else 262.0) * _unit
    row.add_child(control)
    _rows.add_child(row)
    return details

func _switch(title: String, summary: String, value: bool, apply: Callable, key: String = "") -> void:
    var control := UI.hbox(6.0 * _unit, title if key.is_empty() else key)
    var group := ButtonGroup.new()
    for enabled in [false, true]:
        var text: String = "ON" if enabled else "OFF"
        var button := UI.button(text, Callable(), _layout, "NWSegmentOn" if enabled == value else "NWSegment", "", text)
        button.accessibility_name = "%s %s" % [title, text]
        button.toggle_mode = true
        button.button_group = group
        button.button_pressed = enabled == value
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(func():
            apply.call(enabled)
            _set_switch(control, enabled))
        control.add_child(button)
        if _mobile:
            UI.portrait_face(button, _layout, 45.0, 19.0, theme)
    _row(title, summary, control)

func _set_switch(control: Control, value: bool) -> void:
    for child in control.get_children():
        var button := child as Button
        var selected: bool = (button.name == &"ON") == value
        button.set_pressed_no_signal(selected)
        UI.set_selected(button, selected, "NWSegment")
        if _mobile:
            UI.portrait_face(button, _layout, 45.0, 19.0, theme)

func _choice(title: String, summary: String, names: Array, selected: int, apply: Callable, key: String = "") -> OptionButton:
    var control := OptionButton.new()
    control.name = title if key.is_empty() else key
    control.accessibility_name = title
    control.tooltip_text = summary
    control.custom_minimum_size.y = float(_layout.target)
    control.fit_to_longest_item = false
    control.clip_text = true
    control.alignment = HORIZONTAL_ALIGNMENT_CENTER
    control.add_theme_font_size_override("font_size", roundi((15.0 if not _mobile else 20.0) * _unit))
    control.add_theme_icon_override("arrow", UI.icon_tex("chevron_down", (18.0 if not _mobile else 28.0) * _unit, _layout))
    control.add_theme_constant_override("arrow_margin", roundi(21.0 * _unit))
    for value in names:
        control.add_item(str(value))
    control.select(clampi(selected, 0, names.size() - 1))
    if apply.is_valid():
        control.item_selected.connect(apply)
    var popup: PopupMenu = control.get_popup()
    popup.theme = theme
    popup.add_theme_font_size_override("font_size", roundi((16.0 if not _mobile else 20.0) * _unit))
    popup.add_theme_constant_override("v_separation", roundi((12.0 if not _mobile else 40.0) * _unit))
    popup.max_size.y = roundi(float(_layout.size.y) * (0.52 if _mobile else 0.64))
    if _mobile:
        UI.portrait_face(control, _layout, 48.0, 17.0, theme)
    _row(title, summary, control)
    return control

func _action(title: String, summary: String, caption: String, apply: Callable, key: String = "") -> Button:
    var button := UI.button(caption, apply, _layout, "", "", title if key.is_empty() else key)
    button.accessibility_name = "%s %s" % [title, caption]
    button.add_theme_font_size_override("font_size", roundi((16.0 if not _mobile else 21.0) * _unit))
    if _mobile:
        UI.portrait_face(button, _layout, 48.0, 19.0, theme)
    _row(title, summary, button)
    return button

func _build_diagnostics() -> void:
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.recording_available:
        var state := "ON" if recorder.active else "OFF"
        var selector := _choice("Black Box recording", "Recording is %s this session. Relaunch to apply." % state,
            ["OFF", "ON"], int(DEV.black_box_requested()), Callable())
        var save_error := UI.label("", "NWError", true)
        save_error.hide()
        _rows.add_child(save_error)
        selector.item_selected.connect(func(index: int):
            var err := DEV.set_value("developer", "black_box_recording", index == 1)
            if err != OK:
                selector.select(int(DEV.black_box_requested()))
                save_error.text = "Could not save the recording setting."
            save_error.visible = err != OK)
    if recorder != null and recorder.active:
        _action("Diagnostics Center", "Inspect the session, report an incident or recover the current view.", "OPEN", recorder.open_center)
    _clear = UI.button("TURN ALL OFF", _disable_overlays, _layout, "", "", "Overlays off")
    if _mobile:
        UI.portrait_face(_clear, _layout, 48.0, 17.0, theme)
    _overlays = _row("Diagnostic overlays", "", _clear)
    _overlays.name = "Overlay status"
    _refresh_overlays()
    _action("Controller diagnostics", "Inspect connected controllers, buttons and stick input.",
        "OPEN", _go.bind("res://scenes/dev/input_monitor.tscn"), "Diagnostics")
    _switch("Audio debug overlay", "Shows engine and sound readouts during a race.", AUDIO_OVERLAY.enabled(), _set_audio_overlay, "Audio debug")
    _switch("Touch diagnostics", "Shows touches, hit areas, FPS and wheel angle in supported views.", TOUCH_OVERLAY.enabled(), _set_touch_overlay)
    var layers := ["off", "smoke", "skid", "shadow", "wheels"]
    _choice("Drift layer isolation", "Hides one visual layer during a race to help identify rendering problems.",
        ["OFF", "TYRE SMOKE", "SKID MARKS", "CONTACT SHADOW", "WHEELS"],
        layers.find(DEV.get_value("developer", "hide_layer", "off")), _set_list_value.bind("hide_layer", layers))
    if OS.has_feature("debug") and OS.has_feature("android"):
        _action("Park damage frame test", "Runs the interactive damage frame probe on Android debug builds.", "OPEN", _park_probe)
    var nav: Node = get_tree().root.get_node_or_null("AndroidBack")
    if nav != null and nav.has_method("log_lines"):
        _rows.add_child(UI.rule(_layout))
        var trace := UI.label("SYSTEM BACK LOG\n" + "\n".join(nav.call("log_lines", 3 if not _mobile else 6)), "NWSmall", true)
        trace.name = "System back log"
        _rows.add_child(trace)

func _build_vehicle() -> void:
    _choice("Physics mode", "Applies to the next race. Real Power Test runs are not saved.", ["ARCADE PLUS", "REAL POWER TEST"],
        int(CARS.physics_mode() == CARS.MODE_REAL_POWER), _set_physics_mode)
    _switch("Baseline physics", "Uses the Lada handling profile for every car.", CARS.baseline_physics_forced(), CARS.set_baseline_physics_forced)
    _switch("Car Factory models", "Off shows the earlier procedural Lada and RYU-32 models.",
        CARS.factory_test_models(), CARS.set_factory_test_models, "Factory test models")
    _action("Elevation physics", "Configure grade force, suspension visuals, grounding and terrain telemetry.", "OPEN", _open_elevation)

func _build_graphics() -> void:
    var render_names: Array = RENDER.SHADOW_QUALITY_NAMES.duplicate()
    render_names[3] = "SOFT + 4096 (HP)"
    var quality := _choice("Render quality", "Regular profiles persist. LAB lasts until you close the app or choose a regular profile. Relaunching restores AUTO.",
        render_names, RENDER.shadow_quality(), Callable())
    quality.set_item_tooltip(3, RENDER.SHADOW_QUALITY_NAMES[3])
    var save_error := UI.label("", "NWError", true)
    save_error.name = "Render quality save error"
    save_error.hide()
    _rows.add_child(save_error)
    quality.item_selected.connect(func(index: int):
        var err := DEV.set_value("developer", "shadow_quality", index)
        quality.select(RENDER.shadow_quality())
        if err == OK:
            save_error.hide()
        else:
            _message(save_error, "Render quality could not be saved (%s)." % error_string(err)))
    if RENDER.RQ.powervr_msaa_lab_available():
        var msaa := _choice("PowerVR MSAA test", "Choose HIGH or ULTRA, then reopen Park. The mode is saved for cold starts.",
            ["SAFE MEDIUM", "PROFILE MSAA", "MSAA OFF"], RENDER.RQ.powervr_msaa_lab_mode(), Callable())
        msaa.item_selected.connect(func(index: int):
            var err := DEV.set_value("developer", RENDER.RQ.POWERVR_MSAA_LAB_SETTING, index)
            msaa.select(RENDER.RQ.powervr_msaa_lab_mode())
            if err != OK:
                _message(save_error, "PowerVR MSAA mode could not be saved (%s)." % error_string(err))
            else:
                save_error.hide())
    _switch("Surface polish", "Enables the surface effects without changing the render quality profile.",
        RENDER.surface_polish_enabled(), _set_value.bind("surface_polish"))
    _switch("Tree sun shadows", "Enables sun shadows from trees in Day, Dawn and Golden Hour.", RENDER.tree_shadows(), _set_value.bind("tree_shadows"))
    var wind := [1.0, 0.5, 0.0]
    _choice("Vegetation wind", "Sets how strongly trees sway on terrain tracks.", ["DEFAULT", "HALF", "OFF"],
        wind.find(float(DEV.get_value("developer", "vegetation_wind", 1.0))), _set_list_value.bind("vegetation_wind", wind))
    _choice("Retaining walls", "Controls decorative and essential walls on the next terrain load.", ["ALL", "ESSENTIAL", "OFF"],
        TERRAIN.WALL_MODES.find(TERRAIN.retaining_wall_mode()), _set_list_value.bind("retaining_walls", TERRAIN.WALL_MODES))
    _choice("Forest Lab mode", "Uses the experimental tree set on Touge routes when Forest Lab is selected.",
        ["CLASSIC", "FOREST LAB"], int(FOREST.mode() == "lab"), _set_forest_mode, "Forest lab mode")
    _choice("Forest density", "Sets tree density when Forest Lab is selected.", FOREST.DENSITY_NAMES, int(FOREST.read().density), _set_forest_density)
    _action("Tree designer", "Inspect tree species, edit their appearance, and save presets.",
        "OPEN", _go.bind("res://scenes/forest_lab_designer.tscn"))

func _build_tools() -> void:
    _switch("Auto-save replays", "Keep completed solo runs until the replay library is full.",
        bool(DEV.get_value("developer", "auto_save_replays", false)), _set_value.bind("auto_save_replays"))
    _action("Replay library", "Watch and manage recorded solo runs.", "OPEN",
        _go.bind("res://scenes/replay/library.tscn"))
    _action("Crossover Pass lab", "Drive the separate bridge and tunnel test route.", "OPEN",
        _go.bind("res://scenes/labs/crossover_pass.tscn"))
    _action("Touge markings lab", "Try road paint and solid, breakable or open barriers on the test route.", "OPEN",
        _go.bind("res://scenes/touge_markings_barriers_lab.tscn"))
    var result := UI.label("", "NWBody", true)
    result.hide()
    _action("Restore developer defaults", "Resets developer and test options only.", "RESET", func():
        DEV.reset_defaults()
        _message(result, "Developer defaults restored."), "Developer reset")
    _action("Export developer preset", "Saves the current developer options and copies the preset text.", "EXPORT", func():
        var path := DEV.export_preset()
        _message(result, "Saved to %s" % path if FileAccess.file_exists(path) else "Preset could not be saved."), "Developer export")
    _action("Audio benchmark", "Measures audio synthesis for the Lada and RYU-32 on this device.", "RUN", func():
        _message(result, str(_benchmark.call())))
    _rows.add_child(result)
    _rows.add_child(UI.rule(_layout))
    _rows.add_child(UI.label("Godot %s  •  %s renderer" % [Engine.get_version_info().get("string", ""),
        ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")], "NWSmall", true))

func _message(label: Label, message: String) -> void:
    label.text = message
    label.show()
    _scroll.ensure_control_visible.call_deferred(label)

func _refresh_overlays() -> void:
    var active := PackedStringArray()
    if TOUCH_OVERLAY.enabled():
        active.append("TOUCH")
    if AUDIO_OVERLAY.enabled():
        active.append("AUDIO")
    if bool(PHYSICS.load_settings().telemetry):
        active.append("TELEMETRY")
    _overlays.text = "All overlays off" if active.is_empty() else "Active  •  " + "  /  ".join(active)
    _clear.disabled = active.is_empty()

func _disable_overlays() -> void:
    AUDIO_OVERLAY.set_enabled(false)
    TOUCH_OVERLAY.set_enabled(false)
    touch_diagnostics_changed.emit(false)
    PHYSICS.set_value("telemetry", false)
    _set_switch(_rows.find_child("Audio debug", true, false), false)
    _set_switch(_rows.find_child("Touch diagnostics", true, false), false)
    _refresh_overlays()

func _set_audio_overlay(enabled: bool) -> void:
    AUDIO_OVERLAY.set_enabled(enabled)
    _refresh_overlays()

func _set_touch_overlay(enabled: bool) -> void:
    TOUCH_OVERLAY.set_enabled(enabled)
    touch_diagnostics_changed.emit(enabled)
    _refresh_overlays()

func _set_value(value: Variant, key: String) -> void:
    DEV.set_value("developer", key, value)

func _set_list_value(index: int, key: String, options: Array) -> void:
    _set_value(options[index], key)

func _set_physics_mode(index: int) -> void:
    CARS.set_physics_mode(CARS.MODE_ARCADE_PLUS if index == 0 else CARS.MODE_REAL_POWER)

func _set_forest_mode(index: int) -> void:
    FOREST.set_mode("classic" if index == 0 else "lab")

func _set_forest_density(index: int) -> void:
    FOREST.write_value("density", index)

func _set_grade(index: int) -> void:
    PHYSICS.set_value("grade_force", PHYSICS.GRADE_STEPS[index])

func _set_elevation(enabled: bool, key: String) -> void:
    PHYSICS.set_value(key, enabled)

func _set_grounding(index: int) -> void:
    PHYSICS.set_value("grounding", "smooth" if index == 0 else "snap")

func _park_probe() -> void:
    var probe = load("res://tests/park_damage_capture.gd").new()
    probe.interactive = true
    get_tree().root.add_child(probe)
