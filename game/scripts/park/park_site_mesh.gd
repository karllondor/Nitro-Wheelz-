extends RefCounted
## One opaque, vertex-coloured surface per batch. The material is replaceable.
const KIT = preload("res://scripts/vehicles/mesh_kit.gd")
const PAINT_SHADER = preload("res://assets/shaders/park_site_paint.gdshader")
var surface := SurfaceTool.new()

func _init() -> void:
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func box(at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
    surface.set_color(color)
    KIT.box(surface, Transform3D(basis, at), size)

func round_shape(at: Vector3, radii: Vector3, color: Color, exponent := 1.0) -> void:
    surface.set_color(color)
    KIT.superellipsoid(surface, Transform3D(Basis.IDENTITY, at), radii, exponent, 10, 6)

func triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
    surface.set_color(color)
    KIT.tri(surface, a, b, c, normal, normal, normal)

func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, y: float, tint: Color,
        across: Array = []) -> void:
    ## `across` (optional): the outward unit direction at a, b, c, d. Paint
    ## material only: lets the shader keep thin lines at least ~2 px wide.
    surface.set_color(tint)
    var order: Array[int] = [0, 1, 2, 2, 1, 3]
    if (b - a).cross(c - a) < 0.0:
        order = [0, 2, 1, 2, 3, 1]
    var points: Array[Vector2] = [a, b, c, d]
    for i in order:
        var dir: Vector2 = across[i] if across.size() == 4 else Vector2.ZERO
        surface.set_normal(Vector3(dir.x, 1.0 if across.size() != 4 else 0.0, dir.y))
        surface.set_uv(points[i] / 7.0)
        surface.add_vertex(Vector3(points[i].x, y, points[i].y))

func rect(bounds: Rect2, y: float, color: Color) -> void:
    quad(bounds.position, Vector2(bounds.end.x, bounds.position.y),
        Vector2(bounds.position.x, bounds.end.y), bounds.end, y, color)

## A thin painted bar (kerb line, parking bay edge) whose short side the paint
## shader may widen with distance.
func line_rect(bounds: Rect2, y: float, color: Color) -> void:
    var p := bounds.position
    var e := bounds.end
    var tl := Vector2(p.x, p.y)
    var tr := Vector2(e.x, p.y)
    var bl := Vector2(p.x, e.y)
    var br := Vector2(e.x, e.y)
    if bounds.size.x >= bounds.size.y:
        quad(tl, tr, bl, br, y, color, [Vector2.UP, Vector2.UP, Vector2.DOWN, Vector2.DOWN])
    else:
        quad(tl, tr, bl, br, y, color, [Vector2.LEFT, Vector2.RIGHT, Vector2.LEFT, Vector2.RIGHT])

func strip(path: PackedVector2Array, width: float, offset: float, y: float, color: Color,
        closed := false, dash := false, gaps := PackedVector2Array(), widen_paint := false) -> void:
    var left := PackedVector2Array()
    var right := PackedVector2Array()
    var normals := PackedVector2Array()
    var count := path.size()
    for i in range(count):
        var a := path[(i + count - 1) % count] if closed or i > 0 else path[i]
        var b := path[(i + 1) % count] if closed or i < count - 1 else path[i]
        var tangent := (b - a).normalized()
        var normal := Vector2(-tangent.y, tangent.x)
        normals.append(normal)
        left.append(path[i] + normal * (offset - width * 0.5))
        right.append(path[i] + normal * (offset + width * 0.5))
    var distance := 0.0
    for i in range(count if closed else count - 1):
        var j := (i + 1) % count
        var mid := (path[i] + path[j]) * 0.5
        distance += path[i].distance_to(path[j])
        if dash and fposmod(distance, 9.0) > 5.0:
            continue
        var skip := false
        for gap in gaps:
            if mid.distance_squared_to(gap) < 169.0:
                skip = true
                break
        if not skip:
            # Only the paint shader consumes across-line metadata. Asphalt
            # must retain UP normals to receive sun and grazing headlights.
            if widen_paint:
                quad(left[i], right[i], left[j], right[j], y, color,
                    [-normals[i], normals[i], -normals[j], normals[j]])
            else:
                quad(left[i], right[i], left[j], right[j], y, color)

func commit(parent: Node3D, label: String, texture: Texture2D = null, shaded := true,
        paint := false) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    node.mesh = surface.commit()
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if paint:
        # Cover the shader's maximum widening at the culling boundary.
        node.extra_cull_margin = 1.6
        var shader_material := ShaderMaterial.new()
        shader_material.shader = PAINT_SHADER
        shader_material.resource_name = label
        node.material_override = shader_material
        parent.add_child(node)
        return node
    var material := StandardMaterial3D.new()
    material.albedo_texture = texture
    material.vertex_color_use_as_albedo = true
    material.resource_name = label
    if not shaded:
        material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    node.material_override = material
    parent.add_child(node)
    return node
