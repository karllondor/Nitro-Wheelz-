extends Node3D
## Static render batches by light receiver, collision batches by structure.
## All road, underside and barrier faces come from the resolver's miter rails.
const Route = preload("layered_route.gd")
const Adapter = preload("track_adapter.gd")
const Field = preload("res://scripts/world/terrain/terrain_field.gd")
const UPPER := 2
const LOWER := 4
const COMMON := 1
const SOIL := Color("#64724b")
const ROCK := Color("#7b7969")
const CONCRETE := Color("#b6aea0")
const ROAD := Color("#454b50")
const BORE_HEIGHT := Route.BORE_HEIGHT
var _visual := {}
var _physics := {}
var _solids := {}
var _caster := false
var _layer := COMMON
enum SnowBatch { SCENERY, ROAD, DECK, ROOF, PAINT }
var winter := false
var _snow_batch := SnowBatch.SCENERY
var _part := ""

func build(route: Route, structures := true) -> void:
    for s in route.spans:
        _layer = receiver(s.layer)
        _caster = structures and s.kind == "bridge"
        _part = "Road"
        _snow_batch = SnowBatch.DECK if s.kind == "bridge" and structures else SnowBatch.ROAD
        _quad(s.l0, s.r0, s.r1, s.l1, ROAD, Vector3.UP)
        _caster = false
        _snow_batch = SnowBatch.PAINT
        # Edge stripes stay on the actual strip planes (same diagonal).
        for offset in [-route.half_width + 0.32, route.half_width - 0.32]:
            _stripe(route, s, offset, 0.11, Color("#d8cfaf"))
        _snow_batch = SnowBatch.SCENERY
        if not structures:
            continue
        _caster = true
        if s.kind == "bridge":
            _bridge(s)
        if s.id in ["west-abutment", "east-abutment"]:
            _part = "Abutments"
            _prism(Vector3(s.l0.x, 1.7, s.l0.z), Vector3(s.l1.x, 1.7, s.l1.z),
                s.r0 - s.l0, s.a.y - 1.72, CONCRETE.darkened(0.2))
        if s.kind == "tunnel":
            _bore(s)
        elif s.kind == "bridge" or s.id in ["west-abutment", "east-abutment", "east-descent", "west-rise"]:
            for right in [false, true]:
                var a: Vector3 = s.r0 if right else s.l0
                var b: Vector3 = s.r1 if right else s.l1
                _part = "Barrier"
                _prism(a, b, s.side * (0.34 if right else -0.34), 0.475, CONCRETE)  # half height (owner 2026-12-11)
    _caster = false
    _terrain()
    _finish()

static func receiver(layer_id: String) -> int:
    match layer_id:
        "upper": return UPPER
        "lower": return LOWER
        _: return COMMON

func _stripe(route: Route, s: Dictionary, offset: float, width: float, color: Color) -> void:
    _part = ""
    # Split at the diagonal so the paint follows the same sloped triangles.
    var left := offset - width * 0.5
    var right := offset + width * 0.5
    var stops := [0.0, 0.5 - right / (2 * route.half_width), 0.5 - left / (2 * route.half_width), 1.0]
    for i in range(stops.size() - 1):
        var up := Vector3.UP * 0.014
        var a: Vector3 = route.frame(s.id, stops[i], left).position + up
        var b: Vector3 = route.frame(s.id, stops[i], right).position + up
        var c: Vector3 = route.frame(s.id, stops[i + 1], right).position + up
        var d: Vector3 = route.frame(s.id, stops[i + 1], left).position + up
        _quad(a, b, c, d, color, Vector3.UP)

func _bridge(s: Dictionary) -> void:
    var down := Vector3.DOWN * Route.DECK_DEPTH
    _part = "Deck underside"
    _solid([s.l0, s.r0, s.r1, s.l1, s.l0+down, s.r0+down, s.r1+down, s.l1+down])
    _part = ""
    _layer = LOWER
    _quad(s.l0 + down, s.r0 + down, s.r1 + down, s.l1 + down, CONCRETE, Vector3.DOWN)
    _quad(s.l0, s.l1, s.l1 + down, s.l0 + down, CONCRETE, -s.side)
    _quad(s.r0, s.r1, s.r1 + down, s.r0 + down, CONCRETE, s.side)
    for t in [0.17, 0.83]:
        var p: Vector3 = s.a.lerp(s.b, t) + down
        _part = "Supports"
        for side in [-1, 1]:
            var foot: Vector3 = p + s.side * side * 4.0
            foot.y = 1.65
            _box(foot + Vector3.UP * (p.y - foot.y) * 0.5,
                Vector3(1.5, p.y - foot.y, 1.4), CONCRETE.darkened(0.18))
    _layer = UPPER

func _bore(s: Dictionary) -> void:
    var outer: Vector3 = s.side * 0.8
    var up := Vector3.UP * BORE_HEIGHT
    _part = "Tunnel walls"
    _prism(s.l0, s.l1, -outer, BORE_HEIGHT, CONCRETE.darkened(0.25))
    _prism(s.r0, s.r1, outer, BORE_HEIGHT, CONCRETE.darkened(0.25))
    _snow_batch = SnowBatch.ROOF
    _part = "Tunnel roof"
    _prism(s.l0 + up - outer, s.l1 + up - outer, s.r0 - s.l0 + outer * 2, Route.ROOF_DEPTH, ROCK)
    _snow_batch = SnowBatch.SCENERY
    _part = ""
    for edge in [[s.l0, s.l1, s.side], [s.r0, s.r1, -s.side]]:
        var face: Vector3 = edge[2]
        var stripe: Vector3 = face * 0.015 + Vector3.UP * 1.05
        _quad(edge[0] + stripe, edge[1] + stripe, edge[1] + stripe + Vector3.UP * 0.08,
            edge[0] + stripe + Vector3.UP * 0.08, Color("#ce9b53"), face)
    # Portals frame a clear opening, with retaining wings into the hillside.
    var tangent: Vector3 = (s.b - s.a).normalized()
    for end in [0, 1]:
        var center: Vector3 = s.a if end == 0 else s.b
        var outward := tangent * (-1 if end == 0 else 1)
        _part = "Portals"
        for side in [-1, 1]:
            var jamb: Vector3 = center + s.side * side * 5.53
            _prism(jamb, jamb + outward * 1.15, s.side * side * 1.2, BORE_HEIGHT, CONCRETE)
            var wing: Vector3 = jamb + s.side * side * 1.2
            _prism(wing, wing + outward * 3 + s.side * side * 3, s.side * side * 0.5, 3.6, ROCK)
        _prism(center - s.side * 6.73 + up, center - s.side * 6.73 + outward * 1.15 + up,
            s.side * 13.46, 1.0, CONCRETE)
    # A solid, continuous terrain cap abuts the portal roof. Portal faces fill
    # the bank above/outside the opening only. No heightfield crosses the bore.
    _layer = LOWER
    var sections := [[-23.0, -0.35], [-11.0, 5.6], [-6.3, 6.0], [0.0, 7.9],
        [6.3, 6.0], [11.0, 5.6], [23.0, -0.35]]
    for i in sections.size() - 1:
        var start := Vector3(sections[i][0], sections[i][1], 0)
        var end := Vector3(sections[i + 1][0], sections[i + 1][1], 0)
        var base := BORE_HEIGHT + Route.ROOF_DEPTH if i in [2, 3] else -0.35
        var foot_start := Vector3(start.x, base, 0)
        var foot_end := Vector3(end.x, base, 0)
        _part = "Tunnel hill"
        _solid([s.a+start, s.b+start, s.a+end, s.b+end,
            s.a+foot_start, s.b+foot_start, s.a+foot_end, s.b+foot_end])
        _part = ""
        _quad(s.a + start, s.a + end, s.b + end, s.b + start, SOIL, Vector3.UP)
        for k in [0, 1]:
            var p: Vector3 = s.a if k == 0 else s.b
            _quad(p + start, p + end, p + Vector3(end.x, base, 0),
                p + Vector3(start.x, base, 0), ROCK, tangent * (-1 if k == 0 else 1))
    _layer = LOWER
    # Inset reflective service bands and lit ceiling fixtures, shared light
    # receiver with the lower road. Actual headlights are attached to the car.
    _part = ""
    for t in [0.15, 0.5, 0.85]:
        var p: Vector3 = s.a.lerp(s.b, t) + Vector3.UP * (BORE_HEIGHT - 0.09)
        _box(p, Vector3(1.6, 0.12, 0.36), Color("#fff3ca"))
        var lamp := OmniLight3D.new()
        lamp.position = p + Vector3.DOWN * 0.3
        lamp.light_color = Color("#ffdfaf")
        lamp.light_energy = 0.75
        lamp.omni_range = 10
        lamp.light_cull_mask = LOWER
        add_child(lamp)

func _terrain() -> void:
    var field := Field.new("jp_sakura", 53)
    var base := field.raw_height(0, 0)
    _layer = COMMON
    _part = "Terrain"
    var grid := {}
    for x in range(-220, 221, 5):
        for z in range(-175, 176, 5):
            var rim := smoothstep(0, 40, maxf(absf(x) - 135, absf(z) - 110))
            var relief := clampf((field.raw_height(x, z) - base) * 0.6, -12, 35)
            var h := 1.76 + rim * (relief + 10)
            # Sloped earth benches support both approaches up to the abutments.
            if absf(x) >= 22:
                var rise := clampf((102.0 - x) / 70.0 if x > 0 else (x + 98.0) / 66.0, 0, 1)
                var end_fade := smoothstep(20, 30, absf(x))
                h += 8.85 * rise * end_fade * (1.0 - smoothstep(4, 19, absf(z)))
            var p := Vector3(x, h, z)
            grid[Vector2i(x, z)] = p
            if x > -220 and z > -175:
                _layer = LOWER if absi(x) <= 60 and absi(z) <= 45 else COMMON
                var shade := 0.04 * sin(x * 0.06) * cos(z * 0.09)
                _quad(grid[Vector2i(x-5, z-5)], grid[Vector2i(x, z-5)], p,
                    grid[Vector2i(x-5, z)], SOIL.lightened(maxf(0, shade)), Vector3.UP)

func _prism(a: Vector3, b: Vector3, w: Vector3, height: float, color: Color) -> void:
    var up := Vector3.UP * height
    var part := _part
    if not part.is_empty():
        _solid([a, b, b+w, a+w, a+up, b+up, b+w+up, a+w+up])
        _part = ""
    _quad(a, b, b + w, a + w, color, Vector3.DOWN)
    _quad(a + up, b + up, b + w + up, a + w + up, color, Vector3.UP)
    _quad(a, b, b + up, a + up, color, -w)
    _quad(a+w, b+w, b+w+up, a+w+up, color, w)
    _quad(a, a+w, a+w+up, a+up, color, a-b)
    _quad(b, b+w, b+w+up, b+up, color, b-a)
    _part = part

func _solid(points: PackedVector3Array) -> void:
    var shape := ConvexPolygonShape3D.new()
    shape.points = points
    if not _solids.has(_part):
        _solids[_part] = []
    _solids[_part].append(shape)

func _box(center: Vector3, size: Vector3, color: Color) -> void:
    var corner := center - size * 0.5
    _prism(corner, corner + Vector3.BACK * size.z, Vector3.RIGHT * size.x, size.y, color)

## The b-d diagonal is also the resolver's r0-l1 diagonal.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, outward: Vector3) -> void:
    _triangle(a, b, d, color, outward)
    _triangle(b, c, d, color, outward)

func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color, outward: Vector3) -> void:
    var normal := (c - a).cross(b - a)
    if normal.length_squared() < 0.000001:
        return
    if normal.dot(outward) < 0:
        var swap := b
        b = c
        c = swap
        normal = -normal
    var key := Vector3i(_layer, int(_caster), _snow_batch if winter else SnowBatch.SCENERY)
    if not _visual.has(key):
        var batch := SurfaceTool.new()
        batch.begin(Mesh.PRIMITIVE_TRIANGLES)
        _visual[key] = batch
    var batch: SurfaceTool = _visual[key]
    batch.set_color(color)
    batch.set_normal(normal.normalized())
    for point in [a, b, c]:
        batch.add_vertex(point)
    if not _part.is_empty():
        if not _physics.has(_part):
            _physics[_part] = PackedVector3Array()
        _physics[_part].append(a)
        _physics[_part].append(b)
        _physics[_part].append(c)

func _finish() -> void:
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.vertex_color_is_srgb = true
    material.roughness = 0.93
    for key in _visual:
        var mesh := MeshInstance3D.new()
        mesh.mesh = _visual[key].commit()
        mesh.layers = key.x
        mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if key.y else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        mesh.material_override = material
        if key.z in [SnowBatch.ROAD, SnowBatch.DECK]:
            mesh.set_meta("snow_pavement", true)
        if key.z in [SnowBatch.ROOF, SnowBatch.DECK]:
            mesh.set_meta("snow_shelter", true)
        if key.z == SnowBatch.PAINT:
            mesh.set_meta("winter_keep_paint", true)
        add_child(mesh)
    for part in _physics.keys() + _solids.keys():
        var body := StaticBody3D.new()
        body.name = part
        body.collision_layer = Adapter.SOLID_MASK
        if part == "Road":
            body.collision_layer = Adapter.FLOOR_MASK
        elif part == "Terrain" or part == "Tunnel hill":
            body.collision_layer = Adapter.TERRAIN_MASK
        body.collision_mask = 0
        var shapes: Array = _solids.get(part, [])
        if _physics.has(part):
            var triangles := ConcavePolygonShape3D.new()
            triangles.backface_collision = true
            triangles.set_faces(_physics[part])
            shapes.append(triangles)
        for shape in shapes:
            var collision := CollisionShape3D.new()
            collision.shape = shape
            body.add_child(collision)
        add_child(body)
    _visual.clear()
    _physics.clear()
    _solids.clear()
