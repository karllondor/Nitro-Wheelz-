extends RefCounted
## NITRO TRACK INTELLIGENCE LAB · phone touch navigation shared by the LAB maps (read-only viewers).
## One finger drags the map, two fingers pinch-zoom (about their midpoint) and pan together.
## Touches are tracked by finger index and only when they BEGIN on the map (not on a panel / button).
## On a device Godot also emulates the mouse from the touch (emulate_mouse_from_touch), so every drag would
## otherwise arrive twice (ScreenDrag + emulated MouseMotion) and pan at double speed: emulated mouse
## events (device == InputEvent.DEVICE_ID_EMULATION) are therefore ignored here. Real desktop mouse /
## wheel / trackpad handling stays in the labs.
##
## The lab provides: `camera` (orthographic top-down Camera3D), `get_viewport()`, `nav_blocked(pos) -> bool`
## (true over a panel) and `nav_changed()` (labels follow the zoom).

const MIN_SIZE := 6.0
const MAX_SIZE := 9000.0

var touches := {}
## Count of navigation updates (tests).
var moves := 0

## True when the event belongs to touch / emulated-mouse navigation (the lab then stops processing it).
func handle(event: InputEvent, lab) -> bool:
    if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
        return true
    if event is InputEventScreenTouch:
        if event.pressed:
            if lab.nav_blocked(event.position):
                touches.erase(event.index)
            else:
                touches[event.index] = event.position
        else:
            touches.erase(event.index)
        return true
    if event is InputEventScreenDrag:
        if not touches.has(event.index):
            return true
        var old: Vector2 = touches[event.index]
        var cur: Vector2 = event.position
        touches[event.index] = cur
        var cam: Camera3D = lab.camera
        var vp: Vector2 = lab.get_viewport().get_visible_rect().size
        var per_old := cam.size / maxf(vp.y, 1.0)
        if touches.size() == 1:
            cam.position -= Vector3(event.relative.x, 0.0, event.relative.y) * per_old
        else:
            var other := Vector2.ZERO
            for k in touches:
                if k != event.index:
                    other = touches[k]
                    break
            var d0 := old.distance_to(other)
            var pos: Vector2 = event.position
            var d1 := pos.distance_to(other)
            if d0 > 1.0 and d1 > 1.0:
                var mid_old := (old + other) * 0.5
                var mid_new := (pos + other) * 0.5
                var world_old := Vector2(cam.position.x, cam.position.z) + (mid_old - vp * 0.5) * per_old
                cam.size = clampf(cam.size * d0 / d1, MIN_SIZE, MAX_SIZE)
                var per_new := cam.size / maxf(vp.y, 1.0)
                var p: Vector2 = world_old - (mid_new - vp * 0.5) * per_new
                cam.position = Vector3(p.x, cam.position.y, p.y)
        moves += 1
        lab.nav_changed()
        return true
    if event is InputEventMagnifyGesture:
        lab.camera.size = clampf(lab.camera.size / maxf(event.factor, 0.01), MIN_SIZE, MAX_SIZE)
        lab.nav_changed()
        return true
    return false
