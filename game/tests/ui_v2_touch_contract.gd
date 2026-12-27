extends SceneTree
## Exercise the production input routing, including the full plate outside the grip.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
var errors: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func check(value: bool, message: String) -> void:
    if not value:
        errors.append(message)

func finger(id: int, at: Vector2, down: bool, canceled := false) -> void:
    var e := InputEventScreenTouch.new()
    e.index = id
    e.position = at
    e.pressed = down
    e.canceled = canceled
    root.push_input(e, true)

func _run() -> void:
    Style.profile_override = "mobile"
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/benchmark_oval.json")
    var race = Race.instantiate()
    root.add_child(race)
    var touch = race.touch
    var g: Dictionary = touch._layout()
    var edge: Vector2 = g.drift.position + Vector2.ONE * 2
    var brake: Vector2 = g.brake.get_center()
    var gas: Vector2 = g.gas.get_center()
    check(touch._zone_at(edge) == "drift", "entire lever plate captures")
    finger(8, edge, true)
    finger(2, brake, true)
    check(touch.handbrake == 1 and touch.brake == 1, "independent brake + lever")
    finger(8, Vector2.ZERO, false, true)
    check(touch.handbrake == 0 and touch.brake == 1, "cancel releases only canceled pointer")
    finger(2, brake, false)
    touch.press_blocker = func(): return true
    finger(4, gas, true)
    check(touch.throttle == 0, "lesson dismiss must not accelerate")
    touch.press_blocker = Callable()
    finger(4, gas, false)
    finger(1, gas, true)
    finger(9, edge, true)
    var old_mode: int = race.camera_mode
    finger(6, g.camera.get_center(), true)
    finger(6, g.camera.get_center(), false)
    check(race.camera_mode == (old_mode+1)%3, "camera button hit/draw")
    finger(6, g.pause.get_center(), true)
    check(race.paused and touch.throttle == 0 and touch.handbrake == 0, "pause clears held inputs")
    finger(6, g.pause.get_center(), false)
    race._toggle_pause()
    check(not race.paused and touch.throttle == 0 and touch.handbrake == 0, "resume remains neutral")
    finger(7, edge, true)
    # A notification without an OS cancel is a separate diagnostic from a canceled touch.
    root.propagate_notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
    root.propagate_notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
    print("FOCUS ONLY (no backend cancel) lever=", touch.handbrake)
    finger(7, edge, false, true)
    check(touch.handbrake == 0, "focus resume + backend cancel")
    if errors.is_empty():
        print("PASS: independent touch cancel, gates, pause neutralization and camera")
    race._restart()
    print("SOLO RESTART contacts=", touch.contacts, " axes=", [touch.steer,touch.throttle,touch.brake,touch.handbrake])
    check(not race.paused and touch.contacts.is_empty() and race.hud.score == 0, "restart after release")
    touch.release_all()
    finger(11, gas, true)
    finger(12, edge, true)
    race._restart()
    print("SOLO RESTART while held axes=", [touch.steer,touch.throttle,touch.brake,touch.handbrake])
    check(touch.throttle == 0 and touch.handbrake == 0, "solo restart with a held pedal")
    # Exercise the real finish handoff while two distinct touch contacts exist.
    finger(11, gas, true)
    finger(12, edge, true)
    race.finished = true
    race._show_results()
    check(touch.contacts.is_empty() and touch.handbrake == 0 and touch.throttle == 0
        and not touch.visible and not race.hud.visible and race.results_open, "finish clears and hides controls")
    race._restart()
    check(touch.visible and race.hud.visible and not race.results_open and touch.contacts.is_empty(), "restart from finish")
    print("FINISH + restart contacts=",touch.contacts," hud=",race.hud.visible," result=",race.results_open)
    race.queue_free()
    for frame in 4:
        await process_frame
    for message in errors:
        printerr("FAIL: ", message)
    if errors.is_empty():
        print("PASS: full lever, independent pointers, cancel, lesson gate, pause/camera and restart")
    quit(0 if errors.is_empty() else 1)
