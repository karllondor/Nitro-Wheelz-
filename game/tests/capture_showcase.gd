extends "res://tests/capture_rendering_quality.gd"
## Visuals 2.0 before / after stills (developer tool, needs a display). One run =
## one track, several stations, presets and cameras, always at identical poses:
##   OUT_DIR=/abs/dir TRACK=res://tracks/shin_kawa_v2.json CAR=e30 STATIONS=120,400 \
##   TIMES=DAY,NIGHT CAMS=top,chase,hero PROFILE=HIGH xvfb-run -a -s "-screen 0 1280x720x24" \
##     godot --path game --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 \
##     --script res://tests/capture_showcase.gd
## TRACK: a res:// track, touge (generated TOUGE MOUNTAIN loop), park, or
## region:<archetype> (the event workshop road in that terrain region).
## Cameras: top / chase / close = the three game cameras, hero = low front three
## quarter, wheel = close-up of the front wheel, wide = high scenic view.
## POLISH=0 = SURFACE POLISH off. SMOKE=1 adds a second of tyre smoke. SEASON=1 = winter. SLIDE=1 (default) poses the car in a drift. TIMING=1 prints frame costs
## (software GL here: only useful as a before / after ratio, never as phone FPS).
const CAM_MODES := {"top": 0, "chase": 1, "close": 2}
var free_cam: Camera3D

func _env(key: String, fallback: String) -> String:
    var value := OS.get_environment(key)
    return value if value != "" else fallback

func _run() -> void:
    if out == "" or DisplayServer.get_name() == "headless":
        printerr("Set OUT_DIR and use a rendering display")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(1)
    preload("res://scripts/winter/season.gd").select(int(_env("SEASON", "0")))
    DEV.set_value("developer", "shadow_quality", DEV.RENDER_QUALITY_NAMES.find(_env("PROFILE", "HIGH")))
    DEV.set_value("developer", "surface_polish", _env("POLISH", "1") == "1")
    # Nothing here is saved before the pose is ready, so skip drawing the loading
    # frames (software GL). The flag needs --fixed-fps for frame-counted waits.
    RenderingServer.render_loop_enabled = false
    var track := _env("TRACK", "res://tracks/shin_kawa_v2.json")
    var key := track.get_file().get_basename()
    if track == "touge":
        await _build_touge()
        track = TOUGE_PATH
    elif track == "park":
        ProjectSettings.set_setting("nitro/park_mode", "free")
        track = PROTOCOL.PARK_PATH
    elif track.begins_with("region:"):
        key = track.trim_prefix("region:")
        track = _region_track(key)
    ProjectSettings.set_setting("nitro/car_variant", _env("CAR", "red"))
    ProjectSettings.set_setting("nitro/selected_track", track)
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    free_cam = Camera3D.new()
    free_cam.near = 0.08
    free_cam.far = 6000.0
    race.add_child(free_cam)
    for station in _env("STATIONS", "60").split(","):
        for time in _env("TIMES", "DAY").split(","):
            race._apply_time_of_day(TIME.LABELS.find(time))
            _override_environment()
            for cam in _env("CAMS", "top,chase,hero").split(","):
                _pose(float(station))
                _aim(cam)
                RenderingServer.render_loop_enabled = true
                var name := "%s-%s-%s-%s" % [key, station, time.to_lower().replace(" ", "-"), cam]
                (await _frame(4)).save_png(out.path_join(name + ".png"))
                if OS.get_environment("TIMING") == "1":
                    print("TIMING %s %.1f ms draws %d prims %d" % [name, await _cost(),
                        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
                        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
                RenderingServer.render_loop_enabled = false
    print("SHOWCASE SAVED ", key)
    quit(0)

## ENV="tonemap_mode=2;tonemap_exposure=1.2" tries Environment values without a code change.
func _override_environment() -> void:
    for pair in _env("ENV", "").split(";", false):
        var parts := pair.split("=")
        race.race_environment._world.environment.set(parts[0], str_to_var(parts[1]))

func _region_track(archetype: String) -> String:
    var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/event_workshop_29.json"))
    route.world.archetype = archetype
    route.world.country = NitroTerrainCatalog.info(archetype).country
    route.world.event_mode = "practice"
    route.erase("elevation")
    route.road_style = "circuit"
    var path := "user://showcase_%s.json" % archetype
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_string(JSON.stringify(route))
    file.close()
    return path

func _pose(arc: float) -> void:
    _park_at_kerb(arc)
    var at: Dictionary = race.track._road_at_arc(arc)
    var slide := deg_to_rad(28.0) if _env("SLIDE", "1") == "1" else 0.0
    race.model.reset(at.centre, race.model.heading + slide)
    race._update_visuals()
    if race.car_root.has_method("set_motion"):
        race.car_root.set_motion(-slide * 0.9, 0.0, 0.016)
    if _env("SMOKE", "0") == "1":
        # One second of drift smoke along the last metres before the pose.
        var smoke := preload("res://scripts/race/tyre_smoke.gd")
        var end: Vector2 = race.model.position
        for i in 66:
            var from: Dictionary = race.track._road_at_arc(maxf(arc - 15.0 * (1.0 - i / 65.0), 0.0))
            race.model.position = from.centre
            race._update_visuals()
            for emitter: CPUParticles3D in race.tyre_smoke:
                emitter.visible = true
                smoke.advance(emitter, true, 1.0 / 60.0)
        race.model.position = end
    race._snap_cameras()

func _aim(cam: String) -> void:
    if CAM_MODES.has(cam):
        race.set_camera_mode(CAM_MODES[cam], false)
        race._snap_cameras()
        return
    var car: Node3D = race.car_root
    var b := car.global_basis.orthonormalized()
    var o := car.global_position
    match cam:
        "wheel":
            free_cam.fov = 26.0
            free_cam.global_position = o + b * Vector3(-3.6, 0.75, -3.0)
            free_cam.look_at(o + b * Vector3(-0.85, 0.42, -1.45))
        "wide":
            free_cam.fov = 62.0
            free_cam.global_position = o + b * Vector3(-16.0, 15.0, 24.0)
            free_cam.look_at(o + b * Vector3(6.0, 1.0, -26.0))
        "rear":
            free_cam.fov = 38.0
            free_cam.global_position = o + b * Vector3(3.6, 1.35, 6.2)
            free_cam.look_at(o + Vector3.UP * 0.62)
        _:
            free_cam.fov = 38.0
            free_cam.global_position = o + b * Vector3(-3.9, 1.05, -6.3)
            free_cam.look_at(o + Vector3.UP * 0.62)
    free_cam.make_current()

func _cost() -> float:
    var samples: Array[float] = []
    for i in 7:
        var began := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        samples.append((Time.get_ticks_usec() - began) * 0.001)
    samples.sort()
    return samples[3]
