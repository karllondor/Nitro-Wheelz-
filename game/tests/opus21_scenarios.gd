extends RefCounted
## OPUS Engine System 2.1 - repeatable driving scenarios on the APPROVED drive model.
##
## Each scenario is an input timeline (steer, gas, brake, handbrake, engine phase) run through
## NitroDriveModel at the race rate (120 Hz ticks, two model substeps). The drive model is never
## modified; the powertrain only reads it (opus21_telemetry.gd). Shared by the tests and the lab.
##
## Special scenario flags (experiments, not game behaviour):
##   hold_gear      the auto gearbox keeps this gear from hold_from seconds on (a driver holding it)
##   road_hold_kmh  the road speed stops rising here (a real car on the limiter stops accelerating;
##                  the arcade body would not), so the in-gear limiter can be heard. Default for a held
##                  gear: 97.5 % of the speed at which that gear meets the limiter (firing, the driven
##                  tyres' slip lifts the crank over the limiter; cut, it falls back under it).
##   clutch_open_at the clutch is held down from this time (control experiment)

const RATE_HZ: float = 120.0
const Tel = preload("res://scripts/audio/variants/opus21/opus21_telemetry.gd")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const DriveAudio = preload("res://scripts/audio/drive_audio.gd")

const VARIANT_OF := {"a86_kaiju":"a86_kaiju","a86_kitsune":"a86_kitsune","e30_blessed":"e30",
    "lada_13b":"red","lada_n20":"white","ryu32_v8":"blue"}

const LIST: PackedStringArray = ["start_idle","start_gas","blips","pull","lift","limiter_free",
    "limiter_gear","regrip","regrip_clutch_open","drift"]

static func duration(name: String) -> float:
    match name:
        "start_idle": return 5.0
        "start_gas": return 6.0
        "blips": return 8.0
        "pull": return 9.0
        "lift": return 8.0
        "limiter_free": return 4.0
        "limiter_gear": return 6.0
        "regrip", "regrip_clutch_open": return 8.5
        "drift": return 12.0
    return 5.0

static func flags(name: String) -> Dictionary:
    match name:
        "blips", "limiter_free": return {"hold_car":true}
        "limiter_gear": return {"hold_gear":2,"hold_from":0.0,"road_hold_kmh":-1.0}
        "regrip": return {"hold_gear":2,"hold_from":0.0,"road_mid_gear":2}
        "regrip_clutch_open": return {"hold_gear":2,"hold_from":0.0,"road_mid_gear":2,"clutch_open_at":2.5}
        "drift": return {"road_mid_gear":2}
    return {}

## Engine start-up timeline (the game's NitroEngineStart: CRANK 0.60 s, CATCH 0.35 s).
static func phase_at(name: String, t: float) -> Vector2:
    if not name.begins_with("start"):
        return Vector2(3,1)
    if t < 0.2:
        return Vector2(0,0)
    if t < 0.8:
        return Vector2(1,(t-0.2)/0.6)
    if t < 1.15:
        return Vector2(2,(t-0.8)/0.35)
    return Vector2(3,1)

static func _pulse(t: float, a: float, b: float) -> float:
    return 1.0 if t >= a and t < b else 0.0

## Inputs at time t: Vector4(steer, gas, brake, handbrake).
static func inputs(name: String, t: float) -> Vector4:
    match name:
        "start_idle":
            return Vector4.ZERO
        "start_gas":
            # Throttle held from the middle of the crank; the car may only move once the engine runs.
            return Vector4(0,_pulse(t,0.5,3.5),0,0)
        "blips":
            # Standstill on the brake: short, medium and long blips, then a held rev.
            var g: float = maxf(maxf(_pulse(t,0.6,0.72),_pulse(t,1.6,1.9)),maxf(_pulse(t,2.8,3.4),_pulse(t,4.4,6.2)))
            return Vector4(0,g,1,0)
        "pull":
            return Vector4(0,_pulse(t,0.3,7.0),0,0)
        "lift":
            var g2: float = _pulse(t,0.2,3.0)+_pulse(t,4.4,5.8)+0.35*_pulse(t,7.0,8.0)
            return Vector4(0,g2,0,0)
        "limiter_free":
            return Vector4(0,_pulse(t,0.4,3.0),1,0)
        "limiter_gear":
            return Vector4(0,_pulse(t,0.2,5.0),0,0)
        "regrip", "regrip_clutch_open":
            # Constant throttle, gear held: a power slide (no handbrake, no clutch), then straighten:
            # the rear tyres regrip at the same throttle and gear.
            var gas: float = 0.85 if t >= 0.2 else 0.0
            var steer: float = 0.0
            if t >= 3.0 and t < 4.6:
                steer = 1.0
            elif t >= 4.6 and t < 5.0:
                steer = -0.6
            return Vector4(steer,gas,0,0)
        "drift":
            var st: float = 0.0
            var gd: float = 1.0 if t >= 0.2 else 0.0
            var hbd: float = 0.0
            if t >= 2.8 and t < 2.95:
                hbd = 1.0
            if t >= 2.8 and t < 5.0:
                st = 1.0
            elif t >= 5.0 and t < 7.2:
                st = -1.0
                gd = 0.75
            elif t >= 7.2 and t < 9.4:
                st = 1.0
            elif t >= 9.4:
                st = 0.0
                gd = 0.4
            return Vector4(st,gd,0,hbd)
    return Vector4.ZERO

## Runs the scenario on the drive model; calls tick.call(frame: Dictionary) every 120 Hz tick.
## frame: t, dt, phase (Vector2), tel (PackedFloat32Array), speed_kmh, drift_angle, gas, handbrake,
## brake, slip (the game's tyre slip for the legacy voices), flags.
static func run(name: String, car_key: String, tick: Callable) -> void:
    var model := NitroDriveModel.new()
    CARS.configure_model(model,str(VARIANT_OF.get(car_key,"red")))
    model.reset(Vector2.ZERO,0.0)
    var dt: float = 1.0/RATE_HZ
    var n: int = roundi(duration(name)*RATE_HZ)
    var fl: Dictionary = flags(name)
    var road_cap: float = float(fl.get("road_hold_kmh",-1.0))
    if int(fl.get("road_mid_gear",0)) > 0:
        # A drift holds its speed (the tyres' force goes sideways); the arcade body would keep
        # accelerating, so the road speed is held in the middle of the given gear.
        var engm: Dictionary = CARS.engine(str(VARIANT_OF.get(car_key,"red")))
        var topsm: Array = engm.get("gear_top_kmh",[48.0,82.0])
        var gm: int = int(fl.road_mid_gear)
        road_cap = 0.5*(float(topsm[gm-2]) if gm > 1 else 0.0)+0.5*float(topsm[gm-1])
    elif road_cap < 0.0 and int(fl.get("hold_gear",0)) > 0:
        # the road speed where the held gear meets the limiter
        var eng: Dictionary = CARS.engine(str(VARIANT_OF.get(car_key,"red")))
        var tops: Array = eng.get("gear_top_kmh",[48.0,82.0])
        road_cap = 0.975*float(tops[int(fl.hold_gear)-1])*float(eng.get("limit_rpm",7000.0))/float(eng.get("gear_end_rpm",6700.0))
    for k in range(n):
        var t: float = float(k)*dt
        var ph: Vector2 = phase_at(name,t)
        var inp: Vector4 = inputs(name,t)
        # The game's torque gate: the car cannot move until the engine runs.
        var model_gas: float = inp.y if ph.x >= 3 else 0.0
        model.step(dt*0.5,inp.x,model_gas,inp.z,inp.w)
        model.step(dt*0.5,inp.x,model_gas,inp.z,inp.w)
        if bool(fl.get("hold_car",false)):
            # Standing still with the foot on the brake (in the game: brake + gas, or the start gate).
            model.velocity = Vector2.ZERO
        if road_cap > 0.0 and model.speed_kmh() > road_cap:
            model.velocity = model.velocity.normalized()*road_cap/3.6
        var tel: PackedFloat32Array = Tel.capture(model,inp.y,inp.z,inp.w,false)
        var kmh: float = model.speed_kmh()
        tick.call({"t":t,"dt":dt,"phase":ph,"tel":tel,"speed_kmh":kmh,"drift_angle":model.drift_angle,
            "gas":inp.y,"brake":inp.z,"handbrake":inp.w,"steer":inp.x,
            "slip":DriveAudio.tyre_slip_from(kmh,model.drift_angle,inp.w),"flags":fl,"model":model,
            "road_cap":road_cap})
