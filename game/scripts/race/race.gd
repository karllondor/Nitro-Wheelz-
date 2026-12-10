extends Node3D
## Nitro Wheelz v0.1 driving laboratory: one original Japanese-style circuit.
## Authoritative vehicle state is planar; camera/visuals never modify the physics.

const TIME = preload("res://scripts/lighting/time_of_day.gd")
const DRIVE_TELEMETRY = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const ENVIRONMENT = preload("res://scripts/lighting/race_environment.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TRACK = preload("res://scripts/world/drift_track.gd")
const PARK_TRACK = preload("res://scripts/park/park_track.gd")
const PARK_LAYOUT = preload("res://scripts/park/park_layout.gd")
const PARK = preload("res://scripts/park/park_controller.gd")
const NET_RACE = preload("res://scripts/net/net_race.gd")
const EDIT_TOOLS = preload("res://scripts/world/track_edit_tools.gd")
const TOUCH_DIAG = preload("res://scripts/ui/touch_diagnostics.gd")
const DRIVE = preload("res://scripts/driving/drive_model.gd")
const HUD = preload("res://scripts/ui/race_hud.gd")
const HUD_STYLE = preload("res://scripts/ui/hud_style.gd")
const DESKTOP_ACTIONS = preload("res://scripts/ui/race_desktop_actions.gd")
const RESULTS = preload("res://scripts/ui/race_results.gd")
const SKID_RIBBONS = preload("res://scripts/race/tyre_mark_ribbons.gd")
const TOUCH = preload("res://scripts/ui/race_touch.gd")
const PAUSE_VIEW = preload("res://scripts/ui/race_pause.gd")
const LADA = preload("res://scripts/vehicles/lada_lowpoly.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const AUDIO = preload("res://scripts/audio/drive_audio.gd")
const SCORER = preload("res://scripts/race/drift_scorer.gd")
const PHYS_DEV = preload("res://scripts/world/terrain/physics_dev.gd")
const DEV_SETTINGS = preload("res://scripts/dev_settings.gd")

const ReplayRecorder = preload("res://scripts/replay/replay_recorder.gd")
var replay_recorder: ReplayRecorder
var venue_ready := false

const Season = preload("res://scripts/winter/season.gd")
const SnowDrive = preload("res://scripts/winter/surface_drive.gd")
const WinterFX = preload("res://scripts/winter/winter_fx.gd")
var season := Season.Id.SUMMER
var snow_drive: SnowDrive
const SnowPass = preload("res://scripts/winter/snow_pass.gd")
var snow_pass: SnowPass
var winter_fx: WinterFX
var powder := 0.0
var powder_clock := 0.0
var snow_phase := 0.0
var rear_wheels: Array[Node3D] = []

var model: NitroDriveModel
var sfx: NitroDriveAudio
var track: NitroDriftTrack
## NITRO WHEELZ PARK (issue #27): the controller exists only on the Park pad.
var park: Node = null
## LOCAL MULTIPLAYER (issue #31): exists only while a multiplayer session starts a race; solo play never creates it.
var net: Node = null
var car_root: Node3D
var lamps = LAMPS.new()
var race_environment = ENVIRONMENT.new()
var time_of_day := TIME.Preset.DAY
var pause_menu: NitroPauseMenu
var front_wheels: Array[Node3D] = []
var overhead: Camera3D
var chase: Camera3D
var touch: NitroRaceTouch
var desktop_actions: NitroRaceDesktopActions
var hud: NitroRaceHUD
var quick_panel: CanvasLayer
var pause_layer: CanvasLayer
var results_layer: CanvasLayer
var results_open: bool = false
const CAMERA_NAMES: Array[String] = ["TOP-DOWN", "CHASE", "CHASE CLOSE"]
const CAMERA_SETTINGS_PATH := "user://nitro_camera.cfg"
signal diagnostic_camera_changed(mode: int)
var camera_mode: int = 0
var time_elapsed: float = 0.0
var race_started: bool = false
var lap: int = 1
var last_progress: float = 0.0
# Signed wraps relative to the start of this lap. Backing over the line puts us on the previous turn.
var lap_winding: int = 0
var lap_started_at: float = 0.0
## Per-lap results for the finish screen: {"time": s, "score": banked pts}.
var lap_splits: Array[Dictionary] = []
var lap_score_at_start: int = 0
var lap_score: int = 0
const JUDGE=preload("res://scripts/events/event_judge.gd")
var judge=JUDGE.new()
var scorer: NitroDriftScorer = SCORER.new()
var active_drift_points: int = 0
var combo: float = 1.0
var combo_timer: float = 0.0
var paused: bool = false
var finished: bool = false
var offroad: bool = false
var collision_cooldown: float = 0.0
var camera_shake_strength: float = 0.0
var camera_shake_phase: float = 0.0
var camera_velocity_lead: Vector3 = Vector3.ZERO
var drone_direction: Vector3 = Vector3(0.0,0.0,-1.0)
var chase_direction: Vector3 = Vector3(0.0,0.0,-1.0)
var chase_occlusion_point: Vector3 = Vector3.ZERO
var chase_is_blocked: bool = false
const CAMERA_LOOKAHEAD_SECONDS: float = 0.45
const CAMERA_LEAD_MAX_METRES: float = 19.0
## Owner v0.1.21: top-down camera (camera 0) 20% further out (was 60 / 72).
const OVERHEAD_BASE_PORTRAIT: float = 72.0
const OVERHEAD_BASE_LANDSCAPE: float = 86.4
## Owner request: the car reads 15% larger against the 24 m circuit. Visual
## only — the driving model, wheelbase and wall contacts are unchanged.
const RACE_CAR_SCALE: float = 1.15
const OVERHEAD_FRAMING_PORTRAIT: float = 0.11
## Drone rig (metres behind / above the focus, look-ahead) and widest chase lens;
## race_environment.fit_shadows() sizes the sun shadow cascades from them.
const OVERHEAD_BACK: float = 31.0
const OVERHEAD_UP: float = 76.0
const OVERHEAD_LOOK_AHEAD: float = 5.0
const CHASE_FOV_WIDEST: float = 83.5
const VIGNETTE_SHADER = preload("res://assets/shaders/night_vignette.gdshader")
var wall_collision_count: int = 0
# v0.1.25 terrain roads: height under the car, grade, visual pose and the
# Developer Mode elevation settings (default: flat handling, 0 % grade force).
var dev: Dictionary = {}
var road_y: float = 0.0
var car_y: float = 0.0
var car_y_vel: float = 0.0
var road_grade: float = 0.0        # along the road tangent
var heading_grade: float = 0.0     # along the car's heading
var grade_accel: Vector2 = Vector2.ZERO
var body_pitch: float = 0.0
var body_roll: float = 0.0
var heave: float = 0.0
var last_speed_mps: float = 0.0
var lat_accel: float = 0.0
var long_accel: float = 0.0
var telemetry_label: Label
var route_mode: bool = false
var laps_total: int = 3
const TyreSmoke = preload("tyre_smoke.gd")
var wheel_contact := preload("res://scripts/vehicles/wheel_ground_contact.gd").new()
var last_smoking_time := -INF
var tyre_smoke: Array[CPUParticles3D] = []

var skid_node: SKID_RIBBONS
# External Park recovery uses had_skid=false as a discontinuity signal.
var had_skid: bool = false
var skid_clock: float = 0.0
var skid_last_tick: Vector2 = Vector2.INF
var skid_last_sample: Vector2 = Vector2.INF

func _ready() -> void:
    var scene_started := Time.get_ticks_usec()
    (load("res://scripts/ui/hud_style.gd")).ensure_settings()
    var wanted_track: String = str(ProjectSettings.get_setting("nitro/selected_track",TRACK.TRACK_DATA))
    var use_network := NET_RACE.should_attach()
    var park_loading: NitroBusy
    var preparing_park := wanted_track == PARK_LAYOUT.TRACK_PATH and get_tree().get_script() == null
    if preparing_park:
        park_loading = get_tree().root.get_node_or_null(NitroBusy.PARK_HANDOFF) as NitroBusy
        if park_loading:
            park_loading.reparent(self)
        else:
            park_loading = NitroBusy.open(self,"LOADING DRIFT PARK",false,true,false)
            if DisplayServer.get_name() != "headless":
                await RenderingServer.frame_post_draw
            await get_tree().process_frame
    # LAN retains its existing race scoring on a circuit with a solo event.
    # The road, terrain and track fingerprint are identical on both peers.
    # The Park is a special "track" (open pad, no walls); every circuit keeps the DNA class.
    track = (PARK_TRACK if wanted_track == PARK_LAYOUT.TRACK_PATH else TRACK).new()
    season = NitroNetSession.current.season if use_network else Season.selected()
    track.winter_lanes = season == Season.Id.WINTER
    track.track_data_path = wanted_track
    track.with_event_judging = not use_network
    track.name = "Nitro Track DNA"
    # Game: terrain tracks load behind the loading animation (tests keep the
    # synchronous build).
    track.defer_terrain = get_tree().get_script() == null
    if preparing_park:
        track.defer_site = true
    add_child(track)
    if preparing_park and track.site:
        await NitroSteps.run_sliced(track.site.build_steps(),get_tree(),6.0)
        await get_tree().process_frame
    if not track.track_valid:
        if park_loading:
            park_loading.close()
        push_error("Selected benchmark track invalid: "+track.track_data_path)
        return
    dev = PHYS_DEV.load_settings()
    route_mode = not track.closed_loop
    laps_total = 1 if route_mode else 3
    if season == Season.Id.WINTER:
        snow_drive = SnowDrive.new()
        model = snow_drive
        race_environment.winter = ENVIRONMENT.WinterWorld.new()
    else:
        model = DRIVE.new()
    # Per-car handling from its profile in the current physics mode (ARCADE_PLUS
    # default; DEVELOPER > PHYSICS MODE can switch a race to REAL_POWER_TEST).
    CARS.configure_model(model,CARS.selected())
    model.reset(track.start_position(),track.start_heading())
    _make_car()
    if park_loading:
        await get_tree().process_frame
    if not track is NitroParkTrack and not use_network:
        for emitter in tyre_smoke:
            emitter.speed_scale = 0
    sfx = AUDIO.new()
    sfx.name = "Car audio"
    sfx.auto_activate = false
    add_child(sfx)
    # Engine sound follows the car's profile (Lada I4 / RYU-32 V8).
    sfx.configure_engine(CARS.engine(CARS.selected()))
    # DEVELOPER audio diagnostics overlay (off by default, not part of the HUD).
    if load("res://scripts/ui/audio_debug_overlay.gd").enabled():
        var dbg_layer := CanvasLayer.new()
        dbg_layer.name = "Audio debug"
        dbg_layer.layer = 30
        add_child(dbg_layer)
        var dbg: Control = load("res://scripts/ui/audio_debug_overlay.gd").new()
        dbg.set("audio",sfx)
        dbg_layer.add_child(dbg)
    if not park_loading:
        _make_cameras()
    _make_tyre_marks()
    _apply_layer_isolation()
    _make_ui()
    if park_loading:
        touch.set_process_input(false)
        await get_tree().process_frame
    if hud != null:
        hud.lap_limit = laps_total
    if track.has_method("is_park") and track.is_park():
        park = PARK.new()
        add_child(park)
        park.setup(self,NitroNetSession.current if use_network else null)
    if use_network:
        var room := NitroNetSession.current
        time_of_day = room.time_of_day
        room.time_of_day_changed.connect(_apply_time_of_day)
        net = NET_RACE.new()
        add_child(net)
        net.setup(self)
    else:
        time_of_day = TIME.selected()
    if park_loading:
        await get_tree().process_frame
    var materials_started := Time.get_ticks_usec()
    race_environment.bind(track)
    var material_us := Time.get_ticks_usec() - materials_started
    _apply_time_of_day(time_of_day)
    _make_telemetry()
    var info0: Dictionary = track.sample_info(model.position)
    last_progress = float(info0["progress"])
    lap_winding = -1 if track.closed_loop and last_progress > 0.5 else 0
    road_y = track.height_from_info(info0)
    car_y = road_y
    _update_visuals()
    # Only expose the first Park draw with the selected lighting and spawn pose.
    if park_loading:
        _make_cameras()
    _snap_cameras()
    if not track.pending_terrain.is_empty():
        await _load_terrain()
    var winter_frame_prepared := false
    if snow_drive != null:
        var fx_started := Time.get_ticks_usec()
        winter_fx = WinterFX.new()
        add_child(winter_fx)
        winter_fx.setup(race_environment.winter,race_environment.snow_quality())
        snow_pass = SnowPass.new(car_root,track,race_environment.winter,snow_drive,winter_fx,net)
        snow_pass.place(_snow_pose(),track.sample_info(model.position))
        if get_tree().get_script() == null and DisplayServer.get_name() != "headless":
            var loading := park_loading
            if loading == null:
                loading = NitroBusy.open(self,"LOADING TRACK",false,true)
            var stages := {"materials_us":material_us,"fx_setup_us":Time.get_ticks_usec()-fx_started}
            stages.merge(await prepare_winter_render())
            winter_frame_prepared = true
            if loading != park_loading:
                loading.close()
            if OS.has_environment("NITRO_WINTER_PROFILE"):
                stages["race_ready_us"] = Time.get_ticks_usec()-scene_started
                print("NITRO_WINTER_STARTUP ",JSON.stringify(stages))
        else:
            race_environment.winter.update_snow_view(car_root.position,race_environment.snow_quality())
    var variant := CARS.selected()
    sfx.comparison = AUDIO.Comparison.new(sfx.synth, CARS.engine(variant),
            str(CARS.info(variant).profile).get_file().get_basename())
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.active:
        sfx.comparison.audition_changed.connect(recorder.engine_audition)
        recorder.engine_audition("STOCK", 0)
    quick_panel = load("res://scripts/ui/dev_quick_panel.gd").new()
    add_child(quick_panel)
    touch.panel_hit = quick_panel.blocks_drive_press
    TOUCH_DIAG.attach(self)
    if net == null:
        replay_recorder = ReplayRecorder.new()
        replay_recorder.begin(self)
    if park_loading and not winter_frame_prepared and DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
    sfx.activate()
    if park_loading and touch:
        touch.release_all()
        touch.set_process_input(true)
    venue_ready = true
    if park_loading:
        park_loading.close()
    if net != null:
        net.report_scene_ready()

## Called under the existing loading overlay before audio, replay recording
## and the LAN ready signal. #140 can await this from the shared loading
## pipeline instead, without changing the renderer preparation itself.
func prepare_winter_render() -> Dictionary:
    var process_before := is_processing()
    var physics_before := is_physics_processing()
    var input_before := is_processing_unhandled_input()
    set_process(false)
    set_physics_process(false)
    set_process_unhandled_input(false)
    var tier := race_environment.snow_quality()
    var began := Time.get_ticks_usec()
    race_environment.winter.update_snow_view(car_root.position,tier,true)
    var atlas_ready := Time.get_ticks_usec()
    winter_fx.weather(car_root.position,0.0,tier)
    winter_fx.prime_contacts(car_root.position,2 if net != null else 1)
    var fx_ready := Time.get_ticks_usec()
    await RenderingServer.frame_post_draw
    var submitted := Time.get_ticks_usec()
    winter_fx.clear_spray()
    set_process(process_before)
    set_physics_process(physics_before)
    set_process_unhandled_input(input_before)
    return {"atlas_prepare_us":atlas_ready-began, "fx_prime_us":fx_ready-atlas_ready,
        "first_covered_draw_us":submitted-fx_ready}

## v0.1.32: both cameras start behind / above the car's start heading (the
## top-down view used to begin facing -Z and swing round in the first
## moments of a run on tracks that start in another direction).
func _snap_cameras() -> void:
    if model == null:
        return
    var f: Vector2 = model.forward()
    drone_direction = Vector3(f.x,0.0,f.y).normalized()
    chase_direction = drone_direction
    chase_is_blocked = false
    camera_velocity_lead = Vector3.ZERO
    if snow_pass != null:
        snow_pass.wheels.reset()
    _break_skid_stroke()
    if overhead != null and chase != null:
        _update_camera_view(10.0)

## v0.1.27 loading screen: the landscape of a terrain track is generated in
## slices under a dimmed "LOADING TRACK" card with spinning dots and a
## chequered progress strip; driving starts once it is ready.
func _load_terrain() -> void:
    set_physics_process(false)
    var desc: Dictionary = track.pending_terrain
    var b: NitroBusy = load("res://scripts/ui/busy_overlay.gd").open(self,"LOADING TRACK",false,true)
    var inf: Dictionary = load("res://scripts/world/terrain/terrain_catalog.gd").info(str(desc.get("archetype","")))
    b.set_text("LOADING TRACK","%s • %s" % [str(track.display_name).to_upper(),str(inf.get("name",""))])
    await get_tree().process_frame
    await get_tree().process_frame
    await load("res://scripts/world/step_runner.gd").run_sliced(track.build_terrain_steps(desc),get_tree(),35.0,
        func(f: float): b.set_progress(f))
    track.pending_terrain = {}
    race_environment.bind(track)
    refresh_road_lighting()
    var info1: Dictionary = track.sample_info(model.position)
    road_y = track.height_from_info(info1)
    car_y = road_y
    _update_visuals()
    _snap_cameras()
    b.close()
    set_physics_process(true)

func _make_telemetry() -> void:
    if not bool(dev.get("telemetry",false)):
        return
    var layer := CanvasLayer.new()
    layer.name = "Physics telemetry"
    layer.layer = 31
    add_child(layer)
    telemetry_label = Label.new()
    telemetry_label.name = "Telemetry"
    telemetry_label.position = Vector2(12,get_viewport().get_visible_rect().size.y*0.30)
    telemetry_label.add_theme_font_size_override("font_size",15)
    telemetry_label.add_theme_color_override("font_color",Color(0.85,1.0,0.85))
    telemetry_label.add_theme_color_override("font_outline_color",Color(0,0,0,0.9))
    telemetry_label.add_theme_constant_override("outline_size",5)
    layer.add_child(telemetry_label)

## Elevation dynamics of one physics tick (terrain tracks; flat tracks give
## zero grade so nothing changes). Grade force is a planar acceleration
## along the road tangent, scaled by the Developer Mode percentage.
func _elevation_tick(info: Dictionary, delta: float) -> void:
    road_y = track.height_from_info(info)
    var tangent: Vector2 = Vector2(info["tangent"])
    road_grade = track.grade_from_info(info)
    heading_grade = road_grade*model.forward().dot(tangent)
    grade_accel = PHYS_DEV.grade_acceleration(tangent,road_grade,int(dev.get("grade_force",0)))
    if str(dev.get("grounding","snap")) == "smooth":
        # Critically damped follow (visual): never sinks below the road.
        var k: float = 60.0
        car_y_vel += (k*(road_y-car_y)-2.0*sqrt(k)*car_y_vel)*delta
        car_y = maxf(car_y+car_y_vel*delta,road_y)
    else:
        car_y = road_y
        car_y_vel = 0.0
    var spd: float = model.speed_mps()
    long_accel = lerpf(long_accel,(spd-last_speed_mps)/maxf(delta,0.0001),0.15)
    last_speed_mps = spd
    lat_accel = lerpf(lat_accel,model.yaw_rate*spd,0.15)

func _make_car() -> void:
    # Visual-only original low-poly car. The driving model owns physics.
    var variant: String = CARS.selected()
    car_root = CARS.make(variant,null,track is NitroParkTrack)
    car_root.name = "Nitro Wheelz "+str(CARS.info(variant)["name"])
    car_root.scale = Vector3.ONE*RACE_CAR_SCALE
    add_child(car_root)
    lamps.setup(car_root,variant)
    wheel_contact.bind(car_root)
    if snow_drive != null:
        rear_wheels = Season.Surface.rear_wheels(car_root)
    # Wall footprint follows the chosen car's size at race scale.
    var info: Dictionary = CARS.info(variant)
    track.body_half_length = float(info["length"])*RACE_CAR_SCALE*0.5-0.095
    track.body_half_width = float(info["width"])*RACE_CAR_SCALE*0.5-0.048
    if snow_drive == null:
        _make_tyre_smoke()

## DEVELOPER > DRIFT LAYER ISOLATION (issue #16): hides ONE visual layer of the
## car so a phone test can tell which one draws a black shape during the first
## drift. Visual only; physics, scoring and collisions are untouched.
## off / smoke / skid / shadow / wheels.
const ISOLATION_LAYERS: Array[String] = ["off","smoke","skid","shadow","wheels"]
var isolated_layer: String = "off"

func _apply_layer_isolation() -> void:
    isolated_layer = str(DEV_SETTINGS.get_value("developer","hide_layer","off"))
    if not ISOLATION_LAYERS.has(isolated_layer) or isolated_layer == "off":
        isolated_layer = "off"
        return
    match isolated_layer:
        "smoke":
            for smoke in tyre_smoke:
                smoke.visible = false
        "skid":
            if skid_node != null:
                skid_node.visible = false
        "shadow":
            var shadow: Node = car_root.find_child("Soft contact shadow",true,false)
            if shadow is Node3D:
                (shadow as Node3D).visible = false
        "wheels":
            var wheels: Variant = car_root.get("rolling_wheels")
            if wheels is Array:
                for w in wheels:
                    (w as Node3D).visible = false

## Issue #16 (black wheel-sized discs at the rear corners on the first drift,
## Android): reproduced off-device in isolation (tests/capture_smoke_probe.gd,
## Godot 4.7.2 GL Compatibility). The v0.1.33 smoke material was a billboard with
## billboard_keep_scale = false AND vertex colour as albedo on a CPUParticles3D:
## in a clean scene its youngest particles are drawn BLACK (soft round shape from
## the radial alpha, older puffs grey), in the race scene opaque white - an
## undefined colour that depends on driver / draw-order state, i.e. exactly the
## "black disc at each rear wheel, only on the first drift" picture. With
## billboard_keep_scale = true the same particles are the intended soft grey puffs
## (also without BILLBOARD_PARTICLES). The quad also carries an explicit white
## colour array and the radial puff is baked on the CPU at creation, so nothing
## depends on GL defaults for missing data.
## (Mechanism proven in the engine; on-phone confirmation still NOT RUN.)
static func smoke_puff_texture() -> ImageTexture:
    return TyreSmoke.smoke_puff_texture()

static func smoke_quad(mat: Material) -> ArrayMesh:
    return TyreSmoke.smoke_quad(mat)

func _make_tyre_smoke() -> void:
    tyre_smoke = TyreSmoke.create_pair(car_root)

func _make_cameras() -> void:
    overhead = Camera3D.new()
    overhead.name = "Elevated drone follow"
    overhead.projection = Camera3D.PROJECTION_ORTHOGONAL
    overhead.size = 80.0
    overhead.current = true
    add_child(overhead)
    chase = Camera3D.new()
    chase.name = "Behind car"
    chase.fov = 78.0
    if track.event_mode in ["club","pro"]:
        # Reserve enough depth steps for the paint 31 mm above the road.
        # The overhead camera only needs local scenery; chase keeps its horizon.
        overhead.far = 320.0
        chase.near = 0.6
    elif track.has_method("is_park") and track.is_park():
        # Improve perspective depth precision for Park paint; keep the horizon
        # and all three camera modes from the integrated rendering branch.
        chase.near = 0.6
    chase.current = false
    add_child(chase)
    set_camera_mode(_load_camera_preference(), false)
    _update_camera(1.0)

func _make_tyre_marks() -> void:
    skid_node = SKID_RIBBONS.new()
    skid_node.snow_tracks = snow_drive != null
    skid_node.name = "Persistent skid marks"
    add_child(skid_node)
    if track.has_method("is_park") and track.is_park():
        skid_node.cache_park_surface(track)

func _local_best_score(id: String, mode: String = "standard") -> int:
    if season == Season.Id.WINTER:
        return -1
    var best: int = -1
    for run in RESULTS.track_runs(id, mode):
        best = maxi(best,int((run as Dictionary).get("score",0)))
    return best

func _make_ui() -> void:
    # Night atmosphere: soft violet vignette under the HUD.
    var mood := CanvasLayer.new()
    mood.layer = 2
    mood.name = "Night vignette"
    add_child(mood)
    var vignette := ColorRect.new()
    vignette.name = "Vignette"
    vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var vmat := ShaderMaterial.new()
    vmat.shader = VIGNETTE_SHADER
    vignette.material = vmat
    mood.add_child(vignette)
    vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var overlay := CanvasLayer.new()
    overlay.layer = 4
    overlay.name = "Race HUD"
    add_child(overlay)
    hud = HUD.new()
    hud.name = "Lap / Speed / Score"
    overlay.add_child(hud)
    hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.track_name = "SHIN-KAWA" if track.track_id=="shin_kawa_v2" else (
        "SHIN-KAWA FULL" if track.track_id=="shin_kawa_full_circuit" else track.display_name)
    hud.track_points = PackedVector2Array(track.centerline)
    # Issue #18: an open route must not be drawn / measured as closed.
    hud.closed_loop = track.closed_loop
    hud.start_progress = 0.0 if track.closed_loop else float(track.arc_lengths[track.start_index])/maxf(track.length_metres,1.0)
    hud.finish_progress = track.finish_progress
    hud.track_id = track.track_id
    hud.best_score = _local_best_score(track.track_id,track.event_mode)
    # Next-star target of THIS track (same tiers as the finish screen).
    hud.star_tiers = RESULTS.star_tiers(track.length_metres/(3.0 if route_mode else 1.0))
    # Same provisional local target as the finish screen uses, so the HUD
    # chasing-time stars and the result stars always agree.
    hud.target_time = 75.0 if track.track_id=="benchmark_oval" else (
        90.0 if track.track_id=="benchmark_sweepers" else track.length_metres*3.0/14.0)

    var touch_layer := CanvasLayer.new()
    touch_layer.layer = 6
    touch_layer.name = "Multitouch controls"
    add_child(touch_layer)
    touch = TOUCH.new()
    touch.name = "Steering / Drift / Brake / Gas"
    touch_layer.add_child(touch)
    touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    touch.visible = HUD_STYLE.platform_profile() == "mobile"
    # Keep input processing active for synthetic touch / Park tutorials even
    # on desktop. Visibility controls drawing, not touchscreen event routing.
    touch.camera_requested.connect(_on_camera_requested)
    touch.pause_requested.connect(_toggle_pause)
    touch.restart_requested.connect(_restart)
    touch.menu_requested.connect(func():get_tree().change_scene_to_file("res://scenes/boot.tscn"))
    # On PC/Web the huge touch layer is intentionally absent. CAMERA and PAUSE
    # have independent mouse targets at the same desktop HUD metric rectangles.
    desktop_actions = DESKTOP_ACTIONS.new()
    desktop_actions.name = "Desktop / Web CAMERA and PAUSE"
    touch_layer.add_child(desktop_actions)
    desktop_actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    desktop_actions.visible = HUD_STYLE.platform_profile() != "mobile"
    desktop_actions.camera_requested.connect(_on_camera_requested)
    desktop_actions.pause_requested.connect(_toggle_pause)

func _physics_process(delta: float) -> void:
    _read_lamps()
    if not venue_ready or paused or finished:
        _break_skid_stroke()
        return
    if park != null and park.freezes():
        _break_skid_stroke()
        return        # a Park lesson schematic is up: the car stands still
    if net != null and net.freezes():
        _break_skid_stroke()
        return        # LOCAL MULTIPLAYER countdown: the car stands still until GO
    collision_cooldown = maxf(0.0,collision_cooldown-delta)

    var steer: float = Input.get_axis("steer_left","steer_right")
    var gas: float = Input.get_action_strength("throttle")
    var braking: float = Input.get_action_strength("brake")
    var handbrake: float = Input.get_action_strength("handbrake")
    if touch != null and touch.visible:
        if touch.active_joystick:
            steer = touch.steer
        gas = maxf(gas,touch.throttle)
        braking = maxf(braking,touch.brake)
        handbrake = maxf(handbrake,touch.handbrake)

    var shared_park := park != null and net != null
    # Scored LAN rounds start at GO. Shared Park deliberately has no run clock.
    if shared_park:
        race_started = gas > 0.05 or race_started
    elif net != null and net.session.round_start_usec > 0:
        race_started = true
        time_elapsed = maxf(0.0,float(Time.get_ticks_usec()-net.session.round_start_usec)/1000000.0)
    else:
        if not race_started and gas > 0.05:
            race_started = true
        if race_started:
            time_elapsed += delta

    # Terrain grade force (Developer Mode, 0 % default) integrated inside
    # the model substeps; ZERO on flat tracks.
    model.external_accel = grade_accel if race_started else Vector2.ZERO
    # Fixed 120 Hz Godot tick and two internal model substeps (240 Hz).
    var previous_position := model.position
    if park == null or not park.air.advance(model,delta):
        model.step(delta*0.5,steer,gas,braking,handbrake)
        model.step(delta*0.5,steer,gas,braking,handbrake)
    if park != null:
        park.stunt_ground_step(previous_position)

    # Resolve physical contact against the SAME raised wall shown on screen.
    # Never drive through the wall into sand and then teleport back.
    # Whole oriented body (corners + bumpers), not just the centre point.
    var collision: Dictionary = track.resolve_body(model.position,model.heading,model.velocity)
    if bool(collision["hit"]):
        model.position = Vector2(collision["position"])
        model.velocity = Vector2(collision["velocity"])
        model.yaw_rate = model.yaw_rate*0.35+float(collision.get("yaw_impulse",0.0))
        model.slide_hold = 0.0
        model.rear_traction = maxf(model.rear_traction,0.80)
        _break_skid_stroke()
        if park != null:
            park.damage.wall_impact(collision)
            park.cargo_run.wall_hit(float(collision["impact_speed"]))
        if float(collision["impact_speed"]) > 1.2:
            _wall_feedback(float(collision["impact_speed"]))
        scorer.wall_hit(float(collision["impact_speed"]))
    if park != null:
        park.after_step(delta,steer,gas,braking,handbrake)   # cones, soft edge, lessons
    var info: Dictionary = track.sample_info(model.position)
    offroad = false
    if sfx != null:
        var slide: float = 0.0
        if bool(collision["hit"]):
            var n_wall: Vector2 = Vector2(collision["normal"])
            slide = (model.velocity-n_wall*model.velocity.dot(n_wall)).length()
        sfx.wall_contact(slide)
        if sfx.comparison != null:
            # Engine System 2.1: the drive model's state for the generators that run their own powertrain
            # (read only; the pedal before any engine-start torque gate).
            sfx.comparison.track_throttle(gas, delta)
            sfx.comparison.set_game_gear(model.real.gear_number() if model.real != null else 0)
            if sfx.comparison.needs_telemetry():
                sfx.comparison.telemetry(DRIVE_TELEMETRY.capture(model,gas,braking,handbrake,offroad),
                    sfx.comparison.game_gear,
                    model.real != null and model.real.shift_left > 0.0)
        sfx.drive_tick(model.speed_kmh(),model.drift_angle,gas,handbrake,offroad,delta)

    _elevation_tick(info,delta)
    if park != null:
        car_y = park.air.height
        car_y_vel = 0.0
    if winter_fx != null:
        snow_phase += delta
        powder_clock = powder_clock+delta if shared_park else time_elapsed
        snow_pass.advance(_snow_pose(),info,delta,gas,braking,handbrake,park != null and park.air.airborne,
            bool(collision["hit"]),powder_clock,replay_recorder)
        powder = snow_pass.powder
    _update_chase_occlusion()
    if shared_park:
        _record_marks(delta,info,previous_position,bool(collision["hit"]))
        _update_visuals()
        return
    _lap_logic(float(info["progress"]),Vector2(info["tangent"]),delta)
    if track.event_mode in ["club","pro"]:
        var bonus: float = 0.0
        if lap_winding < 0:
            judge.valid_base = false
            judge.cue = "RETURN TO START"
        else:
            bonus = judge.tick(delta,track,model,info,collision,lap,scorer)
        if absf(model.drift_angle)>=SCORER.SPIN_ANGLE:
            scorer.lose_chain("SPIN")
        scorer.update(delta,judge.valid_base,model.drift_angle,model.speed_mps(),INF)
        if scorer.in_chain:
            scorer.chain_points+=bonus
        lap_score=scorer.total
        active_drift_points=scorer.chain_score()
        combo=scorer.multiplier
    else:
        _drift_scoring(delta,float(info["width"])-float(info["distance"]))
    _record_marks(delta,info,previous_position,bool(collision["hit"]))
    _update_visuals(delta)
    if replay_recorder != null:
        replay_recorder.tick(self, gas, braking, handbrake, info, collision)
    if finished and not results_open:
        _show_results()

func _snow_pose() -> Transform3D:
    var floor_y: float = park.air.height if park != null else road_y
    var orientation := Basis.from_euler(Vector3(body_pitch,-model.heading,body_roll))
    return Transform3D(orientation,Vector3(model.position.x,floor_y,model.position.y))

func _show_results() -> void:
    # Separate full-screen result presentation. Never stack the old pause
    # popup, HUD and touch controls underneath the finish buttons.
    if results_open:
        return
    results_open = true
    if quick_panel != null:
        quick_panel.close()
    if sfx != null:
        sfx.silence()
    if hud != null:
        hud.visible = false
    if touch != null:
        touch.release_all()
        touch.visible = false
        touch.set_process_input(false)
    if desktop_actions != null:
        desktop_actions.visible = false
    results_layer = CanvasLayer.new()
    results_layer.layer = 24
    results_layer.name = "Finish results and local leaderboard"
    add_child(results_layer)
    if net != null:
        net.session.finish_local(lap_score,roundi(time_elapsed*1000.0))
        var board = preload("res://scripts/net/net_results.gd").new()
        results_layer.add_child(board)
        board.show_round(net.session,track.display_name,Callable(self,"_restart"),
            func(): get_tree().change_scene_to_file("res://scenes/boot.tscn"))
        return
    var view: NitroRaceResults = RESULTS.new()
    results_layer.add_child(view)
    var target: float = float(hud.target_time) if hud != null else 0.0
    if target <= 0.0:
        # Uncalibrated courses use provisional local practice tiers.
        target = track.length_metres*3.0/14.0
    var stats := {"winter_lab":season == Season.Id.WINTER,"best_chain":scorer.best_chain,"transitions":scorer.transitions,
        "kerb_clips":scorer.kerb_clips,"chains_lost":scorer.chains_lost,
        "laps":lap_splits.duplicate(true),"length_m":track.length_metres/(3.0 if route_mode else 1.0),
        "lap_limit":laps_total,"route":route_mode,"track_length_m":track.length_metres}
    var on_watch_replay := Callable()
    if replay_recorder != null and replay_recorder.completed:
        on_watch_replay = preload("res://scripts/replay/replay_studio.gd").watch_finished.bind(self)
    var on_menu := func(): get_tree().change_scene_to_file("res://scenes/boot.tscn")
    if track.event_mode != "":
        stats["on_edit"] = _edit_this_track
        view.show_event(track.track_id,track.display_name,time_elapsed,scorer.total,Callable(self,"_restart"),on_menu,stats,
            {"mode":track.event_mode,"label":track.EVENT_LAYOUT.MODES[track.event_mode],
            "filled":judge.complete,"missed":judge.missed,"technical":roundi(judge.technical),
            "planned":track.event_layout.zones.size()*laps_total},on_watch_replay)
    else:
        if _player_track_path().begins_with("user://nitro_track_"):
            stats["on_edit"] = _edit_this_track
        view.show_race(track.track_id,track.display_name,time_elapsed,lap_score,target,
            Callable(self,"_restart"),on_menu,stats,on_watch_replay)

func _player_track_path() -> String:
    return str(ProjectSettings.get_setting("nitro/selected_track",""))

## Results of a player track -> straight back into the editor with it.
func _edit_this_track() -> void:
    var shaped: Variant = JSON.parse_string(FileAccess.get_file_as_string(_player_track_path()))
    if track.terrain != null and not (shaped is Dictionary and EDIT_TOOLS.node_shaped(shaped)):
        # Terrain tracks open in the terrain-first builder (same world).
        ProjectSettings.set_setting("nitro/terrain_edit_track",_player_track_path())
        get_tree().change_scene_to_file("res://scenes/terrain_builder.tscn")
        return
    var f: FileAccess = FileAccess.open("user://nitro_editor_last_path.txt",FileAccess.WRITE)
    if f != null:
        f.store_string(_player_track_path())
        f.close()
    get_tree().change_scene_to_file("res://scenes/track_editor.tscn")

func _wall_feedback(impact_speed: float) -> void:
    if collision_cooldown > 0.0:
        return
    collision_cooldown = 0.35
    wall_collision_count += 1
    if sfx != null:
        sfx.wall_event(impact_speed)
    camera_shake_strength = clampf(impact_speed*0.035,0.16,0.43)
    # On Android Godot requires the VIBRATE export permission. The user may
    # disable vibrations in system accessibility settings.
    if OS.has_feature("mobile"):
        Input.vibrate_handheld(100,clampf(impact_speed/17.0,0.3,0.75))
    var joypads: Array[int] = Input.get_connected_joypads()
    if not joypads.is_empty():
        Input.start_joy_vibration(joypads[0],0.20,0.42,0.14)

func _lap_logic(progress: float, tangent: Vector2, _delta: float) -> void:
    if route_mode:
        # Open route: one run from the start line to the finish line.
        if race_started and progress >= track.finish_progress and last_progress < track.finish_progress \
                and model.velocity.dot(tangent) > 0.5:
            scorer.bank()
            lap_score = scorer.total
            lap_splits.append({"time":time_elapsed-lap_started_at,"score":maxi(0,scorer.total-lap_score_at_start)})
            finished = true
            model.velocity = Vector2.ZERO
        last_progress = progress
        return
    # Count only a forward finish-line crossing after sufficient driving time.
    if progress-last_progress > 0.5:
        lap_winding -= 1
    elif last_progress-progress > 0.5:
        lap_winding += 1
    if lap_winding > 0 and last_progress > 0.94 and progress < 0.06 and time_elapsed-lap_started_at > 7.0:
        if model.velocity.dot(tangent) > 1.5:
            lap_winding = 0
            if lap >= 3:
                # Bank the running chain so the final corner still counts.
                scorer.bank()
                lap_score = scorer.total
            lap_splits.append({"time":time_elapsed-lap_started_at,
                "score":maxi(0,scorer.total-lap_score_at_start)})
            lap_score_at_start = scorer.total
            lap += 1
            lap_started_at = time_elapsed
            if lap > 3:
                lap = 3
                finished = true
                model.velocity = Vector2.ZERO
    last_progress = progress

func _drift_scoring(dt: float, edge_distance: float) -> void:
    # P3 scorer: chain points x multiplier, kerb proximity, transitions and
    # wall/spin penalties. TOTAL shows banked points, SCORE the live chain.
    scorer.update(dt,model.is_drifting() and not offroad,model.drift_angle,
        model.speed_mps(),edge_distance)
    lap_score = scorer.total
    active_drift_points = scorer.chain_score()
    combo = scorer.multiplier

func _break_skid_stroke() -> void:
    had_skid = false
    skid_clock = 0.0
    skid_last_tick = Vector2.INF
    skid_last_sample = Vector2.INF
    if is_instance_valid(skid_node):
        skid_node.break_stroke()

func _clear_tyre_marks() -> void:
    _break_skid_stroke()
    if is_instance_valid(skid_node):
        skid_node.clear_marks()

func _record_marks(dt: float, info: Dictionary,
        previous_position: Vector2, collided: bool) -> void:
    # Live snow keeps its tyre relief in the road state. Ribbons still draw rubber in summer.
    if snow_pass != null:
        return
    # Check eligibility every physics tick, not just when emitting geometry.
    if collided or offroad or model.speed_mps() < 0.25 or not sfx.is_tyre_slipping():
        _break_skid_stroke()
        return
    if park != null and (park.air.airborne or park.air.height > 0.04 or park.air.deck >= 0):
        _break_skid_stroke()
        return
    if park == null and float(info["distance"]) > float(info["width"]):
        _break_skid_stroke()
        return
    # A reset between ticks, or an implausible movement inside this tick,
    # must never connect old rubber to the new position.
    if (skid_last_tick.is_finite() and previous_position.distance_to(skid_last_tick) > 0.25) or model.position.distance_to(previous_position) > maxf(1.0,model.speed_mps()*dt*2.0):
        _break_skid_stroke()
    if not had_skid:
        skid_node.break_stroke()
    skid_last_tick = model.position
    skid_clock += dt
    var first := not skid_last_sample.is_finite()
    var distance: float = 0.0 if first else skid_last_sample.distance_to(model.position)
    if not first and distance < 0.40 and (skid_clock < 0.05 or distance < 0.15):
        return
    skid_clock = 0.0
    skid_last_sample = model.position
    var p: Vector2 = model.position-model.forward()*1.22*RACE_CAR_SCALE
    var left_p: Vector2 = p-model.right()*0.80*RACE_CAR_SCALE
    var right_p: Vector2 = p+model.right()*0.80*RACE_CAR_SCALE
    had_skid = skid_node.sample_pair(track,park != null,int(info["index"]),left_p,right_p)
    if not had_skid:
        _break_skid_stroke()

func _update_visuals(smoke_dt := 0.0) -> void:
    if car_root == null:
        return
    # Physics +heading turns toward +X; Godot +Y turns local -Z toward -X.
    var dt: float = get_physics_process_delta_time()
    var target_pitch: float = park.air.pitch if park != null else atan(heading_grade)
    var target_roll: float = 0.0
    var target_heave: float = 0.0
    if bool(dev.get("suspension",false)):
        target_pitch += clampf(-long_accel*0.006,-0.05,0.05)
        target_heave = clampf(-absf(long_accel)*0.004,-0.08,0.0)
    if bool(dev.get("banking",false)):
        target_roll = clampf(lat_accel*0.008,-0.07,0.07)
    var pose_k: float = 1.0-exp(-12.0*dt)
    body_pitch = lerpf(body_pitch,target_pitch,pose_k)
    body_roll = lerpf(body_roll,target_roll,pose_k)
    heave = lerpf(heave,target_heave,pose_k)
    car_root.position = Vector3(model.position.x,car_y+heave,model.position.y)
    car_root.rotation = Vector3(body_pitch,-model.heading,body_roll)
    var smoking: bool = model.is_drifting() and model.speed_kmh() > 18.0 and not paused and not finished and (park == null or park.air.height < 0.05)
    if car_root.has_method("set_motion"):
        var wheel_speed := model.signed_forward_speed_mps()
        car_root.call("set_motion",model.steering_angle,wheel_speed,dt)
        if snow_drive != null and wheel_speed >= 0.0:
            var spin_distance := snow_drive.wheel_spin*8.0*dt
            for wheel in rear_wheels:
                var radius: float = float(wheel.get_meta("radius",0.30))
                wheel.rotation.x += spin_distance/radius*(-1.0 if car_root is NitroGlbCar else 1.0)
    if not track is NitroParkTrack:
        wheel_contact.fit(track)
    for i in tyre_smoke.size():
        tyre_smoke[i].global_position = wheel_contact.rear[i].global_position
        var emitter := tyre_smoke[i]
        if emitter.speed_scale != 0:
            emitter.emitting = smoking
        elif smoke_dt > 0 and (smoking or time_elapsed-last_smoking_time <= emitter.lifetime+2*smoke_dt):
            if smoking and time_elapsed-last_smoking_time >= emitter.lifetime:
                emitter.restart(true)
            TyreSmoke.advance(emitter, smoking, smoke_dt)
        else:
            emitter.emitting = false
    if smoking and smoke_dt > 0:
        last_smoking_time = time_elapsed
    # GLB motion also updates its legacy reverse visual. Resolve the live local
    # state last, so passive rollback cannot overwrite the drivetrain selection.
    _read_lamps()
    if hud != null:
        hud.race_time = time_elapsed
        hud.car_world_position = model.position
        hud.track_progress = float(track.sample_info(model.position)["progress"])
        hud.lap = lap
        if HUD_STYLE.platform_profile() != "mobile":
            hud.current_lap_time = maxf(0.0, time_elapsed - lap_started_at)
            hud.last_lap_time = float(lap_splits.back().time) if not lap_splits.is_empty() else -1.0
        hud.speed = model.speed_kmh()
        hud.reversing = model.is_reversing()
        hud.drift_degrees = model.drift_angle
        if net != null:
            hud.event_cue = "LOCAL MULTIPLAYER"
        elif track.event_mode!="":
            hud.event_cue="Practice" if track.event_mode=="practice" else "%s   %s   TECH +%d" % [track.EVENT_LAYOUT.MODES[track.event_mode],judge.cue,roundi(judge.technical)]
        hud.score = lap_score
        hud.drift_score = active_drift_points
        hud.combo = combo
        hud.bank_progress = clampf(scorer.idle_time/scorer.CHAIN_GRACE,0.0,1.0) \
            if scorer.in_chain and scorer.idle_time > 0.0 else 0.0
        hud.score_events = scorer.events
        hud.mode = CAMERA_NAMES[camera_mode]
        hud.paused = paused
        hud.finished = finished
        hud.road_status = "OFF TRACK" if offroad else "ON TRACK"
    if telemetry_label != null:
        telemetry_label.text = telemetry_text()
    if touch != null:
        touch.overlay_visible = false

func set_touch_diagnostics(enabled: bool) -> void:
    var overlay := get_node_or_null("Touch diagnostics")
    if overlay == null and enabled:
        TOUCH_DIAG.attach(self)
    elif overlay != null and not enabled:
        remove_child(overlay)
        overlay.queue_free()

func diag_developer_corner() -> Dictionary:
    return quick_panel.diagnostic_zones() if quick_panel else {}

## Lines for DEVELOPER > TOUCH DIAGNOSTICS: the visual angle of every
## wheel relative to the body (a rear wheel must always read 0.0), the
## physics steering angle, drift angle and speed (v0.1.32 mobile QA).
func diag_touch_zones() -> Dictionary:
    if touch and touch.is_visible_in_tree() and touch.is_processing_input() and not paused and not finished:
        return {"Camera":HUD_STYLE.corner_zone(get_viewport())}
    return {}

func diag_text() -> String:
    if car_root == null or model == null:
        return "RACE (loading)"
    var basis: Basis = car_root.global_transform.basis.orthonormalized().inverse()
    var parts: PackedStringArray = []
    var rolling: Variant = car_root.get("rolling_wheels")
    if rolling is Array:
        for w in rolling:
            var n: Node3D = w
            var axle: Vector3 = basis*n.global_transform.basis.x.normalized()
            var at: Vector3 = basis*(n.global_position-car_root.global_position)
            parts.append("%s%s %.1f" % ["F" if at.z < 0.0 else "R","L" if at.x < 0.0 else "R",
                rad_to_deg(atan2(axle.z,absf(axle.x)))])
    var iso: String = "" if isolated_layer == "off" else "\nLAYER HIDDEN: %s" % isolated_layer.to_upper()
    return "PHYSICS MODE %s%s\nRACE wheels (deg vs body): %s\nsteer %.1f deg  drift %.1f deg  %.0f km/h  run %.1f s%s" % [
        physics_mode_text(),"" if model.real == null else "  "+model.real.status_text(model.speed_mps()),
        "  ".join(parts),rad_to_deg(model.steering_angle),float(model.drift_angle),model.speed_kmh(),time_elapsed,iso] + "\n" + race_environment.render_diag_text()

## ACTIVE PHYSICS MODE for developer overlays (never shown in the player HUD).
func physics_mode_text() -> String:
    if model != null and model.real != null:
        return CARS.MODE_REAL_POWER
    return "BASELINE (all cars)" if CARS.baseline_physics_forced() else CARS.MODE_ARCADE_PLUS

## Developer telemetry (Developer Mode > ELEVATION PHYSICS > TELEMETRY).
func telemetry_text() -> String:
    var grade_force: int = int(dev.get("grade_force",0))
    return "PHYSICS MODE %s\n" % physics_mode_text() + \
        "ELEVATION PHYSICS\n" + \
        "grade road %+.1f %%  heading %+.1f %%\n" % [road_grade*100.0,heading_grade*100.0] + \
        "grade force %d %%  accel %.2f m/s2\n" % [grade_force,grade_accel.length()] + \
        "camera pitch %s  %.1f deg\n" % ["ON" if bool(dev.get("camera_pitch",true)) else "OFF",rad_to_deg(atan(heading_grade))] + \
        "traction rear %.2f  load cos %.3f\n" % [model.rear_traction,cos(atan(road_grade))] + \
        "banking %s  cross-fall 0.0 deg  roll %.1f deg\n" % ["ON" if bool(dev.get("banking",false)) else "OFF",rad_to_deg(body_roll)] + \
        "grounding %s  car-road %.3f m\n" % [str(dev.get("grounding","snap")).to_upper(),car_y-road_y] + \
        "suspension %s  pitch %.1f deg heave %.2f m\n" % ["ON" if bool(dev.get("suspension",false)) else "OFF",rad_to_deg(body_pitch),heave] + \
        "contact %s  y %.1f m" % ["ROAD" if not offroad else "OFF",road_y]

func _process(delta: float) -> void:
    if not venue_ready:
        return
    if winter_fx != null:
        var phase: float = net.session.weather_seconds() if net != null else snow_phase
        var tier := race_environment.snow_quality()
        race_environment.winter.update_snow_view(car_root.position,tier)
        winter_fx.weather(car_root.position,phase,tier)
    camera_shake_strength = move_toward(camera_shake_strength,0.0,delta*1.6)
    camera_shake_phase += delta*36.0
    _update_camera(delta)

func _update_chase_occlusion() -> void:
    # Physics direct-space queries belong in _physics_process only.
    var car: Vector3 = Vector3(model.position.x,car_y,model.position.y)
    var rig := _chase_rig(clampf(model.speed_kmh()/120.0,0.0,1.0))
    var desired: Vector3 = car-chase_direction*rig.x+camera_velocity_lead*0.22+Vector3.UP*rig.y
    if bool(dev.get("camera_pitch",true)):
        desired.y -= heading_grade*rig.x
    var q := PhysicsRayQueryParameters3D.create(car+Vector3.UP*1.4,desired)
    var wall: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
    chase_is_blocked = not wall.is_empty()
    if chase_is_blocked:
        chase_occlusion_point = Vector3(wall["position"])+Vector3(wall["normal"])*0.65

func _zoom_factor_for_speed(kmh: float) -> float:
    # Prototype Camera2D reference converted to orthographic Camera3D size:
    # Camera3D.size = base_size / target_zoom.
    var speed: float = maxf(kmh,0.0)
    if speed <= 20.0:
        return 1.15
    if speed <= 50.0:
        return lerpf(1.15,1.0,(speed-20.0)/30.0)
    if speed <= 90.0:
        return lerpf(1.0,0.82,(speed-50.0)/40.0)
    if speed <= 120.0:
        return lerpf(0.82,0.72,(speed-90.0)/30.0)
    return 0.72

func _camera_lead_target(real_velocity: Vector2) -> Vector3:
    # Use true direction of travel, not where the bonnet is pointing.
    var lead := Vector3(real_velocity.x,0.0,real_velocity.y)*CAMERA_LOOKAHEAD_SECONDS
    return lead.limit_length(CAMERA_LEAD_MAX_METRES)

func _update_camera(delta: float) -> void:
    _update_camera_view(delta)
    # Scoring callouts pop just above the car on screen.
    var view_cam: Camera3D = get_viewport().get_camera_3d()
    if hud != null and view_cam != null and car_root != null \
            and not view_cam.is_position_behind(car_root.global_position):
        hud.car_screen = view_cam.unproject_position(car_root.global_position)

## Continuous heading weight; crossing a speed threshold cannot snap the target.
func _camera_travel_direction() -> Vector3:
    var forward_dir: Vector2 = model.forward()
    var weight: float = 0.25*smoothstep(2.0,5.0,model.signed_forward_speed_mps())*smoothstep(5.0,8.0,model.speed_mps())
    var view_dir: Vector2 = forward_dir.lerp(model.velocity.normalized(),weight).normalized()
    return Vector3(view_dir.x,0.0,view_dir.y)

func _camera_direction_step(current: Vector3, target: Vector3, alpha: float) -> Vector3:
    var a: float = atan2(current.x,-current.z)
    var b: float = atan2(target.x,-target.z)
    var angle: float = lerp_angle(a,b,alpha)
    return Vector3(sin(angle),0.0,-cos(angle))

func _chase_look_distance(signed_speed: float) -> float:
    return lerpf(8.0,2.0,smoothstep(0.5,4.0,-signed_speed))

## x = follow distance, y = height, z = vertical FOV.
## CHASE CLOSE shares the existing chase camera, occlusion and shadow path.
func _chase_rig(speed_t: float) -> Vector3:
    if camera_mode == 2:
        return Vector3(lerpf(9.5,14.0,speed_t),lerpf(5.5,7.5,speed_t),lerpf(69.0,77.0,speed_t*speed_t))
    return Vector3(lerpf(13.5,19.0,speed_t),lerpf(7.0,9.5,speed_t),lerpf(75.5,CHASE_FOV_WIDEST,speed_t*speed_t))

func _update_camera_view(delta: float) -> void:
    if model == null or overhead == null or chase == null:
        return
    var car_position: Vector3 = Vector3(model.position.x,car_y,model.position.y)
    var f: Vector3 = _camera_travel_direction()
    var portrait: bool = get_viewport().get_visible_rect().size.y > get_viewport().get_visible_rect().size.x
    # v0.1.13: closer framing (approved gameplay reference) so the car reads
    # as a collectible model; speed-responsive zoom still widens the view.
    var base_size: float = OVERHEAD_BASE_PORTRAIT if portrait else OVERHEAD_BASE_LANDSCAPE
    var zoom_target: float = base_size/_zoom_factor_for_speed(model.speed_kmh())
    var zoom_alpha: float = 1.0-exp(-3.3*maxf(delta,0.0))
    overhead.size = lerpf(overhead.size,zoom_target,zoom_alpha)

    var desired_lead: Vector3 = _camera_lead_target(model.velocity)
    var lead_alpha: float = 1.0-exp(-4.2*maxf(delta,0.0))
    camera_velocity_lead = camera_velocity_lead.lerp(desired_lead,lead_alpha)
    var focus: Vector3 = car_position+camera_velocity_lead

    # Drone follow: tilted ~25 degrees off vertical, damped rotation,
    # and extra forward track preview; keeps the car lower in the frame.
    var drone_alpha: float = 1.0-exp(-4.5*maxf(delta,0.0))
    drone_direction = _camera_direction_step(drone_direction,f,drone_alpha)
    var overhead_target: Vector3 = focus-drone_direction*OVERHEAD_BACK+Vector3.UP*OVERHEAD_UP
    var pan_alpha: float = 1.0-exp(-5.0*maxf(delta,0.0))
    overhead.position = overhead.position.lerp(overhead_target,pan_alpha)
    # Reduce the old forward look target: the car was pushed beneath pedals.
    overhead.look_at(focus+drone_direction*OVERHEAD_LOOK_AHEAD,Vector3.UP)

    var speed_lerp: float = clampf(model.speed_kmh()/120.0,0.0,1.0)
    # v0.1.27 speed feel: closer and lower behind the car (road texture,
    # kerbs and roadside posts stream past), pulling back a little and
    # widening the lens with speed.
    var rig_settings := _chase_rig(speed_lerp)
    var chase_back: float = rig_settings.x
    var chase_height: float = rig_settings.y
    chase_direction = _camera_direction_step(chase_direction,f,drone_alpha)
    f = chase_direction
    var chase_target: Vector3 = car_position-f*chase_back+camera_velocity_lead*0.22+Vector3.UP*chase_height
    var look_distance: float = _chase_look_distance(model.signed_forward_speed_mps())
    if camera_mode == 2:
        look_distance *= 0.75
    var look_target: Vector3 = car_position+f*look_distance+camera_velocity_lead*0.32+Vector3.UP*0.8
    if bool(dev.get("camera_pitch",true)) and heading_grade != 0.0:
        # Follow the road grade: behind the car the road is lower uphill.
        chase_target.y -= heading_grade*chase_back
        look_target.y += heading_grade*7.0
    # A nearby wall must not snap the camera to the bumper.
    if chase_is_blocked:
        var candidate: Vector3 = chase_occlusion_point+Vector3.UP*3.5
        if candidate.distance_to(car_position) > (8.0 if camera_mode == 2 else 12.0):
            chase_target = candidate
        else:
            chase_target = car_position-f*chase_back+Vector3.UP*(chase_height+8.0)
    if track.terrain != null and track.terrain.scenery != null:
        # Street circuit: rise over a building beside the road, never inside.
        var roof: float = track.terrain.scenery.building_top_at(Vector2(chase_target.x,chase_target.z))
        if roof > chase_target.y-2.0:
            chase_target.y = roof+3.0
    var chase_alpha: float = 1.0-exp(-3.6*maxf(delta,0.0))
    chase.position = chase.position.lerp(chase_target,chase_alpha)
    if track.terrain != null and track.terrain.scenery != null:
        var roof2: float = track.terrain.scenery.building_top_at(Vector2(chase.position.x,chase.position.z))
        if roof2 > chase.position.y-1.0:
            chase.position.y = roof2+1.5
    if track.terrain != null:
        # Terrain clearance: never inside a cut slope or hillside.
        var ground: float = track.terrain.height_at(chase.position.x,chase.position.z)
        chase.position.y = maxf(chase.position.y,ground+2.5)
    var sight: Vector3 = look_target-chase.position
    if sight.length_squared() > 0.0001 and absf(sight.normalized().dot(Vector3.UP)) < 0.999:
        var desired_basis := Basis.looking_at(sight,Vector3.UP)
        chase.basis = chase.basis.orthonormalized().slerp(desired_basis,1.0-exp(-8.0*maxf(delta,0.0))).orthonormalized()
    chase.fov = lerpf(chase.fov,rig_settings.z,zoom_alpha)

    # Portrait framing: lift the car out of the pedal/handbrake area while the
    # velocity lookahead still opens the view ahead of it.
    var framing: float = -overhead.size*(OVERHEAD_FRAMING_PORTRAIT if portrait else 0.0)
    overhead.h_offset = sin(camera_shake_phase)*camera_shake_strength*0.42
    overhead.v_offset = framing+cos(camera_shake_phase*1.3)*camera_shake_strength*0.42
    chase.h_offset = sin(camera_shake_phase)*camera_shake_strength*0.38
    chase.v_offset = cos(camera_shake_phase*1.3)*camera_shake_strength*0.22
    var view: Vector2 = get_viewport().get_visible_rect().size
    # Ignore renderer initialization when AUTO samples normal driving.
    var sample_quality := park == null or venue_ready
    if camera_mode != 0:
        race_environment.fit_shadows(chase,view.x/maxf(view.y,1.0),CHASE_FOV_WIDEST,0.0,sample_quality)
    else:
        var rig := Vector2(OVERHEAD_BACK,OVERHEAD_UP)
        race_environment.fit_shadows(overhead,view.x/maxf(view.y,1.0),base_size/_zoom_factor_for_speed(INF),
            rig.dot(Vector2(OVERHEAD_BACK+OVERHEAD_LOOK_AHEAD,OVERHEAD_UP).normalized()),sample_quality)

func set_camera_mode(mode: int, persist: bool = true) -> void:
    camera_mode = clampi(mode,0,CAMERA_NAMES.size()-1)
    if overhead != null and chase != null:
        if camera_mode == 0:
            overhead.make_current()
        else:
            chase.make_current()
    if hud != null:
        hud.mode = CAMERA_NAMES[camera_mode]
    diagnostic_camera_changed.emit(camera_mode)
    if persist:
        var err := _save_camera_preference(camera_mode)
        if err != OK:
            push_warning("Camera preference save failed: "+str(err))

func _load_camera_preference(path: String = CAMERA_SETTINGS_PATH) -> int:
    var cfg := ConfigFile.new()
    if cfg.load(path) == OK:
        return clampi(int(cfg.get_value("camera","mode",0)),0,CAMERA_NAMES.size()-1)
    return 0

func _save_camera_preference(mode: int,path: String = CAMERA_SETTINGS_PATH) -> Error:
    var cfg := ConfigFile.new()
    cfg.set_value("camera","mode",clampi(mode,0,CAMERA_NAMES.size()-1))
    return cfg.save(path)

func _toggle_camera(persist: bool = false) -> void:
    set_camera_mode((camera_mode+1)%CAMERA_NAMES.size(),persist)

## Only user actions persist the selection. Programmatic camera changes in
## gameplay/capture/test tools need not pollute a player's preference.
func _on_camera_requested() -> void:
    _toggle_camera(true)

func _toggle_pause() -> void:
    # The terrain loader can accept a pause request after the car, audio and
    # HUD exist. Audio stays dormant until the normal activation boundary.
    var terrain_loading := sfx != null and track != null and not track.pending_terrain.is_empty()
    if finished or (not venue_ready and not terrain_loading):
        return
    if quick_panel != null:
        quick_panel.close()
    paused = not paused
    if sfx != null:
        sfx.pause_audio(paused)
    if paused:
        _break_skid_stroke()
        if touch != null:
            touch.release_all()
            touch.visible = false
            touch.set_process_input(false)
        if desktop_actions != null:
            desktop_actions.visible = false
        pause_layer = CanvasLayer.new()
        pause_layer.name = "Exclusive Pause Menu"
        pause_layer.layer = 24
        add_child(pause_layer)
        pause_menu = PAUSE_VIEW.new()
        pause_layer.add_child(pause_menu)
        var shared_park := park != null and net != null
        var restart_action := Callable(self,"_restart") if shared_park or net == null or (net.session.is_host and net.session.state == net.session.State.RACING) else Callable()
        var leave_action := Callable(net,"leave_park") if shared_park else Callable(self,"_leave_to_menu")
        var park_options := {}
        if park != null and net == null:
            park_options["reset"] = Callable(self,"_reset_shared_training")
            park_options["replay"] = _watch_park_replay
            park_options["replay_available"] = replay_recorder != null and replay_recorder.take.count() >= 2
        if shared_park:
            park_options = {"restart":"RECOVER VEHICLE","leave":"RETURN TO LOBBY"}
            if net.session.is_host and net.session.state == net.session.State.PARK:
                park_options["reset"] = Callable(self,"_reset_shared_training")
        var lighting := {"mode": lamps.mode, "set_mode": _set_lamp_mode}
        if park != null:
            lighting["time"] = time_of_day
            if net == null or net.session.is_host:
                lighting["set_time"] = _request_park_time_of_day
        pause_menu.show_pause(Callable(self,"_toggle_pause"),restart_action,
            leave_action,
            _edit_this_track if _player_track_path().begins_with("user://nitro_track_") else Callable(),
            Callable(self,"_park_toggle_tutorial") if park != null else Callable(),
            park.pause_label() if park != null else "",park_options,lighting)
    else:
        if pause_layer != null:
            pause_layer.queue_free()
            pause_layer = null
            pause_menu = null
        if touch != null:
            touch.visible = HUD_STYLE.platform_profile() == "mobile"
            touch.set_process_input(true)
        if desktop_actions != null:
            desktop_actions.visible = HUD_STYLE.platform_profile() != "mobile"
    _read_lamps()
    _update_visuals()

func _watch_park_replay() -> void:
    if paused and park != null and net == null:
        preload("res://scripts/replay/replay_studio.gd").watch_park(self)

func _read_lamps() -> void:
    var brake_on := not paused and not finished and Input.get_action_strength("brake") > 0.1
    var handbrake_on := not paused and not finished and Input.get_action_strength("handbrake") > 0.1
    if not paused and not finished and touch != null and touch.visible:
        brake_on = brake_on or touch.brake > 0.1
        handbrake_on = handbrake_on or touch.handbrake > 0.1
    var reverse_on := not paused and not finished and model != null and model.reverse_lamps_on()
    if lamps.set_local(time_of_day,brake_on,handbrake_on,reverse_on):
        refresh_road_lighting()

func _set_lamp_mode(mode: int) -> void:
    lamps.mode = mode
    _read_lamps()

func _request_park_time_of_day(value: int) -> void:
    if park == null or not TIME.valid(value):
        return
    if net == null:
        _apply_time_of_day(value)
    else:
        net.session.set_time_of_day(value)

func _apply_time_of_day(value: int) -> void:
    time_of_day = value
    lamps.set_reflection(ENVIRONMENT.reflection(value))
    _read_lamps()
    if net != null:
        net.update_remote_reflection()
    refresh_road_lighting()
    if is_instance_valid(pause_menu):
        pause_menu.show_time_of_day(value)

func refresh_road_lighting() -> void:
    var remote_lit: bool = net != null and net.remote_headlights_on()
    race_environment.apply(time_of_day,remote_lit or (lamps.bits & LAMPS.POSITION) != 0)

func _leave_to_menu() -> void:
    get_tree().change_scene_to_file("res://scenes/boot.tscn")

func _reset_shared_training() -> void:
    const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
    if net == null:
        park.reset_objects()
        _toggle_pause()
    elif net.session.host_park_event(PROTOCOL.ParkEvent.RESET_TRAINING):
        _toggle_pause()

## Pause menu of the Park: switch the tutorial on / off, then back to driving. Paint
## and cones stay exactly as they are.
func _park_toggle_tutorial() -> void:
    if park != null:
        park.toggle_tutorial()
    _toggle_pause()

func _restart() -> void:
    if park != null and net != null:
        park.recover_vehicle()
        _clear_tyre_marks()
        if paused:
            _toggle_pause()
        _update_visuals()
        return
    if net != null:
        net.session.restart_race()
        return
    _reset_run()

func _reset_run() -> void:
    if quick_panel != null:
        quick_panel.close()
    if pause_layer != null:
        pause_layer.queue_free()
        pause_layer = null
    if results_layer != null:
        remove_child(results_layer)
        results_layer.queue_free()
        results_layer = null
    results_open = false
    if hud != null:
        hud.visible = true
    if touch != null:
        touch.release_all()
        touch.visible = HUD_STYLE.platform_profile() == "mobile"
        touch.set_process_input(true)
    if desktop_actions != null:
        desktop_actions.visible = HUD_STYLE.platform_profile() != "mobile"
    model.reset(track.start_position(),track.start_heading())
    car_y = track.road_height_at(model.position)
    car_y_vel = 0.0
    if park != null:
        park.restart()
    if net != null:
        net.on_restart()
        road_y = track.road_height_at(model.position)
        car_y = road_y
    if sfx != null:
        sfx.reset()
    time_elapsed = 0.0
    last_smoking_time = -INF
    for emitter in tyre_smoke:
        if emitter.speed_scale == 0:
            emitter.restart(true)
            TyreSmoke.advance(emitter,false,1.0/120.0)
    race_started = false
    lap = 1
    last_progress = float(track.sample_info(model.position).progress)
    lap_winding = -1 if track.closed_loop and last_progress > 0.5 else 0
    lap_started_at = 0.0
    lap_splits.clear()
    lap_score_at_start = 0
    lap_score = 0
    scorer.reset()
    judge=JUDGE.new()
    active_drift_points = 0
    combo = 1.0
    combo_timer = 0.0
    paused = false
    finished = false
    offroad = false
    _clear_tyre_marks()
    if winter_fx != null:
        snow_phase = 0.0
        powder_clock = 0.0
        powder = 0.0
        snow_drive.wheel_spin = 0.0
        race_environment.winter.snow_map.reset()
        road_y = track.road_height_at(model.position)
        snow_pass.place(_snow_pose(),track.sample_info(model.position))
        winter_fx.clear_spray()
    collision_cooldown = 0.0
    camera_shake_strength = 0.0
    camera_velocity_lead = Vector3.ZERO
    chase_is_blocked = false
    wall_collision_count = 0
    _update_visuals()
    _snap_cameras()
    if replay_recorder != null:
        replay_recorder.begin(self)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("game_pause") or event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _toggle_pause()
        return
    if not venue_ready:
        return
    if event.is_action_pressed("camera_toggle"):
        get_viewport().set_input_as_handled()
        _on_camera_requested()
    elif event.is_action_pressed("race_restart"):
        get_viewport().set_input_as_handled()
        _restart()
    elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_M:
        get_viewport().set_input_as_handled()
        get_tree().change_scene_to_file("res://scenes/boot.tscn")

