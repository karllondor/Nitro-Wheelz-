extends Control
class_name NitroMultiplayerLobby
## LOCAL MULTIPLAYER (issue #31): the isolated UI entry. Two phones on the same Wi-Fi or on one phone's hotspot,
## no Internet: one phone HOSTS (and shows its local address), the other JOINS by typing that address.
##   menu  -> HOST GAME / JOIN GAME / BACK
##   host  -> own address + port, waiting, roster, track choice (host only), READY, START, LEAVE
##   join  -> address field, CONNECT (retry after an error), roster, READY, LEAVE
## The session node lives under the SceneTree root (not under this scene) so it survives the change to the race scene;
## NitroNetRace ends it when the race scene is left. The main menu has exactly one line that opens this scene.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const LIGHTING_SELECTOR = preload("res://scripts/ui/lighting_selector.gd")
const P = preload("res://scripts/net/net_protocol.gd")
const SESSION = preload("res://scripts/net/net_session.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DRIVER = preload("res://scripts/player/driver_profile.gd")
const CONFIG: String = "user://nitro_local_mp.cfg"
## v0.1.65 UI/UX 2.0 (sprint-02 lobby concept): shared tokens, theme and components. Visual layer only: the session,
## protocol, host authority, readiness / fingerprint gating, Park-only collisions and node names are unchanged.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const UI = preload("res://scripts/ui/v2/nw_ui.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")
const BACKDROP = preload("res://scripts/ui/v2/nw_backdrop.gd")
var L: Dictionary = {}
var compact: bool = false
var _column: VBoxContainer

var ui_unit: float = 1.0
var page: VBoxContainer
var status: Label
var ping_label: Label = null
var session: NitroNetSession = null
var mode: String = "menu"
var ip_input: LineEdit = null
var ip_text: String = ""
var starting: bool = false
const RACE_PATH = "res://scenes/race.tscn"
var _race_preload: bool = false
## Tests: do not really change scene; the request is recorded instead.
var navigate_enabled: bool = true
var last_scene: String = ""
var _ping_clock: float = 0.0

func _ready() -> void:
    add_to_group("own_go_back") # Android BACK is handled in _notification below (android_back.gd leaves it alone).
    STYLE.ensure_settings()
    L = T.layout(get_viewport())
    compact = not bool(L.mobile)
    ui_unit = float(L.u)
    theme = THEME_V2.build(ui_unit,not compact)
    add_child(BACKDROP.new("plain" if compact else "mobile"))
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left",roundi(float(L.margin_l)))
    margin.add_theme_constant_override("margin_right",roundi(float(L.margin_r)))
    margin.add_theme_constant_override("margin_top",roundi(float(L.margin_t) if compact else L.safe.y + 6.0 * ui_unit))
    margin.add_theme_constant_override("margin_bottom",roundi(float(L.margin_b)))
    add_child(margin)
    var frame := UI.vbox(14.0*ui_unit,"Lobby frame")
    margin.add_child(frame)
    # no profile chip here: leaving the lobby from the header would drop a live session

    var scroll: ScrollContainer = load("res://scripts/ui/touch_scroll.gd").new()
    scroll.name = "Lobby scroll"
    scroll.set("unit",ui_unit)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.follow_focus = true
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    frame.add_child(scroll)
    var center := HBoxContainer.new()
    center.alignment = BoxContainer.ALIGNMENT_CENTER
    center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(center)
    var column := VBoxContainer.new()
    _column = column
    column.custom_minimum_size = Vector2(760.0*ui_unit if compact else 0.0,0)
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not compact else Control.SIZE_SHRINK_CENTER
    column.add_theme_constant_override("separation",int(12*ui_unit))
    center.add_child(column)
    page = VBoxContainer.new()
    page.name = "Lobby page"
    page.add_theme_constant_override("separation",int((12 if compact else 8)*ui_unit))
    column.add_child(page)
    status = Label.new()
    status.name = "Status"
    status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.theme_type_variation = "NWError"
    column.add_child(status)
    var stamp := UI.label("NITRO WHEELZ v%s  •  PROTOCOL %d  •  NO INTERNET NEEDED" % [P.game_version(),P.PROTOCOL_VERSION],"NWSmall")
    stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    frame.add_child(stamp)
    var waiting := SESSION.current
    if waiting != null and waiting.returning_to_lobby:
        session = waiting
        session.returning_to_lobby = false
        mode = "host" if session.is_host else "join"
        _connect_signals()
    _refresh()

# ------------------------------------------------------------------------ helpers

func _label(txt: String, size: float, col: Color, bold: bool = false) -> Label:
    var l := Label.new()
    l.text = txt
    l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.add_theme_font_override("font",T.FONT_BOLD if bold else T.FONT_SEMI)
    l.add_theme_font_size_override("font_size",int(size*ui_unit*(1.0 if compact else 1.25)))
    # v0.1.65 palette: gold highlights use the reward token, dim text the muted token
    var c: Color = col
    if col == STYLE.GOLD_LIGHT or col == STYLE.GOLD:
        c = T.REWARD
    elif col == STYLE.DIM:
        c = T.DISABLED
    elif col == STYLE.MUTED:
        c = T.MUTED
    l.add_theme_color_override("font_color",c)
    page.add_child(l)
    return l

func _big(caption: String, action: Callable, primary: bool = false) -> Button:
    var b := Button.new()
    b.text = caption
    b.name = caption
    b.focus_mode = Control.FOCUS_ALL
    b.theme_type_variation = "NWPrimary" if primary else ""
    b.custom_minimum_size.y = (56.0 if compact else 100.0)*ui_unit
    b.pressed.connect(action)
    page.add_child(b)
    return b

func _small(caption: String, action: Callable, parent: Node = null) -> Button:
    var b := Button.new()
    b.text = caption
    b.name = caption
    b.focus_mode = Control.FOCUS_ALL
    b.custom_minimum_size = Vector2((64.0 if compact else 110.0)*ui_unit,(48.0 if compact else 96.0)*ui_unit)
    if caption == "<" or caption == ">":
        b.text = ""
        b.icon = UI.icon_tex("back" if caption == "<" else "forward",UI.icon_px(L),L)
        b.expand_icon = true
        b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
        b.tooltip_text = "Previous track" if caption == "<" else "Next track"
    b.pressed.connect(action)
    (parent if parent != null else page).add_child(b)
    return b

func _clear() -> void:
    ping_label = null
    ip_input = null
    for child in page.get_children():
        page.remove_child(child)
        child.queue_free()

static func car_text(id: String) -> String:
    return str(CARS.CARS.get(id,CARS.CARS["red"]).get("short",id)).to_upper()

func _my_name() -> String:
    if DRIVER.has_profile():
        return DRIVER.get_driver_name()
    return "PLAYER 2" if mode == "join" else "PLAYER 1"

## Screenshots / tests only: replaces the detected addresses (a container has no Wi-Fi interface). Empty = real ones.
static var address_override: Array[String] = []

## "WI-FI / HOTSPOT" for the interfaces a phone uses for both, the interface name for anything else.
static func address_lines() -> Array[String]:
    var out: Array[String] = []
    if not address_override.is_empty():
        return address_override.duplicate()
    for a in P.lan_addresses():
        var kind: String = "WI-FI / HOTSPOT" if int(a["rank"]) >= 3 else "NETWORK " + str(a["iface"]).to_upper()
        out.append("%s   (%s)" % [a["ip"],kind])
        if out.size() >= 3:
            break
    return out

func _own_prefix() -> String:
    var addrs: Array[Dictionary] = P.lan_addresses()
    if addrs.is_empty():
        return ""
    var parts: PackedStringArray = str(addrs[0]["ip"]).split(".")
    return "%s.%s.%s." % [parts[0],parts[1],parts[2]]

static func saved_ip() -> String:
    var cfg := ConfigFile.new()
    if cfg.load(CONFIG) == OK:
        return str(cfg.get_value("join","last_ip",""))
    return ""

static func remember_ip(ip: String) -> void:
    if not P.is_private_ipv4(ip):
        return
    var cfg := ConfigFile.new()
    cfg.load(CONFIG)
    cfg.set_value("join","last_ip",ip)
    cfg.save(CONFIG)

## Whatever the keyboard produced: "192,168,43,1 " -> "192.168.43.1".
static func clean_address(raw: String) -> String:
    return raw.strip_edges().replace(",",".").replace(" ","").replace("。",".")

# -------------------------------------------------------------------- session

func _new_session() -> NitroNetSession:
    _drop_session()
    if navigate_enabled and not _race_preload:
        _race_preload = ResourceLoader.load_threaded_request(RACE_PATH) == OK
    session = SESSION.new()
    session.name = "Local multiplayer session"
    get_tree().root.add_child(session)
    _connect_signals()
    return session

func _connect_signals() -> void:
    session.state_changed.connect(_on_state)
    session.roster_changed.connect(_refresh)
    session.error_raised.connect(_on_error)
    session.start_requested.connect(_on_start)

func _disconnect_signals() -> void:
    if session == null or not is_instance_valid(session):
        return
    for pair in [[session.state_changed,_on_state],[session.roster_changed,_refresh],[session.error_raised,_on_error],[session.start_requested,_on_start]]:
        if pair[0].is_connected(pair[1]):
            pair[0].disconnect(pair[1])

func _drop_session() -> void:
    if session != null and is_instance_valid(session):
        _disconnect_signals()
        if not starting:
            session.leave()
            session.queue_free()
    session = null

func _on_error(text: String) -> void:
    status.text = text

func _on_state(st: int) -> void:
    if st == NitroNetSession.State.FAILED or st == NitroNetSession.State.LOST or st == NitroNetSession.State.CLOSED:
        call_deferred("_after_end")
    else:
        _refresh()

## The session ended by itself (error, host left): show why, go back to a state the player can act from.
func _after_end() -> void:
    if session == null or not is_instance_valid(session):
        return
    if starting:
        return # The race owns an in-flight disconnect once START has been accepted.
    var st: int = session.state
    if st != NitroNetSession.State.FAILED and st != NitroNetSession.State.LOST and st != NitroNetSession.State.CLOSED:
        return
    var why: String = session.last_error
    var was_join: bool = not session.is_host
    _drop_session()
    mode = "join" if was_join else "menu"
    _refresh()
    status.text = why

func _on_start(track: String) -> void:
    starting = true
    ProjectSettings.set_setting("nitro/selected_track",track)
    status.text = "STARTING..."
    _go("res://scenes/race.tscn")

func _go(scene: String) -> void:
    last_scene = scene
    if not navigate_enabled:
        return
    if get_tree().get_script() == null and scene.ends_with("race.tscn"):
        load("res://scripts/ui/busy_overlay.gd").open(self,"LOADING",false,true)
        await get_tree().process_frame
        await get_tree().process_frame
    if scene == RACE_PATH and _race_preload:
        while ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            await get_tree().process_frame
        if ResourceLoader.load_threaded_get_status(scene) == ResourceLoader.THREAD_LOAD_LOADED:
            var packed: PackedScene = ResourceLoader.load_threaded_get(scene)
            _race_preload = false
            get_tree().change_scene_to_packed(packed)
            return
    get_tree().change_scene_to_file(scene)

# ------------------------------------------------------------------------ actions

func host_game(track: String = P.TRACKS[0], port: int = P.DEFAULT_PORT) -> void:
    mode = "host"
    var s: NitroNetSession = _new_session()
    var err: int = s.host(port,_my_name(),CARS.selected(),track)
    if err != OK:
        var why: String = s.last_error
        _drop_session()
        mode = "menu"
        _refresh()
        status.text = why
        return
    _refresh()

func join_game() -> void:
    mode = "join"
    if ip_text == "":
        ip_text = saved_ip()
        if ip_text == "":
            ip_text = _own_prefix()
    _refresh()

func connect_now() -> void:
    var raw: String = clean_address(ip_input.text if ip_input != null else ip_text)
    ip_text = raw
    var ep: Dictionary = P.parse_endpoint(raw if raw.contains(":") else "%s:%d" % [raw,P.DEFAULT_PORT])
    if ep.is_empty():
        status.text = "THAT IS NOT A LOCAL ADDRESS. TYPE THE ADDRESS SHOWN ON THE HOST'S SCREEN (EXAMPLE 192.168.43.1)"
        return
    var s: NitroNetSession = _new_session()
    var err: int = s.join(str(ep["ip"]),int(ep["port"]),_my_name(),CARS.selected())
    if err != OK:
        var why: String = s.last_error
        _drop_session()
        mode = "join"
        _refresh()
        status.text = why
        return
    remember_ip(str(ep["ip"]))
    _refresh()

func leave_session() -> void:
    _drop_session()
    mode = "menu"
    _refresh()

func ready_toggle() -> void:
    if session != null and is_instance_valid(session):
        session.set_ready(not bool(session.me["ready"]))

func start_game() -> void:
    if session != null and is_instance_valid(session):
        if not session.start_race():
            status.text = "BOTH PLAYERS MUST PRESS READY FIRST"

func cycle_track(step: int) -> void:
    if session == null or not is_instance_valid(session) or not session.is_host:
        return
    var choices: Array[String] = P.TRACKS.duplicate()
    choices.append(P.PARK_PATH)
    var i: int = choices.find(session.track_path)
    session.choose_track(choices[posmod(i+step,choices.size())])

func back_to_menu() -> void:
    _drop_session()
    _go("res://scenes/boot.tscn")

# ------------------------------------------------------------------------- pages

func _refresh() -> void:
    if page == null:
        return
    if ip_input != null:
        ip_text = ip_input.text
    _clear()
    status.text = ""
    var st: int = session.state if (session != null and is_instance_valid(session)) else NitroNetSession.State.IDLE
    if session != null and is_instance_valid(session) and (st == NitroNetSession.State.STARTING or st == NitroNetSession.State.COUNTDOWN or st == NitroNetSession.State.RACING):
        _label("LOCAL MULTIPLAYER",30,STYLE.WHITE,true)
        _label("STARTING THE RACE...\nLOADING THE TRACK",24,STYLE.GOLD_LIGHT,true)
        return
    if session == null or not is_instance_valid(session):
        if mode == "join":
            _join_page()
        elif mode == "howto":
            _howto_page()
        else:
            mode = "menu"
            _menu_page()
        return
    if st == NitroNetSession.State.HOSTING:
        _host_waiting_page()
    elif st == NitroNetSession.State.CONNECTING:
        _connecting_page()
    elif st == NitroNetSession.State.LOBBY:
        _lobby_page()
    else:
        _menu_page()

func _title(txt: String) -> void:
    var h: Control = UI.heading(txt,"",L,true)
    page.add_child(h)
    _column.custom_minimum_size.x = (1080.0 if txt in ["READY ROOM","PARK FREE ROAM"] else 760.0)*ui_unit if compact else 0.0

func _menu_page() -> void:
    _title("LOCAL MULTIPLAYER")
    _label("2 PLAYERS  •  NO INTERNET, NO ACCOUNT, NO MOBILE DATA",17,STYLE.MUTED)
    _label("NO WI-FI? NO PROBLEM.\nONE PHONE'S HOTSPOT IS ENOUGH.",22,STYLE.GOLD_LIGHT,true).name = "Hotspot hint"
    _label("YOU DRIVE:  %s\nPLAYER:  %s" % [car_text(CARS.selected()),_my_name()],18,STYLE.WHITE)
    for item in [["HOST GAME","people",host_game,true],["HOST PARK","cone",host_game.bind(P.PARK_PATH),false],
            ["JOIN GAME","lan",join_game,false],["NO WI-FI? HOTSPOT HOW-TO","info",show_howto,false]]:
        var t: Button = UI.nav(str(item[0]),str(item[1]),item[2],L,bool(item[3]),str(item[0]))
        page.add_child(t)
    var back: Button = _big("BACK",back_to_menu)
    back.icon = UI.icon_tex("back",UI.icon_px(L),L)
    back.expand_icon = true
    _label("CHANGE YOUR CAR IN THE GARAGE, YOUR NAME IN THE PLAYER CARD.\nSCORES OF A MULTIPLAYER DRIVE ARE NOT SAVED.",14,STYLE.DIM)

## Step by step for two phones without any router: one phone's hotspot is the network.
func _howto_page() -> void:
    _title("NO WI-FI? USE A HOTSPOT")
    _label("ONE PHONE MAKES THE NETWORK, THE OTHER JOINS IT.\nNO ROUTER, NO INTERNET. MOBILE DATA CAN BE OFF.",17,STYLE.MUTED)
    _label("PHONE A  =  HOST",22,STYLE.GOLD_LIGHT,true)
    _label("1  PHONE SETTINGS > HOTSPOT / TETHERING > TURN ON THE WI-FI HOTSPOT\n2  IN THE GAME: LOCAL MULTIPLAYER > HOST GAME\n3  IT SHOWS AN ADDRESS (OFTEN 192.168.43.1)",18,STYLE.WHITE).name = "Host steps"
    _label("PHONE B  =  GUEST",22,STYLE.GOLD_LIGHT,true)
    _label("4  WI-FI SETTINGS > JOIN PHONE A'S HOTSPOT (IF ANDROID SAYS \"NO INTERNET\": KEEP THE CONNECTION)\n5  IN THE GAME: LOCAL MULTIPLAYER > JOIN GAME > TYPE THE ADDRESS FROM PHONE A > CONNECT",18,STYLE.WHITE).name = "Guest steps"
    _label("AT HOME YOU CAN USE THE SAME ROUTER WI-FI INSTEAD: BOTH PHONES JOIN IT. INTERNET IS NOT NEEDED.",14,STYLE.DIM)
    _big("BACK",leave_session)

func show_howto() -> void:
    mode = "howto"
    _refresh()

func _host_waiting_page() -> void:
    _title("HOSTING")
    var lines: Array[String] = address_lines()
    if lines.is_empty():
        _label("THIS PHONE IS NOT ON ANY LOCAL NETWORK YET.\nNO WI-FI? TURN ON THIS PHONE'S HOTSPOT (SETTINGS > HOTSPOT / TETHERING), THEN PRESS LEAVE AND HOST AGAIN. WITH A ROUTER: JOIN ITS WI-FI FIRST.\nSTILL NOTHING? READ THIS PHONE'S ADDRESS IN THE HOTSPOT SETTINGS (OFTEN 192.168.43.1) AND TYPE IT ON THE OTHER PHONE.",18,Color(1.0,0.78,0.4)).name = "No address"
    else:
        _label("THE OTHER PHONE TYPES THIS ADDRESS:",17,STYLE.MUTED)
        for l in lines:
            _label(l,30 if l == lines[0] else 20,STYLE.GOLD_LIGHT,true).name = "Address"
        _label("PORT %d  •  JOIN GAME > ADDRESS > CONNECT" % P.DEFAULT_PORT,15,STYLE.DIM)
    _label("WAITING FOR THE OTHER PLAYER...",22,STYLE.WHITE,true)
    _track_row()
    _big("LEAVE",leave_session)
    if session.last_error != "":
        status.text = session.last_error

func _join_page() -> void:
    _title("JOIN GAME")
    var prefix: String = _own_prefix()
    _label(("THIS PHONE: %s*  •  THE HOST SHOWS ITS ADDRESS ON ITS SCREEN" % prefix) if prefix != "" else "THIS PHONE IS NOT ON A WI-FI YET.\nNO ROUTER? JOIN THE HOST PHONE'S HOTSPOT IN THE WI-FI SETTINGS FIRST (MOBILE DATA CAN BE OFF).",17,Color(1.0,0.78,0.4))
    ip_input = LineEdit.new()
    ip_input.name = "IP input"
    ip_input.text = ip_text
    ip_input.placeholder_text = "192.168.43.1"
    ip_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
    ip_input.custom_minimum_size.y = 72.0*ui_unit
    ip_input.add_theme_font_size_override("font_size",int(30.0*ui_unit))
    ip_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
    ip_input.max_length = 21
    _style_input(ip_input)
    ip_input.text_submitted.connect(func(_t: String): connect_now())
    page.add_child(ip_input)
    _big("CONNECT",connect_now,true)
    _big("BACK",leave_session)
    _label("NO INTERNET NEEDED. IF IT FAILS: SAME WI-FI OR THE HOST'S HOTSPOT? HOST ALREADY PRESSED HOST GAME?",14,STYLE.DIM)

func _style_input(le: LineEdit) -> void:
    # v0.1.65: the shared theme styles the field (dark well, white focus ring, orange caret)
    le.add_theme_font_override("font",T.FONT_BOLD)

func _connecting_page() -> void:
    _title("CONNECTING")
    _label("TO %s ..." % session.host_address,24,STYLE.GOLD_LIGHT,true)
    _label("IF THIS TAKES LONG: ON THE SAME WI-FI OR THE HOST'S HOTSPOT? HOST ALREADY WAITING?",16,STYLE.MUTED)
    _big("CANCEL",leave_session)

func _lobby_page() -> void:
    _title("PARK FREE ROAM" if session.is_park() else "READY ROOM")
    var u: float = ui_unit
    var other_name: String = str(session.other.get("name","PLAYER"))
    var roster := GridContainer.new()
    roster.name = "Roster"
    roster.add_theme_constant_override("h_separation", roundi(12 * u))
    roster.add_theme_constant_override("v_separation", roundi(8 * u))
    page.add_child(roster)
    _player_card("YOU  •  %s" % ("HOST" if session.is_host else "GUEST"),str(session.me["name"]),str(session.me["car"]),bool(session.me["ready"]),roster)
    _player_card("OTHER PLAYER  •  %s" % ("GUEST" if session.is_host else "HOST"),other_name,str(session.other.get("car","red")),bool(session.other.get("ready",false)),roster)
    var sess: PanelContainer = UI.card("SESSION  •  "+("HOST DECIDES" if session.is_host else "SET BY THE HOST"),L,"flag","NWGlass","Session panel")
    page.add_child(sess)
    var sb: VBoxContainer = UI.body(sess)
    var saved_page: VBoxContainer = page
    page = sb
    _track_row()
    page = saved_page
    var selector := LIGHTING_SELECTOR.new()
    selector.name = "Time of day"
    selector.v2 = true
    sb.add_child(UI.label("TIME OF DAY","NWCaps"))
    sb.add_child(selector)
    selector.configure(TIME.LABELS, session.time_of_day, session.set_time_of_day if session.is_host else Callable(), u*(1.0 if compact else 1.15), true)
    var fp_ok: bool = bool(session.other.get("fp_ok",false)) if session.is_host else true
    if session.is_host and not fp_ok:
        _label("THE OTHER PHONE HAS NOT CONFIRMED THIS TRACK YET",15,Color(1.0,0.78,0.4))
    var actions: BoxContainer = UI.hbox(8.0*u,"Lobby actions")
    page.add_child(actions)
    var ready_caption: String = "NOT READY" if bool(session.me["ready"]) else "READY"
    var rb: Button = _big(ready_caption,ready_toggle,not bool(session.me["ready"]))
    rb.name = "READY"
    rb.icon = UI.icon_tex("check",UI.icon_px(L),L)
    rb.expand_icon = true
    _move(rb,actions)
    if session.is_host:
        var start: Button = _big("OPEN PARK" if session.is_park() else "START",start_game,true)
        start.icon = UI.icon_tex("flag",UI.icon_px(L),L)
        start.expand_icon = true
        start.disabled = not session.can_start()
        _move(start,actions)
        if start.disabled:
            start.tooltip_text = "Both players ready and the track confirmed"
            _label("START IS ENABLED WHEN BOTH PLAYERS ARE READY",14,STYLE.DIM)
    else:
        _label("WAITING FOR THE HOST TO START...",18,STYLE.MUTED)
    var leave: Button = _big("LEAVE",leave_session)
    leave.theme_type_variation = "NWDanger"
    _move(leave,actions)
    for c in actions.get_children():
        (c as Control).custom_minimum_size = Vector2(0, 60 * u)
        (c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ping_label = _label("",14,STYLE.DIM)
    ping_label.name = "Connection"

func _fit_roster(roster: GridContainer) -> void:
    if not is_instance_valid(roster) or not roster.is_inside_tree():
        return
    var count := roster.get_child_count()
    if compact:
        roster.columns = clampi(count, 1, 4)
    else:
        roster.columns = 1 if count <= 2 and L.size.y / ui_unit >= 1160 else 2
    var normal_height := 100.0 if compact else clampf(L.size.y / ui_unit * 0.115, 88.0, 180.0)
    for art: TextureRect in roster.find_children("Player car", "TextureRect", true, false):
        art.custom_minimum_size.y = (normal_height if count <= 2 else normal_height * 0.55) * ui_unit

func _move(c: Control, parent: Node) -> void:
    c.get_parent().remove_child(c)
    parent.add_child(c)

func _player_card(role: String, who: String, car: String, ready: bool, parent: Node = null) -> void:
    var u: float = ui_unit
    var panel: PanelContainer = UI.card("",L,"","NWCard","Player "+who)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    (parent if parent != null else page).add_child(panel)
    var box: VBoxContainer = UI.body(panel)
    var a := UI.label(role,"NWCaps",true)
    box.add_child(a)
    var art := TextureRect.new()
    art.texture = DATA.car_thumb(CARS.valid(car))
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    art.name = "Player car"
    art.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_child(art)
    var b := UI.label("%s  •  %s" % [who,car_text(car)],"NWData",true)
    box.add_child(b)
    var c := UI.label("READY" if ready else "NOT READY","NWCaps")
    c.add_theme_color_override("font_color",T.SUCCESS if ready else T.DISABLED)
    box.add_child(c)
    if parent is GridContainer:
        _fit_roster(parent)

## Host: TRACK < name >; the joiner only reads it (the host decides, both must press READY again after a change).
func _track_row() -> void:
    if session.is_park():
        var caption := "VEHICLE COLLISIONS: "+("ON" if session.vehicle_collisions else "OFF")
        if session.is_host:
            _big(caption,func(): session.set_park_collisions(not session.vehicle_collisions)).name = "Vehicle collisions"
        else:
            _label(caption,18,STYLE.WHITE)
    var name_text: String = "PARK FREE ROAM" if session.is_park() else str(P.TRACK_NAMES.get(session.track_path,"TRACK"))
    if session.is_host:
        var row := HBoxContainer.new()
        row.alignment = BoxContainer.ALIGNMENT_CENTER
        row.add_theme_constant_override("separation",int(10*ui_unit))
        page.add_child(row)
        var prev: Button = _small("<",func(): cycle_track(-1),row)
        prev.custom_minimum_size = Vector2(66, 54) * ui_unit
        prev.name = "TRACK PREVIOUS"
        var l := Label.new()
        l.text = "TRACK: "+name_text
        l.name = "Track name"
        l.theme_type_variation = "NWBody"
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        row.add_child(l)
        var nxt: Button = _small(">",func(): cycle_track(1),row)
        nxt.custom_minimum_size = prev.custom_minimum_size
        nxt.name = "TRACK NEXT"
    else:
        var l2 := _label("TRACK: "+name_text,22,STYLE.WHITE,true)
        l2.name = "Track name"

func _process(delta: float) -> void:
    _ping_clock += delta
    if _ping_clock >= 0.5:
        _ping_clock = 0.0
        if ping_label != null and session != null and is_instance_valid(session) and session.state == NitroNetSession.State.LOBBY:
            ping_label.text = "CONNECTION: %d ms" % int(round(session.rtt_ms)) if session.rtt_ms > 0.0 else "CONNECTION OK"

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        if mode == "menu" and (session == null or not is_instance_valid(session)):
            back_to_menu()
        else:
            leave_session()

func _exit_tree() -> void:
    if _race_preload:
        ResourceLoader.load_threaded_get(RACE_PATH) # Release the unused request on lobby cancellation.
    # leaving this screen by any other way than START ends the session (nothing keeps listening on the port)
    if not starting and session != null and is_instance_valid(session):
        _disconnect_signals()
        session.leave()
        session.queue_free()
    session = null
