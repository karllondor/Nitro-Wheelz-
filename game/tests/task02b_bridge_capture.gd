extends "res://tests/task_c_shadow_capture.gd"
## FIXTURE and OUT_DIR are absolute paths. Capture the same real race on both
## revisions. MOTION=1 records short driving sequences. AUDIT=1 isolates
## each caster class on the candidate. The default records the stationary matrix.
const CAST_OFF := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
const AUDIT_PROFILES := ["AUTO", "LOW", "MEDIUM", "HIGH", "ULTRA"]

func _run() -> void:
    var fixture := OS.get_environment("FIXTURE")
    var profile := OS.get_environment("PROFILE")
    if profile.is_empty():
        profile = "HIGH"
    if not FileAccess.file_exists(fixture) or out.is_empty() or profile not in AUDIT_PROFILES or DisplayServer.get_name() == "headless":
        printerr("Provide a rendering display, fixture, output directory and production profile")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(out)
    seed(1)
    DEV.set_value("developer","tree_shadows",true)
    DEV.set_value("developer","shadow_quality",DEV.RENDER_QUALITY_NAMES.find(profile))
    var city := OS.get_environment("CITY") == "1"
    if city:
        var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixture))
        route.world.archetype = "jp_city"
        route.world.country = "japan"
        route.erase("elevation")
        fixture = "user://task02b-city.json"
        var file := FileAccess.open(fixture,FileAccess.WRITE)
        file.store_string(JSON.stringify(route))
        file.close()
    ProjectSettings.set_setting("nitro/selected_track",fixture)
    ProjectSettings.set_setting("nitro/car_variant","blue")
    race = RACE.instantiate()
    root.add_child(race)
    current_scene = race
    race.set_physics_process(false)
    race.set_process(false)
    race.hud.hide()
    race.touch.hide()
    _freeze_animation(race)

    var track: NitroDriftTrack = race.track
    if city:
        race._apply_time_of_day(TIME.Preset.DAY)
        sun = race.race_environment._sun
        var block := track.find_child("City blocks",true,false) as MeshInstance3D
        if block == null:
            printerr("Missing production city chunk")
            quit(1)
            return
        manifest = {"revision":OS.get_environment("REVISION"),"cases":{},"quality":race.race_environment.describe()}
        await _inspect_prop(block,"city-block")
        _write_capture()
        return
    var world := track.terrain
    var classes: PackedInt32Array = world.road["class"]
    var idx := -1
    var clearance := -INF
    for i in classes.size():
        var p := track.centerline[i]
        var gap := track.heights[i]-world.field.height_at(p.x,p.y)
        if classes[i] == 4 and gap > clearance:
            idx = i
            clearance = gap
    if idx < 0:
        printerr("Fixture has no classified bridge")
        quit(1)
        return
    road_centre = true
    station = track.arc_lengths[idx]
    var quality: Dictionary = race.race_environment.describe()
    if profile == "HIGH" and quality.get("atlas_submitted_px") != 4096:
        printerr("HIGH fixture requires 4096 submitted")
        quit(1)
        return
    manifest = {"revision":OS.get_environment("REVISION"),"fixture":fixture.get_file(),
        "arc_m":station,"index":idx,"road_y":track.heights[idx],"clearance_m":clearance,
        "point":str(track.centerline[idx]),"world":world.desc,"quality":quality,"cases":{}}
    if OS.get_environment("AUDIT") == "1":
        await _audit(track)
    else:
        for mode in 3:
            race.set_camera_mode(mode,false)
            for preset in [TIME.Preset.DAY,TIME.Preset.DAWN,TIME.Preset.GOLDEN_HOUR]:
                race._apply_time_of_day(preset)
                sun = race.race_environment._sun
                _park_at_kerb(station)
                var key: String = race.CAMERA_NAMES[mode].to_lower().replace(" ","-")+"-"+TIME.LABELS[preset].to_lower().replace(" ","-")
                if OS.get_environment("MOTION") == "1":
                    await _short_drive(track,key)
                else:
                    await _shot(key)
                    manifest.cases[key] = await _measure()
        if OS.get_environment("MOTION") != "1":
            await _lower_view(track,idx,clearance)
    _write_capture()

func _write_capture() -> void:
    manifest["poses"] = poses
    manifest["resolution"] = str(root.get_texture().get_image().get_size())
    var file := FileAccess.open(out.path_join("capture.json"),FileAccess.WRITE)
    file.store_string(JSON.stringify(manifest,"  "))
    file.close()
    quit(int(io_error))

func _short_drive(track: NitroDriftTrack, key: String) -> void:
    race.model.velocity = race.model.forward()*10.0
    race._snap_cameras()
    for frame in 4:
        for substep in 20:
            race.model.step(1.0/240,0.0,0.25,0.0,0.0)
        race.road_y = track.road_height_at(race.model.position)
        race.car_y = race.road_y
        race._update_visuals()
        race._update_camera_view(1.0/12)
        await _shot("%s-%02d" % [key,frame])

func _lower_view(track: NitroDriftTrack, idx: int, clearance: float) -> void:
    var p := track.centerline[idx]
    var bank := Vector3(p.x,track.heights[idx]-clearance*0.7,p.y)
    var across: Vector2 = track._road_at_arc(station).across
    var offset := Vector3(across.x,0,across.y)*(track.halfwidths[idx]+11.0)
    var field := track.terrain.field
    if field.height_at(bank.x+offset.x,bank.z+offset.z) > field.height_at(bank.x-offset.x,bank.z-offset.z):
        offset = -offset
    var camera := Camera3D.new()
    race.add_child(camera)
    camera.global_position = bank+offset+Vector3.UP*2
    camera.look_at(bank)
    camera.current = true
    await _shot("lower-stock")
    var vehicle: Array[Node] = race.car_root.find_children("*","GeometryInstance3D",true,false)
    await _without_casting(vehicle,"lower-without-vehicle")
    await _without_casting([track.get_node("Walls from Track DNA edges")],"lower-without-barriers")
    await _shot("lower-repeat")

func _without_casting(nodes: Array, key: String) -> void:
    var active := {}
    for mesh in nodes:
        if mesh.cast_shadow == CAST_OFF or not mesh.is_visible_in_tree():
            continue
        active[mesh] = mesh.cast_shadow
        if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
            mesh.hide()
        else:
            mesh.cast_shadow = CAST_OFF
    await _shot(key)
    for mesh in active:
        mesh.cast_shadow = active[mesh]
        mesh.show()

func _audit(track: NitroDriftTrack) -> void:
    race.set_camera_mode(0,false)
    var shoulder := track.get_node("Compacted shoulder") as MeshInstance3D
    var asphalt := track.get_node("Single continuous driving surface") as MeshInstance3D
    var classes: PackedInt32Array = track.terrain.road["class"]
    var bridge_segments := 0
    for i in track._segment_count():
        if classes[i] == 4 or classes[(i+1)%classes.size()] == 4:
            bridge_segments += 1
    # Each shoulder quad uses six vertices. Check the real surface coverage,
    # including rural approaches adjacent to the first and last bridge sample.
    if shoulder.mesh.get_surface_count() != 2 or shoulder.mesh.surface_get_array_len(1) != bridge_segments*6:
        printerr("Incorrect bridge shoulder footprint")
        io_error = true
    elif shoulder.mesh.surface_get_material(0).albedo_texture != track.DIRT or shoulder.mesh.surface_get_material(1).albedo_texture != track.CONCRETE_SLABS:
        printerr("Incorrect bridge or rural shoulder texture")
        io_error = true
    if asphalt.cast_shadow != CAST_OFF or shoulder.cast_shadow != CAST_OFF:
        printerr("Road layers must remain shadow receivers")
        io_error = true
    var spans := track.terrain.structures.find_children("Bridge *","MeshInstance3D",false,false)
    var venue := track.terrain.scenery.venue_node.find_children("Venue structures","MeshInstance3D",true,false)
    var profile := OS.get_environment("PROFILE")
    for preset in [TIME.Preset.DAY,TIME.Preset.DAWN,TIME.Preset.GOLDEN_HOUR,TIME.Preset.NIGHT]:
        race._apply_time_of_day(preset)
        sun = race.race_environment._sun
        for group in ["bridge","venue"]:
            var nodes := spans if group == "bridge" else venue
            if nodes.is_empty():
                io_error = true
                continue
            _park_at_kerb(station if group == "bridge" else 0.0)
            var key: String = group+"-"+TIME.LABELS[preset].to_lower().replace(" ","-")
            var flags: Array[int] = []
            for mesh in nodes:
                flags.append(mesh.cast_shadow)
            var info := {"casting":flags,"environment":race.race_environment.describe()}
            if group == "bridge":
                info["scene_cast_flags"] = _scene_flags()
            await _shot(key+"-on")
            if preset == TIME.Preset.DAY and profile in ["LOW","MEDIUM","HIGH"]:
                info["on"] = await _measure()
            for mesh in nodes:
                mesh.cast_shadow = CAST_OFF
            await _shot(key+"-off")
            if preset == TIME.Preset.DAY and profile in ["LOW","MEDIUM","HIGH"]:
                info["off"] = await _measure()
            for i in nodes.size():
                nodes[i].cast_shadow = flags[i]
            await _shot(key+"-repeat")
            manifest.cases[key] = info

    if profile == "HIGH":
        race._apply_time_of_day(TIME.Preset.DAY)
        sun = race.race_environment._sun
        var details := track.terrain.scenery.venue_info
        if details.get("pad") != null:
            var pad: Array = details.pad
            await _venue_view(venue[0],Vector3(pad[0],details.top,pad[1]),"paddock",46)
        var pole: Array = details.start_lights
        var pole_y := track.road_height_at(Vector2(pole[0],pole[1]))
        await _venue_view(venue[0],Vector3(pole[0],pole_y+2,pole[1]),"start-lights",15)
        for label in ["Rocks pillar","Roadside planting","Roadside stones"]:
            var batch := track.find_child(label,true,false) as GeometryInstance3D
            if batch != null:
                await _inspect_prop(batch,label.to_lower().replace(" ","-"))

func _venue_view(venue: MeshInstance3D, target: Vector3, key: String, distance: float) -> void:
    var camera := Camera3D.new()
    race.add_child(camera)
    camera.global_position = target+Vector3(0.3,0.85,0.55)*distance
    camera.look_at(target)
    camera.current = true
    var original := venue.cast_shadow
    await _shot(key+"-on")
    venue.cast_shadow = CAST_OFF
    await _shot(key+"-off")
    venue.cast_shadow = original
    await _shot(key+"-repeat")
    camera.free()

func _inspect_prop(batch: GeometryInstance3D, key: String) -> void:
    var point: Vector3
    if batch is MultiMeshInstance3D:
        point = batch.to_global(batch.multimesh.get_instance_transform(0).origin)
    else:
        var vertices: PackedVector3Array = batch.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
        point = batch.to_global(vertices[0])
    var camera := Camera3D.new()
    race.add_child(camera)
    camera.global_position = point+Vector3(3,16,9)
    camera.look_at(point)
    camera.current = true
    var original := batch.cast_shadow
    var info := {"stock_setting":original,"world_position":str(point)}
    for enabled in [false,true]:
        batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else CAST_OFF
        var state := "on" if enabled else "off"
        await _shot(key+"-"+state)
        info[state] = await _measure()
    batch.cast_shadow = original
    manifest.cases[key] = info
    camera.free()

## Keep counts per geometry name and setting so material batches remain
## distinguishable without dumping every triangle or tree instance.
func _scene_flags() -> Dictionary:
    var counts := {}
    for node in race.find_children("*","GeometryInstance3D",true,false):
        var label := str(node.name).get_slice(" ",0)
        if node is MeshInstance3D and node.get_parent() == race.track:
            label = str(node.name)
        elif str(node.name).begins_with("Rocks ") or str(node.name).begins_with("Roadside "):
            label = str(node.name)
        var kind := str(node.cast_shadow)
        if not counts.has(label):
            counts[label] = {}
        counts[label][kind] = int(counts[label].get(kind,0))+1
    return counts
