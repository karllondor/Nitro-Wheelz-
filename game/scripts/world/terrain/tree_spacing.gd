extends RefCounted
class_name NitroTreeSpacing
## v0.1.63 (task 03, owner QA: "several trees overlap at almost the same
## position"): deterministic minimum separation between trees, shared by the
## CLASSIC terrain scenery and the FOREST LAB scatter.
##
## Two trees conflict when their trunks are closer than
##     separation(ra, rb) = max(MIN_SEP_M, SEP_K * (ra + rb))
## with r = the crown radius of the species' shape x height x width factor,
## so a big round crown keeps more room than a slim cedar spire (canopies
## may touch / interlock slightly, they never stand inside each other).
##
## Order-independent and chunk-safe: every candidate gets a priority hashed
## from its own position + the world seed. A candidate is kept when no
## conflicting, higher-priority candidate is kept, evaluated to a fixed odd
## depth (accepted_d(c) = no higher conflicting h with accepted_{d-1}(h),
## accepted_0 = true). Odd depths never keep two conflicting trees, the
## answer only needs candidates within DEPTH x the largest separation, and a
## chunk sees its eight neighbours' candidates (halo), so both chunks along
## a border reach the same decision whichever is built first or rebuilt
## alone after a road edit. Neighbour lookups use a uniform spatial hash.
const SEP_K: float = 0.7
const MIN_SEP_M: float = 1.6
const DEPTH: int = 3

static func separation(ra: float, rb: float) -> float:
    return maxf(MIN_SEP_M,SEP_K*(ra+rb))

static func priority(x: float, z: float, salt: int) -> int:
    return hash(Vector3i(roundi(x*32.0),roundi(z*32.0),salt)) & 0x7fffffff

## own / halo: Arrays of Dictionaries with "p" (Vector2 XZ), "r" (crown
## radius, m) and "pri" (int). Returns one flag per `own` entry (1 = keep).
static func resolve(own: Array, halo: Array, own_rect: Rect2 = Rect2()) -> PackedByteArray:
    var keep := PackedByteArray()
    keep.resize(own.size())
    keep.fill(1)
    if own.is_empty():
        return keep
    var max_r: float = 0.0
    for c in own:
        max_r = maxf(max_r,float(c["r"]))
    for c2 in halo:
        max_r = maxf(max_r,float(c2["r"]))
    var max_sep: float = separation(max_r,max_r)
    var all: Array = own.duplicate()
    if own_rect.size != Vector2.ZERO:
        # Only halo trees that can influence an own tree within DEPTH hops.
        var reach: Rect2 = own_rect.grow(max_sep*float(DEPTH+1))
        for c3 in halo:
            if reach.has_point(c3["p"]):
                all.append(c3)
    else:
        all.append_array(halo)
    var cell: float = maxf(max_sep,4.0)
    var grid: Dictionary = {}
    for i in range(all.size()):
        var p: Vector2 = all[i]["p"]
        var key := Vector2i(int(floor(p.x/cell)),int(floor(p.y/cell)))
        if not grid.has(key):
            grid[key] = PackedInt32Array()
        var arr: PackedInt32Array = grid[key]
        arr.append(i)
        grid[key] = arr
    var higher: Dictionary = {}          # i -> PackedInt32Array of conflicting higher-priority indices
    var memo: Dictionary = {}
    for i2 in range(own.size()):
        keep[i2] = 1 if _accepted(i2,DEPTH,all,grid,cell,higher,memo) else 0
    return keep

static func _higher_of(i: int, all: Array, grid: Dictionary, cell: float, higher: Dictionary) -> PackedInt32Array:
    if higher.has(i):
        return higher[i]
    var out := PackedInt32Array()
    var ci: Dictionary = all[i]
    var p: Vector2 = ci["p"]
    var r: float = float(ci["r"])
    var pri: int = int(ci["pri"])
    var cx: int = int(floor(p.x/cell))
    var cz: int = int(floor(p.y/cell))
    for dz in range(-1,2):
        for dx in range(-1,2):
            var key := Vector2i(cx+dx,cz+dz)
            if not grid.has(key):
                continue
            for j in (grid[key] as PackedInt32Array):
                if j == i:
                    continue
                var cj: Dictionary = all[j]
                var q: Vector2 = cj["p"]
                var sep: float = separation(r,float(cj["r"]))
                if p.distance_squared_to(q) >= sep*sep:
                    continue
                var pj: int = int(cj["pri"])
                if pj > pri or (pj == pri and (q.x > p.x or (q.x == p.x and q.y > p.y))):
                    out.append(j)
    higher[i] = out
    return out

static func _accepted(i: int, depth: int, all: Array, grid: Dictionary, cell: float, higher: Dictionary,
        memo: Dictionary) -> bool:
    if depth <= 0:
        return true
    var key: int = i*8+depth
    if memo.has(key):
        return memo[key]
    var ok: bool = true
    for j in _higher_of(i,all,grid,cell,higher):
        if _accepted(j,depth-1,all,grid,cell,higher,memo):
            ok = false
            break
    memo[key] = ok
    return ok
