extends RefCounted
## Standalone lab gate. The production catalog can link to an external qualified
## lab build; it never needs to parse a Terrain3D resource or load its library.
const ID := "tatra_terrain3d_lab"
const TITLE := "TATRA 2 3D"
const COLLISION_LAYER := 1 << 17
const REGION_SIZE := 128
const SUBDIVISIONS := 4

static func unavailable_reason() -> String:
	if not ClassDB.class_exists("Terrain3D"):
		return "Terrain3D runtime unavailable"
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return "GL Compatibility required"
	if OS.get_name() == "Linux" and Engine.get_architecture_name() == "x86_64":
		return ""
	if OS.get_name() == "Windows" and Engine.get_architecture_name() == "x86_64" and RenderingServer.get_current_rendering_driver_name() == "opengl3_angle":
		return ""
	if ProjectSettings.get_setting("tatra_lab/qualification_build", false):
		return ""
	return "Platform qualification pending"

static func build(world: NitroTerrainWorld, car: Node3D) -> Node3D:
	if not unavailable_reason().is_empty() or str(world.desc.get("archetype")) != "pl_tatry":
		return null
	var field := world.field
	var native = ClassDB.instantiate("Terrain3D")
	native.name = "TatraTerrain3D"
	native.free_editor_textures = false
	var spacing := field.STEP / SUBDIVISIONS
	native.vertex_spacing = spacing
	native.mesh_size = 16
	native.mesh_lods = 6
	native.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
	# Configure the region uniform budget before compiling the material.
	var material = ClassDB.instantiate("Terrain3DMaterial")
	material.world_background = 0
	material.max_regions = 64
	native.material = material
	world.add_child(native)
	native.region_size = REGION_SIZE
	native.set_collision_target(car)
	native.collision.layer = COLLISION_LAYER
	native.collision.mode = ClassDB.class_get_integer_constant("Terrain3DCollision", "FULL_GAME")
	# A neutral base layer lets the original Tatry vertex palette supply the colour.
	var white := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	white.generate_mipmaps()
	var asset = ClassDB.instantiate("Terrain3DTextureAsset")
	asset.name = "Tatry ground"
	asset.albedo_texture = ImageTexture.create_from_image(white)
	native.assets.set_texture_asset(0, asset)
	# Fill complete regions so that the rectangular padded fringe is a real
	# Terrain3D hole (in both shader and collision), never a flat apron.
	var start := Vector2i(-roundi(field.HALF_X / spacing), -roundi(field.HALF_Z / spacing))
	var region := float(REGION_SIZE)
	var origin := Vector2i(floori(start.x / region), floori(start.y / region)) * REGION_SIZE
	var span := Vector2i(field.nx - 1, field.nz - 1) * SUBDIVISIONS + Vector2i.ONE
	var end := start + span
	var size := Vector2i(ceili(end.x / region), ceili(end.y / region)) * REGION_SIZE - origin
	var heights := Image.create_empty(size.x, size.y, false, Image.FORMAT_RF)
	var colors := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var masks := PackedByteArray()
	masks.resize(size.x * size.y * 4)
	var palette := PackedColorArray()
	palette.resize(field.nx * field.nz)
	for j in field.nz:
		for i in field.nx:
			var k := j * field.nx + i
			palette[k] = world._ground_colour(k, i, j)
	for z in size.y:
		for x in size.x:
			var cell := Vector2i(x, z) + origin - start
			if cell.x < 0 or cell.y < 0 or cell.x >= span.x or cell.y >= span.y:
				masks.encode_u32((z * size.x + x) * 4, 1 << 2) # v1.1 control HOLE bit
				continue
			var ix := mini(cell.x / SUBDIVISIONS, field.nx - 2)
			var iz := mini(cell.y / SUBDIVISIONS, field.nz - 2)
			var fx := float(cell.x) / SUBDIVISIONS - ix
			var fz := float(cell.y) / SUBDIVISIONS - iz
			var k := iz * field.nx + ix
			var k2 := k + field.nx
			# Subdivide the original bilinear cut/fill surface. The native
			# heightmap collider triangulates each cell.
			var y := lerpf(lerpf(field.height[k], field.height[k + 1], fx),
				lerpf(field.height[k2], field.height[k2 + 1], fx), fz)
			heights.set_pixel(x, z, Color(y, 0, 0))
			var tint := palette[k].lerp(palette[k + 1], fx).lerp(
				palette[k2].lerp(palette[k2 + 1], fx), fz)
			tint.a = 0.5 # neutral roughness modifier in Terrain3D colour maps
			colors.set_pixel(x, z, tint)
	var control := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF, masks)
	var maps: Array[Image] = [heights, control, colors]
	native.data.import_images(maps, Vector3(origin.x, 0, origin.y) * spacing, 0.0, 1.0)
	rebuild_collision(native)
	if native.data.get_region_count() != size.x * size.y / (REGION_SIZE * REGION_SIZE):
		native.free()
		return null
	# This is the isolated copy's runtime instance. Road, far ring, structures,
	# scenery, the shared height sampler and race physics remain in use.
	for mesh: MeshInstance3D in world.chunk_nodes.values():
		mesh.free()
	world.chunk_nodes.clear()
	return native


static func rebuild_collision(native) -> void:
	native.collision.build()
	# v1.1 rotates full heightmap shapes by PI/2. Its float cosine leaves a
	# small rotation error at grid lines: 5 of the 816 exact centreline rays missed.
	# The exported shape's intended quarter turn and integer scale are exact.
	var body: RID = native.collision.get_rid()
	for shape in PhysicsServer3D.body_get_shape_count(body):
		var t := PhysicsServer3D.body_get_shape_transform(body, shape)
		t.basis = Basis(t.basis.x.round(), t.basis.y.round(), t.basis.z.round())
		PhysicsServer3D.body_set_shape_transform(body, shape, t)
