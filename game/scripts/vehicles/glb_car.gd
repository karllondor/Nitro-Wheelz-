extends Node3D
class_name NitroGlbCar
## A Car Factory car (Blender -> GLB). Same interface as the procedural
## cars (set_motion, front_wheels, rolling_wheels, shadow_height), and the
## SAME node tree in the garage and in the race: looks never switch per mode.
##
## GLB conventions (tools/car_factory/blender/nwcf.py):
##   materials NW_Paint (swappable colour), NW_Atlas (all other opaque parts,
##   textures in the GLB), NW_Glass; empties wheel_FL/FR/RL/RR at the hubs.
## Wheels are separate GLBs (assets/cars/wheels), chosen by the cosmetics.
# v0.2: factory cars use their own paint shader (Lada / RYU-32 keep diecast_paint)
const PAINT_SHADER = preload("res://assets/shaders/nitro_car_paint.gdshader")
const ATLAS_SHADER = preload("res://assets/shaders/nitro_car_atlas.gdshader")
## Issue #109: textured factory bodies (material NW_Body: baked albedo + paint / lamp mask).
const BODY_SHADER = preload("res://assets/shaders/nitro_car_body.gdshader")
const GLASS_SHADER = preload("res://assets/shaders/nitro_car_glass.gdshader")
const SHADOW_SHADER = preload("res://assets/shaders/soft_shadow.gdshader")
const WHEEL_SHADER = preload("res://assets/shaders/nitro_wheel.gdshader")
## Wheel Factory 2.0 shared textures (one material for every v2 wheel / caliper).
const WHEEL_TEXTURE := "res://assets/cars/wheels/v2/nw_wheel_%s.png"
const WHEEL_PAINT_MASK := "res://assets/cars/wheels/v2/nw_wheel_paint.png"
## Wheel Factory 2.0 LOD switch distances (m, camera to hub): LOD0 < 30 m
## (the whole chase-camera range, at most ~21 m, so the player's own car never
## switches), LOD1 < 60 m, LOD2 beyond (overhead camera); HQ only in the
## showroom (garage). Scaled by wheel_lod_scale; margins act as hysteresis.
const WHEEL_LOD_END: Array[float] = [30.0, 60.0]
const WHEEL_LOD_MARGIN := 1.5
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const DEV_SETTINGS = preload("res://scripts/dev_settings.gd")
const RENDER_QUALITY = preload("res://scripts/lighting/render_quality.gd")
const WHEEL_NODES: Array[String] = ["wheel_FL","wheel_FR","wheel_RL","wheel_RR"]

# The ordinary and split-bumper Ladas have distinct body meshes. Wheels and
# detachable bumpers retain their own animated casters. RYU uses its own
# opaque body geometry at a fixed detail level for the shadow pass.
const RYU_BODY := "res://assets/cars/ryu32/ryu32.glb"
const BODY_SHADOWS := {
    RYU_BODY: {0: "res://scripts/vehicles/shadow_meshes/ryu32.res"},
    "res://assets/cars/lada_2106/lada_2106.glb": {
        1: "res://scripts/vehicles/shadow_meshes/red.res",
        2: "res://scripts/vehicles/shadow_meshes/white.res",
    },
    "res://assets/cars/park_damage/white_lada.gltf": {
        2: "res://scripts/vehicles/shadow_meshes/park_white.res",
    },
}

var variant: String = ""
var profile: Dictionary = {}
var cosmetic: Dictionary = {}
var shadow_height: float = 0.10
var front_wheels: Array[Node3D] = []
var rolling_wheels: Array[Node3D] = []
var wheel_mounts: Array[Node3D] = []
var wheel_radius: float = 0.29
var paint_material: ShaderMaterial
# Geometry variant of a shared GLB (0 = none; Lada RED 1 / WHITE 2): faces
# of the other variants are collapsed by the car shaders (UV2 mask).
var variant_slot: int = 0
var body: Node3D
var shadow: MeshInstance3D
static var _scenes: Dictionary = {}
static var _converted: Dictionary = {}
static var _wheel_material: ShaderMaterial
## This car's own copy of the wheel material, so the wheel colour of one car never recolours another.
var _car_wheel_material: ShaderMaterial
static var wheel_lod_scale: float = 1.0
## Garage / showroom preview: v2 wheels show their HQ LOD at any distance.
## Set before the car enters the tree (or call apply_wheels after changing it).
var showroom: bool = false
## Issue #109: the body GLB this car actually loaded (race "glb" or garage "glb_showroom").
var loaded_glb: String = ""
# True while converting an uncached (HQ) body: its source materials are new objects on every load, so their
# converted copies must not go into the static _converted cache (keys would never repeat; issue #109 session probe).
var _no_material_cache := false

## Issue #109: may a showroom car load its garage (HQ) body? Follows the existing render quality setting
## (SETTINGS / DEVELOPER > RENDER QUALITY): profiles that resolve to HIGH or ULTRA do (desktop AUTO = HIGH); MEDIUM
## and LOW keep the race body, so the Android app (AUTO = MEDIUM, the owner-approved phone default) and phone
## browsers show the race body in the garage unless the player picks HIGH / ULTRA. Measured on desktop GL
## (game/tests/a86_garage_probe.gd): an HQ body costs ~+100 MB of texture memory and ~3 s to load the first time,
## the race body ~+40 MB and ~0.8 s. Legacy shadow options and LAB trials count as AUTO. The race always uses the race body.
static func showroom_hq_allowed(where: String = "") -> bool:
    var option: int = DEV_SETTINGS.render_quality()
    var profile: int = RENDER_QUALITY.Profile.AUTO
    if option >= DEV_SETTINGS.RENDER_PROFILE_BASE and option < DEV_SETTINGS.RENDER_LAB_BASE:
        profile = option - DEV_SETTINGS.RENDER_PROFILE_BASE
    var resolved: int = RENDER_QUALITY.auto_profile(where) if profile == RENDER_QUALITY.Profile.AUTO else profile
    return resolved >= RENDER_QUALITY.Profile.HIGH
## Per-axle tyre radius (stagger) and the requested v2 fitment per axle.
var wheel_radius_front: float = 0.29
var wheel_radius_rear: float = 0.29
var wheel_fitment: Dictionary = {}
## Visual steering hardware (res://cars/steering_kits.json): the wheels' visible lock and the camber the
## steering axis adds to the outside wheel. STANDARD = the lock the drive model reports, no extra camber.
## Cosmetic only: the drive model, its lock and the saves are untouched.
const STEERING_KITS_PATH := "res://cars/steering_kits.json"
const DEFAULT_STEERING_KIT := "standard"
static var _steering_kits: Dictionary = {}
var steering_kit: Dictionary = {}
var steering_kit_id: String = DEFAULT_STEERING_KIT
## Player stance (car_stance.gd): camber / spacers per axle. The hubs it moves, in mount order.
var _stance_hubs: Array[Node3D] = []
var stance: Dictionary = {}
## Issue #109: lamp preset of a tagged car (profile model.lamps; see car_lamps.gd).
var lamp_spec: Dictionary = {}
## Pop-up headlamps (KITSUNE): the GLB's Popup_<L|R>_hinge nodes turn about
## their local X axis by open_deg; 0 closed ... 1 open. Visual only (no physics,
## no network state: remote cars follow their own lamp bit).
var popup_open: float = 0.0
var _popup_hinges: Array[Node3D] = []
var _popup_rest: Array[Basis] = []
var _popup_open_rad: float = deg_to_rad(78.0)
var _popup_seconds: float = 0.45
## car_lamps.gd controller of this car (set by it), told about pop-ups / reverse.
var lamp_controller: RefCounted = null

func setup(car_variant: String, car_profile: Dictionary, choice: Dictionary) -> NitroGlbCar:
    variant = car_variant
    profile = car_profile
    cosmetic = choice
    return self

func _ready() -> void:
    var model: Dictionary = profile.get("model",{})
    wheel_radius = float(model.get("wheel_radius_m",0.29))
    wheel_radius_front = float(model.get("wheel_radius_front_m",wheel_radius))
    wheel_radius_rear = float(model.get("wheel_radius_rear_m",wheel_radius))
    wheel_fitment = model.get("wheel_fitment",{})
    variant_slot = int(model.get("variant_slot",0))
    paint_material = ShaderMaterial.new()
    paint_material.shader = PAINT_SHADER
    paint_material.set_shader_parameter("variant_slot",float(variant_slot))
    paint_material.set_shader_parameter("studio",Color(0.97,0.97,1.0))
    paint_material.set_shader_parameter("floor_tint",Color(0.11,0.11,0.13))
    apply_paint(cosmetic)
    # Issue #109: a showroom (garage) car may use its high-detail body GLB.
    var glb_path := str(model.get("glb",""))
    var hq_path := str(model.get("glb_showroom",""))
    if showroom and hq_path != "" and showroom_hq_allowed() and ResourceLoader.exists(hq_path):
        glb_path = hq_path
    loaded_glb = glb_path
    # HQ bodies are not kept in the static scene cache: their 4096 px textures are freed with the car
    # (switching cars in the garage otherwise kept every HQ body's textures for the rest of the session).
    body = (_scene(glb_path) if glb_path != hq_path else load(glb_path) as PackedScene).instantiate() as Node3D
    body.name = "Factory body"
    add_child(body)
    _no_material_cache = glb_path == hq_path
    _convert_materials(body)
    _no_material_cache = false
    lamp_spec = model.get("lamps",{})
    _find_popups(model.get("popups",{}))
    _install_body_shadow(model)
    _mount_wheels(model)
    _make_shadow(model)

func _install_body_shadow(model: Dictionary) -> void:
    var path := str(model.get("glb", ""))
    var variants: Dictionary = BODY_SHADOWS.get(path, {})
    if not variants.has(variant_slot):
        return
    var body_name := "RYU32_Body" if path == RYU_BODY else "Lada_2106_Body"
    var source := body.find_child(body_name, true, false) as MeshInstance3D
    if source == null or not source.mesh is ArrayMesh or source.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
        return
    var depth_mesh := load(variants[variant_slot]) as ArrayMesh
    if depth_mesh == null:
        return
    var proxy := MeshInstance3D.new()
    # The factory vertex shaders mask variants, so GLES3 bypasses ArrayMesh.shadow_mesh.
    proxy.name = "Body shadow"
    proxy.mesh = depth_mesh
    for i in depth_mesh.get_surface_count():
        var index := (source.mesh as ArrayMesh).surface_find_by_name(depth_mesh.surface_get_name(i))
        if index == -1:
            proxy.free()
            return
        proxy.set_surface_override_material(i, source.get_active_material(index))
    proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    source.add_child(proxy, false, Node.INTERNAL_MODE_BACK)
    source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _scene(path: String) -> PackedScene:
    if not _scenes.has(path):
        _scenes[path] = load(path)
    return _scenes[path]

## Paint colour/finish only: the mesh and every other material stay.
func apply_paint(choice: Dictionary) -> void:
    cosmetic = choice
    var p: Dictionary = COSMETICS.paint_params(choice)
    for key in p.keys():
        paint_material.set_shader_parameter(key,p[key])
    # Livery texture (e.g. RYU-32 LIVERY look); CLEAN = none.
    var livery: String = str(choice.get("livery_texture",""))
    if livery != "" and ResourceLoader.exists(livery):
        paint_material.set_shader_parameter("livery_tex",load(livery))
        paint_material.set_shader_parameter("livery_on",1.0)
    else:
        paint_material.set_shader_parameter("livery_on",0.0)
    # Per-variant paint shading from a car model file (e.g. Lada pearl white).
    var extra: Variant = choice.get("paint_shader",{})
    if extra is Dictionary:
        for key in (extra as Dictionary).keys():
            var val: Variant = extra[key]
            if val is String and Color.html_is_valid(val):
                val = Color.html(val)
            paint_material.set_shader_parameter(key,val)

## Swap the wheel asset on all four hubs (cosmetic only).
func apply_wheels(choice: Dictionary) -> void:
    cosmetic = choice
    for mount in wheel_mounts:
        for holder in [mount, mount.get_meta("caliper_mount",null)]:
            if holder == null:
                continue
            for child in (holder as Node).get_children():
                (holder as Node).remove_child(child)
                child.queue_free()
        _attach_wheel(mount)

func _convert_materials(node: Node) -> void:
    if node is MeshInstance3D:
        var mi := node as MeshInstance3D
        for i in range(mi.mesh.get_surface_count()):
            var src: Material = mi.get_active_material(i)
            mi.set_surface_override_material(i,_material_for(src))
    for child in node.get_children():
        _convert_materials(child)

func _material_for(src: Material) -> Material:
    if src == null:
        return null
    var name: String = src.resource_name
    if name.begins_with("NW_Paint"):
        return paint_material
    if name.begins_with("NW_Wheel"):
        return car_wheel_material()
    if name.begins_with("NW_Body") and src is BaseMaterial3D:
        return _body_material(src as BaseMaterial3D)
    var key: String = "%d:%d" % [src.get_instance_id(),variant_slot]
    if _converted.has(key):
        return _converted[key]
    var out: Material = src
    if name.begins_with("NW_Glass"):
        var glass := ShaderMaterial.new()
        glass.shader = GLASS_SHADER
        glass.set_shader_parameter("variant_slot",float(variant_slot))
        out = glass
    elif name.begins_with("NW_Atlas") and src is BaseMaterial3D:
        var std := src as BaseMaterial3D
        var atlas := ShaderMaterial.new()
        atlas.shader = ATLAS_SHADER
        atlas.set_shader_parameter("albedo_tex",std.albedo_texture)
        atlas.set_shader_parameter("orm_tex",std.roughness_texture if std.roughness_texture != null else std.metallic_texture)
        atlas.set_shader_parameter("emission_tex",std.emission_texture)
        atlas.set_shader_parameter("variant_slot",float(variant_slot))
        out = atlas
    if not _no_material_cache:
        _converted[key] = out
    return out

## The paint material switches to the textured body shader (same paint uniforms) and takes
## the GLB's baked albedo + mask (glTF base colour / emissive textures).
func _body_material(std: BaseMaterial3D) -> ShaderMaterial:
    if paint_material.shader != BODY_SHADER:
        paint_material.shader = BODY_SHADER
        paint_material.set_shader_parameter("variant_slot",float(variant_slot))
        paint_material.set_shader_parameter("studio",Color(0.97,0.97,1.0))
        paint_material.set_shader_parameter("floor_tint",Color(0.11,0.11,0.13))
        apply_paint(cosmetic)
    paint_material.set_shader_parameter("albedo_tex",std.albedo_texture)
    paint_material.set_shader_parameter("mask_tex",std.emission_texture)
    paint_material.set_shader_parameter("mask_tag_tex",std.emission_texture)
    return paint_material

## The kit table (id -> {name, visual_gain, max_deg, caster_deg, ...}), loaded once.
static func steering_kits() -> Dictionary:
    if _steering_kits.is_empty():
        var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(STEERING_KITS_PATH))
        _steering_kits = (raw.get("kits",{}) as Dictionary) if raw is Dictionary else {}
    return _steering_kits

## Fits a steering kit by id (unknown id -> STANDARD). Takes effect on the next set_motion().
func set_steering_kit(id: String) -> void:
    var kits: Dictionary = steering_kits()
    steering_kit_id = id if kits.has(id) else DEFAULT_STEERING_KIT
    steering_kit = kits.get(steering_kit_id,{})

func _mount_wheels(model: Dictionary) -> void:
    var camber: Dictionary = model.get("camber_deg",{})
    var out_m: Dictionary = model.get("wheel_out_m",{})
    if steering_kit.is_empty():
        set_steering_kit(steering_kit_id)
    for wheel_name in WHEEL_NODES:
        var hub: Node3D = body.find_child(wheel_name,true,false) as Node3D
        if hub == null:
            push_error("Factory car %s has no %s" % [variant,wheel_name])
            continue
        var front: bool = wheel_name.substr(6,1) == "F"
        var left: bool = wheel_name.ends_with("L")
        var steer := Node3D.new()
        steer.name = "Steer pivot" if front else "Rear hub"
        # Wheels out of the arches (owner brief 2026-12-09): the hub empties sit on the body's lateral axis, so
        # +X is outwards on the right and inwards on the left. Visual only.
        steer.position.x = float(out_m.get("front" if front else "rear",0.0))*(-1.0 if left else 1.0)
        hub.add_child(steer)
        _stance_hubs.append(steer)
        steer.set_meta("front",front)
        steer.set_meta("base_out",float(out_m.get("front" if front else "rear",0.0)))
        if front:
            front_wheels.append(steer)
        var tilt := Node3D.new()
        tilt.name = "Camber"
        var deg: float = float(camber.get("front" if front else "rear",0.0))
        # Negative camber: the top of the tyre leans in towards the car.
        tilt.rotation.z = deg_to_rad(-deg)*(-1.0 if left else 1.0)
        steer.set_meta("camber_node",tilt)
        steer.set_meta("camber_rad",tilt.rotation.z)
        steer.set_meta("side",-1.0 if left else 1.0)
        steer.add_child(tilt)
        var roll := Node3D.new()
        roll.name = "Rolling wheel"
        tilt.add_child(roll)
        # Non-rotating brake parts (v2 calipers) hang on the steering upright.
        var brake := Node3D.new()
        brake.name = "Brake caliper"
        tilt.add_child(brake)
        rolling_wheels.append(roll)
        roll.set_meta("left",left)
        roll.set_meta("front",front)
        roll.set_meta("radius",wheel_radius_front if front else wheel_radius_rear)
        roll.set_meta("caliper_mount",brake)
        wheel_mounts.append(roll)
        _attach_wheel(roll)
    if not stance.is_empty():
        apply_stance(stance)          # the player's stance was set before the wheels were mounted

## The player's stance (camber in degrees and spacer thickness in mm per axle + the steering kit). The
## camber leans the top of the tyre in, a spacer pushes the wheel out; both are drawn live. Camber and
## spacers are looks; the steering kit also widens the physical lock in car_catalog.configure_model.
func apply_stance(wanted: Dictionary) -> void:
    stance = wanted.duplicate()
    if wanted.has("steering_kit"):
        set_steering_kit(str(wanted["steering_kit"]))
    for steer in _stance_hubs:
        var key: String = "front" if bool(steer.get_meta("front")) else "rear"
        var side: float = float(steer.get_meta("side"))
        var deg: float = float(wanted.get("camber_"+key,0.0))
        var spacer_m: float = float(wanted.get("spacer_mm_"+key,0.0))*0.001
        steer.position.x = (float(steer.get_meta("base_out"))+spacer_m)*side
        var rad: float = deg_to_rad(-deg)*side
        steer.set_meta("camber_rad",rad)
        (steer.get_meta("camber_node") as Node3D).rotation.z = rad
    _update_wheel_paint()

## World position of an axle's wheel (left side) for the garage camera: the Rolling wheel node.
func wheel_node(front: bool, left: bool = true) -> Node3D:
    for roll in rolling_wheels:
        if bool(roll.get_meta("front")) == front and bool(roll.get_meta("left")) == left:
            return roll
    return null

func _attach_wheel(roll: Node3D) -> void:
    var left: bool = bool(roll.get_meta("left",false))
    var wheel := _wheel_instance(left,bool(roll.get_meta("front",true)))
    roll.add_child(wheel)
    var brake: Node3D = roll.get_meta("caliper_mount",null)
    if brake != null:
        _install_calipers(wheel,brake,left)
        _apply_wheel_lods(brake)
    _apply_wheel_lods(wheel)

func _wheel_instance(left: bool, front: bool = true) -> Node3D:
    var id := str(cosmetic.get("wheel_asset_id",""))
    var info: Dictionary = COSMETICS.wheels().get(id,{})
    var radius: float = wheel_radius_front if front else wheel_radius_rear
    var file: String = str(info.get("file",""))
    var tyre_r: float = float(info.get("tyre_radius_m",radius))
    var fits: Dictionary = info.get("fitments",{})
    if not fits.is_empty():
        var key := wheel_fitment_key(info,str(wheel_fitment.get("front" if front else "rear","")),radius)
        file = str(fits[key].get("file",file))
        tyre_r = float(fits[key].get("tyre_radius_m",tyre_r))
    var path: String = "res://assets/cars/wheels/"+file
    var wheel: Node3D = _scene(path).instantiate() as Node3D
    _update_wheel_paint()
    wheel.name = "Wheel "+id
    wheel.scale = Vector3.ONE*(radius/tyre_r)
    if left:
        wheel.rotation.y = PI   # outer face (+X in the asset) points left
    _convert_materials(wheel)
    return wheel

## v2 wheels: the car's own fitment for that axle when the design has it,
## otherwise the fitment whose tyre radius is closest (then uniformly scaled).
static func wheel_fitment_key(info: Dictionary, wanted: String, radius: float) -> String:
    var fits: Dictionary = info.get("fitments",{})
    if fits.has(wanted):
        return wanted
    var best := str(info.get("default_fitment",""))
    var best_err := INF
    for key in fits.keys():
        var err := absf(float((fits[key] as Dictionary).get("tyre_radius_m",0.0))-radius)
        if err < best_err-1e-6:
            best_err = err
            best = str(key)
    return best

## Moves the side's caliper meshes from the wheel scene to the non-rolling
## mount (same scale, no rotation: the left caliper is mirrored geometry).
func _install_calipers(wheel: Node3D, mount: Node3D, left: bool) -> void:
    var keep := "Caliper_L_" if left else "Caliper_R_"
    for child in wheel.get_children():
        if not str(child.name).begins_with("Caliper_"):
            continue
        wheel.remove_child(child)
        if str(child.name).begins_with(keep):
            var n3 := child as Node3D
            n3.transform = Transform3D(Basis.from_scale(wheel.scale),Vector3.ZERO)
            mount.add_child(n3)
        else:
            child.free()

## v2 wheel LODs by camera distance (HQ only in the showroom).
func _apply_wheel_lods(node: Node) -> void:
    if node is MeshInstance3D:
        var mi := node as MeshInstance3D
        var nm := str(mi.name)
        var lod := nm.substr(nm.rfind("_")+1) if nm.begins_with("Wheel_") or nm.begins_with("Caliper_") else ""
        if lod in ["HQ","LOD0","LOD1","LOD2"]:
            var d0: float = WHEEL_LOD_END[0]*wheel_lod_scale
            var d1: float = WHEEL_LOD_END[1]*wheel_lod_scale
            mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
            mi.visibility_range_begin_margin = WHEEL_LOD_MARGIN
            mi.visibility_range_end_margin = WHEEL_LOD_MARGIN
            mi.visible = (lod == "HQ") == showroom
            mi.visibility_range_begin = 0.0
            mi.visibility_range_end = 0.0
            if not showroom:
                match lod:
                    "LOD0":
                        mi.visibility_range_end = d0
                    "LOD1":
                        mi.visibility_range_begin = d0
                        mi.visibility_range_end = d1
                    "LOD2":
                        mi.visibility_range_begin = d1
    for child in node.get_children():
        _apply_wheel_lods(child)

func car_wheel_material() -> ShaderMaterial:
    if _car_wheel_material == null:
        _car_wheel_material = wheel_material().duplicate() as ShaderMaterial
        _update_wheel_paint()
    return _car_wheel_material

## Wheel colour editor: re-tint the painted texels of the current design (stance "wheel_color"), or leave the
## design's own colours. Only v2 wheels carry a paint colour; others stay as they are.
func _update_wheel_paint() -> void:
    if _car_wheel_material == null:
        return
    var info: Dictionary = COSMETICS.wheels().get(str(cosmetic.get("wheel_asset_id","")),{})
    var color: String = str(stance.get("wheel_color",""))
    var ref: String = str(info.get("paint_ref",""))
    var on: bool = color != "" and ref != ""
    _car_wheel_material.set_shader_parameter("paint_on",1.0 if on else 0.0)
    if on:
        _car_wheel_material.set_shader_parameter("paint_mask",load(WHEEL_PAINT_MASK))
        _car_wheel_material.set_shader_parameter("paint_tint",Color.html(color))
        _car_wheel_material.set_shader_parameter("paint_ref",Color.html(ref))

## The shared NW_Wheel material (nitro_wheel.gdshader + the v2 texture set).
static func wheel_material() -> ShaderMaterial:
    if _wheel_material == null:
        _wheel_material = ShaderMaterial.new()
        _wheel_material.shader = WHEEL_SHADER
        for key in ["albedo","orm","normal"]:
            _wheel_material.set_shader_parameter(key+"_tex",load(WHEEL_TEXTURE % key))
    return _wheel_material

func _make_shadow(model: Dictionary) -> void:
    shadow = MeshInstance3D.new()
    shadow.name = "Soft contact shadow"
    var plane := PlaneMesh.new()
    var size: Array = model.get("shadow_size_m",[2.5,5.4])
    plane.size = Vector2(float(size[0]),float(size[1]))
    shadow.mesh = plane
    var mat := ShaderMaterial.new()
    mat.shader = SHADOW_SHADER
    mat.set_shader_parameter("core",Vector2(0.30,0.37))
    mat.set_shader_parameter("softness",0.13)
    mat.set_shader_parameter("corner",0.12)
    mat.set_shader_parameter("opacity",0.72)
    shadow.material_override = mat
    shadow.position = Vector3(0.0,shadow_height,0.0)
    shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(shadow)

func _find_popups(spec: Dictionary) -> void:
    _popup_open_rad = deg_to_rad(float(spec.get("open_deg",78.0)))
    _popup_seconds = maxf(0.05,float(spec.get("seconds",0.45)))
    for side in ["L","R"]:
        var hinge := body.find_child("Popup_%s_hinge" % side,true,false) as Node3D
        if hinge != null:
            _popup_hinges.append(hinge)
            _popup_rest.append(hinge.basis)

func has_popups() -> bool:
    return not _popup_hinges.is_empty()

## Turns the pop-ups to a fraction (0 closed, 1 open) at once (tests, garage).
func set_popups(fraction: float) -> void:
    popup_open = clampf(fraction,0.0,1.0)
    # ease in-out like an electric motor with a crank linkage
    var eased := popup_open*popup_open*(3.0-2.0*popup_open)
    for i in _popup_hinges.size():
        _popup_hinges[i].basis = _popup_rest[i]*Basis(Vector3.RIGHT,_popup_open_rad*eased)
    if lamp_controller != null:
        lamp_controller.call("set_popup_open",popup_open)

func _update_lamp_mechanics(speed_mps: float, dt: float) -> void:
    if lamp_controller == null:
        return
    if not _popup_hinges.is_empty():
        var want := 1.0 if bool(lamp_controller.call("headlights_wanted")) else 0.0
        if want != popup_open:
            set_popups(move_toward(popup_open,want,dt/_popup_seconds))
    lamp_controller.call("set_reverse",speed_mps < -0.5)

## The steering angle the wheels show: the drive model's angle times the kit's gain, capped at the kit's lock.
func visual_steer(steer_rad: float) -> float:
    var cap: float = deg_to_rad(float(steering_kit.get("max_deg",90.0)))
    return clampf(steer_rad*float(steering_kit.get("visual_gain",1.0)),-cap,cap)

## Turns the front wheels to a DRAWN angle (what a replay recorded, or visual_steer of the physics angle) and
## leans the outside wheel in by the kit's kingpin camber; straight ahead restores the static camber.
func show_steer(shown: float) -> void:
    var kingpin: float = deg_to_rad(float(steering_kit.get("caster_deg",0.0)))*sin(absf(shown))
    for wheel in front_wheels:
        wheel.rotation.y = -shown
        if wheel.has_meta("camber_node"):
            var side: float = float(wheel.get_meta("side"))
            var outside: bool = shown*side < 0.0
            var base: float = float(wheel.get_meta("camber_rad"))
            (wheel.get_meta("camber_node") as Node3D).rotation.z = base+side*(kingpin if outside else -kingpin)

func set_motion(steer_rad: float, speed_mps: float, dt: float) -> void:
    _update_lamp_mechanics(speed_mps,dt)
    show_steer(visual_steer(steer_rad))
    for roll in rolling_wheels:
        roll.rotation.x -= speed_mps*dt/float(roll.get_meta("radius",wheel_radius))
