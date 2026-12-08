extends RefCounted
## Wheel-side speed is an audio estimate. Only the road boundary velocity and the
## rear-grip fraction come from the arcade car. All torques are in Nm.
var wheel := 0.0
var twist := 0.0
var transmitted := 0.0
var clutch := 0.0
var gear := 1
var shifts := 0
var shift_left := 0.0
var shift_seconds := 0.16
var stiffness := 2800.0
var damping := 12.0
var backlash := 0.006
var wheel_inertia := 3.8
var radius := 0.31
var final_drive := 4.1
var ratios := PackedFloat64Array()
var tire_capacity := 2200.0
var clutch_capacity := 650.0
var torsion := true
var external_gear := 0
var external_cut := false
var open := false
var fixed_gear := 0
var signed_mps := 0.0
var grip := 1.0
var brake := 0.0
var handbrake := 0.0

func configure(car: Dictionary, tune: Dictionary) -> void:
    var engine: Dictionary = car.engine
    var tops: Array = engine.get("gear_top_kmh",[48,82,116,150,195])
    radius = tune.radius
    var shift_rpm: float = engine.get("gear_end_rpm",7000)
    final_drive = shift_rpm*TAU/60.0*radius/(float(tops.back())/3.6)
    ratios.clear()
    for top in tops:
        ratios.append(float(tops.back())/float(top))
    if tune.has("ratios"):
        ratios = PackedFloat64Array(tune.ratios)
    final_drive = tune.get("final_drive",final_drive)
    shift_seconds = tune.shift_seconds
    stiffness = tune.stiffness
    damping = tune.damping
    clutch_capacity = tune.clutch_capacity
    wheel_inertia = tune.get("wheel_inertia",3.8)
    backlash = tune.get("backlash",0.006)
    tire_capacity = car.get("performance",{}).get("mass_kg",1150.0)*9.81*radius*tune.get("driven_weight_mu",0.86)

func ratio() -> float:
    return ratios[gear-1]*final_drive

func select_gear(rpm: float, shift_rpm: float, pedal: float) -> void:
    var next := gear
    var road_rpm := absf(signed_mps)/radius*ratio()*60.0/TAU
    if fixed_gear > 0 or external_gear > 0:
        next = clampi(fixed_gear if fixed_gear > 0 else external_gear,1,ratios.size())
    elif shift_left <= 0.0:
        if gear < ratios.size() and rpm >= shift_rpm and road_rpm > 0.80*shift_rpm:
            next += 1
        elif gear > 1:
            var lower := road_rpm*ratios[gear-2]/ratios[gear-1]
            if lower < shift_rpm*(0.73 if pedal > 0.78 else 0.43):
                next -= 1
    if next != gear:
        gear = next
        shifts += 1
        shift_left = shift_seconds
        twist = 0.0
        clutch = 0.0

## Implicit velocity impulse for the clutch/shaft pair with a bounded
## friction torque. Slip beyond the clutch limit is dissipated, never stored.
func step(dt: float, engine_speed: float, inertia: float, idle_speed: float) -> float:
    var gear_ratio := ratio()
    var road_speed := absf(signed_mps)/radius
    var traction := clampf(grip,0.05,1.0)
    var contact := (wheel-road_speed)*95.0/(1.0+dt*95.0/wheel_inertia)
    var capacity := tire_capacity*traction*traction
    var tire := clampf(contact,-capacity,capacity)
    var brakes := minf(wheel*wheel_inertia/dt,(0.55*brake+handbrake)*tire_capacity)
    wheel = maxf(0.0,wheel-(tire+brakes)*dt/wheel_inertia)
    shift_left = maxf(0.0,shift_left-dt)
    var bite := smoothstep(0.45,3.0,absf(signed_mps))
    bite *= smoothstep(0.68,1.04,engine_speed/idle_speed)
    bite *= 1.0-smoothstep(0.0,shift_seconds*0.64,shift_left)
    if open or external_cut:
        bite = 0.0
    clutch = minf(bite,clutch+dt/0.055)
    if clutch <= 0.00001:
        twist = 0.0
        transmitted = 0.0
        return 0.0
    var difference := engine_speed-wheel*gear_ratio
    var inverse_mass := 1.0/inertia+gear_ratio*gear_ratio/wheel_inertia
    var limit := clutch_capacity*clutch
    if torsion:
        var predicted := twist+difference*dt
        var elastic := predicted-clampf(predicted,-backlash,backlash)
        transmitted = (stiffness*elastic+damping*difference)/(1.0+dt*(damping+dt*stiffness)*inverse_mass)
        transmitted = clampf(transmitted,-limit,limit)
        twist = clampf(twist+(difference-transmitted*dt*inverse_mass)*dt,-backlash-limit/stiffness,backlash+limit/stiffness)
    else:
        twist = 0.0
        transmitted = clampf(difference/(dt*inverse_mass),-limit,limit)
    wheel += transmitted*gear_ratio*dt/wheel_inertia
    return transmitted
