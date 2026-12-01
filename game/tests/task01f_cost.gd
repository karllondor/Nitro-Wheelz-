extends "res://tests/task01f_capture.gd"
## Repeat the two highest-variance Fuji camera setups in one loaded scene.
## BASE_SHADERS must be an absolute directory containing the two pinned shaders.
## Uses the parent race setup and same receiver/rubber geometry.
var base_sources: Array[String] = []
var candidate_sources: Array[String] = []
var surfaces: Array[Shader] = []

func _run() -> void:
    var directory := OS.get_environment("BASE_SHADERS")
    for file in ["road_lighting.gdshader", "terrain_ground.gdshader"]:
        var base := FileAccess.get_file_as_string(directory.path_join(file))
        var shader: Shader = load("res://assets/shaders/" + file)
        if not directory.is_absolute_path() or base.is_empty() or base == shader.code:
            printerr("FAIL: supply pinned base sources in BASE_SHADERS")
            quit(1)
            return
        surfaces.append(shader)
        base_sources.append(base)
        candidate_sources.append(shader.code)
    await super._run()

func _bench() -> Dictionary:
    var key := "%s-%s" % [["top", "chase"][race.camera_mode], TIME.LABELS[race.time_of_day]]
    if key not in ["top-NIGHT", "chase-GOLDEN HOUR"]:
        return {}
    var rows := []
    for version in ["before", "after", "after", "before", "after", "before", "before", "after"]:
        var sources := base_sources if version == "before" else candidate_sources
        for i in surfaces.size():
            if surfaces[i].code != sources[i]:
                surfaces[i].code = sources[i]
        for i in 6:
            await process_frame
        var result := await super._bench()
        result["version"] = version
        rows.append(result)
    return {"order": "ABBA BAAB", "batches": rows}

func _write_image(_image: Image, _key: String) -> bool:
    # This run is exclusively for timing. The full matrix supplies the readbacks.
    return true
