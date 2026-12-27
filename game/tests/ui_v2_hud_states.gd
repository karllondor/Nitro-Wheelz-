extends SceneTree
## Live race/scorer/vehicle. Controlled poses make a specific transition and wall impact repeatable.
## Between pictures the physics clock is manual and the render clock is fixed at 60 Hz.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const Day = preload("res://scripts/lighting/time_of_day.gd")
const Protocol = preload("res://scripts/net/net_protocol.gd")
const Terrain = preload("res://scripts/world/terrain/terrain_catalog.gd")
const Field = preload("res://scripts/world/terrain/terrain_field.gd")
const Route = preload("res://scripts/world/terrain/terrain_track.gd")
const DT := 1.0/120.0
var race: Node3D
var out := OS.get_environment("OUT_DIR")
var report: Dictionary = {}
var errors: Array[String] = []

func _initialize() -> void:
    call_deferred("run")

func start(path: String) -> void:
    ProjectSettings.set_setting("nitro/selected_track", path)
    race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    race._apply_time_of_day(Day.Preset.DAY)
    race._update_visuals()
    race._snap_cameras()

func steps(n: int) -> void:
    for i in n:
        race._physics_process(DT)

func shot(name_: String, condition: bool) -> void:
    if not condition:
        errors.append(name_)
    for frame in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    var h = race.hud
    report[name_] = {"track":race.track.track_id,"camera":h.mode,"lighting":Day.LABELS[race.time_of_day],
        "park":h.park_mode,"speed_kmh":h.speed,"reverse":h.reversing,"angle":h.drift_degrees,
        "chain":h.drift_score,"multiplier":h.combo,"banked":h.score,"bank_progress":h.bank_progress,
        "time":h.race_time,"paused":h.paused,"events":h.score_events.duplicate(true),"flights":h._flights.duplicate(true)}
    if Style.profile_override == "mobile":
        if OS.get_cmdline_user_args().has("--digital-meter"):
            var voice = race.sfx.synth
            report[name_]["rpm"] = voice.rpm
            report[name_]["limit_rpm"] = voice.limit_rpm
            report[name_]["rev_fraction"] = h._rev_fraction()
            if h._dial.visible or not is_equal_approx(h._rev_fraction(),clampf(voice.rpm/voice.limit_rpm,0.0,1.0)):
                errors.append(name_+" digital RPM source")
        var bank: Dictionary = h._portrait_bank_event()
        if name_ == "06-banked":
            if bank.get("text","") != "BANKED  +%s" % Tokens.group(race.scorer.total):
                errors.append("portrait confirmation must match the secured score")
        elif name_ in ["03-drift","04-transition","05-banking","07-loss","11-restart"] and not bank.is_empty():
            errors.append(name_+" has an unrelated bank confirmation")
        report[name_]["bank_confirmation"] = bank.get("text","")
    if root.get_texture().get_image().save_png(out.path_join(name_+".png")) != OK:
        errors.append("write "+name_)
    print("STATE ", name_, " ", JSON.stringify(report[name_]))

func pose(slip: float) -> void:
    var t = race.track
    var i := mini(20,t.centerline.size()-2)
    var along: Vector2 = (t.centerline[i+1]-t.centerline[i]).normalized()
    race.model.reset(t.centerline[i],atan2(along.x,-along.y))
    race.model.velocity = along.rotated(deg_to_rad(slip))*24.0

func run() -> void:
    Style.profile_override = OS.get_environment("NW_PROFILE")
    if Style.profile_override == "mobile":
        Tokens.simulated_insets = Vector4(0,56,0,42)
    start("res://tracks/benchmark_oval.json")
    race.set_camera_mode(0,false)
    await shot("01-idle",race.hud.race_time == 0 and race.hud.speed == 0)
    Input.action_press("throttle")
    steps(180)
    Input.action_release("throttle")
    await shot("02-acceleration",race.hud.speed > 10 and race.hud.race_time > 0)
    race.set_camera_mode(1,false)
    for frame in 45:
        pose(32)
        steps(1)
    await shot("03-drift",race.hud.drift_score > 0 and race.hud.score == 0)
    pose(-36)
    steps(1)
    await shot("04-transition",race.scorer.transitions == 1 and race.hud.combo > 1)
    pose(0)
    steps(50)
    await shot("05-banking",race.hud.bank_progress > 0.2 and race.hud.score == 0)
    steps(61)
    await shot("06-banked",race.scorer.chains_banked == 1 and race.hud.score > 0)
    var secured: int = race.hud.score
    for i in 30:
        pose(28)
        steps(1)
    var origin: Vector2 = race.model.position
    var side: Vector2 = race.model.right()
    var edge: float = race.track.sample_info(origin).width
    race.model.reset(origin+side*(edge-1.5),atan2(side.x,-side.y))
    race.model.velocity = side*18
    steps(1)
    await shot("07-loss",race.scorer.chains_lost == 1 and race.hud.score == secured)
    race._restart()
    Input.action_press("brake")
    steps(240)
    Input.action_release("brake")
    race.set_camera_mode(2,false)
    race._apply_time_of_day(Day.Preset.NIGHT)
    await shot("08-night-reverse",race.hud.reversing and race.hud.speed > 0)
    race._toggle_pause()
    await shot("09-pause",race.paused)
    race._toggle_pause()
    await shot("10-resume",not race.paused and race.hud.reversing)
    race._restart()
    await shot("11-restart",race.hud.speed < 0.01 and race.hud.score == 0 and race.hud.race_time == 0)
    race.queue_free()
    await process_frame
    var field := Field.new("jp_touge",7)
    field.bake()
    var route := Route.generate_route(Route.new_grid(),field,Terrain.descriptor("jp_touge",7),7)
    if route.ok:
        var path := "user://nitro_track_task03_touge.json"
        var f := FileAccess.open(path,FileAccess.WRITE)
        f.store_string(JSON.stringify(route.data))
        f.close()
        start(path)
        Input.action_press("throttle")
        steps(120)
        Input.action_release("throttle")
        await shot("12-open-route",not race.hud.closed_loop and race.hud.speed > 0 and race.hud.point_at_progress(1).is_equal_approx(race.track.centerline[-1]))
        race.queue_free()
        await process_frame
    else:
        errors.append("route generation")
    ProjectSettings.set_setting("nitro/park_mode","free")
    start(Protocol.PARK_PATH)
    Input.action_press("throttle")
    steps(120)
    Input.action_release("throttle")
    await shot("13-park",race.hud.park_mode and not race.hud.shows_local_targets() and race.hud.speed > 0)
    if Style.profile_override == "mobile":
        race.park.toggle_tutorial()
        var lesson: Dictionary = race.hud._instrument_layout()
        if not race.park.guide.card_visible() or lesson.gauge_centre != lesson.coach_dial_centre:
            errors.append("lesson card and dial")
        race.park.toggle_tutorial()
        var free_drive: Dictionary = race.hud._instrument_layout()
        if race.park.guide.card_visible():
            errors.append("guide still visible in free drive")
        if OS.get_cmdline_user_args().has("--digital-meter"):
            if lesson.speed != lesson.digital_meter or free_drive.speed != free_drive.digital_meter:
                errors.append("Park digital meter above steering")
        elif free_drive.speed.position.y < free_drive.camera.end.y or free_drive.speed.position.x <= free_drive.score.end.x:
            errors.append("free drive analog dial")
    race.queue_free()
    await process_frame
    var f := FileAccess.open(out.path_join("states.json"),FileAccess.WRITE)
    f.store_string(JSON.stringify({"profile":Style.profile_override,"states":report,"failed":errors},"  "))
    f.close()
    if errors.is_empty():
        print("PASS: race, driving model, scorer, open route and Park state captures")
    else:
        printerr("FAIL: ",errors)
    quit(0 if errors.is_empty() else 1)
