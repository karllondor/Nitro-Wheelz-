extends Control
class_name NitroRaceHUD
## Live race instruments. The race owns every displayed value and the scoring timeline.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const DRIFT_BAND = preload("res://assets/ui/v2/hud/drift_band.tres")
const DIGITAL_SHADE = preload("res://assets/ui/v2/hud/digital_meter_shade.tres")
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
var _map_heading := Vector2.ZERO
var _map_face: MapFace
var _map_progress := -INF
var _vehicle: NitroDriveModel
var _engine: NitroEngineSynth
var _drive_audio: NitroDriveAudio
## The portrait Android build uses the digital strip. The flag also exercises it in desktop QA.
var _digital_portrait := OS.has_feature("android") or OS.get_cmdline_user_args().has("--digital-meter")
var _cum: PackedFloat32Array = PackedFloat32Array()
var _cum_points: int = -1
var _cum_closed: bool = true
var _shown_chain: int = 0
var _shown_combo := 1.0
var _paint := Paint.new()
var _dial: Dial
var _network_run := false
var _layout: Dictionary = {}
var _title_line := TextLine.new()
var _title_value := ""
var _title_px := 0
var _view_size := Vector2.ZERO
var _view_scale := 0.0
var _profile := ""
var _safe := Rect2()
var _coach_visible := false


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    STYLE.ensure_settings()
    _network_run = NetRace.should_attach()
    # Race HUD is mounted under the race CanvasLayer. Standalone previews use
    # the course tangent until a vehicle model is available.
    var race := get_parent().get_parent() if get_parent() is CanvasLayer else null
    if race != null and "model" in race:
        _vehicle = race.get("model") as NitroDriveModel
    if race != null and "sfx" in race:
        _drive_audio = race.get("sfx") as NitroDriveAudio
        if _digital_portrait and _drive_audio != null:
            _engine = _drive_audio.synth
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
    var coach_visible := false
    if park_mode and profile == "mobile" and get_parent() is CanvasLayer:
        var park := get_parent().get_parent().get("park") as NitroParkController
        coach_visible = park != null and park.guide != null and park.guide.card_visible()
    if s != _view_size or z != _view_scale or profile != _profile or safe != _safe or coach_visible != _coach_visible:
        _coach_visible = coach_visible
        _view_size = s
        _view_scale = z
        _profile = profile
        _safe = safe
        _layout = STYLE.live_metrics(vp)
        if coach_visible and _layout.portrait:
            STYLE.place_portrait_dial(_layout,_layout.coach_dial_centre)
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
                if not coach_visible and Rect2(_layout.speed).position.y < top:
                    STYLE.place_portrait_dial(_layout,Vector2(_layout.gauge_centre.x,top+_layout.gauge_radius))
        if _digital_portrait and profile == "mobile" and _layout.portrait:
            _layout.speed = _layout.digital_meter
            _layout.angle = _digital_angle_rect(_layout.speed)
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
    var speed_text := ("R " if reversing else "") + str(int(speed))
    var angle_text := "%d°" % roundi(absf(drift_degrees))
    _dial.visible = not (_digital_portrait and not desktop and m.portrait)
    var gear_text := str(_drive_audio.comparison.audio_gear()) if _drive_audio != null and _drive_audio.comparison != null else ""
    if _dial.visible:
        _dial.update_dial(m.gauge_centre,m.gauge_radius,_needle if desktop else speed_fraction(),speed_text,"DRIFT   "+angle_text,mode,gear_text)
    else:
        _draw_digital_meter(m.speed,speed_text,angle_text)
        if not gear_text.is_empty():
            var meter: Rect2 = m.speed
            var badge := Rect2(meter.position+meter.size*Vector2(0.68,0.24),meter.size*Vector2(0.18,0.31))
            _paint.panel(self,badge,u,0.92,false)
            Paint.label(self,badge,gear_text,badge.size.y*0.8,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    if desktop and nitro >= 0.0:
        _draw_nitro_strip(m.nitro, u)

## Current RPM and the start of the red zone as fractions of this car's limiter.
## In arcade the audio engine owns the live revs. The diagnostic drivetrain has its own shift point.
func _rev_levels() -> Vector2:
    if _vehicle != null and _vehicle.real != null:
        var drive := _vehicle.real
        if drive.limit_rpm > 0.0:
            var mps := maxf(_vehicle.signed_forward_speed_mps(),0.0)
            return (Vector2(drive.rpm_at(mps),drive.shift_up_rpm)/drive.limit_rpm).clampf(0.0,1.0)
    elif _engine != null and _engine.limit_rpm > 0.0:
        return (Vector2(_engine.rpm,_engine.gear_end_rpm)/_engine.limit_rpm).clampf(0.0,1.0)
    return Vector2(-1.0,1.0)

func _rev_fraction() -> float:
    return _rev_levels().x

static func _digital_angle_rect(r: Rect2) -> Rect2:
    return Rect2(r.position+r.size*Vector2(0.015,0.695),r.size*Vector2(0.22/0.35,0.275))

func _draw_digital_meter(r: Rect2, speed_text: String, angle_text: String) -> void:
    # Only the backing bleeds through the left safe inset. Its inner edge is fully clear.
    draw_texture_rect(DIGITAL_SHADE,r.grow_individual(r.position.x,0,0,0),false)
    var digits := Rect2(r.position+r.size*Vector2(0.015,0.012),r.size*Vector2(0.22/0.35,0.585))
    Paint.label(self,digits,speed_text,digits.size.y,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    var levels := _rev_levels()
    if levels.x >= 0.0:
        var bar := Rect2(Vector2(digits.position.x,r.position.y+r.size.y*0.616),Vector2(digits.size.x,r.size.y*0.058))
        draw_rect(bar,Color(T.MUTED,0.40))
        var red_width := bar.size.x*(1.0-levels.y)
        draw_rect(Rect2(bar.end.x-red_width,bar.position.y,red_width,bar.size.y),Color(T.DANGER,0.68))
        var heat := smoothstep(levels.y-0.10,levels.y,levels.x)
        draw_rect(Rect2(bar.position,Vector2(bar.size.x*levels.x,bar.size.y)),T.ACTION.lerp(T.DANGER,heat))
    var angle := _digital_angle_rect(r)
    Paint.label(self,angle,angle_text,angle.size.y,T.ACTION_HOT,HORIZONTAL_ALIGNMENT_CENTER)

func _draw_race_cards(m: Dictionary, u: float) -> void:
    var r: Rect2 = m.header
    _paint.panel(self,r,u,1.0,m.profile == "pc")
    Paint.label(self,m.name,track_name.to_upper(),r.size.y*0.20,T.MUTED)
    _icon_stat(m.lap,"flag","LAP  %d/%d" % [lap,lap_limit],r.size.y*0.26)
    _icon_stat(m.lap_time,"timer",STYLE.time_string(race_time),r.size.y*0.26)
    if not event_cue.is_empty():
        Paint.label(self,m.chase,event_cue.to_upper(),13.5*u,T.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
    elif lap > 1:
        Paint.label(self,m.chase,"LAP  "+STYLE.short_time(current_lap_time),13.5*u,T.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
    if last_lap_time >= 0:
        Paint.label(self,m.last,"LAST  "+STYLE.short_time(last_lap_time),13.5*u,T.MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
    _draw_progress_segments(m.progress,u)
    _paint.panel(self,m.bank_panel,u,1.0,m.profile == "pc")
    _draw_bank(m,u)
    _minimap(m.map)

func _icon_stat(r: Rect2, icon: String, value: String, px: float) -> void:
    var side := r.size.y*0.66
    UI_ICONS.draw(self,icon,Rect2(r.position.x,r.get_center().y-side*0.5,side,side),T.TEXT,_view_scale)
    Paint.label(self,r.grow_individual(-side*1.35,0,0,0),value,px,T.TEXT)

func _draw_portrait_strip(m: Dictionary, u: float) -> void:
    var h: float = m.header.size.y
    draw_rect(m.header_glass,Paint.GLASS)
    _draw_bank(m,u,false)
    var title: Rect2 = m.name
    var font_px := maxi(1,floori(minf(h*0.20,title.size.y/T.FONT_BOLD.get_height(100)*100)))
    if _title_value != track_name or _title_px != font_px:
        _title_value = track_name
        _title_px = font_px
        _title_line.clear()
        _title_line.add_string(track_name.to_upper(),T.FONT_BOLD,font_px)
        _title_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    _title_line.width = title.size.x
    _title_line.draw(get_canvas_item(),title.position+Vector2(0,(title.size.y-_title_line.get_size().y)*0.5),T.TEXT)
    Paint.label(self,m.lap_time,STYLE.time_string(race_time),h*0.27,T.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
    var r: Rect2 = m.lap
    Paint.label(self,Rect2(r.position,r.size*Vector2(1,0.24)),"LAP",h*0.15,T.MUTED)
    # Retain both original fraction sizes, including the compact event layout.
    var fraction_h: float = m.lap_fraction_height*(0.70 if not event_cue.is_empty() else 1.0)
    var fraction := Rect2(r.position.x,r.end.y-fraction_h,r.size.x,fraction_h)
    Paint.label(self,fraction,"%d/%d" % [lap,lap_limit],h*0.425,T.TEXT)
    _draw_progress_segments(m.progress,u)

func shows_local_targets() -> bool:
    return not park_mode and not _network_run and event_cue != "LOCAL MULTIPLAYER" and not star_tiers.is_empty()

## Compact labels preserve the exact threshold, including fractional thousands.
static func tier_label(value: int) -> String:
    if value < 1000:
        return str(value)
    var million := value >= 1000000
    var divisor := 1000000.0 if million else 1000.0
    return String.num(value/divisor,6 if million else 3).rstrip("0").trim_suffix(".")+("m" if million else "k")

func _draw_bank(m: Dictionary, u: float, show_label: bool = true) -> void:
    if show_label:
        var label: Rect2 = m.total_label
        Paint.label(self,label,"BANKED SCORE",label.size.y*0.88,T.MUTED)
    var digits: Rect2 = m.total
    Paint.label(self,digits,_score_string(score),digits.size.y*(1.0+0.10*_score_pulse),T.REWARD,HORIZONTAL_ALIGNMENT_RIGHT)
    if not shows_local_targets():
        return
    var row: Rect2 = m.stars
    var bar: Rect2 = m.bank_bar
    var goal := maxi(1,star_tiers[-1])
    draw_rect(bar,Color(0.19,0.18,0.24,0.82))
    var fraction := clampf(float(score)/goal,0.0,1.0)
    if fraction > 0:
        draw_rect(Rect2(bar.position,Vector2(bar.size.x*fraction,bar.size.y)),T.REWARD)
    for i in star_tiers.size():
        var threshold := star_tiers[i]
        var stop := clampf(float(threshold)/goal,0,1)
        var x := bar.position.x+stop*bar.size.x
        var start_x := bar.position.x if i==0 else bar.position.x+bar.size.x*float(star_tiers[i-1])/goal
        var radius := minf(row.size.y*0.32,(x-start_x)*0.11)
        var col: Color = T.REWARD if score >= threshold else T.MUTED
        var bounds := Rect2(start_x,row.position.y,x-start_x,row.size.y)
        var caption := tier_label(threshold)
        var px := minf(row.size.y*0.81,STYLE.fit_size(caption,row.size.y*0.81,bounds.size.x-2.8*radius))
        var width := minf(STYLE.text_width(caption,px),bounds.size.x-2.8*radius)
        var star_x := x-width-1.7*radius
        STYLE.star(self,Vector2(star_x,row.get_center().y),radius,score >= threshold,maxf(0.4,radius/7.0))
        Paint.label(self,Rect2(x-width,row.position.y,width,row.size.y),caption,px,col,HORIZONTAL_ALIGNMENT_RIGHT)
        draw_rect(Rect2(x-u,bar.position.y,u,bar.size.y),Color(T.CARBON,0.68))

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
    _paint.panel(self,r,u)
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

## Cache the print until progress, vehicle yaw, gates, route or viewport changes.
func _minimap(rect: Rect2) -> void:
    if track_points.size() < 2:
        return
    var rebuild := _outline_rect != rect or _outline_cache.is_empty() or _outline_closed != closed_loop
    var gates_changed := _map_face.start_fraction != start_progress or _map_face.finish_fraction != finish_progress
    var heading := _vehicle.forward() if _vehicle != null else _course_direction(track_progress)
    if not rebuild and not gates_changed and track_progress == _map_progress and heading.is_equal_approx(_map_heading):
        return
    if rebuild:
        _rebuild_outline(rect)
        _map_face.frame = rect
        _map_face.radius = minf(rect.size.x,rect.size.y)*0.49
        _map_face.loop = closed_loop
        _map_face.queue_redraw()
        _map_face.arrow.queue_redraw()
    _map_progress = track_progress
    _map_heading = heading
    var car := point_at_progress(track_progress)
    _projection.pursuit(car,heading,maxf(0.001,_cum[-1]))
    _update_approach(rect)
    var start := point_at_progress(start_progress)
    var finish := point_at_progress(finish_progress)
    _map_face.start_fraction = start_progress
    _map_face.finish_fraction = finish_progress
    _map_face.start = _map_point(start,rect)
    _map_face.finish = _map_point(finish,rect)
    _map_face.start_direction = _projection.direction(start,_course_direction(start_progress))
    _map_face.finish_direction = _projection.direction(finish,_course_direction(finish_progress))
    _map_face.road.queue_redraw()
    _map_face.arrow.position = rect.get_center()+TrackProjection.CURSOR*_map_face.radius

func _course_direction(progress: float) -> Vector2:
    var direction := point_at_progress(progress+0.001)-point_at_progress(progress-0.001)
    return direction.normalized() if direction.length_squared() > 0.000001 else Vector2.UP

func _map_point(p: Vector2, rect: Rect2) -> Vector2:
    return rect.get_center()+_projection.project(p)*minf(rect.size.x,rect.size.y)*0.49

func _rebuild_outline(rect: Rect2) -> void:
    _outline_rect = rect
    _outline_closed = closed_loop
    _outline_sig = _signature()
    _outline_cache = track_points.duplicate()
    if closed_loop:
        _outline_cache.append(_outline_cache[0])

## Walk away from the current segment to the rim in each direction. Hairpins
## remain visible until the real road exits; an open endpoint can end inside.
func _update_approach(rect: Rect2) -> void:
    var count := track_points.size()
    var at := _projection.project(point_at_progress(track_progress))
    var segment := clampi(_cum.bsearch(clampf(track_progress,0,1)*_cum[-1],false)-1,0,count-1 if closed_loop else count-2)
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
        var end := _projection.project(_outline_cache[index])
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
    if _profile == "mobile" and _layout.portrait:
        _draw_portrait_chain(r,u)
        return
    if chain_alpha <= 0.01:
        return
    var banking := bank_progress > 0.001
    var live := drift_score > 0
    var tint: Color = PALETTE.GOLD if banking else (T.ACTION if live else T.MUTED)
    _draw_wide_chain(r,u,live,banking,tint)
    if banking:
        var bar := Rect2(r.position+r.size*Vector2(0.14,0.98),Vector2(r.size.x*0.72,maxf(u,r.size.y*0.02)))
        draw_rect(bar, Color(T.MUTED,0.55*chain_alpha))
        draw_rect(Rect2(bar.position, Vector2(bar.size.x*clampf(bank_progress,0,1),bar.size.y)), Color(tint,chain_alpha))

## The scorer owns the amount and lifetime of the confirmation, including forced banks.
func _portrait_bank_event() -> Dictionary:
    for i in range(score_events.size()-1,-1,-1):
        var event := score_events[i]
        var message := str(event.get("text",""))
        if message.begins_with("BANKED"):
            return event
        if message.ends_with("CHAIN LOST"):
            break
    return {}

func _draw_portrait_chain(r: Rect2, u: float) -> void:
    var row := Rect2(r.position,r.size*Vector2(1.0,0.51))
    var shadow := Vector2(0.6,1.25)*u
    if chain_alpha > 0.01:
        draw_texture_rect(DRIFT_BAND,row,false,Color(1,1,1,chain_alpha))
        _draw_portrait_score_row(row,u,shadow)
    var progress := clampf(bank_progress,0,1)
    var caption := "BANKING"
    var alpha := chain_alpha
    if progress <= 0.001:
        var bank := _portrait_bank_event()
        if bank.is_empty():
            return
        caption = str(bank.text)
        alpha = clampf(1.6-float(bank.get("age",0.0)),0,1)
        progress = 1.0
    var status := Rect2(r.position+r.size*Vector2(0,0.53),r.size*Vector2(1,0.26))
    var bank_colour := Color(T.REWARD,alpha)
    Paint.label(self,status,caption,status.size.y,bank_colour,HORIZONTAL_ALIGNMENT_CENTER,true,0,shadow)
    var bar := Rect2(r.position+r.size*Vector2(0.19,0.84),Vector2(r.size.x*0.62,maxf(2.5*u,r.size.y*0.025)))
    draw_rect(bar,Color(T.CARBON,0.45*alpha))
    draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,bar.size.y)),bank_colour)

func _draw_portrait_score_row(r: Rect2, u: float, shadow: Vector2) -> void:
    var points := T.group(_shown_chain)
    var multiplier := "×"+String.num(_shown_combo,2).rstrip("0").trim_suffix(".")
    var font: Font = T.FONT_BOLD
    var gap := 10.0*u
    var px := maxi(1,floori(r.size.y))
    const MULTIPLIER_SCALE := 0.74
    var combo_px := maxi(1,roundi(px*MULTIPLIER_SCALE))
    var width := font.get_string_size(points,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+font.get_string_size(multiplier,HORIZONTAL_ALIGNMENT_LEFT,-1,combo_px).x
    px = maxi(1,floori(px*minf(r.size.y/font.get_height(px),(r.size.x*0.92-gap)/maxf(1.0,width))))
    var number_w := font.get_string_size(points,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    combo_px = maxi(1,roundi(px*MULTIPLIER_SCALE))
    var combo_w := font.get_string_size(multiplier,HORIZONTAL_ALIGNMENT_LEFT,-1,combo_px).x
    var start := Vector2(r.get_center().x-(number_w+gap+combo_w)*0.5,r.get_center().y-font.get_height(px)*0.5+font.get_ascent(px))
    Paint.text_run(self,font,start,points,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(T.TEXT,chain_alpha),0,shadow)
    Paint.text_run(self,font,start+Vector2(number_w+gap,0),multiplier,HORIZONTAL_ALIGNMENT_LEFT,-1,combo_px,Color(T.ACTION,chain_alpha),0,shadow)

func _draw_wide_chain(r: Rect2, u: float, live: bool, banking: bool, tint: Color) -> void:
    var caption := ("BANKING" if banking else "DRIFT PTS") if live else "CHAIN ENDED"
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
    Paint.label(self,number,T.group(_shown_chain),number.size.y*1.05,Color(T.TEXT,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER,true,outline)
    _paint.panel(self,badge,u,chain_alpha)
    var lean := badge.size.y*0.18
    var multiplier := "×"+str(snappedf(_shown_combo,0.01))
    Paint.label(self,badge.grow_individual(-lean,0,-lean,0),multiplier,badge.size.y*0.87,
        Color(tint,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER)
    if live:
        var pending := roundi(_shown_chain * _shown_combo)
        var footer := Rect2(top+Vector2(0,h*0.74),Vector2(w,h*0.20))
        Paint.label(self,footer,"%s PTS TO BANK" % T.group(pending),footer.size.y,Color(T.TEXT,chain_alpha),HORIZONTAL_ALIGNMENT_CENTER,true,outline)

## Banked points travel from the COMBO box into the BANKED SCORE.
func _draw_flights(m: Dictionary, u: float) -> void:
    if _flights.is_empty():
        return
    var cluster: Rect2 = m.score
    var portrait: bool = _profile == "mobile" and m.portrait
    var from := cluster.position+cluster.size*Vector2(0.88,0.28) if portrait else cluster.get_center()
    var st: Rect2 = m["total"]
    var to: Vector2 = Vector2(st.end.x-st.size.x*0.35,st.position.y+st.size.y*0.35)
    var hh: float = Rect2(m["header"]).size.y
    for f in _flights:
        var t: float = float(f["t"])
        var e: float = 1.0-pow(1.0-t,3.0)
        var p: Vector2 = from.lerp(to,e)+Vector2(0,-sin(t*PI)*hh*0.25)
        var col: Color = T.REWARD if portrait else STYLE.GOLD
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
    # Portrait and desktop layouts keep their original event band as the instruments move.
    var hi: float = Vector2(m["gauge_centre"]).y-float(m["gauge_radius"])-minf(s.x,s.y)*0.02
    if m.has("callout_limit"):
        hi = float(m["callout_limit"])
    # Owner: about 20% higher on screen than just above the roof.
    var y: float = (car_screen.y-minf(s.x,s.y)*0.13)*0.80
    y = clampf(y,lo,maxf(lo,hi))
    return Vector2(s.x*0.5,y)

## Issue #66: a callout's colour is fixed by its MEANING (red penalty, gold banked, violet technical bonus, white info)
## and never follows the player's HUD accent. See scoring_palette.gd.
func callout_color(event: Dictionary) -> Color:
    return PALETTE.color_for(event)

const CALLOUT_OUTLINE_ALPHA := 0.96

func _draw_callouts(anchor: Vector2, s: Vector2, u: float) -> void:
    var size: float = minf(s.x,s.y)*0.062
    if STYLE.platform_profile() != "mobile":
        size = clampf(size,19.0,30.0)
    var y: float = anchor.y
    # Newest nearest the car, at most three stacked upwards.
    for k in range(score_events.size()-1,maxi(-1,score_events.size()-4),-1):
        var e: Dictionary = score_events[k]
        # Portrait gives the scorer's bank event its own row beside the combo.
        if _profile == "mobile" and _layout.portrait and str(e.get("text","")).begins_with("BANKED"):
            continue
        var age: float = float(e.get("age",0.0))
        var alpha: float = clampf(1.6-age,0.0,1.0)
        var pop: float = 1.0+0.25*clampf(1.0-age*6.0,0.0,1.0)
        var txt: String = str(e.get("text",""))
        var col: Color = callout_color(e)
        col.a = alpha
        var px: float = size*pop
        var pos := Vector2(0.0,y-age*18.0*u)
        # The pre-UX two-unit shadow stays readable at fractional viewport scales.
        var outline := Color(0,0,0,CALLOUT_OUTLINE_ALPHA*alpha)
        for offset: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
            draw_string(STYLE.BOLD,pos+offset*2.0*u,txt,HORIZONTAL_ALIGNMENT_CENTER,s.x,int(px),outline)
        draw_string(STYLE.BOLD,pos,txt,HORIZONTAL_ALIGNMENT_CENTER,s.x,int(px),col)
        y -= size*1.35

# ----------------------------------------------------------- speedometer

const GAUGE_MAX_KMH: float = 200.0
const GAUGE_START: float = Dial.START      # 135 degrees (bottom-left)
const GAUGE_SWEEP: float = Dial.SWEEP       # 270 degree dial

# --------------------------------------------------------------- helpers

func _score_string(value: int) -> String:
    return T.group(value)

func _time_string(seconds: float) -> String:
    return STYLE.time_string(seconds)
