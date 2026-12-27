extends "res://tests/task02b_bridge_capture.gd"
## Matched shader controls on the real DAY / CHASE bridge pose. The forced
## depth-dependent alpha prevents the compiler discarding the depth read.
const HEADER := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
"""
const FLAT := "void fragment() { ALBEDO = vec3(0.0); ALPHA = 0.04; }"
const DEPTH := """uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
void fragment() { ALBEDO = vec3(0.0); ALPHA = 0.04 + 0.1 * textureLod(scene_depth, SCREEN_UV, 0.0).r; }
"""

func _control(source: String) -> ShaderMaterial:
    var shader := Shader.new()
    shader.code = HEADER + source
    var material := ShaderMaterial.new()
    material.shader = shader
    material.render_priority = Material.RENDER_PRIORITY_MIN
    return material

func _run() -> void:
    var fixture := OS.get_environment("FIXTURE")
    if not FileAccess.file_exists(fixture) or out.is_empty() or DisplayServer.get_name() == "headless":
        printerr("Requires a GL display, FIXTURE and OUT_DIR")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(1)
    DEV.set_value("developer", "tree_shadows", true)
    DEV.set_value("developer", "atmosphere_clouds", true)
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("HIGH"))
    ProjectSettings.set_setting("nitro/selected_track", fixture)
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)
    road_centre = true
    station = 315.379
    race.set_camera_mode(1, false)
    race._apply_time_of_day(TIME.Preset.DAY)
    _park_at_kerb(station)
    sun = race.race_environment._sun
    var layer := race.track.get_node("Race atmosphere") as MeshInstance3D
    var materials := {"field": layer.material_override, "blend": _control(FLAT), "depth": _control(DEPTH)}
    layer.set_process(false)
    layer.call("set_phase", 12.0)
    manifest = {"revision": OS.get_environment("REVISION"), "quality": race.race_environment.describe(), "cases": {}}
    if OS.get_environment("PROFILE_SKY") == "1":
        # Current builds update visibility when applying a preset. Disable the
        # layer itself so both daylight and NIGHT measure only the static sky.
        if layer.has_method("set_clouds_enabled"):
            layer.call("set_clouds_enabled", false)
        else:
            layer.hide()
        for preset in [TIME.Preset.DAY, TIME.Preset.NIGHT]:
            race._apply_time_of_day(preset)
            sun = race.race_environment._sun
            var env: Environment = race.race_environment._world.environment
            for control in ["sky", "flat", "no-ibl", "no-ibl", "flat", "sky"]:
                env.background_mode = Environment.BG_COLOR if control == "flat" else Environment.BG_SKY
                env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if control == "no-ibl" else Environment.REFLECTION_SOURCE_SKY
                var key: String = TIME.LABELS[preset].to_lower() + "-" + control
                var timing := await _measure()
                if not manifest.cases.has(key):
                    manifest.cases[key] = []
                    await _shot(key)
                manifest.cases[key].append(timing)
                print("SKY_COST ", key, " ", timing.median_ms)
        _write_capture()
        return
    # Mirror the sequence to reduce bias from fixture warmup and run order.
    for key in ["off", "blend", "depth", "field", "field", "depth", "blend", "off"]:
        layer.visible = key != "off"
        if layer.visible:
            layer.material_override = materials[key]
        var timing := await _measure()
        if not manifest.cases.has(key):
            manifest.cases[key] = []
        manifest.cases[key].append(timing)
        print("COST ", key, " ", timing.median_ms)
    layer.material_override = materials.field
    layer.show()
    await _shot("day-chase")
    _write_capture()
