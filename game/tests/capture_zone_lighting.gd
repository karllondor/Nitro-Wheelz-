extends SceneTree
## Issue #48 developer capture (needs a display, e.g. xvfb + llvmpipe):
##   OUT_DIR=/abs/dir LABEL=after xvfb-run -a godot --path game --rendering-driver opengl3 \
##     --resolution 1200x540 --script res://tests/capture_zone_lighting.gd
## Builds a TOUGE MOUNTAIN loop (seed 1, ROAD surface, Club event) in the Terrain Builder,
## parks the car on the first OUTSIDE drift zone and saves both cameras in GOLDEN HOUR
## (sun + cast shadows) and NIGHT (headlights) with Android shadow settings. Prints the
## mean luminance of the zone paint inside and outside the car's sun shadow.
const BUILDER = preload("res://scenes/terrain_builder.tscn")
const TT = preload("res://scripts/world/terrain/terrain_track.gd")
const RACE = preload("res://scenes/race.tscn")
const TIME = preload("res://scripts/lighting/time_of_day.gd")
const PATH := "user://zone_lighting_touge.json"

var out := OS.get_environment("OUT_DIR")
var label := OS.get_environment("LABEL")

func _initialize() -> void:
    call_deferred("_run")

func _frame() -> Image:
    for i in 3:
        await process_frame
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func _run() -> void:
    if out == "":
        out = "user://zone_lighting"
    if label == "":
        label = "run"
    DirAccess.make_dir_recursive_absolute(out)
    DirAccess.remove_absolute("user://nitro_terrain_builder_draft.json")
    var b: Node3D = BUILDER.instantiate()
    root.add_child(b)
    await process_frame
    b._pick_country("japan")
    b._pick_landscape("jp_touge")
    b.terrain_seed = 1
    b._pick_event("club")
    b.generate_terrain(false)
    b._enter_build()
    TT.generate_loop(b.grid, b.world.field, b.descriptor(), 7)
    b.route_start = TT.route_order(b.grid)["order"][0]
    b.road_style = "road"
    b._after_edit()
    b._write(PATH, "ZONE TOUGE", "player_terrain_track")
    root.remove_child(b)
    b.free()
    ProjectSettings.set_setting("nitro/selected_track", PATH)
    RenderingServer.directional_shadow_atlas_set_size(2048, true)
    RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
    var race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    for i in 10:
        await process_frame
    while not race.track.pending_terrain.is_empty() or not race.is_physics_processing():
        await process_frame
    race.set_physics_process(false)
    race.touch.hide()
    var z: Dictionary = race.track.event_layout.zones.filter(func(zone): return zone.kind == "OUTSIDE").front()
    var frame: Dictionary = race.track._road_at_arc((z.a + z.b) * 0.5)
    var forward := Vector2(frame.across.y, -frame.across.x)
    race.model.reset(frame.centre + frame.across * z.d, atan2(forward.x, -forward.y))
    race.road_y = frame.y
    race.car_y = frame.y
    race._update_visuals()
    race._snap_cameras()
    var sun: DirectionalLight3D = race.track.find_children("*", "DirectionalLight3D", true, false).back()
    var paint := race.track.get_node("Road paint") as MeshInstance3D
    for camera in ["top", "chase"]:
        if camera == "chase":
            race._toggle_camera()
        for preset in [TIME.Preset.GOLDEN_HOUR, TIME.Preset.NIGHT]:
            race._apply_time_of_day(preset)
            for i in 30:
                await process_frame
            var lit := await _frame()
            lit.save_png(out.path_join("%s-%s-%s.png" % [label, camera, TIME.LABELS[preset].to_lower().replace(" ", "-")]))
            if preset != TIME.Preset.GOLDEN_HOUR:
                continue
            # Zone pixels: paint hidden vs shown; shadowed: sun shadows on vs off.
            paint.visible = false
            var bare := await _frame()
            paint.visible = true
            sun.shadow_enabled = false
            var flat := await _frame()
            sun.shadow_enabled = true
            var in_shadow := Vector2.ZERO
            var in_sun := Vector2.ZERO
            for y in range(0, lit.get_height(), 2):
                for x in range(0, lit.get_width(), 2):
                    var c := lit.get_pixel(x, y)
                    var d := c - bare.get_pixel(x, y)
                    if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) < 0.04:
                        continue
                    if flat.get_pixel(x, y).get_luminance() - c.get_luminance() > 0.03:
                        in_shadow += Vector2(c.get_luminance(), 1)
                    else:
                        in_sun += Vector2(c.get_luminance(), 1)
            print("ZONE %s %s paint_px_sun=%d lum=%.3f paint_px_shadow=%d lum=%.3f" % [label, camera,
                in_sun.y, in_sun.x / maxf(in_sun.y, 1), in_shadow.y, in_shadow.x / maxf(in_shadow.y, 1)])
    quit(0)
