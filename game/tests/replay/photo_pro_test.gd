extends SceneTree
const Store = preload("res://scripts/replay/replay_store.gd")
const Presets = preload("res://scripts/replay/replay_camera_presets.gd")
const Lens = preload("res://scripts/replay/replay_photo_lens.gd")
const Director = preload("res://scripts/replay/replay_director.gd")
var failures := 0
var trace := PackedStringArray()

func _initialize() -> void:
    _run.call_deferred()

func check(result: bool, message: String) -> void:
    if result:
        trace.append(message)
    else:
        failures += 1
        push_error(message)

func _run() -> void:
    _collection()
    var take := Store.read(Store.LAST)
    if not take:
        push_error("Run recording_test in this profile before Photo Pro QA.")
        quit(1)
        return
    var studio = preload("res://scenes/replay/studio.tscn").instantiate()
    studio.current_take = take
    root.add_child(studio)
    if studio.stage == null:
        push_error("Photo Pro fixture layout does not match.")
        quit(1)
        return
    while studio.state != studio.PAUSED:
        await process_frame
    var director: Director = studio.stage.director
    check(Director.AUTO_LIBRARY == [Director.TRACKSIDE,Director.AERIAL,Director.FRONT_ATTACK,
        Director.SIDE_PROFILE,Director.HIGH_REAR,Director.DRONE,Director.GRAPHIC,
        Director.REAR_HERO,Director.FRONT_DRONE], "Owner AUTO library and ordering")
    check(director.cuts[0] == Director.TRACKSIDE, "Trackside starts the clear oval fixture")
    studio.seek(4.0)
    director.select_mode(Director.FRONT_ATTACK)
    director.frame(studio.seconds,studio.stage.row)
    var fixed_side: Vector3 = studio.stage.car_pose().affine_inverse()*studio.stage.camera.global_position
    director.select_mode(Director.FRONT_DRONE)
    director.frame(studio.seconds,studio.stage.row)
    var camera: Camera3D = studio.stage.camera
    var fpv := camera.global_transform
    check(fixed_side.z < 0.0 and (studio.stage.car_pose().affine_inverse()*fpv.origin).z < 0.0
        and fpv.origin.distance_to(studio.stage.car_pose()*fixed_side) > 1.0, "Front attack and FPV frame the nose separately")
    director.frame(8.0,take.sample(8.0))
    director.frame(4.0,take.sample(4.0))
    check(camera.global_transform.is_equal_approx(fpv), "Front drone backward seek reproduces exact framing")
    var hash_before := FileAccess.get_sha256(Store.DIR.path_join(Store.LAST))
    studio.begin_edit()
    studio.use_preset(studio.presets.entries[1])
    var static_shot: Dictionary = studio.photo_snapshot()
    check(static_shot.relative and static_shot.pose.origin.z > 0.0, "Rear Cinematic Static is car-relative")
    studio.toggle_frame_lock(true)
    var pose := camera.global_transform
    var fov := camera.fov
    var original: String = studio.stage.variant
    studio.cycle_car()
    studio.seek_photo(6.0)
    var lens: Lens = studio.stage.photo_lens
    lens.time_override = Lens.TimeOfDay.Preset.GOLDEN_HOUR
    lens.depth = 0.22
    lens.focus_m = 9.5
    lens.exposure_ev = 0.8
    studio.refresh_photo()
    check(studio.stage.variant != original and studio.seconds == 6.0 and camera.global_transform.is_equal_approx(pose)
        and camera.fov == fov, "Frame Lock preserves pose and FOV through car, playhead, time and lens changes")
    check((camera.attributes is CameraAttributesPractical) == Lens.native_depth(), "DOF capability selects Practical only on native supported renderers")
    check(camera.environment != null and is_equal_approx(camera.environment.tonemap_exposure,
        camera.get_world_3d().environment.tonemap_exposure*pow(2.0,0.8)), "Exposure uses an independent camera-local environment")
    if DisplayServer.get_name() != "headless":
        await _native_lens(studio)
    studio._finish_edit(false)
    check(camera.environment == null and camera.attributes == null and not director.frame_locked,
        "Cancel restores the previous lens and frame lock")
    check(hash_before == FileAccess.get_sha256(Store.DIR.path_join(Store.LAST)), "Original replay retains all bytes")
    studio._close()
    await process_frame
    print("PHOTO_PRO ", RenderingServer.get_current_rendering_method(), " assertions=",trace.size(), " failed=",failures,
        " ",trace)
    if failures == 0:
        print("PASS: Photo Pro collection, Frame Lock, exposure and renderer capability")
    quit(int(failures > 0))

func _collection() -> void:
    var path := "user://photo-pro-test-%d.cfg" % Time.get_ticks_usec()
    var presets := Presets.new(path)
    check(presets.open() == OK and presets.entries.size() == 6, "Seeds exactly six owner presets")
    var first := presets.entries[0]
    var second := presets.entries[1]
    check(presets.save(0,"Edited",first) == OK and presets.entries[0].id == first.id, "Rename keeps stable ID")
    check(presets.save(-1,"Duplicate",second) == OK and presets.entries[6].id != second.id, "Duplicate uses an independent ID")
    check(presets.remove(1) == OK, "Remove an owner preset")
    var reopen := Presets.new(path)
    check(reopen.open() == OK and reopen.entries.size() == 6 and reopen.entries[0].name == "Edited"
        and reopen.entries[5].name == "Duplicate" and not reopen.entries.any(func(e):return e.id == second.id),
        "All names, custom presets and deleted starters survive reload")
    while not reopen.entries.is_empty():
        if reopen.remove(0) != OK:
            check(false,"Failed to remove all presets")
            break
    var empty := Presets.new(path)
    check(empty.open() == OK and empty.entries.is_empty(), "Empty user collection is never reseeded")
    DirAccess.remove_absolute(path)

func _native_lens(studio) -> void:
    var lens: Lens = studio.stage.photo_lens
    studio._photo()
    lens.depth = 0.0
    lens.exposure_ev = 0.0
    studio.refresh_photo()
    var sharp := await _image()
    lens.depth = 0.3
    studio.refresh_photo()
    var focused := await _image()
    lens.exposure_ev = 1.0
    studio.refresh_photo()
    var exposed := await _image()
    var blur_delta := _delta(sharp,focused)
    var exposure_delta := _delta(focused,exposed)
    print("LENS_PIXELS ", RenderingServer.get_current_rendering_method(), " dof=",blur_delta," exposure=",exposure_delta)
    check((blur_delta > 0.3) == Lens.native_depth(), "Native pixel difference from depth matches backend capability")
    check(exposure_delta > 3.0, "Independent EV produces a visible exposure adjustment")
    studio._tap(Vector2.ZERO)

func _image() -> Image:
    await process_frame
    await RenderingServer.frame_post_draw
    var frame := root.get_texture().get_image()
    frame.convert(Image.FORMAT_RGB8)
    return frame

func _delta(a: Image,b: Image) -> float:
    var data := a.get_data()
    var other := b.get_data()
    var total := 0.0
    for i in range(0,data.size(),12):
        total += absi(int(data[i])-int(other[i]))
    return total/ceili(data.size()/12.0)
