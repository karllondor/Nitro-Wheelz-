extends Control
class_name NitroRaceResults
## Full-screen finish screen + local-only history (no network leaderboard,
## no fabricated ranks). Redesigned v0.1.16 for owner feedback ("hard to
## read, you don't know where to look"): one clear hierarchy, top to bottom
##   1. RUN END / YOUR BEST SCORE above the track, car and stars
##   2. hero card: DRIFT POINTS (biggest number) and the change vs your best,
##      then TIME / RANK / BEST CHAIN
##   3. LAPS: time + points per lap with bars, best lap marked
##   4. drift stat chips
##   5. YOUR TOP RUNS on this track (by points), this run highlighted
##   6. RESTART / GARAGE and WATCH REPLAY when the current run can be played back
## Everything is drawn with the HUD style (glass panels, accent neon).
const STORAGE: String = "user://nitro_local_runs.json"
const STYLE = preload("res://scripts/ui/hud_style.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const NET_SESSION = preload("res://scripts/net/net_session.gd")
const DRIVER = preload("res://scripts/player/driver_profile.gd")
## v0.1.65 UI/UX 2.0: shared tokens / theme (carbon panels, orange action, gold reward, brand violet glow). The board
## layout and local record rules are shared by standard and event runs; multiplayer / diagnostic runs are not saved.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const THEME_V2 = preload("res://scripts/ui/v2/nw_theme.gd")
const BACKDROP = preload("res://scripts/ui/v2/nw_backdrop.gd")
## Column order of the TOP RUNS table (owner decision 2026-11-22, issue #23).
const TOP_RUN_COLUMNS: Array[String] = ["#","DRIVER","CAR","STARS","TIME","POINTS"]
const GOOD := Color(0.36,0.95,0.58)
const BAD := Color(1.0,0.45,0.45)
const SILVER := Color(0.80,0.83,0.90)
const BRONZE := Color(0.86,0.55,0.30)
const ANNOUNCEMENT_HEIGHT := 86.0
const ANNOUNCEMENT_GAP := 12.0
const REPLAY_ROW_HEIGHT := 162.0

var retry: Callable
var watch_replay: Callable
var garage: Callable
var data: Dictionary = {}
var canvas: Control
var buttons: Array[Button] = []

## Stars reward DRIFT QUALITY, not lap time (v0.1.17, owner audit): the
## thresholds scale with the distance driven (3 laps x track length), so a
## longer circuit needs proportionally more points. Provisional rates in
## points per metre, calibrated on the owner's first local runs
## (Sweepers best 7,259 pts -> 3 stars; 1,407 pts -> no star).
const STAR_RATES: Array[float] = [2.0,4.5,7.5]
const LAPS: int = 3

static func star_tiers(length_m: float) -> Array[int]:
    var tiers: Array[int] = []
    for rate in STAR_RATES:
        tiers.append(int(round(maxf(length_m,50.0)*float(LAPS)*rate/50.0))*50)
    return tiers

## v0.1.32 (owner phone test: "CHASING 27,226" on every track): records
## belong to a track LAYOUT. The editors' scratch slots (Terrain Builder
## DRIVE = "player_terrain_track", 3D builder "player_built_track", default
## names) used one id for every layout, so all their runs shared one best.
## The id now ends with a fingerprint of the geometry + world (not the name).
static func layout_id(base: String, data: Dictionary) -> String:
    var d: Dictionary = data.duplicate(true)
    for k in ["id","name","saved_at","created","modified","stage","schema_version"]:
        d.erase(k)
    var h: int = hash(JSON.stringify(d,"",true,false)) & 0xffffffff
    var root: String = base
    var cut: int = base.rfind("_")
    if cut > 0 and base.length()-cut == 9 and base.substr(cut+1).is_valid_hex_number():
        root = base.substr(0,cut)    # re-saving: replace the old fingerprint
    return "%s_%08x" % [root,h]

static func star_count(score: int, length_m: float) -> int:
    var count: int = 0
    for tier in star_tiers(length_m):
        if score >= tier:
            count += 1
    return count

## False while the diagnostic physics mode is active (such runs are not comparable with the records) and
## during LOCAL MULTIPLAYER (#31: no stars, no records, no leaderboard entry; remote data is untrusted).
static func record_allowed() -> bool:
    return not CARS.real_power_active() and not NET_SESSION.race_active()

static func read_runs() -> Array:
    if not FileAccess.file_exists(STORAGE):
        return []
    var json := JSON.new()
    if json.parse(FileAccess.get_file_as_string(STORAGE)) == OK and json.data is Array:
        return json.data
    return []

## Older records have no mode: events were not persisted before this change.
static func normalize_mode(mode: String) -> String:
    return mode if mode in ["practice", "club", "pro"] else "standard"

static func mode_label(mode: String) -> String:
    return {"standard":"STANDARD", "practice":"PRACTICE", "club":"CLUB EVENT", "pro":"PRO EVENT"}[normalize_mode(mode)]

## Persist only serializable result facts, never the navigation callbacks in stats.
static func record_context(track_name: String, stats: Dictionary, mode: String = "standard",
        event: Dictionary = {}) -> Dictionary:
    var context := {
        "track_name":track_name, "mode":normalize_mode(mode),
        "lap_limit":int(stats.get("lap_limit", LAPS)), "route":bool(stats.get("route", false)),
        "length_m":float(stats.get("track_length_m", stats.get("length_m", 0.0))), "stats":{}
    }
    for key in ["best_chain", "transitions", "kerb_clips", "chains_lost"]:
        context.stats[key] = int(stats.get(key, 0))
    if not event.is_empty():
        context["event"] = {"mode":normalize_mode(mode), "label":mode_label(mode)}
        for key in ["filled", "missed", "technical", "planned"]:
            context.event[key] = int(event.get(key, 0))
    return context

static func save_run(track_id: String,seconds: float,score: int,stars: int,
        laps: Array = [],date: String = "",driver_name: String = "",car_variant: String = "",
        context: Dictionary = {}) -> bool:
    if track_id.is_empty() or not is_finite(seconds) or seconds <= 0.0:
        return false
    # A damaged/unreadable history must not be silently replaced with a fresh one.
    var runs: Array = []
    if FileAccess.file_exists(STORAGE):
        var old := JSON.new()
        if old.parse(FileAccess.get_file_as_string(STORAGE)) != OK or not old.data is Array:
            return false
        runs = old.data
    var record: Dictionary = {
        "track_id":track_id,
        "seconds":snappedf(seconds,0.01),
        "score":score,
        "stars":stars,
        "date":date if not date.is_empty() else Time.get_datetime_string_from_system(),
        "driver":DRIVER.clean(driver_name) if not driver_name.is_empty() else DRIVER.get_driver_name(),
        "car":CARS.valid(car_variant) if not car_variant.is_empty() else CARS.selected(),
        "mode":normalize_mode(str(context.get("mode", "standard")))
    }
    for key in ["track_name", "lap_limit", "route", "length_m", "stats", "event"]:
        if context.has(key):
            record[key] = context[key]
    if not laps.is_empty():
        record["laps"] = laps
    runs.append(record)
    if runs.size() > 250:
        runs.pop_front()
    # Same-directory staging leaves the previous history intact until the complete
    # replacement has been flushed and read back. Rename is the commit point.
    var text := JSON.stringify(runs,"  ")
    var temporary := "user://.nitro_runs_" + Crypto.new().generate_random_bytes(16).hex_encode() + ".tmp"
    var f: FileAccess = FileAccess.open(temporary,FileAccess.WRITE)
    if f == null:
        return false
    var written := f.store_string(text)
    f.flush()
    var write_error := f.get_error()
    f.close()
    if not written or write_error != OK or FileAccess.get_file_as_string(temporary) != text \
            or DirAccess.rename_absolute(temporary,STORAGE) != OK:
        DirAccess.remove_absolute(temporary)
        return false
    return true

static func track_runs(track_id: String, mode: String = "standard") -> Array:
    var matches: Array = []
    for item in read_runs():
        if item is Dictionary and str(item.get("track_id","")) == track_id and float(item.get("seconds",-1.0)) > 0.0 \
                and normalize_mode(str(item.get("mode", "standard"))) == normalize_mode(mode):
            matches.append(item)
    return matches

## Fastest first (kept for the time-based stars and older tests).
static func sorted_local(track_id: String, mode: String = "standard") -> Array:
    var entries: Array = track_runs(track_id, mode)
    entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        return float(a["seconds"]) < float(b["seconds"]))
    return entries

## Drift ranking: most points first, faster time breaks ties.
static func sorted_by_score(track_id: String, mode: String = "standard") -> Array:
    var entries: Array = track_runs(track_id, mode)
    entries.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        if int(a["score"]) != int(b["score"]):
            return int(a["score"]) > int(b["score"])
        return float(a["seconds"]) < float(b["seconds"]))
    return entries

static func short_date(timestamp: String) -> String:
    # Stored ISO timestamp is preserved for history; display only day + time.
    if timestamp.length() < 16:
        return timestamp
    var month_names: Array[String] = ["Jan","Feb","Mar","Apr","May","Jun",
        "Jul","Aug","Sep","Oct","Nov","Dec"]
    var month_index: int = int(timestamp.substr(5,2))-1
    if month_index < 0 or month_index >= 12:
        return timestamp.substr(0,16)
    return "%d %s  %s" % [int(timestamp.substr(8,2)),month_names[month_index],
        timestamp.substr(11,5)]

static func clock(seconds: float) -> String:
    var mins: int = int(seconds/60.0)
    return "%d:%05.2f" % [mins,fmod(seconds,60.0)]

## Compact star threshold label: 6,650 -> "6.6K".
static func _short_points(value: int) -> String:
    if value >= 1000:
        return "%.1fK" % (float(value)/1000.0)
    return str(value)

static func points(value: int) -> String:
    var digits: String = str(absi(value))
    var out: String = ""
    while digits.length() > 3:
        out = ","+digits.substr(digits.length()-3,3)+out
        digits = digits.substr(0,digits.length()-3)
    return ("-" if value < 0 else "")+digits+out

## Everything the screen shows, computed once (also used by tests).
static func summarize(track_id: String,track_name: String,seconds: float,score: int,
        stars: int,previous: Array,current: Array,stamp: String,stats: Dictionary) -> Dictionary:
    var prior_best_score: int = -1
    var prior_best_time: float = INF
    for run in previous:
        prior_best_score = maxi(prior_best_score,int(run["score"]))
        prior_best_time = minf(prior_best_time,float(run["seconds"]))
    var ranked: Array = current.duplicate()
    ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
        if int(a["score"]) != int(b["score"]):
            return int(a["score"]) > int(b["score"])
        return float(a["seconds"]) < float(b["seconds"]))
    var rank: int = -1
    var current_record: Dictionary = {}
    for i in range(ranked.size()):
        var r: Dictionary = ranked[i]
        if str(r.get("date","")) == stamp and int(r["score"]) == score \
                and absf(float(r["seconds"])-snappedf(seconds,0.01)) < 0.005:
            rank = i+1
            current_record = r
            break
    var laps: Array = stats.get("laps",[])
    var best_lap: int = -1
    for i in range(laps.size()):
        if best_lap < 0 or float(laps[i]["time"]) < float(laps[best_lap]["time"]):
            best_lap = i
    return {
        "track_id":track_id,"track_name":track_name,"seconds":seconds,"score":score,
        "stars":stars,"first_run":previous.is_empty(),
        "prior_best_score":prior_best_score,"prior_best_time":prior_best_time,
        "new_best":previous.is_empty() or score > prior_best_score,
        "faster":seconds < prior_best_time,
        "rank":rank,"runs":ranked.size(),"top":ranked.slice(0,5),
        "this_run":{"seconds":snappedf(seconds,0.01),"score":score,"stars":stars,"date":stamp,
            "driver":str(current_record.get("driver",DRIVER.get_driver_name())),
            "car":str(current_record.get("car",CARS.selected()))},
        "laps":laps,"best_lap":best_lap,"stats":stats
    }

## Supply a replay callback only when the just-finished run is available for playback.
func show_race(track_id: String,track_name: String,seconds: float,score: int,
        target: float, on_retry: Callable, on_garage: Callable, stats: Dictionary = {},
        on_watch_replay: Callable = Callable()) -> void:
    var length_m: float = float(stats.get("length_m",0.0))
    if length_m <= 0.0:
        length_m = maxf(target*14.0/3.0,100.0)  # legacy callers: time target
    var stars: int = star_count(score,length_m)
    var winter := bool(stats.get("winter_lab",false))
    var previous: Array = [] if winter else track_runs(track_id)
    var stamp: String = Time.get_datetime_string_from_system()
    # REAL_POWER_TEST (DEVELOPER physics diagnostic) never writes a record or a star: the run is
    # shown, nothing is saved (owner decision 2026-11-22, #25 c7080962400).
    var stored: bool = false
    if not winter and record_allowed():
        stored = save_run(track_id,seconds,score,stars,stats.get("laps",[]),stamp,
            DRIVER.get_driver_name(),CARS.selected(),record_context(track_name,stats))
    data = summarize(track_id,track_name,seconds,score,stars,previous,[] if winter else track_runs(track_id),stamp,stats)
    data["tiers"] = star_tiers(length_m)
    # Older stored runs were starred by time: re-star every row by points.
    for run in data["top"]:
        run["stars"] = star_count(int(run["score"]),length_m)
    data["winter_lab"] = winter
    data["stored"] = stored
    data["diagnostic"] = not record_allowed()
    data["multiplayer"] = NET_SESSION.race_active()
    _show_board(on_retry, on_garage, on_watch_replay)

## Events keep their judging/sector presentation and persist in the same local history.
## Their scores are compared only within the same event mode; standard star tiers do not apply.
func show_event(track_id: String, track_name: String, seconds: float, score: int, on_retry: Callable,
        on_menu: Callable, stats: Dictionary, event: Dictionary, on_watch_replay: Callable = Callable()) -> void:
    var mode := normalize_mode(str(event.get("mode", "practice")))
    var winter := bool(stats.get("winter_lab",false))
    var previous: Array = [] if winter else track_runs(track_id,mode)
    var stamp := Time.get_datetime_string_from_system()
    var stored := false
    if not winter and record_allowed():
        stored = save_run(track_id,seconds,score,0,stats.get("laps",[]),stamp,
            DRIVER.get_driver_name(),CARS.selected(),record_context(track_name,stats,mode,event))
    data = summarize(track_id,track_name,seconds,score,0,previous,[] if winter else track_runs(track_id,mode),stamp,stats)
    data["event"] = event
    data["winter_lab"] = winter
    data["stored"] = stored
    data["diagnostic"] = CARS.real_power_active()
    data["multiplayer"] = NET_SESSION.race_active()
    _show_board(on_retry, on_menu, on_watch_replay)

## The finish footer reports the actual write outcome, including event failures.
static func save_status_text(result: Dictionary) -> String:
    if bool(result.get("multiplayer",false)):
        return "LOCAL MULTIPLAYER  •  THIS RUN IS NOT SAVED  •  NO STARS, NO RECORDS"
    if bool(result.get("winter_lab",false)):
        return "WINTER LAB  •  UNRANKED SESSION"
    if bool(result.get("diagnostic",false)):
        return "DIAGNOSTIC PHYSICS (REAL_POWER_TEST)  •  THIS RUN IS NOT SAVED"
    if not bool(result.get("stored",false)):
        return "WARNING: THIS RUN COULD NOT BE SAVED ON THIS DEVICE"
    if result.has("event"):
        return "EVENT RESULTS  •  SAVED ON THIS DEVICE ONLY"
    return "SAVED ON THIS DEVICE ONLY  •  STARS = DRIFT POINTS  •  v" + str(
        ProjectSettings.get_setting("application/config/version","?"))

func _show_board(on_retry: Callable, on_menu: Callable, on_watch_replay: Callable) -> void:
    retry = on_retry
    watch_replay = on_watch_replay
    garage = on_menu
    STYLE.ensure_settings()
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var s: Vector2 = get_viewport_rect().size
    var lay0: Dictionary = layout(s)
    theme = THEME_V2.build(float(lay0["u"])*0.72,s.y > s.x)
    if not data.has("event"):
        add_child(BACKDROP.new("plain" if s.x >= s.y else "mobile"))
    var shade := ColorRect.new()
    shade.color = Color(T.CARBON.r,T.CARBON.g,T.CARBON.b,0.84 if data.has("event") else 0.35)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)
    canvas = Control.new()
    canvas.name = "Results board"
    canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
    canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    canvas.draw.connect(_draw_board)
    add_child(canvas)
    _place_actions()
    resized.connect(_place_actions)

func _place_actions() -> void:
    for button in buttons:
        remove_child(button)
        button.queue_free()
    buttons.clear()
    var lay: Dictionary = layout(get_viewport_rect().size)
    var stats: Dictionary = data["stats"]
    var on_edit: Callable = stats.get("on_edit",Callable())
    var event_run := data.has("event")
    var retry_label := "DRIVE AGAIN" if event_run else "RESTART"
    var scale: float = float(lay["u"])
    var rr: Rect2 = lay["restart"]
    if on_edit.is_valid():
        var gap: float = rr.size.x*0.035
        var w1: float = rr.size.x*0.56
        _action(retry_label,Rect2(rr.position,Vector2(w1,rr.size.y)),retry,scale,true)
        _action("EDIT ROAD" if event_run else "EDIT TRACK",
            Rect2(rr.position+Vector2(w1+gap,0.0),Vector2(rr.size.x-w1-gap,rr.size.y)),
            on_edit,scale,false,0.85 if event_run else 0.68)
    else:
        _action(retry_label,rr,retry,scale,true)
    _action("MENU" if event_run else "GARAGE / MENU",Rect2(lay["menu"]),garage,scale,false)
    if lay.has("watch_replay"):
        _action("WATCH REPLAY", lay["watch_replay"], watch_replay, scale, false)
    if BACKDROP.plate() != null:
        _place_banner_art(lay["title"])
    canvas.queue_redraw()

func _action(label: String,rect: Rect2,callback: Callable,u: float,primary: bool,font_scale: float = 1.0) -> void:
    var button := Button.new()
    button.text = label
    button.name = label
    button.position = rect.position
    button.size = rect.size
    button.add_theme_font_size_override("font_size",int(26.0*u*font_scale))
    button.focus_mode = Control.FOCUS_ALL
    var icon_name: String = "restart" if primary else ("edit" if label.begins_with("EDIT") else "garage")
    if label == "WATCH REPLAY":
        icon_name = "play"
    button.icon = NitroUiIcons.texture(icon_name, 30.0 * u)
    button.expand_icon = true
    button.add_theme_constant_override("icon_max_width",roundi(34.0*u))
    button.add_theme_constant_override("h_separation",roundi(14.0*u))
    button.pressed.connect(callback)
    add_child(button)
    button.size = rect.size
    buttons.append(button)

# --------------------------------------------------------------- layout

## Fit the original board beneath a single heading spanning the whole composition.
func layout(s: Vector2) -> Dictionary:
    var portrait := s.y >= s.x
    var safe: Vector4 = T.layout(get_viewport()).safe if is_inside_tree() else Vector4.ZERO
    var usable := Rect2(Vector2(safe.x, safe.y), s - Vector2(safe.x + safe.z, safe.y + safe.w))
    var has_replay := watch_replay.is_valid()
    var header := ANNOUNCEMENT_HEIGHT + ANNOUNCEMENT_GAP
    var height := header + (2182.0 if portrait else 1122.0)
    if has_replay:
        height += REPLAY_ROW_HEIGHT
    var max_col := minf(s.x * 0.94, usable.size.x) if portrait else usable.size.x * 0.46
    var k := minf(max_col / 1000.0, usable.size.y * 0.98 / height)
    var col := 1000.0 * k
    var gap := 0.0 if portrait else usable.size.x * 0.03
    var width := col if portrait else 2.0 * col + gap
    var top := usable.get_center().y - height * k * 0.5
    var origin := Vector2(usable.get_center().x - width * 0.5, top + header * k)
    var L := func(x: float, y: float, w: float, h: float) -> Rect2:
        return Rect2(origin + Vector2(x, y) * k, Vector2(w, h) * k)
    var lay: Dictionary
    if portrait:
        lay = {"title":L.call(0,0,1000,420),"hero":L.call(0,445,1000,470),
            "chips":L.call(0,940,1000,130),"laps":L.call(0,1095,1000,340),
            "top":L.call(0,1460,1000,470),"restart":L.call(0,1990,580,150),"menu":L.call(610,1990,390,150)}
    else:
        var right := origin + Vector2(col + gap, 0.0)
        var R := func(x: float, y: float, w: float, h: float) -> Rect2:
            return Rect2(right + Vector2(x, y) * k, Vector2(w, h) * k)
        lay = {"title":L.call(0,0,1000,470),"laps":L.call(0,500,1000,400),"chips":L.call(0,930,1000,150),
            "hero":R.call(0,0,1000,470),"top":R.call(0,500,1000,400),
            "restart":R.call(0,930,580,150),"menu":R.call(610,930,390,150)}
    lay["announcement"] = Rect2(usable.get_center().x - col * 0.5, top, col, ANNOUNCEMENT_HEIGHT * k)
    lay["u"] = col / 700.0
    lay["k"] = k
    if has_replay:
        var actions := Rect2(lay["restart"]).merge(lay["menu"])
        lay["watch_replay"] = Rect2(Vector2(actions.position.x, actions.end.y + 18.0 * k),
            Vector2(actions.size.x, (REPLAY_ROW_HEIGHT - 18.0) * k))
    return lay

# ---------------------------------------------------------------- drawing

func _draw_board() -> void:
    if data.is_empty():
        return
    var s: Vector2 = get_viewport_rect().size
    var lay: Dictionary = layout(s)
    var k: float = float(lay["k"])
    var u: float = float(lay["u"])
    _draw_announcement(lay["announcement"], k)
    _title(Rect2(lay["title"]),k)
    _hero(Rect2(lay["hero"]),k,u)
    _laps(Rect2(lay["laps"]),k,u)
    _chips(Rect2(lay["chips"]),k,u)
    if data.has("event"):
        _event_summary(Rect2(lay["top"]),k,u)
    elif not bool(data.get("multiplayer",false)):
        _top_runs(Rect2(lay["top"]),k)
    var foot: String = save_status_text(data)
    var diagnostic: bool = bool(data.get("diagnostic",false))
    var actions := Rect2(lay["restart"]).merge(lay.get("watch_replay", lay["menu"]))
    STYLE.text(canvas, Vector2(actions.position.x, actions.end.y + 32.0 * k), foot, 22.0 * k,
        STYLE.DIM if (bool(data.get("stored",true)) or diagnostic) else BAD,
        HORIZONTAL_ALIGNMENT_CENTER, actions.size.x, false)

func _draw_announcement(area: Rect2, k: float) -> void:
    var personal_best := not data.has("event") and not bool(data.get("multiplayer", false)) \
        and bool(data["new_best"]) and not bool(data["first_run"])
    var headline := "YOUR BEST SCORE" if personal_best else "RUN END"
    if data.has("event"):
        headline = str(data["event"].label).to_upper() + " RESULTS"
    var font_size := STYLE.fit_size(headline, 66.0 * k, area.size.x - 116.0 * k)
    var width := STYLE.text_width(headline, font_size) + 104.0 * k
    var ribbon := Rect2(area.get_center().x - width * 0.5, area.position.y, width, area.size.y)
    canvas.draw_style_box(THEME_V2.face(k * 1.4, "primary", "normal", T.LEAN_NAV, ribbon.size.y), ribbon)
    var baseline := ribbon.get_center().y + STYLE.ascent(font_size) * 0.38
    STYLE.text(canvas, Vector2(ribbon.position.x, baseline), headline, font_size,
        STYLE.GOLD if personal_best else STYLE.WHITE, HORIZONTAL_ALIGNMENT_CENTER, ribbon.size.x)

## The original garage banner composition with its track information and star strip.
func _title(r: Rect2, k: float) -> void:
    var c: Control = canvas
    var event_run := data.has("event")
    if BACKDROP.plate() != null:
        # the plate and the car are TextureRects in a clipping holder under this canvas (_place_banner_art)
        c.draw_texture_rect(BACKDROP.fade(0.92,0.0,true),Rect2(r.position,Vector2(r.size.x*0.62,r.size.y)),false)
        c.draw_texture_rect(BACKDROP.fade(0.0,0.85,false),Rect2(r.position+Vector2(0,r.size.y*0.55),Vector2(r.size.x,r.size.y*0.45)),false)
    var frame := THEME_V2.card_box(k * 1.4, false, 0.0)
    frame.draw_face = false
    c.draw_style_box(frame,r)
    var lap_count: int = int((data["stats"] as Dictionary).get("lap_limit",3))
    var subtitle := "%d LAPS" % lap_count if lap_count > 1 else "1 RUN"
    var x0: float = r.position.x+44.0*k
    # kicker: RESULTS / track
    c.draw_rect(Rect2(x0,r.position.y+40.0*k,8.0*k,30.0*k),T.ACTION)
    STYLE.text(c,Vector2(x0+22.0*k,r.position.y+66.0*k),"RESULTS",26.0*k,T.ACTION_HOT)
    var track_label := str(data["track_name"]).to_upper()
    STYLE.text(c,Vector2(x0,r.position.y+128.0*k),track_label,STYLE.fit_size(track_label,50.0*k,r.size.x*0.9),STYLE.WHITE,
        HORIZONTAL_ALIGNMENT_LEFT,r.size.x*0.9)
    STYLE.text(c,Vector2(x0,r.position.y+166.0*k),subtitle+("  •  LOCAL RECORDS" if not event_run and not bool(data.get("multiplayer",false)) else ""),
        24.0*k,STYLE.MUTED,HORIZONTAL_ALIGNMENT_LEFT,r.size.x*0.9,false)
    if event_run or bool(data.get("multiplayer",false)):
        return
    var stars: int = int(data["stars"])
    var tiers: Array = data.get("tiers",[])
    STYLE.text(c,Vector2(x0,r.end.y-96.0*k),"STARS EARNED",22.0*k,STYLE.MUTED,HORIZONTAL_ALIGNMENT_LEFT,-1.0,false)
    for i in range(3):
        var sc := Vector2(x0+40.0*k+float(i)*92.0*k,r.end.y-46.0*k)
        _result_star(c, sc, 34.0 * k, i < stars)
    if not tiers.is_empty():
        var tier_txt: String = "  /  ".join(tiers.map(func(t): return _short_points(int(t))))
        STYLE.text(c,Vector2(x0+300.0*k,r.end.y-34.0*k),tier_txt+" PTS",20.0*k,STYLE.GOLD if stars > 0 else STYLE.DIM,
            HORIZONTAL_ALIGNMENT_LEFT,r.size.x*0.4,false)

## Banner art: the approved plate (cover crop) and the run's car standing on its floor, as TextureRects inside a
## clipping holder placed under the board canvas (so the art never spills past the banner).
func _place_banner_art(r: Rect2) -> void:
    var holder: Control = get_node_or_null("Banner art")
    if holder == null:
        holder = Control.new()
        holder.name = "Banner art"
        holder.clip_contents = true
        holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(holder)
        move_child(holder,canvas.get_index())
        for n in ["Plate","Car"]:
            var t := TextureRect.new()
            t.name = n
            t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            t.stretch_mode = TextureRect.STRETCH_SCALE
            t.mouse_filter = Control.MOUSE_FILTER_IGNORE
            holder.add_child(t)
    holder.position = r.position
    holder.size = r.size
    var plate: TextureRect = holder.get_node("Plate")
    var car: TextureRect = holder.get_node("Car")
    plate.texture = BACKDROP.plate()
    var local := Rect2(Vector2.ZERO,r.size)
    var full: Rect2 = BACKDROP.cover(local,Vector2(0.70,0.55))
    plate.position = full.position
    plate.size = full.size
    # NWData is loaded lazily (it preloads this script)
    var nw_data: GDScript = load("res://scripts/ui/v2/nw_data.gd")
    var car_id: String = str((data.get("this_run",{}) as Dictionary).get("car",CARS.selected()))
    car.texture = nw_data.car_hero(car_id)
    var ground: Vector2 = full.position+full.size*BACKDROP.PLATE_CAR_GROUND
    var stage := Rect2(Vector2(r.size.x*0.30,r.size.y*0.10),Vector2(r.size.x*0.68,r.size.y*0.80))
    var cr: Rect2 = BACKDROP.hero_rect(nw_data.car_box(car_id),ground,full.size.x*0.50,stage)
    car.position = cr.position
    car.size = cr.size

func _hero(r: Rect2, k: float, u: float) -> void:
    var c: Control = canvas
    _panel(c,r,k,true)
    var score: int = int(data["score"])
    STYLE.text(c,Vector2(r.position.x,r.position.y+62.0*k),"DRIFT POINTS",30.0*k,STYLE.MUTED,
        HORIZONTAL_ALIGNMENT_CENTER,r.size.x,false)
    var big: String = points(score)
    var size: float = STYLE.fit_size(big,190.0*k,r.size.x*0.9)
    # Soft accent glow behind the main number.
    var glow := Color(T.BRAND.r,T.BRAND.g,T.BRAND.b,0.05)
    for g in range(4):
        c.draw_circle(Vector2(r.get_center().x,r.position.y+175.0*k),(190.0-40.0*float(g))*k,glow)
    STYLE.text(c,Vector2(r.position.x,r.position.y+238.0*k),big,size,STYLE.WHITE,
        HORIZONTAL_ALIGNMENT_CENTER,r.size.x)
    var delta_txt: String
    var delta_col: Color
    var multiplayer_run := bool(data.get("multiplayer",false))
    var event_run := data.has("event")
    if event_run:
        delta_txt = "BANKED SCORE"
        delta_col = T.ACTION_HOT
    elif multiplayer_run:
        delta_txt = "LOCAL MULTIPLAYER"
        delta_col = STYLE.MUTED
    elif bool(data["first_run"]):
        delta_txt = "FIRST RUN ON THIS TRACK  •  SET THE BENCHMARK"
        delta_col = T.ACTION_HOT
    elif bool(data["new_best"]):
        delta_txt = "▲ +%s PTS  •  NEW PERSONAL BEST" % points(score-int(data["prior_best_score"]))
        delta_col = STYLE.GOLD
    else:
        delta_txt = "%s PTS TO YOUR BEST (%s)" % [points(int(data["prior_best_score"])-score),
            points(int(data["prior_best_score"]))]
        delta_col = BAD
    STYLE.text(c,Vector2(r.position.x,r.position.y+300.0*k),delta_txt,
        STYLE.fit_size(delta_txt,32.0*k,r.size.x*0.9),delta_col,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,true)
    # Divider + three facts.
    var yl: float = r.position.y+335.0*k
    c.draw_line(Vector2(r.position.x+40.0*k,yl),Vector2(r.end.x-40.0*k,yl),Color(1,1,1,0.10),2.0*k)
    var cols: float = r.size.x/3.0
    var secs: float = float(data["seconds"])
    var time_sub: String = ""
    var time_col: Color = STYLE.MUTED
    if not multiplayer_run and not bool(data["first_run"]):
        var d: float = secs-float(data["prior_best_time"])
        time_sub = ("-%.2f s BEST" % absf(d)) if d < 0.0 else ("+%.2f s" % d)
        time_col = GOOD if d < 0.0 else STYLE.MUTED
    var rank: int = int(data["rank"])
    var facts: Array = [
        ["TIME",clock(secs),time_sub,time_col],
        ["RANK","#%d" % rank if rank > 0 else "-","OF %d RUNS" % int(data["runs"]),STYLE.MUTED],
        ["BEST CHAIN",points(int((data["stats"] as Dictionary).get("best_chain",0))),"PTS",STYLE.MUTED]]
    if multiplayer_run or event_run:
        facts[1] = ["LAPS COMPLETED",str((data["laps"] as Array).size()),"",STYLE.MUTED]
    for i in range(3):
        var f: Array = facts[i]
        var x: float = r.position.x+cols*float(i)
        STYLE.text(c,Vector2(x,yl+38.0*k),str(f[0]),22.0*k,STYLE.DIM,HORIZONTAL_ALIGNMENT_CENTER,cols,false)
        # Our race time in yellow (owner v0.1.21); rank #1 gold as before.
        STYLE.text(c,Vector2(x,yl+92.0*k),str(f[1]),STYLE.fit_size(str(f[1]),50.0*k,cols*0.9),
            STYLE.GOLD if i == 0 or (i == 1 and rank == 1) else STYLE.WHITE,HORIZONTAL_ALIGNMENT_CENTER,cols)
        STYLE.text(c,Vector2(x,yl+124.0*k),str(f[2]),21.0*k,f[3],HORIZONTAL_ALIGNMENT_CENTER,cols,false)
        if i > 0:
            c.draw_line(Vector2(x,yl+18.0*k),Vector2(x,yl+122.0*k),Color(1,1,1,0.08),2.0*k)

## Owner polish 2026-12-01: angular chamfered panels (NWSlantBox, drawn inside the rect), orange edge on the score
## card; chips lean like the menu buttons.
func _panel(c: Control, r: Rect2, k: float, hero: bool, skew: float = 0.0) -> void:
    var box: StyleBox
    if skew > 0.0:
        box = THEME_V2.face(k*1.4,"selected" if hero else "card","normal",T.LEAN_CARD,r.size.y)
    else:
        box = THEME_V2.card_box(k*1.4,hero,0.0)
    c.draw_style_box(box, r)

func _section(r: Rect2, title: String, note: String, k: float) -> float:
    var c: Control = canvas
    c.draw_rect(Rect2(r.position.x,r.position.y+8.0*k,8.0*k,34.0*k),T.ACTION)
    STYLE.text(c,Vector2(r.position.x+24.0*k,r.position.y+38.0*k),title,36.0*k,STYLE.WHITE)
    if not note.is_empty():
        STYLE.text(c,Vector2(r.position.x,r.position.y+38.0*k),note,22.0*k,STYLE.DIM,
            HORIZONTAL_ALIGNMENT_RIGHT,r.size.x,false)
    return r.position.y+64.0*k

func _laps(r: Rect2, k: float, u: float) -> void:
    var c: Control = canvas
    var laps: Array = data["laps"]
    var y: float = _section(r,"LAPS","TIME  •  POINTS",k)
    var box := Rect2(r.position.x,y,r.size.x,r.end.y-y)
    _panel(c,box,k,false)
    if laps.is_empty():
        STYLE.text(c,Vector2(box.position.x,box.get_center().y+12.0*k),"LAP SPLITS NOT RECORDED FOR THIS RUN",
            26.0*k,STYLE.MUTED,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,false)
        return
    var max_pts: int = 1
    for l in laps:
        max_pts = maxi(max_pts,int(l["score"]))
    var row_h: float = box.size.y/float(maxi(laps.size(),3))
    var best: int = int(data["best_lap"])
    for i in range(laps.size()):
        var l: Dictionary = laps[i]
        var ry: float = box.position.y+row_h*float(i)
        var cy: float = ry+row_h*0.5
        if i > 0:
            c.draw_line(Vector2(box.position.x+24.0*k,ry),Vector2(box.end.x-24.0*k,ry),Color(1,1,1,0.07),2.0*k)
        STYLE.text(c,Vector2(box.position.x+30.0*k,cy+14.0*k),"LAP %d" % (i+1),36.0*k,STYLE.WHITE)
        var is_best: bool = i == best and laps.size() > 1
        STYLE.text(c,Vector2(box.position.x+210.0*k,cy+14.0*k),clock(float(l["time"])),36.0*k,
            STYLE.GOLD if is_best else STYLE.MUTED,HORIZONTAL_ALIGNMENT_LEFT,-1.0,is_best)
        if is_best:
            STYLE.text(c,Vector2(box.position.x+210.0*k,cy+42.0*k),"FASTEST LAP",17.0*k,STYLE.GOLD,
                HORIZONTAL_ALIGNMENT_LEFT,-1.0,false)
        # Points bar.
        var bx: float = box.position.x+440.0*k
        var bw: float = box.end.x-bx-200.0*k
        var bh: float = 18.0*k
        var bar := Rect2(bx,cy-bh*0.5,bw,bh)
        c.draw_rect(bar,Color(1,1,1,0.07))
        var f: float = clampf(float(l["score"])/float(max_pts),0.0,1.0)
        if f > 0.0:
            c.draw_rect(Rect2(bar.position,Vector2(bw*f,bh)),T.ACTION)
            c.draw_rect(Rect2(bar.position,Vector2(bw*f,bh*0.35)),Color(1,1,1,0.22))
        STYLE.text(c,Vector2(box.end.x-190.0*k,cy+14.0*k),points(int(l["score"])),36.0*k,STYLE.WHITE,
            HORIZONTAL_ALIGNMENT_RIGHT,170.0*k)

func _event_summary(r: Rect2, k: float, u: float) -> void:
    var event: Dictionary = data["event"]
    var practice: bool = event.mode == "practice"
    var y: float = _section(r,"EVENT SECTORS","",k)
    var box := Rect2(r.position.x,y,r.size.x,r.end.y-y)
    _panel(canvas,box,k,false)
    if practice:
        STYLE.text(canvas,Vector2(box.position.x,box.get_center().y+12.0*k),
            "FREE PRACTICE  •  SECTORS OFF",39.0*k,STYLE.MUTED,HORIZONTAL_ALIGNMENT_CENTER,box.size.x)
        return
    var filled: int = event.filled
    var missed: int = event.missed
    var remaining: int = maxi(0,int(event.planned)-filled-missed)
    var rows := [["SECTORS FILLED",points(filled)],["SECTORS MISSED",points(missed)],
        ["SECTORS UNASSESSED",points(remaining)],["TECHNICAL POINTS BEFORE BANKING",points(int(event.technical))]]
    var row_h := box.size.y/float(rows.size())
    for i in range(rows.size()):
        var baseline := box.position.y+(float(i)+0.63)*row_h
        if i > 0:
            var line_y := box.position.y+float(i)*row_h
            canvas.draw_line(Vector2(box.position.x+30.0*k,line_y),Vector2(box.end.x-30.0*k,line_y),
                Color(1,1,1,0.08),2.0*k)
        STYLE.text(canvas,Vector2(box.position.x+30.0*k,baseline),rows[i][0],33.0*k,STYLE.MUTED)
        STYLE.text(canvas,Vector2(box.end.x-270.0*k,baseline),rows[i][1],46.0*k,
            STYLE.GOLD if i == 3 else STYLE.WHITE,HORIZONTAL_ALIGNMENT_RIGHT,240.0*k)

func _chips(r: Rect2, k: float, u: float) -> void:
    var c: Control = canvas
    var st: Dictionary = data["stats"]
    var chips: Array = [["TRANSITIONS",int(st.get("transitions",0)),STYLE.WHITE],
        ["KERB CLIPS",int(st.get("kerb_clips",0)),STYLE.WHITE],
        ["CHAINS LOST",int(st.get("chains_lost",0)),BAD if int(st.get("chains_lost",0)) > 0 else STYLE.WHITE]]
    var gap: float = 22.0*k
    var w: float = (r.size.x-gap*2.0)/3.0
    for i in range(3):
        var chip := Rect2(r.position.x+(w+gap)*float(i),r.position.y,w,r.size.y)
        _panel(c,chip,k,i == 0,T.SKEW)
        var ch: Array = chips[i]
        STYLE.text(c,Vector2(chip.position.x,chip.position.y+66.0*k),str(ch[1]),54.0*k,ch[2],
            HORIZONTAL_ALIGNMENT_CENTER,chip.size.x)
        STYLE.text(c,Vector2(chip.position.x,chip.position.y+106.0*k),str(ch[0]),21.0*k,STYLE.MUTED,
            HORIZONTAL_ALIGNMENT_CENTER,chip.size.x,false)

## Column positions of the TOP RUNS table in design units for a table `width`
## units wide: POINTS flush right, then TIME, then STARS, and DRIVER / CAR share
## everything that is left (DRIVER a bit more). Returned as left x + width per
## column. tests/player_profile_test.gd checks that a 14-character name and car
## label fit at the narrowest supported phone width.
static func top_run_columns(width: float) -> Dictionary:
    var right: float = width-24.0
    var gap: float = 10.0
    var points_w: float = 150.0
    var time_w: float = 104.0
    var stars_w: float = 96.0
    var x_points: float = right-points_w
    var x_time: float = x_points-gap-time_w
    var x_stars: float = x_time-gap-stars_w
    var x_driver: float = 80.0
    var avail: float = x_stars-gap-x_driver
    var driver_w: float = avail*0.56
    var car_w: float = avail-driver_w-gap
    return {"rank":22.0,"driver":x_driver,"driver_w":driver_w,"car":x_driver+driver_w+gap,"car_w":car_w,
        "stars":x_stars,"stars_w":stars_w,"time":x_time,"time_w":time_w,"points":x_points,"points_w":points_w}

func _top_runs(r: Rect2, k: float) -> void:
    var c: Control = canvas
    var y: float = _section(r,"TOP RUNS","THIS TRACK  •  LOCAL  •  BY POINTS",k)
    var box := Rect2(r.position.x,y,r.size.x,r.end.y-y)
    _panel(c,box,k,false)
    # Compact mobile ranking, owner's column order (2026-11-22, issue #23):
    # DRIVER, CAR, STARS, TIME, POINTS. POINTS sit flush right (owner, v0.1.35),
    # TIME right-aligned next to it, and DRIVER / CAR share all the room that is
    # left (a player name has at most NitroDriverProfile.MAX_LENGTH characters,
    # a car label at most CAR_LABEL_MAX; a longer text shrinks to fit instead of
    # being cut). Historical runs with no driver / car remain honest (UNKNOWN),
    # never silently attributed to the newly selected car.
    var lay: Dictionary = top_run_columns(box.size.x/k)
    var hy: float = box.position.y+40.0*k
    var heads: Array[String] = TOP_RUN_COLUMNS.duplicate()
    var head_x: Array[float] = [float(lay["rank"]),float(lay["driver"]),float(lay["car"]),float(lay["stars"]),float(lay["time"]),float(lay["points"])]
    var head_w: Array[float] = [46.0,float(lay["driver_w"]),float(lay["car_w"]),float(lay["stars_w"]),float(lay["time_w"]),float(lay["points_w"])]
    for i in range(heads.size()):
        var right_aligned: bool = i >= 4
        STYLE.text(c,Vector2(box.position.x+head_x[i]*k,hy),heads[i],20.0*k,STYLE.DIM,
            HORIZONTAL_ALIGNMENT_RIGHT if right_aligned else HORIZONTAL_ALIGNMENT_LEFT,head_w[i]*k,false)
    var rows: Array = (data["top"] as Array).duplicate()
    var rank: int = int(data["rank"])
    var extra: bool = rank > rows.size()
    if extra:
        rows.append(data["this_run"])
    var row_h: float = (box.end.y-hy-14.0*k)/6.0
    for i in range(rows.size()):
        var run: Dictionary = rows[i]
        var ry: float = hy+14.0*k+row_h*float(i)
        var place: int = rank if (extra and i == rows.size()-1) else i+1
        var mine: bool = place == rank
        var row := Rect2(box.position.x+12.0*k,ry+4.0*k,box.size.x-24.0*k,row_h-8.0*k)
        if mine:
            # This run highlighted in yellow (owner v0.1.21).
            c.draw_rect(row,Color(STYLE.GOLD.r,STYLE.GOLD.g,STYLE.GOLD.b,0.16))
            c.draw_rect(Rect2(row.position,Vector2(6.0*k,row.size.y)),STYLE.GOLD)
        if extra and i == rows.size()-1:
            STYLE.text(c,Vector2(box.position.x,ry-2.0*k),"• • •",18.0*k,STYLE.DIM,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,false)
        var ty: float = row.get_center().y+13.0*k
        var medal: Color = STYLE.GOLD if place == 1 else (SILVER if place == 2 else (BRONZE if place == 3 else STYLE.MUTED))
        if place <= 3:
            c.draw_circle(Vector2(box.position.x+52.0*k,row.get_center().y),24.0*k,Color(medal.r,medal.g,medal.b,0.22))
        STYLE.text(c,Vector2(box.position.x+float(lay["rank"])*k,ty),str(place),32.0*k,medal,HORIZONTAL_ALIGNMENT_CENTER,46.0*k)
        var driver: String = str(run.get("driver","UNKNOWN"))
        var car_id: String = str(run.get("car",""))
        var car_text: String = str(CARS.info(car_id)["short"]) if CARS.CARS.has(car_id) else "UNKNOWN"
        var driver_size: float = STYLE.fit_size(driver,26.0*k,float(lay["driver_w"])*k,mine)
        STYLE.text(c,Vector2(box.position.x+float(lay["driver"])*k,ty),driver,driver_size,
            STYLE.GOLD if mine else STYLE.WHITE,HORIZONTAL_ALIGNMENT_LEFT,float(lay["driver_w"])*k,mine)
        var car_size: float = STYLE.fit_size(car_text,22.0*k,float(lay["car_w"])*k,false)
        STYLE.text(c,Vector2(box.position.x+float(lay["car"])*k,ty),car_text,car_size,
            STYLE.MUTED,HORIZONTAL_ALIGNMENT_LEFT,float(lay["car_w"])*k,false)
        var n_st: int = int(run.get("stars",0))
        for si in range(3):
            _result_star(c, Vector2(box.position.x+(float(lay["stars"])+12.0+30.0*si)*k,row.get_center().y), 12.0*k, si < n_st)
        STYLE.text(c,Vector2(box.position.x+float(lay["time"])*k,ty),clock(float(run["seconds"])),24.0*k,
            STYLE.GOLD if mine else STYLE.MUTED,HORIZONTAL_ALIGNMENT_RIGHT,float(lay["time_w"])*k,mine)
        STYLE.text(c,Vector2(box.position.x+float(lay["points"])*k,ty),points(int(run["score"])),31.0*k,
            STYLE.GOLD if mine else STYLE.WHITE,HORIZONTAL_ALIGNMENT_RIGHT,float(lay["points_w"])*k,mine)

func _result_star(item: CanvasItem, centre: Vector2, radius: float, filled: bool) -> void:
    var extent := Vector2.ONE * radius
    NitroUiIcons.draw(item, "star" if filled else "star_outline", Rect2(centre - extent, extent * 2.0),
        STYLE.GOLD if filled else STYLE.DIM, STYLE.stretch_scale(get_viewport()))
