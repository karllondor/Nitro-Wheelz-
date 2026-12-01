extends SceneTree
## v0.1.63 Task 01 (rendering quality) capture + benchmark harness. Developer tool, needs
## a display (not in CI):
##   OUT_DIR=/abs/dir LABEL=before TRACK=touge xvfb-run -a -s "-screen 0 1200x540x24" \
##     godot --path game --rendering-driver opengl3 --resolution 1200x540 \
##     --script res://tests/capture_rendering_quality.gd
## Analyse with: python3 tools/render_quality_metrics.py OUT_DIR
##
## TRACK: touge (TOUGE MOUNTAIN loop, seed 1, ROAD surface, Club event: the owner's
## "Touge Circuit" reproduction used since issue #48), park (Nitro Wheelz Park) or a
## res:// track JSON. The car stands at its start; physics, race process, vegetation
## sway and cloud drift are frozen so frames differ ONLY by what the harness changes.
## Cameras are placed by race._snap_cameras() (deterministic, same pose for every
## build), presets DAY and GOLDEN HOUR (PRESETS=DAY,GOLDEN HOUR to override).
## Per camera and preset it writes LIT (sun shadows on) and FLAT (sun shadows off)
## frames; the shadow mask is FLAT - LIT, so camera motion cancels out:
##   *-lit / *-flat            the reference view
##   *-nudge<n>-lit / -flat    sub-pixel lens + 1 mm camera nudges (temporal shimmer)
##   *-motion<n>-lit / -flat   car + camera slide 4 cm per step (crawl while driving)
##   *-zoom<n>-lit / -flat     lens zoom with speed (chase FOV / top-down size)
##   *-far-lit                 shadows to 400 m (what the max distance hides = pop-in)
## and a JSON manifest with the effective renderer settings, car screen rect, cascade
## geometry and RenderingServer counters (visible and shadow passes) plus frame times.
## Frame times under xvfb/llvmpipe are SOFTWARE rendering, never phone/GPU evidence.
## Optional: TREES=1 (tree sun shadows), PROFILE=<RENDER QUALITY option name or index>,
## QUICK=1 (reference views only), BENCH_FRAMES (default 24),
## CAMS=top,chase,chase-close (the default captures chase and top).
## KERB_ARC_M parks at a station on the right edge, 2.25 m inside the track
## edge; the generated Touge then uses its CIRCUIT surface so it has kerbs.
const BUILDER = preload("res://scenes/terrain_builder.tscn")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const RACE = preload("res://scenes/race.tscn")
const DEV = preload("res://scripts/dev_settings.gd")
const PROTOCOL = preload("res://scripts/net/net_protocol.gd")
const TOUGE_PATH := "user://render_quality_touge.json"
const NUDGES := 6
const MOTION_STEPS := 12
const ZOOM_STEPS := 8

var out := OS.get_environment("OUT_DIR")
var label := OS.get_environment("LABEL")
var race
var sun: DirectionalLight3D
var manifest := {}
var track_key := ""

func _initialize() -> void:
    call_deferred("_run")

func _frame(settle: int = 3) -> Image:
    for i in settle:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _save(image: Image, name: String) -> void:
    image.save_png(out.path_join("%s-%s-%s.png" % [label, track_key, name]))

func _pair(name: String) -> void:
    sun.shadow_enabled = true
    _save(await _frame(), name + "-lit")
    sun.shadow_enabled = false
    _save(await _frame(), name + "-flat")
    sun.shadow_enabled = true

func _env_float(key: String, fallback: float) -> float:
    var v := OS.get_environment(key)
    return float(v) if v != "" else fallback

func _run() -> void:
    if out == "":
        out = OS.get_user_data_dir().path_join("render_quality")
    if label == "":
        label = "run"
    DirAccess.make_dir_recursive_absolute(out)
    DEV.set_value("developer", "tree_shadows", OS.get_environment("TREES") == "1")
    # OVERLAYS=1: DEVELOPER touch diagnostics + audio debug overlays (their cost).
    DEV.set_value("developer", "touch_diagnostics", OS.get_environment("OVERLAYS") == "1")
    DEV.set_value("developer", "audio_debug", OS.get_environment("OVERLAYS") == "1")
    # PROFILE: a DEVELOPER > RENDER QUALITY option, by name ("SOFT + 4096", "AUTO",
    # "HIGH" ...) or index; unset = whatever user://nitro_dev.cfg holds (default AUTO).
    var profile := OS.get_environment("PROFILE")
    if profile != "":
        var names: Array = load("res://scripts/lighting/race_environment.gd").SHADOW_QUALITY_NAMES
        var index := names.find(profile)
        DEV.set_value("developer", "shadow_quality", index if index >= 0 else int(profile))
    var track := OS.get_environment("TRACK")
    if track == "" or track == "touge":
        track_key = "touge"
        await _build_touge()
        track = TOUGE_PATH
    elif track == "park":
        track_key = "park"
        ProjectSettings.set_setting("nitro/park_mode", "free")
        track = PROTOCOL.PARK_PATH
    else:
        track_key = track.get_file().get_basename()
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/selected_track", track)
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
    # Frames here are seconds apart (software GL, analysis): never let AUTO's
    # frame-time fallback react to that.
    if "_gov" in race.race_environment and not race.race_environment._gov.is_empty():
        race.race_environment._gov.done = true
    race.touch.hide()
    if race.hud is CanvasItem:
        race.hud.hide()
    elif race.hud != null and race.hud.has_method("hide"):
        race.hud.hide()
    _freeze_animation(race)
    var kerb_arc := OS.get_environment("KERB_ARC_M")
    if kerb_arc != "":
        if not kerb_arc.is_valid_float() or not race.track.has_node("Blue white kerbs"):
            printerr("FAIL: KERB_ARC_M requires a numeric station and a circuit with kerbs")
            quit(1)
            return
        _park_at_kerb(float(kerb_arc))
        manifest["kerb_arc_m"] = float(kerb_arc)
    manifest["label"] = label
    manifest["track"] = track_key
    manifest["engine"] = Engine.get_version_info().string
    manifest["adapter"] = RenderingServer.get_video_adapter_name()
    manifest["adapter_vendor"] = RenderingServer.get_video_adapter_vendor()
    manifest["api"] = RenderingServer.get_video_adapter_api_version()
    manifest["window"] = [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]
    manifest["viewport"] = [root.get_visible_rect().size.x, root.get_visible_rect().size.y]
    manifest["scaling_3d_scale"] = root.scaling_3d_scale
    manifest["scaling_3d_mode"] = root.scaling_3d_mode
    manifest["msaa_3d"] = root.msaa_3d
    manifest["tree_shadows"] = OS.get_environment("TREES") == "1"
    manifest["overlays"] = OS.get_environment("OVERLAYS") == "1"
    var env = race.race_environment
    if env.has_method("describe"):
        manifest["quality"] = env.describe()
    var presets: Array = []
    for p in OS.get_environment("PRESETS").split(",", false):
        presets.append(TIME.LABELS.find(p.strip_edges()))
    if presets.is_empty():
        presets = [TIME.Preset.DAY, TIME.Preset.GOLDEN_HOUR]
    var cams: Array = OS.get_environment("CAMS").split(",", false)
    if cams.is_empty():
        cams = ["chase", "top"]
    var quick := OS.get_environment("QUICK") == "1"
    var shots := {}
    for cam in cams:
        var mode: int = ["top","chase","chase-close"].find(cam)
        if mode < 0:
            printerr("FAIL: unknown capture camera " + str(cam))
            quit(1)
            return
        race.set_camera_mode(mode,false)
        for preset in presets:
            race._apply_time_of_day(preset)
            sun = race.race_environment._sun
            _overrides()
            race._snap_cameras()
            _overrides()
            var key := "%s-%s" % [cam, TIME.LABELS[preset].to_lower().replace(" ", "-")]
            var info := _sun_info(race.chase if mode != 0 else race.overhead)
            info["car_rect"] = _car_rect(race.chase if mode != 0 else race.overhead)
            await _pair(key)
            info["bench"] = await _bench()
            if kerb_arc == "" or not quick:
                await _far(key, mode)
            if not quick:
                await _nudges(key, mode)
                if preset == TIME.Preset.GOLDEN_HOUR:
                    await _motion(key, mode)
                    await _zoom(key, mode)
                race._snap_cameras()
                _overrides()
            shots[key] = info
    manifest["shots"] = shots
    manifest["casters"] = _caster_census()
    var f :=FileAccess.open(out.path_join("%s-%s.json" % [label, track_key]), FileAccess.WRITE)
    f.store_string(JSON.stringify(manifest, "  "))
    f.close()
    print("RENDER_QUALITY wrote %s/%s-%s.json" % [out, label, track_key])
    quit(0)

## A/B knobs for one-factor experiments (developer use; empty = build behaviour):
## ROLL (deg about the sun axis), ATLAS (px), A16 (0/1), FILTER (0 hard .. 5 ultra),
## SPLITS (1/2/4; with a profile: chase cascades), RANGE (profile chase range m), NBIAS, BIAS, FADE, BLEND (0/1), MAXD (+ S1/S2/S3; disables the fit).
func _overrides() -> void:
    if OS.get_environment("ROLL") != "":
        sun.rotation_degrees.z = float(OS.get_environment("ROLL"))
    if OS.get_environment("ATLAS") != "" or OS.get_environment("A16") != "":
        var size := int(_env_float("ATLAS", ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size")))
        RenderingServer.directional_shadow_atlas_set_size(size, OS.get_environment("A16") != "0")
        manifest["atlas_override"] = [size, OS.get_environment("A16") != "0"]
    if OS.get_environment("FILTER") != "":
        RenderingServer.directional_soft_shadow_filter_set_quality(int(OS.get_environment("FILTER")))
    var cfg: Dictionary = race.race_environment._cfg if "_cfg" in race.race_environment else {}
    if OS.get_environment("SPLITS") != "":
        if not cfg.is_empty():
            cfg["splits"] = int(OS.get_environment("SPLITS"))
            race.race_environment._fit = {}
        else:
            sun.directional_shadow_mode = {"1": 0, "2": 1, "4": 2}[OS.get_environment("SPLITS")]
    if OS.get_environment("RANGE") != "" and not cfg.is_empty():
        cfg["range"] = float(OS.get_environment("RANGE"))
        race.race_environment._fit = {}
    if OS.get_environment("NBIAS") != "":
        sun.shadow_normal_bias = float(OS.get_environment("NBIAS"))
    if OS.get_environment("BIAS") != "":
        sun.shadow_bias = float(OS.get_environment("BIAS"))
    if OS.get_environment("FADE") != "":
        sun.directional_shadow_fade_start = float(OS.get_environment("FADE"))
    if OS.get_environment("BLEND") != "":
        sun.directional_shadow_blend_splits = OS.get_environment("BLEND") == "1"
    if OS.get_environment("MAXD") != "":
        race.race_environment.shadow_fit_enabled = false
        sun.directional_shadow_max_distance = float(OS.get_environment("MAXD"))
        sun.directional_shadow_split_1 = _env_float("S1", sun.directional_shadow_split_1)
        sun.directional_shadow_split_2 = _env_float("S2", sun.directional_shadow_split_2)
        sun.directional_shadow_split_3 = _env_float("S3", sun.directional_shadow_split_3)
    if OS.get_environment("MSAA") != "":
        root.msaa_3d = int(OS.get_environment("MSAA"))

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
    b.road_style = "circuit" if OS.get_environment("KERB_ARC_M") != "" else "road"
    b._after_edit()
    b._write(TOUGE_PATH, "RENDER QUALITY TOUGE", "player_terrain_track")
    root.remove_child(b)
    b.free()

func _park_at_kerb(arc: float) -> void:
    var track: NitroDriftTrack = race.track
    var at := track._road_at_arc(arc)
    var across: Vector2 = at.across
    var forward := Vector2(across.y, -across.x)
    var half_width: float = track.sample_info(at.centre).width
    var p: Vector2 = at.centre + across * (half_width-2.25)
    race.model.reset(p, atan2(forward.x, -forward.y))
    race.road_y = track.road_height_at(p)
    race.car_y = race.road_y
    race._update_visuals()
    race._snap_cameras()

## Vegetation sway and cloud drift run on shader TIME; freeze them so LIT and FLAT
## frames rendered ~0.5 s apart see the same geometry.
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

## Every visible sun-shadow caster: triangles x instances (worst case: all inside a
## cascade). The shadow pass draws each caster once per cascade it overlaps.
func _caster_census() -> Array:
    var rows: Array = []
    for child in race.find_children("*", "GeometryInstance3D", true, false):
        var g := child as GeometryInstance3D
        if not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
            continue
        var mesh: Mesh = null
        var instances := 1
        if g is MeshInstance3D:
            mesh = (g as MeshInstance3D).mesh
        elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
            mesh = (g as MultiMeshInstance3D).multimesh.mesh
            instances = (g as MultiMeshInstance3D).multimesh.visible_instance_count
            if instances < 0:
                instances = (g as MultiMeshInstance3D).multimesh.instance_count
        var tris := 0
        if mesh != null:
            for s in mesh.get_surface_count():
                var arr := mesh.surface_get_arrays(s)
                var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
                tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
        var aabb := g.get_aabb()
        rows.append({"name": str(g.name), "class": g.get_class(), "tris": tris, "instances": instances,
            "total": tris * instances, "aabb": [aabb.size.x, aabb.size.y, aabb.size.z]})
    rows.sort_custom(func(a, b): return a.total > b.total)
    return rows

func _sun_info(camera: Camera3D) -> Dictionary:
    var atlas: int = int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
    var d := {
        "camera": camera.name, "ortho": camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
        "fov": camera.fov, "size": camera.size, "near": camera.near, "far": camera.far,
        "cam_pos": [camera.global_position.x, camera.global_position.y, camera.global_position.z],
        "sun_rot": [sun.rotation_degrees.x, sun.rotation_degrees.y],
        "mode": sun.directional_shadow_mode, "max_distance": sun.directional_shadow_max_distance,
        "split_1": sun.directional_shadow_split_1, "split_2": sun.directional_shadow_split_2,
        "split_3": sun.directional_shadow_split_3, "blend": sun.directional_shadow_blend_splits,
        "fade_start": sun.directional_shadow_fade_start, "pancake": sun.directional_shadow_pancake_size,
        "bias": sun.shadow_bias, "normal_bias": sun.shadow_normal_bias, "blur": sun.shadow_blur,
        "angular": sun.light_angular_distance, "project_atlas": atlas,
    }
    # Screen rows where the shadow fade starts / ends along the chase view axis.
    if not d["ortho"]:
        var fwd := -camera.global_basis.z
        for k in ["fade_from", "fade_to"]:
            var dist: float = sun.directional_shadow_max_distance * (sun.directional_shadow_fade_start if k == "fade_from" else 1.0)
            var p := camera.global_position + fwd * dist
            p.y = race.car_root.global_position.y
            if not camera.is_position_behind(p):
                d[k + "_screen_y"] = camera.unproject_position(p).y / root.get_visible_rect().size.y
    return d

func _car_rect(camera: Camera3D) -> Array:
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    var c: Vector3 = race.car_root.global_position
    # Car plus a generous ground footprint for its sun shadow (low sun = long shadow).
    for x in [-7.0, 7.0]:
        for z in [-7.0, 7.0]:
            for y in [0.0, 1.6]:
                var p := c + Vector3(x, y, z)
                if camera.is_position_behind(p):
                    continue
                var s := camera.unproject_position(p)
                lo = lo.min(s)
                hi = hi.max(s)
    var size := root.get_visible_rect().size
    return [clampf(lo.x, 0, size.x), clampf(lo.y, 0, size.y), clampf(hi.x, 0, size.x), clampf(hi.y, 0, size.y)]

func _bench() -> Dictionary:
    var vp := root.get_viewport_rid()
    RenderingServer.viewport_set_measure_render_time(vp, true)
    var frames := int(_env_float("BENCH_FRAMES", 24))
    for i in 4:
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
    var r := {
        "frame_ms_median": samples[samples.size() / 2], "frame_ms_p90": samples[int(samples.size() * 0.9)],
        "frame_ms_max": samples[samples.size() - 1], "nodes": root.get_tree().get_node_count(),
        "render_cpu_ms": cpu / frames, "render_gpu_ms": gpu / frames,
    }
    for pass_name in ["visible", "shadow"]:
        var t := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE if pass_name == "visible" else RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
        r[pass_name + "_objects"] = RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
        r[pass_name + "_primitives"] = RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
        r[pass_name + "_draw_calls"] = RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
    r["video_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
    r["texture_mem_mb"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
    RenderingServer.viewport_set_measure_render_time(vp, false)
    return r

func _nudges(key: String, mode: int) -> void:
    var cam: Camera3D = race.chase if mode != 0 else race.overhead
    var pos := cam.position
    var fov := cam.fov
    var size := cam.size
    for n in range(1, NUDGES + 1):
        if mode != 0:
            cam.fov = fov + 0.005 * n
        else:
            cam.size = size + 0.005 * n
        cam.position = pos + Vector3(0.001 * n, 0.0, 0.0)
        await _pair("%s-nudge%d" % [key, n])
    cam.position = pos
    cam.fov = fov
    cam.size = size

func _far(key: String, mode: int) -> void:
    var env = race.race_environment
    var keep := {"mode": sun.directional_shadow_mode, "max": sun.directional_shadow_max_distance,
        "s1": sun.directional_shadow_split_1, "s2": sun.directional_shadow_split_2, "s3": sun.directional_shadow_split_3}
    env.shadow_fit_enabled = false
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = 400.0
    sun.directional_shadow_split_1 = 0.05
    sun.directional_shadow_split_2 = 0.15
    sun.directional_shadow_split_3 = 0.4
    sun.shadow_enabled = true
    _save(await _frame(), key + "-far-lit")
    sun.directional_shadow_mode = keep.mode
    sun.directional_shadow_max_distance = keep.max
    sun.directional_shadow_split_1 = keep.s1
    sun.directional_shadow_split_2 = keep.s2
    sun.directional_shadow_split_3 = keep.s3
    env.shadow_fit_enabled = true
    race._snap_cameras()
    _overrides()

func _motion(key: String, mode: int) -> void:
    var cam: Camera3D = race.chase if mode != 0 else race.overhead
    var car_start: Vector3 = race.car_root.position
    var cam_start: Vector3 = cam.position
    var forward := Vector3(car_start.x - cam_start.x, 0.0, car_start.z - cam_start.z).normalized()
    for n in MOTION_STEPS:
        var shift := forward * 0.04 * n
        race.car_root.position = car_start + shift
        cam.position = cam_start + shift
        await _pair("%s-motion%d" % [key, n])
    race.car_root.position = car_start
    cam.position = cam_start

## What race.gd does while the car speeds up: chase FOV follows the active rig, top-down
## size base/1.15 -> base/0.72; the fit (if any) runs for every step like in a race.
func _zoom(key: String, mode: int) -> void:
    var view: Vector2 = root.get_visible_rect().size
    var aspect := view.x / view.y
    var env = race.race_environment
    for n in ZOOM_STEPS:
        var t := float(n) / float(ZOOM_STEPS - 1)
        if mode != 0:
            race.chase.fov = race._chase_rig(t).z
            env.fit_shadows(race.chase, aspect, race.CHASE_FOV_WIDEST, 0.0)
        else:
            race.overhead.size = lerpf(race.OVERHEAD_BASE_LANDSCAPE / 1.15, race.OVERHEAD_BASE_LANDSCAPE / 0.72, t)
            var rig := Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP)
            env.fit_shadows(race.overhead, aspect, race.OVERHEAD_BASE_LANDSCAPE / race._zoom_factor_for_speed(INF),
                rig.dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized()))
        await _pair("%s-zoom%d" % [key, n])
    race._snap_cameras()
    _overrides()
