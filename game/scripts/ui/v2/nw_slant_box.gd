@tool
extends StyleBox
class_name NWSlantBox
## UI/UX 2.0 angled face (owner polish 2026-12-01): a slanted parallelogram ("slant") or a chamfered panel ("chamfer")
## with an automotive vertical gradient, a top sheen, an optional heavier lower lip, an anti-aliased edge and a
## restrained outer glow. Unlike StyleBoxFlat.skew (which shears the box OUTSIDE its rect, where a ScrollContainer or the
## window edge cuts it off), EVERYTHING here is drawn inside the control's own rect: the face is inset by `inset` and the
## glow / focus ring live in that inset. The hit rectangle stays the plain Control rect.
##   face_rect(rect)  -> the face's bounding box;   points(rect) -> the face polygon (tests / custom drawing).

enum Shape { SLANT, CHAMFER }

@export var shape: int = Shape.SLANT
## Face gradient (top -> middle -> bottom). draw_face = false draws only the edge (focus ring).
@export var fill_top: Color = Color("#2A2F3C")
@export var fill_mid: Color = Color("#222633")
@export var fill_bottom: Color = Color("#1A1D27")
@export var draw_face: bool = true
@export var edge: Color = Color("#606879")
@export var edge_w: float = 1.0
@export var dash_length: float = 0.0
@export var dash_gap: float = 0.0
@export var face_art: Texture2D
@export var art_strength: float = 0.0
@export var corner_radius: float = 0.0
## Heavier lower lip (the old 3-unit bottom border of the action buttons), drawn in `lip` colour.
@export var lip: Color = Color(0, 0, 0, 0)
@export var lip_w: float = 0.0
## Thin light line under the top edge (gloss of the paint).
@export var sheen: Color = Color(1, 1, 1, 0.0)
@export var sheen_w: float = 1.0
## Outer glow, drawn in `glow_w` px of the inset (never beyond the rect).
@export var glow: Color = Color(0, 0, 0, 0)
@export var glow_w: float = 0.0
## Horizontal run of a slanted side per pixel of face height (tan of the lean; 0.32 ~ 18 degrees).
@export var slant: float = 0.3
## Upper bound of the slant run in px (tall tiles keep a consistent angle without eating their width).
@export var slant_max: float = 48.0
@export var vertical_right_edge := false
## Chamfer size in px (CHAMFER shape: top-left and bottom-right corners cut).
@export var cut: float = 12.0
## Space between the control rect and the face (holds glow, focus ring, edge half-width).
@export var inset: float = 3.0
@export var vertical_inset: float = -1.0

func face_rect(rect: Rect2) -> Rect2:
    var y: float = inset if vertical_inset < 0.0 else vertical_inset
    return rect.grow_individual(-inset, -y, -inset, -y)

func run(r: Rect2) -> float:
    if shape != Shape.SLANT:
        return 0.0
    return minf(minf(slant * r.size.y, slant_max), r.size.x * 0.28)

## Face polygon (clockwise from the top-left).
func points(rect: Rect2) -> PackedVector2Array:
    var r: Rect2 = face_rect(rect)
    if shape == Shape.CHAMFER:
        var c: float = minf(cut, minf(r.size.x, r.size.y) * 0.4)
        return PackedVector2Array([Vector2(r.position.x + c, r.position.y), Vector2(r.end.x, r.position.y),
            Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x, r.end.y),
            Vector2(r.position.x, r.position.y + c)])
    var dx: float = run(r)
    return PackedVector2Array([Vector2(r.position.x + dx, r.position.y), Vector2(r.end.x, r.position.y),
        Vector2(r.end.x if vertical_right_edge else r.end.x - dx, r.end.y), Vector2(r.position.x, r.end.y)])

## Left / right x of the face at height y (SLANT; CHAMFER returns the straight sides).
func _xl(r: Rect2, dx: float, y: float) -> float:
    return r.position.x + dx * (1.0 - clampf((y - r.position.y) / maxf(r.size.y, 0.001), 0.0, 1.0))

func _xr(r: Rect2, dx: float, y: float) -> float:
    if vertical_right_edge:
        return r.end.x
    return r.end.x - dx * clampf((y - r.position.y) / maxf(r.size.y, 0.001), 0.0, 1.0)

static func rounded_polygon(quad: PackedVector2Array, radius: float) -> PackedVector2Array:
    var inset_outline := Geometry2D.offset_polygon(quad, -radius, Geometry2D.JOIN_MITER)
    if inset_outline.is_empty():
        return quad
    var rounded := Geometry2D.offset_polygon(inset_outline[0], radius, Geometry2D.JOIN_ROUND)
    return rounded[0] if not rounded.is_empty() else quad

func _draw_face_art(ci: RID, quad: PackedVector2Array, outline: PackedVector2Array, face: Rect2) -> void:
    # Fade the vignette in behind the caption, with UVs cropped to the wide face.
    const ART_START := 0.33
    var aspect: float = face.size.x * (1.0 - ART_START) / face.size.y
    var source: Vector2 = face_art.get_size()
    var height: float = minf(source.x / source.y / aspect, 1.0)
    var top: float = (1.0 - height) * 0.54
    var art_quad := PackedVector2Array([quad[0].lerp(quad[1], ART_START), quad[1],
        quad[2], quad[3].lerp(quad[2], ART_START)])
    var regions := Geometry2D.intersect_polygons(art_quad, outline)
    if regions.is_empty():
        return
    var art_points := regions[0]
    var uvs := PackedVector2Array()
    var shades := PackedColorArray()
    var dx: float = run(face)
    for point in art_points:
        var y: float = clampf((point.y - face.position.y) / face.size.y, 0.0, 1.0)
        var left: float = _xl(face, dx, point.y)
        var x: float = (point.x - left) / maxf(1.0, _xr(face, dx, point.y) - left)
        var fade: float = clampf((x - ART_START) / (1.0 - ART_START), 0.0, 1.0)
        uvs.append(Vector2(fade, top + height * y))
        shades.append(Color(0.77, 0.77, 0.83, art_strength * fade))
    RenderingServer.canvas_item_add_polygon(ci, art_points, shades, uvs, face_art.get_rid())

func _draw(ci: RID, rect: Rect2) -> void:
    var r: Rect2 = face_rect(rect)
    if r.size.x < 2.0 or r.size.y < 2.0:
        return
    var rs := RenderingServer
    var quad: PackedVector2Array = points(rect)
    var radius: float = minf(corner_radius, r.size.y * 0.22)
    var pts: PackedVector2Array = rounded_polygon(quad, radius) if radius > 0.0 else quad
    var dx: float = run(r)
    # restrained glow: a few translucent rings, outermost first, all inside the inset
    if glow.a > 0.0 and glow_w > 0.5:
        var rings: int = 4
        for i in range(rings, 0, -1):
            var d: float = minf(glow_w, inset) * float(i) / float(rings)
            var grown: Array = Geometry2D.offset_polygon(pts, d, Geometry2D.JOIN_ROUND)
            if grown.is_empty():
                continue
            var a: float = glow.a * (1.0 - float(i - 1) / float(rings)) * 0.42
            rs.canvas_item_add_polygon(ci, grown[0], PackedColorArray([Color(glow, a)]))
    if draw_face:
        if shape == Shape.SLANT and radius <= 0.0:
            var ym: float = r.position.y + r.size.y * 0.5
            var top := PackedVector2Array([pts[0], pts[1], Vector2(_xr(r, dx, ym), ym), Vector2(_xl(r, dx, ym), ym)])
            var bottom := PackedVector2Array([Vector2(_xl(r, dx, ym), ym), Vector2(_xr(r, dx, ym), ym), pts[2], pts[3]])
            rs.canvas_item_add_polygon(ci, top, PackedColorArray([fill_top, fill_top, fill_mid, fill_mid]))
            rs.canvas_item_add_polygon(ci, bottom, PackedColorArray([fill_mid, fill_mid, fill_bottom, fill_bottom]))
        else:
            var cols := PackedColorArray()
            for p in pts:
                var t: float = clampf((p.y - r.position.y) / r.size.y, 0.0, 1.0)
                cols.append(fill_top.lerp(fill_mid, t * 2.0) if t < 0.5 else fill_mid.lerp(fill_bottom, (t - 0.5) * 2.0))
            rs.canvas_item_add_polygon(ci, pts, cols)
        if face_art != null and art_strength > 0.0 and shape == Shape.SLANT:
            _draw_face_art(ci, quad, pts, r)
        if lip.a > 0.0 and lip_w > 0.5 and shape == Shape.SLANT and radius <= 0.0:
            var y0: float = r.end.y - lip_w
            rs.canvas_item_add_polygon(ci, PackedVector2Array([Vector2(_xl(r, dx, y0), y0), Vector2(_xr(r, dx, y0), y0),
                pts[2], pts[3]]), PackedColorArray([lip]))
        if sheen.a > 0.0:
            var ys: float = r.position.y + maxf(edge_w, 1.0) + sheen_w * 0.5
            var x0: float = (_xl(r, dx, ys) if shape == Shape.SLANT else r.position.x + cut * 0.6) + edge_w + 2.0 + radius
            var x1: float = (_xr(r, dx, ys) if shape == Shape.SLANT else r.end.x) - edge_w - 2.0 - radius
            if x1 > x0:
                rs.canvas_item_add_line(ci, Vector2(x0, ys), Vector2(x1, ys), sheen, sheen_w, true)
    var line_col: Color = edge
    var line_w: float = edge_w
    if line_col.a <= 0.0 and draw_face:
        # no visible edge: a hairline in the face colour still anti-aliases the slanted sides
        line_col = Color(fill_mid, fill_mid.a * 0.9)
        line_w = 1.0
    if line_col.a > 0.0 and line_w > 0.0:
        var loop := pts.duplicate()
        loop.append(pts[0])
        if dash_length > 0.0:
            var segments := PackedVector2Array()
            var phase := 0.0
            var period := dash_length + dash_gap
            for i in range(loop.size() - 1):
                var length := loop[i].distance_to(loop[i + 1])
                var direction := loop[i].direction_to(loop[i + 1])
                var start := -phase
                while start < length:
                    var from := maxf(start, 0.0)
                    var to := minf(start + dash_length, length)
                    if to > from:
                        segments.append(loop[i] + direction * from)
                        segments.append(loop[i] + direction * to)
                    start += period
                phase = fposmod(phase + length, period)
            rs.canvas_item_add_multiline(ci, segments, PackedColorArray([line_col]), line_w, true)
        else:
            rs.canvas_item_add_polyline(ci, loop, PackedColorArray([line_col]), line_w, true)
