extends SceneTree
## Run against game/ with the documented isolated XDG profile and seeded save.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var path := "user://nitro_track_saved_tatry.json"
	var hash_before := FileAccess.get_sha256(path)
	if hash_before != "e16ca20b56cf64af2760bd0b290aaa81117cbb30bb943f1dab771632ef0a0537" or ClassDB.class_exists("Terrain3D"):
		push_error("Expected the frozen pre-lab save in the original game without Terrain3D")
		quit(1)
		return
	ProjectSettings.set_setting("nitro/selected_track", path)
	var race = preload("res://scenes/race.tscn").instantiate()
	root.add_child(race)
	race.set_process(false)
	race.set_physics_process(false)
	var p: Vector2 = race.model.position
	Input.action_press("throttle")
	for tick in 240:
		race._physics_process(1.0 / 120.0)
	Input.action_release("throttle")
	var moved := p.distance_to(race.model.position)
	if moved < 1.0 or race.track.terrain.chunk_nodes.is_empty() or FileAccess.get_sha256(path) != hash_before:
		push_error("Original terrain, saved track bytes or driving failed")
		quit(1)
		return
	print("PASS: original game drove saved Tatry ", moved, " m; save SHA-256 ", hash_before)
	quit()
