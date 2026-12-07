extends "res://scripts/driving/drive_model.gd"
## Winter driver keeps the configured car tune as a fixed reference. The normal
## RWD integrator, speed governor, inputs, grade and collision response are shared.
const Surface = preload("surface.gd")
var contact := Surface.DRY
var wheel_spin := 0.0
var _base := PackedFloat64Array()
const PARAMS := ["front_grip","rear_grip","rear_slide_grip","brake_accel","drive_accel",
    "reverse_accel","rolling_drag","reattach_seconds","countersteer_assist","power_loss_max","flick_yaw_impulse","yaw_torque_gain"]

func set_contact(w: Vector4) -> void:
    if _base.is_empty():
        for key in PARAMS:
            _base.append(get(key))
    contact = w
    front_grip = _base[0]*w.dot(Surface.LATERAL)
    rear_grip = _base[1]*w.dot(Surface.REAR)
    rear_slide_grip = _base[2]*w.dot(Surface.LATERAL)
    brake_accel = _base[3]*w.dot(Surface.BRAKE)
    drive_accel = _base[4]*w.dot(Surface.LONGITUDINAL)
    reverse_accel = _base[5]*w.dot(Surface.LONGITUDINAL)
    rolling_drag = _base[6]*w.dot(Surface.ROLL)
    reattach_seconds = _base[7]*w.dot(Surface.RECOVERY)
    countersteer_assist = _base[8]*w.dot(Surface.COUNTER)
    power_loss_max = minf(0.88,_base[9]+(1.0-w.dot(Surface.REAR))*0.35)
    flick_yaw_impulse = _base[10]*(1.0+(1.0-w.dot(Surface.ENTRY))*0.45)
    yaw_torque_gain = _base[11]*(1.0+0.95*(1.0-w.dot(Surface.LATERAL)))
    entry_grip = w.dot(Surface.ENTRY)
    drive_grip = w.dot(Surface.LONGITUDINAL)

func step(dt: float, steer: float, gas: float, brake: float, hand: float) -> void:
    super.step(dt,steer,gas,brake,hand)
    var demand := maxf(0, gas*gas-contact.dot(Surface.REAR)*rear_traction)*(1.0-contact.x)
    wheel_spin = move_toward(wheel_spin,demand,dt*5.0)
