extends SceneTree
## The callbacks must fire on the first press, independent of the timer.
const PAUSE = preload("res://scripts/ui/race_pause.gd")
var failures: Array[String] = []

func _initialize() -> void:
    call_deferred("_run")

func _check(ok: bool, message: String) -> void:
    if not ok:
        failures.append(message)

func _run() -> void:
    for park: bool in [false,true]:
        var menu = PAUSE.new()
        root.add_child(menu)
        var calls: Array[String] = []
        var opts := {}
        if park:
            opts = {"restart":"RECOVER CAR","leave":"RETURN TO MENU",
                "reset":func(): calls.append("reset")}
        menu.show_pause(func(): calls.append("resume"),func(): calls.append("restart"),
            func(): calls.append("garage"),Callable(),Callable(),"",opts,{})
        await process_frame
        var names: Array[String] = ["RESUME", "RECOVER CAR" if park else "RESTART",
            "RETURN TO MENU" if park else "GARAGE / MENU"]
        var expected: Array[String] = ["resume","restart","garage"]
        if park:
            names.append("RESET TRAINING OBJECTS")
            expected.append("reset")
        for i in names.size():
            var button: Button = null
            for child in menu.find_children("*","Button",true,false):
                var candidate := child as Button
                # Godot sanitises slash characters in node names. The visible
                # GARAGE / MENU label is authoritative, as are the other IDs.
                if str(candidate.name) == names[i] or candidate.text == names[i]:
                    button = candidate
                    break
            _check(button != null and not button.disabled,"visible enabled "+names[i])
            if button == null:
                continue
            var count := calls.size()
            button.pressed.emit()
            _check(calls.size() == count+1 and calls.back() == expected[i],
                "first press must execute "+names[i])
        menu.queue_free()
        await process_frame
    if failures.is_empty():
        print("PASS: race and Park pause actions execute on the first press")
        quit(0)
    else:
        printerr("FAIL: "+"; ".join(failures))
        quit(1)
