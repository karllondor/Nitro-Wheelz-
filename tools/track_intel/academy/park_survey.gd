extends SceneTree
## #160 Phase C survey (read-only): dumps the Park's actual occupied footprint and, with a display, a top-down render.
## Run: godot --path game [--rendering-driver opengl3 under xvfb] --script <abs>/tools/track_intel/academy/park_survey.gd -- <out_dir>
const RACE = preload("res://scenes/race.tscn")
const LAYOUT = preload("res://scripts/park/park_layout.gd")
const SITE = preload("res://scripts/park/park_site.gd")
func _initialize() -> void:
    _run.call_deferred()
func _v(p: Vector2) -> Array: return [snappedf(p.x,0.01), snappedf(p.y,0.01)]
func _poly(a) -> Array:
    var o := []
    for p in a: o.append(_v(p))
    return o
func _rect(r: Rect2) -> Array: return [r.position.x, r.position.y, r.size.x, r.size.y]
func _run() -> void:
    var out: String = OS.get_cmdline_user_args()[0]
    ProjectSettings.set_setting("nitro/selected_track", LAYOUT.TRACK_PATH)
    ProjectSettings.set_setting("nitro/park_mode", "free")
    ProjectSettings.set_setting("nitro/car_variant", "red")
    var race = RACE.instantiate()
    root.add_child(race)
    for k in range(30): await process_frame
    var tr = race.track
    var site = tr.site
    while site != null and site._solids.is_empty(): await process_frame
    var solids := {}
    for key in site._solids:
        for r in site._solids[key]: solids[str(r)] = _rect(r)
    var walls := {}
    for key in site._walls:
        for w in site._walls[key]:
            var u: Vector2 = w.u; var v := Vector2(-u.y, u.x); var h: Vector2 = w.h; var c: Vector2 = w.c
            var corners := [c+u*h.x+v*h.y, c-u*h.x+v*h.y, c-u*h.x-v*h.y, c+u*h.x-v*h.y]
            walls[str(c)+str(u)+str(h)] = {"poly": _poly(corners), "top": float(w.top)}
    var ex := []
    for e in LAYOUT.exercises():
        var d := {"id": e.id, "kind": e.kind, "centre": _v(e.centre), "radius": e.radius}
        if e.kind == "eight":
            d["path"] = _poly(LAYOUT.eight_path(e.centre, e.radius, LAYOUT.EIGHT_SPREAD, 1.0))
        elif e.kind == "route":
            d["path"] = _poly(LAYOUT.route_path(1.0)); d["width"] = e.width
        ex.append(d)
    var cones := []
    for c in LAYOUT.cones(): cones.append({"pos": _v(c.pos), "group": c.group})
    var site_rects := {}
    var cmap: Dictionary = (SITE as Script).get_script_constant_map()
    for n in ["STUNT","PARKING","STATION","INDUSTRIAL","EAST_ACCESS","WEST_ACCESS","NORTH_APRON","REPAIR","CARDBOARD"]:
        site_rects[n] = _rect(cmap[n])
    var lanes := {"LOOP": _poly(SITE.LOOP), "ENTRY_LANE": _poly(SITE.ENTRY_LANE), "EXIT_LANE": _poly(SITE.EXIT_LANE), "STUNT_ACCESS": _poly(SITE.STUNT_ACCESS)}
    var w: float = LAYOUT.LOGO_WIDTH
    var data := {"pad_outline": _poly(LAYOUT.pad_outline(0.0, 12)), "pad_edge_line": _poly(LAYOUT.pad_outline(-2.2, 12)),
        "pad_size": _v(LAYOUT.PAD_SIZE), "pad_corner": LAYOUT.PAD_CORNER, "start": _v(LAYOUT.START_POS),
        "logo": [LAYOUT.LOGO_CENTRE.x - w*0.5, LAYOUT.LOGO_CENTRE.y - w*LAYOUT.LOGO_ASPECT*0.5, w, w*LAYOUT.LOGO_ASPECT],
        "exercises": ex, "cones": cones, "solids": solids.values(), "walls": walls.values(), "site_rects": site_rects,
        "lanes": lanes, "circuit_width": SITE.CIRCUIT_WIDTH, "lan_layout_revision": SITE.LAN_LAYOUT_REVISION,
        "body_half_length": tr.body_half_length, "body_half_width": tr.body_half_width}
    var f := FileAccess.open(out + "/park_footprint.json", FileAccess.WRITE)
    f.store_string(JSON.stringify(data)); f.close()
    print("DUMP solids ", solids.size(), " walls ", walls.size(), " cones ", cones.size())
    if DisplayServer.get_name() != "headless":
        race.hud.hide(); race.touch.hide()
        var cam := Camera3D.new(); cam.far = 2900.0; race.add_child(cam); cam.current = true
        cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_WIDTH
        cam.size = 380.0; cam.position = Vector3(0, 840, 0); cam.rotation_degrees = Vector3(-90, 0, 0)
        for k in range(12): await process_frame
        await RenderingServer.frame_post_draw
        get_root().get_texture().get_image().save_png(out + "/park_topdown_raw.png")
        print("SHOT ", get_root().get_texture().get_size())
    quit()
