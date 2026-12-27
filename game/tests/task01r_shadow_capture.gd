extends "res://tests/capture_rendering_quality.gd"
## Task 01R (independent rendering challenge) matched shadow capture. Developer tool,
## needs a display and the Compatibility renderer (not in CI). It extends the 01B/01A
## harness (same circuits, kerb stations, frozen animation, camera rigs) and reproduces
## the Task 01C measurement method (01C task01c_shadow_capture.gd, PR #86) so results are
## directly comparable with the published 01C numbers: at MOTION_VIEW the barrier casters
## are switched off once, then car and camera advance together 4 cm per pose and only the
## player car's casters are toggled. Additions: the screen line where the first cascade
## ends (the seam of unblended splits) and the effective blend state per shot.
##   OUT_DIR=/abs LABEL=cand PROFILE=HIGH TRACK=touge KERB_ARC_M=942.657098650887 \
##   MOTION_VIEW=chase-golden-hour CAMS=chase PRESETS="GOLDEN HOUR" TREES=1 QUICK=1 \
##   xvfb-run -a -s "-screen 0 960x540x24" godot --path game --audio-driver Dummy \
##     --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 \
##     --script res://tests/task01r_shadow_capture.gd
## Knobs of the parent harness stay available for one-factor runs (ATLAS, BLEND, ...).
const MOTION_FRAMES := 9
const FRAME_SAMPLES := 24
const SEAM_COLUMNS := 17

func _run() -> void:
    if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
        printerr("FAIL: a rendering Compatibility display is required")
        quit(1)
        return
    if OS.get_environment("QUICK") != "1" or OS.get_environment("KERB_ARC_M") == "" or out == "":
        printerr("FAIL: set QUICK=1, KERB_ARC_M and OUT_DIR")
        quit(1)
        return
    var changes := {}
    for key in ["ATLAS", "A16", "MSAA", "FILTER", "ROLL", "SPLITS", "RANGE", "NBIAS", "BIAS", "FADE", "BLEND", "MAXD", "TOP_DIST"]:
        if OS.get_environment(key) != "":
            changes[key] = OS.get_environment(key)
    manifest["experimental_overrides"] = changes
    manifest["context"] = {"engine": Engine.get_version_info().hash, "os": OS.get_name(),
        "method": RenderingServer.get_current_rendering_method(),
        "driver": RenderingServer.get_current_rendering_driver_name(),
        "vendor": RenderingServer.get_video_adapter_vendor(), "adapter": RenderingServer.get_video_adapter_name(),
        "api": RenderingServer.get_video_adapter_api_version()}
    await super._run()

## Experiment only (TOP_DIST=<m>, not a production change): an orthographic camera's image
## does not depend on its distance along the view axis, but Godot's cascade sphere encloses
## the frustum slice from the camera's near plane, i.e. the whole air column above the
## track. Moving the top-down camera closer shrinks that sphere. Any clipping or fog change
## shows up as a difference in the unshadowed frame against the normal camera distance.
func _overrides() -> void:
    super._overrides()
    var dist := OS.get_environment("TOP_DIST")
    if dist == "" or root.get_camera_3d() != race.overhead:
        return
    var cam: Camera3D = race.overhead
    var rig := Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP)
    var depth := rig.dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized())
    manifest["top_dist_m"] = float(dist)
    # The parent calls this right after race._snap_cameras() resets the rig, so move once.
    cam.global_position += -cam.global_basis.z * (depth - float(dist))
    var view := root.get_visible_rect().size
    var base_size: float = race.OVERHEAD_BASE_PORTRAIT if view.y > view.x else race.OVERHEAD_BASE_LANDSCAPE
    race.race_environment.fit_shadows(cam, view.x / view.y, base_size / race._zoom_factor_for_speed(INF), float(dist))

func _pair(key: String) -> void:
    await super._pair(key)
    var camera: Camera3D = root.get_camera_3d()
    manifest["seam_" + key] = _seam(camera)
    if key != OS.get_environment("MOTION_VIEW"):
        return
    var walls := {}
    for wall_name in ["Walls from Track DNA edges", "Barrier advertising band"]:
        var wall := race.track.find_child(wall_name, true, false) as GeometryInstance3D
        assert(wall != null)
        walls[wall] = wall.cast_shadow
        wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _save(await _frame(1), key + "-no-barrier-shadow")
    for wall in walls:
        wall.cast_shadow = walls[wall]
    var car: Node3D = race.car_root
    var car_origin := car.global_position
    var camera_origin := camera.global_position
    var forward := Vector3(-car.global_basis.z.x, 0.0, -car.global_basis.z.z).normalized()
    var casters := {}
    for child in car.find_children("*", "GeometryInstance3D", true, false):
        var geometry := child as GeometryInstance3D
        if geometry.is_visible_in_tree() and geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            casters[geometry] = geometry.cast_shadow
    assert(not casters.is_empty())
    for i in MOTION_FRAMES:
        var shift := forward * (0.04 * i)
        car.global_position = car_origin + shift
        camera.global_position = camera_origin + shift
        var stem := "%s-drive%02d" % [key, i]
        _save(await _frame(1), stem + "-lit")
        for geometry in casters:
            if casters[geometry] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                geometry.hide()
            else:
                geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _save(await _frame(1), stem + "-no-car-shadow")
        for geometry in casters:
            geometry.cast_shadow = casters[geometry]
            if casters[geometry] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
                geometry.show()
    car.global_position = car_origin
    camera.global_position = camera_origin
    manifest["motion"] = {"view": key, "poses": MOTION_FRAMES, "step_m": 0.04,
        "forward": [forward.x, forward.y, forward.z], "car_casters": casters.size()}

## Screen polyline where the view depth on the car's ground plane equals the end of the
## first cascade (renderer_scene_cull.cpp: distances[1] = near + split_1 x range; ortho
## cameras use the camera far plane as the range). Empty when the line is off screen.
func _seam(camera: Camera3D) -> Dictionary:
    var near := camera.near
    var ortho := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
    var far := camera.far if ortho else minf(sun.directional_shadow_max_distance, camera.far)
    var d1 := near + sun.directional_shadow_split_1 * (far - near)
    var ground: float = race.car_root.global_position.y
    var view := root.get_visible_rect().size
    var inv := camera.global_transform.affine_inverse()
    var points: Array = []
    for c in SEAM_COLUMNS:
        var x := view.x * float(c) / float(SEAM_COLUMNS - 1)
        var previous := NAN
        for y in range(0, int(view.y)):
            var o := camera.project_ray_origin(Vector2(x, y))
            var n := camera.project_ray_normal(Vector2(x, y))
            if absf(n.y) < 1e-5:
                continue
            var t := (ground - o.y) / n.y
            if t <= 0.0:
                continue
            var depth := -(inv * (o + n * t)).z
            if not is_nan(previous) and (previous - d1) * (depth - d1) <= 0.0:
                points.append([x / view.x, float(y) / view.y])
                break
            previous = depth
    return {"split_end_m": d1, "range_m": far, "blend": sun.directional_shadow_blend_splits,
        "normalized_screen_points": points}

func _bench() -> Dictionary:
    # Same interval as 01C: six settle frames, then 24 timed intervals with no readback.
    for i in 6:
        await process_frame
    var samples: Array[float] = []
    var previous := Time.get_ticks_usec()
    for i in FRAME_SAMPLES:
        await process_frame
        var now := Time.get_ticks_usec()
        samples.append((now - previous) / 1000.0)
        previous = now
    var ordered := samples.duplicate()
    ordered.sort()
    var result := {"frame_ms": samples,
        "frame_ms_median": (ordered[11] + ordered[12]) / 2.0,
        "frame_ms_p90": ordered[ceili(FRAME_SAMPLES * 0.90) - 1],
        "frame_ms_p95": ordered[ceili(FRAME_SAMPLES * 0.95) - 1],
        "video_mem_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
        "texture_mem_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)}
    for pass_name in ["visible", "shadow"]:
        var kind := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if pass_name == "visible" else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
        result[pass_name + "_draw_calls"] = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
        result[pass_name + "_primitives"] = RenderingServer.viewport_get_render_info(root.get_viewport_rid(), kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
    return result
