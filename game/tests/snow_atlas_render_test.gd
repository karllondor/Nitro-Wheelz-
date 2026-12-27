extends SceneTree
## Native Compatibility regression for texture-array updates, height isolation
## and streaming. Run with a display and OUT_DIR to retain the original PNGs.
const Winter = preload("res://scripts/winter/winter_world.gd")
var failed := false
var folder := ""
var world := Node3D.new()
var winter: Winter
var top: MeshInstance3D

func _initialize() -> void:
    run.call_deferred()

func pavement(height: float, textured: bool) -> MeshInstance3D:
    var plane := MeshInstance3D.new()
    plane.set_meta("snow_pavement", true)
    var material := StandardMaterial3D.new()
    if textured:
        var m := PlaneMesh.new()
        m.size = Vector2(16,16)
        plane.mesh = m
        material.albedo_texture = preload("res://assets/surfaces/asphalt.webp")
    else:
        # Same representation as the Crossover deck: vertex colours and no UV
        # array. A test made from two UV-bearing PlaneMeshes missed black roads.
        var surface := SurfaceTool.new()
        surface.begin(Mesh.PRIMITIVE_TRIANGLES)
        surface.set_normal(Vector3.UP)
        surface.set_color(Color("#454b50"))
        for pt: Vector2 in [Vector2(-8,-8),Vector2(8,-8),Vector2(-8,8),
                Vector2(8,-8),Vector2(8,8),Vector2(-8,8)]:
            surface.add_vertex(Vector3(pt.x, 0, pt.y))
        plane.mesh = surface.commit()
        material.vertex_color_use_as_albedo = true
    plane.position.y = height
    plane.material_override = material
    world.add_child(plane)
    return plane

func drive(ground_cm: int, x_shift: int, laps: int) -> void:
    for lap in laps:
        for tyre in [-90, 90]:
            for i in range(-18,18):
                var x: int = tyre + x_shift
                var stamp := PackedInt32Array([x,ground_cm,i*20,x,ground_cm,(i+1)*20,105,315,192,80,140,0])
                winter.snow_map.apply_stamp(stamp)

func capture(label: String, focus: Vector3) -> String:
    winter.update_snow_view(focus, 1)
    for i in 3:
        await RenderingServer.frame_post_draw
    var image := root.get_texture().get_image()
    if not folder.is_empty() and image.save_png(folder.path_join(label+".png")) != OK:
        failed = true
    if label in ["upper-fresh", "lower-fresh"]:
        check(image.get_pixel(image.get_width()/2,image.get_height()/2).get_luminance() > 0.30,
            "Fresh snow must render on both textured and vertex-only road meshes.")
    var sha := HashingContext.new()
    sha.start(HashingContext.HASH_SHA256)
    sha.update(image.get_data())
    var digest := sha.finish().hex_encode()
    print("SNOW_ATLAS ", label, " ", digest, " ", winter.atlas.stats())
    return digest

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        push_error(message)

func run() -> void:
    if DisplayServer.get_name() == "headless":
        printerr("Run snow_atlas_render_test with a real GL display.")
        quit(1)
        return
    folder = OS.get_environment("OUT_DIR")
    if not folder.is_empty():
        DirAccess.make_dir_recursive_absolute(folder)
    root.add_child(world)
    var lower := pavement(0.0, true)
    top = pavement(4.5, false)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-43,-42,0)
    world.add_child(sun)
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 13.0
    world.add_child(camera)
    camera.position = Vector3(0,18,0.01)
    camera.look_at(Vector3.ZERO, Vector3.UP)
    camera.make_current()
    winter = Winter.new()
    var states: Array[Dictionary] = []
    winter.bind(world, states)
    check(lower.material_override.get_shader_parameter("textured_substrate") == true,
        "Textured routes must retain their pavement sampler.")
    check(top.material_override.get_shader_parameter("textured_substrate") == false,
        "Vertex-only decks must use their authored substrate without a UV fetch.")
    var upper_clean := await capture("upper-fresh", Vector3.UP*4.5)
    top.hide()
    var lower_clean := await capture("lower-fresh", Vector3.ZERO)
    drive(0,0,1)
    var first := await capture("first-pass", Vector3.ZERO)
    drive(0,0,9)
    var ten := await capture("ten-passes", Vector3.ZERO)
    check(first != lower_clean and ten != first, "First and tenth passes must have distinct rendered snow.")
    var uploads := winter.atlas.uploads
    var unchanged := await capture("same-state", Vector3.ZERO)
    check(unchanged == ten and uploads == winter.atlas.uploads, "An unchanged map must reuse its GPU pages.")
    top.show()
    var upper_after_lower := await capture("upper-after-lower", Vector3.UP*4.5)
    check(upper_after_lower == upper_clean, "A stroke below the bridge must not appear on the deck.")
    drive(450,190,4)
    var upper_driven := await capture("upper-driven", Vector3.UP*4.5)
    check(upper_clean != upper_driven, "The upper deck must receive upper-deck strokes.")
    top.hide()
    var lower_after_top := await capture("lower-after-upper", Vector3.ZERO)
    check(lower_after_top == ten, "A stroke on the deck must not appear on the lower road.")
    var away := await capture("streamed-out", Vector3(490,0,0))
    check(away == lower_clean, "Streaming out a region must release its lookup entries.")
    var returned := await capture("revisited", Vector3.ZERO)
    check(returned == ten, "Returning to an evicted region must reproduce identical native pixels.")
    world.free()
    winter = null
    await process_frame
    print("SNOW_ATLAS_RENDER ", "FAIL" if failed else "PASS")
    quit(int(failed))
