extends SceneTree
## Exercise the actual race entry menu's selected track (including a saved
## Terrain Builder layout). Each start is fresh; returning within a run keeps ruts.
const Race = preload("res://scenes/race.tscn")
const Season = preload("res://scripts/winter/season.gd")
const Generator = preload("res://scripts/world/track_generator.gd")
const Quality = preload("res://scripts/dev_settings.gd")
const BUILDER_FIXTURE := "docs/dev/handoffs/v0166-task02b-evidence/fixtures/touge-route.json"
const DT := 1.0/120.0
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, label: String) -> bool:
    if not value:
        push_error(label)
        failures += 1
    return value

func run() -> void:
    # This script expects the checker to isolate user data, as for other save tests.
    var mode := OS.get_environment("SNOW_COLD")
    if mode == "write":
        check(Season.selected() == Season.Id.SUMMER, "old/missing preference default")
        Season.select(Season.Id.WINTER)
        print("SNOW_COLD write WINTER")
        quit(1 if failures else 0)
        return
    if mode == "read":
        check(Season.selected() == Season.Id.WINTER, "cold restart lost saved season")
    else:
        Season.select(Season.Id.WINTER)
    Quality.set_render_quality(Quality.RENDER_QUALITY_NAMES.find("LOW"))
    ProjectSettings.set_setting("nitro/car_variant", "red")
    ProjectSettings.set_setting("nitro/park_mode", "free")
    var paths := PackedStringArray()
    for file in DirAccess.get_files_at("res://tracks"):
        if file.ends_with(".json"):
            paths.append("res://tracks/" + file)
    check(paths.size() >= 9, "missing packaged tracks")
    var gen := Generator.generate(812345)
    if check(gen.get("ok",false), "generate random route"):
        paths.append(gen.path)
    var fixture := ProjectSettings.globalize_path("res://").path_join("../" + BUILDER_FIXTURE).simplify_path()
    var content := FileAccess.get_file_as_bytes(fixture)
    if check(not content.is_empty(), "Terrain Builder source fixture missing"):
        var custom := FileAccess.open("user://winter2_saved_touge.json", FileAccess.WRITE)
        custom.store_buffer(content)
        custom.close()
        paths.append("user://winter2_saved_touge.json")
    for path in paths:
        ProjectSettings.set_setting("nitro/selected_track",path)
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        race.set_process(false)
        if not check(race.snow_pass != null and race.winter_fx != null, "winter race setup "+path):
            race.free()
            continue
        var snow = race.race_environment.winter.snow_map
        var start := Vector3(race.snow_pass.wheels.points[2])
        check(snow.stats().chunks == 0 and is_equal_approx(snow.depth_mm(start),55.0), "fresh session "+path)
        var start_pos := Vector2(race.model.position)
        var rut := drive(race)
        var first_depth: float = snow.depth_mm(rut)
        var distance: float = race.model.position.distance_to(start_pos)
        check(first_depth < 53.0 and distance > 1.0, "first moving contact "+path)
        var prior_marks: int = snow.stats().applied_stamps
        race.set_camera_mode((race.camera_mode+1)%3,false)
        check(is_equal_approx(snow.depth_mm(rut),first_depth) and snow.stats().applied_stamps == prior_marks, "camera switch altered snow "+path)
        var id := str(race.track.track_id)
        # Use the final road segment on an open route, the opposite section
        # on a loop, or a second training pad in Park. Leave the start's CPU/GPU working set before coming back.
        var idx := maxi(0,race.track.centerline.size() - 3)
        if race.track.closed_loop:
            idx = race.track.centerline.size() >> 1
        var there := Vector2(race.track.centerline[idx])
        var tangent := there.direction_to(race.track.centerline[idx+1])
        if race.park != null:
            there = Vector2(-55,-145)
            tangent = Vector2(0,-1)
        race.model.reset(there, atan2(tangent.x,-tangent.y))
        race.road_y = race.track.road_height_at(there)
        race.car_y = race.road_y
        race._snap_cameras()
        snow.focus(Vector3(there.x,race.road_y,there.y))
        var other := drive(race)
        var other_depth: float = snow.depth_mm(other)
        check(other_depth < 53.0, "deformed near route end "+path)
        snow.focus(rut)
        check(snow.depth_mm(rut) <= first_depth+0.001, "history on revisit "+path)
        var digest := HashingContext.new()
        digest.start(HashingContext.HASH_SHA256)
        digest.update(var_to_bytes(snow.snapshot()))
        var hex := digest.finish().hex_encode()
        print("SNOW_ROUTE ", JSON.stringify({"track":id,"drive_distance_m":distance,"session_sha256":hex,"start_rut_mm":first_depth,"end_rut_mm":other_depth,
            "revisited_mm":snow.depth_mm(rut),"state":snow.stats()}))
        race.free()
    if failures == 0:
        print("PASS: ",paths.size()," Winter 2 routes with fresh start, driven snow, camera change, second location and revisit")
    quit(1 if failures else 0)

func drive(race) -> Vector3:
    var rut := Vector3.ZERO
    Input.action_press("throttle",0.9)
    for k in 180:
        race._physics_process(DT)
        if k == 113:
            rut = race.snow_pass.wheels.points[2]
    Input.action_release("throttle")
    return rut
