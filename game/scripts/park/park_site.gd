extends RefCounted
## Provisional Park 2.0 masterplan. x east, z south, metres.
## Bump if changing solid scenery or another LAN-relevant layout input outside this data file.
const LAN_LAYOUT_REVISION := 6  # 6: half-height Cargo rails (owner 2026-12-11)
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

# ------------------------------------------------------------ CARGO CROSSOVER
## Owner concept "Drift Park - Cargo Crossover V6" (2026-12-10). ONE dedicated one-way
## route through the container yard: G1 START (west gate) -> right serpentine -> the JUMP
## west over the TUNNEL -> left loop -> south through the tunnel, under the jump -> the
## eastern and southern loops -> left slalom -> G2 META (west gate). The centre line is
## the concept's own vector path, fitted to INDUSTRIAL at 0.1909 m per concept pixel
## (concept scale bar: 25 m = 130 px). 7 m road marked with wide broken edge lines (owner,
## 2026-12-10: no concrete on the ground); containers line the straights, the corners are paint
## only. Guard rails only where the road is raised (ramps, tunnel roof). A timed CARGO RUN
## (park_cargo_run.gd) is valid only through every checkpoint, so cutting across is pointless.
const CONTAINER_LEN := 12.16
const CONTAINER_SHORT := 6.06
const CONTAINER_PITCH := 12.3
const CONTAINER_WIDTH := 2.53
const CONTAINER_HEIGHT := 2.65
const CARGO_ROAD_WIDTH := 7.0
const CARGO_BARRIER_WIDTH := 0.55
## Owner 2026-12-11: barriers at half their former height (0.9 m / deck + 1.0 m).
const CARGO_BARRIER_HEIGHT := 0.45
const CARGO_RAIL_CLEARANCE := 0.5
## Run from the west gate up to the approach lip, and from the landing lip to the finish.
## A segment is [p0, p1] (straight) or [p0, c1, c2, p1] (cubic Bezier), metres.
const CARGO_ROUTE_IN := [
    [Vector2(166.55, 46.84), Vector2(325.57, 46.84)],
    [Vector2(325.57, 46.84), Vector2(331.68, 46.84), Vector2(336.84, 51.81), Vector2(336.84, 58.11)],
    [Vector2(336.84, 58.11), Vector2(336.84, 64.41), Vector2(331.68, 69.37), Vector2(325.57, 69.37)],
    [Vector2(325.57, 69.37), Vector2(292.55, 69.37)],
    [Vector2(292.55, 69.37), Vector2(287.78, 69.37), Vector2(283.77, 73.38), Vector2(283.77, 78.15)],
    [Vector2(283.77, 78.15), Vector2(283.77, 82.92), Vector2(287.78, 86.93), Vector2(292.55, 86.93)],
    [Vector2(292.55, 86.93), Vector2(330.54, 86.93)],
    [Vector2(330.54, 86.93), Vector2(333.59, 86.93), Vector2(336.26, 89.42), Vector2(336.26, 92.56)],
    [Vector2(336.26, 92.56), Vector2(336.26, 95.62), Vector2(333.59, 98.20), Vector2(330.54, 98.20)],
    [Vector2(330.54, 98.20), Vector2(273.34, 98.20)],
]
const CARGO_ROUTE_OUT := [
    [Vector2(270.84, 98.20), Vector2(212.75, 98.20)],
    [Vector2(212.75, 98.20), Vector2(204.93, 98.20), Vector2(198.05, 91.71), Vector2(198.05, 84.45)],
    [Vector2(198.05, 84.45), Vector2(198.05, 77.20), Vector2(209.70, 72.43), Vector2(222.87, 68.99)],
    [Vector2(222.87, 68.99), Vector2(231.65, 66.70), Vector2(241.77, 65.17), Vector2(250.93, 65.17)],
    [Vector2(250.93, 65.17), Vector2(259.14, 65.17), Vector2(264.49, 70.13), Vector2(264.49, 78.34)],
    [Vector2(264.49, 78.34), Vector2(264.49, 121.87)],
    [Vector2(264.49, 121.87), Vector2(264.49, 127.79), Vector2(269.07, 132.56), Vector2(275.56, 132.56)],
    [Vector2(275.56, 132.56), Vector2(282.05, 132.56), Vector2(285.49, 127.21), Vector2(285.49, 120.72)],
    [Vector2(285.49, 120.72), Vector2(285.49, 113.28), Vector2(291.59, 109.46), Vector2(299.42, 109.46)],
    [Vector2(299.42, 109.46), Vector2(304.19, 109.46)],
    [Vector2(304.19, 109.46), Vector2(320.61, 109.46), Vector2(334.16, 123.01), Vector2(334.16, 139.62)],
    [Vector2(334.16, 139.62), Vector2(334.16, 167.68)],
    [Vector2(334.16, 167.68), Vector2(334.16, 177.80), Vector2(327.29, 185.25), Vector2(316.79, 185.25)],
    [Vector2(316.79, 185.25), Vector2(302.67, 185.25)],
    [Vector2(302.67, 185.25), Vector2(293.50, 185.25), Vector2(287.78, 178.56), Vector2(287.78, 169.59)],
    [Vector2(287.78, 169.59), Vector2(287.78, 163.29), Vector2(289.30, 159.09), Vector2(291.78, 153.75)],
    [Vector2(291.78, 153.75), Vector2(294.84, 146.88), Vector2(290.07, 143.82), Vector2(284.53, 143.82)],
    [Vector2(284.53, 143.82), Vector2(277.09, 143.82), Vector2(271.93, 148.59), Vector2(270.59, 155.85)],
    [Vector2(270.59, 155.85), Vector2(269.26, 163.48), Vector2(269.64, 171.88), Vector2(267.35, 177.42)],
    [Vector2(267.35, 177.42), Vector2(264.68, 183.91), Vector2(258.19, 188.30), Vector2(248.07, 188.30)],
    [Vector2(248.07, 188.30), Vector2(198.63, 188.30)],
    [Vector2(198.63, 188.30), Vector2(186.03, 188.30), Vector2(178.39, 180.86), Vector2(178.39, 171.12)],
    [Vector2(178.39, 171.12), Vector2(178.39, 163.29), Vector2(182.78, 158.71), Vector2(190.42, 158.71)],
    [Vector2(190.42, 158.71), Vector2(199.77, 158.71), Vector2(204.35, 162.91), Vector2(214.85, 162.91)],
    [Vector2(214.85, 162.91), Vector2(234.13, 162.91)],
    [Vector2(234.13, 162.91), Vector2(245.01, 162.91), Vector2(251.89, 158.14), Vector2(251.89, 149.93)],
    [Vector2(251.89, 149.93), Vector2(251.89, 139.62), Vector2(245.21, 132.56), Vector2(235.66, 132.56)],
    [Vector2(235.66, 132.56), Vector2(226.12, 132.56)],
    [Vector2(226.12, 132.56), Vector2(214.28, 132.56), Vector2(206.26, 139.81), Vector2(194.43, 139.81)],
    [Vector2(194.43, 139.81), Vector2(186.22, 139.81), Vector2(180.49, 135.42), Vector2(180.49, 129.89)],
    [Vector2(180.49, 129.89), Vector2(180.49, 124.35), Vector2(186.79, 121.10), Vector2(196.72, 119.77)],
    [Vector2(196.72, 119.77), Vector2(205.50, 118.62), Vector2(214.85, 118.81), Vector2(223.25, 119.96)],
    [Vector2(223.25, 119.96), Vector2(234.71, 121.49), Vector2(245.21, 121.10), Vector2(248.83, 117.10)],
    [Vector2(248.83, 117.10), Vector2(251.70, 113.85), Vector2(249.21, 108.89), Vector2(243.30, 108.89)],
    [Vector2(243.30, 108.89), Vector2(198.24, 108.89)],
    [Vector2(198.24, 108.89), Vector2(188.51, 108.89), Vector2(180.68, 102.97), Vector2(176.86, 94.00)],
    [Vector2(176.86, 94.00), Vector2(172.66, 84.07), Vector2(174.57, 78.15), Vector2(166.55, 70.71)],
]
## The yard edge: paint starts here, the access road west of it stays plain apron.
const CARGO_GATE_X := 172.5
const CARGO_START_LINE := Vector2(174.4, 46.84)
const CARGO_FINISH_LINE := Vector2(173.75, 80.3)
## The crossover. The upper run flies west from the approach lip over a 2.5 m gap onto the
## tunnel roof; the roof (3.0 m) continues as the landing ramp down to the road. Too slow: the car
## drops onto the roof and drives down. Far too slow: it falls into the gap and starts again.
## The lower run passes south under the roof, between two container walls.
const CARGO_UPPER_Z := 98.2
const CARGO_LOWER_X := 264.49
const CARGO_ROOF_TOP := 3.0
## "flat": the first metres of a descending deck are level (the roof), then it slopes to the road.
const CARGO_RAMPS := [
    {"id": "cargo_approach", "start": Vector2(286.13, 98.2), "dir": Vector2.LEFT, "width": CARGO_ROAD_WIDTH,
        "run": 12.79, "rise": 4.5, "gain": 0.94, "align": 0.35, "reach": 44.0, "descending": false, "flat": 0.0},
    {"id": "cargo_landing", "start": Vector2(270.84, 98.2), "dir": Vector2.LEFT, "width": CARGO_ROAD_WIDTH,
        "run": 28.68, "rise": CARGO_ROOF_TOP, "descending": true, "flat": 12.84},
]
const CARGO_APPROACH := 0
const CARGO_LANDING := 1
## Between the approach lip and the roof edge: a car that comes down here did not make the jump.
const CARGO_GAP := Rect2(270.84, 93.7, 2.5, 9.0)
## Steel deck on the two tunnel walls (container tops at 2.65 m).
const CARGO_TUNNEL := Rect2(258.0, 92.12, 12.84, 12.16)
const CARGO_JUMP_ZONE := Rect2(236.0, 90.0, 56.0, 16.5)
## A failed jump puts the car back on the run-up, facing the ramp.
const CARGO_RETRY := Vector2(318.0, 98.2)
const CARGO_RETRY_HEADING := -PI * 0.5
## The concept's containers (40 ft and the 20 ft boxes that close the narrow places), the two
## tunnel walls and the perimeter ring that isolates the yard. [x, z, vertical, feet, tint 0 black,
## 1 purple, 2 yellow]. Every footprint stays clear of the road and its barriers.
const CARGO_CONTAINERS := [





    [276.51, 56.77, false, 40, 1], [290.45, 56.77, false, 40, 1], [304.38, 56.77, false, 40, 1],
    [318.32, 56.77, false, 40, 1], [276.51, 61.73, false, 40, 1], [290.45, 61.73, false, 40, 1],
    [304.38, 61.73, false, 40, 1], [318.32, 61.73, false, 40, 1], [235.28, 76.62, false, 40, 2],
    [249.02, 76.62, false, 40, 2], [221.53, 80.63, false, 40, 2], [235.28, 80.63, false, 40, 2],
    [249.02, 80.63, false, 40, 2], [223.63, 84.65, false, 40, 2], [237.38, 84.65, false, 40, 2],
    [301.90, 119.57, false, 40, 0], [301.90, 123.40, false, 40, 1], [315.65, 123.40, false, 40, 0],
    [304.96, 157.19, false, 40, 1], [318.70, 157.19, false, 40, 0], [304.96, 161.00, false, 40, 1],
    [318.70, 161.00, false, 40, 0], [304.96, 174.56, false, 40, 1], [318.70, 174.56, false, 40, 0],
    [304.96, 178.38, false, 40, 1], [197.29, 130.46, false, 20, 1], [205.12, 130.46, false, 20, 1],
    [239.67, 148.02, false, 40, 1], [198.44, 152.03, false, 40, 1], [212.18, 152.03, false, 40, 1],
    [225.92, 152.03, false, 40, 1], [239.67, 152.03, false, 40, 1], [198.05, 172.26, false, 40, 1],
    [211.80, 172.26, false, 40, 1], [225.54, 172.26, false, 40, 1], [239.29, 172.26, false, 40, 1],
    [198.05, 178.00, false, 40, 1], [211.80, 178.00, false, 40, 1], [225.54, 178.00, false, 40, 1],
    [239.29, 178.00, false, 40, 1], [294.84, 92.56, false, 40, 2], [307.63, 92.56, false, 40, 2],
    [320.42, 92.56, false, 40, 2], [206.07, 103.56, false, 40, 2], [219.05, 103.56, false, 40, 2],
    [232.03, 103.56, false, 40, 2], [244.82, 103.56, false, 20, 2], [225.73, 114.43, false, 20, 2],
    [233.56, 114.43, false, 20, 2], [241.39, 114.43, false, 20, 2], [278.23, 160.43, true, 20, 2],
    [278.23, 168.45, true, 20, 2], [278.23, 176.46, true, 20, 2], [302.67, 76.15, false, 40, 2],
    [315.84, 76.15, false, 40, 2], [326.34, 76.15, false, 20, 2], [206.26, 87.70, true, 20, 2],
    [193.28, 145.92, false, 20, 2], [201.11, 145.92, false, 20, 2], [208.93, 145.92, false, 20, 2],
    [216.76, 145.92, false, 20, 2], [341.23, 137.90, true, 20, 2], [341.23, 145.92, true, 20, 2],
    # tunnel walls
    [259.37, 98.20, true, 40, 0], [269.57, 98.20, true, 40, 0],
    # perimeter ring
    [181.28, 33.45, false, 40, 0], [193.58, 33.45, false, 40, 2], [205.88, 33.45, false, 40, 1], [218.18, 33.45, false, 40, 1],
    [230.48, 33.45, false, 40, 0], [242.78, 33.45, false, 40, 2], [255.08, 33.45, false, 40, 2], [267.38, 33.45, false, 40, 1],
    [279.68, 33.45, false, 40, 0], [291.98, 33.45, false, 40, 0], [304.28, 33.45, false, 40, 2], [316.58, 33.45, false, 40, 1],
    [328.88, 33.45, false, 40, 1], [341.18, 33.45, false, 40, 0], [344.55, 41.08, true, 40, 2], [344.55, 53.38, true, 40, 2],
    [344.55, 65.68, true, 40, 1], [344.55, 77.98, true, 40, 0], [344.55, 90.28, true, 40, 0], [344.55, 102.58, true, 40, 2],
    [344.55, 114.88, true, 40, 1], [344.55, 127.18, true, 40, 1], [344.55, 139.48, true, 40, 0], [344.55, 151.78, true, 40, 2],
    [344.55, 164.08, true, 40, 2], [344.55, 176.38, true, 40, 1], [344.55, 188.68, true, 40, 0], [324.92, 197.60, false, 40, 0],
    [312.62, 197.60, false, 40, 2], [300.32, 197.60, false, 40, 1], [288.02, 197.60, false, 40, 1], [275.72, 197.60, false, 40, 0],
    [263.42, 197.60, false, 40, 2], [251.12, 197.60, false, 40, 2], [238.82, 197.60, false, 40, 1], [226.52, 197.60, false, 40, 0],
    [214.22, 197.60, false, 40, 0], [201.92, 197.60, false, 40, 2], [189.62, 197.60, false, 40, 1], [177.32, 197.60, false, 40, 1],
    [168.40, 190.12, true, 40, 0], [168.40, 177.82, true, 40, 2], [168.40, 165.52, true, 40, 2], [168.40, 153.22, true, 40, 1],
    [168.40, 140.92, true, 40, 0], [168.40, 128.62, true, 40, 0], [168.40, 116.32, true, 40, 2], [168.40, 104.02, true, 40, 1],
    [168.40, 91.72, true, 40, 1],
]
## Containers that line the straights (owner: the containers, not concrete, mark the road;
## corners are paint only). Each stands 0.75 m off the road edge, clear of every other lane.
const CARGO_ROAD_CONTAINERS := [
    ## North wall: one row along the road, two containers high (owner: not three rows).
    [183.63, 41.22, false, 40, 0, true], [196.93, 41.22, false, 40, 2, true], [210.23, 41.22, false, 40, 1, true], [223.53, 41.22, false, 40, 1, true], [236.83, 41.22, false, 40, 0, true], [250.13, 41.22, false, 40, 2, true], [263.43, 41.22, false, 40, 2, true], [276.73, 41.22, false, 40, 1, true], [290.03, 41.22, false, 40, 0, true], [303.33, 41.22, false, 40, 0, true], [312.50, 41.22, false, 20, 1, true], [318.70, 41.22, false, 20, 0, true],

    [196.63, 52.47, false, 40, 0], [209.93, 52.47, false, 40, 2], [223.23, 52.47, false, 40, 1], [236.53, 52.47, false, 40, 0],
    [249.83, 52.47, false, 40, 0], [263.13, 52.47, false, 40, 2], [276.43, 52.47, false, 40, 1], [289.73, 52.47, false, 40, 0],
    [303.03, 52.47, false, 40, 0], [316.33, 52.47, false, 40, 2], [299.13, 81.31, false, 40, 1], [312.43, 81.31, false, 40, 0],
    [322.68, 81.31, false, 20, 0], [323.96, 103.83, false, 40, 2], [310.66, 103.83, false, 40, 1], [297.36, 103.83, false, 40, 0],
    [251.60, 103.83, false, 20, 0], [248.55, 92.58, false, 40, 2], [235.25, 92.58, false, 40, 1], [221.95, 92.58, false, 40, 0],
    [270.12, 81.87, true, 20, 0], [270.12, 113.12, true, 40, 2], [258.87, 81.87, true, 20, 1], [258.87, 113.12, true, 40, 0],
    [339.79, 156.20, true, 40, 0], [328.54, 146.20, true, 40, 2], [328.54, 159.50, true, 40, 1], [310.21, 190.88, false, 40, 0],
    [241.49, 193.93, false, 40, 0], [228.19, 193.93, false, 40, 2], [214.89, 193.93, false, 40, 1], [204.64, 193.93, false, 20, 0],
    [241.49, 182.68, false, 40, 0], [228.19, 182.68, false, 40, 2], [214.89, 182.68, false, 40, 1], [204.64, 182.68, false, 20, 0],
    [221.43, 157.28, false, 40, 0], [221.43, 168.53, false, 40, 2], [232.13, 138.19, false, 20, 1], [232.13, 126.94, false, 20, 0],
]
## Small solid buildings of the yard: the gatehouse by the gates and the loading-dock pallets.
const CARGO_GATEHOUSE := Rect2(180.5, 55.4, 7.2, 3.3)
const CARGO_PALLETS := Rect2(305.3, 165.9, 14.1, 3.1)
## Carton pyramids (3 + 2 + 1) on the outside of corners, where a wide drift clips them.
const YARD_BOX_STACKS := [
    Vector2(290.15, 67.14), Vector2(333.17, 85.01), Vector2(210.51, 100.65), Vector2(262.66, 67.79),
    Vector2(265.22, 129.65), Vector2(329.99, 182.50), Vector2(293.73, 146.34), Vector2(179.02, 180.50),
    Vector2(251.96, 156.88),
]

static var _containers_cache: Array[Dictionary] = []
static var _route_cache: Dictionary = {}
static var _barrier_cache: Array[Dictionary] = []

## Every container of the yard: {at, vertical, length, lift, tint, branded, solid}.
static func yard_containers() -> Array[Dictionary]:
    if not _containers_cache.is_empty():
        return _containers_cache
    var out: Array[Dictionary] = []
    var rows: Array = CARGO_CONTAINERS + CARGO_ROAD_CONTAINERS
    for i in rows.size():
        var row: Array = rows[i]
        var at := Vector2(float(row[0]), float(row[1]))
        var length := CONTAINER_LEN if int(row[3]) == 40 else CONTAINER_SHORT
        var tint := int(row[4])
        out.append({"at": at, "vertical": bool(row[2]), "length": length, "lift": 0.0, "tint": tint,
            "branded": length > 10.0 and i % 4 == 1, "solid": true})
        # Stack a second layer on some perimeter and island boxes (never on the tunnel walls:
        # the steel deck rests on them).
        if length > 6.0 and row.size() > 5 or (length > 10.0 and i % 5 == 2 and absf(at.x - CARGO_LOWER_X) > 8.0):
            out.append({"at": at, "vertical": bool(row[2]), "length": length, "lift": CONTAINER_HEIGHT,
                "tint": (tint + 1) % 3, "branded": false, "solid": false})
    _containers_cache = out
    return out

## Ground footprint of a solid container.
static func container_rect(c: Dictionary) -> Rect2:
    var length: float = float(c.get("length", CONTAINER_LEN))
    var half := Vector2(CONTAINER_WIDTH * 0.5 + 0.11, length * 0.5 + 0.07) if c.vertical \
        else Vector2(length * 0.5 + 0.07, CONTAINER_WIDTH * 0.5 + 0.11)
    return Rect2(c.at - half, half * 2.0)

static func ramp(index: int) -> Dictionary:
    return CARGO_RAMPS[index - RAMPS.size()] if index >= RAMPS.size() else RAMPS[index]

## Ground footprint of the sloped (solid) part of a cargo ramp, axis-aligned run direction.
## A level part ("flat", the tunnel roof) stands on the tunnel walls and is not a solid block.
static func cargo_ramp_rect(r: Dictionary) -> Rect2:
    var dir: Vector2 = r.dir
    var side := Vector2(-dir.y, dir.x) * float(r.width) * 0.5
    var a: Vector2 = r.start + dir * float(r.get("flat", 0.0)) + side
    var b: Vector2 = r.start - side + dir * float(r.run)
    return Rect2(a.min(b), (a - b).abs())

## Deck height along the ramp. A descending ramp can start on a level roof.
static func ramp_height(r: Dictionary, progress: float) -> float:
    var run := float(r.run)
    var flat := float(r.get("flat", 0.0))
    var rise := float(r.rise)
    if r.get("descending", false):
        return rise if progress <= flat else rise * (1.0 - clampf((progress - flat) / (run - flat), 0.0, 1.0))
    return rise * clampf(progress / run, 0.0, 1.0)

## Deck height of the cargo ramps at a planar point (0 off the decks).
static func cargo_deck_height(p: Vector2, margin := 0.0) -> float:
    for r in CARGO_RAMPS:
        var dir: Vector2 = r.dir
        var rel: Vector2 = p - r.start
        var progress: float = rel.dot(dir)
        if progress < -0.01 or progress > float(r.run) + 0.01:
            continue
        if absf(rel.dot(Vector2(-dir.y, dir.x))) > float(r.width) * 0.5 + margin:
            continue
        return ramp_height(r, progress)
    return 0.0

## The centre line, densely sampled. part: "in" (start -> approach lip), "out" (landing lip -> finish).
static func cargo_route(part: String, step := 1.0) -> PackedVector2Array:
    var key := "%s/%.2f" % [part, step]
    if _route_cache.has(key):
        return _route_cache[key]
    var segments: Array = CARGO_ROUTE_IN if part == "in" else CARGO_ROUTE_OUT
    var out := PackedVector2Array()
    for segment: Array in segments:
        var p0: Vector2 = segment[0]
        var p1: Vector2 = segment[-1]
        var length := p0.distance_to(p1)
        if segment.size() == 4:
            length = p0.distance_to(segment[1]) + Vector2(segment[1]).distance_to(segment[2]) + Vector2(segment[2]).distance_to(p1)
        var count := maxi(1, ceili(length / step))
        for k in range(0 if out.is_empty() else 1, count + 1):
            var t := float(k) / count
            if segment.size() == 4:
                out.append(p0.bezier_interpolate(segment[1], segment[2], p1, t))
            else:
                out.append(p0.lerp(p1, t))
    _route_cache[key] = out
    return out

## CARGO RUN gates in driving order: the start line, a checkpoint every ~45 m of road (none in the
## jump zone, where the lower road crosses under the upper one) and the finish line. Each gate is a
## line across the road: {at, dir (driving direction), half (half length), kind}.
const CARGO_CHECKPOINT_SPACING := 45.0
const CARGO_GATE_HALF := 5.5
static var _gates_cache: Array[Dictionary] = []

static func cargo_run_gates() -> Array[Dictionary]:
    if not _gates_cache.is_empty():
        return _gates_cache
    var out: Array[Dictionary] = []
    out.append({"at": CARGO_START_LINE, "dir": Vector2.RIGHT, "half": CARGO_GATE_HALF, "kind": "start"})
    var since := 0.0
    for part in ["in", "out"]:
        var path := cargo_route(part, 1.0)
        for i in range(1, path.size() - 1):
            since += path[i].distance_to(path[i - 1])
            if since < CARGO_CHECKPOINT_SPACING or CARGO_JUMP_ZONE.grow(4.0).has_point(path[i]):
                continue
            if path[i].distance_to(CARGO_FINISH_LINE) < 25.0:
                continue
            out.append({"at": path[i], "dir": (path[i + 1] - path[i - 1]).normalized(), "half": CARGO_GATE_HALF,
                "kind": "checkpoint"})
            since = 0.0
    var finish := cargo_route("out", 1.0)
    out.append({"at": CARGO_FINISH_LINE, "dir": (finish[-1] - finish[-4]).normalized(), "half": CARGO_GATE_HALF,
        "kind": "finish"})
    _gates_cache = out
    return out

## True if the move from a to b crosses the gate line in its driving direction.
static func crosses_gate(gate: Dictionary, a: Vector2, b: Vector2) -> bool:
    var dir: Vector2 = gate.dir
    var at: Vector2 = gate.at
    var da := (a - at).dot(dir)
    var db := (b - at).dot(dir)
    if not (da < 0.0 and db >= 0.0):
        return false
    var t := da / (da - db)
    var hit := a.lerp(b, t)
    return absf((hit - at).dot(Vector2(-dir.y, dir.x))) <= float(gate.half)

## Where a CARGO RUN can be armed: standing still just before the G1 start line.
const CARGO_START_BOX := Rect2(158.0, 42.34, 16.4, 9.0)

## Guard rail pieces where the road is raised: {a, b, top_a, top_b, bottom}. They rise with the ramp
## decks and run along both edges of the tunnel roof (bottom: the roof's underside, so the lower
## road under it stays open). The ground road has paint and containers, no concrete.
static func cargo_barriers() -> Array[Dictionary]:
    if not _barrier_cache.is_empty():
        return _barrier_cache
    var out: Array[Dictionary] = []
    var offset := CARGO_ROAD_WIDTH * 0.5 + CARGO_BARRIER_WIDTH * 0.5
    for part in ["in", "out"]:
        var path := cargo_route(part, 0.5)
        for side in [-1.0, 1.0]:
            var run := PackedVector2Array()
            var last_zone := -2
            for i in path.size():
                var before := path[maxi(i - 1, 0)]
                var after := path[mini(i + 1, path.size() - 1)]
                var tangent := (after - before).normalized()
                var p: Vector2 = path[i] + Vector2(-tangent.y, tangent.x) * offset * side
                var zone := _barrier_zone(p, tangent)
                if zone != last_zone and not run.is_empty():
                    if zone != -1 and last_zone != -1:
                        run.append(p)
                    _emit_barrier(out, run)
                    run = PackedVector2Array()
                    if last_zone != -1 and zone != -1:
                        run.append(p)
                last_zone = zone
                if zone == -1:
                    continue
                # Inside a tight hairpin the offset line folds back: drop those points.
                if not run.is_empty() and (p - run[-1]).dot(tangent) <= 0.02:
                    continue
                run.append(p)
            _emit_barrier(out, run)
    _barrier_cache = out
    return out

## -1: no rail here (ground road); 1 + i: alongside cargo ramp i; 99: over the tunnel roof. Only the
## upper (east-west) road is raised: the lower road through the tunnel keeps its paint.
static func _barrier_zone(p: Vector2, tangent: Vector2) -> int:
    if absf(tangent.x) < 0.7:
        return -1
    if CARGO_TUNNEL.has_point(p) and absf(p.y - CARGO_UPPER_Z) < CARGO_ROAD_WIDTH * 0.5 + 1.0:
        return 99
    for i in CARGO_RAMPS.size():
        var r: Dictionary = CARGO_RAMPS[i]
        var progress: float = (p - r.start).dot(r.dir)
        if progress >= 0.0 and progress <= float(r.run) and absf(p.y - CARGO_UPPER_Z) < CARGO_ROAD_WIDTH * 0.5 + 1.0:
            return 1 + i
    return -1

static func _emit_barrier(out: Array[Dictionary], run: PackedVector2Array) -> void:
    if run.size() < 2:
        return
    var keep := _simplify(run, 0.04)
    for i in keep.size() - 1:
        var a := keep[i]
        var b := keep[i + 1]
        if a.distance_to(b) < 0.05:
            continue
        out.append({"a": a, "b": b, "top_a": _rail_top(a), "top_b": _rail_top(b),
            "bottom": _rail_bottom(a, b)})

## Rails over the tunnel roof hang from the deck; elsewhere they stand on the ground.
static func _rail_bottom(a: Vector2, b: Vector2) -> float:
    var mid := (a + b) * 0.5
    if CARGO_TUNNEL.grow(-0.05).has_point(mid):
        return CONTAINER_HEIGHT
    return 0.0

static func _rail_top(p: Vector2) -> float:
    var deck := cargo_deck_height(p, CARGO_BARRIER_WIDTH * 2.0)
    return deck + CARGO_RAIL_CLEARANCE if deck > 0.0 else CARGO_BARRIER_HEIGHT

static func _simplify(points: PackedVector2Array, tolerance: float) -> PackedVector2Array:
    if points.size() < 3:
        return points
    var keep: Array[bool] = []
    keep.resize(points.size())
    keep.fill(false)
    keep[0] = true
    keep[points.size() - 1] = true
    var stack: Array[Vector2i] = [Vector2i(0, points.size() - 1)]
    while not stack.is_empty():
        var span: Vector2i = stack.pop_back()
        var worst := -1.0
        var index := -1
        for i in range(span.x + 1, span.y):
            var d := Geometry2D.get_closest_point_to_segment(points[i], points[span.x], points[span.y]).distance_to(points[i])
            if d > worst:
                worst = d
                index = i
        if index >= 0 and worst > tolerance:
            keep[index] = true
            stack.append(Vector2i(span.x, index))
            stack.append(Vector2i(index, span.y))
    var out := PackedVector2Array()
    for i in points.size():
        if keep[i]:
            out.append(points[i])
    return out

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
