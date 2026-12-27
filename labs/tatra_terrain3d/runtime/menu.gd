extends Node

const ADAPTER = preload("res://lab/terrain_adapter.gd")
const RACE = preload("res://scenes/race.tscn")
const FIXTURE := "res://lab/fixture.json"
@onready var original: Button = $Menu/Center/Options/Original
@onready var experimental: Button = $Menu/Center/Options/Native
@onready var status: Label = $Menu/Center/Options/Status
var race
var native: Node3D
var build_ms := 0.0
var convert_ms := 0.0
var starting := false

func _ready() -> void:
	original.pressed.connect(start.bind(false))
	experimental.pressed.connect(start.bind(true))
	$Return/Lab.pressed.connect(return_to_menu)
	original.grab_focus()
	var reason := ADAPTER.unavailable_reason()
	experimental.disabled = not reason.is_empty()
	status.text = reason
	if not reason.is_empty():
		print("TATRA_UNAVAILABLE ", reason)
	for arg in OS.get_cmdline_user_args():
		if arg in ["--original", "--terrain3d"]:
			start.call_deferred(arg == "--terrain3d")

func start(use_native: bool) -> void:
	if starting or race != null:
		return
	if use_native and not ADAPTER.unavailable_reason().is_empty():
		status.text = ADAPTER.unavailable_reason()
		return
	starting = true
	$Menu.visible = false
	var t0 := Time.get_ticks_usec()
	ProjectSettings.set_setting("nitro/selected_track", FIXTURE)
	ProjectSettings.set_setting("nitro/car_variant", "red")
	preload("res://scripts/lighting/time_of_day.gd").select(1)
	NitroDevSettings.set_render_quality(0)
	race = RACE.instantiate()
	add_child(race)
	while not race.track.pending_terrain.is_empty():
		await get_tree().process_frame
	race.set_camera_mode(1, false)
	race._snap_cameras()
	var t1 := Time.get_ticks_usec()
	convert_ms = 0
	if use_native:
		native = ADAPTER.build(race.track.terrain, race.car_root)
		convert_ms = (Time.get_ticks_usec() - t1) / 1000.0
		if native == null:
			starting = false
			return_to_menu()
			status.text = "Terrain3D import failed"
			push_error(status.text)
			if "--benchmark" in OS.get_cmdline_user_args():
				get_tree().quit(1)
			return
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	starting = false
	$Return.visible = true
	print("TATRA_READY ", ADAPTER.ID if use_native else "original", " load_ms=", build_ms)
	if "--benchmark" in OS.get_cmdline_user_args():
		$Return.visible = false
		var bench = preload("res://lab/tests/benchmark.gd").new()
		add_child(bench)
		bench.call_deferred("run", self)

func return_to_menu() -> void:
	if starting:
		return
	get_tree().paused = false
	if is_instance_valid(race):
		race.free()
	race = null
	native = null
	$Return.visible = false
	$Menu.visible = true
	original.grab_focus()
