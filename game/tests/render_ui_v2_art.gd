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
const OUT_W: int = 1600
const OUT_H: int = 900
## Garage carousel thumbnail (cropped around the car, 16:9).
const THUMB_W: int = 400
const THUMB_H: int = 225
const SS: int = 2
const OUT_DIR: String = "res://assets/ui/v2/hero/"
## Wet-floor reflection strength and fade length (fraction of the car's on-screen height).
## Per-paint exposure: the pearl white body needs less light to keep its highlights (everything else 1.0).
const EXPOSURE: Dictionary = {"white": 0.80, "a86_kitsune": 0.80}
## Orange practical light per paint (1 = full). The yellow E30 keeps its in-game golden hue (~43 deg, as in the garage
## preview) instead of drifting to amber under the warm key + orange lamp.
const ORANGE_ACCENT: Dictionary = {"e30": 0.30}
const NEUTRAL_KEY: Array[String] = ["e30"]
const REFLECTION_ALPHA: float = 0.34
const REFLECTION_FADE: float = 0.60


func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
    var only: String = OS.get_environment("CARS")
    if OS.get_environment("BOXES_ONLY") == "1":
        for v in CARS.ORDER:
            _write_box(v, Image.load_from_file(ProjectSettings.globalize_path(OUT_DIR + "car_%s.png" % v)))
        print("PASS: hero boxes")
        quit()
        return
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
    # Owner polish 2026-12-01: two transparent layers from the same camera / lights (the car with its own soft contact
    # shadow, then its mirror image for the wet-floor reflection), composited here: the reflection fades out below the
    # tyres and stays restrained (REFLECTION_ALPHA). No floor disc, no backdrop: the menu layers the result over the
    # approved empty garage plate (assets/ui/v2/backdrop), so the background never carries a baked car.
    var car_img: Image = await _pass(variant, false)
    var refl_img: Image = await _pass(variant, true)
    var img: Image = _composite(car_img, refl_img)
    if OS.get_environment("DEBUG_LAYERS") != "":
        car_img.save_png(OS.get_environment("DEBUG_LAYERS") + "/car_%s_body.png" % variant)
        refl_img.save_png(OS.get_environment("DEBUG_LAYERS") + "/car_%s_mirror.png" % variant)
    var out: String = ProjectSettings.globalize_path(OUT_DIR + "car_%s.png" % variant)
    img.save_png(out)
    print("HERO ", variant, " -> ", out, " ", _exposure_report(car_img))
    var thumb: Image = _thumb(img)
    thumb.save_png(ProjectSettings.globalize_path(OUT_DIR + "car_%s_thumb.png" % variant))
    _write_box(variant, img)

## hero_boxes.json: the body's box (alpha > 0.9, the reflection stays below) as fractions of the hero image, so the
## menus stand each car on the backdrop floor without reading pixels at runtime.
func _write_box(variant: String, img: Image) -> void:
    var lo := Vector2i(img.get_width(), img.get_height())
    var hi := Vector2i(0, 0)
    for y in range(0, img.get_height(), 2):
        for x in range(0, img.get_width(), 2):
            if img.get_pixel(x, y).a > 0.9:
                lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
                hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
    var path: String = ProjectSettings.globalize_path(OUT_DIR + "hero_boxes.json")
    var boxes: Dictionary = {}
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary:
            boxes = parsed
    var w: float = float(img.get_width())
    var h: float = float(img.get_height())
    boxes[variant] = [snappedf(lo.x / w, 0.0001), snappedf(lo.y / h, 0.0001), snappedf(hi.x / w, 0.0001), snappedf(hi.y / h, 0.0001)]
    var f := FileAccess.open(path, FileAccess.WRITE)
    f.store_string(JSON.stringify(boxes, "  ", true))
    f.close()

## Share of opaque car pixels with a clipped channel (>= 250) and their mean luma: the overexposure check.
func _exposure_report(img: Image) -> String:
    var n: int = 0
    var clip: int = 0
    var luma: float = 0.0
    for y in range(0, img.get_height(), 2):
        for x in range(0, img.get_width(), 2):
            var c: Color = img.get_pixel(x, y)
            if c.a > 0.94:
                n += 1
                if maxf(c.r, maxf(c.g, c.b)) >= 250.0 / 255.0:
                    clip += 1
                luma += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    if n == 0:
        return "empty"
    return "clip=%.2f%% mean_luma=%.1f" % [100.0 * float(clip) / float(n), 255.0 * luma / float(n)]

## One render pass. mirrored = the reflection layer (car flipped under the floor plane, its contact shadow hidden).
func _pass(variant: String, mirrored: bool) -> Image:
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
    # Underground garage: low violet ambient (the plate's fluorescent tubes), balanced key, AgX tone mapping so paint
    # highlights roll off instead of clipping (this SubViewport's own environment; the game renderer is untouched).
    env.ambient_light_color = Color(0.36, 0.30, 0.52)
    env.ambient_light_energy = 0.32
    env.tonemap_mode = Environment.TONE_MAPPER_AGX
    env.tonemap_exposure = float(EXPOSURE.get(variant, 1.0))
    world.environment = env
    vp.add_child(world)
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-42.0, -30.0, 0.0)
    key.light_color = Color(1.0, 1.0, 1.0) if NEUTRAL_KEY.has(variant) else Color(1.0, 0.95, 0.92)
    key.light_energy = 0.85
    key.shadow_enabled = not mirrored
    vp.add_child(key)
    var fill := DirectionalLight3D.new()
    fill.rotation_degrees = Vector3(-12.0, 150.0, 0.0)
    fill.light_color = Color(0.62, 0.55, 1.0)
    fill.light_energy = 0.22
    vp.add_child(fill)
    # violet tubes overhead / behind (as on the plate), warm orange practicals low on the right, soft top box
    _omni(vp, Vector3(2.8, 3.2, -3.4), Color("#8438F5"), 4.4, 9.0)
    _omni(vp, Vector3(-3.6, 2.6, -2.2), Color("#9A5CFF"), 2.6, 8.0)
    _omni(vp, Vector3(-1.2, 4.2, 3.6), Color("#B08CFF"), 1.4, 9.0)
    _omni(vp, Vector3(4.2, 0.9, 1.6), Color("#FF8A20"), 1.8 * float(ORANGE_ACCENT.get(variant, 1.0)), 6.5)
    _omni(vp, Vector3(0.0, 5.0, 0.6), Color(1.0, 0.97, 0.95), 0.9, 8.0)
    var car: Node3D = CARS.make(variant)
    car.set("shadow_height", 0.012)
    var holder := Node3D.new()
    holder.rotation_degrees.y = -128.0
    if mirrored:
        var mirror := Node3D.new()
        mirror.scale = Vector3(1.0, -1.0, 1.0)
        vp.add_child(mirror)
        mirror.add_child(holder)
    else:
        vp.add_child(holder)
    holder.add_child(car)
    if mirrored:
        for n in car.find_children("*", "MeshInstance3D", true, false):
            if str(n.name).to_lower().contains("shadow"):
                (n as MeshInstance3D).visible = false
    else:
        var lamps = LAMPS.new()
        lamps.setup(car, variant)
        lamps.mode = LAMPS.Mode.ON
        lamps.set_local(0, false, false)
    var cam := Camera3D.new()
    cam.fov = 25.0
    cam.position = Vector3(0.5, 1.25, 9.6)
    vp.add_child(cam)
    cam.look_at(Vector3(-0.05, 0.55, 0.0), Vector3.UP)
    cam.current = true
    for i in range(24):
        await process_frame
    var img: Image = vp.get_texture().get_image()
    img.convert(Image.FORMAT_RGBA8)
    img.resize(OUT_W, OUT_H, Image.INTERPOLATE_LANCZOS)
    root.remove_child(vp)
    vp.queue_free()
    await process_frame
    return img

## Reflection under the car: per column, fade from REFLECTION_ALPHA at the tyre line to 0 over REFLECTION_FADE of the
## car's height; then the car layer over it (straight alpha "over").
func _composite(car_img: Image, refl: Image) -> Image:
    var w: int = car_img.get_width()
    var h: int = car_img.get_height()
    var ground := PackedFloat32Array()
    ground.resize(w)
    var top: int = h
    var bottom: int = 0
    for x in range(w):
        ground[x] = -1.0
        for y in range(h - 1, -1, -1):
            if car_img.get_pixel(x, y).a > 0.9:
                ground[x] = float(y)
                bottom = maxi(bottom, y)
                break
        for y2 in range(h):
            if car_img.get_pixel(x, y2).a > 0.9:
                top = mini(top, y2)
                break
    # the floor line: the lower envelope of the tyres (upper hull in screen y), so the fade starts at the contact
    # points and not at the sill between the wheels; held flat beyond the outermost tyres
    var hull: Array[Vector2] = []
    for x in range(w):
        if ground[x] < 0.0:
            continue
        var p := Vector2(float(x), ground[x])
        while hull.size() >= 2 and (hull[-1] - hull[-2]).cross(p - hull[-2]) >= 0.0:
            hull.pop_back()
        hull.append(p)
    var line := PackedFloat32Array()
    line.resize(w)
    for x in range(w):
        var gx: float = float(bottom)
        if hull.size() == 1 or (hull.size() > 0 and float(x) <= hull[0].x):
            gx = hull[0].y
        elif hull.size() > 0 and float(x) >= hull[-1].x:
            gx = hull[-1].y
        else:
            for i in range(hull.size() - 1):
                if float(x) >= hull[i].x and float(x) <= hull[i + 1].x:
                    gx = lerpf(hull[i].y, hull[i + 1].y, (float(x) - hull[i].x) / maxf(hull[i + 1].x - hull[i].x, 1.0))
                    break
        line[x] = gx
    ground = line
    var fade_px: float = maxf(8.0, float(bottom - top) * REFLECTION_FADE)
    var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
    for y in range(h):
        for x in range(w):
            var r: Color = refl.get_pixel(x, y)
            var t: float = (float(y) - ground[x]) / fade_px
            var ra: float = r.a * REFLECTION_ALPHA * clampf(1.0 - t, 0.0, 1.0) if t > -0.15 else 0.0
            var c: Color = car_img.get_pixel(x, y)
            var a: float = c.a + ra * (1.0 - c.a)
            if a <= 0.0:
                out.set_pixel(x, y, Color(0, 0, 0, 0))
                continue
            var rgb: Color = (c * c.a + r * ra * (1.0 - c.a)) / a
            out.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, a))
    return out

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
    # the opaque box is the body (the reflection layer stays under alpha 0.9): frame it with a hint of the reflection
    var body_h: float = float(hi.y - lo.y)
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
