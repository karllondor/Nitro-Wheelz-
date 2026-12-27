extends RefCounted
## Light amounts and placements are car-local (-Z is the front).
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const ATLAS_SHADER = preload("res://assets/shaders/nitro_car_atlas.gdshader")
const STOP_HALO_SHADER = preload("res://assets/shaders/rear_stop_halo.gdshader")
const ENERGY := 55.0
const RANGE := 64.8
const ANGLE := 22.0 # Godot's angular radius, not the full cone.
const DOWN_DEGREES := 6.5
const TOE_DEGREES := 9.0
const DISTANCE_ATTENUATION := 0.50
const ANGLE_ATTENUATION := 2.6
const BEAM_COLOR := Color("#fff9f1")
const TAIL_ENERGY := 48.0
const STOP_ENERGY := 86.0
const REAR_RANGE := 2.65
const REAR_ANGLE := 43.0
const REAR_DOWN_DEGREES := 34.0
const REAR_TOE_DEGREES := 8.0
const REAR_COLOR := Color("#ff4355")

enum Mode { AUTO, ON, OFF }
const MODE_LABELS := ["AUTO", "ON", "OFF"]
const POSITION := 1
const BRAKING := 2
const LAN_MASK := POSITION | BRAKING
# Separate profiles for the two Lada fascia variants, RYU and E30.
# Values use the source mesh coordinates before the race visual scale.
const MOUNTS := {
    "red": [Vector3(0.64, 0.54, -2.041), Vector3(0.59, 0.536, 2.038)],
    "white": [Vector3(0.595, 0.553, -2.043), Vector3(0.578, 0.549, 2.038)],
    "blue": [Vector3(0.66, 0.57, -2.18), Vector3(0.515, 0.663, 2.193)],
    "e30": [Vector3(0.65, 0.46, -2.156), Vector3(0.492, 0.647, 2.089)],
    "flame": [Vector3(0.61, 0.592, -1.949), Vector3(0.62, 0.631, 2.134)]
}
const REVERSE_MOUNTS := {
    "red": Vector3(0.34, 0.536, 2.047),
    "white": Vector3(0.34, 0.549, 2.047),
    "blue": Vector3(0.31, 0.663, 2.202),
    "e30": Vector3(0.29, 0.647, 2.098),
    "flame": Vector3(0.39, 0.631, 2.154)
}
var mode := Mode.AUTO
var bits := 0
var spots: Array[SpotLight3D] = []
var rear_spots: Array[SpotLight3D] = []
var _rear_spill_enabled := true
var _reversing := false
var _atlas: Array[ShaderMaterial] = []
var _legacy_front: ShaderMaterial
var _legacy_rear: ShaderMaterial
var _legacy_reverse: ShaderMaterial
var _fallback_rear: StandardMaterial3D
var _front_lenses: Array[MeshInstance3D] = []
var _rear_lenses: Array[MeshInstance3D] = []
var _reverse_lenses: Array[MeshInstance3D] = []
var _stop_halos: Array[MeshInstance3D] = []
var _stop_halo_material: ShaderMaterial
var _paint: ShaderMaterial
var _reflection := 1.0
## Issue #109: cars whose profile has a model.lamps block (A86 KITSUNE / KAIJU)
## light their lamps by the tags in the body mask / procedural parts' atlas,
## and own their preset (colours, mounts); pop-up cars light the main beams only
## once the pop-ups are open (NitroGlbCar animates them, see set_popup_open).
var _tags := {}
var _popups := false
var _popup_open := 1.0
var _popup_car: NitroGlbCar

func setup(car: Node3D, variant: String) -> void:
    var profile: Array = MOUNTS.get(variant, MOUNTS.red)
    var mount: Vector3 = profile[0]
    var tail: Vector3 = profile[1]
    var reverse_mount: Vector3 = REVERSE_MOUNTS.get(variant, REVERSE_MOUNTS.red)
    if car is NitroGlbCar and not (car as NitroGlbCar).lamp_spec.is_empty():
        _tags = (car as NitroGlbCar).lamp_spec
        mount = _vec3(_tags.get("beam_mount", [0.6, 0.6, -2.0]))
        tail = _vec3(_tags.get("tail_mount", [0.5, 0.7, 2.0]))
        _popups = (car as NitroGlbCar).has_popups()
        _popup_open = (car as NitroGlbCar).popup_open if _popups else 1.0
        _popup_car = car as NitroGlbCar if _popups else null
        (car as NitroGlbCar).lamp_controller = self
    if car is NitroGlbCar:
        _paint = car.paint_material
        _bind_atlas(car.body, mount, tail)
        # textured bodies (nitro_car_body.gdshader): the paint material carries the body lamps
        if not _tags.is_empty() and _paint.shader == NitroGlbCar.BODY_SHADER:
            _tag_colours(_paint)
            _atlas.append(_paint)
        if variant == "flame" or _atlas.is_empty():
            _make_fallback(car, mount, tail, variant == "flame")
    else:
        # Procedural cars already have separately batched glass lenses.
        _legacy_front = car.materials.get("lamp")
        _legacy_rear = car.materials.get("tail")
        if variant == "red":
            _legacy_reverse = car.materials.get("reverse")
        elif variant == "white":
            reverse_mount = Vector3(0.29, 0.76, 2.057)
        mount = Vector3(0.60, 0.55, -2.20) if variant == "blue" else Vector3(0.61, 0.55, -2.04)
        if car is NitroCoupeLowPoly:
            tail = Vector3(0.45, 0.73, 2.21)
        else:
            tail = Vector3(0.45 if variant == "white" else 0.55, 0.76, 2.036)
    # Tagged A86 bodies already contain their own reverse lenses. The generic
    # legacy boxes would add duplicate white lamps at unrelated Lada mounts.
    if _legacy_reverse == null and _tags.is_empty():
        var white := _lens_material(Color("#fffaf2"))
        var surface := BoxMesh.new()
        surface.size = Vector3(0.105, 0.055, 0.018)
        for side in [-1.0, 1.0]:
            var at := Vector3(side * reverse_mount.x, reverse_mount.y, reverse_mount.z)
            _reverse_lenses.append(_lamp_mesh(car, "Reverse lamp lens", at, white, surface))
    _stop_halo_material = ShaderMaterial.new()
    _stop_halo_material.shader = STOP_HALO_SHADER
    var halo := QuadMesh.new()
    halo.size = Vector2(0.76, 0.48)
    for side in [-1.0, 1.0]:
        var light := SpotLight3D.new()
        light.name = "Left headlight beam" if side < 0.0 else "Right headlight beam"
        light.position = Vector3(side * mount.x, mount.y, mount.z - 0.025)
        light.rotation_degrees = Vector3(-DOWN_DEGREES, -side * TOE_DEGREES, 0)
        light.light_color = _colour("main_rgb", BEAM_COLOR)
        light.light_energy = ENERGY
        light.light_specular = 0.18
        light.spot_range = RANGE
        light.spot_angle = ANGLE
        light.spot_attenuation = DISTANCE_ATTENUATION
        light.spot_angle_attenuation = ANGLE_ATTENUATION
        light.shadow_enabled = false
        light.visible = false
        car.add_child(light)
        spots.append(light)
    # Separate pools start below the lenses and overlap farther behind the car.
    for side in [-1.0, 1.0]:
        var spill := SpotLight3D.new()
        spill.name = "Left rear lamp spill" if side < 0.0 else "Right rear lamp spill"
        spill.position = Vector3(side * tail.x, tail.y, tail.z + 0.12)
        spill.light_specular = 0.0
        spill.spot_range = REAR_RANGE
        spill.spot_attenuation = 0.92
        spill.shadow_enabled = false
        spill.visible = false
        car.add_child(spill)
        rear_spots.append(spill)
        var at := Vector3(side * tail.x, tail.y, tail.z + 0.05)
        _stop_halos.append(_lamp_mesh(car, "STOP lens halo", at, _stop_halo_material, halo))
    _apply()

func _bind_atlas(body: Node3D, front: Vector3, rear: Vector3) -> void:
    var copies := {}
    for node in body.find_children("*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        if mesh.mesh == null:
            continue
        for index in mesh.mesh.get_surface_count():
            var original := mesh.get_active_material(index) as ShaderMaterial
            if original == null or original.shader != ATLAS_SHADER or original.get_shader_parameter("emission_tex") == null:
                continue
            if not copies.has(original):
                var mat := original.duplicate() as ShaderMaterial
                mat.set_shader_parameter("road_lamp_limits", Vector2(front.z + 0.19, rear.z - 0.18))
                mat.set_shader_parameter("road_lights_enabled", true)
                if not _tags.is_empty():
                    _tag_colours(mat)
                copies[original] = mat
                _atlas.append(mat)
            mesh.set_surface_override_material(index, copies[original])

func _make_fallback(car: Node3D, front: Vector3, rear: Vector3, flame: bool) -> void:
    var warm := _lens_material(Color("#fff2d8"))
    _fallback_rear = _lens_material(Color("#ff1b30"))
    var surface := BoxMesh.new()
    surface.size = Vector3(0.19, 0.075, 0.020)
    var front_surface := surface
    if flame:
        front_surface = BoxMesh.new()
        front_surface.size = Vector3(0.14, 0.045, 0.020)
    for side in [-1.0, 1.0]:
        var lens := _lamp_mesh(car, "Front lamp lens", Vector3(front.x * side, front.y, front.z - 0.012), warm, front_surface)
        if flame:
            lens.rotation_degrees.y = -side * 26.0
        _front_lenses.append(lens)
        _rear_lenses.append(_lamp_mesh(car, "Rear lamp lens", Vector3(rear.x * side, rear.y, rear.z + 0.012), _fallback_rear, surface))

static func _lens_material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    return mat

static func _lamp_mesh(car: Node3D, label: String, at: Vector3, material: Material, surface: Mesh) -> MeshInstance3D:
    var lens := MeshInstance3D.new()
    lens.name = label
    lens.mesh = surface
    lens.material_override = material
    lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    lens.position = at
    car.add_child(lens)
    return lens

func _tag_colours(mat: ShaderMaterial) -> void:
    mat.set_shader_parameter("lamp_tags", true)
    for key in ["main", "fog", "tail", "indicator", "reverse"]:
        if _tags.has(key + "_rgb"):
            mat.set_shader_parameter("lamp_%s_rgb" % key, _colour(key + "_rgb", Color.WHITE))

static func _vec3(v: Variant) -> Vector3:
    var a: Array = v if v is Array else [0.0, 0.0, 0.0]
    return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _colour(key: String, fallback: Color) -> Color:
    var a: Variant = _tags.get(key, null)
    if a is Array and (a as Array).size() >= 3:
        return Color(float(a[0]), float(a[1]), float(a[2]))
    return fallback

## True when the headlights are wanted (pop-up cars raise their pop-ups for it).
func headlights_wanted() -> bool:
    return (bits & POSITION) != 0

## Pop-up cars: 0 closed ... 1 open (NitroGlbCar, every frame while moving).
func set_popup_open(fraction: float) -> void:
    fraction = clampf(fraction, 0.0, 1.0)
    if is_equal_approx(fraction, _popup_open):
        return
    _popup_open = fraction
    _apply()

## Reverse lamps of tagged cars (NitroGlbCar: rolling backwards).
func set_reverse(on: bool) -> void:
    _set_state(bits, on)

## Pass the drivetrain's resolved reverse state after the physics step.
## The return value reports whether the position/headlight state changed.
func set_local(preset: int, brake: bool, handbrake: bool, reversing := false) -> bool:
    var on := mode == Mode.ON or (mode == Mode.AUTO and TIME.requires_headlights(preset))
    return _set_state((POSITION if on else 0) | (BRAKING if brake or handbrake else 0), reversing)

## Legacy callers pass only the bit mask and clear reverse (reset/lost peer).
## The remote view may additionally supply its signed-motion reverse state.
func set_remote(state: int, reversing := false) -> bool:
    return _set_state(state, reversing)

## Snapshot after the physics update. Reverse is independent of the LAN mask.
func get_replay_state() -> Dictionary:
    return {"lamp_bits": bits, "reverse": _reversing, "popup_open": _popup_open}

## Apply a recorded visual state without sampling inputs, mode or the environment.
func set_replay_state(lamp_bits: int, reversing := false, popup_fraction: float = -1.0) -> bool:
    var changed := _set_state(lamp_bits, reversing)
    # Seeking restores the physical lids as well as their beam gate, without
    # advancing vehicle mechanics or changing recorded lamp bits.
    if _popups and popup_fraction >= 0.0 and is_instance_valid(_popup_car):
        _popup_car.set_popups(popup_fraction)
    return changed

func set_rear_spill_enabled(enabled: bool) -> void:
    _rear_spill_enabled = enabled
    _apply_rear_spill()

func _set_state(state: int, reversing: bool) -> bool:
    state &= LAN_MASK
    if state == bits and reversing == _reversing:
        return false
    var previous := bits
    bits = state
    _reversing = reversing
    _apply()
    return (previous & POSITION) != (bits & POSITION)

func set_reflection(value: float) -> void:
    if is_equal_approx(value, _reflection):
        return
    _reflection = value
    if _paint != null:
        _paint.set_shader_parameter("road_reflection", value)
    for material in _atlas:
        material.set_shader_parameter("road_reflection", value)
    _apply()

func _apply() -> void:
    var driving := (bits & POSITION) != 0
    var braking := (bits & BRAKING) != 0
    var night := _night_mix()
    var rear := lerpf(1.18, 2.0, night) if braking else (lerpf(0.52, 1.18, night) if driving else 0.0)
    # Pop-up beams only light once the lids stand open (never through a closed cover).
    var beams := driving and (not _popups or _popup_open >= 0.97)
    for light in spots:
        light.visible = beams
    for material in _atlas:
        material.set_shader_parameter("road_lamp_levels", Vector2(3.2 if driving else 0.0, rear))
        if not _tags.is_empty():
            var main := (1.0 if beams else 0.0) if _popups else (1.0 if driving else 0.0)
            material.set_shader_parameter("lamp_tag_levels", Vector4(main, 1.0 if driving else 0.0, rear, 0.0))
            material.set_shader_parameter("lamp_reverse_level", 1.0 if _reversing else 0.0)
    if _legacy_front != null:
        _legacy_front.set_shader_parameter("road_lamp_emission", Color("#fff4dc") * (0.9 if driving else 0.0))
    if _legacy_rear != null:
        _legacy_rear.set_shader_parameter("road_lamp_emission", Color("#ff2034") * (rear * 1.15))
    if _legacy_reverse != null:
        _legacy_reverse.set_shader_parameter("road_lamp_emission", Color("#fffaf2") * (1.0 if _reversing else 0.0))
    if _fallback_rear != null:
        var day_color := Color("#ff2e40") if braking else Color("#ae1825")
        var night_color := Color("#ff5966") if braking else Color("#ff2e40")
        _fallback_rear.albedo_color = day_color.lerp(night_color, night)
    for lens in _rear_lenses:
        lens.visible = rear > 0.0
    for lens in _front_lenses:
        lens.visible = beams
    for lens in _reverse_lenses:
        lens.visible = _reversing
    for halo in _stop_halos:
        halo.visible = braking and night > 0.0
    if _stop_halo_material != null:
        _stop_halo_material.set_shader_parameter("strength", 0.75 * night)
    _apply_rear_spill()

func _night_mix() -> float:
    return 1.0 - smoothstep(0.31, 0.78, _reflection)

func _apply_rear_spill() -> void:
    # Race, LAN and replay already pass the scene's reflection level per preset.
    # Keep the stronger pavement glow for low ambient light.
    var night := _night_mix()
    var braking := (bits & BRAKING) != 0
    var energy := lerpf(16.0, STOP_ENERGY, night) if braking else lerpf(4.8, TAIL_ENERGY, night)
    var down := lerpf(47.0, REAR_DOWN_DEGREES, night)
    var toe := lerpf(12.0, REAR_TOE_DEGREES, night)
    var angle := lerpf(33.0, REAR_ANGLE, night)
    var color := Color("#ff3448").lerp(REAR_COLOR, night)
    var visible := _rear_spill_enabled and bits != 0
    for i in rear_spots.size():
        var spill := rear_spots[i]
        var side := -1.0 if i == 0 else 1.0
        spill.rotation_degrees = Vector3(-down, 180.0 + side * toe, 0.0)
        spill.spot_angle = angle
        spill.light_color = color
        spill.visible = visible
        spill.light_energy = energy
