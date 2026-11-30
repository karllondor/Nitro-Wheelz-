extends SceneTree
## v0.1.63 task 03 (issue #49) developer capture (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir LABEL=before xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1200x540 --script res://tests/capture_driftwood_ground.gd
## Opens Driftwood Circuit in a real race, parks the car at the track samples that lie
## furthest north / south / east / west and saves the TOP-DOWN and CHASE views in DAY and
## NIGHT. Prints the ground mesh AABB against the track (+ verge, barrier and props) bounds.
const RACE = preload("res://scenes/race.tscn")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const TRACK := "res://tracks/driftwood_circuit.json"

var out := OS.get_environment("OUT_DIR")
var label := OS.get_environment("LABEL")

func _initialize() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _run() -> void:
    if out == "":
        out = "user://driftwood_ground"
    if label == "":
        label = "run"
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    var race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.touch.hide()
    var track = race.track
    var ground := track.get_node_or_null("Ground outside track") as MeshInstance3D
    var box := ground.get_aabb() if ground != null else AABB()
    if ground != null:
        box.position += ground.global_position
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    for p in track.left_edge + track.right_edge:
        lo = lo.min(p)
        hi = hi.max(p)
    print("CAPTURE ground AABB x %.1f..%.1f z %.1f..%.1f | road edges x %.1f..%.1f z %.1f..%.1f | trees %d"
        % [box.position.x, box.end.x, box.position.z, box.end.z, lo.x, hi.x, lo.y, hi.y, track.tree_positions.size()])
    var n: int = track.centerline.size()
    var picks := {"north": 0, "south": 0, "east": 0, "west": 0}
    for i in n:
        var c: Vector2 = track.centerline[i]
        if c.y < track.centerline[picks.north].y: picks.north = i
        if c.y > track.centerline[picks.south].y: picks.south = i
        if c.x > track.centerline[picks.east].x: picks.east = i
        if c.x < track.centerline[picks.west].x: picks.west = i
    for where in picks:
        var i: int = picks[where]
        var c: Vector2 = track.centerline[i]
        var t: Vector2 = (track.centerline[(i + 1) % n] - c).normalized()
        race.model.reset(c, atan2(t.x, -t.y))
        race._update_visuals()
        race._snap_cameras()
        print("CAPTURE %s sample %d at (%.1f, %.1f)" % [where, i, c.x, c.y])
        for camera in ["top", "chase"]:
            if (camera == "chase") != (race.camera_mode == 1):
                race._toggle_camera()
            for preset in [TIME.Preset.DAY, TIME.Preset.NIGHT]:
                race._apply_time_of_day(preset)
                race._snap_cameras()
                for k in 20:
                    await process_frame
                var img := await _frame()
                img.save_png(out.path_join("%s-%s-%s-%s.png" % [label, where, camera, TIME.LABELS[preset].to_lower().replace(" ", "-")]))
    print("PASS: Driftwood ground capture written to %s" % out)
    quit()
