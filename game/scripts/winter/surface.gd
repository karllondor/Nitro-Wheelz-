extends RefCounted
## Immutable revision 1 contact field. The winter pavement shader uses the same
## equations. Coordinates are metres in the track's world XZ plane.
enum Profile { DRY_ASPHALT, COMPACTED_SNOW, FRESH_SNOW, ICE }
const NAMES := ["DRY_ASPHALT", "COMPACTED_SNOW", "FRESH_SNOW", "ICE"]
# Dry, compacted, fresh, ice. Values multiply each car's own handling tune.
const LONGITUDINAL := Vector4(1,0.74,0.60,0.41)
const LATERAL := Vector4(1,0.76,0.65,0.44)
const REAR := Vector4(1,0.68,0.57,0.33)
const BRAKE := Vector4(1,0.60,0.49,0.30)
const ROLL := Vector4(1,1.45,3.2,0.82)
const ENTRY := Vector4(1,0.74,0.65,0.52)
const RECOVERY := Vector4(1,1.32,1.50,1.80)
const COUNTER := Vector4(1,0.93,0.89,0.82)
const DRY := Vector4(1,0,0,0)

static func weights(p: Vector2, lane: float, exposure := 1.0) -> Vector4:
    var bank := smoothstep(0.64,0.95,absf(lane)+0.09*sin(p.y*0.063+p.x*0.049))
    var rut := 1.0-smoothstep(0.035,0.18,absf(absf(lane)-0.36))
    var wind := sin(p.x*0.058+p.y*0.032)+0.48*sin(p.y*0.094-p.x*0.024)
    var ice := (1.0-bank)*smoothstep(0.84,1.26,wind)*(0.45+0.55*rut)
    var bare := rut*(1.0-bank)*(1.0-ice)*smoothstep(-0.68,0.05,-wind)
    return DRY.lerp(Vector4(bare,(1.0-bare-bank-ice),bank,ice),exposure)

static func park_lane(p: Vector2) -> float:
    return sin(p.x*0.051+0.8*sin(p.y*0.035))

static func rear_wheels(car: Node3D) -> Array[Node3D]:
    var wheels: Array[Node3D] = []
    for roll: Node3D in car.rolling_wheels:
        if not bool(roll.get_meta("front",car.front_wheels.has(roll.get_parent()))):
            wheels.append(roll)
    return wheels

static func dominant(w: Vector4) -> int:
    return w.max_axis_index()

static func spray(w: Vector4, speed: float, angle: float, spin: float, gas: float, brake: float) -> float:
    return clampf((0.65*w.y+w.z+0.08*w.w)*clampf(speed/8.0,0,1)*
        (0.07+absf(angle)/37.0+spin*(0.25+gas*0.6)+brake*0.66),0,1)
