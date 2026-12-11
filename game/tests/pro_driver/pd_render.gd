extends SceneTree
## NITRO PRO DRIVER LAB (#157): film a SAVED driver replay (.nwr written by the production replay
## writer) through the REAL Replay Studio and its AUTO director cameras, start to finish, with no
## cuts, retakes, overlays or edits. Run with a rendering display and --write-movie, e.g.:
##   xvfb-run -s "-screen 0 1280x720x24" Godot --path game --resolution 1280x720 --fixed-fps 30 \
##     --write-movie OUT.avi --script res://tests/pro_driver/pd_render.gd -- --take take-N.nwr [--mode AUTO]
## The take is read from the isolated LAB profile's replay library (refuses outside a LAB profile).

const Store = preload("res://scripts/replay/replay_store.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
const LAB_MARKER := "user://NITRO_PRO_DRIVER_LAB_PROFILE"

func _initialize() -> void:
    _run.call_deferred()

func _arg(name: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(name)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _run() -> void:
    if not FileAccess.file_exists(LAB_MARKER):
        printerr("FAIL: refusing to run outside an isolated LAB profile")
        quit(2)
        return
    var take := Store.read(_arg("--take"))
    if take == null or DisplayServer.get_name() == "headless":
        push_error("pd_render needs a saved take in the LAB replay library and a rendering display.")
        quit(1)
        return
    NitroDevSettings.set_render_quality(9)
    var studio = preload("res://scenes/replay/studio.tscn").instantiate()
    studio.current_take = take
    root.add_child(studio)
    while studio.stage == null or studio.state != studio.PAUSED:
        await process_frame
    await process_frame
    var director: Director = studio.stage.director
    var mode := _arg("--mode", "AUTO")
    var modes := {"AUTO": Director.AUTO, "CHASE": Director.CHASE, "WIDE": Director.WIDE, "DRONE": Director.DRONE,
        "TRACKSIDE": Director.TRACKSIDE, "AERIAL": Director.AERIAL, "SIDE_PROFILE": Director.SIDE_PROFILE}
    director.select_mode(int(modes.get(mode, Director.AUTO)))
    if _arg("--ui", "0") != "1":
        studio.layer.hide()
        if is_instance_valid(studio.diagnostics):
            studio.diagnostics.hide()
    var duration := take.duration()
    print("PD_RENDER take=", _arg("--take"), " duration=", duration, " mode=", mode, " viewport=", root.get_visible_rect().size,
        " meta=", JSON.stringify(take.meta.get("pro_driver", {})))
    studio.seek(0.0)
    studio.play()
    var frames := 0
    var previous := -1
    while studio.seconds < duration - 0.02:
        await RenderingServer.frame_post_draw
        frames += 1
        if director.active != previous:
            print("PD_CUT ", Director.NAMES[director.active], " t=", snappedf(studio.seconds, 0.01))
            previous = director.active
        if studio.state != studio.PLAYING:
            if studio.seconds >= duration - 0.1:
                break
            studio.play()
        if frames > int((duration + 10.0) * 120.0):
            break
    print("PD_RENDER_END frames=", frames, " t=", snappedf(studio.seconds, 0.01))
    print("PASS: pd_render")
    quit(0)
