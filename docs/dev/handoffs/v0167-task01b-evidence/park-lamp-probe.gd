extends "res://tests/capture_production_lighting.gd"

func _run() -> void:
    ProjectSettings.set_setting("nitro/car_variant", "white")
    ProjectSettings.set_setting("nitro/park_mode", "free")
    _launch(P.PARK_PATH)
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _pose(Vector2(-5,30), 0.0)
    race._apply_time_of_day(TIME.Preset.NIGHT)
    race.set_camera_mode(0, false)
    race._set_lamp_mode(LAMPS.Mode.AUTO)
    await _shot("auto")
    var auto := root.get_texture().get_image()
    race._set_lamp_mode(LAMPS.Mode.OFF)
    await _shot("off")
    var off := root.get_texture().get_image()
    var result := {}
    var scale := Vector2(auto.get_size()) / root.get_visible_rect().size
    for d in [8, 12, 16, 20, 24]:
        var pixel := Vector2i(race.overhead.unproject_position(Vector3(-5,0.06,30-d)) * scale)
        if Rect2i(Vector2i.ZERO, auto.get_size()).grow(-2).has_point(pixel):
            var delta_luma := 0.0
            for x in range(-2, 3):
                for y in range(-2, 3):
                    var at := pixel + Vector2i(x,y)
                    delta_luma += auto.get_pixelv(at).get_luminance() - off.get_pixelv(at).get_luminance()
            result[d] = delta_luma * 255.0 / 25.0
    print("NIGHT_LAMP delta_luma_255 ", JSON.stringify(result))
    quit(int(errors > 0 or result.is_empty()))
