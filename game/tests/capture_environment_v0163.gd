extends SceneTree
## v0.1.63 task 03 developer capture (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir LABEL=after xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1280x720 --script res://tests/capture_environment_v0163.gd
## Fixed views of generated terrain worlds (Touge seed 2 + its generated loop, Forest seed 1,
## Sakura seed 3): the distant Japanese mountain, a forest stand next to the road from above
## and obliquely, and the first CUT / FILL retaining wall seen from the opposite verge.
## Same seeds and cameras before and after, so the images compare one to one.
const CAT = preload("res://scripts/world/terrain/terrain_catalog.gd")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const WORLD = preload("res://scripts/world/terrain/terrain_world.gd")
const PROFILE = preload("res://scripts/world/terrain/road_profile.gd")

var out := OS.get_environment("OUT_DIR")
var label := OS.get_environment("LABEL")
var cam: Camera3D

func _initialize() -> void:
    call_deferred("_run")

func _shot(name: String) -> void:
    for i in 4:
        await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(out.path_join("%s-%s.png" % [label, name]))

func _look(from: Vector3, at: Vector3, fov: float = 60.0) -> void:
    cam.fov = fov
    cam.position = from
    cam.look_at(at)

func _run() -> void:
    if out == "":
        out = "user://environment_v0163"
    if label == "":
        label = "run"
    DirAccess.make_dir_recursive_absolute(out)
    cam = Camera3D.new()
    cam.far = 6000.0
    root.add_child(cam)
    cam.current = true
    for spec in [["jp_touge", 2, 5, 18], ["jp_forest", 1, 7, 0], ["jp_sakura", 3, 7, 0]]:
        var w := WORLD.new()
        w.setup(CAT.descriptor(spec[0], spec[1], -1, "club"))
        w.field.bake()
        root.add_child(w)
        w.build()
        var grid: NitroTrackGrid = TT.new_grid()
        var gen: Dictionary = TT.generate_loop(grid, w.field, w.descriptor(), spec[2], spec[3]) if spec[3] > 0 \
            else TT.generate_loop(grid, w.field, w.descriptor(), spec[2])
        var comp: Dictionary = gen["eval"]["compiled"]
        w.set_road(comp["centerline"], comp["halfwidths"], comp["heights"], true)
        var tag: String = "%s-s%d" % [spec[0], spec[1]]
        var samples: Array = comp["centerline"]
        var hs: PackedFloat32Array = comp["heights"]
        print("CAPTURE %s trees %s walls %s" % [tag, w.scenery.counts.get("trees_total", 0), w.structure_counts()])
        # 1. Distant mountain from the middle of the world at road height.
        var y0: float = w.height_at(0.0, 300.0)
        _look(Vector3(0.0, maxf(y0 + 40.0, 260.0), 300.0), Vector3(-900.0, 520.0, -2700.0), 50.0)
        await _shot(tag + "-mountain")
        # 2. A wooded road sample: top-down and oblique.
        var best: int = 0
        var best_f: float = -1.0
        for i in range(0, samples.size(), 7):
            var p: Vector2 = samples[i]
            var f: float = w.field.mask_at(w.field.forest, p.x + 40.0, p.y) + w.field.mask_at(w.field.forest, p.x - 40.0, p.y)
            if f > best_f:
                best_f = f
                best = i
        var c: Vector2 = samples[best]
        var cy: float = hs[best]
        _look(Vector3(c.x, cy + 160.0, c.y + 0.01), Vector3(c.x, cy, c.y), 50.0)
        await _shot(tag + "-forest-top")
        _look(Vector3(c.x + 70.0, cy + 45.0, c.y + 70.0), Vector3(c.x, cy + 5.0, c.y), 55.0)
        await _shot(tag + "-forest-oblique")
        # 3. First CUT (class 2) and FILL (class 3) samples seen from the other verge.
        var cls: PackedInt32Array = w.road["class"]
        for kind in [2, 3]:
            var at: int = -1
            for i2 in range(cls.size()):
                if cls[i2] == kind:
                    at = i2
                    break
            if at < 0:
                continue
            # Middle of that run of samples.
            var end: int = at
            while end + 1 < cls.size() and cls[end + 1] == kind:
                end += 1
            var mid: int = (at + end) / 2
            var nrm: Vector2 = PROFILE._normal(w.road["samples"], mid, true)
            var p2: Vector2 = samples[mid]
            var hw: float = (comp["halfwidths"] as PackedFloat32Array)[mid]
            # Which side holds the wall: higher (cut) / lower (fill) ground at bench + 4 m.
            var side: float = 1.0
            var qa: Vector2 = p2 + nrm * (hw + WORLD.BENCH_M + 4.0)
            var qb: Vector2 = p2 - nrm * (hw + WORLD.BENCH_M + 4.0)
            var ha: float = w.field.base_at(qa.x, qa.y)
            var hb: float = w.field.base_at(qb.x, qb.y)
            if (kind == 2 and hb > ha) or (kind == 3 and hb < ha):
                side = -1.0
            var eye: Vector2 = p2 - nrm * side * (hw + 6.0)
            var look: Vector2 = p2 + nrm * side * (hw + WORLD.BENCH_M)
            _look(Vector3(eye.x, hs[mid] + 6.0, eye.y), Vector3(look.x, hs[mid] + 1.0, look.y), 70.0)
            await _shot("%s-%s-wall" % [tag, "cut" if kind == 2 else "fill"])
            var over: Vector2 = p2 - nrm * side * 30.0
            _look(Vector3(over.x, hs[mid] + 55.0, over.y), Vector3(look.x, hs[mid], look.y), 60.0)
            await _shot("%s-%s-wall-above" % [tag, "cut" if kind == 2 else "fill"])
        root.remove_child(w)
        w.free()
    print("PASS: environment capture written to %s" % out)
    quit()
