extends Node3D
## Controlled visual fixture, not driving or autonomous-driver evidence.
## Build one mesh once; all subsequent deformation reads the existing QA70
## SnowMap/SnowAtlas. No terrain clipping, physics, replay or production hooks.

const SnowMap = preload("res://scripts/winter/snow_map.gd")
const SnowAtlas = preload("res://scripts/winter/snow_atlas.gd")
const SURFACE_SHADER = preload("res://labs/visual_recovery/snow_surface.gdshader")
const SIZE_M := 12.0
const PITCH_M := 0.04
const ROAD_Y := 0.05
const ARC_CENTRE := Vector2(-5.4, -1.4)
const ARC_RADIUS_M := 6.4
const ARC_START_DEG := 70.0
const ARC_END_DEG := -10.0
const BODY_SLIP_DEG := 26.0
const STEER_DEG := -16.0
const SEGMENTS := 72
const PASSES := 2
const TYRE_HALF_WIDTH_MM := 117
const TYRE_RADIUS_MM := 315
const PRESSURE_BYTE := 185
const LATERAL_BYTE := 76
const CHURN_BYTE := 200
const HUBS: Array[Vector3] = [
    Vector3(-0.75, 0.0, -1.2), Vector3(0.75, 0.0, -1.2),
    Vector3(-0.75, 0.0, 1.2), Vector3(0.75, 0.0, 1.2)
]

var map := SnowMap.new()
var atlas := SnowAtlas.new()
var material: ShaderMaterial
var surface: MeshInstance3D
var built := false
var geometry_enabled := false
var stamp_count := 0
var fixture_digest := ""
var map_build_us := 0

func build() -> void:
    assert(not built, "The visual fixture must be built once.")
    built = true
    material = ShaderMaterial.new()
    material.shader = SURFACE_SHADER
    atlas.bind_material(material)
    var plane := PlaneMesh.new()
    plane.size = Vector2(SIZE_M, SIZE_M)
    # PlaneMesh subdivisions are additional interior cuts: 299 -> 300 cells.
    plane.subdivide_width = roundi(SIZE_M / PITCH_M) - 1
    plane.subdivide_depth = roundi(SIZE_M / PITCH_M) - 1
    surface = MeshInstance3D.new()
    surface.name = "Preallocated snow surface LAB"
    surface.mesh = plane
    surface.material_override = material
    surface.position.y = ROAD_Y
    surface.extra_cull_margin = 0.20
    surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(surface)
    var begin := Time.get_ticks_usec()
    _stamp_fixture()
    map_build_us = Time.get_ticks_usec() - begin
    fixture_digest = _digest()
    set_volume(false)

func set_volume(enabled: bool) -> void:
    geometry_enabled = enabled
    if material != null:
        material.set_shader_parameter("geometry_on", enabled)

func refresh_atlas() -> void:
    assert(built)
    # LOW uses 24 possible slots; this bounded fixture only touches four pages.
    # Native GL is required to allocate/upload; headless validation stays CPU.
    atlas.update(map, Vector3(0.0, ROAD_Y, 0.0), 1, true)

func car_pose() -> Transform3D:
    return _pose_at(1.0)

func _pose_at(t: float) -> Transform3D:
    var angle := deg_to_rad(lerpf(ARC_START_DEG, ARC_END_DEG, t))
    var point := ARC_CENTRE + ARC_RADIUS_M * Vector2(cos(angle), sin(angle))
    var basis := Basis(Vector3.UP, -angle + deg_to_rad(BODY_SLIP_DEG))
    return Transform3D(basis, Vector3(point.x, 0.0, point.y))

func _stamp_fixture() -> void:
    for pass_index in PASSES:
        for index in SEGMENTS:
            var a := _pose_at(float(index) / SEGMENTS)
            var b := _pose_at(float(index + 1) / SEGMENTS)
            for wheel in HUBS.size():
                var start := a * HUBS[wheel]
                var finish := b * HUBS[wheel]
                start.y = ROAD_Y
                finish.y = ROAD_Y
                var rolling_basis := b.basis
                if wheel < 2:
                    rolling_basis *= Basis(Vector3.UP, deg_to_rad(STEER_DEG))
                var direction := rolling_basis * Vector3.FORWARD
                # SnowMap's rolling convention is (sin(yaw), cos(yaw)).
                var yaw_hundredths := roundi(rad_to_deg(atan2(direction.x, direction.z)) * 100.0)
                var stamp := PackedInt32Array([
                    roundi(start.x * 100.0), roundi(ROAD_Y * 100.0), roundi(start.z * 100.0),
                    roundi(finish.x * 100.0), roundi(ROAD_Y * 100.0), roundi(finish.z * 100.0),
                    TYRE_HALF_WIDTH_MM, TYRE_RADIUS_MM, PRESSURE_BYTE,
                    LATERAL_BYTE, CHURN_BYTE, yaw_hundredths
                ])
                assert(SnowMap.valid_stamp(stamp))
                map.apply_stamp(stamp)
                stamp_count += 1

func _digest() -> String:
    var digest := HashingContext.new()
    digest.start(HashingContext.HASH_SHA256)
    digest.update(var_to_bytes(map.snapshot(true)))
    return digest.finish().hex_encode()

func validate_invariants() -> Dictionary:
    assert(built)
    var previous_mode := geometry_enabled
    var original_mesh: Mesh = surface.mesh
    var before_arrays := original_mesh.surface_get_arrays(0)
    var state_before := _digest()
    set_volume(false)
    var off_received: bool = material.get_shader_parameter("geometry_on") == false
    set_volume(true)
    var on_received: bool = material.get_shader_parameter("geometry_on") == true
    var state_after := _digest()
    var after_arrays := surface.mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = after_arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = after_arrays[Mesh.ARRAY_INDEX]
    var expected_cells := roundi(SIZE_M / PITCH_M)
    var same_topology := original_mesh == surface.mesh and before_arrays == after_arrays
    var same_state := state_before == state_after and state_after == fixture_digest
    var dimensions_ok := vertices.size() == (expected_cells + 1) * (expected_cells + 1)
    dimensions_ok = dimensions_ok and indices.size() == expected_cells * expected_cells * 6
    var stamps_ok := stamp_count == PASSES * SEGMENTS * HUBS.size()
    var pages_ok := int(map.stats().chunks) > 0 and int(map.stats().profile_bytes) > 0
    set_volume(previous_mode)
    return {
        "pass": same_topology and same_state and dimensions_ok and stamps_ok and pages_ok and off_received and on_received,
        "ab_preserves_mesh_resource_and_arrays": same_topology,
        "ab_preserves_canonical_and_optical_map": same_state,
        "fixed_4cm_grid_dimensions": dimensions_ok,
        "expected_stamps_present": stamps_ok,
        "physical_and_optical_pages_present": pages_ok,
        "geometry_uniform_toggles": off_received and on_received,
        "fixture_sha256": state_after,
        "gpu_shader_compile": "NOT RUN by this CPU check",
        "rendered_visual_quality": "NOT RUN by this CPU check"
    }

func manifest() -> Dictionary:
    var arrays := surface.mesh.surface_get_arrays(0)
    return {
        "evidence_type": "controlled stamped visual fixture; not a driving test",
        "source": "QA70 SnowMap and SnowAtlas; production files unchanged",
        "geometry_enabled": geometry_enabled,
        "size_m": SIZE_M, "mesh_pitch_m": PITCH_M,
        "vertices": arrays[Mesh.ARRAY_VERTEX].size(),
        "triangles": arrays[Mesh.ARRAY_INDEX].size() / 3,
        "road_y_m": ROAD_Y, "visual_depth_m": atlas.visual_depth,
        "physical_depth_mm": SnowMap.INITIAL_DEPTH_MM,
        "arc_centre_xz_m": [ARC_CENTRE.x, ARC_CENTRE.y],
        "arc_radius_m": ARC_RADIUS_M,
        "arc_degrees": [ARC_START_DEG, ARC_END_DEG],
        "body_slip_degrees": BODY_SLIP_DEG, "front_steer_degrees": STEER_DEG,
        "wheel_track_m": 1.5, "wheelbase_m": 2.4,
        "tyre_half_width_mm": TYRE_HALF_WIDTH_MM, "tyre_radius_mm": TYRE_RADIUS_MM,
        "pressure_byte": PRESSURE_BYTE, "lateral_byte": LATERAL_BYTE,
        "churn_byte": CHURN_BYTE, "passes": PASSES, "segments_per_pass": SEGMENTS,
        "stamps": stamp_count, "map_build_us": map_build_us,
        "fixture_sha256": fixture_digest, "current_sha256": _digest(),
        "map": map.stats(), "atlas": atlas.stats(),
        "mobile_performance": "NOT RUN", "production_integration": "NOT IMPLEMENTED"
    }
