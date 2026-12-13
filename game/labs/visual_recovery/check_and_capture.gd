extends SceneTree
## -- --validate-only runs CPU/resource invariants without claiming rendered evidence.
## -- --capture-dir /absolute/path captures matched native Godot images and metadata.
const LAB = preload("res://labs/visual_recovery/visual_recovery.tscn")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    var validation_only := "--validate-only" in args
    var capture_index := args.find("--capture-dir")
    if not validation_only and capture_index < 0:
        push_error("Choose --validate-only or --capture-dir /absolute/path.")
        quit(2)
        return
    if not validation_only and DisplayServer.get_name() == "headless":
        push_error("Image capture requires a native rendering display. Headless is not visual evidence.")
        quit(2)
        return
    var lab := LAB.instantiate()
    root.add_child(lab)
    await process_frame
    var invariant_results: Dictionary = lab.fixture.validate_invariants()
    var pose: Transform3D = lab.car.transform
    var original_shader: Shader = lab.original_body.shader
    var candidate_shader: Shader = lab.lit_body.shader
    var body_pass := true
    for combination in [Vector2i(0,0), Vector2i(1,0), Vector2i(0,1), Vector2i(1,1)]:
        lab.set_mode(bool(combination.x), bool(combination.y))
        body_pass = body_pass and lab.car.transform == pose
        body_pass = body_pass and lab.car.paint_material.shader == (candidate_shader if combination.y else original_shader)
    var controls_before: bool = lab.golden
    lab.set_daylight(true)
    body_pass = body_pass and not lab.golden
    lab.set_daylight(false)
    body_pass = body_pass and lab.golden
    lab.set_daylight(not controls_before)
    lab.set_mode(false, false)
    var result := {"snow": invariant_results, "material_switch_and_pose": body_pass, "manifest": lab.manifest()}
    print(JSON.stringify(result, "  "))
    if not invariant_results.get("pass", false) or not body_pass:
        quit(1)
        return
    if validation_only:
        print("PASS: CPU fixture, stable mesh, unchanged map, body switches and scene assembly. GPU pixels/Android NOT RUN.")
        quit(0)
        return
    if capture_index + 1 >= args.size() or not args[capture_index + 1].is_absolute_path():
        push_error("Capture destination must be an absolute directory.")
        quit(2)
        return
    var output: String = args[capture_index + 1]
    var directory_error := DirAccess.make_dir_recursive_absolute(output)
    if directory_error != OK:
        push_error("Cannot create capture directory: " + error_string(directory_error))
        quit(2)
        return
    lab.controls.visible = false
    var captures: Array[Dictionary] = []
    # Four independent treatments in one camera; then geometric detail and day controls.
    var shots := [
        ["01_shaded_gold", 0, false, false, false],
        ["02_volume_gold", 0, true, false, false],
        ["03_material_gold", 0, false, true, false],
        ["04_combined_gold", 0, true, true, false],
        ["05_shaded_low", 1, false, false, false],
        ["06_volume_low", 1, true, false, false],
        ["07_shaded_day", 0, false, false, true],
        ["08_combined_day", 0, true, true, true]
    ]
    for shot in shots:
        lab.set_camera(shot[1])
        lab.set_mode(shot[2], shot[3])
        lab.set_daylight(shot[4])
        for frame in 12:
            await process_frame
        await RenderingServer.frame_post_draw
        var frame_image := root.get_texture().get_image()
        if frame_image == null or frame_image.is_empty():
            push_error("Renderer returned an empty image; no evidence claimed.")
            quit(1)
            return
        var filename: String = shot[0] + ".png"
        var save_error := frame_image.save_png(output.path_join(filename))
        if save_error != OK:
            push_error("Failed to save image: " + error_string(save_error))
            quit(1)
            return
        var record: Dictionary = lab.manifest()
        record["file"] = filename
        record["sha256"] = FileAccess.get_sha256(output.path_join(filename))
        record["width"] = frame_image.get_width()
        record["height"] = frame_image.get_height()
        record["visual_acceptance"] = "REVIEW_REQUIRED"
        captures.append(record)
        print("CAPTURE ", filename)
    var manifest_file := FileAccess.open(output.path_join("capture_manifest.json"), FileAccess.WRITE)
    if manifest_file == null:
        push_error("Cannot write capture manifest.")
        quit(1)
        return
    manifest_file.store_string(JSON.stringify({"captures": captures, "captured_at_utc": Time.get_datetime_string_from_system(true)}, "  "))
    quit(0)
