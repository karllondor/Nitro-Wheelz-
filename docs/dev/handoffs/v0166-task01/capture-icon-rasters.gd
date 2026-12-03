extends SceneTree

func _initialize() -> void:
    var destination := OS.get_environment("OUT_DIR")
    if destination.is_empty():
        printerr("Set OUT_DIR to a disposable directory")
        quit(1)
        return
    DirAccess.make_dir_recursive_absolute(destination)
    for icon in NitroUiIcons.names():
        for size in [18, 24, 32, 48]:
            var sample := NitroUiIcons.raster(icon, size).get_image()
            if sample.save_png(destination.path_join("%s-%d.png" % [icon, size])) != OK:
                quit(1)
                return
    quit()
