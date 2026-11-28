extends SceneTree
## Issue #48 developer tool (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir LABEL=before xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tests/capture_shadow_stability.gd
## Renders the real Testandori race with the physics frozen, the CHASE camera fixed
## and the sun at DAWN / GOLDEN HOUR / DAY. The scene is static, so frames that
## differ only by a sub-pixel camera nudge (0.005 deg FOV, 1 mm position) must have
## the same shadows. The SHADOW MASK of a frame is |frame with sun shadows - frame
## without| (camera motion cancels); SHIMMER is the share of mask pixels that change
## by more than 6/255 between successive nudges, EDGE the mean mask edge step.
## Optional overrides to try sun settings without editing the game: SPLIT, MAXD,
## BLEND (0/1), BIAS, NBIAS, BLUR, ATLAS (shadow atlas px; Android uses 2048).
## MOTION slides the car and the chase camera rigidly forward in 4 cm steps and
## measures the car's shadow-mask mass in a fixed window: on flat road it must stay
## constant, so CV (stddev/mean) and STEP (largest step-to-step change) are crawl.
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const RACE = preload("res://scenes/race.tscn")
const NUDGES := 8
const THRESHOLD := 6.0 / 255.0

var out := OS.get_environment("OUT_DIR")
var label := OS.get_environment("LABEL")
var race

func _initialize() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _run() -> void:
    if out == "":
        out = "user://shadow_stability"
    if label == "":
        label = "run"
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/testandori_raceway.json")
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.touch.hide()
    race._toggle_camera()
    var sun: DirectionalLight3D = race.track.find_children("*", "DirectionalLight3D", true, false).back()
    print("SUN mode=%d max=%.0f split1=%.2f blend=%s bias=%.3f normal_bias=%.2f" % [
        sun.directional_shadow_mode, sun.directional_shadow_max_distance,
        sun.directional_shadow_split_1, sun.directional_shadow_blend_splits,
        sun.shadow_bias, sun.shadow_normal_bias])
    if OS.get_environment("SPLIT") != "":
        sun.directional_shadow_split_1 = float(OS.get_environment("SPLIT"))
    if OS.get_environment("MAXD") != "":
        sun.directional_shadow_max_distance = float(OS.get_environment("MAXD"))
    if OS.get_environment("BLEND") != "":
        sun.directional_shadow_blend_splits = OS.get_environment("BLEND") == "1"
    if OS.get_environment("BIAS") != "":
        sun.shadow_bias = float(OS.get_environment("BIAS"))
    if OS.get_environment("NBIAS") != "":
        sun.shadow_normal_bias = float(OS.get_environment("NBIAS"))
    if OS.get_environment("BLUR") != "":
        sun.shadow_blur = float(OS.get_environment("BLUR"))
    if OS.get_environment("ATLAS") != "":
        RenderingServer.directional_shadow_atlas_set_size(int(OS.get_environment("ATLAS")), true)
    var base_pos: Vector3 = race.chase.position
    var base_fov: float = race.chase.fov
    var car_home: Vector3 = race.car_root.position
    for preset in [TIME.Preset.GOLDEN_HOUR, TIME.Preset.DAWN]:
        race._apply_time_of_day(preset)
        var key: String = TIME.LABELS[preset].to_lower().replace(" ", "-")
        race.chase.position = base_pos
        race.chase.fov = base_fov
        var changed := 0
        var total := 0
        var edge := 0.0
        var edge_n := 0
        var previous: PackedFloat32Array
        var size := Vector2i.ZERO
        for n in range(0, NUDGES + 1):
            race.chase.fov = base_fov + 0.005 * n
            race.chase.position = base_pos + Vector3(0.001 * n, 0.0, 0.0)
            sun.shadow_enabled = true
            var lit := await _frame()
            sun.shadow_enabled = false
            var flat := await _frame()
            sun.shadow_enabled = true
            if n == 0:
                lit.save_png(out.path_join("%s-%s.png" % [label, key]))
            size = lit.get_size()
            var mask := PackedFloat32Array()
            mask.resize((size.x / 2) * (size.y / 2))
            var i := 0
            for y in range(0, size.y - 1, 2):
                for x in range(0, size.x - 1, 2):
                    mask[i] = maxf(flat.get_pixel(x, y).get_luminance() - lit.get_pixel(x, y).get_luminance(), 0.0)
                    i += 1
            if n == 0:
                var vis := Image.create(size.x / 2, size.y / 2, false, Image.FORMAT_L8)
                for j in mask.size():
                    vis.set_pixel(j % vis.get_width(), j / vis.get_width(), Color.WHITE * clampf(mask[j] * 4.0, 0.0, 1.0))
                vis.save_png(out.path_join("%s-%s-mask.png" % [label, key]))
            if n > 0:
                for j in mask.size():
                    total += 1
                    if absf(mask[j] - previous[j]) > THRESHOLD:
                        changed += 1
            var w := size.x / 2
            for j in range(0, mask.size() - 1):
                if j % w != w - 1 and mask[j] > 0.02 and mask[j] < 0.5:
                    edge += absf(mask[j + 1] - mask[j])
                    edge_n += 1
            previous = mask
        print("SHIMMER %s %s changed=%d of %d (%.3f%%) edge=%.4f" % [label, key, changed, total, 100.0 * changed / total, edge / maxf(edge_n, 1)])
    await _motion(sun)
    race.car_root.position = car_home
    race.chase.position = base_pos
    for camera in ["chase", "top"]:
        if camera == "top":
            race._toggle_camera()
        for preset in TIME.LABELS.size():
            race._apply_time_of_day(preset)
            var image := await _frame()
            image.save_png(out.path_join("%s-%s-%s.png" % [label, camera, TIME.LABELS[preset].to_lower().replace(" ", "-")]))
    quit(0)

func _mass(lit: Image, flat: Image, rect: Rect2i) -> float:
    var total := 0.0
    for y in range(rect.position.y, rect.end.y):
        for x in range(rect.position.x, rect.end.x):
            total += maxf(flat.get_pixel(x, y).get_luminance() - lit.get_pixel(x, y).get_luminance(), 0.0)
    return total

func _motion(sun: DirectionalLight3D) -> void:
    race._apply_time_of_day(TIME.Preset.GOLDEN_HOUR)
    var car_start: Vector3 = race.car_root.position
    var cam_start: Vector3 = race.chase.position
    var forward := Vector3(car_start.x - cam_start.x, 0.0, car_start.z - cam_start.z).normalized()
    var rect := Rect2i(430, 395, 330, 125)
    var masses: Array[float] = []
    for n in 24:
        var shift := forward * 0.04 * n
        race.car_root.position = car_start + shift
        race.chase.position = cam_start + shift
        sun.shadow_enabled = true
        var lit := await _frame()
        sun.shadow_enabled = false
        var flat := await _frame()
        sun.shadow_enabled = true
        masses.append(_mass(lit, flat, rect))
        if n in [0, 12]:
            lit.save_png(out.path_join("%s-motion-%d.png" % [label, n]))
    var mean := 0.0
    for m in masses:
        mean += m
    mean /= masses.size()
    var variance := 0.0
    var step := 0.0
    for i in masses.size():
        variance += pow(masses[i] - mean, 2.0)
        if i > 0:
            step = maxf(step, absf(masses[i] - masses[i - 1]))
    print("MOTION %s mean=%.1f cv=%.4f step=%.4f" % [label, mean, sqrt(variance / masses.size()) / maxf(mean, 0.001), step / maxf(mean, 0.001)])
