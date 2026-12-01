extends RefCounted
## Provisional Park 2.0 masterplan. x east, z south, metres.
## Bump if changing solid scenery or another LAN-relevant layout input outside this data file.
const LAN_LAYOUT_REVISION := 3
const BOUNDS := Rect2(-354, -650, 716, 880)
const CIRCUIT_WIDTH := 14.0
const ENTRANCE := Vector2(-233, -193)
const EXIT := Vector2(225, -175)
const LOOP := [
    ENTRANCE, Vector2(-203, -190), Vector2(-147, -206), Vector2(-102, -176),
    Vector2(-66, -160), Vector2(-25, -185), Vector2(13, -214), Vector2(53, -194),
    Vector2(86, -158), Vector2(116, -177), Vector2(154, -207), Vector2(191, -204),
    EXIT, Vector2(254, -165), Vector2(280, -192), Vector2(291, -239),
    Vector2(272, -279), Vector2(236, -299), Vector2(142, -307), Vector2(42, -304),
    Vector2(-63, -299), Vector2(-144, -306), Vector2(-223, -304), Vector2(-267, -287),
    Vector2(-286, -255), Vector2(-287, -225), Vector2(-272, -200),
]
const ENTRY_LANE := [Vector2(-142, -107), Vector2(-162, -123), Vector2(-190, -158),
    Vector2(-247, -173), Vector2(-248, -188), ENTRANCE]
const EXIT_LANE := [EXIT, Vector2(232, -156), Vector2(221, -138), Vector2(195, -124), Vector2(150, -110)]
const STUNT_ACCESS := [Vector2(194, -50), Vector2(233, -84), Vector2(292, -102), Vector2(325, -139),
    Vector2(328, -301), Vector2(304, -341), Vector2(253, -358), Vector2(129, -358)]
const STUNT := Rect2(-135, -610, 278, 277)
const PARKING := Rect2(-315, -41, 116, 121)
const STATION := Rect2(189, -61, 116, 76)
const INDUSTRIAL := Rect2(174, 31, 172, 168)
const EAST_ACCESS := Rect2(143, -67, 57, 177)
const WEST_ACCESS := Rect2(-215, -35, 61, 105)
const NORTH_APRON := Rect2(-226, -116, 452, 54)
const PAVED := [STUNT, PARKING, STATION, INDUSTRIAL, EAST_ACCESS, WEST_ACCESS, NORTH_APRON]
const REPAIR := Rect2(269, -28, 8, 10)
const STOP_SPEED_MPS := 1.0
const STOP_SECONDS := 0.65
const CARDBOARD := Rect2(89, -457, 38, 63)
const RAMP_DIR := Vector2.UP
const RAMPS := [
    {"id": "small", "start": Vector2(-92, -449), "width": 6.0, "run": 7.0, "rise": 1.2,
        "approach": Rect2(-101, -449, 18, 85), "landing": Rect2(-103, -568, 22, 110)},
    {"id": "medium", "start": Vector2(-40, -448), "width": 8.0, "run": 10.0, "rise": 2.4,
        "approach": Rect2(-52, -448, 24, 91), "landing": Rect2(-54, -570, 28, 112)},
    {"id": "large", "start": Vector2(30, -449), "width": 10.0, "run": 14.0, "rise": 3.8,
        "approach": Rect2(16, -449, 28, 98), "landing": Rect2(14, -575, 32, 112)},
]

## Longest flight from the ramp lip (m), whatever the speed. The landing zones are
## ~110 m long, so the box stacks stand BEYOND this reach (BOX_REACH_M) and a jump
## can never clear them: the car lands, then drives or drifts into them.
const MAX_JUMP_M := 58.0
const BOX_REACH_M := 72.0
const STUNT_PROP_CAP := 96
const BOX_SIZE := Vector3(0.84, 0.72, 0.78)
const BARRIER_SIZE := Vector3(1.65, 0.53, 0.40)

## Stable array indices are the network IDs. Layer heights use one common carton.
static func stunt_props() -> Array[Dictionary]:
    var props: Array[Dictionary] = []
    var lip: Array[float] = []
    for ramp in RAMPS:
        lip.append(float(ramp.start.y) - float(ramp.run))
    # Small lane: three single cartons, staggered so a drift sweeps through them.
    for k in 3:
        props.append({"at":Vector3(-95.0+k*3.0,0.41,lip[0]-BOX_REACH_M-k*5.0),"group":-1,"barrier":false})
    for layer in 2:
        for row in 2:
            for lane in 2:
                props.append({"at":Vector3(-40.42+lane*0.85,0.41+layer*0.72,lip[1]-BOX_REACH_M-0.79*row),"group":1,"barrier":false})
    for layer in 2:
        for lane in 5:
            props.append({"at":Vector3(28.3+lane*0.85,0.41+layer*0.72,lip[2]-BOX_REACH_M-6.0),"group":2,"barrier":false})
    for layer in 3:
        for lane in 5-layer*2:
            props.append({"at":Vector3(103.3+(lane+layer)*0.85,0.41+layer*0.72,-431),"group":3,"barrier":false})
    for x in [98.0, 106.0, 115.0]:
        props.append({"at":Vector3(x,0.315,-411),"group":-1,"barrier":true})
    for k in YARD_BOX_STACKS.size():
        _pyramid(props, YARD_BOX_STACKS[k], 4 + k)
    return props

# ------------------------------------------------------------ CARGO RUN
## The container yard is a drift course built from real shipping containers
## (12.16 x 2.53 x 2.65 m). Lap (painted, one way): north lane east -> east lane
## south -> south lane west -> up the 8 m corridor through the island, under the
## TUNNEL (four containers laid across two container walls) -> north lane.
## Everything is axis-aligned so the planar contact solver can use plain rectangles.
const CONTAINER_LEN := 12.16
const CONTAINER_PITCH := 12.3
const CONTAINER_WIDTH := 2.53
const CONTAINER_HEIGHT := 2.65
const TUNNEL_CENTRE := Vector2(264.3, 114.0)
const TUNNEL_ROOFS := 4
const TUNNEL_ROOF_PITCH := 2.62
## Wall = {line, from, dir, n, vertical, stack}. `line` is the fixed coordinate of the
## wall centre line (z for a row along x, x for a column along z); `from` is where the
## first container's end starts, `dir` +1 / -1 along the axis, `n` the container count.
const YARD_WALLS := [
    {"line": 41.55, "from": 190.27, "dir": 1, "n": 12, "vertical": false, "stack": true},   # north outer
    {"line": 186.48, "from": 190.27, "dir": 1, "n": 12, "vertical": false, "stack": true},  # south outer
    {"line": 336.47, "from": 40.29, "dir": 1, "n": 12, "vertical": true, "stack": true},    # east outer
    {"line": 191.53, "from": 187.75, "dir": -1, "n": 6, "vertical": true, "stack": true},   # west outer (south half: the north half is the open gate)
    {"line": 60.0, "from": 210.735, "dir": 1, "n": 4, "vertical": false, "stack": true},    # island north, west of the corridor
    {"line": 60.0, "from": 268.33, "dir": 1, "n": 4, "vertical": false, "stack": true},     # island north, east of the corridor
    {"line": 168.03, "from": 210.735, "dir": 1, "n": 4, "vertical": false, "stack": true},  # island south
    {"line": 168.03, "from": 268.33, "dir": 1, "n": 4, "vertical": false, "stack": true},
    {"line": 212.0, "from": 58.735, "dir": 1, "n": 9, "vertical": true, "stack": true},     # island west
    {"line": 316.0, "from": 58.735, "dir": 1, "n": 9, "vertical": true, "stack": true},     # island east
    {"line": 259.0, "from": 58.735, "dir": 1, "n": 9, "vertical": true, "stack": false},    # corridor west wall
    {"line": 269.6, "from": 58.735, "dir": 1, "n": 9, "vertical": true, "stack": false},    # corridor east wall
]
## Free-standing containers that make the chicanes: {at, vertical}.
const YARD_OBSTACLES := [
    {"at": Vector2(324.7, 84.0), "vertical": true}, {"at": Vector2(327.7, 115.0), "vertical": true},
    {"at": Vector2(324.7, 146.0), "vertical": true}, {"at": Vector2(314.0, 175.6), "vertical": false},
    {"at": Vector2(290.0, 179.0), "vertical": false}, {"at": Vector2(300.0, 49.6), "vertical": false},
]
## Carton pyramids (3 + 2 + 1) placed between the containers, where a drift clips them.
const YARD_BOX_STACKS := [
    Vector2(320.0, 63.0), Vector2(320.0, 165.5), Vector2(272.6, 172.4), Vector2(264.3, 46.4),
    Vector2(320.5, 100.0), Vector2(331.8, 131.0), Vector2(302.0, 171.2), Vector2(283.0, 46.5),
    Vector2(206.0, 150.0),
]

## Every container of the yard: {at, vertical, lift, tint (0 black, 1 purple, 2 yellow), branded, solid}.
static func yard_containers() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    var counter := 0
    for wall in YARD_WALLS:
        for i in int(wall.n):
            var along: float = float(wall.from) + float(wall.dir) * (CONTAINER_PITCH * i + CONTAINER_LEN * 0.5)
            var at := Vector2(float(wall.line), along) if wall.vertical else Vector2(along, float(wall.line))
            var tint := (counter * 5 + int(counter / 3)) % 3
            out.append({"at": at, "vertical": wall.vertical, "lift": 0.0, "tint": tint,
                "branded": counter % 4 == 1, "solid": true})
            if wall.stack and counter % 5 == 2:
                out.append({"at": at, "vertical": wall.vertical, "lift": CONTAINER_HEIGHT, "tint": (tint + 1) % 3,
                    "branded": false, "solid": false})
            counter += 1
    for k in YARD_OBSTACLES.size():
        var obstacle: Dictionary = YARD_OBSTACLES[k]
        out.append({"at": obstacle.at, "vertical": obstacle.vertical, "lift": 0.0, "tint": (k + 1) % 3,
            "branded": k % 2 == 0, "solid": true})
    return out

## The four containers that roof the tunnel (not solid: the car drives beneath them).
static func tunnel_roofs() -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for k in TUNNEL_ROOFS:
        out.append({"at": TUNNEL_CENTRE + Vector2(0.0, (k - (TUNNEL_ROOFS - 1) * 0.5) * TUNNEL_ROOF_PITCH),
            "vertical": false, "lift": CONTAINER_HEIGHT, "tint": 1, "branded": false, "solid": false})
    return out

## Ground footprint of a solid container.
static func container_rect(c: Dictionary) -> Rect2:
    var half := Vector2(CONTAINER_WIDTH * 0.5 + 0.11, CONTAINER_LEN * 0.5 + 0.07) if c.vertical \
        else Vector2(CONTAINER_LEN * 0.5 + 0.07, CONTAINER_WIDTH * 0.5 + 0.11)
    return Rect2(c.at - half, half * 2.0)

## Boxes may be knocked about on the stunt lanes and in the container yard.
static func prop_zones() -> Array[Rect2]:
    return [STUNT, INDUSTRIAL]

static func in_prop_zone(p: Vector2, grow := 0.0) -> bool:
    for zone in prop_zones():
        if zone.grow(grow).has_point(p):
            return true
    return false

static func _pyramid(props: Array[Dictionary], base: Vector2, group: int) -> void:
    for layer in 3:
        for k in 3 - layer:
            props.append({"at": Vector3(base.x + (k - (2 - layer) * 0.5) * 0.85, 0.41 + layer * 0.72, base.y),
                "group": group, "barrier": false})

static func road(points: Array, closed := false) -> PackedVector2Array:
    var curve := Curve2D.new()
    curve.bake_interval = 2.0
    var count := points.size()
    for i in range(count):
        var p: Vector2 = points[i]
        var prev: Vector2 = points[(i + count - 1) % count] if closed or i > 0 else p
        var next: Vector2 = points[(i + 1) % count] if closed or i < count - 1 else p
        var tangent := (next - prev).normalized()
        curve.add_point(p, -tangent * p.distance_to(prev) * 0.29, tangent * p.distance_to(next) * 0.29)
    if closed:
        curve.add_point(curve.get_point_position(0), curve.get_point_in(0), curve.get_point_out(0))
    var baked := curve.get_baked_points()
    if closed and baked[0].is_equal_approx(baked[-1]):
        baked.remove_at(baked.size() - 1)
    return baked
