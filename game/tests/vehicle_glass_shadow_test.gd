extends SceneTree

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const QUALITY = preload("res://scripts/lighting/render_quality.gd")

var failures := 0

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var previous_quality: Variant = DEV.get_value("developer", "shadow_quality", DEV.RENDER_PROFILE_BASE)
    DEV.set_value("developer", "shadow_quality", DEV.RENDER_PROFILE_BASE + QUALITY.Profile.HIGH)
    for variant in ["red", "white", "blue", "e30", "a86_kitsune", "a86_kaiju"]:
        var car := _car(variant)
        var duplicate := _car(variant)
        var proxy := _check_car(car)
        var second := _glass_proxy(duplicate)
        _check(proxy != null and second != null and proxy.mesh == second.mesh, variant + " shares the race depth mesh")
        duplicate.free()
        car.free()
    var park := _car("white", false, true)
    _check_car(park)
    park.free()
    for variant in ["a86_kitsune", "a86_kaiju"]:
        var showroom := _car(variant, true)
        _check(showroom.loaded_glb.ends_with("_hq.glb"), variant + " loaded its HQ body")
        _check_car(showroom)
        var proxy := _glass_proxy(showroom)
        var resource: WeakRef = weakref(proxy.mesh) if proxy != null else null
        showroom.free()
        _check(resource != null and resource.get_ref() == null, variant + " HQ depth mesh is released")
    var flame := _car("flame")
    _check(flame.loaded_glb.ends_with("ryu32_ai.glb") and _glass_proxy(flame) == null, "Opaque FLAME needs no glass caster")
    flame.free()
    _check_variants()
    DEV.set_value("developer", "shadow_quality", previous_quality)
    if failures == 0:
        print("PASS: factory glass casts through one opaque depth surface per source mesh, with matching geometry, pose, visibility, variant masks and cache lifetime")
    quit(1 if failures else 0)

func _car(variant: String, showroom := false, park := false) -> NitroGlbCar:
    var car := CARS.make(variant, null, park) as NitroGlbCar
    car.showroom = showroom
    root.add_child(car)
    return car

func _glass_proxy(car: NitroGlbCar) -> MeshInstance3D:
    for source in car.body.find_children("*", "MeshInstance3D", true, false):
        var proxy := source.get_node_or_null("Glass shadow") as MeshInstance3D
        if proxy != null:
            return proxy
    return null

func _check_car(car: NitroGlbCar) -> MeshInstance3D:
    var proxy := _glass_proxy(car)
    _check(proxy != null, car.loaded_glb + " has an independent glass caster")
    if proxy == null:
        return null
    var source := proxy.get_parent() as MeshInstance3D
    var material := proxy.material_override as StandardMaterial3D
    _check(proxy.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
        and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
        and material.cull_mode == BaseMaterial3D.CULL_DISABLED, car.variant + " casts opaque double-sided shadow depth only")
    _check(proxy.mesh.get_surface_count() == 1, car.variant + " uses one shadow surface")
    var geometry := proxy.mesh.surface_get_arrays(0)
    _check(geometry[Mesh.ARRAY_NORMAL] == null and geometry[Mesh.ARRAY_TEX_UV] == null, car.variant + " depth geometry is positions and indices")
    var expected := PackedVector3Array()
    for i in source.mesh.get_surface_count():
        var original := source.mesh.surface_get_material(i)
        if original == null or not original.resource_name.begins_with("NW_Glass"):
            continue
        var visible := source.get_active_material(i) as ShaderMaterial
        _check(visible.shader == NitroGlbCar.GLASS_SHADER, car.variant + " retains the glass shader")
        var data := source.mesh.surface_get_arrays(i)
        var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
        for j in range(0, indices.size(), 3):
            var a := points[indices[j]]
            var b := points[indices[j + 1]]
            var c := points[indices[j + 2]]
            if a != b and b != c and c != a:
                expected.append(a)
                expected.append(b)
                expected.append(c)
    var actual := PackedVector3Array()
    for i in geometry[Mesh.ARRAY_INDEX]:
        actual.append(geometry[Mesh.ARRAY_VERTEX][i])
    _check(not expected.is_empty() and actual == expected, car.variant + " keeps the exact pane triangles")
    car.position = Vector3(4.0, 2.0, -8.0)
    car.rotation = Vector3(0.2, 0.6, -0.1)
    car.scale = Vector3.ONE * 1.15
    _check(source.global_transform.is_equal_approx(proxy.global_transform) and source.layers == proxy.layers,
        car.variant + " caster inherits body position, pitch, roll, yaw and scale")
    source.hide()
    _check(not proxy.is_visible_in_tree(), car.variant + " caster hides with its source")
    source.show()
    return proxy

func _check_variants() -> void:
    # Non-indexed panes exercise the same path as an indexed imported GLB.
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
        Vector3.ZERO, Vector3.RIGHT, Vector3.UP,
        Vector3.FORWARD, Vector3.RIGHT + Vector3.FORWARD, Vector3.UP + Vector3.FORWARD,
    ])
    arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([
        Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT,
    ])
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var car := NitroGlbCar.new()
    var source := MeshInstance3D.new()
    source.mesh = mesh
    source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    car._install_glass_shadow(source, PackedInt32Array([0]))
    _check(source.get_node_or_null("Glass shadow") == null, "Authored shadow-off flag is respected")
    source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    for slot in [1, 2]:
        car.variant_slot = slot
        var depth := car._make_glass_shadow_mesh(mesh, PackedInt32Array([0]))
        _check(depth.surface_get_array_index_len(0) == (6 if slot == 1 else 3), "UV2 slot %d keeps only its panes and shared panes" % slot)
    source.free()
    car.free()

func _check(ok: bool, detail: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", detail)
