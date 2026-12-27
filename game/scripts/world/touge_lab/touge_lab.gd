extends Node3D
## Standalone visual and driving fixture. Production race code stays separate.

const Route = preload("touge_lab_route.gd")
const Markings = preload("../road_markings/touge_markings.gd")
const Barriers = preload("../barriers/road_barriers.gd")
const DriveModel = preload("../../driving/drive_model.gd")
const Scorer = preload("../../race/drift_scorer.gd")
const Lada = preload("../../vehicles/lada_lowpoly.gd")
const Touch = preload("res://scripts/ui/race_touch.gd")
const Navigation = preload("res://scripts/ui/lab_navigation.gd")
const ASPHALT = preload("res://assets/surfaces/asphalt.webp")
const GROUND := Color("#65705b")

@export var driving := true
@export var features := true
@export var warning_text := true
@export var show_controls := true

var road := Route.make()
var barriers := Barriers.new()
var model := DriveModel.new()
var scorer := Scorer.new()
var car := CharacterBody3D.new()
var camera := Camera3D.new()
var paint: MeshInstance3D
var safe_position := Vector2.ZERO
var safe_heading := 0.0
var offroad := false
var recoveries := 0
var touch: NitroRaceTouch
var navigation: Navigation
## Capture/test tools can exercise the mobile controls on a desktop viewport.
var force_touch_controls := false

var _overhead := false
var _paused := false
var _break_section: Markings.RoadSegment
var _controls: Label


func _ready() -> void:
    _build_surfaces()
    _build_landscape()
    _build_lighting()
    barriers.barrier_collision_layer = 2
    add_child(barriers)
    if features:
        var first := road.span_at(55.0)
        var second := road.span_at(128.0)
        var third := road.span_at(213.0)
        var fourth := road.span_at(284.0)
        barriers.add_segment(Route.slice(road, first, second, &"guardrail"), Barriers.Mode.METAL, Barriers.Mode.NONE)
        barriers.add_segment(Route.slice(road, second, third, &"concrete"), Barriers.Mode.NONE, Barriers.Mode.CONCRETE)
        _break_section = Route.slice(road, third, fourth, &"breakable")
        barriers.add_segment(_break_section, Barriers.Mode.BREAKABLE, Barriers.Mode.NONE)
        _build_paint()
    _build_car()
    add_child(camera)
    camera.current = true
    camera.near = 0.25
    camera.far = 480.0
    if show_controls:
        _build_controls()
    restart()
    set_physics_process(driving)


func _build_paint() -> void:
    if paint != null:
        paint.free()
    var profile := Markings.Profile.new()
    profile.seed = 12
    profile.text_variant = Markings.TextVariant.SPARSE if warning_text else Markings.TextVariant.NONE
    paint = Markings.build(road, &"jp_touge", &"touge", profile, [Vector2(0.0, 3.0)])
    add_child(paint)


func _build_car() -> void:
    car.collision_layer = 0
    car.collision_mask = 2
    add_child(car)
    var collision := CollisionShape3D.new()
    var shell := BoxShape3D.new()
    shell.size = Vector3(1.98, 0.58, 4.35)
    collision.shape = shell
    collision.position.y = 0.52
    car.add_child(collision)
    var lada := Lada.new()
    lada.paint_variant = "red"
    car.add_child(lada)


func restart() -> void:
    _paused = false
    if touch != null:
        touch.contacts.clear()
        touch._recompute()
    set_physics_process(driving)
    barriers.reset_barriers()
    scorer.reset()
    recoveries = 0
    offroad = false
    var start := road.center(5)
    safe_position = Vector2(start.x, start.z)
    safe_heading = PI * 0.5
    model.reset(safe_position, safe_heading)
    car.position = start
    car.rotation.y = -safe_heading
    _drive_camera()


func _physics_process(delta: float) -> void:
    var steer := Input.get_axis("steer_left", "steer_right")
    var throttle := Input.get_action_strength("throttle")
    var brake := Input.get_action_strength("brake")
    var handbrake := Input.get_action_strength("handbrake")
    if touch != null:
        steer = touch.steer if touch.active_joystick else steer
        throttle = maxf(throttle, touch.throttle)
        brake = maxf(brake, touch.brake)
        handbrake = maxf(handbrake, touch.handbrake)
    model.step(delta * 0.5, steer, throttle, brake, handbrake)
    model.step(delta * 0.5, steer, throttle, brake, handbrake)
    car.rotation.y = -model.heading
    var movement := Vector3(model.position.x - car.position.x, 0, model.position.y - car.position.z)
    var hit := car.move_and_collide(movement)
    model.position = Vector2(car.position.x, car.position.z)
    if hit != null:
        var normal := hit.get_normal()
        var wall := Vector2(normal.x, normal.z).normalized()
        var speed := maxf(0.0, -model.velocity.dot(wall))
        var collider := hit.get_collider() as StaticBody3D
        if collider != null and collider.has_meta("span"):
            barriers.apply_impact(collider.get_meta("segment_id"), collider.get_meta("layer_id"),
                collider.get_meta("span"), collider.get_meta("side"), speed)
        model.velocity = (model.velocity + wall * speed * 1.18) * 0.80
        scorer.wall_hit(speed)
    update_departure()
    _drive_camera()
    if _controls != null:
        var hint := "Pedals + stick to drive   CAM changes view   PAUSE pauses" if touch != null \
            else "WASD Drive   Space Handbrake   C Camera   T Warning text   R Restart"
        _controls.text = "%s\n%s   •   %d km/h" % [hint,
            "Off road" if offroad else "On road", roundi(model.speed_kmh())]


## Lab recovery example for validating NONE. It never advances race progress.
func update_departure() -> void:
    var nearest := Route.nearest(road, model.position)
    var span := int(nearest.y)
    var off_end := (span == 0 and nearest.z == 0.0) \
        or (span == road.arcs.size() - 2 and nearest.z == 1.0)
    offroad = nearest.x > Route.HALF_WIDTH or off_end
    if nearest.x <= Route.HALF_WIDTH - 2.8 and not off_end:
        var along := road.center(span + 1) - road.center(span)
        safe_position = model.position
        safe_heading = atan2(along.x, -along.z)
    if nearest.x > Route.HALF_WIDTH + 6.0:
        scorer.lose_chain("OFF ROAD")
        model.reset(safe_position, safe_heading)
        car.rotation.y = -safe_heading
        nearest = Route.nearest(road, safe_position)
        span = int(nearest.y)
        offroad = false
        recoveries += 1
    var height := road.surface_point(span, Vector2(nearest.z, 0.5)).y
    car.position = Vector3(model.position.x, height, model.position.y)


func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_action_pressed("camera_toggle"):
        _toggle_camera()
    elif event.is_action_pressed("race_restart"):
        restart()
    elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T and features:
        warning_text = not warning_text
        _build_paint()


func _toggle_camera() -> void:
    _overhead = not _overhead
    _drive_camera()


func _toggle_pause() -> void:
    _paused = not _paused
    touch.contacts.clear()
    touch._recompute()
    set_physics_process(driving and not _paused)
    if _paused:
        _controls.text = "PAUSED\nTap PAUSE to continue, or BACK to return to Developer."


func _drive_camera() -> void:
    var forward := Vector3(sin(model.heading), 0, -cos(model.heading))
    if _overhead:
        camera.projection = Camera3D.PROJECTION_ORTHOGONAL
        camera.size = 45.0
        camera.position = car.position + Vector3(-6, 54, 12)
        camera.look_at(car.position + forward * 5.0)
    else:
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        camera.fov = 63.0
        camera.position = car.position - forward * 7.2 + Vector3.UP * 3.9
        camera.look_at(car.position + forward * 13.0)


## Deterministic camera paths for both images and performance comparisons.
func inspect_at(arc: float, overhead: bool) -> void:
    var i := road.span_at(arc)
    var t := road.fraction_at(i, arc)
    var along := (road.center(i + 1) - road.center(i)).normalized()
    var center := road.surface_point(i, Vector2(t, 0.5))
    car.position = road.surface_point(i, Vector2(t, 0.33))
    car.rotation.y = -atan2(along.x, -along.z)
    if overhead:
        camera.projection = Camera3D.PROJECTION_ORTHOGONAL
        camera.size = 80.0
        camera.position = center + Vector3(-6, 102, 23)
        camera.look_at(center)
    else:
        camera.projection = Camera3D.PROJECTION_PERSPECTIVE
        camera.fov = 61.0
        camera.position = car.position - along * 8.3 + Vector3.UP * 4.2
        camera.look_at(center + along * 26.0)


func stress_fragments() -> void:
    if _break_section == null:
        return
    for i in range(2, 5):
        barriers.apply_impact(_break_section.segment_id, _break_section.layer_id, i, Barriers.LEFT, 13.0)


func _build_controls() -> void:
    var canvas := CanvasLayer.new()
    add_child(canvas)
    _controls = Label.new()
    _controls.position = Vector2(18, 12)
    _controls.add_theme_color_override("font_shadow_color", Color.BLACK)
    _controls.add_theme_constant_override("shadow_offset_x", 1)
    _controls.add_theme_constant_override("shadow_offset_y", 2)
    canvas.add_child(_controls)
    if force_touch_controls or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
        touch = Touch.new()
        canvas.add_child(touch)
        touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        touch.camera_requested.connect(_toggle_camera)
        touch.pause_requested.connect(_toggle_pause)
    navigation = Navigation.new()
    navigation.status_label = _controls
    add_child(navigation)


func _surface() -> SurfaceTool:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    return surface


func _show_mesh(surface: SurfaceTool, label: String, texture: Texture2D = null) -> void:
    var material := StandardMaterial3D.new()
    material.vertex_color_use_as_albedo = true
    material.albedo_texture = texture
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    var view := MeshInstance3D.new()
    view.name = label
    view.mesh = surface.commit()
    view.material_override = material
    add_child(view)


func _build_surfaces() -> void:
    var asphalt := _surface()
    var verge := _surface()
    for i in range(road.arcs.size() - 1):
        _quad(asphalt, road.left[i], road.left[i + 1], road.right[i], road.right[i + 1],
            Color(1.28, 1.28, 1.32))
        var left_from := road.edge_point(i, 0.0, -1, 1.35) - Vector3.UP * 0.42
        var left_to := road.edge_point(i, 1.0, -1, 1.35) - Vector3.UP * 0.42
        var right_from := road.edge_point(i, 0.0, 1, 1.35) - Vector3.UP * 0.42
        var right_to := road.edge_point(i, 1.0, 1, 1.35) - Vector3.UP * 0.42
        _quad(verge, left_from, left_to, road.left[i], road.left[i + 1], Color("#817561"))
        _quad(verge, road.right[i], road.right[i + 1], right_from, right_to, Color("#817561"))
    _show_mesh(asphalt, "Graded asphalt", ASPHALT)
    _show_mesh(verge, "Road shoulder")


func _ground_point(x: float, z: float, info: Vector3) -> Vector3:
    var span := int(info.y)
    var height := road.surface_point(span, Vector2(info.z, 0.5)).y
    var slope := sin(x * 0.045 + z * 0.028) * 4.0 + cos(z * 0.051) * 2.2
    return Vector3(x, height - 0.48 + slope * smoothstep(7.0, 38.0, info.x), z)


func _build_landscape() -> void:
    var ground := _surface()
    var terrain := PackedVector3Array()
    var columns := 80
    var rows := 83
    for z in rows:
        for x in columns:
            var p := Vector2(x * 3.5 - 149.0, z * 3.5 - 117.0)
            terrain.append(_ground_point(p.x, p.y, Route.nearest(road, p)))
    for z in range(rows - 1):
        for x in range(columns - 1):
            var i := z * columns + x
            var tone := 0.12 * absf(sin(x * 0.28) * cos(z * 0.31))
            _quad(ground, terrain[i], terrain[i + columns], terrain[i + 1],
                terrain[i + columns + 1], GROUND.darkened(tone))
    _show_mesh(ground, "Mountainside")
    _build_trees()


func _build_trees() -> void:
    var rng := RandomNumberGenerator.new()
    rng.seed = 7017
    var transforms: Array[Transform3D] = []
    var colors := PackedColorArray()
    var pine_colors := [Color("#334c3a"), Color("#475c3f"), Color("#596644"), Color("#8c6841")]
    for i in 1150:
        var p := Vector2(rng.randf_range(-104, 98), rng.randf_range(-88, 105))
        var info := Route.nearest(road, p)
        if info.x < 7.7:
            continue
        var origin := _ground_point(p.x, p.y, info)
        var scale_factor := rng.randf_range(0.62, 1.56)
        var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_factor)
        transforms.append(Transform3D(basis, origin))
        colors.append(pine_colors[rng.randi_range(0, pine_colors.size() - 1)])
    var tree := _surface()
    for tier in 3:
        var feet := 0.9 + tier * 1.15
        var radius := 1.42 - tier * 0.29
        for face in 6:
            var a := Vector2.from_angle(face * TAU / 6.0) * radius
            var b := Vector2.from_angle((face + 1) * TAU / 6.0) * radius
            _triangle(tree, Vector3(a.x, feet, a.y), Vector3(b.x, feet, b.y),
                Vector3(0, feet + 2.15, 0), Color.WHITE)
    var tree_mat := StandardMaterial3D.new()
    tree_mat.vertex_color_use_as_albedo = true
    tree_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    var forest := MultiMeshInstance3D.new()
    forest.name = "Seeded roadside pines"
    forest.multimesh = MultiMesh.new()
    forest.multimesh.transform_format = MultiMesh.TRANSFORM_3D
    forest.multimesh.use_colors = true
    forest.multimesh.mesh = tree.commit()
    forest.material_override = tree_mat
    forest.multimesh.instance_count = transforms.size()
    for i in transforms.size():
        forest.multimesh.set_instance_transform(i, transforms[i])
        forest.multimesh.set_instance_color(i, colors[i])
    add_child(forest)


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
    _triangle(surface, a, b, c, color)
    _triangle(surface, c, b, d, color)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
    var normal := (c - a).cross(b - a).normalized()
    # World-facing terrain vertices can be wound the other way on the grid.
    for point: Vector3 in [a, b if normal.y >= 0.0 else c, c if normal.y >= 0.0 else b]:
        surface.set_normal(-normal if normal.y < 0.0 else normal)
        surface.set_color(color)
        surface.set_uv(Vector2(point.x, point.z) / 7.0)
        surface.add_vertex(point)


func _build_lighting() -> void:
    var world := WorldEnvironment.new()
    world.environment = Environment.new()
    world.environment.background_mode = Environment.BG_COLOR
    world.environment.background_color = Color("#9aadb5")
    world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    world.environment.ambient_light_color = Color("#c6d2e0")
    world.environment.ambient_light_energy = 0.66
    world.environment.fog_enabled = true
    world.environment.fog_light_color = Color("#a0afb3")
    world.environment.fog_density = 0.0025
    add_child(world)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-51, -33, 0)
    sun.light_color = Color("#ffe5c1")
    sun.light_energy = 0.91
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 90.0
    add_child(sun)
