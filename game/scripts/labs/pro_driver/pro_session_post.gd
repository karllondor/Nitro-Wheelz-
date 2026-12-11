extends Node
## NITRO PRO DRIVER LAB (#157): runs after the race tick (priority 100) to measure the resolved
## state, and records the frame time for the ON/OFF performance comparison.
var session: Node
var _last_us := 0

func _physics_process(delta: float) -> void:
    if session != null:
        session.after_tick(delta)

func _process(_delta: float) -> void:
    var now := Time.get_ticks_usec()
    if _last_us > 0 and session != null and session.phase == "run":
        session.frame_us.append(now - _last_us)
    _last_us = now
