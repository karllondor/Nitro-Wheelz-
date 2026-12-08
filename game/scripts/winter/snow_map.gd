extends RefCounted
## Persistent, metre-addressed wheel contact field. Virgin cells allocate nothing.
## Texture channels are linear UNORM bytes: depth deficit, compaction, bank
## height, contact elevation. Both render and physics consume these same bytes.
const Profile = preload("snow_profile.gd")
const CHUNK_METRES := 16
const CELLS := 128
const CELL := float(CHUNK_METRES) / CELLS
const LAYER_HEIGHT := 2.0
const HEIGHT_TOLERANCE := 0.65
const INITIAL_DEPTH_MM := 55.0
const BANK_RANGE_MM := 64.0
const TILE_BYTES := CELLS * CELLS * 4
const HOT_LIMIT := 24
const MAX_IMPORT_TILES := 8192
const MAX_IMPORT_BYTES := 48 * 1024 * 1024
const CODEC := FileAccess.COMPRESSION_ZSTD
const FRESH := Vector4(0.0, 0.0, 1.0, 0.0)

class Tile:
    var data := PackedByteArray()
    var compressed := PackedByteArray()
    var profile := PackedByteArray()
    var packed_profile := PackedByteArray()
    var revision := 0
    var touched := 0

var epoch := 1
var layout_revision := 1
var _serial := 1
var _applied := 0
var _tiles := {}
var _hot := {}
var _columns := {}
var _edit_key := Vector3i.ZERO
var _edit_tile: Tile
var _last_focus := Vector3i(2147483647, 0, 0)

func reset() -> void:
    _tiles.clear()
    _columns.clear()
    _hot.clear()
    _edit_tile = null
    _last_focus = Vector3i(2147483647, 0, 0)
    _applied = 0
    epoch += 1
    layout_revision += 1
    _serial += 1

static func _offset(cx: int, cz: int) -> int:
    return (((cz & (CELLS-1)) * CELLS) + (cx & (CELLS-1))) * 4

static func _slab(y: float) -> int:
    return floori(y / LAYER_HEIGHT)

static func _key(cx: int, cz: int, y: float) -> Vector3i:
    return Vector3i(cx >> 7, _slab(y), cz >> 7)

func _register(key: Vector3i, tile: Tile) -> void:
    _tiles[key] = tile
    var column := Vector2i(key.x, key.z)
    if not _columns.has(column):
        _columns[column] = []
    _columns[column].append(key)
    layout_revision += 1

func _activate(key: Vector3i, tile: Tile) -> Tile:
    if tile.data.is_empty():
        if tile.compressed.is_empty():
            tile.data.resize(TILE_BYTES)
        else:
            tile.data = tile.compressed.decompress(TILE_BYTES, CODEC)
            tile.compressed = PackedByteArray()
        _hot[key] = tile
    tile.touched = _serial
    return tile

func _editable(key: Vector3i) -> Tile:
    if _edit_tile != null and key == _edit_key:
        _edit_tile.touched = _serial
        return _edit_tile
    var tile: Tile = _tiles.get(key)
    if tile == null:
        tile = Tile.new()
        _register(key, tile)
    _edit_key = key
    _edit_tile = _activate(key, tile)
    return _edit_tile

func _cool(key: Vector3i) -> void:
    if key == _edit_key:
        _edit_tile = null
    var tile: Tile = _hot[key]
    if not tile.profile.is_empty():
        tile.packed_profile = tile.profile.compress(CODEC)
        tile.profile = PackedByteArray()
    tile.compressed = tile.data.compress(CODEC)
    tile.data = PackedByteArray()
    _hot.erase(key)

func _trim() -> void:
    while _hot.size() > HOT_LIMIT:
        var oldest: Vector3i = _hot.keys()[0]
        for key: Vector3i in _hot:
            if _hot[key].touched < _hot[oldest].touched:
                oldest = key
        _cool(oldest)

## Only the working set consumes full-size CPU grids. Moving the view and
## uploading/evicting texture pages never discard an altered cell.
func focus(p: Vector3) -> void:
    var key := Vector3i(floori(p.x / CHUNK_METRES), _slab(p.y), floori(p.z / CHUNK_METRES))
    if key != _last_focus:
        _last_focus = key
        for k: Vector3i in _hot.keys():
            if absi(k.x-key.x) > 3 or absi(k.z-key.z) > 3 or absi(k.y-key.y) > 8:
                _cool(k)
    _trim()

func visible_keys(p: Vector3, radius_tiles: int) -> Array[Vector3i]:
    var result: Array[Vector3i] = []
    var center := Vector3i(floori(p.x / CHUNK_METRES), _slab(p.y), floori(p.z / CHUNK_METRES))
    for x in range(center.x-radius_tiles, center.x+radius_tiles+1):
        for z in range(center.z-radius_tiles, center.z+radius_tiles+1):
            for key: Vector3i in _columns.get(Vector2i(x, z), []):
                result.append(key)
    result.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
        var da := Vector3(a-center) * Vector3(CHUNK_METRES, LAYER_HEIGHT, CHUNK_METRES)
        var db := Vector3(b-center) * Vector3(CHUNK_METRES, LAYER_HEIGHT, CHUNK_METRES)
        return a < b if da.length_squared() == db.length_squared() else da.length_squared() < db.length_squared())
    return result

func chunk_revision(key: Vector3i) -> int:
    var tile: Tile = _tiles.get(key)
    return tile.revision if tile != null else 0

func chunk_bytes(key: Vector3i) -> PackedByteArray:
    var tile: Tile = _tiles.get(key)
    if tile == null:
        return PackedByteArray()
    return tile.data if not tile.data.is_empty() else tile.compressed.decompress(TILE_BYTES, CODEC)

func detail_page(key: Vector3i):
    var tile: Tile = _tiles.get(key)
    if tile == null:
        return null
    _activate(key,tile)
    if tile.profile.is_empty():
        if tile.packed_profile.is_empty():
            tile.profile.resize(Profile.BYTES)
        else:
            tile.profile = tile.packed_profile.decompress(Profile.BYTES,CODEC)
            tile.packed_profile = PackedByteArray()
    tile.revision = _serial
    return tile

func profile_bytes(key: Vector3i) -> PackedByteArray:
    var tile: Tile = _tiles.get(key)
    if tile == null:
        return PackedByteArray()
    return tile.profile if tile.packed_profile.is_empty() else tile.packed_profile.decompress(Profile.BYTES,CODEC)

## A streamed optical page is installed only on an existing physical tile.
## Keep its physical cells, grip and wheel history intact.
func install_profile(key: Vector3i, encoded: PackedByteArray) -> bool:
    var tile: Tile = _tiles.get(key)
    if tile == null or encoded.is_empty() or encoded.size() > Profile.BYTES+1024:
        return false
    var unpacked := encoded.decompress(Profile.BYTES,CODEC)
    if unpacked.size() != Profile.BYTES:
        return false
    if tile.data.is_empty():
        tile.packed_profile = encoded
        tile.profile = PackedByteArray()
    else:
        tile.profile = unpacked
        tile.packed_profile = PackedByteArray()
    _serial += 1
    tile.revision = _serial
    return true

func _height_matches(code: int, slab: int, ground_y: float) -> bool:
    return code != 0 and absf(slab * LAYER_HEIGHT + (code-1) * LAYER_HEIGHT / 254.0 - ground_y) <= HEIGHT_TOLERANCE

## At a slab boundary the road can rise between a cell centre and a tyre
## sample. Reuse a matching surface in the neighbouring slab instead of
## creating seams or writing through to an elevated deck.
func _surface_key(cx: int, cz: int, ground_y: float, offset: int) -> Vector3i:
    var key := _key(cx, cz, ground_y)
    var local_y := ground_y - key.y * LAYER_HEIGHT
    if local_y > HEIGHT_TOLERANCE and local_y < LAYER_HEIGHT-HEIGHT_TOLERANCE:
        return key
    var neighbor := key + Vector3i(0, -1 if local_y <= HEIGHT_TOLERANCE else 1, 0)
    var tile: Tile = _tiles.get(neighbor)
    if tile != null and _height_matches(_activate(neighbor, tile).data[offset+3], neighbor.y, ground_y):
        return neighbor
    return key

func _bytes_at(cx: int, cz: int, y: float) -> Vector3:
    var off := _offset(cx, cz)
    var k := _surface_key(cx, cz, y, off)
    var tile: Tile = _tiles.get(k)
    if tile == null:
        return Vector3.ZERO
    var data := _activate(k, tile).data
    if not _height_matches(data[off+3], k.y, y):
        return Vector3.ZERO
    return Vector3(data[off], data[off+1], data[off+2]) / 255.0

func _state(p: Vector3) -> Vector3:
    var fx := p.x / CELL - 0.5
    var fz := p.z / CELL - 0.5
    var cx := floori(fx)
    var cz := floori(fz)
    var a := _bytes_at(cx, cz, p.y).lerp(_bytes_at(cx+1, cz, p.y), fx-cx)
    var b := _bytes_at(cx, cz+1, p.y).lerp(_bytes_at(cx+1, cz+1, p.y), fx-cx)
    _trim()
    return a.lerp(b, fz-cz)

func depth_mm(p: Vector3) -> float:
    var state := _state(p)
    return INITIAL_DEPTH_MM * (1.0-state.x) + BANK_RANGE_MM * state.z

func sample(p: Vector3) -> Vector4:
    if _tiles.is_empty():
        return FRESH
    var state := _state(p)
    var rut := clampf(state.x - state.z * BANK_RANGE_MM / INITIAL_DEPTH_MM, 0.0, 1.0)
    var dry := smoothstep(0.83, 0.98, rut)
    var ice := (1.0-dry) * smoothstep(0.55, 0.81, rut) * state.y
    var fresh := (1.0 - smoothstep(0.08, 0.80, rut)) * (1.0-state.y) + state.z
    fresh = clampf(fresh, 0.0, 1.0-dry-ice)
    return Vector4(dry, maxf(0.0, 1.0-dry-ice-fresh), fresh, ice)

static func valid_stamp(s: PackedInt32Array) -> bool:
    if s.size() != 12:
        return false
    for i in 6:
        if absi(s[i]) > 200000000:
            return false
    return s[6] >= 35 and s[6] <= 500 and s[7] >= 100 and s[7] <= 1200 and s[8] >= 0 and s[8] <= 255 and absi(s[9]) <= 127 and s[10] >= 0 and s[10] <= 255 and absi(s[11]) <= 36000 and absi(s[3]-s[0]) <= 6400 and absi(s[5]-s[2]) <= 6400 and absi(s[4]-s[1]) <= 3200

func _mark_height(tile: Tile, off: int, key: Vector3i, y: float) -> void:
    if tile.data[off+3] == 0:
        tile.data[off+3] = clampi(1 + roundi((y-key.y*LAYER_HEIGHT)*254.0/LAYER_HEIGHT), 1, 255)
    tile.revision = _serial

func _bank_cell(cx: int, cz: int, y: float, units: int) -> void:
    if units <= 0:
        return
    var off := _offset(cx, cz)
    var key := _surface_key(cx, cz, y, off)
    var tile := _editable(key)
    _raise_bank(tile, off, key, y, units)

func _raise_bank(tile: Tile, off: int, key: Vector3i, y: float, units: int) -> void:
    if units > 0:
        _mark_height(tile, off, key, y)
        tile.data[off+2] = mini(255, tile.data[off+2] + units)

# Conserve the measured deposit across neighbouring cell centres. Rounding
# a narrow bank to the nearest cell made an angled shoulder visibly hop.
func _deposit(pos: Vector2, y: float, units: int) -> void:
    if units <= 0:
        return
    var u := pos.x / CELL - 0.5
    var v := pos.y / CELL - 0.5
    var cx := floori(u)
    var cz := floori(v)
    var row1 := roundi(units * (v-cz))
    var row0 := units - row1
    var right0 := roundi(row0 * (u-cx))
    var right1 := roundi(row1 * (u-cx))
    # Most splats fit inside a single grid with no other surface in
    # reach. Resolve its address once for all four contributions.
    var key := _key(cx, cz, y)
    var adjacent := key + Vector3i(0, -1 if y - key.y*LAYER_HEIGHT < LAYER_HEIGHT*0.5 else 1, 0)
    if (cx & (CELLS-1)) < CELLS-1 and (cz & (CELLS-1)) < CELLS-1 and not _tiles.has(adjacent):
        var off := _offset(cx, cz)
        var tile := _editable(key)
        _raise_bank(tile, off, key, y, row0-right0)
        _raise_bank(tile, off+4, key, y, right0)
        _raise_bank(tile, off+4*CELLS, key, y, row1-right1)
        _raise_bank(tile, off+4*(CELLS+1), key, y, right1)
        return
    _bank_cell(cx, cz, y, row0-right0)
    _bank_cell(cx+1, cz, y, right0)
    _bank_cell(cx, cz+1, y, row1-right1)
    _bank_cell(cx+1, cz+1, y, right1)

## Integrate the rolling footprint over the segment, rather than applying a
## fixed dose on every physics tick. A stopped tyre only digs under wheelspin.
## Input: 6 cm coordinates, half-width/radius mm, load, signed lateral, churn,
## rolling yaw in centidegrees (0 = +Z, +90 degrees = +X).
func apply_stamp(s: PackedInt32Array) -> float:
    if not valid_stamp(s):
        return 0.0
    var from := Vector3(s[0], s[1], s[2]) * 0.01
    var to := Vector3(s[3], s[4], s[5]) * 0.01
    var path := Vector2(to.x-from.x, to.z-from.z)
    var length := path.length()
    if length < 0.005 and s[10] < 128:
        return 0.0
    _serial += 1
    _applied += 1
    var yaw := deg_to_rad(float(s[11]) * 0.01)
    var rolling := Vector2(sin(yaw), cos(yaw))
    var along := path / length if length >= 0.005 else rolling
    var across := Vector2(along.y, -along.x)
    var right := Vector2(rolling.y, -rolling.x)
    var half_width := float(s[6]) * 0.001
    var half_patch := clampf(float(s[7]) * 0.00049, 0.072, 0.27)
    var width := absf(right.dot(across))*half_width + absf(rolling.dot(across))*half_patch
    var footprint := 2.0 * (absf(rolling.dot(along))*half_patch + absf(right.dot(along))*half_width)
    var half_length := footprint * 0.5
    var pressure := float(s[8]) / 255.0
    var churn := float(s[10]) / 255.0
    var lateral := float(s[9]) / 127.0
    var target := 140.0 + 115.0*smoothstep(0.18, 0.72, churn)
    var cut := 0.31 + 0.22*pressure + 0.30*churn
    var pack := 0.43 + 0.37*pressure
    var shoulder := width + CELL * 0.80
    var bank_dir := across if across.dot(right) >= 0 else -across
    var bank_bias := clampf(0.50 + 0.42*lateral, 0.08, 0.92)
    var moved := 0.0
    var coverage := 0.0
    var start := Vector2(from.x, from.z)
    # Traverse short strips to bound work by length, including diagonal moves.
    var z0 := start.y + minf(0.0, path.y) - absf(along.y)*half_length - absf(across.y)*width - CELL
    var z1 := start.y + maxf(0.0, path.y) + absf(along.y)*half_length + absf(across.y)*width + CELL
    var near_x := minf(start.x, to.x)
    var far_x := maxf(start.x, to.x)
    var pad_x := absf(along.x)*half_length + absf(across.x)*width + CELL
    for cz in range(floori(z0/CELL), floori(z1/CELL)+1):
        var z := (cz+0.5)*CELL
        var xa := near_x-pad_x
        var xb := far_x+pad_x
        if absf(along.y) > 0.15:
            var xline := start.x + (z-start.y)*along.x/along.y
            var extent := (width + CELL) / absf(along.y)
            xa = maxf(xa, xline-extent)
            xb = minf(xb, xline+extent)
        for cx in range(floori(xa/CELL), floori(xb/CELL)+1):
            var p := Vector2((cx+0.5)*CELL, z)
            var d := p-start
            var cross_distance := absf(d.dot(across))
            var edge := clampf((width + CELL*0.5 - cross_distance)/CELL, 0.0, 1.0)
            if edge <= 0:
                continue
            var proj := d.dot(along)
            var overlap := maxf(0.0, minf(length, proj+half_length) - maxf(0, proj-half_length)) / footprint
            if length < 0.005 and absf(proj) < half_length:
                overlap = 0.12 * churn
            var amount := edge * overlap
            if amount < 0.008:
                continue
            var y := lerpf(from.y, to.y, clampf(proj/maxf(length, 0.0001), 0.0, 1.0))
            var off := _offset(cx, cz)
            var key := _surface_key(cx, cz, y, off)
            var tile := _editable(key)
            var old_cut := tile.data[off]
            var old_bank := tile.data[off+2]
            # Survival fractions compose: two half footprints give the
            # same change as one full footprint at a stamp boundary.
            var bank_cut := roundi(old_bank * (1.0 - pow(1.0-(0.50+0.42*churn),amount)))
            var rut_cut := maxi(0, roundi((target-old_cut) * (1.0-pow(1.0-cut,amount))))
            var packing := roundi((255-tile.data[off+1]) * (1.0-pow(1.0-pack,amount)))
            coverage += amount
            if bank_cut == 0 and rut_cut == 0 and packing == 0:
                continue
            _mark_height(tile, off, key, y)
            tile.data[off] = mini(255, old_cut+rut_cut)
            tile.data[off+1] = mini(255, tile.data[off+1]+packing)
            tile.data[off+2] -= bank_cut
            # Compression densifies part of the pack. Only snow displaced by
            # this pass feeds the shoulders and the particle system.
            var displaced := bank_cut + rut_cut * (INITIAL_DEPTH_MM/BANK_RANGE_MM) * (0.17+0.64*churn)
            moved += displaced
            var center := start + along * proj
            _deposit(center + bank_dir * shoulder, y, roundi(displaced*bank_bias))
            _deposit(center - bank_dir * shoulder, y, roundi(displaced*(1.0-bank_bias)))
    var removed := clampf(moved / maxf(coverage*112.0,0.0001),0.0,1.0)
    if removed > 0.001:
        Profile.stamp(self,start,start+path,from.y,to.y,width,bank_dir,bank_bias,removed)
    _trim()
    return removed

## Sorted keys make a snapshot byte-comparable across cache residency and
## reconstruction. Imported bytes are size-limited and validated before swap.
func snapshot(with_profile := false) -> Dictionary:
    var chunks := {}
    var keys := _tiles.keys()
    keys.sort()
    for key: Vector3i in keys:
        var tile: Tile = _tiles[key]
        chunks[key] = tile.data.compress(CODEC) if not tile.data.is_empty() else tile.compressed
    var result := {"v":1, "chunks":chunks}
    if with_profile:
        var profiles := {}
        for key: Vector3i in keys:
            var tile: Tile = _tiles[key]
            if not tile.profile.is_empty():
                profiles[key] = tile.profile.compress(CODEC)
            elif not tile.packed_profile.is_empty():
                profiles[key] = tile.packed_profile
        result.profiles = profiles
    return result

func restore(payload: Dictionary) -> bool:
    if payload.get("v") != 1 or not payload.get("chunks") is Dictionary:
        return false
    var chunks: Dictionary = payload.chunks
    if chunks.size() > MAX_IMPORT_TILES:
        return false
    var total := 0
    for key: Variant in chunks:
        if not key is Vector3i or absi(key.x) > 125001 or absi(key.z) > 125001 or absi(key.y) > 1000001:
            return false
        if not chunks[key] is PackedByteArray:
            return false
        var bytes: PackedByteArray = chunks[key]
        total += bytes.size()
        if bytes.is_empty() or bytes.size() > TILE_BYTES+1024 or total > MAX_IMPORT_BYTES:
            return false
        if bytes.decompress(TILE_BYTES, CODEC).size() != TILE_BYTES:
            return false
    var profiles: Variant = payload.get("profiles",{})
    if not profiles is Dictionary or profiles.size() > chunks.size():
        return false
    var profile_size := 0
    for k: Variant in profiles:
        if not chunks.has(k) or not profiles[k] is PackedByteArray:
            return false
        var encoded: PackedByteArray = profiles[k]
        profile_size += encoded.size()
        if encoded.is_empty() or encoded.size() > Profile.BYTES+1024 or profile_size > MAX_IMPORT_BYTES:
            return false
        if encoded.decompress(Profile.BYTES,CODEC).size() != Profile.BYTES:
            return false
    reset()
    for key: Vector3i in chunks:
        var tile := Tile.new()
        tile.compressed = chunks[key].duplicate()
        tile.packed_profile = profiles.get(key,PackedByteArray()).duplicate()
        tile.revision = _serial
        _register(key, tile)
    return true

func stats() -> Dictionary:
    var cold_bytes := 0
    var profile_bytes_used := 0
    for tile: Tile in _tiles.values():
        cold_bytes += tile.compressed.size()
        profile_bytes_used += tile.profile.size() + tile.packed_profile.size()
    return {"profile_bytes":profile_bytes_used, "chunks":_tiles.size(), "active_chunks":_hot.size(), "compressed_chunks":_tiles.size()-_hot.size(),
        "resident_bytes":_hot.size()*TILE_BYTES, "compressed_bytes":cold_bytes, "applied_stamps":_applied,
        "initial_depth_mm":INITIAL_DEPTH_MM, "cell_mm":1000*CELL}
