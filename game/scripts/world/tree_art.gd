extends RefCounted
## VISUALS 2.0 vegetation meshes: crowns built from many small opaque leaf blades over a
## dark core instead of smooth cones and balls. No alpha, no textures, one surface and the
## same vertex format as before (COLOR = shade x instance colour, UV.x = foliage mask), so
## spacing, wind, roadside merging and winter cover work unchanged.
## Meshes are one unit tall. Each carries its own coarser index list as a mesh LOD, so a
## distant forest costs about as much as the old cones, without extra nodes or draws.
## Shape names and crown radii follow terrain_scenery.gd SPECIES / CROWN.
const DEV = preload("res://scripts/dev_settings.gd")
const RQ = preload("res://scripts/lighting/render_quality.gd")
const BARK := Color(0.30, 0.22, 0.16)
## Mesh LOD errors in metres for a tree of about 14 m. Godot compares them with the node's
## scale (1 here), not with the MultiMesh instance scale. At 1080p the chase camera
## switches near 80 m and 220 m.
const LOD_ERROR: Array[float] = [0.09, 0.24]

## -1 = previous meshes (LOW, legacy options, SURFACE POLISH off), 1 = MEDIUM, 2 = HIGH, 3 = ULTRA.
static func level() -> int:
    if not bool(DEV.get_value("developer", "surface_polish", true)):
        return -1
    var option := DEV.render_quality()
    if option < DEV.RENDER_PROFILE_BASE:
        return -1
    var profile: int = RQ.Profile.AUTO if option >= DEV.RENDER_LAB_BASE else option - DEV.RENDER_PROFILE_BASE
    var tier := (RQ.auto_profile() if profile == RQ.Profile.AUTO else profile) - RQ.Profile.LOW
    return tier if tier >= 1 else -1

static func has_shape(shape: String) -> bool:
    return shape in ["voxel", "pads", "spire", "tiers", "umbrella", "round", "round_small", "bush", "lean", "mat"]

## part: "" = whole plant, "wood" or "leaves" for separate materials.
static func mesh(shape: String, variant: int, tier: int, part: String = "") -> ArrayMesh:
    var b := Builder.new()
    b.rng.seed = 9241 + shape.hash() + variant * 7919
    b.density = {1: 0.55, 2: 1.0, 3: 1.35}.get(tier, 1.0)
    b.part = part
    match shape:
        "voxel": _voxel(b)
        "pads": _pads(b)
        "spire": _skirts(b, 12 if tier > 1 else 9, 0.19, 0.10, 0.62, 0.35)
        "tiers": _skirts(b, 10 if tier > 1 else 8, 0.222, 0.09, 1.0, 0.62)
        "umbrella": _umbrella(b)
        "round": _round(b)
        "round_small": _round_small(b)
        "bush": _bush(b)
        "lean": _lean(b)
        "mat": _mat(b)
    return b.commit()

## Conifer: overlapping skirts of drooping branches around a dark core.
static func _skirts(b: Builder, tiers: int, radius: float, base: float, droop: float, lift: float) -> void:
    b.trunk(Vector3.ZERO, Vector3(0, base + 0.10, 0), 0.022, 0.018, 6)
    b.core_cone(Vector3(0, base + 0.05, 0), radius * 0.40, 0.90 - base, 7)
    var turn := b.rng.randf() * TAU
    for t in tiers:
        var f := float(t) / float(tiers)
        var r := radius * pow(1.0 - f, 0.86) + 0.012
        var y := base + (1.0 - base) * (f * 0.94 + 0.02)
        var count := maxi(6, int(round((15.0 - 7.0 * f) * (0.70 + 0.30 * b.density))))
        turn += 0.9
        for k in count:
            var a := turn + TAU * (float(k) + b.rng.randf_range(-0.22, 0.22)) / float(count)
            var out := Vector3(cos(a), 0, sin(a))
            var reach := r * b.rng.randf_range(0.82, 1.10)
            var drop := reach * droop * b.rng.randf_range(0.55, 0.85)
            var tone := lerpf(0.72, 1.0, f) * b.rng.randf_range(0.86, 1.10)
            b.branch(Vector3(0, y + reach * lift, 0), out, reach, drop, reach * 0.27, tone, k % 2 == 0)
    b.blade(Vector3(0, 0.955, 0), Vector3.UP, 0.075, 0.016, Vector3(0.3, 0.9, 0.2), 0.8, 1.1, 0)

static func _round(b: Builder) -> void:
    b.trunk(Vector3.ZERO, Vector3(0.012, 0.40, 0.0), 0.040, 0.026, 7)
    var lobes: Array = [[Vector3(0, 0.70, 0), 0.225], [Vector3(0.14, 0.56, 0.05), 0.165], [Vector3(-0.12, 0.58, 0.09), 0.170],
        [Vector3(-0.03, 0.55, -0.15), 0.170], [Vector3(0.08, 0.83, -0.05), 0.150]]
    for lobe in lobes:
        var c: Vector3 = lobe[0]
        c += Vector3(b.rng.randf_range(-0.03, 0.03), b.rng.randf_range(-0.03, 0.03), b.rng.randf_range(-0.03, 0.03))
        if c.y < 0.65:
            b.trunk(Vector3(0.008, 0.30, 0), c, 0.018, 0.007, 5)
        b.crown(c, Vector3(lobe[1], float(lobe[1]) * 0.86, lobe[1]), 78, 0.072, Vector3(0, 0.62, 0), 0.40)

static func _round_small(b: Builder) -> void:
    b.trunk(Vector3.ZERO, Vector3(0, 0.56, 0), 0.032, 0.022, 6)
    b.crown(Vector3(0, 0.74, 0), Vector3(0.20, 0.21, 0.20), 88, 0.080, Vector3(0, 0.70, 0), 0.30)
    b.crown(Vector3(0.07, 0.62, 0.05), Vector3(0.15, 0.13, 0.15), 40, 0.072, Vector3(0, 0.70, 0), 0.30)

static func _umbrella(b: Builder) -> void:
    # Scots pine: a bare red trunk, a few limbs and flat needle clouds on top.
    var warm := Color(0.55, 0.32, 0.20)
    var bend := Vector3(b.rng.randf_range(-0.03, 0.03), 0, b.rng.randf_range(-0.03, 0.03))
    b.trunk(Vector3.ZERO, Vector3(0, 0.45, 0) + bend * 0.5, 0.026, 0.021, 6)
    b.trunk(Vector3(0, 0.45, 0) + bend * 0.5, Vector3(0, 0.80, 0) + bend, 0.021, 0.010, 6, warm)
    for lobe in [[Vector3(0, 0.89, 0), 0.17], [Vector3(0.12, 0.79, 0.05), 0.135], [Vector3(-0.12, 0.75, 0.04), 0.13], [Vector3(0.01, 0.70, -0.13), 0.12]]:
        var c: Vector3 = lobe[0] + bend
        b.trunk(Vector3(0, c.y - 0.12, 0) + bend, c, 0.010, 0.004, 4, warm)
        b.crown(c, Vector3(lobe[1], float(lobe[1]) * 0.50, lobe[1]), 40, 0.072, Vector3(0, 0.76, 0), 0.30)

static func _pads(b: Builder) -> void:
    # Niwaki pine: a leaning trunk carrying cloud-pruned pads.
    var p := Vector3.ZERO
    var a := b.rng.randf() * TAU
    for k in 5:
        var next := p + Vector3(cos(a) * 0.055, 0.17, sin(a) * 0.055)
        b.trunk(p, next, 0.036 - k * 0.005, 0.031 - k * 0.005, 6)
        if k >= 1:
            var out := Vector3(cos(a + PI * 0.7), 0, sin(a + PI * 0.7))
            var c := next + out * (0.20 - k * 0.025) + Vector3(0, 0.02, 0)
            b.trunk(next, c, 0.012, 0.006, 4)
            var r := 0.215 - k * 0.018
            b.crown(c, Vector3(r, r * 0.30, r * 0.9), 40, 0.062, c, 0.22)
        a += 2.1 + b.rng.randf_range(-0.3, 0.3)
        p = next
    b.crown(p + Vector3(0, 0.03, 0), Vector3(0.15, 0.06, 0.15), 34, 0.060, p, 0.22)

static func _bush(b: Builder) -> void:
    for lobe in [[Vector3(0, 0.44, 0), 0.40], [Vector3(0.28, 0.30, 0.12), 0.29], [Vector3(-0.24, 0.32, -0.14), 0.30]]:
        b.crown(lobe[0], Vector3(lobe[1], float(lobe[1]) * 0.95, lobe[1]), 17, 0.24, Vector3(0, 0.30, 0), 0.60, 5, 3)

static func _lean(b: Builder) -> void:
    b.trunk(Vector3.ZERO, Vector3(0.13, 0.50, 0), 0.050, 0.032, 6)
    for lobe in [[Vector3(0.12, 0.66, 0.02), 0.24], [Vector3(0.36, 0.72, -0.03), 0.23], [Vector3(0.56, 0.68, 0.04), 0.15]]:
        var c: Vector3 = lobe[0]
        b.trunk(Vector3(0.12, 0.47, 0), c, 0.018, 0.006, 4)
        b.crown(c, Vector3(lobe[1], float(lobe[1]) * 0.52, float(lobe[1]) * 0.85), 44, 0.095, Vector3(0.1, 0.58, 0), 0.35)

static func _mat(b: Builder) -> void:
    # Ferns and dwarf pine: arching fronds from a few crowns.
    for s in 5:
        var root := Vector3(b.rng.randf_range(-0.75, 0.75), 0.02, b.rng.randf_range(-0.6, 0.6))
        var count := int(9 * (0.7 + 0.3 * b.density))
        var turn := b.rng.randf() * TAU
        for k in count:
            var a := turn + TAU * float(k) / count
            var out := Vector3(cos(a), 0, sin(a))
            var reach := b.rng.randf_range(0.48, 0.80)
            b.frond(root, out, reach, b.rng.randf_range(0.34, 0.60), reach * 0.17, b.rng.randf_range(0.82, 1.08))

## Pixel cherry blossom (docs/ART_DIRECTION.md): the voxel crown of the approved look at
## twice the resolution, on real branches, with only the outer faces and soft inner shade.
static func _voxel(b: Builder) -> void:
    b.trunk(Vector3.ZERO, Vector3(0.02, 0.26, 0.01), 0.042, 0.030, 6)
    var lobes: Array = [[Vector3(0, 0.76, 0), Vector3(0.27, 0.20, 0.27)]]
    var turn := b.rng.randf() * TAU
    for k in 4:
        var a := turn + TAU * (k + b.rng.randf_range(-0.18, 0.18)) / 4.0
        var c := Vector3(cos(a) * 0.235, b.rng.randf_range(0.56, 0.70), sin(a) * 0.235)
        lobes.append([c, Vector3(0.20, 0.135, 0.20) * b.rng.randf_range(0.88, 1.12)])
        b.trunk(Vector3(0.02, 0.24, 0.01), c * Vector3(0.62, 0.86, 0.62), 0.021, 0.009, 5)
        b.trunk(c * Vector3(0.62, 0.86, 0.62), c, 0.009, 0.004, 4)
    var s := 0.068 if b.density >= 1.0 else 0.088
    var cells := {}
    var n := int(ceil(0.62 / s))
    for x in range(-n, n + 1):
        for z in range(-n, n + 1):
            for y in range(int(0.34 / s), int(1.02 / s)):
                var p := Vector3(x, y, z) * s
                var inside := 9.0
                for lobe in lobes:
                    inside = minf(inside, ((p - lobe[0]) / lobe[1]).length())
                # A ragged edge and airy gaps between the lobes.
                if inside < 1.0 and (inside < 0.72 or b.rng.randf() < 1.45 - inside * 1.1):
                    cells[Vector3i(x, y, z)] = inside
    # A few loose blossoms on the outline.
    for cell: Vector3i in cells.keys():
        var depth: float = cells[cell]
        var c := Vector3(cell) * s
        var open := 0
        for d: Vector3i in [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.DOWN]:
            open += 0 if cells.has(cell + d) else 1
        if open == 0:
            continue
        var height := clampf((c.y - 0.44) / 0.46, 0.0, 1.0)
        var tone := lerpf(0.62, 1.0, height) * lerpf(0.78, 1.0, smoothstep(0.45, 0.95, depth)) * b.rng.randf_range(0.90, 1.08)
        var tint := Color(1.0, lerpf(0.86, 1.05, height), lerpf(0.93, 1.03, height)) * tone
        b.voxel(c, s * b.rng.randf_range(0.46, 0.53), cells, cell, tint, Vector3(0, 0.62, 0), depth > 0.55)

class Builder:
    var rng := RandomNumberGenerator.new()
    var density := 1.0
    var part := ""
    var pos := PackedVector3Array()
    var nrm := PackedVector3Array()
    var col := PackedColorArray()
    var uv := PackedVector2Array()
    ## Triangles by the coarsest LOD that still draws them (2 = always).
    var keep: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]

    func _v(p: Vector3, n: Vector3, c: Color, leaf: float) -> int:
        pos.append(p)
        nrm.append(n)
        col.append(Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)))
        uv.append(Vector2(leaf, 0.0))
        return pos.size() - 1

    func _tri(a: int, b: int, c: int, lod: int) -> void:
        var n := (pos[b] - pos[a]).cross(pos[c] - pos[a])
        if n.dot(nrm[a] + nrm[b] + nrm[c]) > 0.0:
            keep[lod].append_array([a, c, b])
        else:
            keep[lod].append_array([a, b, c])

    func trunk(a: Vector3, b: Vector3, r0: float, r1: float, sides: int, bark := BARK) -> void:
        if part == "leaves":
            return
        var axis := (b - a).normalized()
        var u := axis.cross(Vector3(0.3, 0.1, 1.0)).normalized()
        var w := axis.cross(u)
        var ring: Array[int] = []
        for k in sides + 1:
            var t := TAU * float(k) / float(sides)
            var d := u * cos(t) + w * sin(t)
            var tone := 0.82 + 0.18 * sin(t * 3.0)
            ring.append(_v(a + d * r0, d, bark * tone * 0.80, 0.0))
            ring.append(_v(b + d * r1, d, bark * tone, 0.0))
        for k in sides:
            var i := k * 2
            _tri(ring[i], ring[i + 2], ring[i + 3], 2 if k % 2 == 0 or r0 > 0.02 else 1)
            _tri(ring[i], ring[i + 3], ring[i + 1], 2 if k % 2 == 0 or r0 > 0.02 else 1)

    func core_cone(base: Vector3, r: float, h: float, sides: int) -> void:
        if part == "wood":
            return
        for k in sides:
            var a0 := TAU * float(k) / sides
            var a1 := TAU * float(k + 1) / sides
            var d0 := Vector3(cos(a0), 0.35, sin(a0)).normalized()
            var d1 := Vector3(cos(a1), 0.35, sin(a1)).normalized()
            _tri(_v(base + Vector3(cos(a0), 0, sin(a0)) * r, d0, Color(0.50, 0.50, 0.50), 1.0),
                _v(base + Vector3(cos(a1), 0, sin(a1)) * r, d1, Color(0.50, 0.50, 0.50), 1.0),
                _v(base + Vector3(0, h, 0), ((d0 + d1) * 0.5).normalized(), Color(0.62, 0.62, 0.62), 1.0), 2)

    ## One conifer branch: a drooping, tapered leaf with a raised spine.
    func branch(root: Vector3, out: Vector3, reach: float, drop: float, half: float, tone: float, always: bool) -> void:
        if part == "wood":
            return
        var side := Vector3(-out.z, 0, out.x)
        var mid := root + out * reach * 0.58 - Vector3(0, drop * 0.46, 0)
        var tip := root + out * reach - Vector3(0, drop, 0)
        var n := (out * 0.62 + Vector3.UP * 0.75).normalized()
        var nl := (n - side * 0.55).normalized()
        var nr := (n + side * 0.55).normalized()
        var dark := Color.WHITE * tone * 0.46
        var body := Color.WHITE * tone * 0.80
        var bright := Color.WHITE * tone * 1.06
        var a := _v(root + out * reach * 0.12, n, dark, 1.0)
        var l := _v(mid - side * half - Vector3(0, half * 0.38, 0), nl, body, 1.0)
        var r := _v(mid + side * half - Vector3(0, half * 0.38, 0), nr, body, 1.0)
        var c := _v(mid, n, body, 1.0)
        var t := _v(tip, n, bright, 1.0)
        var lod := 2 if always else 1
        _tri(a, l, c, lod)
        _tri(a, c, r, lod)
        _tri(l, t, c, lod)
        _tri(c, t, r, lod)

    func frond(root: Vector3, out: Vector3, reach: float, height: float, half: float, tone: float) -> void:
        var side := Vector3(-out.z, 0, out.x)
        var mid := root + out * reach * 0.5 + Vector3(0, height, 0)
        var tip := root + out * reach + Vector3(0, height * 0.55, 0)
        var n := (out * 0.35 + Vector3.UP).normalized()
        var a := _v(root, n, Color.WHITE * tone * 0.45, 1.0)
        var l := _v(mid - side * half, (n - side * 0.4).normalized(), Color.WHITE * tone * 0.85, 1.0)
        var r := _v(mid + side * half, (n + side * 0.4).normalized(), Color.WHITE * tone * 0.85, 1.0)
        var t := _v(tip, n, Color.WHITE * tone * 1.06, 1.0)
        _tri(a, l, r, 2)
        _tri(l, t, r, 2)

    ## Leaf blade: a small kite. Its normal follows the crown, not the blade, so the
    ## foliage shades as one soft volume.
    func blade(p: Vector3, dir: Vector3, length: float, half: float, normal: Vector3, low: float, high: float, lod: int) -> void:
        if part == "wood":
            return
        var side := dir.cross(normal + Vector3(0.01, 0.02, 0.0)).normalized()
        var n := normal.normalized()
        var a := _v(p - dir * length * 0.40, n, Color.WHITE * low, 1.0)
        var l := _v(p + side * half, (n + side * 0.35).normalized(), Color.WHITE * (low + high) * 0.5, 1.0)
        var r := _v(p - side * half, (n - side * 0.35).normalized(), Color.WHITE * (low + high) * 0.5, 1.0)
        var t := _v(p + dir * length * 0.60, n, Color.WHITE * high, 1.0)
        _tri(a, l, t, lod)
        _tri(a, t, r, lod)

    ## A leafy lobe: dark core plus blades on a spiral over its surface.
    func crown(c: Vector3, radii: Vector3, count: int, size: float, heart: Vector3, droop: float,
            seg: int = 7, rings: int = 4) -> void:
        if part == "wood":
            return
        _core(c, radii * 0.82, seg, rings)
        var total := maxi(8, int(count * density))
        var spin := rng.randf() * TAU
        for k in total:
            var y := 1.0 - 2.0 * (float(k) + 0.5) / float(total)
            # The underside needs fewer leaves.
            if y < -0.72:
                continue
            var ring := sqrt(1.0 - y * y)
            var a := spin + float(k) * 2.399963
            var d := Vector3(cos(a) * ring, y, sin(a) * ring)
            var p := c + d * radii * rng.randf_range(0.86, 1.06)
            var tangent := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
            var dir := (d * 0.62 + tangent * 0.95 - Vector3(0, droop * 0.55, 0)).normalized()
            var normal := ((p - heart).normalized() * 0.55 + d * 0.65 + Vector3(0, 0.22, 0)).normalized()
            var light := (0.60 + 0.34 * clampf(0.5 + 0.5 * d.y + (p.y - heart.y) * 0.6, 0.0, 1.0)) * rng.randf_range(0.84, 1.14)
            var s := size * rng.randf_range(0.78, 1.28)
            blade(p, dir, s * 1.5, s * 0.48, normal, light * 0.70, light * 1.12, 1 if k % 3 == 0 else 0)

    func _core(c: Vector3, radii: Vector3, seg: int, rings: int) -> void:
        var grid: Array = []
        for r in rings + 1:
            var row: Array[int] = []
            var phi := PI * float(r) / float(rings)
            for k in seg:
                var th := TAU * (float(k) + 0.5 * float(r % 2)) / float(seg)
                var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
                var j := rng.randf_range(0.90, 1.10) if r > 0 and r < rings else 1.0
                row.append(_v(c + d * radii * j, d, Color.WHITE * (0.40 + 0.30 * (0.5 + 0.5 * d.y)), 1.0))
            grid.append(row)
        for r in rings:
            for k in seg:
                if r > 0:
                    _tri(grid[r][k], grid[r][(k + 1) % seg], grid[r + 1][(k + 1) % seg], 2)
                if r < rings - 1:
                    _tri(grid[r][k], grid[r + 1][(k + 1) % seg], grid[r + 1][k], 2)

    func voxel(c: Vector3, half: float, cells: Dictionary, cell: Vector3i, tint: Color, heart: Vector3, fine: bool) -> void:
        if part == "wood":
            return
        var round_n := (c - heart).normalized()
        for d: Vector3i in [Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.BACK, Vector3i.FORWARD, Vector3i.DOWN]:
            if cells.has(cell + d):
                continue
            var n := Vector3(d)
            var u := Vector3(n.y, n.z, n.x)
            var w := n.cross(u)
            var face := {Vector3i.UP: 1.0, Vector3i.DOWN: 0.60}.get(d, 0.84) as float
            var shaded := (n * 0.72 + round_n * 0.45).normalized()
            var o := c + n * half
            var i0 := _v(o + (-u - w) * half, shaded, tint * face, 1.0)
            var i1 := _v(o + (u - w) * half, shaded, tint * face, 1.0)
            var i2 := _v(o + (u + w) * half, shaded, tint * face * 1.03, 1.0)
            var i3 := _v(o + (-u + w) * half, shaded, tint * face, 1.0)
            var lod := 2 if fine or d == Vector3i.UP else 1
            _tri(i0, i1, i2, lod)
            _tri(i0, i2, i3, lod)

    func commit() -> ArrayMesh:
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = pos
        arrays[Mesh.ARRAY_NORMAL] = nrm
        arrays[Mesh.ARRAY_COLOR] = col
        arrays[Mesh.ARRAY_TEX_UV] = uv
        var far := keep[2].duplicate()
        var mid := keep[2].duplicate()
        mid.append_array(keep[1])
        var full := mid.duplicate()
        full.append_array(keep[0])
        arrays[Mesh.ARRAY_INDEX] = full
        var lods := {}
        if mid.size() > 0 and mid.size() < full.size():
            lods[LOD_ERROR[0]] = mid
        if far.size() > 0 and far.size() < mid.size():
            lods[LOD_ERROR[1]] = far
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
        return mesh
