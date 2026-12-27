extends Node
## GL readback. Match points on a flat white receiver to the same cloud
## footprints viewed against black sky. Test both wind phases and a seek.
const ENV = preload("res://scripts/lighting/race_environment.gd")
const TOD = preload("res://scripts/lighting/time_of_day.gd")
var failures := PackedStringArray()

func _ready() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 3:
        await RenderingServer.frame_post_draw
    return get_viewport().get_texture().get_image()

func _sample(im: Image, camera: Camera3D, at: Vector3) -> float:
    var pixel := Vector2i(camera.unproject_position(at) * Vector2(im.get_size()) / get_viewport().get_visible_rect().size)
    return im.get_pixelv(pixel).r

func _correlation(a: Array[float], b: Array[float]) -> float:
    var ma := 0.0
    var mb := 0.0
    for i in a.size():
        ma += a[i] / a.size()
        mb += b[i] / b.size()
    var covariance := 0.0
    var va := 0.0
    var vb := 0.0
    for i in a.size():
        covariance += (a[i] - ma) * (b[i] - mb)
        va += (a[i] - ma) ** 2
        vb += (b[i] - mb) ** 2
    return covariance / maxf(sqrt(va * vb), 0.000001)

func _night_sky(image: Image) -> void:
    var size := image.get_size()
    var centre := size / 2
    var moon := image.get_pixelv(centre).get_luminance()
    var halo := image.get_pixelv(centre + Vector2i(size.y / 8, 0)).get_luminance()
    var stars := 0
    # Isolated peaks on an empty, cloudless sky. Exclude the disc and its halo.
    for y in range(4, size.y / 2, 2):
        for x in range(4, size.x - 4, 2):
            var at := Vector2i(x, y)
            if at.distance_squared_to(centre) < size.y * size.y * 0.04:
                continue
            var luma := image.get_pixelv(at).get_luminance()
            var surround := maxf(image.get_pixel(x - 3, y).get_luminance(), image.get_pixel(x + 3, y).get_luminance())
            if luma > surround + 0.06:
                stars += 1
    print("NIGHT_SKY moon=", moon, " halo=", halo, " isolated_star_samples=", stars)
    if moon < halo + 0.35 or stars < 4:
        failures.append("missing light-aligned moon or isolated stars")

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        printerr("Requires a GL rendering display")
        get_tree().quit(1)
        return
    var track := Node3D.new()
    add_child(track)
    var world := WorldEnvironment.new()
    world.environment = Environment.new()
    track.add_child(world)
    track.add_child(DirectionalLight3D.new())
    var binding := ENV.new()
    var saved_clouds := ENV.animated_clouds_enabled()
    if binding.set_animated_clouds_enabled(false) != OK:
        failures.append("pre-bind toggle did not save")
    binding.bind(track)
    if binding._atmosphere.visible or binding._atmosphere.is_processing():
        failures.append("OFF did not survive bind")
    if binding.set_animated_clouds_enabled(true) != OK:
        failures.append("live enable failed")
    binding.apply(TOD.Preset.DAY, false)
    binding.bind(track)
    binding.apply(TOD.Preset.DAY, false)
    var weather := binding._atmosphere
    if track.find_children("Race atmosphere*", "MeshInstance3D", false, false).size() != 1:
        failures.append("rebind duplicated the cloud pass")
    weather.set_process(false)
    var sky := world.environment.sky
    var direction := binding._sun.global_basis.z.normalized()
    var camera := Camera3D.new()
    add_child(camera)
    camera.current = true
    camera.position = Vector3.UP
    camera.look_at(camera.position + direction)
    weather.set_phase(12.0)
    var clouds_on := await _frame()
    var light_before := binding._sun.transform
    get_tree().paused = true
    if binding.set_animated_clouds_enabled(false) != OK:
        failures.append("live disable failed")
    var clear := await _frame()
    var held := binding.atmosphere_state()
    if held.clouds or held.phase_seconds != 12.0 or weather.is_processing() or ENV.animated_clouds_enabled():
        failures.append("OFF did not hold clock, draw and preference")
    if clear.get_data() == clouds_on.get_data():
        failures.append("disabling clouds did not alter the rendered sky")
    binding.set_animated_clouds_enabled(true)
    binding.set_animated_clouds_enabled(true)
    var restored := await _frame()
    if restored.get_data() != clouds_on.get_data() or binding.atmosphere_state().phase_seconds != 12.0:
        failures.append("paused disable/enable did not restore identical framebuffer and phase")
    if world.environment.sky != sky or binding._sun.transform != light_before:
        failures.append("cloud toggle disturbed the sky or light")
    binding.apply(TOD.Preset.NIGHT, true)
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.look_at(camera.position + Vector3.DOWN, Vector3.FORWARD)
    var overhead := await _frame()
    if weather.visible or not binding.atmosphere_state().clouds:
        failures.append("NIGHT overhead failed to cull the sky-only draw")
    binding.set_animated_clouds_enabled(false)
    var overhead_off := await _frame()
    if overhead.get_data() != overhead_off.get_data():
        failures.append("NIGHT overhead culling removed visible pixels")
    camera.projection = Camera3D.PROJECTION_PERSPECTIVE
    camera.look_at(camera.position + binding._sun.global_basis.z.normalized())
    _night_sky(await _frame())
    binding.set_animated_clouds_enabled(true)
    camera.look_at(camera.position + direction)
    await _frame()
    if not weather.visible:
        failures.append("returning to a horizon view did not restore NIGHT clouds")
    binding.apply(TOD.Preset.DAY, false)
    get_tree().paused = false
    weather.set_process(false)
    # WebGL2 panorama readback can return identical data even after a positive
    # control. On Web the framebuffer trace measures actual cubemap draws.
    # Restoring DAY schedules one legitimate reflection update. WebGL submits
    # it on a subsequent draw. Start measuring after the preset has settled.
    for i in 8:
        await RenderingServer.frame_post_draw
    var radiance: Image
    if not OS.has_feature("web"):
        radiance = RenderingServer.sky_bake_panorama(sky.get_rid(), 1.0, false, Vector2i(128, 64))
    print("RADIANCE warm")
    for i in 16:
        weather.set_phase(float(i))
        await RenderingServer.frame_post_draw
    print("RADIANCE moving")
    if sky.process_mode != Sky.PROCESS_MODE_QUALITY:
        failures.append("unexpected sky update mode")
    if not OS.has_feature("web"):
        var later := RenderingServer.sky_bake_panorama(sky.get_rid(), 1.0, false, Vector2i(128, 64))
        if radiance == null or later == null or radiance.get_data() != later.get_data():
            failures.append("lighting panorama changed with wind")
    # Positive control for GPU captures: a genuine preset-color change must
    # refresh radiance. Observers can count cube-face draws between markers.
    sky.sky_material.set_shader_parameter("horizon", Color.RED)
    for i in 6:
        await RenderingServer.frame_post_draw
    print("RADIANCE recolor")
    if not OS.has_feature("web"):
        var recolored := RenderingServer.sky_bake_panorama(sky.get_rid(), 1.0, false, Vector2i(128, 64))
        if recolored == null or radiance == null or recolored.get_data() == radiance.get_data():
            failures.append("radiance readback missed the color control")
    # Isolate opacity from art/exposure. The same production shader renders both reads.
    world.environment.background_mode = Environment.BG_COLOR
    world.environment.background_color = Color.BLACK
    var mat := weather.material_override as ShaderMaterial
    mat.set_shader_parameter("cloud_base", Color.WHITE)
    mat.set_shader_parameter("cloud_top", Color.WHITE)
    mat.set_shader_parameter("shadow_strength", 0.8)
    mat.set_shader_parameter("opacity", 1.0)
    var mesh := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(800, 800)
    mesh.mesh = plane
    var white := StandardMaterial3D.new()
    white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mesh.material_override = white
    track.add_child(mesh)
    var first: Image
    var first_shadows: Array[float] = []
    for seconds in [0.0, 60.0, 0.0]:
        weather.set_phase(seconds)
        camera.projection = Camera3D.PROJECTION_ORTHOGONAL
        camera.size = 400
        camera.position = Vector3.UP * 40
        camera.look_at(Vector3.ZERO, Vector3.FORWARD)
        var ground := await _frame()
        var shadows: Array[float] = []
        var positions: Array[Vector3] = []
        for x in range(-140, 141, 14):
            for z in range(-140, 141, 14):
                var q := Vector3(x, 0, z)
                shadows.append(1.0 - _sample(ground, camera, q))
                positions.append(q + direction * (650.0 / direction.y))
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        camera.position = Vector3.UP
        camera.look_at(camera.position + direction)
        var clouds := await _frame()
        var densities: Array[float] = []
        for point in positions:
            var ray := camera.position.direction_to(point)
            var transmission := 1.0 - 0.58 * exp(-6 * ray.distance_to(direction))
            densities.append(_sample(clouds, camera, point) / transmission)
        var correlation := _correlation(shadows, densities)
        print("CLOUD phase=", seconds, " sample_count=", shadows.size(), " correlation=", correlation)
        if correlation < 0.94:
            failures.append("view and ground field diverge at %.1f s" % seconds)
        if first == null:
            first = clouds
            first_shadows = shadows
        elif seconds == 0 and first.get_data() != clouds.get_data():
            failures.append("returning to phase zero changed the image")
        elif seconds == 60 and _correlation(first_shadows, shadows) > 0.90:
            failures.append("shadow field failed to advect in 60 s")
    binding.set_animated_clouds_enabled(saved_clouds)
    if not failures.is_empty():
        printerr("FAIL: ", ", ".join(failures))
    else:
        print("PASS: world-space cloud projection, wind, phase restore, static radiance and rebind")
    track.free()
    camera.free()
    binding = null
    await get_tree().process_frame
    if not OS.has_feature("web"):
        get_tree().quit(int(not failures.is_empty()))
