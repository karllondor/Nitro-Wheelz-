extends SceneTree
## Controlled tour of the authored Shin-Kawa centreline through the production race.
const Race = preload("res://scenes/race.tscn")
const Style = preload("res://scripts/ui/hud_style.gd")
func _initialize() -> void:
    call_deferred("run")
func run() -> void:
    var out := OS.get_environment("OUT_DIR")
    DirAccess.make_dir_recursive_absolute(out)
    ProjectSettings.set_setting("nitro/selected_track","res://tracks/shin_kawa_v2.json")
    Style.profile_override = "pc"
    root.size = Vector2i(1280,720)
    var race = Race.instantiate()
    root.add_child(race)
    race.set_physics_process(false)
    var hud: NitroRaceHUD = race.hud
    var rect: Rect2 = hud._instrument_layout().map
    var crop := Rect2i(root.get_final_transform()*rect)
    var anchor := Vector2.ZERO
    for i in 64:
        var progress := 0.337+i*0.0013
        var centre := hud.point_at_progress(progress)
        var forward := (hud.point_at_progress(progress+0.001)-centre).normalized()
        race.model.reset(centre,atan2(forward.x,-forward.y))
        race.model.velocity = forward*24.0
        race._physics_process(1.0/120.0)
        await process_frame
        await RenderingServer.frame_post_draw
        if i==0:
            anchor = hud._map_face.arrow.position
        if not anchor.is_equal_approx(hud._map_face.arrow.position) or hud._map_face.arrow.rotation!=0:
            quit(1)
            return
        if root.get_texture().get_image().get_region(crop).save_png(out.path_join("%03d.png" % i))!=OK:
            quit(1)
            return
    print("PASS 64 rendered positions, constant heading marker ",anchor)
    race.queue_free()
    await process_frame
    quit()
