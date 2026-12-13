extends Node3D
## Isolated QA70 visual comparison. This scene does not run gameplay physics.
## All changes are local to this scene; no production setting or save is written.

const FIXTURE = preload("res://labs/visual_recovery/snow_fixture.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const COSMETICS = preload("res://scripts/vehicles/car_cosmetics.gd")
const BODY_LIT_PATH := "res://labs/visual_recovery/car_body_lit.gdshader"
const CAR_ID := "a86_kaiju"

var fixture: Node3D
var car: Node3D
var camera: Camera3D
var environment: Environment
var sun: DirectionalLight3D
var sky_material: ProceduralSkyMaterial
var original_body: ShaderMaterial
var lit_body: ShaderMaterial
var status: Label
var controls: CanvasLayer
var volume_enabled := false
var lit_enabled := false
var golden := true
var camera_index := 0
var native_rendering := false
var _materials_to_switch: Array[Dictionary] = []

func _ready() -> void:
    native_rendering = DisplayServer.get_name() != "headless"
    _make_environment()
    fixture = FIXTURE.new()
    add_child(fixture)
    fixture.build()
    if native_rendering:
        fixture.refresh_atlas()
    _make_car()
    _make_camera()
    _make_controls()
    set_daylight(false)
    set_mode(false, false)

func _make_environment() -> void:
    environment = Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    sky_material = ProceduralSkyMaterial.new()
    sky.sky_material = sky_material
    sky.radiance_size = Sky.RADIANCE_SIZE_256
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    # Linear output is deliberate: no assumed HDR/SSAO/SSR availability in GL.
    environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    var world_environment := WorldEnvironment.new()
    world_environment.environment = environment
    add_child(world_environment)
    sun = DirectionalLight3D.new()
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance = 32.0
    sun.shadow_bias = 0.025
    sun.shadow_normal_bias = 0.35
    add_child(sun)
    # Neutral surrounding snow is a framing aid. It has no deformation state.
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(300.0, 300.0)
    ground.mesh = plane
    var snow := StandardMaterial3D.new()
    snow.albedo_color = Color(0.86, 0.88, 0.91)
    snow.roughness = 1.0
    ground.material_override = snow
    ground.position.y = -0.01
    add_child(ground)
    # The exposed edge deliberately makes blanket thickness inspectable.
    var base := MeshInstance3D.new()
    var block := BoxMesh.new()
    block.size = Vector3(FIXTURE.SIZE_M, 0.08, FIXTURE.SIZE_M)
    base.mesh = block
    var asphalt := StandardMaterial3D.new()
    asphalt.albedo_color = Color(0.18, 0.19, 0.21)
    asphalt.roughness = 0.95
    base.material_override = asphalt
    base.position.y = FIXTURE.ROAD_Y - 0.045
    add_child(base)

func _make_car() -> void:
    var profile: Dictionary = CARS.profile(CAR_ID)
    var choice: Dictionary = COSMETICS.signature(profile)
    choice["paint_color_hex"] = "#D5D9DC"
    choice["paint_finish"] = "solid"
    car = CARS.make(CAR_ID, choice)
    add_child(car)
    car.transform = fixture.car_pose()
    car.position.y += FIXTURE.ROAD_Y
    car.set_motion(deg_to_rad(FIXTURE.STEER_DEG), 0.0, 1.0 / 60.0)
    original_body = car.paint_material
    lit_body = ShaderMaterial.new()
    lit_body.shader = load(BODY_LIT_PATH)
    for uniform in original_body.shader.get_shader_uniform_list():
        var value: Variant = original_body.get_shader_parameter(uniform.name)
        if value != null:
            lit_body.set_shader_parameter(uniform.name, value)
    for node in car.find_children("*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        if mesh.material_override == original_body:
            _materials_to_switch.append({"mesh": mesh, "surface": -1})
        elif mesh.mesh != null:
            for index in mesh.mesh.get_surface_count():
                if mesh.get_active_material(index) == original_body:
                    _materials_to_switch.append({"mesh": mesh, "surface": index})
    assert(not _materials_to_switch.is_empty(), "The comparison must bind to the actual car body.")

func _make_camera() -> void:
    camera = Camera3D.new()
    camera.fov = 45.0
    camera.near = 0.04
    camera.far = 250.0
    add_child(camera)
    camera.current = true
    set_camera(0)

func set_camera(index: int) -> void:
    camera_index = posmod(index, 3)
    match camera_index:
        0:
            camera.position = Vector3(6.7, 3.3, 8.1)
            camera.look_at(Vector3(0.0, 0.45, -0.8))
        1:
            camera.position = Vector3(3.9, 0.48, 5.5)
            camera.look_at(Vector3(-0.4, 0.13, 0.0))
        2:
            camera.position = car.position + car.basis * Vector3(-4.5, 1.6, -6.0)
            camera.look_at(car.position + Vector3.UP * 0.65)
    _update_status()

func set_daylight(enabled: bool) -> void:
    golden = not enabled
    if golden:
        sky_material.sky_top_color = Color("#4a6d9c")
        sky_material.sky_horizon_color = Color("#f0b997")
        sky_material.ground_bottom_color = Color("#6c83a2")
        sky_material.ground_horizon_color = Color("#e9d8c6")
        environment.ambient_light_color = Color("#86a7d7")
        environment.ambient_light_energy = 0.58
        sun.light_color = Color("#ffd3a5")
        sun.light_energy = 0.92
        sun.rotation_degrees = Vector3(-22.0, -54.0, 0.0)
    else:
        sky_material.sky_top_color = Color("#718eac")
        sky_material.sky_horizon_color = Color("#cfdae4")
        sky_material.ground_bottom_color = Color("#8192a5")
        sky_material.ground_horizon_color = Color("#d5dce4")
        environment.ambient_light_color = Color("#c0cddd")
        environment.ambient_light_energy = 0.52
        sun.light_color = Color("#fff5e6")
        sun.light_energy = 1.05
        sun.rotation_degrees = Vector3(-48.0, -54.0, 0.0)
    _update_status()

func set_mode(volume: bool, scene_lit_body: bool) -> void:
    volume_enabled = volume
    lit_enabled = scene_lit_body
    fixture.set_volume(volume)
    var material := lit_body if scene_lit_body else original_body
    for binding in _materials_to_switch:
        if binding.surface < 0:
            binding.mesh.material_override = material
        else:
            binding.mesh.set_surface_override_material(binding.surface, material)
    car.paint_material = material
    _update_status()

func _make_controls() -> void:
    controls = CanvasLayer.new()
    add_child(controls)
    var panel := PanelContainer.new()
    panel.position = Vector2(18.0, 16.0)
    controls.add_child(panel)
    var margin := MarginContainer.new()
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 12)
    panel.add_child(margin)
    var column := VBoxContainer.new()
    margin.add_child(column)
    status = Label.new()
    status.add_theme_font_size_override("font_size", 17)
    column.add_child(status)
    var row := HBoxContainer.new()
    column.add_child(row)
    var items := ["1 · Shaded", "2 · Snow depth", "3 · Car material", "4 · Both", "C · Camera", "T · Light"]
    for i in items.size():
        var button := Button.new()
        button.text = items[i]
        button.pressed.connect(_action.bind(i))
        row.add_child(button)

func _action(index: int) -> void:
    match index:
        0: set_mode(false, false)
        1: set_mode(true, false)
        2: set_mode(false, true)
        3: set_mode(true, true)
        4: set_camera(camera_index + 1)
        5: set_daylight(golden)

func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    match event.physical_keycode:
        KEY_1: _action(0)
        KEY_2: _action(1)
        KEY_3: _action(2)
        KEY_4: _action(3)
        KEY_C: _action(4)
        KEY_T: _action(5)
        KEY_ESCAPE: get_tree().quit()

func _update_status() -> void:
    if status == null:
        return
    status.text = "VISUAL LAB · stationary fixture, no driving simulation\nSnow: %s  |  Body: %s  |  %s" % [
        "120 mm geometry" if volume_enabled else "QA70 shading",
        "scene lighting" if lit_enabled else "QA70 material",
        "Golden" if golden else "Day"]

func manifest() -> Dictionary:
    return {
        "base_commit": "fbde76f4fc6caa185086f651c07773963959dcf7",
        "model": "GPT-6 Astra Pro",
        "fixture": fixture.manifest(),
        "car": CAR_ID, "car_glb": car.loaded_glb,
        "car_colour": "#D5D9DC", "car_finish": "solid",
        "body_surface_bindings": _materials_to_switch.size(),
        "scene_lit_body": lit_enabled,
        "camera_index": camera_index, "camera_transform": str(camera.global_transform),
        "fov_degrees": camera.fov, "light": "golden" if golden else "day",
        "display": DisplayServer.get_name(),
        "renderer": RenderingServer.get_current_rendering_method(),
        "device": RenderingServer.get_video_adapter_name(),
        "engine": Engine.get_version_info().string,
        "fixture_note": "Generic 2.4 m wheelbase / 1.5 m track; not car-specific tyre contact validation",
        "production_changes": false,
        "visual_acceptance": "NOT RUN", "android_acceptance": "NOT RUN"
    }
