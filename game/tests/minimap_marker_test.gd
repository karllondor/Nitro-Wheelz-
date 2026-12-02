extends SceneTree
## Owner's Task 03 CHASE reference. Verify the actual compass, vehicle yaw,
## projected road, independent finish and marker, plus the printed pixels.
const HUD = preload("res://scripts/ui/race_hud.gd")
const Style = preload("res://scripts/ui/hud_style.gd")

class TestRace extends Node3D:
    var model := NitroDriveModel.new()

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var old_accent := Style.accent_name
    var old_profile := Style.profile_override
    Style.profile_override = "pc"
    var race := TestRace.new()
    var layer := CanvasLayer.new()
    var hud := HUD.new()
    root.add_child(race)
    race.add_child(layer)
    layer.add_child(hud)
    var failure := await _checks(hud,race.model)
    race.free()
    Style.set_accent(old_accent)
    Style.profile_override = old_profile
    if not failure.is_empty():
        printerr("FAIL: ",failure)
        quit(1)
        return
    print("PASS: circular map, north-up projection, real heading at constant progress, finish, open endpoints and palette")
    quit()

func _checks(hud: NitroRaceHUD, model: NitroDriveModel) -> String:
    hud.track_points = PackedVector2Array([Vector2(-10,-40),Vector2(20,-18),Vector2(8,15),Vector2(0,40)])
    hud.closed_loop = false
    hud.start_progress = 0.11
    hud.finish_progress = 0.89
    hud.track_progress = 0.5
    var face := hud._map_face
    for side in [125,176,265]:
        var box := Rect2(32,40,side,side)
        for accent in Style.ACCENT_ORDER:
            Style.set_accent(accent)
            for heading in [0.0,PI/2,PI,-PI/2]:
                model.heading = heading
                hud._minimap(box)
                if not Vector2.UP.rotated(face.arrow.rotation).is_equal_approx(model.forward()):
                    return "arrow did not follow the stationary car's actual yaw"
                if not face.arrow.position.is_equal_approx(hud._map_point(hud.point_at_progress(0.5),box)):
                    return "changing heading moved the arrow off race progress"
        if hud._map_point(Vector2.UP,box).x != hud._map_point(Vector2.ZERO,box).x:
            return "world north must project straight up"
        if hud._map_point(Vector2.UP,box).y >= hud._map_point(Vector2.ZERO,box).y:
            return "north was inverted"
        for p in face.route:
            if p.distance_to(box.get_center())+face.radius*0.18 > face.radius:
                return "route and arrow exceed the rim"
        if face.loop or face.start.is_equal_approx(face.finish) or not face.finish.is_equal_approx(hud._map_point(hud.point_at_progress(0.89),box)):
            return "open start and checkered finish must use the real timing lines"
        if face.section.size() < 2 or not face.section[-1].is_equal_approx(face.arrow.position):
            return "active course section must meet the car"
    var live: Rect2 = hud._instrument_layout().map
    hud.track_progress = 0
    hud._minimap(live)
    if not face.section.is_empty() or not face.arrow.position.is_equal_approx(face.route[0]):
        return "open start must not highlight a segment from its finish"
    hud.track_progress = 1
    hud._minimap(live)
    if not face.arrow.position.is_equal_approx(face.route[-1]):
        return "open end must not wrap"
    hud.closed_loop = true
    hud.finish_progress = 1.0
    hud.track_progress = 0.56
    hud._minimap(live)
    if not face.loop or not face.finish.is_equal_approx(face.route[0]) or not face.route[-1].is_equal_approx(face.route[0]):
        return "circuit finish must return to its timing line"
    if DisplayServer.get_name() != "headless":
        for frame in 3:
            await process_frame
        await RenderingServer.frame_post_draw
        var image := root.get_texture().get_image()
        var transform := root.get_final_transform()
        var extent := Vector2.ONE*face.radius*0.18
        var arrow_px := Rect2i(transform*Rect2(face.arrow.position-extent,extent*2.0))
        var amber := 0
        var light := 0
        for y in range(arrow_px.position.y,arrow_px.end.y):
            for x in range(arrow_px.position.x,arrow_px.end.x):
                var col := image.get_pixel(x,y)
                if col.r > 0.85 and col.g > 0.28 and col.g < 0.81 and col.b < 0.37:
                    amber += 1
                if col.r > 0.86 and col.g > 0.84 and col.b > 0.70:
                    light += 1
        if amber < 8 or light < 5:
            return "the rendered cursor lost its orange fill or light keyline: %d, %d" % [amber,light]
        print("GPU cursor pixels ",amber," amber, ",light," light")
    return ""
