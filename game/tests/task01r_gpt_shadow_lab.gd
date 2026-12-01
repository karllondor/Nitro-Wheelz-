extends "res://tests/capture_rendering_quality.gd"
## Task 01R-GPT: developer-only real-scene A/B lab. Never called by production.
## Use QUICK=1, CAMS=top, PROFILE=HIGH, TREES=1 and a numeric KERB_ARC_M.
## The inherited harness loads the exact 01B race and freezes animation.
## Single fitted mode deliberately changes the camera far clip ONLY in this
## experiment: any clipped geometry or lost shadow is a rejection, not a fix.
## The full square control keeps the original far clip. No engine migration.

func _pair(name: String) -> void:
    if not (name in ["top-day", "top-golden-hour"]):
        await super._pair(name)
        return
    if OS.get_environment("QUICK") != "1":
        printerr("FAIL: task01r lab requires QUICK=1")
        quit(1)
        return
    var cam: Camera3D = race.overhead
    var original_far: float = cam.far
    var original_size: float = cam.size
    var original_pos: Vector3 = cam.global_position
    var original_car: Vector3 = race.car_root.global_position
    var original_mode: int = sun.directional_shadow_mode
    var original_blend: bool = sun.directional_shadow_blend_splits
    if original_mode != DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS or not original_blend:
        printerr("FAIL: expected the matched two-split blended HIGH baseline")
        quit(1)
        return
    var view: Vector2 = root.get_visible_rect().size
    var aspect: float = view.x / maxf(view.y, 1.0)
    var base_size: float = race.OVERHEAD_BASE_PORTRAIT if view.y > view.x else race.OVERHEAD_BASE_LANDSCAPE
    var widest: float = base_size / race._zoom_factor_for_speed(INF)
    var rig := Vector2(race.OVERHEAD_BACK, race.OVERHEAD_UP)
    var focus_depth: float = rig.dot(Vector2(race.OVERHEAD_BACK + race.OVERHEAD_LOOK_AHEAD, race.OVERHEAD_UP).normalized())
    var poses: Array[String] = ["stationary"]
    if name == "top-golden-hour":
        poses.append("crawl")
        poses.append("wide")
    var variants: Array[String] = ["pssm4k", "no_blend4k", "square_full4k", "square_fit4k"]
    if OS.get_environment("TASK01R_INCLUDE_8K") == "1":
        variants.append("pssm8k")
    var rows: Array = manifest.get("task01r_cases", [])
    for pose in poses:
        cam.far = original_far
        cam.size = widest if pose == "wide" else original_size
        var shift: Vector3 = Vector3.ZERO
        if pose == "crawl":
            shift = Vector3(original_car.x - original_pos.x, 0.0, original_car.z - original_pos.z).normalized() * 0.12
        cam.global_position = original_pos + shift
        race.car_root.global_position = original_car + shift
        sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
        sun.directional_shadow_blend_splits = true
        race.race_environment.fit_shadows(cam, aspect, widest, focus_depth)
        var split: float = sun.directional_shadow_split_1
        var fitted_far: float = cam.near + (original_far - cam.near) * split
        for variant in variants:
            cam.far = original_far
            sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
            sun.directional_shadow_blend_splits = true
            sun.directional_shadow_split_1 = split
            if variant == "square_full4k" and original_far > 320.0:
                rows.append({"view": name, "pose": pose, "variant": variant,
                    "status": "NOT RUN", "reason": "original far exceeds bounded 320 m trial"})
                continue
            if variant == "square_fit4k" and (fitted_far <= cam.near + 1.0 or fitted_far >= original_far):
                rows.append({"view": name, "pose": pose, "variant": variant,
                    "status": "NOT RUN", "reason": "invalid or non-reducing fitted far clip"})
                continue
            var atlas: int = 8192 if variant == "pssm8k" else 4096
            RenderingServer.directional_shadow_atlas_set_size(atlas, true)
            if variant == "no_blend4k":
                sun.directional_shadow_blend_splits = false
            elif variant.begins_with("square_"):
                sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
                sun.directional_shadow_blend_splits = false
                if variant == "square_fit4k":
                    cam.far = fitted_far
            var tag: String = "%s-%s-%s" % [name, pose, variant]
            var row: Dictionary = _sun_info(cam)
            row["view"] = name
            row["pose"] = pose
            row["variant"] = variant
            row["prefix"] = "%s-%s-%s" % [label, track_key, tag]
            row["atlas_submitted_px"] = atlas
            row["atlas_observed_px"] = null
            row["original_far_m"] = original_far
            row["fitted_far_m"] = fitted_far
            row["car_rect"] = _car_rect(cam)
            row["msaa_request"] = int(root.msaa_3d)
            row["scale"] = root.scaling_3d_scale
            row["status"] = "CAPTURED"
            await super._pair(tag)
            if pose == "stationary":
                row["bench"] = await super._bench()
            rows.append(row)
        # A repeated baseline in the same loaded race measures timing noise.
        if pose == "stationary":
            cam.far = original_far
            sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
            sun.directional_shadow_blend_splits = true
            sun.directional_shadow_split_1 = split
            RenderingServer.directional_shadow_atlas_set_size(4096, true)
            rows.append({"view": name, "pose": pose, "variant": "pssm4k_repeat",
                "status": "TIMING ONLY", "bench": await super._bench()})
    cam.far = original_far
    cam.size = original_size
    cam.global_position = original_pos
    race.car_root.global_position = original_car
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_blend_splits = original_blend
    RenderingServer.directional_shadow_atlas_set_size(4096, true)
    race.race_environment.fit_shadows(cam, aspect, widest, focus_depth)
    manifest["task01r_cases"] = rows
