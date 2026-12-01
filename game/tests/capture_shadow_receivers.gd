extends SceneTree
## GL regression probe. Run with --resolution 960x540 and a real rendering
## driver. OUT_DIR optionally saves the shadowed frame. The production sun
## stays on for both readbacks. Only the suspended test caster changes.
const ENV = preload("res://scripts/lighting/race_environment.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const PAINT = preload("res://scripts/events/event_paint.gd")

func _initialize() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _luma(image: Image, camera: Camera3D, at: Vector3) -> float:
    var screen := camera.unproject_position(at) * Vector2(image.get_size()) / root.get_visible_rect().size
    var xy := Vector2i(screen)
    var total := 0.0
    for dx in range(-1, 2):
        for dy in range(-1, 2):
            total += image.get_pixel(xy.x+dx, xy.y+dy).get_luminance()
    return total / 9.0

func _run() -> void:
    if DisplayServer.get_name() == "headless":
        printerr("FAIL: receiver readback requires a display and the Compatibility renderer")
        quit(1)
        return
    # Let the dummy audio driver release its menu-music playback before this
    # short render-only process exits.
    var music := root.get_node_or_null("Music/Background music") as AudioStreamPlayer
    if music != null:
        music.stop()
    var track := NitroDriftTrack.new()
    track.with_props = false
    var line: Array[Vector2] = [Vector2(0, 60), Vector2(0, 20), Vector2(0, -20), Vector2(0, -60)]
    track.build_from_samples(line, 7.0, false)
    track._build_environment()
    # Include a real centre dash and a non-overlapping OUTSIDE zone on this
    # fixture so a single shadow crosses both types of paint and both kerbs.
    track.road_style = "road"
    track.event_layout = {"zones":[{"a":48.0, "b":72.0, "d":1.8, "band":1.2, "kind":"OUTSIDE"}]}
    PAINT.build(track)
    root.add_child(track)
    var env := ENV.new()
    env.bind(track)
    env.apply(TIME.Preset.DAY, false)

    var camera := Camera3D.new()
    root.add_child(camera)
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 15.0
    camera.far = 45.0
    camera.position = Vector3(0, 20, 0)
    camera.look_at(Vector3.ZERO, Vector3.FORWARD)
    camera.current = true
    var caster := MeshInstance3D.new()
    var bar := BoxMesh.new()
    bar.size = Vector3(40, 0.15, 7)
    caster.mesh = bar
    caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    root.add_child(caster)
    var to_sun := env._sun.global_basis.z
    caster.position = to_sun * (4.0 / to_sun.y)
    caster.hide()
    var clear := await _frame()
    caster.show()
    var shadowed := await _frame()

    var probes := {
        "left blue": Vector3(-5.9, 0.074, -1.4), "right blue": Vector3(5.9, 0.074, -1.4),
        "left white": Vector3(-5.9, 0.074, 1.4), "right white": Vector3(5.9, 0.074, 1.4),
        "asphalt": Vector3(-2, 0.05, -1.4), "drift zone": Vector3(1.8, 0.081, -1.4),
        "centre dash": Vector3(0, 0.081, -1.4), "edge line": Vector3(4.93, 0.066, -1.4),
        "barrier top": Vector3(7.3, 1.30, -1.4), "shoulder": Vector3(8.6, 0.018, -1.4),
        "ground": Vector3(11.5, -0.08, -1.4),
    }
    var failed := PackedStringArray()
    for key in probes:
        var lit := _luma(clear, camera, probes[key])
        var shade := _luma(shadowed, camera, probes[key])
        print("RECEIVER %s clear=%.3f shadow=%.3f" % [key, lit, shade])
        if lit - shade < 0.035:
            failed.append(key)
    var out := OS.get_environment("OUT_DIR")
    if out != "":
        DirAccess.make_dir_recursive_absolute(out)
        if shadowed.save_png(out.path_join("shadow-receivers.png")) != OK:
            failed.append("capture write")
    caster.free()
    camera.free()
    track.free()
    if failed.is_empty():
        print("PASS: directional shadow crosses all %d receiver probes" % probes.size())
    else:
        printerr("FAIL: receiver probe: " + ", ".join(failed))
    quit(0 if failed.is_empty() else 1)
