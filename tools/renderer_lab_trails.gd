extends SceneTree
## Isolated native particle-trail feature probe. Production tyre smoke is CPU-based.
## Use --fixed-fps 60, OUT_DIR and EXPECT_METHOD. A known opaque mesh verifies the shot.
func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var method := RenderingServer.get_current_rendering_method()
    var out := OS.get_environment("OUT_DIR")
    if DisplayServer.get_name() == "headless" or out.is_empty() or method != OS.get_environment("EXPECT_METHOD"):
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    var world := Node3D.new()
    root.add_child(world)
    var env := WorldEnvironment.new()
    env.environment = Environment.new()
    env.environment.background_mode = Environment.BG_COLOR
    env.environment.background_color = Color.BLACK
    world.add_child(env)
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 6
    camera.position.z = 5
    world.add_child(camera)
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color.WHITE
    var marker := MeshInstance3D.new()
    marker.mesh = SphereMesh.new()
    marker.material_override = material
    world.add_child(marker)
    await RenderingServer.frame_post_draw
    var control := count_lit(root.get_texture().get_image())
    marker.hide()
    var particles := GPUParticles3D.new()
    particles.amount = 8
    particles.lifetime = 1.0
    particles.use_fixed_seed = true
    particles.seed = 89
    particles.local_coords = false
    particles.fixed_fps = 60
    var motion := ParticleProcessMaterial.new()
    motion.gravity = Vector3(0, -4, 0)
    motion.direction = Vector3.UP
    motion.spread = 0
    motion.initial_velocity_min = 2
    motion.initial_velocity_max = 2
    particles.process_material = motion
    var tube := TubeTrailMesh.new()
    tube.radius = 0.07
    tube.sections = 8
    var trail_material := material.duplicate() as StandardMaterial3D
    trail_material.use_particle_trails = true
    tube.material = trail_material
    particles.draw_pass_1 = tube
    particles.trail_lifetime = 0.4
    particles.trail_enabled = true
    world.add_child(particles)
    for i in 75:
        particles.position.x = (i - 40) * 0.04
        await RenderingServer.frame_post_draw
    var shot := root.get_texture().get_image()
    var lit := count_lit(shot)
    var saved := shot.save_png(out.path_join("trail.png")) == OK
    print("TRAIL method=",method," control_px=",control," trail_px=",lit," configured=",particles.trail_enabled)
    var expected := method != "gl_compatibility"
    # Compatibility may display undeformed copies of the mesh. Pixels there
    # cannot establish support for native trail skinning.
    quit(int(not saved or control < 100 or (expected and lit < 30)))

func count_lit(image: Image) -> int:
    var count := 0
    for y in image.get_height():
        for x in image.get_width():
            if image.get_pixel(x, y).r > 0.5:
                count += 1
    return count
