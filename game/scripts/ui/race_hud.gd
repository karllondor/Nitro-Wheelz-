extends Control
class_name NitroRaceHUD
## Live race instruments. The race owns every displayed value and the scoring timeline.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const Paint = preload("res://scripts/ui/v2/hud/instrument_paint.gd")
const TrackProjection = preload("res://scripts/ui/v2/hud/track_map_projection.gd")
const MapFace = preload("res://scripts/ui/v2/hud/race_minimap.gd")
const Dial = preload("res://scripts/ui/v2/hud/speed_dial.gd")
const NetRace = preload("res://scripts/net/net_race.gd")
const STYLE = preload("res://scripts/ui/hud_style.gd")
const PALETTE = preload("res://scripts/ui/scoring_palette.gd")
const UI_ICONS = preload("res://scripts/ui/ui_icons.gd")

## NITRO WHEELZ PARK (issue #27): no lap, no score, no minimap, no callouts - only the
## speedometer and the drift angle; the lesson card (park_guide.gd) uses the header.
var park_mode: bool = false
var race_time: float = 0.0
var current_lap_time: float = 0.0
var last_lap_time: float = -1.0
var lap: int = 1
var lap_limit: int = 3
var score: int = 0              # banked total
var drift_score: int = 0        # live chain points
var speed: float = 0.0
var reversing: bool = false
var drift_degrees: float = 0.0
var combo: float = 1.0
var mode: String = "TOP-DOWN"
var paused: bool = false
var finished: bool = false
var road_status: String = "ON TRACK"
var track_name: String = "SHIN-KAWA"
var track_id: String = ""
var track_points: PackedVector2Array = PackedVector2Array():
    set(value):
        track_points = value
        _outline_cache = PackedVector2Array()
        _cum_points = -1
## Issue #18: false closing segment on open (point-to-point) routes. True =
## circuit (the outline and the arc length wrap from the last point to the
## first); false = open route (no closure, no wrap, START and FINISH markers).
var closed_loop: bool = true
## Open routes: where the start / finish lines sit along the route (0..1 of
## the arc length; same numbers the race uses for `track_progress`).
var start_progress: float = 0.0
var finish_progress: float = 1.0
var car_world_position: Vector2 = Vector2.ZERO
var track_progress: float = 0.0
var target_time: float = 0.0
var event_cue: String=""
var best_score: int = -1        # local best on this track, -1 = none yet
## v0.1.32: this track's star thresholds (points); the pill shows the next
## star to earn, then the personal best once every star is reached.
var star_tiers: Array[int] = []
var car_screen: Vector2 = Vector2(-1,-1)  # car on screen; callouts pop above it
var bank_progress: float = 0.0  # 0..1 while a finished combo waits to bank
var _last_score: int = 0
var _previous_time := 0.0
var _score_pulse: float = 0.0
var _flights: Array[Dictionary] = []   # banked combos flying into the score
var score_events: Array[Dictionary] = []

var chain_alpha: float = 0.0
## Reserved for the future NITRO system (desktop bottom-right strip under the speedometer). -1 = no nitro in this
## race: nothing is drawn and the strip stays empty. race.gd sets 0..1 (fraction of the tank) when it adds nitro.
var nitro: float = -1.0
## Smoothed needle position (0..1 of the dial) of the desktop speedometer; the digital readout stays exact.
var _needle: float = 0.0
var _outline_cache: PackedVector2Array = PackedVector2Array()
var _outline_rect: Rect2 = Rect2()
var _outline_closed := true
var _outline_sig: Array = []
var _projection := TrackProjection.new()
var _pursuit := false
var _map_face: MapFace
var _map_progress := -INF
var _vehicle: NitroDriveModel
var _cum: PackedFloat32Array = PackedFloat32Array()
var _cum_points: int = -1
var _cum_closed: bool = true
var _shown_chain: int = 0
var _shown_combo := 1.0
var _paint := Paint.new()
var _dial: Dial
var _network_run := false
var _layout: Dictionary = {}
var _view_size := Vector2.ZERO
var _view_scale := 0.0
var _profile := ""
var _safe := Rect2()


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    STYLE.ensure_settings()
    _network_run = NetRace.should_attach()
    # Race HUD is mounted under the race CanvasLayer. Standalone previews use
    # the course tangent until a vehicle model is available.
    var race := get_parent().get_parent() if get_parent() is CanvasLayer else null
    if race != null and "model" in race:
        _vehicle = race.get("model") as NitroDriveModel
    _map_face = MapFace.new()
    add_child(_map_face)
    _dial = Dial.new()
    add_child(_dial)

func _process(delta: float) -> void:
    if race_time < _previous_time or score < _last_score:
        _flights.clear()
        _score_pulse = 0.0
        chain_alpha = 0.0
        _needle = speed_fraction()
    _previous_time = race_time
    if drift_score > 0:
        _shown_chain = drift_score
        _shown_combo = combo
    # A combo was banked: fly its points from the COMBO box into the score.
    if score > _last_score:
        if _flights.size() >= 3:
            _flights.pop_front()
        _flights.append({"amount":score-_last_score,"t":0.0})
        _score_pulse = 1.0
    _last_score = score
    for f in _flights:
        f["t"] = float(f["t"])+delta/0.75
    while not _flights.is_empty() and float(_flights.front()["t"]) >= 1.0:
        _flights.pop_front()
    _score_pulse = maxf(0.0,_score_pulse-delta*1.6)
    var target: float = 1.0 if drift_score > 0 else 0.0
    chain_alpha = move_toward(chain_alpha,target,delta*(6.0 if target > chain_alpha else 2.5))
    _needle = lerpf(_needle,speed_fraction(),1.0-exp(-16.0*delta))
    queue_redraw()

## Dial position 0..1 for the current speed (0 at 0 km/h, 1 at GAUGE_MAX_KMH).
func speed_fraction() -> float:
    return clampf(speed/GAUGE_MAX_KMH,0.0,1.0)

## Angle (radians, canvas convention) the needle points at for a dial fraction.
static func needle_angle(fraction: float) -> float:
    return GAUGE_START+GAUGE_SWEEP*clampf(fraction,0.0,1.0)

func overall_progress() -> float:
    return clampf((float(lap-1)+track_progress)/float(maxi(lap_limit,1)),0.0,1.0)

## Text of the centred chase pill: who/what the player is chasing.
func chase_label() -> Dictionary:
    if event_cue!="":
        return {"text":event_cue,"beating":false}
    var running: int = score+int(round(float(drift_score)*combo))
    if not star_tiers.is_empty():
        for i in range(star_tiers.size()):
            if running < star_tiers[i]:
                return {"text":"NEXT ★%d  %s" % [i+1,_score_string(star_tiers[i])],"beating":false}
        if best_score > running:
            return {"text":"CHASING  "+_score_string(best_score),"beating":false}
        return {"text":"ALL STARS  "+_score_string(running),"beating":true}
    if best_score <= 0:
        return {"text":"FIRST RUN","beating":false}
    if running > best_score:
        return {"text":"NEW BEST  "+_score_string(running),"beating":true}
    return {"text":"CHASING  "+_score_string(best_score),"beating":false}

## Font size of every HUD text for a layout. Drawing and the layout test
## use the same numbers. v0.1.21: the small labels (BANKED SCORE, COMBO,
## PTS TO BANK, track name) grew ~35-45% so they read on a phone.
static func text_sizes(m: Dictionary, track_title: String = "SHIN-KAWA DRIFT PARK", lap_txt: String = "LAP 3/3",
        score_txt: String = "999,999") -> Dictionary:
    var hh: float = Rect2(m["header"]).size.y
    var sc: float = Rect2(m["score"]).size.y
    var lap_r: Rect2 = m["lap"]
    var lap_split: bool = bool(m.get("portrait",false))
    var lap_value: String = lap_txt.trim_prefix("LAP ") if lap_split else lap_txt
    return {
        # Portrait: "LAP" label over the big "1/3" beside the minimap.
        "lap":STYLE.fit_size(lap_value,hh*0.17,lap_r.size.x),
        "lap_label":STYLE.fit_size("LAP",hh*0.10,lap_r.size.x),
        "banked_label":STYLE.fit_size("BANKED SCORE",hh*0.115,Rect2(m["total_label"]).size.x,false),
        "score":STYLE.fit_size(score_txt,hh*0.31,Rect2(m["total"]).size.x),
        "clock":STYLE.fit_size("00:00.00",hh*0.14,Rect2(m["total"]).size.x,false),
        "name":STYLE.fit_size(track_title.to_upper(),hh*0.15,Rect2(m["name"]).size.x),
        "chase":Rect2(m["chase"]).size.y*0.50,
        "combo_label":sc*0.19,
        "combo_value":sc*0.44,
        "to_bank":sc*0.17}

func _instrument_layout() -> Dictionary:
    var vp := get_viewport()
    var s := vp.get_visible_rect().size
    var z := STYLE.stretch_scale(vp)
    var profile := STYLE.platform_profile()
    var safe := STYLE.safe_play_rect(vp) if profile == "mobile" else Rect2(Vector2.ZERO, s)
    if s != _view_size or z != _view_scale or profile != _profile or safe != _safe:
        _view_size = s
        _view_scale = z
        _profile = profile
        _safe = safe
        _layout = STYLE.live_metrics(vp)
        if _network_run and profile == "mobile" and _layout.portrait:
            # The existing multiplayer layer owns the name, link and countdown.
            # Reserve its actual rows before placing the portrait map and chain.
            var net := get_parent().get_parent().get_node_or_null("Local multiplayer") as NetRace
            if net != null and net._score != null and net._status != null:
                var rows := net._score.get_rect().merge(net._status.get_rect())
                var top := rows.end.y + s.x*0.012
                var shift := maxf(0.0,top-Rect2(_layout.map_panel).position.y)
                _layout.map_panel.position.y += shift
                _layout.map.position.y += shift
                _layout.score.position.y = maxf(_layout.score.position.y,top)
    return _layout

func _draw() -> void:
    var m := _instrument_layout()
    var u: float = m.unit
    var desktop := _profile != "mobile"
    _map_face.visible = not park_mode and track_points.size() >= 2
    if not park_mode:
        if desktop:
            _draw_race_cards(m, u)
        elif bool(m.portrait):
            _draw_portrait_strip(m,u)
            _minimap(m.map)
        else:
            _draw_header(m, u)  # Existing touch-laptop landscape fallback.
        _draw_chain(m.score, u)
        _draw_callouts(callout_anchor(m, _view_size), _view_size, u)
        _draw_flights(m, u)
    _dial.update_dial(m.gauge_centre, m.gauge_radius, _needle if desktop else speed_fraction(),
        ("R " if reversing else "") + str(int(speed)), "DRIFT   %d°" % roundi(absf(drift_degrees)), mode)
    if desktop and nitro >= 0.0:
        _draw_nitro_strip(m.nitro, u)

func _draw_race_cards(m: Dictionary, u: float) -> void:
    var r: Rect2 = m.header
    _paint.panel(self, r, u, T.BRAND_SOFT)
    Paint.label(self, m.name, track_name.to_upper(), r.size.y * 0.19, T.MUTED)
    Paint.label(self, m.lap, "LAP %d/%d" % [lap, lap_limit], r.size.y * 0.25, T.TEXT)
    Paint.label(self, m.lap_time, STYLE.time_string(race_time), r.size.y * 0.25, T.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
    var context_row: Rect2 = m.chase
    if not event_cue.is_empty():
        context_row = context_row.merge(m.last)
        Paint.label(self, context_row, event_cue.to_upper(), r.size.y * 0.15, T.MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
    else:
        Paint.label(self, context_row, "LAP  " + STYLE.short_time(current_lap_time), 13.5*u, T.MUTED)
        if last_lap_time >= 0.0:
            Paint.label(self, m.last, "LAST  " + STYLE.short_time(last_lap_time), 13.5*u, T.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
    _draw_progress_segments(m.progress, u)
    _draw_bank(m, u)
    _minimap(m.map)


func _draw_portrait_strip(m: Dictionary, u: float) -> void:
    var r: Rect2 = m.header
    var h := r.size.y
    _paint.panel(self,m.header_glass,u,T.ACTION)
    var lap_slot: Rect2 = m.lap
    Paint.label(self,Rect2(lap_slot.position,lap_slot.size*Vector2(1,0.32)),"LAP",h*0.19,T.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
    Paint.label(self,Rect2(lap_slot.position+Vector2(0,lap_slot.size.y*0.30),lap_slot.size*Vector2(1,0.68)),
        "%d/%d" % [lap,lap_limit],h*0.42,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    for x in [Rect2(m.name).position.x-h*0.08,Rect2(m.bank_panel).position.x-h*0.10]:
        draw_line(Vector2(x,lap_slot.position.y+h*0.08),Vector2(x,lap_slot.end.y-h*0.09),Color(T.MUTED,0.32),u,true)
    Paint.label(self,m.name,track_name.to_upper(),h*0.27,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    var context := event_cue if not event_cue.is_empty() else bank_target()
    if context.is_empty() and not _network_run:
        context = str(chase_label().text)
    Paint.label(self,m.chase,context.to_upper(),h*0.18,T.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
    Paint.label(self,m.total_label,"BANKED SCORE",h*0.15,T.MUTED)
    if shows_local_targets():
        var stars: Rect2 = m.stars
        var count := mini(3,star_tiers.size())
        var cell := stars.size.x/float(count)
        var radius := minf(cell*0.40,stars.size.y*0.45)
        for i in count:
            STYLE.star(self,stars.position+Vector2(cell*(i+0.5),stars.size.y*0.5),radius,score>=star_tiers[i],maxf(0.5,radius/7))
    Paint.label(self,m.total,_score_string(score),h*(0.36+0.035*_score_pulse),T.REWARD,HORIZONTAL_ALIGNMENT_RIGHT)
    Paint.label(self,m.lap_time,STYLE.time_string(race_time),h*0.23,T.TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
    _draw_progress_segments(m.progress,u)

func shows_local_targets() -> bool:
    return not park_mode and not _network_run and event_cue != "LOCAL MULTIPLAYER" and not star_tiers.is_empty()

## Only settled points count toward the same three thresholds as the results screen.
func bank_target() -> String:
    if not shows_local_targets():
        return ""
    for tier in star_tiers:
        if score < tier:
            return "NEXT   " + T.group(tier)
    return "PB   " + T.group(best_score) if best_score > 0 else "ALL STARS"

func _draw_bank(m: Dictionary, u: float) -> void:
    var r: Rect2 = m.bank_panel
    var h := r.size.y
    var pad := minf(r.size.x*0.09, h*0.16)
    var left := r.position.x+pad
    var w := r.size.x-pad*2.0
    _paint.panel(self, r, u, T.REWARD)
    var label := Rect2(left,r.position.y+h*0.065,w*0.65,h*0.23)
    Paint.label(self, label, "BANKED SCORE", h*0.17, T.MUTED)
    var solo := shows_local_targets()
    if solo:
        var count := mini(3,star_tiers.size())
        var radius := minf(h*0.083,w*0.25/(count*2.7))
        for i in count:
            var point := Vector2(left+w-radius-(count-1-i)*radius*2.7,label.get_center().y)
            STYLE.star(self,point,radius,score >= star_tiers[i],maxf(0.45,radius/7.0))
    var digits: Rect2 = m.total
    Paint.label(self, digits, _score_string(score), h*(0.51+0.055*_score_pulse), T.REWARD, HORIZONTAL_ALIGNMENT_RIGHT)
    if solo:
        Paint.label(self, Rect2(left,r.position.y+h*0.73,w,h*0.22),bank_target(),h*0.166,T.MUTED,HORIZONTAL_ALIGNMENT_RIGHT,false)

## Reserved strip under the speedometer: the NITRO tank (thin bar + bolt), drawn only once race.gd feeds `nitro`.
func _draw_nitro_strip(r: Rect2, u: float) -> void:
    var icon: float = r.size.y
    UI_ICONS.draw(self,"bolt",Rect2(r.position,Vector2(icon,icon)),STYLE.PINK_SOFT,STYLE.stretch_scale(get_viewport()))
    var bar := Rect2(r.position.x+icon+6.0*u,r.get_center().y-3.0*u,r.size.x-icon-6.0*u,6.0*u)
    draw_rect(bar,Color(0.22,0.22,0.27,0.80))
    var fill := Rect2(bar.position,Vector2(bar.size.x*clampf(nitro,0.0,1.0),bar.size.y))
    draw_rect(fill,STYLE.PINK)

## Three-segment lap progress (one segment per lap): finished laps full, the current lap fills with progress.
func _draw_progress_segments(r: Rect2, u: float) -> void:
    var laps: int = maxi(lap_limit,1)
    var gap: float = 5.0*u
    var seg: float = (r.size.x-gap*float(laps-1))/float(laps)
    for k in range(laps):
        var x0: float = r.position.x+float(k)*(seg+gap)
        var track := Rect2(x0,r.position.y,seg,r.size.y)
        draw_rect(track,Color(0.30,0.30,0.37,0.85))
        var fill: float = 0.0
        if k < lap-1 or (finished and k <= lap-1):
            fill = 1.0
        elif k == lap-1:
            fill = clampf(track_progress,0.0,1.0)
        if fill > 0.003:
            var lit := Rect2(x0,r.position.y,seg*fill,r.size.y)
            draw_rect(lit,T.BRAND_SOFT)

## Text that may contain the star character: the shipped fonts have no star glyph (it is a hollow box on the Web), so every
## star is drawn as a vector star between the pieces of text. `pos` is the left baseline; the whole line shrinks to `width`.
func _rich_text(pos: Vector2, txt: String, size: float, col: Color, width: float) -> void:
    var parts: PackedStringArray = txt.split("★")
    var star_w: float = size*0.95
    var total: float = star_w*float(parts.size()-1)
    for piece in parts:
        total += STYLE.text_width(piece,size,false)
    var k: float = minf(1.0,width/maxf(total,1.0))
    size = maxf(8.0,size*k)
    star_w = size*0.95
    var x: float = pos.x
    for i in range(parts.size()):
        if parts[i] != "":
            STYLE.text(self,Vector2(x,pos.y),parts[i],size,col,HORIZONTAL_ALIGNMENT_LEFT,-1.0,false)
            x += STYLE.text_width(parts[i],size,false)
        if i < parts.size()-1:
            STYLE.star(self,Vector2(x+star_w*0.5,pos.y-size*0.34),size*0.44,true,size/22.0)
            x += star_w


# ------------------------------------------------------------------ header

func _draw_header(m: Dictionary, u: float) -> void:
    var r: Rect2 = m["header"]
    var hh: float = r.size.y
    STYLE.panel(self,r,u,18.0,0.0,true,1.0)
    _minimap(Rect2(m["map"]))
    # Top band, beside the camera keep-out: LAP (left) and the score label.
    var lp: Rect2 = m["lap"]
    var lap_txt: String = "LAP %d/%d" % [lap,lap_limit]
    var sizes: Dictionary = text_sizes(m,track_name,lap_txt,_score_string(score))
    if bool(m["portrait"]):
        # Beside the minimap: small "LAP" over the big "1/3".
        STYLE.text(self,Vector2(lp.position.x,lp.position.y+lp.size.y*0.34),"LAP",float(sizes["lap_label"]),
            STYLE.MUTED,HORIZONTAL_ALIGNMENT_CENTER,lp.size.x,false)
        STYLE.text(self,Vector2(lp.position.x,lp.end.y-lp.size.y*0.04),"%d/%d" % [lap,lap_limit],
            float(sizes["lap"]),STYLE.WHITE,HORIZONTAL_ALIGNMENT_CENTER,lp.size.x,true)
    else:
        STYLE.text(self,Vector2(lp.position.x,lp.end.y-lp.size.y*0.16),lap_txt,
            float(sizes["lap"]),STYLE.WHITE,HORIZONTAL_ALIGNMENT_LEFT,-1.0,true)
    var tl: Rect2 = m["total_label"]
    STYLE.text(self,Vector2(tl.position.x,tl.end.y-tl.size.y*0.18),"BANKED SCORE",float(sizes["banked_label"]),STYLE.MUTED,
        HORIZONTAL_ALIGNMENT_RIGHT,tl.size.x,false)
    # Right: the most important number, clock under it.
    var st: Rect2 = m["total"]
    var score_txt: String = _score_string(score)
    var pulse: float = _score_pulse*_score_pulse
    STYLE.text(self,Vector2(st.position.x,st.position.y+st.size.y*0.56),score_txt,
        STYLE.fit_size(score_txt,float(sizes["score"])*(1.0+0.10*pulse),st.size.x),STYLE.WHITE.lerp(STYLE.GOLD,pulse),
        HORIZONTAL_ALIGNMENT_RIGHT,st.size.x)
    STYLE.text(self,Vector2(st.position.x,st.end.y-st.size.y*0.02),STYLE.time_string(race_time),float(sizes["clock"]),
        STYLE.MUTED,HORIZONTAL_ALIGNMENT_RIGHT,st.size.x,false)
    # Centre, under the keep-out: track name (light) and the chase pill.
    var nm: Rect2 = m["name"]
    var name_txt: String = track_name.to_upper()
    STYLE.text(self,Vector2(nm.position.x,nm.end.y-nm.size.y*0.16),name_txt,
        float(sizes["name"]),STYLE.WHITE.lerp(STYLE.MUTED,0.35),HORIZONTAL_ALIGNMENT_CENTER,nm.size.x,true)
    _draw_chase(Rect2(m["chase"]),u)
    _draw_lap_line(r)

## Thin line across the whole panel, split into one segment per lap:
## completed laps full, the current lap fills with progress.
func _draw_lap_line(r: Rect2) -> void:
    var pad: float = r.size.x*0.035
    var y: float = r.end.y-r.size.y*0.07
    var gap: float = r.size.x*0.018
    var seg: float = (r.size.x-2.0*pad-gap*float(lap_limit-1))/float(lap_limit)
    var thickness: float = maxf(3.0,r.size.y*0.028)
    for k in range(lap_limit):
        var x0: float = r.position.x+pad+float(k)*(seg+gap)
        draw_line(Vector2(x0,y),Vector2(x0+seg,y),Color(0.22,0.22,0.27,0.95),thickness,true)
        var fill: float = 0.0
        if k < lap-1 or (finished and k <= lap-1):
            fill = 1.0
        elif k == lap-1:
            fill = clampf(track_progress,0.0,1.0)
        if fill > 0.003:
            var pts := PackedVector2Array([Vector2(x0,y),Vector2(x0+seg*fill,y)])
            STYLE.glow_line(self,pts,STYLE.PINK,thickness*0.75,0.7)

## All road geometry, timing gates, compass and vehicle yaw share one projection.
func _minimap(rect: Rect2) -> void:
    if track_points.size() < 2:
        return
    var follow: bool = _profile == "mobile" and _layout.get("portrait",false)
    var rebuild := _outline_rect != rect or _outline_cache.is_empty() or _outline_closed != closed_loop or follow != _pursuit
    var gates_changed := _map_face.start_fraction != start_progress or _map_face.finish_fraction != finish_progress
    var moved := track_progress != _map_progress
    if rebuild or gates_changed:
        _pursuit = follow
        _rebuild_outline(rect)
        _map_face.frame = rect
        _map_face.radius = minf(rect.size.x,rect.size.y)*0.49
        _map_face.pursuit = follow
        _map_face.loop = closed_loop
        _map_face.start_fraction = start_progress
        _map_face.finish_fraction = finish_progress
        _map_face.arrow.queue_redraw()
        _map_face.queue_redraw()
    var car := point_at_progress(track_progress)
    if rebuild or gates_changed or moved:
        _map_progress = track_progress
        var length := maxf(0.001,_cum[-1])
        if follow:
            var lead := clampf(length*0.026,6,32)/length
            var along := point_at_progress(track_progress+lead)-point_at_progress(track_progress-lead*0.30)
            _projection.pursuit(car,along.normalized() if along.length_squared()>0.0001 else _course_direction(track_progress),length)
            _update_approach(rect,length)
        elif rebuild or gates_changed:
            _map_face.paths.assign([_outline_cache])
        if follow or rebuild or gates_changed:
            var start := point_at_progress(start_progress)
            var finish := point_at_progress(finish_progress)
            _map_face.start = _map_point(start,rect)
            _map_face.finish = _map_point(finish,rect)
            _map_face.start_direction = _projection.direction(start,_course_direction(start_progress))
            _map_face.finish_direction = _projection.direction(finish,_course_direction(finish_progress))
            _map_face.north = _projection.direction(car if follow else _projection.origin,Vector2.UP)
            _map_face.road.queue_redraw()
        _map_face.arrow.position = _map_point(car,rect)
        var span := minf(0.075,0.38*_projection.extent/(length*_projection.zoom))
        var begin := track_progress-span if closed_loop else maxf(0,track_progress-span)
        _map_face.section.clear()
        if track_progress > begin and not follow:
            for i in 13:
                _map_face.section.append(_map_point(point_at_progress(lerpf(begin,track_progress,i/12.0)),rect))
        _map_face.active.queue_redraw()
    var forward := _vehicle.forward() if _vehicle != null else _course_direction(track_progress)
    _map_face.arrow.rotation = Vector2.UP.angle_to(_projection.direction(car,forward))

func _course_direction(progress: float) -> Vector2:
    var direction := point_at_progress(progress+0.001)-point_at_progress(progress-0.001)
    return direction.normalized() if direction.length_squared() > 0.000001 else Vector2.UP

func _map_point(p: Vector2, rect: Rect2) -> Vector2:
    return rect.get_center()+_projection.project(p)*minf(rect.size.x,rect.size.y)*0.49

func _rebuild_outline(rect: Rect2) -> void:
    _outline_rect = rect
    _outline_closed = closed_loop
    _outline_sig = _signature()
    _projection.overview(track_points,point_at_progress(finish_progress),_course_direction(start_progress))
    _outline_cache.clear()
    for p in track_points:
        _outline_cache.append(_map_point(p,rect))
    if closed_loop:
        _outline_cache.append(_outline_cache[0])

## Walk away from the current segment to the rim in each direction. Hairpins
## remain visible until the real road exits; an open endpoint can end inside.
func _update_approach(rect: Rect2, length: float) -> void:
    var count := track_points.size()
    var at := _projection.project(point_at_progress(track_progress))
    var segment := clampi(_cum.bsearch(clampf(track_progress,0,1)*length,false)-1,0,count-1 if closed_loop else count-2)
    var ahead := _visible_road(at,segment+1,1)
    var path := PackedVector2Array()
    if closed_loop and ahead.size()==count and ahead[-1].is_equal_approx(_projection.project(track_points[segment])):
        path.append(at)
        path.append_array(ahead)
        path.append(at)
    else:
        path = _visible_road(at,segment,-1)
        path.reverse()
        path.append(at)
        path.append_array(ahead)
    var centre := rect.get_center()
    for i in path.size():
        path[i] = centre+path[i]*_map_face.radius
    _map_face.paths.assign([path])

func _visible_road(at: Vector2, index: int, step: int) -> PackedVector2Array:
    var path := PackedVector2Array()
    var count := track_points.size()
    for k in count:
        if closed_loop:
            index = posmod(index,count)
        elif index<0 or index>=count:
            break
        var end := _projection.project(track_points[index])
        if end.length_squared()>0.993*0.993:
            var clip := TrackProjection.clip_segment(at,end,0.993)
            if clip.y>=0:
                path.append(at.lerp(end,clip.y))
            break
        path.append(end)
        at = end
        index += step
    return path

## What the cached outline depends on: a new track, a changed number of points
## or a change of topology rebuilds it (not only a new map rectangle).
func _signature() -> Array:
    var n: int = track_points.size()
    return [n,closed_loop,track_points[0] if n > 0 else Vector2.ZERO,
        track_points[n-1] if n > 0 else Vector2.ZERO]

## Centreline point at a lap fraction (same arc length as the race uses).
## Circuit: wraps from the last point back to the first. Open route: only the
## real segments 0..n-2 count and the fraction is clamped to 0..1 (no wrap, no
## made-up last -> first distance).
func point_at_progress(f: float) -> Vector2:
    var n: int = track_points.size()
    if n == 0:
        return car_world_position
    if n == 1:
        return track_points[0]
    var segs: int = n if closed_loop else n-1
    if _cum_points != n or _cum_closed != closed_loop:
        _cum_points = n
        _cum_closed = closed_loop
        _cum = PackedFloat32Array()
        _cum.resize(segs+1)
        _cum[0] = 0.0
        for i in range(segs):
            _cum[i+1] = _cum[i]+track_points[i].distance_to(track_points[(i+1)%n])
    var total: float = _cum[segs]
    var target: float = (fposmod(f,1.0) if closed_loop else clampf(f,0.0,1.0))*total
    var i: int = clampi(_cum.bsearch(target)-1,0,segs-1)
    var seg: float = maxf(_cum[i+1]-_cum[i],0.0001)
    return track_points[i].lerp(track_points[(i+1)%n],clampf((target-_cum[i])/seg,0.0,1.0))

# ------------------------------------------------------- chase + live chain

## Chase line straight on the header glass (owner: no frame inside the
## header frame): star + FIRST RUN / CHASING best / BEATING best, centred.
func _draw_chase(r: Rect2, u: float) -> void:
    var state: Dictionary = chase_label()
    var beating: bool = bool(state["beating"])
    var col: Color = STYLE.GOLD if beating else STYLE.WHITE
    var star_r: float = r.size.y*0.26
    var txt: String = str(state["text"])
    var size: float = STYLE.fit_size(txt,r.size.y*0.50,r.size.x-star_r*3.0)
    var tw: float = STYLE.text_width(txt,size)
    var x0: float = r.get_center().x-(tw+star_r*2.6)*0.5
    if event_cue=="":
        STYLE.star(self,Vector2(x0+star_r,r.get_center().y),star_r,beating or best_score > 0,u)
    STYLE.text(self,Vector2(x0+star_r*2.6,r.position.y+r.size.y*0.70),txt,size,col,HORIZONTAL_ALIGNMENT_LEFT,-1.0,true)

## COMBO box: the running chain (raw points x multiplier) and what it will
## add to the BANKED SCORE. Banks when you straighten up; the bar shows the
## grace time before it banks. Only visible while a combo is running.
func _draw_chain(r: Rect2, u: float) -> void:
    if chain_alpha <= 0.01:
        return
    var banking := bank_progress > 0.001
    var live := drift_score > 0
    var caption := ("BANKING" if banking else "DRIFT PTS") if live else "CHAIN ENDED"
    var tint: Color = PALETTE.GOLD if banking else (T.ACTION if live else T.MUTED)
    var portrait: bool = _profile == "mobile" and _layout.portrait
    var top := r.position
    var w := r.size.x
    var h := r.size.y
    var outline := maxi(1,roundi(h*0.032))
    var caption_row := Rect2(top,Vector2(w,h*0.22))
    Paint.label(self,caption_row,caption,h*0.20,Color(T.TEXT,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER,true,outline)
    for x in [0.12,0.72]:
        var a := Vector2(top.x+w*x,caption_row.get_center().y)
        draw_line(a,a+Vector2(w*0.16,0),Color(T.MUTED,0.75*chain_alpha),u,true)
    var number := Rect2(top+Vector2(0,h*0.21),Vector2(w*0.65,h*0.53))
    var badge := Rect2(top+Vector2(w*0.66,h*0.29),Vector2(w*0.32,h*0.38))
    if portrait:
        number = Rect2(top+Vector2(w*0.06,h*0.20),Vector2(w*0.88,h*0.39))
        badge = Rect2(top+Vector2(w*0.22,h*0.61),Vector2(w*0.56,h*0.23))
        _paint.panel(self,number,u,tint,chain_alpha)
    Paint.label(self,number,T.group(_shown_chain),number.size.y*1.05,Color(T.TEXT,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER,true,outline)
    _paint.panel(self,badge,u,tint,chain_alpha)
    var lean := badge.size.y*0.18
    var multiplier := "×"+str(snappedf(_shown_combo,0.01))
    if portrait:
        multiplier += "  COMBO"
    Paint.label(self,badge.grow_individual(-lean,0,-lean,0),multiplier,badge.size.y*0.87,
        Color(tint,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER)
    if live:
        var pending := roundi(_shown_chain * _shown_combo)
        var footer := Rect2(top+Vector2(0,h*(0.845 if portrait else 0.74)),Vector2(w,h*(0.13 if portrait else 0.20)))
        Paint.label(self,footer,"%s PTS TO BANK" % T.group(pending),footer.size.y,Color(T.TEXT,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER,true,outline)
    if banking:
        var bar := Rect2(top+Vector2(w*0.14,h*0.98),Vector2(w*0.72,maxf(u,h*0.02)))
        draw_rect(bar, Color(T.MUTED,0.55*chain_alpha))
        draw_rect(Rect2(bar.position, Vector2(bar.size.x*clampf(bank_progress,0,1),bar.size.y)), Color(tint,chain_alpha))

## Banked points travel from the COMBO box into the BANKED SCORE.
func _draw_flights(m: Dictionary, u: float) -> void:
    if _flights.is_empty():
        return
    var from: Vector2 = Rect2(m["score"]).get_center()
    var st: Rect2 = m["total"]
    var to: Vector2 = Vector2(st.end.x-st.size.x*0.35,st.position.y+st.size.y*0.35)
    var hh: float = Rect2(m["header"]).size.y
    for f in _flights:
        var t: float = float(f["t"])
        var e: float = 1.0-pow(1.0-t,3.0)
        var p: Vector2 = from.lerp(to,e)+Vector2(0,-sin(t*PI)*hh*0.25)
        var col: Color = STYLE.GOLD
        col.a = 1.0-pow(t,4.0)
        var txt: String = "+"+_score_string(int(f["amount"]))
        var size: float = hh*lerpf(0.26,0.14,e)
        STYLE.text(self,p-Vector2(STYLE.text_width(txt,size)*0.5,-size*0.35),txt,size,col)

# --------------------------------------------------------------- callouts

## Callouts sit just above the car so they can be read without looking away;
## clamped below the chain readout and above the controls.
func callout_anchor(m: Dictionary, s: Vector2) -> Vector2:
    if car_screen.x < 0.0:
        return Vector2(m["callout"])
    var lo: float = Rect2(m["score"]).end.y+minf(s.x,s.y)*0.12
    # Keep the newest line clear of the speedometer on the left.
    var hi: float = Vector2(m["gauge_centre"]).y-float(m["gauge_radius"])-minf(s.x,s.y)*0.02
    if m.has("callout_limit"):
        hi = float(m["callout_limit"])   # desktop: the dial is in the bottom-right corner, not under the callouts
    # Owner: about 20% higher on screen than just above the roof.
    var y: float = (car_screen.y-minf(s.x,s.y)*0.13)*0.80
    y = clampf(y,lo,maxf(lo,hi))
    return Vector2(s.x*0.5,y)

## Issue #66: a callout's colour is fixed by its MEANING (red penalty, gold banked, violet technical bonus, white info)
## and never follows the player's HUD accent. See scoring_palette.gd.
func callout_color(event: Dictionary) -> Color:
    return PALETTE.color_for(event)

func _draw_callouts(anchor: Vector2, s: Vector2, u: float) -> void:
    var size := clampf(minf(s.x,s.y)*0.034, 15.0*u, 25.0*u)
    var y := anchor.y
    for k in range(score_events.size()-1, maxi(-1,score_events.size()-4), -1):
        var event := score_events[k]
        var age := float(event.get("age",0.0))
        var alpha := clampf(1.6-age,0,1)
        var caption := str(event.get("text",""))
        var px := maxi(1,roundi(size*(1.0+0.12*clampf(1.0-age*6,0,1))))
        var w := minf(STYLE.BOLD.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+18*u, s.x*0.62)
        var h := STYLE.BOLD.get_height(px)+4*u
        var card := Rect2(anchor.x-w*0.5,y-h,w,h)
        draw_rect(card,Color(0.015,0.018,0.026,0.96*alpha))
        Paint.label(self,card.grow_individual(-4*u,0,-4*u,0),caption,px,Color(callout_color(event),alpha),HORIZONTAL_ALIGNMENT_CENTER)
        y -= h+3*u

# ----------------------------------------------------------- speedometer

const GAUGE_MAX_KMH: float = 200.0
const GAUGE_START: float = Dial.START      # 135 degrees (bottom-left)
const GAUGE_SWEEP: float = Dial.SWEEP       # 270 degree dial

# --------------------------------------------------------------- helpers

func _score_string(value: int) -> String:
    return T.group(value)

func _time_string(seconds: float) -> String:
    return STYLE.time_string(seconds)
