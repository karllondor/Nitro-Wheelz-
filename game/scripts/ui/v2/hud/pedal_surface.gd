extends RefCounted
## A textured, rounded pedal with a one-screen-pixel coverage ramp at its silhouette.
## Face and backing plate translate independently but share the same local geometry.
const Style = preload("res://scripts/ui/hud_style.gd")

var _mesh: ArrayMesh
var _dimensions := Vector4.ZERO # Width, height, corner radius and one physical pixel in UI units.
var _skew: float

func _init(skew: float) -> void:
    _skew = skew

func fit(size: Vector2, radius: float, pixel: float) -> ArrayMesh:
    var dimensions := Vector4(size.x,size.y,radius,pixel)
    if _mesh != null and dimensions.is_equal_approx(_dimensions):
        return _mesh
    _dimensions = dimensions
    var rect := Rect2(Vector2.ZERO,size)
    var fringe := minf(pixel*0.6,minf(radius,minf(size.x,size.y)*0.25))
    var inside := Style.shape(rect.grow(-fringe),radius-fringe,_skew,12)
    var outside := Style.shape(rect.grow(fringe),radius+fringe,_skew,12)
    var count := inside.size()
    var points := PackedVector2Array([rect.get_center()])
    points.append_array(inside)
    points.append_array(outside)
    var uvs := PackedVector2Array()
    var colours := PackedColorArray()
    var indices := PackedInt32Array()
    for i in points.size():
        uvs.append(Style.skew_point(points[i],rect,-_skew)/size)
        colours.append(Color.WHITE if i <= count else Color(1,1,1,0))
    for i in count:
        var a := 1+i
        var b := 1+(i+1)%count
        indices.append_array(PackedInt32Array([0,a,b,a,a+count,b+count,a,b+count,b]))
    var surface := []
    surface.resize(Mesh.ARRAY_MAX)
    surface[Mesh.ARRAY_VERTEX] = points
    surface[Mesh.ARRAY_COLOR] = colours
    surface[Mesh.ARRAY_TEX_UV] = uvs
    surface[Mesh.ARRAY_INDEX] = indices
    _mesh = ArrayMesh.new()
    _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
    return _mesh
