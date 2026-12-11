extends Node3D
## Explicit side modes per segment/layer. Physics bodies serve 3D collision
## and camera queries. Planar driving can query blocks() and report its chosen
## contact through apply_impact() without changing its collision response.

const RoadSegment = preload("../road_markings/road_surface_segment.gd")
const FragmentPool = preload("barrier_fragment_pool.gd")

enum Mode { NONE, METAL, CONCRETE, BREAKABLE }
const LEFT := -1
const RIGHT := 1
const FACE_OUTSET := 0.10
const BREAK_SPEED := 8.0
const MODES := {"none": Mode.NONE, "metal": Mode.METAL,
    "concrete": Mode.CONCRETE, "breakable": Mode.BREAKABLE}

## Width/height profiles measured from the existing wall face. Metal posts
## are batched with their beam. The beam itself is the continuous collider.
## Owner 2026-12-11: every barrier is half as high as before (heights halved, widths kept).
const RAIL := [Vector2(0.0, 0.24), Vector2(0.14, 0.24), Vector2(0.20, 0.28),
    Vector2(0.20, 0.375), Vector2(0.14, 0.415), Vector2(0.0, 0.415),
    Vector2(0.04, 0.325)]
const CONCRETE := [Vector2(0.0, -0.02), Vector2(0.58, -0.02), Vector2(0.58, 0.105),
    Vector2(0.37, 0.31), Vector2(0.31, 0.405), Vector2(0.05, 0.405), Vector2(0.0, 0.37)]
const BREAK_CORE := [Vector2(0.0, -0.02), Vector2(0.48, -0.02), Vector2(0.48, 0.18),
    Vector2(0.41, 0.18), Vector2(0.41, 0.375), Vector2(0.0, 0.375)]

@export_flags_3d_physics var barrier_collision_layer: int = 1

class BreakablePanel:
    var body: StaticBody3D
    var render_mesh: ArrayMesh
    var center: Vector3
    var outward: Vector3
    var destroyed := false


class BreakableRun:
    var panels: Array[BreakablePanel] = []
    var view: MeshInstance3D
    var broken_count := 0
    var refresh_pending := false


class Segment:
    var road: RoadSegment
    var modes: Vector2i
    var left_run: BreakableRun
    var right_run: BreakableRun


var _segments: Dictionary = {}
var _broken_runs: Array[BreakableRun] = []
var _pool: FragmentPool
var _material: StandardMaterial3D


## Optional track extension. A false result leaves the legacy segment path
## active. Both sides are required before a segment takes over collisions.
func add_configured_segment(road: RoadSegment, options: Variant) -> bool:
    if road == null or not options is Dictionary or options.get("version") != 1:
        return false
    var entries: Variant = options.get("segments")
    if not entries is Array:
        return false
    var matched: Dictionary = {}
    for entry in entries:
        if not entry is Dictionary or entry.get("id") != String(road.segment_id) \
                or entry.get("layer") != String(road.layer_id):
            continue
        if not matched.is_empty():
            return false
        matched = entry
    var left_mode: Variant = MODES.get(matched.get("left"))
    var right_mode: Variant = MODES.get(matched.get("right"))
    if left_mode == null or right_mode == null:
        return false
    return add_segment(road, left_mode, right_mode)


func add_segment(road: RoadSegment, left_mode: Mode, right_mode: Mode) -> bool:
    if road == null or not road.is_valid() or _find_segment(road.segment_id, road.layer_id) != null:
        return false
    if not Mode.values().has(left_mode) or not Mode.values().has(right_mode):
        return false
    var segment := Segment.new()
    segment.road = road
    segment.modes = Vector2i(left_mode, right_mode)
    if not _segments.has(road.segment_id):
        _segments[road.segment_id] = {}
    _segments[road.segment_id][road.layer_id] = segment
    segment.left_run = _build_side(road, LEFT, left_mode)
    segment.right_run = _build_side(road, RIGHT, right_mode)
    return true


func blocks(segment_id: StringName, layer_id: StringName, span: int, side: int) -> bool:
    var segment := _find_segment(segment_id, layer_id)
    if segment == null or span < 0 or span >= segment.road.arcs.size() - 1 or abs(side) != 1:
        return false
    var mode := segment.modes.x if side == LEFT else segment.modes.y
    if mode == Mode.BREAKABLE:
        return not _run_for(segment, side).panels[span].destroyed
    return mode != Mode.NONE


## The solver applies the current hit once, then reports its incoming normal
## speed here. Following contacts see an opening after a qualified impact.
func apply_impact(segment_id: StringName, layer_id: StringName, span: int, side: int,
        normal_speed: float) -> bool:
    if not is_finite(normal_speed) or normal_speed < BREAK_SPEED:
        return false
    var segment := _find_segment(segment_id, layer_id)
    if segment == null or span < 0 or span >= segment.road.arcs.size() - 1 or abs(side) != 1:
        return false
    var mode := segment.modes.x if side == LEFT else segment.modes.y
    if mode != Mode.BREAKABLE:
        return false
    var run := _run_for(segment, side)
    var panel := run.panels[span]
    if panel.destroyed:
        return false
    panel.destroyed = true
    panel.body.set_deferred("collision_layer", 0)
    if run.broken_count == 0:
        _broken_runs.append(run)
    run.broken_count += 1
    _schedule_refresh(run)
    _pool.burst(panel.center + Vector3.UP * 0.225, panel.outward, panel.center.y, normal_speed,
        hash([segment_id, layer_id, span, side]))
    return true


func reset_barriers() -> void:
    for run in _broken_runs:
        for panel in run.panels:
            if panel.destroyed:
                panel.destroyed = false
                panel.body.set_deferred("collision_layer", barrier_collision_layer)
        run.broken_count = 0
        _schedule_refresh(run)
    _broken_runs.clear()
    if _pool != null:
        _pool.clear_fragments()


func fragment_count() -> int:
    return 0 if _pool == null else _pool.active_count()


func _find_segment(segment_id: StringName, layer_id: StringName) -> Segment:
    var layers: Dictionary = _segments.get(segment_id, {})
    return layers.get(layer_id)


func _run_for(segment: Segment, side: int) -> BreakableRun:
    return segment.left_run if side == LEFT else segment.right_run


func _build_side(road: RoadSegment, side: int, mode: Mode) -> BreakableRun:
    match mode:
        Mode.BREAKABLE:
            if _pool == null:
                _pool = FragmentPool.new()
                _pool.name = "Pooled barrier fragments"
                add_child(_pool)
            var run := BreakableRun.new()
            run.view = _add_mesh(null, "Breakable barrier run")
            for i in range(road.arcs.size() - 1):
                run.panels.append(_build_breakable(road, i, side))
            _refresh_run(run)
            return run
        Mode.METAL, Mode.CONCRETE:
            var visual := _surface()
            var collision := PackedVector3Array()
            var profile := RAIL if mode == Mode.METAL else CONCRETE
            var color := Color("#889699") if mode == Mode.METAL else Color("#aaa59a")
            var next_post := road.arcs[0] + 0.75
            for i in range(road.arcs.size() - 1):
                _extrude(visual, collision, road, i, side, profile, 0.0, 1.0, color,
                    i == 0, i == road.arcs.size() - 2)
                if mode == Mode.METAL:
                    while next_post < road.arcs[i + 1]:
                        var post_start := road.fraction_at(i, next_post)
                        var post_end := road.fraction_at(i, next_post + 0.17)
                        if post_end > post_start:
                            var post := [Vector2(0.12, -0.09), Vector2(0.29, -0.09),
                                Vector2(0.29, 0.345), Vector2(0.12, 0.345)]
                            _extrude(visual, PackedVector3Array(), road, i, side, post,
                                post_start, post_end, color.darkened(0.26), true, true)
                        next_post += 2.8
            var label := "Metal guardrail" if mode == Mode.METAL else "Concrete barrier"
            _add_mesh(visual, label)
            _add_body(collision, label + " collision")
    return null


func _schedule_refresh(run: BreakableRun) -> void:
    if not run.refresh_pending:
        run.refresh_pending = true
        _refresh_run.call_deferred(run)


## One breakable draw batch per side. Several impacts in one physics flush
## rebuild it once, retaining individually removable colliders.
func _refresh_run(run: BreakableRun) -> void:
    run.refresh_pending = false
    if run.broken_count == run.panels.size():
        run.view.mesh = null
        return
    var batch := _surface()
    for panel in run.panels:
        if not panel.destroyed:
            batch.append_from(panel.render_mesh, 0, Transform3D.IDENTITY)
    run.view.mesh = batch.commit()


func _build_breakable(road: RoadSegment, i: int, side: int) -> BreakablePanel:
    var visual := _surface()
    var collision := PackedVector3Array()
    var color := Color("#a89980")
    _extrude(null, collision, road, i, side, BREAK_CORE, 0.0, 1.0, color, true, true)
    var columns := clampi(roundi((road.arcs[i + 1] - road.arcs[i]) / 0.52), 1, 12)
    for row in 2:
        var bottom := float(row) * 0.195 - 0.02
        var top := bottom + 0.20
        var width := 0.48 if row == 0 else 0.41
        var block := [Vector2(0.0, bottom), Vector2(width, bottom),
            Vector2(width, top), Vector2(0.0, top)]
        for column in columns:
            var a := float(column) / columns
            var b := float(column + 1) / columns
            var shade := 0.06 * float((i + column * 2 + row) % 3)
            _extrude(visual, PackedVector3Array(), road, i, side, block, a, b,
                color.darkened(shade), column == 0, column == columns - 1)
    var panel := BreakablePanel.new()
    panel.body = _add_body(collision, "Breakable barrier collision")
    panel.body.set_meta("segment_id", road.segment_id)
    panel.body.set_meta("layer_id", road.layer_id)
    panel.body.set_meta("span", i)
    panel.body.set_meta("side", side)
    panel.render_mesh = visual.commit()
    panel.center = road.edge_point(i, 0.5, side, FACE_OUTSET + 0.20)
    panel.outward = (road.edge_point(i, 0.5, RIGHT) - road.edge_point(i, 0.5, LEFT)).normalized() * side
    return panel


func _surface() -> SurfaceTool:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    return surface


func _add_mesh(surface: SurfaceTool, label: String) -> MeshInstance3D:
    if _material == null:
        _material = StandardMaterial3D.new()
        _material.vertex_color_use_as_albedo = true
        _material.roughness = 0.78
        _material.cull_mode = BaseMaterial3D.CULL_DISABLED
    var view := MeshInstance3D.new()
    view.name = label
    if surface != null:
        view.mesh = surface.commit()
    view.material_override = _material
    add_child(view)
    return view


func _add_body(triangles: PackedVector3Array, label: String) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = label
    body.collision_layer = barrier_collision_layer
    body.collision_mask = 0
    var collider := CollisionShape3D.new()
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(triangles)
    collider.shape = shape
    body.add_child(collider)
    add_child(body)
    return body


func _extrude(surface: SurfaceTool, collision: PackedVector3Array, road: RoadSegment, span: int,
        side: int, profile: Array, start: float, end: float, color: Color,
        cap_start: bool, cap_end: bool) -> void:
    var from := PackedVector3Array()
    var to := PackedVector3Array()
    for point: Vector2 in profile:
        from.append(road.edge_point(span, start, side, FACE_OUTSET + point.x) + Vector3.UP * point.y)
        to.append(road.edge_point(span, end, side, FACE_OUTSET + point.x) + Vector3.UP * point.y)
    for i in profile.size():
        var j := (i + 1) % profile.size()
        if side < 0:
            _triangle(surface, collision, from[i], to[i], from[j], color)
            _triangle(surface, collision, from[j], to[i], to[j], color)
        else:
            _triangle(surface, collision, from[i], from[j], to[i], color)
            _triangle(surface, collision, from[j], to[j], to[i], color)
    # Triangulate end caps in profile space, including the rail's recess.
    if cap_start or cap_end:
        var topology := Geometry2D.triangulate_polygon(PackedVector2Array(profile))
        for i in range(0, topology.size(), 3):
            var a := topology[i]
            var b := topology[i + 1]
            var c := topology[i + 2]
            if cap_start:
                _triangle(surface, collision, from[a], from[b], from[c], color.darkened(0.12))
            if cap_end:
                _triangle(surface, collision, to[c], to[b], to[a], color.darkened(0.12))


func _triangle(surface: SurfaceTool, collision: PackedVector3Array,
        a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    if surface != null:
        var normal := (c - a).cross(b - a).normalized()
        for vertex in [a, b, c]:
            surface.set_color(color)
            surface.set_normal(normal)
            surface.add_vertex(vertex)
    collision.append(a)
    collision.append(b)
    collision.append(c)
