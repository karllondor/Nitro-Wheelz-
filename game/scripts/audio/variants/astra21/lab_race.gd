extends "res://scripts/race/race.gd"
## Standalone playable integration fixture. The normal race still owns handling,
## input, UI, pauses, replay and audio output. No second player is created.
const Host = preload("res://scripts/audio/variants/astra21/comparison.gd")
const QuickPanel = preload("res://scripts/audio/variants/astra21/panel.gd")

func _ready() -> void:
    # The stock race constructs its comparison immediately before adding the
    # panel and priming the audio ring. Install our host at that boundary so
    # the first queued sample already belongs to the selected voice.
    child_entered_tree.connect(_install_host)
    await super._ready()
    child_entered_tree.disconnect(_install_host)
    remove_child(quick_panel)
    quick_panel.free()
    quick_panel = QuickPanel.new()
    add_child(quick_panel)
    touch.panel_hit = quick_panel.blocks_drive_press

func _install_host(child: Node) -> void:
    if child != quick_panel or sfx == null or sfx.comparison == null:
        return
    var old = sfx.comparison
    var host := Host.new(sfx.synth,old.profile,old.car_key)
    host.road_provider = _road_state
    sfx.comparison = host
    var recorder := get_node_or_null("/root/BlackBox")
    if recorder != null and recorder.active:
        host.audition_changed.connect(recorder.engine_audition)
    host.select(Host.ID)
    host._gain = 0.0
    host._commit_source()

func _road_state() -> PackedFloat64Array:
    var brake := Input.get_action_strength("brake")
    var handbrake := Input.get_action_strength("handbrake")
    var steer := Input.get_axis("steer_left","steer_right")
    if touch != null and touch.visible:
        if touch.active_joystick:
            steer = touch.steer
        brake = maxf(brake,touch.brake)
        handbrake = maxf(handbrake,touch.handbrake)
    var real = model.real
    return PackedFloat64Array([model.velocity.dot(model.forward()),model.rear_traction,
        brake,handbrake,real.gear_number() if real != null else 0,
        1 if real != null and real.shift_left > 0 else 0,model.drift_angle,steer])
