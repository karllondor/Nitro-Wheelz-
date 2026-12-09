extends SceneTree
## Wheel Factory 2.0 (issue #109 stage 1): the generated wheels in the game.
##  * manifest wheels_v2.json merges with the legacy wheels.json (legacy ids kept);
##  * every design x fitment GLB has Wheel_HQ / LOD0 / LOD1 / LOD2 and
##    Caliper_{R,L}_{HQ,LOD0}, one surface each with the shared NW_Wheel
##    material, tangents, per-LOD triangle budgets, the manifest tyre radius and
##    outer face offset, calipers behind the axle and inboard of the face;
##  * on a factory car: LOD0..2 by camera distance (HQ hidden) in a race, HQ only
##    in the showroom; calipers sit on the steering upright (not on the rolling
##    node) with the side's mirrored geometry; rolling leaves them in place;
##    per-axle fitment choice; tyre bottom on the ground; wheel swap back to a
##    legacy wheel removes the calipers.
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const MANIFEST := "res://assets/cars/wheels/v2/wheels_v2.json"
const BUDGET := {"Wheel_HQ": 40000, "Wheel_LOD0": 3800, "Wheel_LOD1": 1000, "Wheel_LOD2": 600,
    "Caliper_R_HQ": 1200, "Caliper_L_HQ": 1200, "Caliper_R_LOD0": 200, "Caliper_L_LOD0": 200}
const LEGACY := ["wheel_lada_5spoke", "wheel_lada_mesh", "wheel_nw_deep_dish", "wheel_ryu_5spoke", "wheel_signature_e30"]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var garage_backup := ConfigFile.new()
    var had_garage: bool = garage_backup.load(COSMETICS.GARAGE_PATH) == OK
    var err: String = await _checks()
    if had_garage:
        garage_backup.save(COSMETICS.GARAGE_PATH)
    if not err.is_empty():
        printerr("FAIL: " + err)
        quit(1)
        return
    print("PASS: Wheel Factory 2.0 wheels: manifest merged with legacy wheels, 54 design x fitment GLBs (12 designs, 5 legacy ids as aliases) with HQ + 3 race LODs + mirrored calipers, shared NW_Wheel material, budgets, sizes, LOD switching by distance (HQ in the showroom only), calipers on the steering upright, per-axle fitment, ground contact, swap back to legacy wheels")
    print("NOT RUN: frame time on a real Android phone; owner visual acceptance")
    for _f in range(3):
        await process_frame
    quit(0)

func _tris(mi: MeshInstance3D) -> int:
    var n := 0
    for s in mi.mesh.get_surface_count():
        var idx: int = mi.mesh.surface_get_array_index_len(s)
        n += (idx if idx > 0 else mi.mesh.surface_get_array_len(s)) / 3
    return n

func _checks() -> String:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
    if not raw is Dictionary or int(raw.get("schema", 0)) != 2:
        return "wheels_v2.json missing or not schema 2"
    var manifest: Dictionary = raw.get("wheels", {})
    # 12 designs (6 + 6 recolourable ones) + the 5 legacy ids that now alias one of them (ALIASES in build_wheels_v2.py)
    if manifest.size() != 17:
        return "expected 12 v2 designs + 5 legacy aliases, found %d entries" % manifest.size()
    # every design carries its paint colour for the garage colour editor, and the atlas has the paint mask
    for id in manifest.keys():
        if str((manifest[id] as Dictionary).get("paint_ref", "")) == "":
            return "%s has no paint_ref" % id
    if not FileAccess.file_exists("res://assets/cars/wheels/" + str(raw.get("paint_mask", "none"))):
        return "paint mask missing"
    var all: Dictionary = COSMETICS.wheels()
    for id in LEGACY:
        if not all.has(id):
            return "legacy wheel %s lost by the v2 merge" % id
    for id in manifest.keys():
        if not all.has(id):
            return "v2 wheel %s not merged into COSMETICS.wheels()" % id
    var glbs := 0
    for id in manifest.keys():
        var info: Dictionary = manifest[id]
        if info.has("alias_of"):
            if not manifest.has(str(info["alias_of"])) or str(info["file"]) != str(manifest[info["alias_of"]]["file"]):
                return "alias %s does not point at its design %s" % [id, str(info["alias_of"])]
            continue
        for key in (info["fitments"] as Dictionary).keys():
            var fit: Dictionary = info["fitments"][key]
            var e := _glb(id, key, fit)
            if not e.is_empty():
                return e
            glbs += 1
    if glbs != 54:
        return "expected 54 GLBs, found %d" % glbs
    return await _on_car()

func _glb(id: String, key: String, fit: Dictionary) -> String:
    var path := "res://assets/cars/wheels/" + str(fit["file"])
    var scene: PackedScene = load(path)
    if scene == null:
        return "%s does not load" % path
    var w: Node3D = scene.instantiate()
    var label := "%s %s" % [id, key]
    var line := "%s:" % label
    for name in BUDGET.keys():
        var mi := w.get_node_or_null(NodePath(name)) as MeshInstance3D
        if mi == null:
            w.free()
            return "%s has no %s" % [label, name]
        if mi.mesh.get_surface_count() != 1:
            w.free()
            return "%s %s must be one surface (one draw call)" % [label, name]
        var mat: Material = mi.mesh.surface_get_material(0)
        if mat == null or not mat.resource_name.begins_with("NW_Wheel"):
            w.free()
            return "%s %s must use the NW_Wheel material" % [label, name]
        if (mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TANGENT) == 0:
            w.free()
            return "%s %s has no tangents (normal map)" % [label, name]
        var t := _tris(mi)
        line += " %s=%d" % [name, t]
        if t > int(BUDGET[name]):
            w.free()
            return "%s %s has %d triangles (budget %d)" % [label, name, t, int(BUDGET[name])]
        var a: AABB = mi.mesh.get_aabb()
        if name.begins_with("Wheel_"):
            var r := maxf(a.size.y, a.size.z) * 0.5
            if absf(r - float(fit["tyre_radius_m"])) > 0.003:
                w.free()
                return "%s %s radius %.4f, manifest %.4f" % [label, name, r, float(fit["tyre_radius_m"])]
            if absf(a.end.x - float(fit["outer_face_offset_m"])) > 0.004:
                w.free()
                return "%s %s outer face %.4f, manifest %.4f" % [label, name, a.end.x, float(fit["outer_face_offset_m"])]
        else:
            var c := a.get_center()
            # behind the axle (+Z = rearwards in Godot), above centre, inboard of the face
            if c.z <= 0.05 or c.y <= 0.0:
                w.free()
                return "%s %s caliper must trail the axle above centre (centre %s)" % [label, name, str(c)]
            var inboard := c.x < 0.0 if name.begins_with("Caliper_R") else c.x > 0.0
            if not inboard:
                w.free()
                return "%s %s caliper on the wrong side (centre %s)" % [label, name, str(c)]
    print(line)
    w.free()
    return ""

func _wheel_lods(n: Node) -> Dictionary:
    var out := {}
    for m in n.find_children("*", "MeshInstance3D", true, false):
        out[str(m.name)] = m
    return out

func _on_car() -> String:
    var car: NitroGlbCar = CARS.make("e30") as NitroGlbCar
    if car == null:
        return "the E30 must be a factory GLB car"
    root.add_child(car)
    await process_frame
    var choice: Dictionary = car.cosmetic.duplicate()
    choice["wheel_asset_id"] = "wheel_tri03_crimson"
    car.apply_wheels(choice)
    await process_frame
    for roll in car.rolling_wheels:
        var lods := _wheel_lods(roll)
        for name in ["Wheel_HQ", "Wheel_LOD0", "Wheel_LOD1", "Wheel_LOD2"]:
            if not lods.has(name):
                return "race car wheel lacks %s" % name
        var hq: MeshInstance3D = lods["Wheel_HQ"]
        var l0: MeshInstance3D = lods["Wheel_LOD0"]
        var l1: MeshInstance3D = lods["Wheel_LOD1"]
        var l2: MeshInstance3D = lods["Wheel_LOD2"]
        if hq.visible or not l0.visible or not l1.visible or not l2.visible:
            return "race: HQ must be hidden and LOD0..2 visible (range-switched)"
        if l0.visibility_range_end <= 0.0 or absf(l1.visibility_range_begin - l0.visibility_range_end) > 1e-4 \
                or absf(l2.visibility_range_begin - l1.visibility_range_end) > 1e-4 or l2.visibility_range_end != 0.0:
            return "race: LOD ranges must chain 0 -> LOD0 -> LOD1 -> LOD2 -> infinity"
        for c in roll.find_children("Caliper_*", "", true, false):
            return "a caliper is still on the rolling wheel (%s)" % c.name
        var brake: Node3D = roll.get_meta("caliper_mount")
        if brake == null or brake.get_parent() != roll.get_parent():
            return "the caliper mount must be a sibling of the rolling wheel (steering upright)"
        var left: bool = bool(roll.get_meta("left"))
        var cals := _wheel_lods(brake)
        var want := "Caliper_L_" if left else "Caliper_R_"
        if cals.size() != 2:
            return "each upright needs the side's two caliper LODs, found %s" % str(cals.keys())
        for cname in cals.keys():
            if not str(cname).begins_with(want):
                return "%s wheel carries %s" % ["left" if left else "right", cname]
        # the caliper sits outboard of the car centre line on its side and rearwards
        var c := (car.global_transform.affine_inverse() * (cals[want + "LOD0"] as MeshInstance3D).global_transform) \
            * (cals[want + "LOD0"] as MeshInstance3D).mesh.get_aabb()
        var hub := car.to_local(roll.global_position)
        if signf(c.get_center().x) != signf(hub.x) or c.get_center().z <= hub.z:
            return "caliper must be on its side and trail the hub (caliper %s, hub %s)" % [str(c.get_center()), str(hub)]
        # tyre bottom on the ground plane (LOD0 drawn in the race)
        var b: AABB = (car.global_transform.affine_inverse() * l0.global_transform) * l0.mesh.get_aabb()
        if absf(b.position.y) > 0.015:
            return "tyre bottom %.3f m from the ground plane" % b.position.y
    # rolling turns the wheel, not the caliper
    var roll0: Node3D = car.rolling_wheels[0]
    var brake0: Node3D = roll0.get_meta("caliper_mount")
    var before := brake0.global_transform
    car.set_motion(0.0, 12.0, 0.25)
    if absf(roll0.rotation.x) < 0.1:
        return "set_motion must roll the wheel"
    if not brake0.global_transform.is_equal_approx(before):
        return "set_motion must not move the caliper"
    # per-axle fitment: the factory key, or the nearest tyre radius
    var info: Dictionary = COSMETICS.wheels()["wheel_mesh_cyan"]
    if NitroGlbCar.wheel_fitment_key(info, "265_40r17_9_5j", 0.30) != "265_40r17_9_5j":
        return "a requested fitment the design has must be used"
    if NitroGlbCar.wheel_fitment_key(info, "225_45r16_8j", 0.3090) != "235_45r16_8_5j":
        return "a missing fitment must fall back to the closest tyre radius"
    # showroom: HQ only
    car.showroom = true
    car.apply_wheels(choice)
    await process_frame
    for roll in car.rolling_wheels:
        var lods := _wheel_lods(roll)
        if not (lods["Wheel_HQ"] as MeshInstance3D).visible or (lods["Wheel_LOD0"] as MeshInstance3D).visible:
            return "showroom must show the HQ wheel only"
        var cals := _wheel_lods(roll.get_meta("caliper_mount"))
        for cname in cals.keys():
            if (cals[cname] as MeshInstance3D).visible != str(cname).ends_with("_HQ"):
                return "showroom must show the HQ caliper only"
    # swap back to a legacy wheel: no calipers left behind. The legacy ids now alias v2 designs (ALIASES in
    # build_wheels_v2.py), so the flat legacy GLB is reached through a probe id read from wheels.json.
    var legacy_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/cars/wheels/wheels.json"))
    COSMETICS.wheels()["wheel_legacy_probe"] = (legacy_raw["wheels"] as Dictionary)["wheel_nw_deep_dish"]
    choice["wheel_asset_id"] = "wheel_legacy_probe"
    car.apply_wheels(choice)
    await process_frame
    for roll in car.rolling_wheels:
        var brake: Node3D = roll.get_meta("caliper_mount")
        if brake.get_child_count() != 0:
            return "legacy wheels must not leave v2 calipers behind"
    root.remove_child(car)
    car.free()
    return ""
