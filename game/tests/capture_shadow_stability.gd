extends SceneTree
## Issue #48 developer tool (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir LABEL=before xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tests/capture_shadow_stability.gd
## Renders the real Testandori race with the physics frozen, the CHASE camera fixed
## and the sun at DAWN / GOLDEN HOUR / DAY. The scene is static, so frames that
## differ only by a sub-pixel camera nudge (0.005 deg FOV, 1 mm position) must be
## identical. Every pixel that changes is shadow-map shimmer, not motion. Prints
## SHIMMER per preset (share of pixels that changed by more than 6/255), the sun
## configuration and PNGs for the before/after comparison.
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
    var base_pos: Vector3 = race.chase.position
    var base_fov: float = race.chase.fov
    for preset in [TIME.Preset.GOLDEN_HOUR, TIME.Preset.DAWN, TIME.Preset.DAY]:
        race._apply_time_of_day(preset)
        var key: String = TIME.LABELS[preset].to_lower().replace(" ", "-")
        race.chase.position = base_pos
        race.chase.fov = base_fov
        var first := await _frame()
        first.save_png(out.path_join("%s-%s.png" % [label, key]))
        var size := first.get_size()
        var changed := 0
        var total := 0
        var previous := first
        for n in range(1, NUDGES + 1):
            race.chase.fov = base_fov + 0.005 * n
            race.chase.position = base_pos + Vector3(0.001 * n, 0.0, 0.0)
            var frame := await _frame()
            for y in range(0, size.y, 2):
                for x in range(0, size.x, 2):
                    total += 1
                    var a := previous.get_pixel(x, y)
                    var b := frame.get_pixel(x, y)
                    if absf(a.get_luminance() - b.get_luminance()) > THRESHOLD:
                        changed += 1
            previous = frame
        print("SHIMMER %s %s changed=%d of %d (%.3f%%)" % [label, key, changed, total, 100.0 * changed / total])
    quit(0)
