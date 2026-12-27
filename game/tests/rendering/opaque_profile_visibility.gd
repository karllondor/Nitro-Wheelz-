extends "res://tests/rendering/opaque_visibility.gd"
## Owner GPU isolation. Profiles bind through RaceEnvironment on real race
## and Studio entry. Experiments modify one renderer setting in the same pose.

func _run() -> void:
    profiles = ["MEDIUM", "HIGH", "ULTRA", "AUTO"]
    var cold := OS.get_environment("NITRO_COLD_PROFILE")
    if OS.get_name() == "Android" and FileAccess.file_exists("user://opaque-cold-profile.txt"):
        cold = FileAccess.get_file_as_string("user://opaque-cold-profile.txt").strip_edges()
    if cold in ["HIGH", "ULTRA"]:
        profiles = [cold]
    expected_cases = profiles.size() * 2
    if profiles.size() == 4:
        expected_cases += 40
    await super._run()

func _matrix(scene: String, track: Node3D, car: NitroGlbCar, lighting, profile: String, set_preset: Callable) -> void:
    var entered := Time.get_ticks_msec()
    set_preset.call(TIME.Preset.DAY)
    var weather = lighting._atmosphere
    weather.set_clouds_enabled(true)
    weather.set_replay_controlled(true)
    weather.set_phase(12.0)
    var asphalt: MeshInstance3D = track.get_node("Single continuous driving surface")
    var ground: Array = track.terrain.chunk_nodes.values().filter(func(chunk): return chunk.visible)
    var paint: Array = []
    for mesh: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
        for surface in mesh.mesh.get_surface_count():
            if mesh.get_active_material(surface) == car.paint_material:
                paint.append([mesh, surface, mesh.get_surface_override_material(surface)])
    var context: Dictionary = lighting.describe()
    context["visible_lights"] = track.find_children("*", "Light3D", true, false).filter(
        func(light): return light.is_visible_in_tree()).size()
    context["project_shader_globals"] = ProjectSettings.get_property_list().filter(
        func(property): return str(property.name).begins_with("shader_globals/")).size()
    var local_lights := track.find_children("*", "Light3D", true, false).filter(
        func(light): return not light is DirectionalLight3D and light.visible)
    var cloud_material: ShaderMaterial = weather.material_override
    var cloud_shader := cloud_material.shader
    var normal_msaa := root.msaa_3d
    var normal_scale := root.scaling_3d_scale
    var normal_atlas := int(context.atlas_submitted_px)
    var normal_filter := int(context.filter)
    var sun: DirectionalLight3D = lighting._sun
    var shadow := sun.shadow_enabled
    var blend := sun.directional_shadow_blend_splits
    var normal_road := asphalt.material_override
    var plain := StandardMaterial3D.new()
    plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    plain.albedo_color = Color.MAGENTA
    var probes := [{"name": "native"}]
    if profiles.size() == 4 and profile == "MEDIUM":
        probes.append_array([
            {"name": "msaa_2x", "msaa": Viewport.MSAA_2X},
            {"name": "msaa_4x", "msaa": Viewport.MSAA_4X},
            {"name": "scale_075", "scale": 0.75},
            {"name": "atlas_2048", "atlas": 2048},
            {"name": "high_pcf", "filter": RenderingServer.SHADOW_QUALITY_SOFT_HIGH},
            {"name": "cascade_no_blend", "blend": false},
            {"name": "sun_shadow_off", "shadow": false},
            {"name": "unshaded_asphalt", "plain": true},
        ])
    if profiles.size() == 4 and profile in ["HIGH", "ULTRA"]:
        probes.append_array([
            {"name": "msaa_off", "msaa": Viewport.MSAA_DISABLED},
            {"name": "cloud_projection_off", "sky_only": true},
            {"name": "unshaded_asphalt", "plain": true},
            {"name": "sun_shadow_off", "shadow": false},
            {"name": "local_lights_off", "no_local_lights": true},
        ])
    if profiles.size() == 4 and profile == "AUTO":
        probes.append_array([{"name": "settled_5s", "wait_ms": 5000},
            {"name": "settled_10s", "wait_ms": 10000}])
    for probe in probes:
        root.msaa_3d = probe.get("msaa", normal_msaa)
        root.scaling_3d_scale = probe.get("scale", normal_scale)
        var atlas := int(probe.get("atlas", normal_atlas))
        RenderingServer.directional_shadow_atlas_set_size(atlas, context.atlas_16_bits)
        var filter := int(probe.get("filter", normal_filter))
        RenderingServer.directional_soft_shadow_filter_set_quality(filter)
        sun.directional_shadow_blend_splits = probe.get("blend", blend)
        sun.shadow_enabled = probe.get("shadow", shadow)
        asphalt.material_override = plain if probe.get("plain", false) else normal_road
        cloud_material.shader = Weather.SKY_ONLY_SHADER if probe.get("sky_only", false) else cloud_shader
        for light in local_lights:
            light.visible = not probe.get("no_local_lights", false)
        var remaining := int(probe.get("wait_ms", 0)) - (Time.get_ticks_msec() - entered)
        if remaining > 0:
            await create_timer(remaining / 1000.0).timeout
        var normal := await _frame(2)
        var elapsed := Time.get_ticks_msec() - entered
        var metrics := await _sample_surfaces(normal, asphalt, asphalt.visible, ground, paint)
        metrics.merge({"scene": scene, "profile": profile, "case": probe.name,
            "local_lights_disabled": local_lights.size() if probe.get("no_local_lights", false) else 0,
            "elapsed_ms": elapsed, "resolved": context.resolved,
            "fallback": context.get("opaque_fallback_reason", ""),
            "native_px": context.window_px, "msaa": root.msaa_3d, "scale": root.scaling_3d_scale,
            "atlas_submitted_px": atlas, "pcf": filter, "cascade_blend": sun.directional_shadow_blend_splits,
            "visible_lights": context.visible_lights, "project_shader_globals": context.project_shader_globals,
            "tracked_video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)})
        rows.append(metrics)
        print("OPAQUE_PROFILE ", JSON.stringify(metrics))
    asphalt.material_override = normal_road
    cloud_material.shader = cloud_shader
    for light in local_lights:
        light.show()
    sun.shadow_enabled = shadow
    sun.directional_shadow_blend_splits = blend
    root.msaa_3d = normal_msaa
    root.scaling_3d_scale = normal_scale
    RenderingServer.directional_soft_shadow_filter_set_quality(normal_filter)
    RenderingServer.directional_shadow_atlas_set_size(normal_atlas, context.atlas_16_bits)
