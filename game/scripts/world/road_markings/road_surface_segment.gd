extends RefCounted
## Immutable-by-contract snapshot of one resolved road deck, in the caller's
## common coordinate space. Stations use route arc and real asphalt vertices.
## A closed course repeats its first cross-section at the final arc station.

var segment_id: StringName
var layer_id: StringName
var arcs: PackedFloat32Array
var left: PackedVector3Array
var right: PackedVector3Array
var normals: PackedVector3Array
## True when a span uses left-start to right-end instead of right-start to left-end.
var reverse_diagonal: PackedByteArray


func _init(id: StringName, layer: StringName, stations: PackedFloat32Array,
        left_vertices: PackedVector3Array, right_vertices: PackedVector3Array,
        road_normals: PackedVector3Array, diagonals: PackedByteArray = PackedByteArray()) -> void:
    segment_id = id
    layer_id = layer
    arcs = stations.duplicate()
    left = left_vertices.duplicate()
    right = right_vertices.duplicate()
    normals = road_normals.duplicate()
    reverse_diagonal = diagonals.duplicate()


func is_valid() -> bool:
    var count := arcs.size()
    if segment_id.is_empty() or layer_id.is_empty() or count < 2:
        return false
    if left.size() != count or right.size() != count or normals.size() != count:
        return false
    if not reverse_diagonal.is_empty() and reverse_diagonal.size() != count - 1:
        return false
    for i in count:
        if not is_finite(arcs[i]) or (i > 0 and arcs[i] <= arcs[i - 1]):
            return false
        if not left[i].is_finite() or not right[i].is_finite() or not normals[i].is_finite():
            return false
        if left[i].distance_squared_to(right[i]) < 0.01 or normals[i].length_squared() < 0.01:
            return false
    for i in range(count - 1):
        # Clockwise asphalt triangles must face up and have nonzero area.
        var a := left[i]
        var b := right[i]
        var c := left[i + 1]
        var d := right[i + 1]
        var first := (d - a).cross(c - a).y if uses_reverse_diagonal(i) else (b - a).cross(c - a).y
        var second := (b - a).cross(d - a).y if uses_reverse_diagonal(i) else (d - b).cross(c - b).y
        if first < 0.0001 or second < 0.0001:
            return false
    return true


func center(i: int) -> Vector3:
    return (left[i] + right[i]) * 0.5


func span_at(arc: float) -> int:
    return clampi(arcs.bsearch(arc, false) - 1, 0, arcs.size() - 2)


func fraction_at(i: int, arc: float) -> float:
    return clampf(inverse_lerp(arcs[i], arcs[i + 1], arc), 0.0, 1.0)


func normal_at(i: int, t: float) -> Vector3:
    return normals[i].lerp(normals[i + 1], t).normalized()


func uses_reverse_diagonal(i: int) -> bool:
    return not reverse_diagonal.is_empty() and reverse_diagonal[i] != 0


## Barycentric position on the exact road triangle for (span fraction, width
## fraction). A paint polygon is clipped at the triangle boundary before mapping.
func surface_point(i: int, uv: Vector2) -> Vector3:
    var t := uv.x
    var u := uv.y
    if uses_reverse_diagonal(i):
        if u <= t:
            return left[i] + (left[i + 1] - left[i]) * t + (right[i + 1] - left[i + 1]) * u
        return left[i] + (right[i] - left[i]) * u + (right[i + 1] - right[i]) * t
    if t + u <= 1.0:
        return left[i] + (left[i + 1] - left[i]) * t + (right[i] - left[i]) * u
    return right[i + 1] + (right[i] - right[i + 1]) * (1.0 - t) \
        + (left[i + 1] - right[i + 1]) * (1.0 - u)


func edge_point(i: int, t: float, side: int, outset: float = 0.0) -> Vector3:
    var a := left[i].lerp(left[i + 1], t)
    var b := right[i].lerp(right[i + 1], t)
    return (a if side < 0 else b) + (b - a).normalized() * float(side) * outset
