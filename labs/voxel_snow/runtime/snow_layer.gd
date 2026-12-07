extends Node3D
## A bounded vertical SDF above the park. Only touched tiles own a native buffer.
## World coordinates use metres. The mesher works in isotropic voxel units.
const SNOW = preload("res://lab/snow.gdshader")
const TILE_M := 2.56
const TILES := Vector2i(12, 12)
const CENTRE := Vector2(0, 36)
const CORNER := CENTRE - Vector2(TILES) * TILE_M * 0.5
const PAVING := 0.05
const FRESH := 0.095
const MAX_HEIGHT := 0.19
const SDF := VoxelBuffer.CHANNEL_SDF

var cell := 0.08
var method := "frame"
var collision_trial := false
var tyre_width := 0.235
var cells: int
var low_pad: int
var high_pad: int
var dimensions: Vector3i
var mesher := VoxelMesherTransvoxel.new()
var pristine := VoxelBuffer.new()
var materials: Array[Material] = []
var meshes: Dictionary[Vector2i, MeshInstance3D] = {}
var volumes: Dictionary[Vector2i, VoxelBuffer] = {}
var shapes: Dictionary[Vector2i, CollisionShape3D] = {}
var dirty: Dictionary[Vector2i, int] = {}
var pending_draw := PackedInt64Array()
var record := false
var rebuild_us := PackedInt64Array()
var collision_us := PackedInt64Array()
var draw_latency_us := PackedInt64Array()
var publish_latency_us := PackedInt64Array()
var updates := 0
var cuts := 0
var deposits := 0

func setup(spacing: float, update_method: String, with_collision: bool, width: float) -> void:
    cell = spacing
    method = update_method
    tyre_width = width
    collision_trial = with_collision
    cells = roundi(TILE_M / cell)
    mesher.transitions_enabled = false
    low_pad = mesher.get_minimum_padding()
    high_pad = mesher.get_maximum_padding()
    var pad := low_pad + high_pad
    dimensions = Vector3i(cells + pad, ceili(MAX_HEIGHT / cell) + 3 + pad, cells + pad)
    pristine = new_buffer()
    for y in dimensions.y:
        pristine.fill_area_f(float(y - low_pad - 1) - FRESH / cell,
                Vector3i(0, y, 0), Vector3i(dimensions.x, y + 1, dimensions.z), SDF)
    var snow := ShaderMaterial.new()
    snow.shader = SNOW
    materials.append(snow)
    # An untouched tile is a mathematically flat isosurface. Use one shared quad
    # until its first edit, when the native Transvoxel mesh takes its place.
    var flat := PlaneMesh.new()
    flat.size = Vector2(TILE_M, TILE_M) / cell
    flat.center_offset = Vector3(TILE_M * 0.5 / cell, FRESH / cell + 1.0, TILE_M * 0.5 / cell)
    flat.material = snow
    for z in TILES.y:
        for x in TILES.x:
            var key := Vector2i(x, z)
            var node := MeshInstance3D.new()
            node.mesh = flat
            node.position = Vector3(CORNER.x + x * TILE_M, PAVING - cell, CORNER.y + z * TILE_M)
            node.scale = Vector3.ONE * cell
            node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            add_child(node)
            meshes[key] = node
    RenderingServer.frame_post_draw.connect(_on_draw)

func new_buffer() -> VoxelBuffer:
    var buffer := VoxelBuffer.new()
    buffer.set_channel_depth(SDF, VoxelBuffer.DEPTH_32_BIT)
    buffer.create(dimensions.x, dimensions.y, dimensions.z)
    return buffer

func contains_point(point: Vector2) -> bool:
    return Rect2(CORNER, Vector2(TILES) * TILE_M).has_point(point)

func _owner(point: Vector2i) -> Vector2i:
    return Vector2i(floori(float(point.x) / cells), floori(float(point.y) / cells)).clamp(Vector2i.ZERO, TILES - Vector2i.ONE)

func sample_height(point: Vector2i) -> float:
    var key := _owner(point)
    if not volumes.has(key):
        return FRESH
    var local := point - key * cells + Vector2i.ONE * low_pad
    return -volumes[key].get_voxel_f(local.x, low_pad + 1, local.y, SDF) * cell

func _write(point: Vector2i, h: float, stamp_time: int) -> void:
    # Update every buffer whose stencil contains this lattice sample, including
    # the neighbouring halo used to calculate normals at a mesh boundary.
    var first := _owner(point - Vector2i.ONE * high_pad)
    var last := _owner(point + Vector2i.ONE * low_pad)
    for tz in range(first.y, last.y + 1):
        for tx in range(first.x, last.x + 1):
            var key := Vector2i(tx, tz)
            if not volumes.has(key):
                var buf := new_buffer()
                buf.copy_channel_from(pristine, SDF)
                volumes[key] = buf
            var local := point - key * cells + Vector2i.ONE * low_pad
            var buf := volumes[key]
            for y in dimensions.y:
                buf.set_voxel_f(float(y - low_pad - 1) - h / cell, local.x, y, local.y, SDF)
            if not dirty.has(key):
                dirty[key] = stamp_time

func stamp(start_world: Vector2, end_world: Vector2, wheel_right: Vector2, slip: float) -> void:
    var segment := end_world - start_world
    var squared := segment.length_squared()
    if squared < 0.000001:
        return
    var a := start_world - CORNER
    var b := end_world - CORNER
    var radius := tyre_width * 0.5
    var bound := Vector2i(Vector2(TILES) * TILE_M / cell + Vector2.ONE * 0.5)
    var lo := Vector2i(((a.min(b) - Vector2.ONE * radius) / cell).ceil()).max(Vector2i.ZERO)
    var hi := Vector2i(((a.max(b) + Vector2.ONE * radius) / cell).floor()).min(bound)
    var slip_strength := clampf(absf(slip), 0.0, 1.0)
    var depth := lerpf(0.066, 0.13, slip_strength)
    var displaced: Dictionary[Vector2i, float] = {}
    var stamp_time := Time.get_ticks_usec()
    for z in range(lo.y, hi.y + 1):
        for x in range(lo.x, hi.x + 1):
            var p := Vector2i(x, z)
            var pos := Vector2(p) * cell
            var axis := a + segment * clampf((pos - a).dot(segment) / squared, 0.0, 1.0)
            var offset := pos - axis
            var weight := 1.0 - smoothstep(radius * 0.62, radius, offset.length())
            var old := sample_height(p)
            var h := FRESH - depth * weight
            if weight <= 0.0 or old - h < 0.0003:
                continue
            _write(p, h, stamp_time)
            cuts += 1
            # Squeeze part of the removed column onto both shoulders. Sliding
            # biases the rolling ridge towards the leading side of the tyre.
            var push := (old - h) * lerpf(0.22, 0.65, slip_strength)
            var normal := Vector2(-segment.y, segment.x).normalized()
            if normal.dot(wheel_right) < 0.0:
                normal = -normal
            for side: float in [-1.0, 1.0]:
                var dst := Vector2i(((axis + normal * side * (radius + cell * 0.85)) / cell).round())
                if dst == dst.clamp(Vector2i.ZERO, bound):
                    displaced[dst] = displaced.get(dst, 0.0) + push * (0.5 + side * clampf(slip, -1, 1) * 0.34)
    for dst in displaced:
        var old := sample_height(dst)
        var h := minf(MAX_HEIGHT, old + displaced[dst])
        if h - old > 0.0003:
            _write(dst, h, stamp_time)
            deposits += 1
    if method == "wheel":
        flush()

func flush() -> void:
    for key in dirty:
        var started := Time.get_ticks_usec()
        var mesh := mesher.build_mesh(volumes[key], materials)
        meshes[key].mesh = mesh
        var published := Time.get_ticks_usec()
        updates += 1
        if record:
            rebuild_us.append(published - started)
            publish_latency_us.append(published - dirty[key])
            pending_draw.append(dirty[key])
        if collision_trial:
            var clock := Time.get_ticks_usec()
            if not shapes.has(key):
                var body := StaticBody3D.new()
                body.collision_layer = 2
                body.collision_mask = 0
                meshes[key].add_child(body)
                shapes[key] = CollisionShape3D.new()
                body.add_child(shapes[key])
            shapes[key].shape = mesh.create_trimesh_shape()
            if record:
                collision_us.append(Time.get_ticks_usec() - clock)
    dirty.clear()

func _on_draw() -> void:
    if pending_draw.is_empty():
        return
    var now := Time.get_ticks_usec()
    for clock in pending_draw:
        draw_latency_us.append(now - clock)
    pending_draw.clear()
