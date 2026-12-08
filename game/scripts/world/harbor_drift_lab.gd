extends RefCounted
## Stock track DNA supplies the road, elevations, contacts, markings and start grid.
## Furnishings are outside the sealed driving corridor, batched by material.
const Batch = preload("res://scripts/park/park_site_mesh.gd")
const WATER = preload("res://assets/shaders/terrain_water.gdshader")
const DETAIL = preload("res://assets/surfaces/cloud_noise.png")
const STEEL := Color("#565b65")

const WEST_BANK := 54.0
const EAST_BANK := 95.0
const FREIGHT_YARD := Rect2(-76, -39, 80, 22)

static func can_plant(pos: Vector2, radius: float) -> bool:
    return (pos.x < WEST_BANK - radius or pos.x > EAST_BANK + radius) and not FREIGHT_YARD.grow(radius).has_point(pos)

static func build(track: Node3D) -> void:
    var ground := track.get_node("Ground outside track") as MeshInstance3D
    var east := ground.duplicate() as MeshInstance3D
    track.add_child(east)
    var bounds: Rect2 = track.ground_rect()
    _land(ground, bounds.position.x, WEST_BANK, bounds)
    _land(east, EAST_BANK, bounds.end.x, bounds)
    var water := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(EAST_BANK - WEST_BANK, bounds.size.y)
    water.mesh = plane
    water.position = Vector3((WEST_BANK + EAST_BANK) * 0.5, -1.0, bounds.get_center().y)
    var mat := ShaderMaterial.new()
    mat.shader = WATER
    mat.set_shader_parameter("detail", DETAIL)
    water.material_override = mat
    water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    track.add_child(water)

    var yard := Batch.new()
    var apron := Batch.new()
    apron.rect(FREIGHT_YARD.grow(5.0), 0.02, Color("#777b81"))
    apron.commit(track, "Freight yard paving", preload("res://assets/surfaces/asphalt.webp"))
    var colors := [Color("#a44237"), Color("#39606a"), Color("#b19351")]
    for row in 2:
        for col in 5:
            var at := Vector3(-67 + col * 15, 1.45, -35 + row * 11)
            for tier in (2 if (row + col) % 3 == 0 else 1):
                var center := at + Vector3.UP * tier * 2.9
                var color: Color = colors[(row + col + tier) % colors.size()]
                yard.box(center, Vector3(12.2, 2.9, 2.5), color)
                for rib in 16:
                    yard.box(center + Vector3(-5.6 + rib * 0.745, 0, 0),
                        Vector3(0.11, 2.72, 2.63), color.darkened(0.15))
    for x in [51.5, 97.5]:
        for z in [9.0, -77.0]:
            yard.box(Vector3(x, 0, z), Vector3(3.4, 5.4, 24), STEEL)
    for at: Vector2 in [Vector2(-90, -62), Vector2(12, -28), Vector2(134, -42), Vector2(-110, 15)]:
        yard.box(Vector3(at.x, 5.5, at.y), Vector3(0.28, 11, 0.28), STEEL)
        yard.box(Vector3(at.x, 11, at.y), Vector3(3.1, 0.66, 0.54), Color("#d5cbb7"))
    var rng := RandomNumberGenerator.new()
    rng.seed = 89
    for bank in [WEST_BANK, EAST_BANK]:
        for i in 145:
            var z := -206 + i * 2.9 + rng.randf_range(-0.9, 0.9)
            yard.round_shape(Vector3(bank + rng.randf_range(-1.4, 1.4), -0.4, z),
                Vector3(rng.randf_range(1.0, 2.7), rng.randf_range(0.55, 1.5), rng.randf_range(1.7, 3.8)),
                Color("#61625a").lightened(rng.randf_range(0, 0.13)), 0.63)
    var props := yard.commit(track, "Harbor quay and freight yard")
    props.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func _land(node: MeshInstance3D, left: float, right: float, bounds: Rect2) -> void:
    var land := PlaneMesh.new()
    land.size = Vector2(right - left, bounds.size.y)
    node.mesh = land
    node.position.x = (left + right) * 0.5
    var mat := node.material_override.duplicate() as StandardMaterial3D
    mat.uv1_scale = Vector3(land.size.x / 18.0, land.size.y / 18.0, 1.0)
    node.material_override = mat
