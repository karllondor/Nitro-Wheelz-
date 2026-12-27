extends SceneTree
## v0.1.64 Task 01D live-scene capture runner (developer tool, needs a display; not in CI):
##   OUT_DIR=/abs/dir TRACK=touge|fuji CAMS=chase,top PRESETS="DAY,GOLDEN HOUR" \
##   CONFIGS="base-HIGH;iq-HIGH;m2:msaa=1,scale=1" \
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tests/task01d_capture.gd
## Analyse with tools/task01d_metrics.py. Software GL timings are NOT phone or GPU evidence.
##
## One race process, one fixed shadow state: the race loads with the HIGH render-quality profile
## (shadow atlas, filter, cascades, bias) and nothing below touches the sun, so every config differs
## ONLY in Viewport.msaa_3d / scaling_3d_scale. Physics, vegetation sway and cloud drift are frozen.
## CONFIG syntax (semicolon separated):
##   base-<LOW|MEDIUM|HIGH|ULTRA>   the image settings render_quality.gd applies today (its msaa and
##                                  pixel budget, replicated here without touching the shadows)
##   iq-<LOW|MEDIUM|HIGH|ULTRA>     image_quality.gd.apply_profile(root, profile, platform)
##   <label>:msaa=<0-3>,scale=<s>   explicit image_quality.gd override (msaa 0 off, 1 2x, 2 4x, 3 8x)
## Per view and config: a reference frame, a bench (median/p90/p95 frame ms, render CPU/GPU ms,
## draw calls, primitives, video memory) and, with MOTION=1, a sub-pixel camera slide (crops).
## The reference is ss2-msaa=2 (2.0 x, 4x MSAA) averaged over a 4x4 sub-pixel camera jitter:
## 16 jittered frames x 4 samples x 2x2 supersampling = 256 samples per output pixel.
const BUILDER = preload("res://scenes/terrain_builder.tscn")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const RACE = preload("res://scenes/race.tscn")
const DEV = preload("res://scripts/dev_settings.gd")
const RQ = preload("res://scripts/lighting/render_quality.gd")
const IQ = preload("res://scripts/lighting/image_quality.gd")
const ENV = preload("res://scripts/lighting/race_environment.gd")
const TOUGE_PATH := "user://task01d_touge.json"
const FUJI_PATH := "res://tracks/fuji_speedway_short.json"
const JITTER := 4
const MOTION_FRAMES := 16

var out := OS.get_environment("OUT_DIR")
var race
var track_key := ""
var manifest := {}
var where := ""

func _initialize() -> void:
    call_deferred("_run")

func _env_int(key: String, fallback: int) -> int:
    var v := OS.get_environment(key)
    return int(v) if v != "" else fallback

func _frame(settle: int = 4) -> Image:
    for i in settle:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _run() -> void:
    if out == "":
        out = OS.get_user_data_dir().path_join("task01d")
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_value("developer", "tree_shadows", false)
    DEV.set_value("developer", "touch_diagnostics", false)
    DEV.set_value("developer", "audio_debug", false)
    # Fixed shadow state for every comparison: the HIGH render-quality profile.
    DEV.set_value("developer", "shadow_quality", ENV.PROFILE_BASE + RQ.Profile.HIGH)
    var track := OS.get_environment("TRACK")
    if track == "" or track == "touge":
        track_key = "touge"
        await _build_touge()
        track = TOUGE_PATH
    elif track == "fuji":
        track_key = "fuji"
        track = FUJI_PATH
    else:
        track_key = track.get_file().get_basename()
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/selected_track", track)
    where = IQ.platform()
    var initial := {"msaa": root.msaa_3d, "mode": root.scaling_3d_mode, "scale": root.scaling_3d_scale}
    var t0 := Time.get_ticks_msec()
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    manifest["load_ms"] = Time.get_ticks_msec() - t0
    race.set_physics_process(false)
    race.set_process(false)
    if "_gov" in race.race_environment and not race.race_environment._gov.is_empty():
        race.race_environment._gov.done = true
    race.touch.hide()
    _hud(false)
    _freeze_animation(race)
    manifest["track"] = track_key
    manifest["engine"] = Engine.get_version_info().string
    manifest["rendering_method"] = RenderingServer.get_current_rendering_method()
    manifest["rendering_driver"] = RenderingServer.get_current_rendering_driver_name()
    manifest["adapter"] = RenderingServer.get_video_adapter_name()
    manifest["adapter_vendor"] = RenderingServer.get_video_adapter_vendor()
    manifest["api"] = RenderingServer.get_video_adapter_api_version()
    manifest["window_px"] = [root.size.x, root.size.y]
    manifest["canvas_px"] = [root.get_visible_rect().size.x, root.get_visible_rect().size.y]
    manifest["platform"] = where
    manifest["initial_viewport"] = initial
    manifest["race_loaded_viewport"] = {"msaa": root.msaa_3d, "mode": root.scaling_3d_mode, "scale": root.scaling_3d_scale}
    manifest["shadow"] = race.race_environment.describe().get("sun", {})
    manifest["shadow_profile"] = race.race_environment.describe().get("resolved", "?")
    var presets: Array = []
    for p in OS.get_environment("PRESETS").split(",", false):
        presets.append(TIME.LABELS.find(p.strip_edges()))
    if presets.is_empty():
        presets = [TIME.Preset.DAY, TIME.Preset.GOLDEN_HOUR]
    var cams: Array = OS.get_environment("CAMS").split(",", false)
    if cams.is_empty():
        cams = ["chase", "top"]
    var configs: Array = OS.get_environment("CONFIGS").split(";", false)
    if configs.is_empty():
        configs = ["base-HIGH", "iq-HIGH"]
    var views := {}
    for cam_name in cams:
        var mode: int = ["top", "chase", "chase-close"].find(cam_name)
        race.set_camera_mode(mode, false)
        for preset in presets:
            race._apply_time_of_day(preset)
            race._snap_cameras()
            var view_key := "%s-%s" % [cam_name, TIME.LABELS[preset].to_lower().replace(" ", "-")]
            views[view_key] = await _view(view_key, mode, configs)
    manifest["views"] = views
    if OS.get_environment("HUD") == "1":
        await _hud_shots()
    if OS.get_environment("RESIZE") == "1":
        await _resize_check()
    # Restoration: whatever was applied, restore() returns the window to its pre-race state.
    var final_describe := IQ.describe(root)
    IQ.restore(root)
    manifest["restore"] = {"before": final_describe.get("applied", false),
        "viewport": {"msaa": root.msaa_3d, "mode": root.scaling_3d_mode, "scale": root.scaling_3d_scale},
        "after_describe_applied": IQ.describe(root).applied}
    var f := FileAccess.open(out.path_join("%s.json" % track_key), FileAccess.WRITE)
    f.store_string(JSON.stringify(manifest, "  "))
    f.close()
    print("TASK01D wrote %s/%s.json" % [out, track_key])
    quit(0)

func _hud(visible_now: bool) -> void:
    if race.hud is CanvasItem:
        race.hud.visible = visible_now
    elif race.hud != null and race.hud.has_method("show"):
        race.hud.call("show" if visible_now else "hide")

## Apply one CONFIG string. Returns the diagnostics (module describe plus what was requested).
func _apply(config: String) -> Dictionary:
    IQ.restore(root)
    var d := {}
    if config.begins_with("base-"):
        var s := RQ.settings(RQ.NAMES.find(config.trim_prefix("base-")), where)
        root.msaa_3d = int(s.msaa) as Viewport.MSAA
        root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
        root.scaling_3d_scale = RQ.render_scale(root, float(s.pixel_budget))
        d = {"source": "render_quality.gd today", "msaa_3d": int(root.msaa_3d), "render_scale": root.scaling_3d_scale,
            "pixel_budget": s.pixel_budget, "applied": false}
    elif config.begins_with("iq-"):
        d = IQ.apply_profile(root, IQ.NAMES.find(config.trim_prefix("iq-")), where)
        d["source"] = "image_quality.gd"
    else:
        var parts := config.split(":")
        var overrides := {}
        for kv in parts[1].split(","):
            var pair := kv.split("=")
            overrides[pair[0]] = float(pair[1]) if pair[0] == "scale" else int(pair[1])
        d = IQ.apply_profile(root, IQ.Profile.HIGH, where, overrides)
        d["source"] = "image_quality.gd override"
    d["config"] = config
    return d

func _label(config: String) -> String:
    return config.split(":")[0]

func _view(view_key: String, mode: int, configs: Array) -> Dictionary:
    var camera: Camera3D = race.chase if mode != 0 else race.overhead
    var view := {"camera": camera.name, "ortho": camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
        "fov": camera.fov, "size": camera.size, "configs": {}}
    var d_focus: float = camera.global_position.distance_to(race.car_root.global_position)
    var pixel_m: float = (camera.size if view.ortho else 2.0 * d_focus * tan(deg_to_rad(camera.fov) * 0.5)) / float(root.size.y)
    view["pixel_m_at_car"] = pixel_m
    view["car_rect"] = _car_rect(camera)
    # Reference first (max quality, jittered): ground truth for the error metrics.
    var ref := _apply("ss2:msaa=2,scale=2.0")
    var base_pos := camera.position
    for j in JITTER * JITTER:
        var jx := (float(j % JITTER) + 0.5) / JITTER - 0.5
        var jy := (float(j / JITTER) + 0.5) / JITTER - 0.5
        camera.position = base_pos + camera.basis.x * jx * pixel_m + camera.basis.y * jy * pixel_m
        (await _frame(2 if j > 0 else 5)).save_png(out.path_join("%s-%s-ref-%02d.png" % [track_key, view_key, j]))
    camera.position = base_pos
    view["reference"] = {"config": "ss2:msaa=2,scale=2.0", "frames": JITTER * JITTER, "applied": ref}
    for config in configs:
        var label := _label(config)
        var applied := _apply(config)
        var image := await _frame(5)
        image.save_png(out.path_join("%s-%s-%s.png" % [track_key, view_key, label]))
        var row := {"applied": applied, "image_px": [image.get_width(), image.get_height()]}
        row["bench"] = await _bench()
        if OS.get_environment("MOTION") == "1":
            row["motion"] = await _motion(view_key, label, camera, pixel_m, view.car_rect)
        view.configs[label] = row
    IQ.restore(root)
    camera.position = base_pos
    return view

## The camera slides a quarter pixel (at the car's depth) per frame sideways for MOTION_FRAMES frames.
## Frames are cropped around the car so the sequence stays small; the metrics tool compares
## temporal stability of edges between configs.
func _motion(view_key: String, label: String, camera: Camera3D, pixel_m: float, car_rect: Array) -> Dictionary:
    var base_pos := camera.position
    var cx := int((car_rect[0] + car_rect[2]) * 0.5)
    var cy := int((car_rect[1] + car_rect[3]) * 0.5)
    var size := root.size
    var w := mini(480, size.x)
    var h := mini(270, size.y)
    var crop := Rect2i(clampi(cx - w / 2, 0, size.x - w), clampi(cy - h / 2, 0, size.y - h), w, h)
    for i in MOTION_FRAMES:
        camera.position = base_pos + camera.basis.x * 0.25 * pixel_m * i
        var image := await _frame(2 if i > 0 else 4)
        image.get_region(crop).save_png(out.path_join("%s-%s-%s-motion-%02d.png" % [track_key, view_key, label, i]))
    camera.position = base_pos
    return {"crop": [crop.position.x, crop.position.y, crop.size.x, crop.size.y], "frames": MOTION_FRAMES, "step_px": 0.25}

func _bench() -> Dictionary:
    var vp := root.get_viewport_rid()
    RenderingServer.viewport_set_measure_render_time(vp, true)
    var frames := _env_int("BENCH_FRAMES", 24)
    var warmup := _env_int("BENCH_WARMUP", 6)
    for i in warmup:
        await process_frame
    var samples := PackedFloat32Array()
    var cpu := 0.0
    var gpu := 0.0
    var previous := Time.get_ticks_usec()
    for i in frames:
        await process_frame
        var now := Time.get_ticks_usec()
        samples.append(float(now - previous) / 1000.0)
        previous = now
        cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
        gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
    samples.sort()
    var r := {"warmup_frames": warmup, "samples": frames,
        "frame_ms_median": samples[samples.size() / 2], "frame_ms_p90": samples[mini(int(samples.size() * 0.9), samples.size() - 1)],
        "frame_ms_p95": samples[mini(int(samples.size() * 0.95), samples.size() - 1)], "frame_ms_max": samples[samples.size() - 1],
        "render_cpu_ms": cpu / frames, "render_gpu_ms": gpu / frames}
    for pass_name in ["visible", "shadow"]:
        var t := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if pass_name == "visible" else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
        r[pass_name + "_primitives"] = RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
        r[pass_name + "_draw_calls"] = RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
    r["video_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
    r["texture_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
    RenderingServer.viewport_set_measure_render_time(vp, false)
    return r

## HUD stays at native resolution while the 3D view is scaled: the same HUD frame at 3D scale 1.0 and 0.5.
func _hud_shots() -> void:
    race.set_camera_mode(1, false)
    race._snap_cameras()
    _hud(true)
    for scale in [1.0, 0.5]:
        _apply("hud%s:msaa=0,scale=%s" % [str(scale), str(scale)])
        (await _frame(5)).save_png(out.path_join("%s-hud-scale-%s.png" % [track_key, str(scale)]))
    IQ.restore(root)
    _hud(false)

## Live window resize / orientation change inside the race: the module's own size hook must re-decide the
## scale (desktop ULTRA supersamples only while the 3D buffer fits its budget; a mobile LOW profile is
## budgeted by pixel count whatever the orientation). A frame is saved at each size.
func _resize_check() -> void:
    race.set_camera_mode(0, false)
    race._snap_cameras()
    _hud(true)
    var steps := []
    var sizes := [Vector2i(1280, 720), Vector2i(540, 1170), Vector2i(1080, 2400), Vector2i(2400, 1080), Vector2i(1280, 720)]
    for case in [["ULTRA", IQ.Profile.ULTRA, "desktop"], ["LOW", IQ.Profile.LOW, "mobile"]]:
        IQ.apply_profile(root, int(case[1]), String(case[2]))
        for size in sizes:
            root.size = size  # no window manager under Xvfb: Window.size drives the same viewport resize path
            var image := await _frame(6)
            var d := IQ.describe(root)
            steps.append({"profile": case[0], "platform": case[2], "requested_px": [size.x, size.y], "native_px": d.native_px,
                "canvas_px": d.canvas_size, "render_scale": d.render_scale, "render_3d_px": d.render_3d_px,
                "msaa_3d": d.msaa_3d, "image_px": [image.get_width(), image.get_height()]})
            image.save_png(out.path_join("%s-resize-%s-%dx%d.png" % [track_key, case[0], size.x, size.y]))
        IQ.restore(root)
    root.size = Vector2i(1280, 720)
    _hud(false)
    manifest["resize"] = steps

func _car_rect(camera: Camera3D) -> Array:
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    var c: Vector3 = race.car_root.global_position
    for x in [-3.0, 3.0]:
        for z in [-3.0, 3.0]:
            for y in [0.0, 1.6]:
                var p := c + Vector3(x, y, z)
                if camera.is_position_behind(p):
                    continue
                var s := camera.unproject_position(p)
                lo = lo.min(s)
                hi = hi.max(s)
    var size := root.get_visible_rect().size
    var scale := Vector2(root.size) / size
    return [clampf(lo.x, 0, size.x) * scale.x, clampf(lo.y, 0, size.y) * scale.y,
        clampf(hi.x, 0, size.x) * scale.x, clampf(hi.y, 0, size.y) * scale.y]

func _build_touge() -> void:
    DirAccess.remove_absolute("user://nitro_terrain_builder_draft.json")
    var b: Node3D = BUILDER.instantiate()
    root.add_child(b)
    await process_frame
    b._pick_country("japan")
    b._pick_landscape("jp_touge")
    b.terrain_seed = 1
    b._pick_event("club")
    b.generate_terrain(false)
    b._enter_build()
    TT.generate_loop(b.grid, b.world.field, b.descriptor(), 7)
    b.route_start = TT.route_order(b.grid)["order"][0]
    b.road_style = "road"
    b._after_edit()
    b._write(TOUGE_PATH, "TASK01D TOUGE", "player_terrain_track")
    root.remove_child(b)
    b.free()

func _freeze_animation(node: Node) -> void:
    for child in node.find_children("*", "GeometryInstance3D", true, false):
        var g := child as GeometryInstance3D
        var mats: Array[Material] = []
        if g.material_override != null:
            mats.append(g.material_override)
        if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
            for s in (g as MeshInstance3D).mesh.get_surface_count():
                var m := (g as MeshInstance3D).get_active_material(s)
                if m != null:
                    mats.append(m)
        if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
            var mm: Mesh = (g as MultiMeshInstance3D).multimesh.mesh
            for s in mm.get_surface_count():
                if mm.surface_get_material(s) != null:
                    mats.append(mm.surface_get_material(s))
        for m in mats:
            if m is ShaderMaterial:
                var sm := m as ShaderMaterial
                if sm.shader != null and sm.shader.code.contains("uniform float sway"):
                    sm.set_shader_parameter("sway", 0.0)
                if sm.shader != null and sm.shader.code.contains("uniform vec2 wind"):
                    sm.set_shader_parameter("wind", Vector2.ZERO)
