extends SceneTree
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · Content Lab capture (Godot Movie Maker, real rendering + the
## game's own engine / tyre audio mix; no music: the LAB has no Music autoload and none is started here).
##   drive   the real LAB race scene on a reference track: production physics, production race camera,
##           reference overlay on, recorder on. Inputs come from a SCRIPTED LAB TEST DRIVER that follows
##           the official reference line (pure pursuit + speed cap): it is labelled as such everywhere and
##           is NOT Owner driving and not a drift AI.
##   replay  the GENUINE NWR of such a run, opened in the production Replay Studio on the same venue and
##           shown through the director cameras (Graphic Overhead, Aerial Establishing, Rear Drone, Front
##           Drone, Trackside) - the production replay path, nothing re-simulated or faked.
## Prints CLIP_START / CLIP_END / CAM markers with the drawn frame number for trimming.
##   xvfb-run godot --path game --resolution 1080x1920 --write-movie out.avi --fixed-fps 60 \
##       --script res://tests/track_intel/nti_reference_capture.gd -- --mode drive --track REF-05 --car a86_kaiju

const HUB = preload("res://scripts/track_intel/reference/nti_ref_lab_hub.gd")
const RUNS = preload("res://scripts/track_intel/reference/nti_run_store.gd")
const STORE = preload("res://scripts/replay/replay_store.gd")
const STUDIO = preload("res://scripts/replay/replay_studio.gd")
const DIRECTOR = preload("res://scripts/replay/replay_director.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const RACE_SCENE := "res://scenes/labs/nti_ref_race.tscn"
const HUB_SCENE := "res://scenes/labs/nti_ref_lab_hub.tscn"

func _arg(n: String, fallback := "") -> String:
    var a := OS.get_cmdline_user_args()
    var i := a.find(n)
    return a[i + 1] if i >= 0 and i + 1 < a.size() else fallback

func _initialize() -> void:
    _run.call_deferred()

func _path_of(ref: String) -> String:
    for t in HUB.TRACKS:
        if t["ref"] == ref:
            return t["path"]
    return ""

func _mark(tag: String, extra := "") -> void:
    print("%s frame=%d physics=%d %s" % [tag, Engine.get_frames_drawn(), Engine.get_physics_frames(), extra])

func _run() -> void:
    var mode := _arg("--mode", "drive")
    # Offline Movie Maker frames are slow (software GL): AUTO would step down to LOW, so the capture pins
    # the production profile chosen with --quality (default HIGH) through the DEVELOPER setting API.
    var q := DEV.RENDER_QUALITY_NAMES.find(_arg("--quality", "HIGH"))
    if q >= DEV.RENDER_PROFILE_BASE and q < DEV.RENDER_LAB_BASE:
        DEV.set_render_quality(q)
    print("CAPTURE quality option %d %s" % [DEV.render_quality(), DEV.RENDER_QUALITY_NAMES[DEV.render_quality()]])
    if mode == "hub":
        await _hub_tour()
        quit(0)
        return
    var ref := _arg("--track", "REF-05")
    ProjectSettings.set_setting("nitro/selected_track", _path_of(ref))
    ProjectSettings.set_setting("nitro/car_variant", _arg("--car", "a86_kaiju"))
    ProjectSettings.set_setting("nitro/ref_lab/mode", "event")
    ProjectSettings.set_setting("nitro/ref_lab/recorder", mode == "drive")
    ProjectSettings.set_setting("nitro/ref_lab/show_line", _arg("--line", "on") == "on")
    ProjectSettings.set_setting("nitro/ref_lab/show_zones", true)
    ProjectSettings.set_setting("nitro/ref_lab/show_bands", _arg("--bands", "off") == "on")
    ProjectSettings.set_setting("nitro/ref_lab/show_score", true)
    var cfg := ConfigFile.new()
    cfg.set_value("camera", "mode", int(_arg("--camera", "1")))
    cfg.save("user://nitro_camera.cfg")
    change_scene_to_file(RACE_SCENE)
    await scene_changed
    var race = current_scene
    while not race.venue_ready:
        await process_frame
    var session = race.get_node("NTI reference session")
    while not session.built:
        await process_frame
    if mode == "drive":
        await _drive(race, float(_arg("--seconds", "90")))
    else:
        await _replay(race)
    quit(0)

## LAB test driver on the official reference line (not Owner driving).
func _autopilot(race, layout) -> void:
    var m = race.model
    var pts: PackedVector2Array = layout.ref_world
    var best := 0
    var bd := INF
    var lo := maxi(0, int(race.get_meta("ap_i", 0)) - 5)
    for i in range(lo, mini(pts.size(), lo + 60)):
        var d: float = pts[i].distance_squared_to(m.position)
        if d < bd:
            bd = d
            best = i
    race.set_meta("ap_i", best)
    var v: float = m.speed_mps()
    var ahead := int(clampf(3.0 + 0.3 * v, 3.0, 12.0))   # reference points are 2 m apart
    var target: Vector2 = pts[mini(pts.size() - 1, best + ahead)]
    var fwd := Vector2(sin(m.heading), -cos(m.heading))
    var to: Vector2 = (target - m.position).normalized()
    var err: float = atan2(fwd.x * to.y - fwd.y * to.x, fwd.dot(to))
    var steer := clampf(err * 2.4, -1.0, 1.0)
    Input.action_release("steer_left")
    Input.action_release("steer_right")
    if steer > 0.001:
        Input.action_press("steer_right", steer)
    elif steer < -0.001:
        Input.action_press("steer_left", -steer)
    var turn := 0.0
    for k in range(best, mini(pts.size() - 2, best + 15)):
        var a: Vector2 = (pts[k + 1] - pts[k]).normalized()
        var b: Vector2 = (pts[k + 2] - pts[k + 1]).normalized()
        turn += absf(atan2(a.x * b.y - a.y * b.x, a.dot(b)))
    var v_cap := clampf(17.0 - turn * 6.5, 7.5, 17.0)
    if v < v_cap:
        Input.action_press("throttle", 0.6)
        Input.action_release("brake")
    elif v > v_cap + 2.0:
        Input.action_release("throttle")
        Input.action_press("brake", 0.5)
    else:
        Input.action_press("throttle", 0.2)
        Input.action_release("brake")

func _drive(race, max_s: float) -> void:
    _mark("CLIP_START", "drive")
    var sim0: int = Engine.get_physics_frames()
    var layout = race.track.layout
    while Engine.get_physics_frames() - sim0 < int(max_s * 120.0):
        await physics_frame
        _autopilot(race, layout)
        if race.finished:
            break
    for a in ["steer_left", "steer_right", "throttle", "brake", "handbrake"]:
        Input.action_release(a)
    _mark("FINISH" if race.finished else "TIMEOUT")
    # keep the finish + results panel on screen for a moment
    for i in 150:
        await process_frame
    _mark("CLIP_END")
    var runs := RUNS.list_runs()
    if not runs.is_empty():
        RUNS.set_owner(runs[0]["run_id"], "UNCLASSIFIED", "LAB scripted test driver for Content Lab capture (pure pursuit on the official reference line): not Owner driving, not training data")
        print("RUN %s" % JSON.stringify(runs[0]))

func _replay(race) -> void:
    var src := _arg("--take", "")
    DirAccess.make_dir_recursive_absolute(STORE.DIR)
    var dst := STORE.DIR.path_join("take-990002.nwr")
    DirAccess.copy_absolute(src, ProjectSettings.globalize_path(dst))
    var take = STORE.read("take-990002.nwr")
    if take == null:
        push_error("replay: cannot read %s (%s)" % [src, STORE.last_error])
        return
    # the production venue the take was recorded on: no LAB overlay in the cinematic shots
    var session = race.get_node("NTI reference session")
    if session.overlay != null:
        session.overlay.visible = _arg("--overlay", "off") == "on"
    session.hud_layer.visible = false
    STUDIO._watch_host(race, take)
    var studio: Node = race.get_node("ReplayStudio")
    while studio.stage == null or studio.bar == null:
        await process_frame
    for i in 30:
        await process_frame
    var cams := _arg("--cams", "GRAPHIC,AERIAL,DRONE,FRONT_DRONE,TRACKSIDE").split(",")
    var per := float(_arg("--per", "12"))
    var dur: float = take.duration()
    var t0 := float(_arg("--from", "0"))
    var names := {"GRAPHIC": DIRECTOR.GRAPHIC, "AERIAL": DIRECTOR.AERIAL, "DRONE": DIRECTOR.DRONE,
        "FRONT_DRONE": DIRECTOR.FRONT_DRONE, "TRACKSIDE": DIRECTOR.TRACKSIDE}
    if studio.has_method("_slide"):
        studio._slide(false)
    studio.layer.visible = _arg("--controls", "off") == "on"
    _mark("CLIP_START", "replay duration %.2f s" % dur)
    var t := t0
    for c in cams:
        if t >= dur - 1.0:
            t = t0
        studio.stage.director.mode = names[c]
        studio.seek(t)
        studio.play()
        _mark("CAM", "%s %s at %.2f s" % [c, DIRECTOR.NAMES[names[c]], t])
        var end := Time.get_ticks_msec()
        var frames := int(per * 60.0)
        for i in frames:
            await process_frame
        t += per
    _mark("CLIP_END")

## The LAB hub as the Owner sees it: menu, pack selector, validator pages for every track, runs list.
func _hub_tour() -> void:
    change_scene_to_file(HUB_SCENE)
    await scene_changed
    var hub = current_scene
    var hold := int(float(_arg("--per", "3")) * 60.0)
    _mark("CLIP_START", "hub")
    var steps: Array = [["menu", func(): hub.show_menu()], ["pack", func(): hub.show_pack()]]
    for i in HUB.TRACKS.size():
        steps.append(["validator %s" % HUB.TRACKS[i]["ref"], func(): hub.show_validator(i)])
    steps.append(["runs", func(): hub.show_runs()])
    steps.append(["menu", func(): hub.show_menu()])
    for st in steps:
        (st[1] as Callable).call()
        _mark("PAGE", st[0])
        for f in hold:
            await process_frame
    _mark("CLIP_END")
