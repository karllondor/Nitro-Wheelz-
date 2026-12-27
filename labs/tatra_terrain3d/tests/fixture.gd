extends SceneTree
## Rebuild the existing terrain_physics_test recipe; check the frozen race input.
func _initialize() -> void:
	var field := NitroTerrainField.new("pl_tatry", 1)
	field.bake()
	var desc := preload("res://scripts/world/terrain/terrain_catalog.gd").descriptor("pl_tatry", 1)
	var tracks := preload("res://scripts/world/terrain/terrain_track.gd")
	var gen: Dictionary = tracks.generate_loop(tracks.new_grid(), field, desc, 11)
	if not gen.get("ok", false):
		quit(1)
		return
	var encoded := JSON.stringify(gen.data, "", true, true) + "\n"
	var out := OS.get_environment("TATRA_FIXTURE_OUTPUT")
	if out != "":
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string(encoded)
		file.close()
	elif encoded != FileAccess.get_file_as_string("res://lab/fixture.json"):
		push_error("Tatry regression circuit differs from the frozen input")
		quit(1)
		return
	print("PASS: frozen pl_tatry / 1 / 11 ", encoded.sha256_text())
	quit()
