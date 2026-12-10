extends RefCounted
const CHAMBER_RESIDUAL := [-0.20,0.12,-0.35,0.17]
## Acoustic controls of the existing pulse, chamber and radiation paths.
## x: chamber wet mix, y: direct jet share, z: radiation share, w: intake pulse.
## Fixed geometry. Flow and cylinder pressure set excitation and damping.
static func weights(rpm: float, idle: float, limit: float, load: float, low: float, rotary: bool) -> Vector4:
    var speed := smoothstep(idle+300.0,limit,rpm)
    var pressure := smoothstep(0.05,0.95,load)
    var chamber := lerpf(0.94,0.68,speed*lerpf(0.52,1.0,pressure))
    var bypass := lerpf(0.10,0.39,speed*lerpf(0.48,1.0,pressure))
    var radiation := lerpf(0.32,0.63,speed)*lerpf(0.70,1.0,pressure)
    var intake := speed*pressure*(0.86 if rotary else 0.29)
    if rotary:
        chamber *= 0.86
        bypass += 0.13
        radiation += 0.14
    return Vector4(lerpf(chamber,1.0,low),bypass*(1.0-low),radiation*(1.0-low),intake)

## A bridgeport can retain residual gas on alternating chambers at low flow.
## Difference in port flow decreases with fresh charge and shaft speed.
static func rotary_strength(slot: int, rpm: float, idle: float, load: float) -> float:
    var residual := (1.0-smoothstep(idle+160.0,idle+1550.0,rpm))*lerpf(1.0,0.14,load)
    # The two exhaust runners have different pressure transfer at high flow,
    # so their odd shaft orders remain coherent even when idle lope subsides.
    var rotor_transfer := -0.17 if (slot & 1) == 0 else 0.17
    var chamber_residual: float = CHAMBER_RESIDUAL[slot & 3]
    return 1.0+rotor_transfer+residual*chamber_residual
