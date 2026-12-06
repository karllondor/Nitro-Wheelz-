extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func key_accept(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = "ui_accept"
	event.pressed = pressed
	root.push_input(event)

func run() -> void:
	var lab = preload("res://lab/menu.tscn").instantiate()
	root.add_child(lab)
	await process_frame
	var present := ClassDB.class_exists("Terrain3D")
	var available: bool = lab.ADAPTER.unavailable_reason().is_empty()
	if lab.experimental.disabled == available or lab.experimental.text != "TATRA 2 3D":
		quit(1)
		return
	if not available:
		lab.start(true)
		if lab.race != null or lab.status.text.is_empty():
			quit(1)
			return
	var choice: Button = lab.experimental if available else lab.original
	choice.grab_focus()
	key_accept(true)
	key_accept(false)
	await process_frame
	if lab.race == null or (lab.native != null) != available:
		quit(1)
		return
	lab.get_node("Return/Lab").grab_focus()
	key_accept(true)
	key_accept(false)
	await process_frame
	if lab.race != null or not lab.get_node("Menu").visible:
		quit(1)
		return
	print("PASS: selector, explicit availability and return; Terrain3D installed = ", present)
	quit()
