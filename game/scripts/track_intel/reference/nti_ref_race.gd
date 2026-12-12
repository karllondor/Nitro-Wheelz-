extends "res://scripts/race/race.gd"
## NITRO REFERENCE DRIFT PACK 1.0 (#164) · LAB race (reference package only).
##
## Scene: res://scenes/labs/nti_ref_race.tscn (this script + the NTI reference session child).
## The production race, unchanged, on an official reference track. _ready() below is a VERBATIM copy of
## race.gd _ready() (lines 149-310 at the pinned base) with exactly ONE line changed: the track class is
## NtiReferenceTrack (ordered route sampling across shared asphalt, official layout binding) instead of
## NitroDriftTrack. Physics, input arbitration, cameras, audio, scoring (NITRO CLASSIC), replay recording
## and the results screen are inherited from race.gd untouched.
## game/tests/track_intel/test_reference_pack.gd diffs this copy against race.gd and fails on any drift.

const REF_TRACK = preload("res://scripts/track_intel/reference/nti_reference_track.gd")
const COPY_OF := "race.gd _ready"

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
    track = (PARK_TRACK if wanted_track == PARK_LAYOUT.TRACK_PATH else REF_TRACK).new()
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
