extends SceneTree

const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Tokens = preload("res://scripts/ui/v2/nw_tokens.gd")
const TrackPath = "res://tracks/benchmark_oval.json"
## Full production race at each native window size. Set OUT_DIR to an existing directory.
var output := OS.get_environment("OUT_DIR")
var reports: Array = []
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    ProjectSettings.set_setting("nitro/selected_track", TrackPath)
    for profile in ["pc", "mobile", "web"]:
        Style.profile_override = profile
        var sizes := [Vector2i(800,600),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440)]
        if profile == "mobile":
            sizes = [Vector2i(720,1280),Vector2i(1080,1920),Vector2i(1080,2160),Vector2i(1080,2400),Vector2i(1440,3200)]
        elif profile == "web":
            sizes = [Vector2i(1280,720)]
        for window_size: Vector2i in sizes:
            root.size = window_size
            await process_frame
            Tokens.simulated_insets = Vector4(0,56,0,42) if profile == "mobile" else Vector4.ZERO
            var race = Race.instantiate()
            root.add_child(race)
            for frame in 4:
                await process_frame
            if race.model == null or race.touch.visible != (profile == "mobile"):
                failures.append("race/profile " + str([profile,window_size]))
                quit(1)
                return
            var metrics: Dictionary = Style.live_metrics(root)
            var controls: Dictionary = race.touch._layout()
            var info := {"window_px":[window_size.x,window_size.y],"profile":profile,"track":TrackPath,"viewport":str(root.get_visible_rect()),"render_device":RenderingServer.get_video_adapter_name(),"stretch":Style.stretch_scale(root),"simulated_safe_area_viewport":str(Tokens.layout(root).safe),"hud_viewport_units":{},"touch_viewport_units":{},"input_trace":[]}
            for key in metrics:
                info.hud_viewport_units[key] = str(metrics[key])
            for key in controls:
                info.touch_viewport_units[key] = str(controls[key])
            var full_cameras: bool = window_size == Vector2i(1280,720) or window_size == Vector2i(720,1280)
            for camera in (3 if full_cameras else 1):
                race.set_camera_mode(camera, false)
                for frame in 4:
                    await process_frame
                await shot(race,profile,window_size,"idle")
            if profile == "mobile":
                var touch = race.touch
                var steering: Vector2 = controls.joystick_center + Vector2(0.5 * controls.joystick_radius, 0.0)
                var gas: Vector2 = controls.gas.get_center()
                var lever: Vector2 = controls.drift.get_center()
                var brake: Vector2 = controls.brake.get_center()
                var outside := root.get_visible_rect().size * 0.50
                var half_steer := pow(0.5, 0.74)
                for input in [
                    [3,steering,"press",half_steer,0,0,0], [5,gas,"press",half_steer,1,0,0],
                    [7,lever,"press",half_steer,1,0,1], [7,outside,"drag",half_steer,1,0,1],
                    [8,lever,"press",half_steer,1,0,1], [7,outside,"release",half_steer,1,0,1],
                    [5,gas,"release",half_steer,0,0,1], [5,brake,"press",half_steer,0,1,1],
                    [8,lever,"release",half_steer,0,1,0], [3,steering,"release",0,0,1,0],
                    [5,brake,"release",0,0,0,0]]:
                    if input[2] == "drag":
                        var drag := InputEventScreenDrag.new()
                        drag.index = input[0]
                        drag.position = input[1]
                        root.push_input(drag, true)
                    else:
                        var evt := InputEventScreenTouch.new()
                        evt.index = input[0]
                        evt.position = input[1]
                        evt.pressed = input[2] == "press"
                        root.push_input(evt, true)
                    var values := [touch.steer,touch.throttle,touch.brake,touch.handbrake]
                    for field in 4:
                        if not is_equal_approx(values[field],float(input[3+field])):
                            failures.append("input mismatch " + str([window_size,input,values]))
                    info.input_trace.append([input[0],input[2],values])
                    if input[0] == 7 and input[2] == "press" and window_size == Vector2i(720,1280):
                        for frame in 5:
                            await process_frame
                        await shot(race,profile,window_size,"held")
            reports.append(info)
            race.queue_free()
            await process_frame
    var data := FileAccess.open(output.path_join("geometry-and-input.json"),FileAccess.WRITE)
    data.store_string(JSON.stringify({"commit":OS.get_environment("TESTED_SHA"),"reports":reports,"failures":failures},"  "))
    data.close()
    if not failures.is_empty():
        for error in failures:
            printerr("FAIL: ",error)
        quit(1)
        return
    print("PASS: viewport capture, geometry and independent touch sequences")
    quit(0)

func shot(race, profile: String, window_size: Vector2i, state: String) -> void:
    await RenderingServer.frame_post_draw
    var img := root.get_texture().get_image()
    var label := "%s_%dx%d_%s_%s" % [profile,window_size.x,window_size.y,str(race.hud.mode).replace(" ","-"),state]
    if img.get_size() != window_size or img.save_png(output.path_join(label+".png")) != OK:
        failures.append("capture " + label + " actual=" + str(img.get_size()))
    else:
        print("CAPTURE ",label," ",img.get_size()," ",str(race.track.track_id))
