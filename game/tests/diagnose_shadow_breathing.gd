extends SceneTree
## Issue #48 developer diagnostic (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1200x540 --script res://tests/diagnose_shadow_breathing.gd
## Android shadow settings (Godot .mobile defaults): 2048 px directional atlas,
## HARD filter. GOLDEN HOUR, car stopped, physics frozen. Animates ONLY what race.gd
## animates while the car speeds up / slows down: chase.fov (0.04 deg per frame) and
## overhead.size (0.1 m per frame); CONTROL moves the chase camera 4 cm per frame at a
## fixed lens. For each step the SHADOW MASK is |frame with sun shadows - without|;
## CHANGED is the share of mask pixels that change by more than 6/255 from the
## previous step. FIT=off is the shipped behaviour, FIT=on race_environment.fit_shadows().
## TRACK picks the track JSON (default Testandori); TRACK=touge builds a TOUGE MOUNTAIN
## loop (seed 1, ROAD surface, Club event with drift zones) in the Terrain Builder first.
const BUILDER = preload("res://scenes/terrain_builder.tscn")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const TOUGE_PATH := "user://shadow_breathing_touge.json"
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const RACE = preload("res://scenes/race.tscn")
const STEPS := 12
const THRESHOLD := 6.0 / 255.0

var out := OS.get_environment("OUT_DIR")
var race
var sun: DirectionalLight3D

func _initialize() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 2:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _mask() -> PackedFloat32Array:
    sun.shadow_enabled = true
    var lit := await _frame()
    sun.shadow_enabled = false
    var flat := await _frame()
    sun.shadow_enabled = true
    var m := PackedFloat32Array()
    var size := lit.get_size()
    m.resize(size.x * size.y)
    for y in size.y:
        for x in size.x:
            m[y * size.x + x] = maxf(flat.get_pixel(x, y).get_luminance() - lit.get_pixel(x, y).get_luminance(), 0.0)
    return m

func _fit(camera: Camera3D, fit: bool) -> void:
    race.race_environment.shadow_fit_enabled = fit
    if not fit:
        sun.directional_shadow_max_distance = 70.0
        sun.directional_shadow_split_1 = 0.4
        return
    var view: Vector2 = root.get_visible_rect().size
    var aspect := view.x / view.y
    if camera == race.chase:
        race.race_environment.fit_shadows(camera, aspect, race.CHASE_FOV_WIDEST, 0.0)
    else:
        var rig := Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP)
        race.race_environment.fit_shadows(camera, aspect, race.OVERHEAD_BASE_LANDSCAPE / race._zoom_factor_for_speed(INF),
            rig.dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized()))

func _sweep(label: String, camera: Camera3D, fit: bool, step: Callable) -> void:
    var previous := PackedFloat32Array()
    var changed := 0
    var total := 0
    var worst := 0.0
    var heat: Image
    var shaded := 0
    for n in STEPS + 1:
        step.call(n)
        _fit(camera, fit)
        var m := await _mask()
        for v in m:
            if v > THRESHOLD:
                shaded += 1
        if n == 0 and fit:
            var size0 := root.get_texture().get_image().get_size()
            var vis := Image.create(size0.x, size0.y, false, Image.FORMAT_L8)
            for j in m.size():
                vis.set_pixel(j % size0.x, j / size0.x, Color.WHITE * clampf(m[j] * 4.0, 0.0, 1.0))
            vis.save_png(out.path_join("%s-mask.png" % label))
        if n > 0:
            var c := 0
            for j in m.size():
                if absf(m[j] - previous[j]) > THRESHOLD:
                    c += 1
            changed += c
            total += m.size()
            worst = maxf(worst, 100.0 * c / m.size())
            if n == STEPS / 2:
                var size := root.get_texture().get_image().get_size()
                heat = Image.create(size.x, size.y, false, Image.FORMAT_L8)
                for j in m.size():
                    heat.set_pixel(j % size.x, j / size.x, Color.WHITE * clampf(absf(m[j] - previous[j]) * 6.0, 0.0, 1.0))
        previous = m
    if heat != null:
        heat.save_png(out.path_join("%s-%s-change.png" % [label, "fit" if fit else "shipped"]))
    print("BREATHING %s fit=%s changed=%d px/step = %.2f%% of shadowed px (%d) worst_step=%.3f%% of frame split=%.3f max=%.1f" % [
        label, "on" if fit else "off", changed / STEPS, 100.0 * changed / maxf(shaded, 1), shaded / (STEPS + 1), worst,
        sun.directional_shadow_split_1, sun.directional_shadow_max_distance])

func _run() -> void:
    if out == "":
        out = "user://shadow_breathing"
    DirAccess.make_dir_recursive_absolute(out)
    var track := OS.get_environment("TRACK")
    if track == "touge":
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
        print("TOUGE written=%s" % b._write(TOUGE_PATH, "SHADOW TOUGE", "player_terrain_track"))
        root.remove_child(b)
        b.free()
        track = TOUGE_PATH
    ProjectSettings.set_setting("nitro/selected_track", track if track != "" else "res://tracks/testandori_raceway.json")
    RenderingServer.directional_shadow_atlas_set_size(2048, true)
    RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.touch.hide()
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
    sun = race.track.find_children("*", "DirectionalLight3D", true, false).back()
    var chase: Camera3D = race.chase
    var overhead: Camera3D = race.overhead
    var cam_pos := chase.position
    var top_size := overhead.size
    race._toggle_camera()
    for fit in [false, true]:
        await _sweep("chase-fov", chase, fit, func(n: int): chase.position = cam_pos; chase.fov = 78.0 + 0.04 * n)
        await _sweep("chase-control", chase, fit, func(n: int):
            chase.fov = 78.0
            chase.position = cam_pos + chase.global_basis.x * 0.04 * n)
    chase.position = cam_pos
    race._toggle_camera()
    for fit in [false, true]:
        await _sweep("top-size", overhead, fit, func(n: int): overhead.size = top_size + 0.1 * n)
    root.get_texture().get_image().save_png(out.path_join("top-golden-hour.png"))
    race._toggle_camera()
    chase.fov = 78.0
    _fit(chase, true)
    var image := await _frame()
    image.save_png(out.path_join("chase-golden-hour.png"))
    quit(0)
