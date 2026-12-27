extends "res://tests/capture_rendering_quality.gd"
## Set TRACK=park CAMS=chase PRESETS=DAY PROFILE=HIGH TREES=1 QUICK=1.
## Exercise both Lada geometry slots in one view and both split bumper states.
func _pair(key: String) -> void:
    var white: NitroGlbCar = race.car_root
    var red := NitroCarCatalog.make("red") as NitroGlbCar
    race.add_child(red)
    race.model.reset(Vector2(222, -2), 0)
    race.car_y = race.track.road_height_at(race.model.position)
    race._update_visuals()
    red.transform = white.transform
    red.position += Vector3(3.2, 0, 0.8)
    red.rotate_y(-0.16)
    red.set_motion(0.35, 7.0, 0.11)
    white.set_motion(-0.3, 9.0, 0.07)
    var cam := root.get_camera_3d()
    cam.position = white.position + Vector3(4, 2.8, -10.5)
    cam.look_at(white.position + Vector3(1.5, 0.5, 0))
    cam.fov = 43
    _save(await _frame(3), key + "-two-cars")
    var damage: Node = race.park.damage
    var at: Vector2 = race.model.position
    damage.impact(0, at, 0, at + Vector2(0.8,-2), Vector2.UP*10, 10)
    damage.impact(0, at, 0, at + Vector2(-0.8,2), Vector2.DOWN*10, 10)
    assert(damage.mounts[0] == 1 and damage.mounts[1] == 2)
    damage.parts[0].animate(0.1, 10, 0.8)
    _save(await _frame(3), key + "-dangling")
    damage.clock += 0.7
    race.model.velocity = Vector2(3, -13)
    damage.impact(0, at, 0, at + Vector2(-0.8,-2), Vector2(-1,-3), 12)
    assert(damage.mounts[0] == 0 and damage.parts[0].debris != null)
    for tick in 24:
        await physics_frame
    damage.parts[0].debris.freeze = true
    _save(await _frame(3), key + "-detached")
    damage._repair(0)
    assert(damage.mounts[0] == 3 and damage.mounts[1] == 3)
    _save(await _frame(3), key + "-repaired")
    red.free()

func _bench() -> Dictionary:
    return {}

func _far(_key: String, _mode: int) -> void:
    pass
