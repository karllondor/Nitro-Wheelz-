extends Node
## Run as a scene so the race uses its normal asynchronous terrain load.
const RACE = preload("res://scenes/race.tscn")
const TRACK := "res://tracks/fuji_speedway_short.json"

func _ready() -> void:
    _run.call_deferred()

func _run() -> void:
    ProjectSettings.set_setting("nitro/selected_track", TRACK)
    for hold in [true, false]:
        var race = RACE.instantiate()
        add_child(race)
        if race.track.pending_terrain.is_empty():
            _fail("Fuji did not enter the asynchronous loading path")
            return
        var sfx: NitroDriveAudio = race.sfx
        var explicit_activation := sfx.has_method("is_active")

        _press_pause()
        if not hold:
            _press_pause()
        while not race.track.pending_terrain.is_empty():
            var idle := not bool(sfx.call("is_active")) if explicit_activation else sfx.synth_player.stream_paused
            if not idle:
                _fail("pause input started engine playback during loading")
                return
            await get_tree().process_frame

        if race.paused != hold or sfx.synth_player.stream_paused != hold:
            _fail("audio pause no longer matches the race when terrain becomes ready")
            return
        if explicit_activation and not bool(sfx.call("is_active")):
            _fail("configured engine did not activate at readiness")
            return
        if hold:
            _press_pause()
            if race.paused or sfx.synth_player.stream_paused:
                _fail("normal resume after loading did not resume engine playback")
                return
        race.queue_free()
        await get_tree().process_frame

    print("PASS: pause/resume keeps engine playback silent during terrain loading and honours the current pause state at readiness")
    get_tree().quit(0)

func _press_pause() -> void:
    var event := InputEventAction.new()
    event.action = &"game_pause"
    event.pressed = true
    get_tree().root.push_input(event)

func _fail(message: String) -> void:
    printerr("FAIL: " + message)
    get_tree().quit(1)
