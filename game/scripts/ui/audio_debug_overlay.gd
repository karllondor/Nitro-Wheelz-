extends Control
class_name NitroAudioDebugOverlay
## DEVELOPER > AUDIO DEBUG OVERLAY: live state of the sound synth (engine
## layout, rpm, gear, load, misfires, squeal, scrape, player mix) and, since
## v0.1.63, the audio lifecycle and performance counters: synthesis cost per
## block / per audio second, generator ring occupancy, underruns, how much of
## real time the audio driver is consuming, frame timing and render load, with a
## frame-time graph so frame spikes, renderer load and audio starvation can be
## read against each other (docs/dev/handoffs/v0163-task04-audio.md).
## A line that starts with "!" is a problem and is drawn red.
## Off by default; never part of the player HUD.
const STYLE = preload("res://scripts/ui/hud_style.gd")
const DEV = preload("res://scripts/dev_settings.gd")   # user://nitro_dev.cfg
const PERF = preload("res://scripts/audio/audio_perf.gd")
const REDRAW_S: float = 0.1       # 10 Hz: the overlay must not become the load it measures
const GRAPH_MS: float = 66.0      # top of the frame-time graph
var audio: Node
var _since: float = 1.0

static func enabled() -> bool:
    return bool(DEV.get_value("developer","audio_debug",false))

static func set_enabled(on: bool) -> void:
    DEV.set_value("developer","audio_debug",on)

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
    _since += delta
    if _since >= REDRAW_S:
        _since = 0.0
        queue_redraw()

func _draw() -> void:
    if audio == null or not audio.has_method("debug_lines"):
        return
    var s: Vector2 = get_viewport_rect().size
    var lines: PackedStringArray = audio.debug_lines()
    var size: int = int(clampf(minf(s.x,s.y)/46.0,11.0,24.0))
    # Shrink the text until the longest line fits the box (phones in portrait).
    var longest: String = ""
    for l in lines:
        if l.length() > longest.length():
            longest = l
    var avail: float = s.x*0.96-16.0
    while size > 8 and STYLE.SEMI.get_string_size(longest,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > avail:
        size -= 1
    var lh: float = float(size)*1.25
    var graph_h: float = lh*3.0 if _has_perf() else 0.0
    var box := Rect2(s.x*0.02,s.y*0.12,s.x*0.96,lh*float(lines.size())+lh*0.6+graph_h)
    draw_rect(box,Color(0,0,0,0.78))
    draw_rect(box,Color(STYLE.PINK.r,STYLE.PINK.g,STYLE.PINK.b,0.8),false,2.0)
    for i in range(lines.size()):
        var line: String = lines[i]
        var col: Color = STYLE.PINK_SOFT if i == 0 else Color(0.85,0.87,0.92)
        if line.begins_with("!"):
            line = line.substr(1)
            col = Color(1.0,0.38,0.34)
        draw_string(STYLE.SEMI,Vector2(box.position.x+8.0,box.position.y+lh*(float(i)+1.0)),line,
            HORIZONTAL_ALIGNMENT_LEFT,box.size.x-16.0,size,col)
    if graph_h > 0.0:
        _draw_frame_graph(Rect2(box.position.x+8.0,box.position.y+lh*float(lines.size())+lh*0.5,box.size.x-16.0,graph_h-lh*0.3),size)

func _has_perf() -> bool:
    return audio != null and audio.get("perf") != null and audio.get("state") == 1

## Frame time per frame (bars), against the 60 / 30 fps lines and, where the
## audio driver is measured, the length of audio it takes per frame: a bar above
## that line is a gap in the output.
func _draw_frame_graph(r: Rect2, size: int) -> void:
    var perf: Object = audio.get("perf")
    var hist: PackedFloat32Array = perf.call("frame_history",int(r.size.x/3.0))
    draw_rect(r,Color(1,1,1,0.06))
    if hist.is_empty():
        return
    var bw: float = r.size.x/float(maxi(hist.size(),1))
    for i in range(hist.size()):
        var ms: float = hist[i]
        var h: float = clampf(ms/GRAPH_MS,0.0,1.0)*r.size.y
        var col := Color(0.4,0.85,0.5)
        if ms > PERF.VERY_SLOW_FRAME_MS:
            col = Color(1.0,0.3,0.28)
        elif ms > PERF.SLOW_FRAME_MS:
            col = Color(1.0,0.7,0.25)
        draw_rect(Rect2(r.position.x+bw*float(i),r.end.y-h,maxf(bw-1.0,1.0),h),col)
    for mark in [16.7,33.3]:
        var y: float = r.end.y-float(mark)/GRAPH_MS*r.size.y
        draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),Color(1,1,1,0.25),1.0)
        draw_string(STYLE.SEMI,Vector2(r.end.x-size*3.2,y-2.0),"%d fps" % int(round(1000.0/float(mark))),HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(size-3,8),Color(1,1,1,0.5))
    var q: float = float(perf.call("driver_quantum_ms"))
    if q > 1.0:
        var yq: float = r.end.y-minf(q,GRAPH_MS)/GRAPH_MS*r.size.y
        draw_line(Vector2(r.position.x,yq),Vector2(r.end.x,yq),Color(0.35,0.7,1.0,0.9),2.0)
