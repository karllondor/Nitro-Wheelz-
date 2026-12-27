extends SceneTree
## Use a disposable profile containing a real last.nwr. Capture native stills with
## REPLAY_CAPTURE_DIR, or pass --write-movie and REPLAY_DIRECTOR_FILM=1 for AUTO.
const Store = preload("res://scripts/replay/replay_store.gd")
const Director = preload("res://scripts/replay/replay_director.gd")

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var take := Store.read(Store.LAST)
    if take == null or DisplayServer.get_name() == "headless":
        push_error("Director capture requires a saved run and a rendering viewport.")
        quit(1)
        return
    NitroDevSettings.set_render_quality(9)
    var studio = preload("res://scenes/replay/studio.tscn").instantiate()
    studio.current_take = take
    root.add_child(studio)
    while studio.state != studio.PAUSED and studio.stage != null:
        await process_frame
    if studio.stage == null:
        push_error("Saved take does not match the installed track.")
        quit(1)
        return
    await process_frame
    var director: Director = studio.stage.director
    print("TAKE ", take.meta.track_path, " duration=",take.duration()," viewport=",root.get_visible_rect().size)
    if OS.get_environment("REPLAY_DIRECTOR_FILM") == "1":
        await _film(studio,director,take.duration())
    else:
        var path := OS.get_environment("REPLAY_CAPTURE_DIR")
        if path.is_empty() or DirAccess.make_dir_recursive_absolute(path) != OK:
            push_error("Set REPLAY_CAPTURE_DIR to a writable directory.")
            quit(1)
            return
        studio.layer.hide()
        if is_instance_valid(studio.diagnostics):
            studio.diagnostics.hide()
        var instant := minf(8.4,take.duration())
        director._check_through(director.cuts.size()-1)
        for shot in Director.AUTO_LIBRARY.size():
            var id: int = Director.AUTO_LIBRARY[shot]
            var name: String = Director.NAMES[id]
            director.select_mode(id)
            var slot := director.cuts.find(id)
            var t := 0.95 if id == Director.TRACKSIDE else instant
            if slot > 0:
                var end: float = director.starts[slot+1] if slot+1 < director.starts.size() else take.duration()
                t = lerpf(director.starts[slot],end,0.44)
            studio.seek(t)
            if director.used_fallback:
                for tick in range(0,roundi(take.duration()*4.0)):
                    studio.seek(tick/4.0)
                    if not director.used_fallback and director._fits_car(studio.stage.row):
                        break
            await _still(path.path_join("auto-%02d-%s.png" % [shot+1,name.to_snake_case().validate_filename()]))
            print("AUTO ",name," t=",studio.seconds," active=",director.active," fallback=",director.used_fallback)
        studio.begin_edit()
        studio.seek_photo(instant)
        for shot in studio.presets.entries.size():
            var entry: Dictionary = studio.presets.entries[shot]
            var t: float = [2.4,6.1,8.4,4.9,6.25,8.4][shot]
            studio.seek_photo(minf(t,take.duration()))
            studio.use_preset(entry)
            await _still(path.path_join("preset-%02d-%s.png" % [shot+1,entry.id]))
            print("PRESET ",entry.name," t=",studio.seconds)
        studio.layer.show()
        await _still(path.path_join("photo-pro.png"))
    studio._close()
    await process_frame
    quit()

func _still(filename: String) -> void:
    await process_frame
    await RenderingServer.frame_post_draw
    var result := root.get_texture().get_image().save_png(filename)
    if result != OK:
        push_error("Could not capture " + filename)

func _film(studio, director: Director, duration: float) -> void:
    director.select_mode(Director.AUTO)
    studio.seek(0.0)
    studio.play()
    var previous := -1
    var count := 0
    var request := OS.get_environment("REPLAY_FILM_SECONDS").to_float()
    var until := minf(duration,request if request > 0.0 else 27.0)
    while studio.seconds < until and studio.state != studio.PAUSED:
        await RenderingServer.frame_post_draw
        if studio.state == studio.PLAYING:
            if count == 0:
                print("FILM START ",Engine.get_frames_drawn()," t=",studio.seconds)
            if director.active != previous:
                print("CUT ",Director.NAMES[director.active]," t=",studio.seconds)
                previous = director.active
            count += 1
    print("FILM END ",Engine.get_frames_drawn()," t=",studio.seconds," frames=",count)
