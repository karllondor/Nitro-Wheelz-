extends RefCounted
## A camera-local page table maps world XZ to persistent CPU tiles. Each texel
## holds up to four GPU layer IDs for different elevations at the same location.
## Dirty tiles upload independently; evicting a GPU layer never edits SnowMap.
const Options = preload("snow_lab_options.gd")
const Profile = preload("snow_profile.gd")
var experiment := Options.mode()
var visual_depth := float(Options.depth_mm()) * 0.001
var _detail: Texture2DArray
var _detail_side := 0
var _present := PackedFloat32Array()
var detail_uploads := 0
var update_us := 0
const GRID := 17
const MAX_PAGES := 64
const CAPACITY := [24, 24, 36, 48, MAX_PAGES]
const RADIUS := [4, 4, 5, 7, 8]
var _materials: Array[ShaderMaterial] = []
var _tiles: Texture2DArray
var _table: ImageTexture
var _layers := {}
var _revisions := {}
var _levels := PackedFloat32Array()
var _capacity := 0
var _tier := -1
var _focus := Vector2i(2147483647, 2147483647)
var _focus_level := 0
var _layout := -1
var _epoch := -1
var _keys: Array[Vector3i] = []
var uploads := 0
var upload_bytes := 0

func bind_material(material: ShaderMaterial) -> void:
    if _materials.has(material):
        return
    _materials.append(material)
    material.set_shader_parameter("snow_visual_depth",visual_depth)
    material.set_shader_parameter("snow_experiment",experiment)
    if _tiles:
        _bind_textures(material)

func unbind_material(mat: ShaderMaterial) -> void:
    _materials.erase(mat)

func clear_materials() -> void:
    _materials.clear()

func _bind_textures(material: ShaderMaterial) -> void:
    material.set_shader_parameter("snow_tiles", _tiles)
    material.set_shader_parameter("snow_profiles",_detail)
    material.set_shader_parameter("snow_has_profile",_present)
    material.set_shader_parameter("snow_detail_range",[10.0,10.0,17.0,25.0,32.0][_tier])

    material.set_shader_parameter("snow_page_index", _table)
    material.set_shader_parameter("snow_page_heights", _levels)
    material.set_shader_parameter("snow_page_origin", _focus - Vector2i(GRID / 2, GRID / 2))
    material.set_shader_parameter("snow_has_tracks", not _layers.is_empty())

func _allocate(capacity: int, cells: int) -> void:
    var blank := Image.create_empty(cells, cells, false, Image.FORMAT_RGBA8)
    var pages: Array[Image] = []
    for i in capacity:
        pages.append(blank)
    var tex := Texture2DArray.new()
    if tex.create_from_images(pages) != OK:
        return
    var sizes := [130,130,202,402,402]
    _detail_side = sizes[_tier] if experiment == 2 else Profile.SIDE
    var override_mm := OS.get_environment("WINTER3_PITCH").to_int()
    if override_mm in [40,80,125]:
        _detail_side = roundi(16000.0/override_mm)+2
    var detail_pages: Array[Image] = []
    var empty := Image.create_empty(_detail_side,_detail_side,false,Image.FORMAT_RG8)
    for i in capacity:
        detail_pages.append(empty)
    _detail = Texture2DArray.new()
    if _detail.create_from_images(detail_pages) != OK:
        return
    _present.resize(MAX_PAGES)
    _present.fill(0.0)
    _tiles = tex
    _capacity = capacity
    _table = ImageTexture.create_from_image(Image.create_empty(GRID, GRID, false, Image.FORMAT_RGBA8))
    _levels.resize(MAX_PAGES)
    _levels.fill(0.0)
    _layers.clear()
    _revisions.clear()
    _layout = -1
    for material in _materials:
        _bind_textures(material)

func update(map, pos: Vector3, quality: int) -> void:
    if DisplayServer.get_name() == "headless" or _materials.is_empty():
        return
    # A pristine course only uses its base material; allocate resident pages
    # on first contact, including after a seek to an already-deformed take.
    var began := Time.get_ticks_usec()
    var presence_changed := false
    var tier := clampi(quality, 0, CAPACITY.size() - 1)
    var focus := Vector2i(floori(pos.x / map.CHUNK_METRES), floori(pos.z / map.CHUNK_METRES))
    var level := floori(pos.y / map.LAYER_HEIGHT)
    var changed: bool = (_epoch != map.epoch or _layout != map.layout_revision
        or _focus != focus or _focus_level != level or _tier != tier)
    if changed:
        _keys = map.visible_keys(pos, RADIUS[tier])
        if _epoch != map.epoch:
            _revisions.clear()
        _epoch = map.epoch
        _focus = focus
        _focus_level = level
        _tier = tier
        if _keys.is_empty() and _tiles == null:
            _layout = map.layout_revision
            return
        if _capacity != CAPACITY[tier]:
            _allocate(CAPACITY[tier], map.CELLS)
            if _capacity != CAPACITY[tier]:
                return
        _layout = map.layout_revision
        _select_and_publish(map)
    for key: Vector3i in _keys:
        var revision: int = map.chunk_revision(key)
        if revision != _revisions.get(key, -1):
            var bytes: PackedByteArray = map.chunk_bytes(key)
            if bytes.size() == map.CELLS * map.CELLS * 4:
                var img := Image.create_from_data(map.CELLS, map.CELLS, false, Image.FORMAT_RGBA8, bytes)
                _tiles.update_layer(img, _layers[key])
                var profile: PackedByteArray = map.profile_bytes(key)
                var layer: int = _layers[key]
                var available := float(not profile.is_empty())
                if _present[layer] != available:
                    _present[layer] = available
                    presence_changed = true
                if available > 0.0:
                    var shape := Image.create_from_data(Profile.SIDE,Profile.SIDE,false,Image.FORMAT_RG8,profile)
                    if _detail_side != Profile.SIDE:
                        shape.resize(_detail_side,_detail_side,Image.INTERPOLATE_BILINEAR)
                    _detail.update_layer(shape,layer)
                    detail_uploads += 1
                    upload_bytes += shape.get_data_size()
                _revisions[key] = revision
                uploads += 1
                upload_bytes += bytes.size()

    if presence_changed:
        for material in _materials:
            material.set_shader_parameter("snow_has_profile",_present)
    update_us += Time.get_ticks_usec()-began

func _select_and_publish(map) -> void:
    var keep := {}
    var columns := {}
    var origin := _focus - Vector2i(GRID / 2, GRID / 2)
    for key: Vector3i in _keys:
        var cell := Vector2i(key.x, key.z) - origin
        if not Rect2i(0, 0, GRID, GRID).has_point(cell):
            continue
        var column := cell.y * GRID + cell.x
        var entries: int = columns.get(column, 0)
        if entries < 4:
            keep[key] = column * 4 + entries
            columns[column] = entries + 1
            if keep.size() == _capacity:
                break
    var free := PackedByteArray()
    free.resize(_capacity)
    free.fill(1)
    for key: Vector3i in _layers.keys():
        if keep.has(key):
            free[_layers[key]] = 0
        else:
            _layers.erase(key)
            _revisions.erase(key)
    var table := PackedByteArray()
    table.resize(GRID * GRID * 4)
    var next_free := 0
    for key: Vector3i in keep:
        if not _layers.has(key):
            while free[next_free] == 0:
                next_free += 1
            _layers[key] = next_free
            next_free += 1
        var layer: int = _layers[key]
        table[keep[key]] = layer + 1
        _levels[layer] = key.y * map.LAYER_HEIGHT
    _keys.assign(keep.keys())
    _table.update(Image.create_from_data(GRID, GRID, false, Image.FORMAT_RGBA8, table))
    for material in _materials:
        _bind_textures(material)

func stats() -> Dictionary:
    return {"resident_pages": _layers.size(), "allocated_pages": _capacity, "uploads": uploads,
        "upload_bytes": upload_bytes, "detail_side":_detail_side,"detail_uploads":detail_uploads,"update_us":update_us,"texture_bytes": _capacity * (128 * 128 * 4 + _detail_side * _detail_side * 2) + (GRID * GRID * 4 if _table else 0)}
