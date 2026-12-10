extends Control
class_name NitroPauseMenu
## Single modal pause overlay. Blocks touch to old race controls.
## Holds the shared player settings panel: sound on/off, engine / tyres /
## effects volumes and the interface accent colour (every HUD panel, glow,
## bar and button reads STYLE.PINK, so a new swatch recolours the whole UI
## immediately). Settings persist in user://nitro_settings.cfg.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const LIGHTING_SELECTOR = preload("res://scripts/ui/lighting_selector.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const SETTINGS = preload("res://scripts/ui/settings_panel.gd")
const ICONS = preload("res://scripts/ui/ui_icons.gd")
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")

var _on_resume: Callable
var _on_restart: Callable
var _on_garage: Callable
var _on_edit: Callable
## NITRO WHEELZ PARK (issue #27): an optional extra row (TUTORIAL ON / OFF).
var extra_label: String = ""
var _on_extra: Callable
var _park_options: Dictionary = {}
var _lighting: Dictionary = {}
var _time_picker: HBoxContainer
var settings: NitroSettingsPanel
## v0.1.27: settings fold away under SOUND & STYLE (more readable menu).
static var settings_open: bool = false
## v0.1.63 (owner QA: oversized pause menu, glyph boxes on the Web): desktop / Web uses compact real-pixel metrics and vector
## icons; the phone layout keeps its numbers. _cm scales the button heights / fonts of the compact menu.
var compact: bool = false
var _cm: float = 1.0
var _z: float = 1.0
var _unit: float = 1.0

func show_pause(on_resume: Callable,on_restart: Callable,on_garage: Callable,on_edit: Callable = Callable(),
        on_extra: Callable = Callable(),label_extra: String = "",park_options: Dictionary = {},
        lighting: Dictionary = {}) -> void:
    _lighting = lighting
    _on_extra = on_extra
    extra_label = label_extra
    _park_options = park_options
    _on_resume = on_resume
    _on_restart = on_restart
    _on_garage = on_garage
    _on_edit = on_edit
    STYLE.ensure_settings()
    _build()

func _ready() -> void:
    get_viewport().size_changed.connect(_queue_rebuild)

var _rebuild_queued: bool = false
func _queue_rebuild() -> void:
    if compact and not _rebuild_queued and _on_resume.is_valid():
        _rebuild_queued = true
        call_deferred("_rebuild_after_resize")

func _rebuild_after_resize() -> void:
    _rebuild_queued = false
    if is_inside_tree():
        _build()

func _build() -> void:
    for child in get_children():
        remove_child(child)
        child.queue_free()
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var s: Vector2 = get_viewport_rect().size
    # v0.1.65 UI/UX 2.0 (sprint-01 pause concept): shared tokens / theme; PC = actions left, lighting + sound right over
    # the dimmed race frame; phone (portrait) = one full-width column. Same callbacks, park options, single-press
    # actions (v0.1.64), lighting rows and SOUND & STYLE fold as before.
    var L: Dictionary = T.layout(get_viewport())
    compact = not bool(L.mobile)
    var u: float = float(L.u)
    _unit = u
    _cm = 1.0
    _z = float(L.z)
    var sc: float = u*(1.0 if compact else 1.45)
    theme = THEME_V2.build(u,not compact)
    var shade := ColorRect.new()
    shade.name = "Pause shade"
    shade.color = Color(0.03,0.035,0.06,0.72 if compact else 0.86)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_PASS
    margin.add_theme_constant_override("margin_left",roundi(float(L.margin_l)))
    margin.add_theme_constant_override("margin_right",roundi(float(L.margin_r)))
    margin.add_theme_constant_override("margin_top",roundi(float(L.margin_t)))
    margin.add_theme_constant_override("margin_bottom",roundi(float(L.margin_b)))
    add_child(margin)
    var scroll: ScrollContainer = load("res://scripts/ui/touch_scroll.gd").new()
    scroll.name = "Pause options"
    scroll.set("unit",u)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    margin.add_child(scroll)
    var row: BoxContainer = UI.hbox(36.0*u,"Pause layout") if compact else UI.vbox(18.0*u,"Pause layout")
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.add_child(row)
    # ---- actions
    var stack := UI.vbox(12.0*u,"Pause actions")
    stack.custom_minimum_size.x = 400.0*u if compact else 0.0
    stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_child(stack)
    if compact:
        stack.add_child(UI.spacer())
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation",roundi(12.0*u))
    var title := UI.label("PAUSED","NWTitle")
    title.name = "Pause title"
    title.add_theme_font_size_override("font_size",roundi((54.0 if compact else 60.0)*u))
    head.add_child(title)
    var bars := UI.label("//","NWTitle")
    bars.add_theme_color_override("font_color",T.ACTION)
    bars.add_theme_font_size_override("font_size",roundi((54.0 if compact else 60.0)*u))
    head.add_child(bars)
    stack.add_child(head)
    var resume: Button = _menu_button(stack,"RESUME",_on_resume,sc,0.0,0.0,true)
    resume.name = "RESUME"
    _icon(resume,"play")
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.active:
        var bug := _menu_button(stack,"REPORT BUG",recorder.report_bug,sc,0.0,0.0)
        bug.name = "REPORT BUG"
    var watch: Callable = _park_options.get("replay",Callable())
    if watch.is_valid():
        var replay: Button = _menu_button(stack,"REPLAY",watch,sc,0.0,0.0)
        replay.name = "REPLAY"
        replay.disabled = not _park_options.get("replay_available",false)
        if replay.disabled:
            replay.tooltip_text = "Drive first to record a replay."
        _icon(replay,"camera")
    var restart_label: String = _park_options.get("restart","RESTART")
    var rb: Button = _menu_button(stack,restart_label,Callable(),sc,0.0,0.0)
    rb.name = _park_options.get("restart","RESTART")
    _icon(rb,"restart")
    if _on_restart.is_valid():
        rb.pressed.connect(_on_restart)
    else:
        rb.text = "RESTART UNAVAILABLE"
        rb.disabled = true
        rb.tooltip_text = "No restart in this mode"
    if _on_edit.is_valid():
        var edit_b: Button = _menu_button(stack,"EDIT TRACK",_on_edit,sc,0.0,0.0)
        edit_b.name = "EDIT TRACK"
        _icon(edit_b,"edit")
    if _on_extra.is_valid() and extra_label != "":
        var ex: Button = _menu_button(stack,extra_label,_on_extra,sc,0.0,0.0)
        ex.name = "Park tutorial toggle"
        _icon(ex,"cone")
    var reset_action: Callable = _park_options.get("reset",Callable())
    if reset_action.is_valid():
        var reset: Button = _menu_button(stack,"RESET TRAINING OBJECTS",Callable(),sc,0.0,0.0)
        reset.name = "RESET TRAINING OBJECTS"
        reset.pressed.connect(reset_action)
        _icon(reset,"restart")
    var leave_label: String = _park_options.get("leave","GARAGE / MENU")
    var gb: Button = _menu_button(stack,leave_label,Callable(),sc,0.0,0.0)
    gb.name = leave_label
    _icon(gb,"exit")
    if _on_garage.is_valid():
        gb.pressed.connect(_on_garage)
    else:
        gb.disabled = true
    if compact:
        stack.add_child(UI.spacer())
        stack.add_child(UI.hints([["ESC","BACK TO RACE"],["ENTER","SELECT"],["ARROWS","NAVIGATE"]],L))
    # ---- lighting + sound & style
    var side := UI.vbox(14.0*u,"Pause side")
    side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if compact:
        side.custom_minimum_size.x = 380.0*u
        side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        row.add_child(UI.spacer(false))
    row.add_child(side)
    if _lighting.has("time"):
        var tp: PanelContainer = UI.card("TIME OF DAY",L,"sun","NWGlass","Time panel")
        side.add_child(tp)
        _time_picker = _lighting_row(UI.body(tp), "TIME OF DAY", TIME.LABELS, int(_lighting.time), _lighting.get("set_time",Callable()), sc, true)
    if _lighting.has("set_mode"):
        var lp: PanelContainer = UI.card("VEHICLE LIGHTS",L,"lights","NWGlass","Lights panel")
        side.add_child(lp)
        _lighting_row(UI.body(lp), "VEHICLE LIGHTS", LAMPS.MODE_LABELS, int(_lighting.get("mode",0)), _lighting.set_mode, sc)
    var sp: PanelContainer = UI.card("",L,"","NWGlass","Sound panel")
    side.add_child(sp)
    var fold: Button = _menu_button(UI.body(sp),"SOUND & STYLE",
        func() -> void:
            settings_open = not settings_open
            call_deferred("_build"),sc,0.0,0.0)
    fold.name = "Settings fold"
    fold.theme_type_variation = "NWGhost"
    fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
    _icon(fold,"chevron_down" if settings_open else "chevron_right")
    settings = SETTINGS.new()
    settings.name = "Settings panel"
    settings.v2 = true
    UI.body(sp).add_child(settings)
    settings.build(sc*0.9,false,1.0)
    settings.visible = settings_open
    # A new accent rebuilds this panel so its own buttons recolour too.
    settings.accent_changed.connect(func(_a: String) -> void: call_deferred("_build"))
    if not compact:
        side.add_child(UI.spacer())
    (func() -> void:
        if is_instance_valid(resume) and resume.is_inside_tree():
            resume.grab_focus(true)).call_deferred()

func _fit_pause_scroll(scroll_ref: WeakRef, panel_ref: WeakRef, viewport_height: float) -> void:
    var scroll: ScrollContainer = scroll_ref.get_ref()
    var panel: PanelContainer = panel_ref.get_ref()
    if scroll != null and panel != null:
        scroll.custom_minimum_size.y = minf(viewport_height * 0.92, panel.get_combined_minimum_size().y)

func _lighting_row(parent: Control, title: String, options: Array, value: int, on_chosen: Callable, sc: float, icons := false) -> HBoxContainer:
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 3)
    parent.add_child(column)
    var row := LIGHTING_SELECTOR.new()
    row.name = title
    column.add_child(row)
    var key := "time" if icons else "mode"
    var action := Callable()
    if on_chosen.is_valid():
        action = func(index: int):
            _lighting[key] = index
            on_chosen.call(index)
    row.configure(options, value, action, sc*(0.9 if compact else 1.0), icons)
    return row

func show_time_of_day(value: int) -> void:
    if _lighting.has("time"):
        _lighting.time = value
    if is_instance_valid(_time_picker):
        _time_picker.select(value)

func _menu_button(parent: Control, text: String, cb: Callable, sc: float, h: float, fs: float,
        primary: bool = false) -> Button:
    var btn := Button.new()
    btn.text = text
    btn.focus_mode = Control.FOCUS_ALL
    btn.theme_type_variation = "NWPrimary" if primary and THEME_V2.PRIMARY_LABELS.has(text) else ""
    btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
    btn.custom_minimum_size.y = ((64.0 if primary else 52.0) if compact else (112.0 if primary else 92.0))*_unit
    btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if cb.is_valid():
        btn.pressed.connect(cb)
    parent.add_child(btn)
    return btn

## Vector icon next to the (glyph-free) caption, every platform (v0.1.65).
func _icon(button: Button, icon: String) -> void:
    button.icon = ICONS.texture(icon,(24.0 if compact else 34.0)*_unit,_z)
    button.expand_icon = true

## Kept for callers/tests: same actions as the panel buttons.
func _toggle_sound() -> void:
    settings.toggle_sound()

func choose_accent(accent: String) -> void:
    STYLE.set_accent(accent)
    STYLE.save_settings()
    _build()
