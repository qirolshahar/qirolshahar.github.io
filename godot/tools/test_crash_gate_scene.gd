extends SceneTree
## Integration check through the real bootstrap, player/vehicle gate and menu.
func _initialize() -> void:
	run.call_deferred()

func _wait_for(test: Callable, ms: int) -> bool:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		if test.call():
			return true
		await process_frame
	return false

func _trigger(game: Node, moving: Node3D) -> bool:
	var gate := game.get("crash_gate") as Node3D
	gate.call("reset_tracking")
	moving.global_position = gate.global_transform * Vector3(0,0.74,3.55)
	moving.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	moving.global_position = gate.global_transform * Vector3(0,0.74,-0.40)
	moving.reset_physics_interpolation()
	for i in 3:
		await physics_frame
	print("GATESCENE at ", gate.to_local(moving.global_position).snappedf(0.01), " opening=", game.get("_lab_transition_busy"), " warming=", game.get("_warming"), " paused=", paused, " mountain=", game.get("mountain"))
	var ok := await _wait_for(func():
		var session: Variant = game.get("_lab")
		return is_instance_valid(session) and not bool(game.get("_lab_transition_busy")) and session.panel != null, 45000)
	if not ok or not paused or game.visible:
		print("GATESCENE ok=", ok, " paused=", paused, " city_visible=", game.visible, " lab=", game.get("_lab"), " busy=", game.get("_lab_transition_busy"), " script=", game.get("_lab").get_script().resource_path if game.get("_lab") else "", " panel=", game.get("_lab").get("panel"), " shown=", game.get("_lab").get("panel").visible if game.get("_lab") and game.get("_lab").get("panel") else false)
		return false
	var lab: CanvasLayer = game.get("_lab")
	lab.call("_quit")
	await process_frame
	await physics_frame
	return not paused and game.visible and game.get("_lab") == null

func run() -> void:
	if change_scene_to_file("res://boot.tscn") != OK:
		quit(2)
		return
	if not await _wait_for(func(): return current_scene != null and current_scene.has_method("_open_lab_gate") and bool(current_scene.get("_played")), 120000):
		push_error("GATESCENE game failed to boot")
		quit(3)
		return
	var game := current_scene
	var foot := await _trigger(game, game.get("hero"))
	if not foot:
		push_error("GATESCENE foot entry failed")
		quit(4)
		return
	var parked: Array = game.get("parked")
	if parked.is_empty():
		quit(5)
		return
	var driven: Node3D = parked[0]
	game.set("car", driven)
	var vehicle := await _trigger(game, driven)
	game.set("car", null)
	print("GATESCENE foot=",foot," vehicle=",vehicle," city_resumes=",not paused)
	quit(0 if foot and vehicle else 6)
