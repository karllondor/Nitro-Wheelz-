extends SceneTree
## Dev capture: the garage STANCE and STEERING tabs with the camera at the wheel (not a pass/fail test).
## usage: godot --path game --script res://tests/garage_stance_shots.gd -- OUT_DIR [car]
const GARAGE = preload("res://scenes/garage.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")
const STANCE = preload("res://scripts/vehicles/car_stance.gd")

func _initialize() -> void:
    call_deferred("_run")

func _shot(path: String) -> void:
    for i in range(6):
        await process_frame
    root.get_texture().get_image().save_png(path)

func _run() -> void:
    var args := OS.get_cmdline_user_args()
    var out: String = args[0] if args.size() > 0 else "/tmp"
    var id: String = args[1] if args.size() > 1 else "a86_kaiju"
    var had := FileAccess.file_exists(STANCE.PATH)
    var saved := FileAccess.get_file_as_string(STANCE.PATH) if had else ""
    DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    CARS.set_factory_test_models(true)
    CARS.select(id)
    var garage = GARAGE.instantiate()
    garage.navigate_enabled = false
    root.add_child(garage)
    for i in range(10):
        await process_frame
    (garage.find_child("TUNING & UPGRADES", true, false) as Button).pressed.emit()
    for i in range(6):
        await process_frame
    (garage.find_child("STANCE", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("stance_front.png"))
    for i in range(3):
        (garage.find_child("Stance camber_front more", true, false) as Button).pressed.emit()
        (garage.find_child("Stance spacer_mm_front more", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("stance_front_more.png"))
    (garage.find_child("Stance camber_rear more", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("stance_rear.png"))
    (garage.find_child("STEERING", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("steer_standard.png"))
    (garage.find_child("Steering kit odessa_cnc", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("steer_odessa.png"))
    (garage.find_child("Steering kit wisefab_angle", true, false) as Button).pressed.emit()
    await create_timer(0.7).timeout
    await _shot(out.path_join("steer_wisefab.png"))
    if had:
        FileAccess.open(STANCE.PATH, FileAccess.WRITE).store_string(saved)
    else:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(STANCE.PATH))
    quit(0)
