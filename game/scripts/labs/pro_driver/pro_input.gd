extends RefCounted
class_name NitroProInput
## The driver's hands: the SAME InputMap actions a keyboard or pad player uses
## (steer_left / steer_right / throttle / brake / handbrake, plus action_secondary for the Park's
## START CARGO RUN button). The race reads them exactly as it reads a human. Nothing else is
## written to the car. Releasing the actions hands the car straight back (manual takeover/STOP).

const ACTIONS: Array[StringName] = [&"steer_left", &"steer_right", &"throttle", &"brake", &"handbrake"]

static func apply(u: Vector4) -> void:
    var steer := clampf(u.x, -1.0, 1.0)
    if steer > 0.0005:
        Input.action_release(&"steer_left")
        Input.action_press(&"steer_right", steer)
    elif steer < -0.0005:
        Input.action_release(&"steer_right")
        Input.action_press(&"steer_left", -steer)
    else:
        Input.action_release(&"steer_left")
        Input.action_release(&"steer_right")
    _axis(&"throttle", u.y)
    _axis(&"brake", u.z)
    _axis(&"handbrake", u.w)

static func _axis(action: StringName, value: float) -> void:
    if value > 0.0005:
        Input.action_press(action, clampf(value, 0.0, 1.0))
    else:
        Input.action_release(action)

static func release_all() -> void:
    for a in ACTIONS:
        Input.action_release(a)
    Input.action_release(&"action_secondary")

## What the race would read for the four driving inputs right now (for logging and tests).
static func read() -> Vector4:
    return Vector4(Input.get_axis(&"steer_left", &"steer_right"), Input.get_action_strength(&"throttle"),
        Input.get_action_strength(&"brake"), Input.get_action_strength(&"handbrake"))
