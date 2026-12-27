extends SceneTree
## Issue #109 stage 2: the A86 pair (KITSUNE, KAIJU) built by the Car Factory recipe mode.
##  * catalog / profiles: both selectable, network-safe ids, separate mechanical cars, other
##    profiles untouched, the owner's tuning table (PS from the torque table), REAL_POWER_TEST
##    drivetrain, the intended characters (KITSUNE agile, KAIJU violent but not better everywhere);
##  * model: GLB loads, materials converted, 4 hubs on the ground with the per-axle fitments,
##    race triangle budget (body + four LOD0 wheels + calipers <= 42,000), dimensions = catalog;
##  * lamps: lamp tags in the mesh, different presets, KITSUNE pop-ups closed when off and open
##    before the beams light, KAIJU fixed lamps, red tail / brake, reverse;
##  * cosmetics: paint change reaches the paint material only, garage spawns the same car.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const LAMPS = preload("res://scripts/lighting/car_lamps.gd")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const POWER = preload("res://scripts/driving/real_power.gd")
const DEV = preload("res://scripts/dev_settings.gd")
const GARAGE_SCENE = "res://scenes/garage.tscn"
const BUDGET_TRIANGLES: int = 42000
const BUDGET_DRAW_CALLS: int = 18
const IDS: Array[String] = ["a86_kitsune","a86_kaiju"]
const OWNER := {
    "a86_kitsune":{"power_ps":420,"mass_kg":1050,"torque":480,"idle":1000,"limit":8500,"cyl":4,"peak_rpm":7800,
        "fit":["225_45r16_8j","245_40r16_9j"],"wheel":"wheel_tri03_crimson"},
    "a86_kaiju":{"power_ps":650,"mass_kg":1150,"torque":780,"idle":900,"limit":7400,"cyl":8,"peak_rpm":6800,
        "fit":["235_45r16_8_5j","265_40r17_9_5j"],"wheel":"wheel_mesh_cyan"},
}

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var cfg_backup := ConfigFile.new()
    var had_cfg: bool = cfg_backup.load(COSMETICS.GARAGE_PATH) == OK
    var err: String = await _checks()
    if had_cfg:
        cfg_backup.save(COSMETICS.GARAGE_PATH)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(COSMETICS.GARAGE_PATH))
    if not err.is_empty():
        printerr("FAIL: "+err)
        quit(1)
        return
    print("PASS: A86 KITSUNE + KAIJU: catalog, owner tuning tables (PS check), separate characters, REAL_POWER drivetrain, GLB models on the ground with their fitments inside the race budget, lamp tags + presets, KITSUNE pop-ups, KAIJU fixed lamps, reverse, paint change, garage")
    print("NOT RUN: frame time on a real Android phone / mobile browser; owner visual approval")
    quit(0)

static func _ps(nm: float, rpm: float) -> float:
    return nm*rpm*TAU/60.0/735.49875

func _checks() -> String:
    # --- catalog / profiles
    for id in IDS:
        if not CARS.ORDER.has(id) or CARS.valid(id) != id:
            return id+" missing from the car catalog"
        if id.length() > 16:
            return id+" is longer than the 16-character network car field"
        var p: Dictionary = CARS.profile(id)
        if str(p.get("id","")) != id:
            return id+": profile id mismatch"
        var o: Dictionary = OWNER[id]
        var perf: Dictionary = p["performance"]
        if int(perf["power_ps"]) != int(o["power_ps"]) or int(perf["mass_kg"]) != int(o["mass_kg"]):
            return id+": power / mass differ from the owner table"
        var rp: Dictionary = p["real_power"]
        var peak := 0.0
        var peak_rpm := 0.0
        var peak_nm := 0.0
        for pt in rp["torque_table"]:
            var w: float = _ps(float(pt[1]),float(pt[0]))
            peak_nm = maxf(peak_nm,float(pt[1]))
            if w > peak:
                peak = w
                peak_rpm = float(pt[0])
        print("%s torque table: peak %.1f PS at %d rpm (owner %d PS at %d), %d Nm" % [id,peak,peak_rpm,o["power_ps"],o["peak_rpm"],peak_nm])
        if absf(peak/float(o["power_ps"])-1.0) > 0.005 or int(peak_rpm) != int(o["peak_rpm"]) or int(peak_nm) != int(o["torque"]):
            return id+": torque table does not give the owner's power / torque"
        var eng: Dictionary = p["engine"]
        if int(eng["cylinders"]) != int(o["cyl"]) or int(eng["idle_rpm"]) != int(o["idle"]) or int(eng["limit_rpm"]) != int(o["limit"]):
            return id+": engine block differs from the owner table"
        if (eng["gear_top_kmh"] as Array).size() != 6:
            return id+": the 6-speed sequential needs six gears"
        var dt := POWER.new()
        dt.configure(CARS.real_power(id))
        if dt.gear_top_kmh.size() != 6 or absf(dt.limit_rpm-float(o["limit"])) > 0.1:
            return id+": REAL_POWER drivetrain not configured from the profile"
        var wp: float = dt.wheel_power(float(o["peak_rpm"]))/735.49875
        if absf(wp/(float(o["power_ps"])*float(rp["efficiency"]))-1.0) > 0.01:
            return id+": REAL_POWER wheel power %.0f PS at the peak does not follow the table" % wp
    var red: Dictionary = CARS.profile("red")
    if str(red.get("id","")) != "lada_13b" or str(CARS.profile("blue").get("id","")) != "ryu32_v8" or str(CARS.profile("e30").get("id","")) != "e30_blessed":
        return "Existing car profiles changed"
    var kh: Dictionary = CARS.profile("a86_kitsune")["handling"]
    var jh: Dictionary = CARS.profile("a86_kaiju")["handling"]
    # KITSUNE agile / precise; KAIJU violent torque, heavier, throttle-sensitive, harder to recover.
    if not (float(kh["front_grip"]) > float(jh["front_grip"]) and float(kh["yaw_torque_gain"]) > float(jh["yaw_torque_gain"])):
        return "KITSUNE must turn in sharper than KAIJU"
    if not (float(jh["drive_accel"]) > float(kh["drive_accel"]) and float(jh["power_entry_kick"]) > float(kh["power_entry_kick"])
            and float(jh["power_loss_base"]) > float(kh["power_loss_base"])):
        return "KAIJU must have more (and more violent) drive than KITSUNE"
    if not (float(jh["rear_slide_grip"]) < float(kh["rear_slide_grip"]) and float(jh["countersteer_assist"]) < float(kh["countersteer_assist"])
            and float(jh["reattach_seconds"]) > float(kh["reattach_seconds"]) and float(jh["brake_accel"]) < float(kh["brake_accel"])):
        return "KAIJU must be harder to recover and stop than KITSUNE (not universally superior)"

    # --- models
    var presets: Array = []
    for id in IDS:
        var e: String = await _model_checks(id)
        if e != "":
            return e
        presets.append(str(CARS.profile(id)["model"]["lamps"]["preset"]))
    if presets[0] == presets[1]:
        return "KITSUNE and KAIJU must not share a lighting preset"

    # --- garage: both spawn as the GLB car, paint control works
    var old_size: Vector2i = root.size
    root.size = Vector2i(900,2000)
    var garage: Control = (load(GARAGE_SCENE) as PackedScene).instantiate()
    root.add_child(garage)
    await process_frame
    for id in IDS:
        garage.call("_choose",id)
        await process_frame
        var preview: Variant = garage.get("car")
        if not (preview is NitroGlbCar) or (preview as NitroGlbCar).variant != id:
            return "Garage did not spawn "+id
        var want_glb := str(CARS.profile(id)["model"]["glb_showroom"]) if NitroGlbCar.showroom_hq_allowed() else str(CARS.profile(id)["model"]["glb"])
        if (preview as NitroGlbCar).loaded_glb != want_glb:
            return "Garage %s loaded %s, want %s (render quality rule)" % [id,(preview as NitroGlbCar).loaded_glb,want_glb]
        var before: Color = (preview as NitroGlbCar).paint_material.get_shader_parameter("paint")
        garage.call("_next_paint")
        await process_frame
        var after: Color = (preview as NitroGlbCar).paint_material.get_shader_parameter("paint")
        if before.is_equal_approx(after) or preview != garage.get("car"):
            return id+": garage PAINT must recolour the same car"
        garage.call("_signature")
    garage.queue_free()
    await process_frame
    root.size = old_size
    return ""

func _model_checks(id: String) -> String:
    var prof: Dictionary = CARS.profile(id)
    var o: Dictionary = OWNER[id]
    COSMETICS.reset_to_signature(id,prof)
    var car: Node3D = CARS.make(id)
    root.add_child(car)
    await process_frame
    if not (car is NitroGlbCar):
        return id+": CARS.make must build the GLB factory car"
    var glb: NitroGlbCar = car
    if glb.front_wheels.size() != 2 or glb.rolling_wheels.size() != 4:
        return id+": needs 2 steering hubs and 4 rolling wheels"
    if glb.find_child("Wheel "+str(o["wheel"]),true,false) == null:
        return id+": signature wheel "+str(o["wheel"])+" not fitted"
    var stats: Dictionary = {"tris":0,"calls":0,"shaders":[]}
    _walk(car,stats)
    print("%s race view: %d triangles (body + LOD0 wheels + calipers), %d draw calls, shaders %s" % [id,stats["tris"],stats["calls"],str(stats["shaders"])])
    if int(stats["tris"]) > BUDGET_TRIANGLES or int(stats["calls"]) > BUDGET_DRAW_CALLS:
        return id+": over the race budget"
    for shader in ["nitro_car_body","nitro_car_atlas","nitro_car_glass","nitro_wheel"]:
        if not (stats["shaders"] as Array).has(shader):
            return id+": material not converted to "+shader
    # issue #109 audit: the race car loads the race body; the garage (showroom) car its HQ body and texture
    var race_albedo: Texture2D = glb.paint_material.get_shader_parameter("albedo_tex")
    if glb.loaded_glb != str(prof["model"]["glb"]) or race_albedo == null or race_albedo.get_width() != 2048:
        return "%s: race car loaded %s with a %s px albedo (want the race GLB, 2048 px)" % [id,glb.loaded_glb,str(race_albedo.get_width() if race_albedo else 0)]
    var show_err: String = await _showroom_checks(id,prof,int(stats["tris"]))
    if show_err != "":
        return show_err
    # dimensions = catalog / build report
    var b: AABB = _vertex_bounds(glb.body)
    var info: Dictionary = CARS.info(id)
    print("%s body bounds %s (catalog L %.3f W %.3f)" % [id,str(b.size),info["length"],info["width"]])
    if absf(b.size.z-float(info["length"])) > 0.03 or absf(b.size.x-float(info["width"])) > 0.03:
        return id+": body size differs from the catalog footprint"
    if b.position.y < -0.001:
        return id+": geometry below the ground"
    var hubs := {}
    for n in ["wheel_FL","wheel_FR","wheel_RL","wheel_RR"]:
        hubs[n] = glb.body.find_child(n,true,false) as Node3D
    if absf(absf(hubs["wheel_FL"].position.z-hubs["wheel_RL"].position.z)-2.400) > 0.003:
        return id+": wheelbase must be 2.400 m"
    # ground contact: hub height = the fitment's tyre radius on each axle
    var w: Dictionary = COSMETICS.wheels()[o["wheel"]]
    for n in hubs.keys():
        var front: bool = str(n).substr(6,1) == "F"
        var fit: Dictionary = w["fitments"][o["fit"][0 if front else 1]]
        var r: float = float(fit["tyre_radius_m"])
        if absf((hubs[n] as Node3D).position.y-r) > 0.002 or absf((glb.wheel_radius_front if front else glb.wheel_radius_rear)-r) > 0.002:
            return "%s %s: hub %.4f m, tyre radius %.4f m (not on the ground)" % [id,n,(hubs[n] as Node3D).position.y,r]
        if absf((hubs[n] as Node3D).position.x)+float(fit["outer_face_offset_m"]) > b.size.x*0.5+0.01:
            return "%s %s: tyre pokes out of the body" % [id,n]

    # lamp tags: the body's mask texture (B = tag x 40) + the procedural parts' UV2.y = 1 - tag
    var tags := {}
    var mask_tex: Texture2D = glb.paint_material.get_shader_parameter("mask_tag_tex")
    if mask_tex == null or glb.paint_material.get_shader_parameter("albedo_tex") == null:
        return id+": textured body material missing its albedo / mask"
    var mimg: Image = mask_tex.get_image()
    if mimg.is_compressed():
        mimg.decompress()
    for y in range(0,mimg.get_height(),2):
        for x in range(0,mimg.get_width(),2):
            tags[int(floor(mimg.get_pixel(x,y).b*255.0/40.0+0.5))] = true
    for mi in car.find_children("*","MeshInstance3D",true,false):
        var m := mi as MeshInstance3D
        if m.mesh == null or str(m.get_path()).contains("Wheel"):
            continue
        for s in m.mesh.get_surface_count():
            var arr: Array = m.mesh.surface_get_arrays(s)
            if arr[Mesh.ARRAY_TEX_UV2] == null:
                continue
            for uv in (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
                tags[int(floor(1.5-uv.y))] = true
    for t in [1,2,3,4,5]:
        if not tags.has(t):
            return "%s: lamp tag %d missing from the mesh (tags %s)" % [id,t,str(tags.keys())]

    # lamps: night -> lit, pop-ups first
    var lamps = LAMPS.new()
    lamps.setup(car,id)
    var mat: ShaderMaterial = glb.paint_material
    if mat.shader != NitroGlbCar.BODY_SHADER or mat.get_shader_parameter("lamp_tags") != true:
        return id+": body material not in lamp-tag mode"
    var spec: Dictionary = prof["model"]["lamps"]
    var main: Color = mat.get_shader_parameter("lamp_main_rgb")
    if not main.is_equal_approx(Color(float(spec["main_rgb"][0]),float(spec["main_rgb"][1]),float(spec["main_rgb"][2]))):
        return id+": main lamp colour is not the preset"
    var tail: Color = mat.get_shader_parameter("lamp_tail_rgb")
    if not (tail.r > 0.8 and tail.g < 0.05 and tail.b < 0.05):
        return id+": tail / brake lamps must be red"
    lamps.set_local(TIME.Preset.DAY,false,false)
    if glb.has_popups() != (id == "a86_kitsune"):
        return id+": pop-ups only on KITSUNE"
    lamps.set_local(TIME.Preset.NIGHT,false,false)
    var lv: Vector4 = mat.get_shader_parameter("lamp_tag_levels")
    if glb.has_popups():
        if glb.popup_open != 0.0 or lv.x != 0.0 or lamps.spots[0].visible:
            return id+": main beams lit before the pop-ups opened"
        var hinge := glb.body.find_child("Popup_L_hinge",true,false) as Node3D
        var face_before: Vector3 = hinge.global_transform.basis.z
        for i in 40:
            glb.set_motion(0.0,0.0,1.0/60.0)
        lv = mat.get_shader_parameter("lamp_tag_levels")
        if glb.popup_open != 1.0 or lv.x != 1.0 or not lamps.spots[0].visible:
            return id+": pop-ups did not open / beams did not light (open %.3f, levels %s, spot %s)" % [glb.popup_open,str(lv),str(lamps.spots[0].visible)]
        var turned: float = rad_to_deg(face_before.angle_to(hinge.global_transform.basis.z))
        if absf(turned-float(prof["model"]["popups"]["open_deg"])) > 0.5:
            return id+": pop-up hinge turned %.1f deg" % turned
        lamps.set_local(TIME.Preset.DAY,false,false)
        glb.set_motion(0.0,0.0,1.0/60.0)
        if (mat.get_shader_parameter("lamp_tag_levels") as Vector4).x != 0.0 or lamps.spots[0].visible:
            return id+": beams must go dark as soon as the pop-ups start closing"
        for i in 40:
            glb.set_motion(0.0,0.0,1.0/60.0)
        if glb.popup_open != 0.0:
            return id+": pop-ups did not close"
        lamps.set_local(TIME.Preset.NIGHT,false,false)
        for i in 40:
            glb.set_motion(0.0,0.0,1.0/60.0)
        lv = mat.get_shader_parameter("lamp_tag_levels")
    if lv.x != 1.0 or lv.y != 1.0 or not lamps.spots[0].visible:
        return id+": headlamps / fogs not lit at night"
    if absf(lv.z-0.52) > 1e-4:
        return id+": tail lamps not at position level"
    lamps.set_local(TIME.Preset.NIGHT,true,false)
    # Vehicle Lighting 2.0 raises STOP to 1.18 (day) / 2.0 (night); the tagged
    # body must follow that controller and still brighten over its position level.
    var brake_level: float = (mat.get_shader_parameter("lamp_tag_levels") as Vector4).z
    if absf(brake_level-1.18) > 1e-4 or brake_level <= lv.z:
        return id+": tagged brake lamps did not brighten to the current STOP level"
    glb.set_motion(0.0,-2.0,1.0/60.0)
    if float(mat.get_shader_parameter("lamp_reverse_level")) != 1.0:
        return id+": reverse lamps not lit when rolling backwards"
    glb.set_motion(0.0,3.0,1.0/60.0)
    if float(mat.get_shader_parameter("lamp_reverse_level")) != 0.0:
        return id+": reverse lamps stay lit going forwards"

    # paint change reaches the paint material only
    var handling_before: Dictionary = CARS.handling(id).duplicate()
    var painted: Dictionary = COSMETICS.next_paint(id,prof)
    glb.apply_paint(CARS.visual_choice(id,painted))
    var pc: Color = glb.paint_material.get_shader_parameter("paint")
    if not pc.is_equal_approx(Color.html(str(painted["paint_color_hex"]))):
        return id+": paint change not applied"
    if CARS.handling(id) != handling_before:
        return id+": cosmetics changed the handling"
    COSMETICS.reset_to_signature(id,prof)
    car.queue_free()
    await process_frame
    return ""

func _showroom_checks(id: String, prof: Dictionary, race_tris: int) -> String:
    var hq_path := str(prof["model"].get("glb_showroom",""))
    if hq_path == "" or not ResourceLoader.exists(hq_path):
        return id+": profile model.glb_showroom missing or not imported ("+hq_path+")"
    if DEV.render_quality() == DEV.RENDER_PROFILE_BASE:   # AUTO (fresh profile): the platform rule
        if not NitroGlbCar.showroom_hq_allowed("desktop") or NitroGlbCar.showroom_hq_allowed("mobile") or NitroGlbCar.showroom_hq_allowed("web_mobile"):
            return id+": HQ garage rule at AUTO must be desktop (HIGH) yes / Android app (MEDIUM) no / phone browser (LOW) no"
    var car: NitroGlbCar = CARS.make(id)
    car.showroom = true
    root.add_child(car)
    await process_frame
    var stats: Dictionary = {"tris":0,"calls":0,"shaders":[]}
    _walk_body(car.body,stats)
    var tex: Texture2D = car.paint_material.get_shader_parameter("albedo_tex")
    var mask: Texture2D = car.paint_material.get_shader_parameter("mask_tag_tex")
    var w: int = tex.get_width() if tex else 0
    print("%s garage view: loaded %s, body %d triangles, albedo %d px, mask %d px" % [id,car.loaded_glb,stats["tris"],w,mask.get_width() if mask else 0])
    var err := ""
    if not NitroGlbCar.showroom_hq_allowed():
        # this profile's render quality is MEDIUM / LOW: the garage keeps the race body
        if car.loaded_glb != str(prof["model"]["glb"]):
            err = id+": at render quality "+DEV.RENDER_QUALITY_NAMES[DEV.render_quality()]+" the garage must keep the race body, got "+car.loaded_glb
    elif car.loaded_glb != hq_path:
        err = id+": the garage car loaded "+car.loaded_glb+" instead of "+hq_path
    elif w != 4096 or mask == null or mask.get_width() != 4096:
        err = id+": the garage body must carry its 4096 px albedo / mask"
    elif int(stats["tris"]) < 100000 or int(stats["tris"]) <= race_tris:
        err = "%s: the garage body has %d triangles (race view %d): not the HQ body" % [id,stats["tris"],race_tris]
    car.queue_free()
    await process_frame
    if err == "":
        # Session memory: spawning the garage car again must not grow the static material cache (HQ bodies are
        # loaded fresh, so caching their converted materials leaked two entries per switch).
        var cached: int = NitroGlbCar._converted.size()
        for i in range(2):
            var again: NitroGlbCar = CARS.make(id)
            again.showroom = true
            root.add_child(again)
            await process_frame
            again.queue_free()
            await process_frame
        if NitroGlbCar._converted.size() != cached:
            err = "%s: re-spawning the garage car grew the static material cache %d -> %d" % [id,cached,NitroGlbCar._converted.size()]
    return err

## Body meshes only (the wheel hubs are children of the body: skip the mounted wheels / calipers).
func _walk_body(node: Node, out: Dictionary) -> void:
    if str(node.name) in ["Rolling wheel","Brake caliper"] or str(node.name).begins_with("Wheel "):
        return
    if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
        var mesh: Mesh = (node as MeshInstance3D).mesh
        for i in mesh.get_surface_count():
            var arr: Array = mesh.surface_get_arrays(i)
            var idx = arr[Mesh.ARRAY_INDEX]
            out["tris"] += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())/3
    for c in node.get_children():
        _walk_body(c,out)

## Race view: body + everything visible from the chase camera (v2 wheels / calipers LOD0, range begin 0).
func _walk(node: Node, out: Dictionary) -> void:
    if node is MeshInstance3D and (node as MeshInstance3D).visible and (node as MeshInstance3D).visibility_range_begin <= 0.0:
        var mi := node as MeshInstance3D
        for i in range(mi.mesh.get_surface_count()):
            out["calls"] = int(out["calls"])+1
            var arr: Array = mi.mesh.surface_get_arrays(i)
            var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
            var n: int = idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
            out["tris"] = int(out["tris"])+n/3
            var m: Material = mi.get_active_material(i)
            if m is ShaderMaterial:
                var path: String = (m as ShaderMaterial).shader.resource_path.get_file().get_basename()
                if not (out["shaders"] as Array).has(path):
                    (out["shaders"] as Array).append(path)
    for c in node.get_children():
        _walk(c,out)

func _vertex_bounds(node: Node) -> AABB:
    var lo := Vector3.INF
    var hi := -Vector3.INF
    for mi in node.find_children("*","MeshInstance3D",true,false):
        var m: MeshInstance3D = mi
        if str(m.get_path()).contains("Wheel ") or str(m.get_path()).contains("Brake") or m.mesh == null:
            continue
        for i in range(m.mesh.get_surface_count()):
            for v in m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
                var p: Vector3 = m.global_transform*v
                lo = lo.min(p)
                hi = hi.max(p)
    return AABB(lo,hi-lo)
