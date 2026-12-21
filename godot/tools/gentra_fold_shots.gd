extends SceneTree
## Compare the same F8 history with/without the Gentra-specific panel presentation.
## godot --path godot --rendering-method gl_compatibility --script res://tools/gentra_fold_shots.gd -- OUT_DIR [speed]
const Lab = preload("res://lab/lab.gd")
const Actor = preload("res://lab/vehicle.gd")
var lab: Lab
var actor: Actor
var out: String

func _initialize() -> void:
	run.call_deferred()

func draw(index: int, enable: bool) -> void:
	actor.gentra_front_detail_enabled = enable
	var sample: Dictionary = lab.history[clampi(index, 0, lab.history.size() - 1)]
	lab._draw_frame(sample)
	# Same trailing three-quarter observer at each sample. The wall, camera
	# and solver inputs never change between the two versions.
	var focus: Vector3 = sample.p + Vector3(0.50 - 0.18 * sample.d.x, 0.70, 0.0)
	lab.yard.cam.global_position = focus + Vector3(-2.55, 1.82, 5.85)
	lab.yard.cam.look_at(focus)
	lab.yard.cam.fov = 43.0
	lab.yard.fx.hide()

func shot(index: int, enabled: bool, name: String) -> bool:
	await process_frame
	draw(index, enabled)
	await RenderingServer.frame_post_draw
	var im: Image = lab.view.get_texture().get_image()
	var ok := im != null and not im.is_empty() and im.save_jpg(out.path_join(name + ".jpg"), 0.93) == OK
	if not ok: push_error("Missing render: " + name)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	out = args[0]
	var speed := int(args[1]) if args.size() > 1 else 110
	DirAccess.make_dir_recursive_absolute(out)
	lab = Lab.new()
	lab.shot_mode = true
	root.add_child(lab)
	lab.car = 0
	lab.selected = 1
	lab.speed = speed
	lab.pole = 0
	lab.padded = false
	lab._setup()
	if lab.yard == null or lab.d == null:
		push_error("Lab failed to set up")
		quit(7)
		return
	actor = lab.yard.actor as Actor
	lab.state = Lab.State.LIVE
	lab.panel.hide()
	lab.telemetry.hide()
	lab.view.size = Vector2i(960, 540)
	var contact := -1
	var deepest := 0
	for i in 480:
		if lab.d.done: break
		lab.d.step()
		lab.history.append(lab.d.sample())
		var j: int = lab.history.size() - 1
		if contact < 0 and lab.d.hits > 0: contact = j
		if lab.history[j].d.x > lab.history[deepest].d.x: deepest = j
	if contact < 1 or deepest <= contact or actor.wheels.size() != 4:
		push_error("Expected a complete Gentra lab impact")
		quit(3)
		return
	var initial := maxi(0, contact - 17)
	draw(initial, false)
	var clean := PackedVector3Array()
	for item in actor.wheels:
		clean.append(item[0].position)
	draw(initial, true)
	for i in actor.wheels.size():
		if not clean[i].is_equal_approx(actor.wheels[i][0].position):
			push_error("Pre-impact hub moved")
			quit(4)
			return
	draw(deepest, false)
	var prior := PackedVector3Array()
	for item in actor.wheels:
		prior.append(item[0].position)
	draw(deepest, true)
	var delta := 0.0
	for i in actor.wheels.size():
		var hub: Node3D = actor.wheels[i][0]
		if not hub.position.is_finite() or not hub.rotation.is_finite():
			push_error("Invalid wheel pose")
			quit(5)
			return
		delta = maxf(delta, hub.position.distance_to(prior[i]))
	print("GENTRA_FOLDS scenario=rigid_wall speed=%d contact_frame=%d deepest_frame=%d depth_m=%.3f max_hub_delta_m=%.4f" %
		[speed, contact, deepest, lab.history[deepest].d.x, delta])
	var single := OS.get_environment("GENTRA_FOLD_STILL")
	if single in ["baseline", "updated", "settled"]:
		var frame := deepest + (21 if single == "settled" else 0)
		print("GENTRA_FOLDS saving=", single)
		var saved := await shot(frame, single != "baseline", single)
		print("GENTRA_FOLDS saved=", saved)
		quit(0 if saved else 6)
		return
	var ok := await shot(initial, true, "approach")
	ok = (await shot(deepest, false, "baseline")) and ok
	ok = (await shot(deepest, true, "updated")) and ok
	ok = (await shot(deepest + 21, true, "settled")) and ok
	if OS.get_environment("GENTRA_FOLD_MOVIE") == "1":
		lab.view.size = Vector2i(864, 486)
		var k := 0
		for i in range(maxi(0, contact - 29), mini(lab.history.size() - 1, deepest + 58), 2):
			ok = (await shot(i, true, "frame-%04d" % k)) and ok
			k += 1
		print("GENTRA_FOLDS captured=%d" % k)
	lab._quit()
	await process_frame
	quit(0 if ok else 6)
