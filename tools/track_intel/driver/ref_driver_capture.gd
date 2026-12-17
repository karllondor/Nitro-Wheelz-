extends SceneTree
## #161 Phase D · Content capture of an ASSESSED AI driver run (Godot Movie Maker, real rendering, the game's own
## engine / tyre audio; no music). The real nti_ref_race scene, the frozen plan, the same driver and profile
## numbers as the assessment (ref_train.gd --mode assess --controller mpc). The run's trace hash is computed exactly
## as the assessment computes it, so the video can be matched to the assessed run (HASH line).
##   xvfb-run -a -s "-screen 0 1080x1920x24" godot --path game --rendering-driver opengl3 --resolution 1080x1920 \
##       --write-movie <out>.avi --fixed-fps 60 --script <abs>/tools/track_intel/driver/ref_driver_capture.gd -- \
##       --track REF-01 --car a86_kaiju --plan <frozen plan json> [--camera 0] [--quality HIGH] [--result-panel hide|show]

const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const PLAN = preload("res://scripts/track_intel/driver/nti_ref_plan.gd")
const REF_SESSION = preload("res://scripts/track_intel/driver/nti_ref_pro_session.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const OVERRIDES := {"clearance_m": 0.35, "line_pull": 0.05}    # = the assessment's (ref_train.gd defaults)

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
    _run.call_deferred()

func _mark(tag: String, extra := "") -> void:
    print("%s frame=%d physics=%d %s" % [tag, Engine.get_frames_drawn(), Engine.get_physics_frames(), extra])

func _run() -> void:
    # offline Movie Maker frames are slow (software GL): AUTO would step down, so the production profile is pinned
    var q := DEV.RENDER_QUALITY_NAMES.find(_arg("--quality", "HIGH"))
    if q >= DEV.RENDER_PROFILE_BASE and q < DEV.RENDER_LAB_BASE:
        DEV.set_render_quality(q)
    print("CAPTURE quality option %d %s" % [DEV.render_quality(), DEV.RENDER_QUALITY_NAMES[DEV.render_quality()]])
    var plan: Dictionary = PLAN.from_json(FileAccess.get_file_as_string(_arg("--plan", "")))
    if plan.is_empty():
        print("ERROR: no plan")
        quit(1)
        return
    var path := ""
    for t in HUB.TRACKS:
        if str(t["ref"]) == _arg("--track", "REF-01"):
            path = t["path"]
    ProjectSettings.set_setting("nitro/selected_track", path)
    ProjectSettings.set_setting("nitro/car_variant", _arg("--car", "a86_kaiju"))
    ProjectSettings.set_setting("nitro/ref_lab/recorder", false)
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    var cfg := ConfigFile.new()
    cfg.set_value("camera", "mode", int(_arg("--camera", "0")))
    cfg.save("user://nitro_camera.cfg")
    change_scene_to_file(RACE_SCENE)
    await scene_changed
    var race = current_scene
    var session = race.get_node("NTI reference session")
    while not session.built:
        await process_frame
    var sess = REF_SESSION.new()
    sess.attach_reference(race, "PRO", 1, "mpc", race.track.layout, plan, OVERRIDES)
    _mark("CLIP_START", "AI driver (#161 Phase D, frozen plan) %s" % plan.get("car", ""))
    var m = race.model
    var hide_panel := _arg("--result-panel", "hide") == "hide"
    var hash_rows := []
    var tick := 0
    var t := 0.0
    while t < 150.0:
        await physics_frame
        if not race.is_physics_processing():
            continue
        t += 1.0 / 120.0
        tick += 1
        # The #157 isolation flag (race.results_open = true, so no record / results write) also makes the LAB session
        # open its REFERENCE RESULT panel at the start, frozen at NOT_STARTED / 0.0 for the whole run. The capture
        # closes it the way its own HIDE THIS PANEL button does (UI only, the run is unchanged: same trace hash).
        if hide_panel and session.results_panel != null and session.results_panel.visible:
            session.results_panel.visible = false
            _mark("PANEL_HIDDEN")
        if tick % 12 == 0:
            hash_rows.append([snappedf(m.position.x, 0.001), snappedf(m.position.y, 0.001), snappedf(m.drift_angle, 0.01)])
        if race.finished:
            break
    _mark("FINISH" if race.finished else "TIMEOUT", "sim %.2f s" % t)
    print("HASH %s contacts %d" % [JSON.stringify(hash_rows).sha256_text(), int(race.wall_collision_count)])
    sess.detach()
    for i in 150:              # 2.5 s of the finish on screen
        await process_frame
    _mark("CLIP_END")
    quit(0)
