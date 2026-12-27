extends "res://tests/capture_rendering_quality.gd"
## Fixed production poses and receiver controls. Run in an isolated XDG_DATA_HOME.
## TRACK=touge|fuji, OUT_DIR=/absolute/path; --fixed-fps 60 --resolution 960x540.
const ARCS := {"touge": 942.657098650887, "fuji": 822.019679314659}
const LIGHTING = preload("res://scripts/lighting/race_environment.gd")

func _run() -> void:
    track_key = OS.get_environment("TRACK")
    if not ARCS.has(track_key) or not out.is_absolute_path() or DisplayServer.get_name() == "headless":
        printerr("FAIL: expected a rendered display, TRACK=touge|fuji and absolute OUT_DIR")
        quit(1)
        return
    if DirAccess.make_dir_recursive_absolute(out) != OK:
        quit(1)
        return
    seed(16401)
    DEV.set_value("developer", "shadow_quality", LIGHTING.SHADOW_QUALITY_NAMES.find("HIGH"))
    DEV.set_value("developer", "tree_shadows", true)
    var track_path := "res://tracks/fuji_speedway_short.json"
    var arc: float = ARCS[track_key]
    if track_key == "touge":
        # The parent builder selects CIRCUIT (kerbs) when a station is supplied.
        OS.set_environment("KERB_ARC_M", str(arc))
        await _build_touge()
        track_path = TOUGE_PATH
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/selected_track", track_path)
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.touch.hide()
    race.hud.hide()
    race.desktop_actions.hide()
    _freeze_animation(race)
    _park_at_kerb(arc)
    # Exercise real rubber strips and their surface sampling over the event paint.
    for i in 46:
        var at: Dictionary = race.track._road_at_arc(arc - 10.0 + 0.65 * i)
        var offset := 1.8 + 2.4 * sin(float(i) / 13.0)
        var left: Vector2 = at.centre + at.across * (offset - 0.75)
        var right: Vector2 = at.centre + at.across * (offset + 0.75)
        race.skid_node.sample_pair(race.track, false, -1, left, right)
    race.skid_node.break_stroke()
    var lane_beam := OS.get_environment("LANE_BEAM") == "1"
    var stills_only := lane_beam or OS.get_environment("STILLS_ONLY") == "1"
    var views := {}
    for mode in [0, 1]:
        race.set_camera_mode(mode, false)
        for preset in [TIME.Preset.DAY, TIME.Preset.GOLDEN_HOUR, TIME.Preset.NIGHT, TIME.Preset.DAWN]:
            if lane_beam and preset != TIME.Preset.NIGHT:
                continue
            race._apply_time_of_day(preset)
            if lane_beam:
                # Position both headlights over bare asphalt for a second control.
                var at: Dictionary = race.track._road_at_arc(arc - 16.0)
                var along := Vector2(at.across.y, -at.across.x)
                race.model.reset(at.centre, atan2(along.x, -along.y))
                race.road_y = race.track.road_height_at(at.centre)
                race.car_y = race.road_y
                race._update_visuals()
                race._snap_cameras()
            else:
                _park_at_kerb(arc)
            var camera: Camera3D = race.overhead if mode == 0 else race.chase
            var key := "%s-%s" % [["top", "chase"][mode], TIME.LABELS[preset].to_lower().replace(" ", "-")]
            var shot := await _frame()
            if not _write_image(shot, key):
                return
            var info := {"camera": str(camera.global_transform), "projection": int(camera.projection),
                "size": camera.size, "fov": camera.fov, "car": str(race.car_root.global_transform),
                "light_bits": race.lamps.bits, "sun_rotation": str(race.race_environment._sun.rotation),
                "sun_shadow": race.race_environment._sun.shadow_enabled,
                "blend": race.race_environment._sun.directional_shadow_blend_splits}
            if not stills_only:
                info["bench"] = await _bench()
            views[key] = info
            if preset == TIME.Preset.NIGHT:
                # Isolate the low beams, including their falloff on the road. Keep
                # emissive lenses, ambient, material bindings and camera fixed.
                for spot in race.lamps.spots:
                    spot.hide()
                if not _write_image(await _frame(), key + "-no-beams"):
                    return
                for spot in race.lamps.spots:
                    spot.show()
            if preset == TIME.Preset.GOLDEN_HOUR and not stills_only:
                # Same road-relative trajectory on both revisions, including slope,
                # steering direction, production camera fit and cascade selection.
                for frame in 12:
                    _park_at_kerb(arc + float(frame) * 0.35)
                    if not _write_image(await _frame(1), "%s-motion-%02d" % [key, frame]):
                        return
    var metadata := {"track": track_key, "station_m": arc, "motion_step_m": 0.35,
        "lane_beam": lane_beam, "window": [root.size.x, root.size.y], "engine": Engine.get_version_info().string,
        "api": RenderingServer.get_video_adapter_api_version(), "adapter": RenderingServer.get_video_adapter_name(),
        "quality": race.race_environment.describe(), "rubber_pairs": race.skid_node.update_count, "views": views}
    var file := FileAccess.open(out.path_join(track_key + ".json"), FileAccess.WRITE)
    file.store_string(JSON.stringify(metadata, "  ") + "\n")
    file.close()
    print("PASS: wrote race views for ", track_key)
    quit(0)

func _write_image(image: Image, key: String) -> bool:
    if image.save_png(out.path_join(track_key + "-" + key + ".png")) == OK:
        return true
    printerr("FAIL: could not save ", key)
    quit(1)
    return false
