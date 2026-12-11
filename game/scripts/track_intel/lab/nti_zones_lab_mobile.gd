extends "res://scripts/track_intel/lab/nti_zones_lab.gd"
## NITRO TRACK INTELLIGENCE LAB · phone build of the Phase A TRACK ZONES LAB. A subclass: the Phase A
## lab, contract and overlay are unchanged. It replaces only the panels (portrait layout, big touch
## targets, a note for every layer, no clipped text) and the input (finger pan / pinch; desktop mouse
## and keys still work). Read-only: nothing is written.

const TOUCH = preload("res://scripts/track_intel/lab/nti_touch_nav.gd")
const LAYER_NOTES := [
    ["ZONES", "Five lateral bands Z1 (left edge) to Z5 (right edge) across the road. Geometry only: a reference grid, not a rule, never scored."],
    ["EDGES", "Legal road edges (hard wall / soft grass / virtual), distance ticks and the strands where the road crosses itself."],
    ["LABELS", "Distances along the road and corner numbers."],
    ["REVERSE", "Shows the same road driven the other way (rebuilt, not mirrored)."],
]

var on_menu := Callable()
var touch := TOUCH.new()
var layer_on := {"bands": true, "edges": true, "ticks": true, "labels": true}
var panel_top: PanelContainer
var panel_bottom: PanelContainer
var btns := {}
var notes: Label
var portrait := true
var _framed := true

func _build_ui() -> void:
    ui_layer = CanvasLayer.new()
    ui_layer.layer = 40
    add_child(ui_layer)
    panel_top = PanelContainer.new()
    panel_top.add_theme_stylebox_override("panel", _style())
    ui_layer.add_child(panel_top)
    panel_bottom = PanelContainer.new()
    panel_bottom.add_theme_stylebox_override("panel", _style())
    ui_layer.add_child(panel_bottom)
    var box := VBoxContainer.new()
    panel_top.add_child(box)
    var title := Label.new()
    title.text = "TRACK ZONES LAB · read-only · NTI " + GEOM.VERSION
    title.add_theme_color_override("font_color", Color("#ffe14d"))
    box.add_child(title)
    picker = OptionButton.new()
    picker.clip_text = true
    picker.fit_to_longest_item = false
    for t in TRACKS:
        picker.add_item(t[1])
    picker.item_selected.connect(func(i): load_track(TRACKS[i][0]))
    box.add_child(picker)
    var grid := GridContainer.new()
    grid.columns = 3
    box.add_child(grid)
    for b in [["ZONES", func(): _toggle("bands"), true], ["EDGES", func(): _toggle("edges"); _toggle("ticks"), true],
            ["LABELS", func(): _toggle("labels"), true], ["REVERSE", func(): set_reversed(not reversed_view), true],
            ["FIT MAP", fit, false]]:
        var btn := Button.new()
        btn.text = b[0]
        btn.clip_text = true
        btn.toggle_mode = bool(b[2])
        btn.button_pressed = bool(b[2]) and b[0] != "REVERSE"
        btn.pressed.connect(b[1])
        btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(btn)
        btns[b[0]] = btn
    if on_menu.is_valid():
        var m := Button.new()
        m.text = "MENU"
        m.pressed.connect(on_menu)
        m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        grid.add_child(m)
        btns["MENU"] = m
    var sc := ScrollContainer.new()
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel_bottom.add_child(sc)
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(col)
    info = Label.new()
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(info)
    notes = Label.new()
    notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var txt := "LAYERS (all geometry only, nothing here is scored):"
    for n in LAYER_NOTES:
        txt += "\n%s: %s" % [n[0], n[1]]
    txt += "\nThe judged event zones, candidates and validator are in the EVENT INTELLIGENCE LAB (menu)."
    notes.text = txt
    notes.add_theme_color_override("font_color", Color("#c9ced8"))
    col.add_child(notes)
    get_viewport().size_changed.connect(_layout)
    _layout()
    if _arg("--hide-ui", "0") == "1":
        ui_layer.visible = false

func _style() -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.07, 0.08, 0.10, 0.94)
    sb.border_color = Color(0.25, 0.27, 0.32)
    sb.set_border_width_all(1)
    sb.set_content_margin_all(8)
    return sb

func _layout() -> void:
    if panel_top == null or not is_inside_tree():
        return
    var vp := get_viewport().get_visible_rect().size
    portrait = vp.y > vp.x
    var fpx := clampi(int(vp.x / 28.0), 16, 44) if portrait else clampi(int(vp.y / 62.0), 13, 22)
    var th := Theme.new()
    th.default_font_size = fpx
    var on := StyleBoxFlat.new()
    on.bg_color = Color(0.12, 0.42, 0.24)
    on.border_color = Color(0.5, 0.95, 0.65)
    on.set_border_width_all(2)
    on.set_corner_radius_all(3)
    on.set_content_margin_all(6)
    for st in ["pressed", "hover_pressed"]:
        th.set_stylebox(st, "Button", on)
    panel_top.theme = th
    panel_bottom.theme = th
    for b in btns.values():
        (b as Button).custom_minimum_size = Vector2(0, fpx * (2.3 if portrait else 1.8))
    if portrait:
        panel_top.position = Vector2.ZERO
        panel_top.custom_minimum_size = Vector2(vp.x, 0)
        panel_top.size = Vector2(vp.x, 0)
        var h := vp.y * 0.34
        panel_bottom.position = Vector2(0, vp.y - h)
        panel_bottom.custom_minimum_size = Vector2(vp.x, h)
        panel_bottom.size = Vector2(vp.x, h)
    else:
        var w := clampf(vp.x * 0.3, 320.0, 560.0)
        panel_top.position = Vector2(4, 4)
        panel_top.custom_minimum_size = Vector2(w, 0)
        panel_top.size = Vector2(w, 0)
        panel_bottom.position = Vector2(vp.x - w - 4, 4)
        panel_bottom.custom_minimum_size = Vector2(w, vp.y - 8)
        panel_bottom.size = Vector2(w, vp.y - 8)
    _sync_labels()
    _refit_soon.call_deferred()

## Screen rectangle not covered by the panels.
func map_rect() -> Rect2:
    var vp := get_viewport().get_visible_rect().size
    if ui_layer == null or not ui_layer.visible:
        return Rect2(Vector2.ZERO, vp)
    if portrait:
        var top := panel_top.position.y + panel_top.size.y
        var bottom := panel_bottom.position.y
        return Rect2(0, top, vp.x, maxf(bottom - top, 100.0))
    var left := panel_top.position.x + panel_top.size.x
    return Rect2(left, 0, maxf(panel_bottom.position.x - left, 100.0), vp.y)

func fit() -> void:
    super.fit()
    _framed = true

func _refit_soon() -> void:
    for i in 2:
        await get_tree().process_frame
        if not is_inside_tree():
            return
    if portrait:
        panel_top.reset_size()      # shrink back to the content (wrapped labels may have inflated it)
    if _framed and geometry != null:
        fit()

func focus(centre: Vector2, extent: Vector2) -> void:
    var vp := get_viewport().get_visible_rect().size
    var mr := map_rect()
    var mpp := maxf(extent.x / maxf(mr.size.x, 1.0), extent.y / maxf(mr.size.y, 1.0))
    camera.size = mpp * vp.y
    var off := (mr.get_center() - vp * 0.5) * mpp
    var top := 60.0
    if geometry != null:
        var ymax := -INF
        for k in geometry.n:
            ymax = maxf(ymax, geometry.y[k])
        top = ymax + 400.0
    camera.position = Vector3(centre.x - off.x, top, centre.y - off.y)
    _sync_labels()

func _sync_labels() -> void:
    if overlay != null and camera != null:
        var vp := get_viewport().get_visible_rect().size
        var px := clampf(vp.x / 36.0, 20.0, 40.0) if vp.y > vp.x else 19.0
        overlay.set_label_height(camera.size / maxf(vp.y, 1.0) * px)

## A rebuilt overlay starts with every layer visible: re-apply the buttons' state.
func _apply_view() -> void:
    super._apply_view()
    for p in layer_on:
        if overlay != null and overlay.parts.has(p):
            overlay.parts[p].visible = bool(layer_on[p])
    if btns.has("REVERSE"):
        (btns["REVERSE"] as Button).set_pressed_no_signal(reversed_view)

func _toggle(part: String) -> void:
    super._toggle(part)
    if overlay != null and overlay.parts.has(part):
        layer_on[part] = overlay.parts[part].visible
    for pair in [["ZONES", "bands"], ["EDGES", "edges"], ["LABELS", "labels"]]:
        if btns.has(pair[0]):
            (btns[pair[0]] as Button).set_pressed_no_signal(bool(layer_on[pair[1]]))

func nav_blocked(pos: Vector2) -> bool:
    if ui_layer == null or not ui_layer.visible:
        return false
    for p in [panel_top, panel_bottom]:
        if (p as Control).get_global_rect().has_point(pos):
            return true
    return false

func nav_changed() -> void:
    _framed = false
    _sync_labels()

func _unhandled_input(event: InputEvent) -> void:
    if touch.handle(event, self):
        return
    super._unhandled_input(event)
