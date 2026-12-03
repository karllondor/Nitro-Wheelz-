extends ColorRect
## Live, session-only result board. Never opens the solo record store.
const STYLE = preload("res://scripts/ui/hud_style.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const RESULTS = preload("res://scripts/ui/race_results.gd")
## v0.1.65 UI/UX 2.0: shared tokens / theme. Session-only standings as before (never written to the solo records).
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")

var session: NitroNetSession
var table: GridContainer
var cells: Array[Label] = []
var restart: Button

func show_round(active: NitroNetSession, track_name: String, replay: Callable, leave: Callable) -> void:
    session = active
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    color = Color(T.CARBON, 0.97)
    var L: Dictionary = T.layout(get_viewport())
    var u: float = float(L.u)
    var mobile: bool = bool(L.mobile)
    var scale_ui: float = u*(1.0 if not mobile else 1.3)
    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var card: PanelContainer = UI.panel("NWModal","Session results")
    card.custom_minimum_size.x = (720.0 if not mobile else 640.0)*u
    center.add_child(card)
    var stack := VBoxContainer.new()
    card.add_child(stack)
    theme = THEME_V2.build(u,mobile)
    stack.add_theme_constant_override("separation",roundi(14*u))
    stack.add_child(UI.label("%s  •  ROUND %d" % [track_name,session.round_id],"NWCaps"))
    var head := UI.heading("TANDEM RESULTS","LOCAL MULTIPLAYER  •  THIS SESSION ONLY  •  NOT SAVED",L,true)
    stack.add_child(head)
    table = GridContainer.new()
    table.columns = 4
    table.add_theme_constant_override("h_separation",roundi(18*u))
    table.add_theme_constant_override("v_separation",roundi(10*u))
    stack.add_child(table)
    for title in ["DRIVER","CAR","POINTS","TIME"]:
        var h := _label(table,title,0.0)
        h.theme_type_variation = "NWCaps"
        h.add_theme_color_override("font_color",T.ACTION_HOT)
    for i in 8:
        var cell := _label(table,"",0.0)
        cell.theme_type_variation = "NWData" if i%4 == 2 else "NWBody"
        if i%4 == 0:
            cell.custom_minimum_size.x = 200*scale_ui
            cell.clip_text = true
            cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        cells.append(cell)
    restart = Button.new()
    restart.text = "RESTART RACE"
    restart.theme_type_variation = "NWPrimary"
    restart.custom_minimum_size.y = float(L.target)
    restart.pressed.connect(replay)
    stack.add_child(restart)
    var menu := Button.new()
    menu.text = "GARAGE / MENU"
    menu.custom_minimum_size.y = float(L.target)
    menu.pressed.connect(leave)
    stack.add_child(menu)
    session.standings_changed.connect(_refresh)
    session.state_changed.connect(func(_state: int): _refresh())
    _refresh()

func _label(parent: Node, value: String, px: float) -> Label:
    var label := Label.new()
    label.text = value
    if px > 0.0:
        label.add_theme_font_size_override("font_size",roundi(px))
    parent.add_child(label)
    return label

func _refresh() -> void:
    if is_queued_for_deletion() or session == null:
        return
    var rows := session.standings()
    for i in rows.size():
        var row := rows[i]
        var idx := i*4
        cells[idx].text = "%d. %s" % [i+1,row.name]
        cells[idx+1].text = CARS.info(row.car).short
        cells[idx+2].text = RESULTS.points(row.points)
        cells[idx+3].text = RESULTS.clock(row.time_ms/1000.0) if row.time_ms >= 0 else row.status
    restart.disabled = not session.is_host or session.state != session.State.RACING
    if restart.disabled:
        restart.text = "CONNECTION CLOSED" if session.state == session.State.LOST else "WAITING FOR HOST"
