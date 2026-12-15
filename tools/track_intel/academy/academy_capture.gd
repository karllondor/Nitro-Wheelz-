extends SceneTree
## REF LAB 1.4 / #160 - in-game captures of the DRIVER ACADEMY overlay on the real Drift Park (rendered, not headless).
## For each exercise: the production chase view from the start line and a straight-down view of the whole exercise.
## Run: xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 \
##        --script <abs>/tools/track_intel/academy/academy_capture.gd -- --out <dir>

const LAYOUT = preload("res://scripts/park/park_layout.gd")
const ACADEMY = preload("res://scripts/track_intel/academy/nti_academy_session.gd")

func _initialize() -> void:
    _run.call_deferred()

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _shot(path: String) -> void:
    for k in 4:
        await process_frame
    await RenderingServer.frame_post_draw
    root.get_viewport().get_texture().get_image().save_png(path)
    print("SHOT ", path)

func _run() -> void:
    var out := _arg("--out", "user://academy_capture")
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/selected_track", LAYOUT.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting(ACADEMY.SETTING_EXERCISE, "sweeper_r56_track")
    change_scene_to_file("res://scenes/labs/nti_ref_academy.tscn")
    await scene_changed
    var race = current_scene
    var session = race.get_node("NTI driver academy")
    var t0 := Time.get_ticks_msec()
    while not session.built and Time.get_ticks_msec() - t0 < 120000:
        await process_frame
    for k in 30:
        await process_frame
    for i in session.exercises.size():
        session.select(i)
        var e: Dictionary = session.exercise()
        for k in 20:
            await process_frame
        await _shot(out.path_join("academy_%d_%s_chase.png" % [i + 1, e.id]))
        # straight-down view over the exercise's bounding box
        var lo := Vector2(INF, INF)
        var hi := Vector2(-INF, -INF)
        for p in e.centreline:
            lo = Vector2(minf(lo.x, p[0]), minf(lo.y, p[1]))
            hi = Vector2(maxf(hi.x, p[0]), maxf(hi.y, p[1]))
        var c := (lo + hi) * 0.5
        var span: float = maxf(hi.x - lo.x, (hi.y - lo.y) * 16.0 / 9.0) + float(e.width_m) + 24.0
        var cam := Camera3D.new()
        cam.projection = Camera3D.PROJECTION_ORTHOGONAL
        cam.size = span * 9.0 / 16.0
        cam.far = 400.0
        race.add_child(cam)
        cam.global_position = Vector3(c.x, 150.0, c.y)
        cam.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
        cam.make_current()
        await _shot(out.path_join("academy_%d_%s_top.png" % [i + 1, e.id]))
        cam.queue_free()
        for k in 3:
            await process_frame
    print("CAPTURE DONE")
    quit(0)
