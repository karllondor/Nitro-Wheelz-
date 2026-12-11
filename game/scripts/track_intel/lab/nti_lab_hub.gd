extends Node
## NITRO TRACK INTELLIGENCE LAB · phone start screen (standalone LAB app, not part of the game menus).
## Two read-only labs behind big touch buttons:
##   TRACK ZONES LAB          (Phase A, #158): lateral bands, edges, labels, reverse
##   EVENT INTELLIGENCE LAB   (Phase B, #159): Practice / Club / Pro scored zones, geometric candidates,
##                                              Event Validator, both directions, cars, profiles
## Nothing is written, no race, no physics, no saves, no records. Android BACK returns to this menu;
## BACK on the menu closes the app. Build info: res://nti_lab_build.json (written by tools/track_intel/build_lab_apk.sh).

const EVENT_SCENE := "res://scenes/labs/event_intel_lab.tscn"
const ZONES_MOBILE := "res://scripts/track_intel/lab/nti_zones_lab_mobile.gd"
const BUILD_FILE := "res://nti_lab_build.json"

var menu_layer: CanvasLayer
var menu_panel: PanelContainer
var lab: Node
var build := {}
## One system BACK can reach the app twice (key press + predictive-back callback, see android_back.gd).
const BACK_DEBOUNCE_MS := 700
var _last_back_ms := -100000

func _ready() -> void:
    name = "NitroLabHub"
    get_tree().set_auto_accept_quit(false)
    build = _read_build()
    _build_menu()
    get_viewport().size_changed.connect(_layout)
    var want := ""
    var a := OS.get_cmdline_user_args()
    var i := a.find("--lab")
    if i >= 0 and i + 1 < a.size():
        want = a[i + 1]
    if want == "zones":
        open_zones()
    elif want == "event":
        open_event()

func _read_build() -> Dictionary:
    if FileAccess.file_exists(BUILD_FILE):
        var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUILD_FILE))
        if d is Dictionary:
            return d
    return {"commit": "development tree", "version_name": "dev", "version_code": 0, "package": ""}

func _build_menu() -> void:
    menu_layer = CanvasLayer.new()
    menu_layer.layer = 60
    add_child(menu_layer)
    var bg := ColorRect.new()
    bg.color = Color(0.04, 0.05, 0.07)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    menu_layer.add_child(bg)
    menu_panel = PanelContainer.new()
    var sb := StyleBoxFlat.new()
    sb.bg_color = Color(0.07, 0.08, 0.10)
    sb.set_content_margin_all(16)
    menu_panel.add_theme_stylebox_override("panel", sb)
    menu_layer.add_child(menu_panel)
    var box := VBoxContainer.new()
    box.name = "Box"
    box.add_theme_constant_override("separation", 14)
    menu_panel.add_child(box)
    var t := Label.new()
    t.text = "NITRO TRACK INTELLIGENCE LAB"
    t.add_theme_color_override("font_color", Color("#ffe14d"))
    t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(t)
    var sub := Label.new()
    sub.text = "Owner QA diagnostic build. Read-only: no race, no saves, no records. Not a game release and not a production PASS."
    sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    sub.add_theme_color_override("font_color", Color("#c9ced8"))
    box.add_child(sub)
    box.add_child(_big("1  TRACK ZONES LAB", "Phase A · the road split into five lateral bands, edges, corners and distance labels. Geometry only.", open_zones, "ZonesButton"))
    box.add_child(_big("2  EVENT INTELLIGENCE LAB", "Phase B · Practice / Club / Pro: SCORED zones the game judges versus geometric CANDIDATES that are not scored, both driving directions, car and drift profile, Event Validator, legend.", open_event, "EventButton"))
    var how := Label.new()
    how.text = "Touch: one finger moves the map, two fingers zoom. Tabs LAYERS / LEGEND / CHECKS explain every layer. Android BACK or the MENU button returns here."
    how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    how.name = "How"
    box.add_child(how)
    var quit := Button.new()
    quit.text = "CLOSE APP"
    quit.pressed.connect(func(): get_tree().quit())
    quit.name = "QuitButton"
    box.add_child(quit)
    var ver := Label.new()
    ver.name = "Build"
    ver.text = "build %s · v%s (code %s)\n%s\nsource %s" % [str(build.get("label", "LAB")), str(build.get("version_name", "")), str(int(build.get("version_code", 0))),
        str(build.get("package", "")), str(build.get("commit", ""))]
    ver.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
    ver.add_theme_color_override("font_color", Color("#8d94a3"))
    box.add_child(ver)
    _layout()

func _big(title: String, text: String, cb: Callable, nm: String) -> Button:
    var b := Button.new()
    b.name = nm
    b.text = "%s\n%s" % [title, text]
    b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    b.pressed.connect(cb)
    return b

func _layout() -> void:
    if menu_panel == null:
        return
    var vp := get_viewport().get_visible_rect().size
    var portrait := vp.y > vp.x
    var fpx := clampi(int(vp.x / 28.0), 16, 44) if portrait else clampi(int(vp.y / 40.0), 16, 30)
    var th := Theme.new()
    th.default_font_size = fpx
    menu_panel.theme = th
    var w := vp.x if portrait else minf(vp.x, fpx * 40.0)
    menu_panel.position = Vector2((vp.x - w) * 0.5, 0)
    menu_panel.custom_minimum_size = Vector2(w, 0)
    menu_panel.size = Vector2(w, vp.y)
    for nm in ["ZonesButton", "EventButton"]:
        var b := menu_panel.get_node("Box/" + nm) as Button
        b.custom_minimum_size = Vector2(0, fpx * 5.5)
    (menu_panel.get_node("Box/QuitButton") as Button).custom_minimum_size = Vector2(0, fpx * 2.3)

func open_zones() -> void:
    _open(_zones_node())

func open_event() -> void:
    var n := (load(EVENT_SCENE) as PackedScene).instantiate()
    n.on_menu = Callable(self, "close_lab")
    _open(n)

func _zones_node() -> Node:
    var n := Node3D.new()
    n.set_script(load(ZONES_MOBILE))
    n.set("on_menu", Callable(self, "close_lab"))
    return n

func _open(n: Node) -> void:
    close_lab()
    lab = n
    add_child(lab)
    menu_layer.visible = false

func close_lab() -> void:
    if lab != null:
        remove_child(lab)
        lab.queue_free()
        lab = null
    if menu_layer != null:
        menu_layer.visible = true

## Android BACK (go-back request) and the window close request.
func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        back()
    elif what == NOTIFICATION_WM_CLOSE_REQUEST:
        get_tree().quit()

## BACK: a lab returns to the menu; the menu closes the app. Returns what was done (tests).
func back() -> String:
    var now := Time.get_ticks_msec()
    if now - _last_back_ms < BACK_DEBOUNCE_MS:
        return "ignored"
    _last_back_ms = now
    if lab != null:
        close_lab()
        return "menu"
    get_tree().quit()
    return "quit"

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        back()
