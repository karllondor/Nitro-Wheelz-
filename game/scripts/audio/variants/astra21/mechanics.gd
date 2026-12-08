extends RefCounted
const Drive = preload("res://scripts/audio/variants/astra21/drivetrain.gd")
const Power = preload("res://scripts/driving/real_power.gd")
const RAD := TAU/60.0
var drive := Drive.new()
var power := Power.new()
var omega := 0.0
var charge := 0.0
var boost := 0.0
var pedal := 0.0
var burn_work := 0.0
var combustion_nm := 0.0
var last_work_j := 0.0
var idle := 900.0
var limit := 7400.0
var shift_rpm := 7100.0
var inertia := 0.20
var order := 2.0
var spool := 0.6
var boost_bar := 0.0
var fill_seconds := 0.07
var release_band := 190.0
var idle_trim := 0.0
var cutting := false
var cuts := 0
var fired := 0
var ignitions := 0
var drag := 0.0
var expansion_angle := 0.9

func configure(car: Dictionary, tune: Dictionary) -> void:
    var e: Dictionary = car.engine
    idle = e.get("idle_rpm",900)
    limit = e.get("limit_rpm",7400)
    shift_rpm = e.get("gear_end_rpm",limit*0.95)
    inertia = tune.inertia
    fill_seconds = tune.fill_seconds
    release_band = tune.release_band
    expansion_angle = tune.get("expansion_angle",0.9)
    order = float(e.get("cylinders",4))*0.5
    var turbo: Dictionary = e.get("turbo",{})
    boost_bar = turbo.get("boost_bar",0.0)
    spool = maxf(0.05,turbo.get("spool_seconds",0.5))
    power.configure(car.get("real_power",{}))
    drive.configure(car,tune)
    omega = idle*RAD
    idle_trim = 0.07
    charge = idle_trim

func step(dt: float) -> void:
    var rpm := omega/RAD
    var boost_target := smoothstep(1600.0,4100.0,rpm)*pedal
    boost += (boost_target-boost)*dt/(dt+(spool if boost_target > boost else spool*0.35))
    var demand := pedal*(1.0+boost*boost_bar)/(1.0+boost_bar*smoothstep(1600.0,4100.0,rpm))
    idle_trim = clampf(idle_trim+(idle-rpm)*dt*0.001,0.0,0.45)
    var bypass := clampf(idle_trim+(idle-rpm)*0.0016,0.0,0.75)
    demand = maxf(demand,bypass)
    charge += (demand-charge)*dt/(dt+fill_seconds*clampf(idle/maxf(rpm,1.0),0.45,1.4))
    drag = 6.0+0.028*omega+0.000045*omega*omega+(1.0-pedal)*omega*0.038
    # Spend an overlapping reservoir of expansion work over an angular decay.
    var released := burn_work*(omega*dt)/(expansion_angle+omega*dt)
    burn_work -= released
    combustion_nm = released/maxf(omega*dt,0.000001)
    omega = maxf(0.0,omega+(combustion_nm-drag)*dt/inertia)
    omega = maxf(0.0,omega-drive.step(dt,omega,inertia,idle*RAD)*dt/inertia)
    if not cutting and omega >= limit*RAD:
        cuts += 1
        cutting = true
    elif cutting and omega <= (limit-release_band)*RAD:
        cutting = false

func fire(efficiency: float) -> void:
    ignitions += 1
    last_work_j = 0.0
    if cutting or drive.external_cut or drive.shift_left > drive.shift_seconds*0.64:
        return
    # The steady table is brake torque. Add full-load friction before metering
    # the cylinder; the crank loses friction continuously between events.
    var rpm := maxf(omega/RAD,idle)
    var indicated := power.engine_power(rpm)/(rpm*RAD)+6.0+0.028*omega+0.000045*omega*omega
    last_work_j = indicated*TAU/order*charge*clampf(efficiency,0.05,1.55)
    burn_work += last_work_j
    fired += 1
