extends Node
## Physics-tick hook of the Owner Training Recorder: calls `callback(delta)` from _physics_process at
## this node's process_physics_priority (-10 = before the race tick, +10 = after it).
var callback: Callable = Callable()

func _physics_process(delta: float) -> void:
    if callback.is_valid():
        callback.call(delta)
