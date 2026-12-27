extends "res://scripts/driving/drive_model.gd"
## Winter driver keeps the configured car tune as a fixed reference. The normal
## RWD integrator, speed governor, inputs, grade and collision response are shared.
const Surface = preload("surface.gd")
var axes := Surface.blend_axes(Surface.NAMES)
var contact := Surface.DRY
var front_contact := Surface.DRY
var rear_contact := Surface.DRY
var wheel_spin := 0.0
var _base := PackedFloat64Array()
const PARAMS := ["front_grip","rear_grip","rear_slide_grip","brake_accel","drive_accel",
    "reverse_accel","rolling_drag","reattach_seconds","countersteer_assist","power_loss_max","flick_yaw_impulse","yaw_torque_gain"]

func set_contact(w: Vector4) -> void:
    set_axle_contacts(w, w)

## The steering axle takes its grip from its own tyres. RWD drive and slide
## recovery follow the rear contact, while braking includes both axles.
func set_axle_contacts(front: Vector4, rear: Vector4) -> void:
    if not _base.is_empty() and front_contact == front and rear_contact == rear:
        return
    if _base.is_empty():
        for key in PARAMS:
            _base.append(get(key))
    front_contact = front
    rear_contact = rear
    contact = (front + rear) * 0.5
    front_grip = _base[0]*front.dot(axes.lateral)
    rear_grip = _base[1]*rear.dot(axes.rear)
    rear_slide_grip = _base[2]*rear.dot(axes.lateral)
    brake_accel = _base[3]*rear.lerp(front,0.62).dot(axes.brake)
    drive_accel = _base[4]*rear.dot(axes.longitudinal)
    reverse_accel = _base[5]*rear.dot(axes.longitudinal)
    rolling_drag = _base[6]*contact.dot(axes.roll)
    reattach_seconds = _base[7]*rear.dot(axes.recovery)
    countersteer_assist = _base[8]*front.dot(axes.counter)
    power_loss_max = minf(0.88,_base[9]+(1.0-rear.dot(axes.rear))*0.35)
    flick_yaw_impulse = _base[10]*(1.0+(1.0-rear.dot(axes.entry))*0.45)
    yaw_torque_gain = _base[11]*(1.0+0.95*(1.0-rear.dot(axes.lateral)))
    entry_grip = rear.dot(axes.entry)
    drive_grip = rear.dot(axes.longitudinal)

func step(dt: float, steer: float, gas: float, brake: float, hand: float) -> void:
    super.step(dt,steer,gas,brake,hand)
    var demand := maxf(0, gas*gas-rear_contact.dot(axes.rear)*rear_traction)*rear_contact.dot(axes.spin)
    wheel_spin = move_toward(wheel_spin,demand,dt*5.0)
