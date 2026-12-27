extends "res://tests/capture_rendering_quality.gd"
## Native Compatibility evidence. Set OUT_DIR to a unique directory.
## Optional CARS=a86_kitsune,a86_kaiju and BENCH=1 for paired frame timings.
## CHASE_CLOSE_ONLY=1 captures just that camera in all three presets.
## Run the same script on the baseline with --script /absolute/path/to/this/file.

const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const STUDIO = preload("res://scenes/replay/studio.tscn")
const TAKE = preload("res://scripts/replay/replay_take.gd")
const QUALITY = preload("res://scripts/lighting/render_quality.gd")
const TRACK := "res://tracks/fuji_speedway_short.json"
const ARC := 822.019679314659
const PRESETS := [TIME.Preset.DAY, TIME.Preset.DAWN, TIME.Preset.GOLDEN_HOUR]
const RACE_CAMERAS := ["top", "chase", "chase-close"]
var chase_close_only := OS.get_environment("CHASE_CLOSE_ONLY") == "1"
var failures := 0

func _run() -> void:
    if out.is_empty() or DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
        push_error("Set OUT_DIR and run on a native OpenGL Compatibility display")
        quit(1)
        return
    Engine.max_fps = 0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    DEV.set_value("developer", "shadow_quality", DEV.RENDER_PROFILE_BASE + QUALITY.Profile.MEDIUM)
    DEV.set_value("developer", "atmosphere_clouds", false)
    seed(1)
    var ids := OS.get_environment("CARS").split(",", false)
    if ids.is_empty():
        ids = PackedStringArray(["a86_kitsune", "a86_kaiju", "e30", "red", "white", "blue"])
    DirAccess.make_dir_recursive_absolute(out)
    var output := {}
    for id in ids:
        output[id] = await _capture_car(id)
    var file := FileAccess.open(out.path_join("results.json"), FileAccess.WRITE)
    if file == null:
        push_error("Could not write capture results to " + out)
        quit(1)
        return
    file.store_string(JSON.stringify(output, "  "))
    file.close()
    quit(1 if failures else 0)

func _capture_car(id: String) -> Dictionary:
    ProjectSettings.set_setting("nitro/car_variant", id)
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.touch.hide()
    race.hud.hide()
    for child in race.get_children():
        if child is CanvasLayer and child.has_method("hide"):
            child.hide()
    _freeze_animation(race)
    var info := {"quality": race.race_environment.describe(), "shots": {}}
    for preset in PRESETS:
        race._apply_time_of_day(preset)
        _park_at_kerb(ARC)
        # Retain the actual game cameras and orient the car on the track centre.
        var section: Dictionary = race.track._road_at_arc(ARC)
        race.model.reset(section.centre, race.model.heading + deg_to_rad(22.0))
        race.road_y = race.track.road_height_at(section.centre)
        race.car_y = race.road_y
        race._update_visuals()
        for mode in range(2 if chase_close_only else 0, RACE_CAMERAS.size()):
            race.set_camera_mode(mode, false)
            race._snap_cameras()
            var key := "%s-%s" % [RACE_CAMERAS[mode], TIME.LABELS[preset].to_lower().replace(" ", "-")]
            info.shots[key] = await _capture(id, key, race.car_root)
        if chase_close_only:
            continue
        var studio = STUDIO.instantiate()
        studio.current_take = _take(id, preset)
        studio.race = race
        race.add_child(studio)
        if studio.stage == null:
            push_error("Failed to open Replay Studio for " + id)
            failures += 1
            break
        studio.stage.director.mode = studio.stage.director.ORBIT
        studio.seek(0.5)
        await _frame()
        studio.layer.hide()
        studio.stage.display(0.5, true)
        var key: String = "replay-" + TIME.LABELS[preset].to_lower().replace(" ", "-")
        info.shots[key] = await _capture(id, key, studio.stage.car)
        studio._close()
        await process_frame
        await process_frame
        race.set_physics_process(false)
        race.set_process(false)
    unload_current_scene()
    await process_frame
    return info

func _take(id: String, preset: int):
    var take := TAKE.new()
    var model: Dictionary = CARS.info(id)
    var car := race.car_root as Node3D
    take.meta = {"track_path": TRACK, "layout_sha256": FileAccess.get_sha256(TRACK), "track_id": "fuji_speedway_short",
        "car": id, "car_kind": "factory", "car_sha256": FileAccess.get_sha256(model.get("factory_model", model.profile)),
        "cosmetics": {}, "preset": preset, "scale": car.scale.x, "atmosphere": race.race_environment.atmosphere_state()}
    var q := car.quaternion
    var row := PackedFloat32Array([0, car.position.x, car.position.y, car.position.z, q.x, q.y, q.z, q.w,
        0, 0, 1500, 0, 0, 0, 0, 0, 0, 0, ARC, 0])
    take.frames.append_array(row)
    row[TAKE.T] = 2.0
    take.frames.append_array(row)
    return take

func _capture(id: String, key: String, car: Node3D) -> Dictionary:
    var camera := root.get_camera_3d()
    var image := await _frame(5)
    var name := "%s__%s.png" % [id, key]
    if image.save_png(out.path_join(name)) != OK:
        failures += 1
    var rid := root.get_viewport_rid()
    var info := {"camera": str(camera.global_transform), "car": str(car.global_transform), "screen": str(camera.unproject_position(car.global_position + Vector3.UP * 0.7))}
    for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
        var pass_name: String = ["visible", "shadow"][type]
        info[pass_name + "_draws"] = RenderingServer.viewport_get_render_info(rid, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
        info[pass_name + "_triangles"] = RenderingServer.viewport_get_render_info(rid, type, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
    if OS.get_environment("BENCH") == "1" and key in ["top-day", "chase-dawn", "chase-close-dawn", "replay-golden-hour"]:
        var caster := _glass_caster(car)
        if caster == null:
            push_error("Paired benchmark requires the glass caster")
            failures += 1
        else:
            info["paired_ms"] = await _paired_timings(caster)
    print("CAPTURE ", name, " ", info)
    return info


func _glass_caster(car: Node3D) -> MeshInstance3D:
    for node in car.find_children("*", "MeshInstance3D", true, false):
        var caster := node.get_node_or_null("Glass shadow") as MeshInstance3D
        if caster != null:
            return caster
    return null


func _paired_timings(caster: MeshInstance3D) -> Dictionary:
    # Compare the same initialized scene in ABBA order to reduce run-to-run and warm-up noise.
    var samples := {"off": [], "on": []}
    for enabled in [false, true, true, false]:
        caster.visible = enabled
        for i in 8:
            await RenderingServer.frame_post_draw
        var key := "on" if enabled else "off"
        var previous := Time.get_ticks_usec()
        for i in 24:
            await RenderingServer.frame_post_draw
            var now := Time.get_ticks_usec()
            samples[key].append((now - previous) / 1000.0)
            previous = now
    caster.show()
    return samples
