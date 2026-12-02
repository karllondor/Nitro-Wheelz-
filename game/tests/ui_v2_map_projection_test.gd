extends SceneTree
## Inspect every shipped course plus an editor-generated point-to-point route.
## NW_TRACK selects one res:// or user:// JSON. OUT_DIR saves real map crops.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
const Terrain = preload("res://scripts/world/terrain/terrain_catalog.gd")
const Field = preload("res://scripts/world/terrain/terrain_field.gd")
const Route = preload("res://scripts/world/terrain/terrain_track.gd")
var errors: Array[String] = []
var output := OS.get_environment("OUT_DIR")
var generated := ""

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var tracks: Array[String] = []
    var selected := OS.get_environment("NW_TRACK")
    if selected.is_empty():
        for file in DirAccess.get_files_at("res://tracks"):
            if file.ends_with(".json"):
                tracks.append("res://tracks/"+file)
        var field := Field.new("jp_touge",7)
        field.bake()
        var route := Route.generate_route(Route.new_grid(),field,Terrain.descriptor("jp_touge",7),7)
        if route.ok:
            generated = "user://map_projection_%d.json" % Time.get_ticks_usec()
            var writer := FileAccess.open(generated,FileAccess.WRITE)
            writer.store_string(JSON.stringify(route.data))
            writer.close()
            tracks.append(generated)
        else:
            errors.append("generating open route")
    else:
        tracks.append(selected)
    if not output.is_empty():
        DirAccess.make_dir_recursive_absolute(output)
    for path in tracks:
        await inspect(path)
    if not generated.is_empty():
        DirAccess.remove_absolute(ProjectSettings.globalize_path(generated))
    for error in errors:
        printerr("FAIL: ",error)
    if errors.is_empty():
        print("PASS: projected overview/pursuit on ",tracks.size()," loaded tracks, gate topology, headings and Park visibility")
    quit(0 if errors.is_empty() else 1)

func inspect(path: String) -> void:
    if not FileAccess.file_exists(path):
        errors.append("missing "+path)
        return
    ProjectSettings.set_setting("nitro/selected_track",path)
    for profile in ["pc","mobile"]:
        root.size = Vector2i(720,1280) if profile=="mobile" else Vector2i(1280,720)
        Style.profile_override = profile
        await process_frame
        var race = Race.instantiate()
        root.add_child(race)
        race.set_physics_process(false)
        await process_frame
        if race.model == null:
            errors.append("invalid track "+path)
            race.queue_free()
            await process_frame
            return
        if race.touch.is_visible_in_tree() != (profile=="mobile") and not race.hud.park_mode:
            errors.append(path+": capture started with the wrong platform controls")
        var hud: NitroRaceHUD = race.hud
        var rect: Rect2 = hud._instrument_layout().map
        if hud.park_mode:
            if hud._map_face.is_visible_in_tree():
                errors.append("Park drew a minimap")
            race.queue_free()
            await process_frame
            continue
        var face := hud._map_face
        for progress in [0.0,0.002,0.19,0.53,0.998,1.0,0.36]:
            hud.track_progress = progress
            hud._minimap(rect)
            var world := hud.point_at_progress(progress)
            var expected := hud._map_point(world,rect)
            if expected.distance_to(face.arrow.position)>0.02:
                errors.append(path+": cursor left the projected centreline")
            if face.pursuit != (profile=="mobile") or face.paths.is_empty() or face.paths[0].size()<2:
                errors.append(path+": missing road or wrong framing")
                break
            for p in face.paths[0]:
                if not p.is_finite() or p.distance_to(rect.get_center())>face.radius*0.994:
                    errors.append(path+": road escaped the visible disc")
                    break
            if profile=="mobile":
                var cursor := (face.arrow.position-rect.get_center())/face.radius
                if cursor.distance_to(Vector2(-0.10,0.32))>0.001:
                    errors.append(path+": pursuit did not follow the car")
                # Near and far horizontal metre spans must have unequal
                # apparent widths. A rotated orthographic fit fails this.
                var proj := hud._projection
                var right := proj.axis
                var near := world+right.rotated(PI/2)*proj.extent*0.65
                var far := world-right.rotated(PI/2)*proj.extent*0.65
                if proj.project(near+right).distance_to(proj.project(near)) < 1.35*proj.project(far+right).distance_to(proj.project(far)):
                    errors.append(path+": depth did not change scale")
            elif not hud.closed_loop and face.paths[0][0].distance_to(face.paths[0][-1])<0.01:
                errors.append(path+": open route closed")
        if not output.is_empty() and DisplayServer.get_name()!="headless":
            hud.queue_redraw()
            await process_frame
            await process_frame
            await RenderingServer.frame_post_draw
            var crop := Rect2i(root.get_final_transform()*rect)
            var stem := "saved-touge" if path==generated else path.get_file().get_basename()
            if root.get_texture().get_image().get_region(crop).save_png(output.path_join(stem+"-"+profile+".png"))!=OK:
                errors.append("writing "+stem)
        print("MAP ",profile," ",race.track.track_id," closed=",hud.closed_loop," vertices=",hud.track_points.size())
        race.queue_free()
        await process_frame
