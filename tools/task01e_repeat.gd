extends "res://tests/task01e_capture.gd"
## Repeat the largest timing regressions without reloading the race. Alternate
## which body casts; both paths use the same already-loaded original materials.
func _bench() -> Dictionary:
    var body := race.car_root.find_child("Lada_2106_Body", true, false) as MeshInstance3D
    var proxy := body.get_node("Body shadow") as MeshInstance3D
    var order := ["candidate", "base", "base", "candidate"]
    if view_key.ends_with("-day"):
        order = ["base", "candidate", "candidate", "base"]
    var batches: Array = []
    for arm in order:
        var candidate: bool = arm == "candidate"
        body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if candidate else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
        proxy.visible = candidate
        var result := await super._bench()
        batches.append({"arm": arm, "bench": result})
    body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    proxy.show()
    return {"batches": batches}
