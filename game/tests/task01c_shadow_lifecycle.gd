extends SceneTree
## GL integration check. Run in isolated user data with a qualified 960x540
## HIGH trial and HIGH selected. See the handoff for the policy fixture used on
## llvmpipe. The normal race code owns every shadow setter in this test.
const RACE := preload("res://scenes/race.tscn")
const RQ := preload("res://scripts/lighting/render_quality.gd")

func _initialize() -> void:
    call_deferred("_run")

func _settle() -> void:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw

func _run() -> void:
    if DisplayServer.get_name() == "headless" or root.size != Vector2i(960, 540):
        printerr("FAIL: expected a 960x540 Compatibility display")
        quit(1)
        return
    var original := [root.msaa_3d, root.scaling_3d_scale]
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/testandori_raceway.json")
    var race = RACE.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    await _settle()
    var env = race.race_environment
    var applied := []
    var image_settings := [root.msaa_3d, root.scaling_3d_scale]
    for dimensions in [Vector2i(960, 540), Vector2i(1040, 580), Vector2i(960, 540)]:
        root.size = dimensions
        await _settle()
        var d: Dictionary = env.describe()
        applied.append(d.get("atlas_submitted_px"))
        if d.resolved != "HIGH" or d.atlas_observed_px != null or [root.msaa_3d, root.scaling_3d_scale] != image_settings:
            printerr("FAIL: resize changed the image profile or misreported allocation")
            quit(1)
            return
    race.free()
    # Draw a shadowed scene without binding another race. The GL observer can
    # now see whether leaving the race released the large global atlas.
    var light := DirectionalLight3D.new()
    light.shadow_enabled = true
    root.add_child(light)
    var box := MeshInstance3D.new()
    box.mesh = BoxMesh.new()
    root.add_child(box)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 0, 5)
    root.add_child(camera)
    camera.current = true
    await _settle()
    var ok := applied == [8192, 4096, 8192] and original == [root.msaa_3d, root.scaling_3d_scale]
    if ok:
        print("PASS: HIGH atlas submissions follow the tested window ", applied, ", viewport restored on exit")
    else:
        printerr("FAIL: unexpected atlas submissions or viewport restoration ", applied)
    quit(0 if ok else 1)
