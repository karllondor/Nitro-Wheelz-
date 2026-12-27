extends Node
## Attach to a disposable export's main scene. Uses the shipped Fuji race,
## three gameplay cameras, four live looks and real WebGL framebuffer reads.
const RACE = preload("res://scenes/race.tscn")
const TOD = preload("res://scripts/lighting/time_of_day.gd")
const DEV = preload("res://scripts/dev_settings.gd")

func _ready() -> void:
    run.call_deferred()

func run() -> void:
    ProjectSettings.set_setting("nitro/selected_track", "res://tracks/fuji_speedway_short.json")
    ProjectSettings.set_setting("nitro/car_variant", "blue")
    DEV.set_render_quality(DEV.RENDER_QUALITY_NAMES.find("LOW"))
    var race = RACE.instantiate()
    add_child(race)
    # Exported games load terrain in slices. Wait for the real second binding
    # before selecting a preset or freezing the car at its starting station.
    var deadline := Time.get_ticks_msec() + 180000
    while race.race_environment.atmosphere_state().is_empty() or not race.track.pending_terrain.is_empty():
        if Time.get_ticks_msec() > deadline:
            printerr("FAIL: terrain did not finish binding")
            return
        await get_tree().process_frame
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    var sheet := Image.create_empty(4 * 240, 3 * 135, false, Image.FORMAT_RGB8)
    for mode in 3:
        race.set_camera_mode(mode, false)
        var seen := []
        for preset in TOD.LABELS.size():
            race._apply_time_of_day(preset)
            race._snap_cameras()
            for i in 4:
                await RenderingServer.frame_post_draw
            var photo := get_viewport().get_texture().get_image()
            photo.resize(240, 135, Image.INTERPOLATE_BILINEAR)
            photo.convert(Image.FORMAT_RGB8)
            if DEV.RENDER_QUALITY_NAMES[DEV.render_quality()] != "LOW" or race.race_environment.atmosphere_state().preset != preset:
                printerr("FAIL: unexpected weather/profile ", race.race_environment.atmosphere_state(), " ", DEV.render_quality())
                return
            var digest := hash(photo.get_data())
            if digest in seen:
                printerr("FAIL: duplicate preset framebuffer")
                return
            seen.append(digest)
            sheet.blit_rect(photo, Rect2i(0, 0, 240, 135), Vector2i(preset * 240, mode * 135))
            print("WEB_RACE ", race.CAMERA_NAMES[mode], " ", TOD.LABELS[preset], " ", digest)
    JavaScriptBridge.eval("window.atmosphereSheet='" + Marshalls.raw_to_base64(sheet.save_png_to_buffer()) + "'", true)
    print("PASS: real Web race preset and camera matrix")
