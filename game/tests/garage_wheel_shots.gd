extends SceneTree
## Dev capture: the garage WHEEL COLOUR tab, every wheel design of a car, stock and recoloured (not pass/fail).
## usage: XDG_DATA_HOME=<empty dir> godot --path game --script res://tests/garage_wheel_shots.gd -- OUT_DIR [car]
const GARAGE = preload("res://scenes/garage.tscn")
const CARS = preload("res://scripts/vehicles/car_catalog.gd")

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
    (garage.find_child("WHEEL COLOUR", true, false) as Button).pressed.emit()
    await create_timer(0.8).timeout
    var count: int = (CARS.cosmetic_profile(id).get("cosmetics", {}).get("wheels", []) as Array).size()
    for n in range(count):
        await _shot(out.path_join("%s_design%02d_stock.png" % [id, n]))
        (garage.find_child("Wheel colour GOLD", true, false) as Button).pressed.emit()
        await create_timer(0.5).timeout
        await _shot(out.path_join("%s_design%02d_gold.png" % [id, n]))
        (garage.find_child("Wheel colour TEAL", true, false) as Button).pressed.emit()
        await create_timer(0.5).timeout
        await _shot(out.path_join("%s_design%02d_turq.png" % [id, n]))
        (garage.find_child("Wheel colour STOCK", true, false) as Button).pressed.emit()
        await create_timer(0.3).timeout
        (garage.find_child("Wheel colour next design", true, false) as Button).pressed.emit()
        await create_timer(0.8).timeout
    quit(0)
