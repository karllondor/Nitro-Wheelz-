extends SceneTree
## UI/UX 2.0 (v0.1.65 Task 01) developer art tool — NOT part of run_godot_checks.sh, needs a display.
## Renders the menu hero stills from the ACTUAL in-game car models (car_catalog.make: the same GLB / low-poly nodes the
## race and the garage use, wearing their SIGNATURE look), lit as a night studio shot on a wet carbon floor with the
## brand purple / action orange rim lights. The PNGs have a transparent background: the menu composes them over its own
## native backdrop, so no control, text or statistic is baked into the art.
##   XDG_DATA_HOME=/tmp/isolated xvfb-run -a -s "-screen 0 1920x1080x24" godot --path game --rendering-driver opengl3 \
##       --script res://tests/render_ui_v2_art.gd
## Output: res://assets/ui/v2/hero/car_<variant>.png (1280 x 720, supersampled 2x, sRGB, alpha) and
## car_<variant>_thumb.png (400 x 225 crop around the car body) — small textures, one hero loaded at a time.
## Provenance: docs/design/ui-ux-v2/implementation/ART_PROVENANCE.md. Cinematic lighting here is presentation art; it is
## not evidence of the in-race renderer's look.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const OUT_W: int = 1280
const OUT_H: int = 720
## Garage carousel thumbnail (cropped around the car, 16:9).
const THUMB_W: int = 400
const THUMB_H: int = 225
const SS: int = 2
const OUT_DIR: String = "res://assets/ui/v2/hero/"

const FLOOR_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform vec4 tint : source_color = vec4(0.035, 0.038, 0.06, 1.0);
uniform float reach = 8.5;
void fragment() {
    vec2 p = (UV * 2.0 - 1.0) * 20.0;
    float a = 1.0 - smoothstep(2.6, reach, length(p * vec2(1.0, 1.25)));
    float sheen = 0.03 * (1.0 - smoothstep(0.0, 4.0, abs(p.y)));
    ALBEDO = tint.rgb + vec3(sheen * 0.8, sheen * 0.5, sheen * 1.4);
    ALPHA = a * 0.86;
}
"""

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
    var only: String = OS.get_environment("CARS")
    if OS.get_environment("THUMBS_ONLY") == "1":
        # re-crop the thumbnails from the rendered heroes (no 3D render)
        for v in CARS.ORDER:
            var hero := Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "car_%s.png" % v))
            _thumb(hero).save_png(ProjectSettings.globalize_path(OUT_DIR + "car_%s_thumb.png" % v))
            print("THUMB ", v)
        print("PASS: thumbnails")
        quit()
        return
    for variant in CARS.ORDER:
        if only != "" and not only.split(",").has(variant):
            continue
        await _render(variant)
    print("PASS: hero art rendered")
    quit()

func _render(variant: String) -> void:
    var vp := SubViewport.new()
    vp.size = Vector2i(OUT_W*SS, OUT_H*SS)
    vp.transparent_bg = true
    vp.own_world_3d = true
    vp.msaa_3d = Viewport.MSAA_4X
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(vp)
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.52, 0.70)
    env.ambient_light_energy = 0.55
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    world.environment = env
    vp.add_child(world)
    # Key: cool white from the front-left top; fill: soft lavender; rims: brand purple behind, action orange low right.
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
    key.light_color = Color(1.0, 0.97, 0.94)
    key.light_energy = 1.25
    key.shadow_enabled = true
    vp.add_child(key)
    var fill := DirectionalLight3D.new()
    fill.rotation_degrees = Vector3(-15.0, 150.0, 0.0)
    fill.light_color = Color(0.70, 0.62, 1.0)
    fill.light_energy = 0.45
    vp.add_child(fill)
    _omni(vp, Vector3(3.4, 2.4, -3.0), Color("#8438F5"), 16.0, 10.0)
    _omni(vp, Vector3(-3.8, 1.8, -2.4), Color("#8438F5"), 12.0, 9.0)
    _omni(vp, Vector3(-1.5, 3.4, 4.6), Color("#a36cff"), 5.0, 8.0)
    _omni(vp, Vector3(-3.2, 0.7, 2.6), Color("#FF8200"), 4.0, 6.0)
    _omni(vp, Vector3(0.0, 5.5, 0.0), Color(1.0, 1.0, 1.0), 1.6, 9.0)
    # The car: exactly the node the race spawns (signature look), headlights on.
    var car: Node3D = CARS.make(variant)
    car.set("shadow_height", 0.012)
    var holder := Node3D.new()
    vp.add_child(holder)
    holder.add_child(car)
    holder.rotation_degrees.y = -128.0
    var lamps = LAMPS.new()
    lamps.setup(car, variant)
    lamps.mode = LAMPS.Mode.ON
    lamps.set_local(0, false, false)
    # Wet floor: a mirrored copy of the car under a translucent dark disc reads as a reflection.
    var mirror := Node3D.new()
    mirror.scale = Vector3(1.0, -1.0, 1.0)
    vp.add_child(mirror)
    var reflected: Node3D = CARS.make(variant)
    reflected.set("shadow_height", 0.012)
    var mholder := Node3D.new()
    mholder.rotation_degrees.y = -128.0
    mirror.add_child(mholder)
    mholder.add_child(reflected)
    var floor := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(40.0, 40.0)
    floor.mesh = plane
    var fm := ShaderMaterial.new()
    var sh := Shader.new()
    sh.code = FLOOR_SHADER
    fm.shader = sh
    floor.material_override = fm
    floor.position.y = 0.002
    floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    vp.add_child(floor)
    var cam := Camera3D.new()
    cam.fov = 25.0
    cam.position = Vector3(0.5, 1.25, 9.6)
    vp.add_child(cam)
    cam.look_at(Vector3(-0.05, 0.55, 0.0), Vector3.UP)
    cam.current = true
    for i in range(24):
        await process_frame
    var img: Image = vp.get_texture().get_image()
    img.resize(OUT_W, OUT_H, Image.INTERPOLATE_LANCZOS)
    var out: String = ProjectSettings.globalize_path(OUT_DIR + "car_%s.png" % variant)
    img.save_png(out)
    print("HERO ", variant, " -> ", out)
    var thumb: Image = _thumb(img)
    thumb.save_png(ProjectSettings.globalize_path(OUT_DIR + "car_%s_thumb.png" % variant))
    root.remove_child(vp)
    vp.queue_free()
    await process_frame

## Crop a 16:9 window around the opaque car (alpha > 0.9 on a coarse grid; the floor stays below that).
func _thumb(img: Image) -> Image:
    var lo := Vector2i(img.get_width(), img.get_height())
    var hi := Vector2i(0, 0)
    for y in range(0, img.get_height(), 4):
        for x in range(0, img.get_width(), 4):
            if img.get_pixel(x, y).a > 0.9:
                lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
                hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
    if hi.x <= lo.x or hi.y <= lo.y:
        lo = Vector2i(0, 0)
        hi = Vector2i(img.get_width() - 1, img.get_height() - 1)
    # the opaque box includes the floor reflection (lower ~45 %): frame the body, keep a hint of the reflection
    var body_h: float = float(hi.y - lo.y) * 0.56
    var w: float = float(hi.x - lo.x) * 1.10
    var h: float = maxf(body_h * 1.55, w * 9.0 / 16.0)
    w = h * 16.0 / 9.0
    var c := Vector2(float(lo.x + hi.x) * 0.5, float(lo.y) + body_h * 0.5 + h * 0.10)
    var r := Rect2i(Vector2i(int(c.x - w * 0.5), int(c.y - h * 0.5)), Vector2i(int(w), int(h)))
    r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
    var out: Image = img.get_region(r)
    out.resize(THUMB_W, THUMB_H, Image.INTERPOLATE_LANCZOS)
    return out

func _omni(parent: Node, at: Vector3, colour: Color, energy: float, reach: float) -> void:
    var o := OmniLight3D.new()
    o.position = at
    o.light_color = colour
    o.light_energy = energy
    o.omni_range = reach
    o.omni_attenuation = 1.2
    parent.add_child(o)
