extends SceneTree
## CLI entry point for the same persistent driver used by the isolated Android APK.
func _initialize() -> void:
    root.add_child.call_deferred(preload("res://tests/black_box_endurance_driver.gd").new())
