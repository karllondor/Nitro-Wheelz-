extends Control
class_name NWTrackMap
## Track outline from the COMPILED geometry (NWData.track_geometry = track_dna.read_track, the race's own compile):
## closed circuits draw a closed loop; open routes never get the false closing segment (issue #18), with a start dot and
## a finish flag dot. Cached points, redrawn only on resize / change.
const T = preload("res://scripts/ui/v2/nw_tokens.gd")
const DATA = preload("res://scripts/ui/v2/nw_data.gd")

var path: String = ""
var line_colour: Color = T.TEXT
var line_width: float = 3.0
var _pts: PackedVector2Array = PackedVector2Array()
var _closed: bool = true

func _init(track_path: String = "", width: float = 3.0, colour: Color = T.TEXT) -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    line_width = width
    line_colour = colour
    set_track(track_path)

func _ready() -> void:
    resized.connect(queue_redraw)

func set_track(track_path: String) -> void:
    path = track_path
    var g: Dictionary = DATA.track_geometry(track_path)
    _pts = g.points if bool(g.ok) else PackedVector2Array()
    _closed = bool(g.closed)
    queue_redraw()

func has_shape() -> bool:
    return _pts.size() >= 2

func is_closed() -> bool:
    return _closed

func _draw() -> void:
    if _pts.size() < 2:
        return
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    for p in _pts:
        lo = lo.min(p)
        hi = hi.max(p)
    var ext: Vector2 = (hi - lo).max(Vector2(1.0, 1.0))
    var pad: float = line_width * 3.0
    var box: Vector2 = (size - Vector2(pad, pad) * 2.0).max(Vector2(4.0, 4.0))
    var k: float = minf(box.x / ext.x, box.y / ext.y)
    var off: Vector2 = (size - ext * k) * 0.5
    var out := PackedVector2Array()
    for p2 in _pts:
        out.append(off + (p2 - lo) * k)
    if _closed:
        out.append(out[0])
    # the soft brand halo is a plain (non-antialiased) wide line: half the geometry of an AA polyline
    draw_polyline(out, Color(T.BRAND, 0.45), line_width * 2.6, false)
    draw_polyline(out, line_colour, line_width, true)
    draw_circle(out[0], line_width * 1.9, T.ACTION)
    if not _closed:
        draw_circle(out[out.size() - 1], line_width * 1.6, T.TEXT)
