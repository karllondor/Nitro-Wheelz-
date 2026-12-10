extends SceneTree
## Pixel-level native check for desktop software Vulkan, real GPU, or OpenGL.
## Run with --rendering-method mobile, forward_plus, and gl_compatibility.
const Lens = preload("res://scripts/replay/replay_photo_lens.gd")

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        push_error("This test needs a rendering viewport.")
        quit(1)
        return
    var world := WorldEnvironment.new()
    world.environment = Environment.new()
    world.environment.background_mode = Environment.BG_COLOR
    world.environment.background_color = Color(0.11,0.12,0.17)
    root.add_child(world)
    var camera := Camera3D.new()
    camera.fov = 49.0
    root.add_child(camera)
    camera.make_current()
    _stripes(-4.0,-0.92,0.17,12,2.1)
    _stripes(-10.0,1.0,0.28,6,3.0)
    _stripes(-21.0,-4.2,0.45,19,7.2)
    var lens := Lens.new()
    lens.focus_m = 10.0
    var baseline := await _frame()
    var projection := camera.get_camera_projection()
    lens.depth = 0.32
    lens.apply(camera,0)
    var blurred := await _frame()
    lens.exposure_ev = 1.0
    lens.apply(camera,0)
    var exposed := await _frame()
    var practical_preserves_frame := camera.get_camera_projection() == projection
    var physical := CameraAttributesPhysical.new()
    physical.frustum_focal_length = 70.0
    camera.attributes = physical
    var physical_changes_frame := camera.get_camera_projection() != projection
    var dof_delta := _difference(baseline,blurred)
    var ev_delta := _difference(blurred,exposed)
    print("LENS ",RenderingServer.get_current_rendering_method()," dof=",dof_delta,
        " ev=",ev_delta," practical_keeps_projection=",practical_preserves_frame,
        " physical_overrides_projection=",physical_changes_frame)
    var passed := (dof_delta > 0.3) == Lens.native_depth() and ev_delta > 2.0 \
        and practical_preserves_frame and physical_changes_frame
    var dir := OS.get_environment("REPLAY_LENS_CAPTURE_DIR")
    if not dir.is_empty():
        var method := RenderingServer.get_current_rendering_method()
        baseline.save_png(dir.path_join(method+"-sharp.png"))
        blurred.save_png(dir.path_join(method+"-depth.png"))
        exposed.save_png(dir.path_join(method+"-exposure.png"))
    quit(int(not passed))

func _stripes(distance: float, left: float, spacing: float, count: int, height: float) -> void:
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color(0.36,0.54,0.77)
    var quad := QuadMesh.new()
    quad.size = Vector2(spacing*0.46,height)
    for i in count:
        var stripe := MeshInstance3D.new()
        stripe.mesh = quad
        stripe.material_override = material
        stripe.position = Vector3(left+i*spacing,0.0,distance)
        root.add_child(stripe)

func _frame() -> Image:
    for i in 3:
        await process_frame
        await RenderingServer.frame_post_draw
    var result := root.get_texture().get_image()
    result.convert(Image.FORMAT_RGB8)
    return result

func _difference(a: Image, b: Image) -> float:
    var first := a.get_data()
    var second := b.get_data()
    var sum := 0.0
    for i in range(0,first.size(),12):
        sum += absi(int(first[i])-int(second[i]))
    return sum/ceili(first.size()/12.0)
