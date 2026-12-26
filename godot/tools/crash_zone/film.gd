extends SceneTree
## A film of the range as it is played, with its own sound. The game's own real-time picture.
## godot --path godot --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 -s tools/crash_zone/film.gd -- MODE CAR KMH COURSE SECONDS "0:0;6.2:4;8:0" [view changes: second:view]
func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var a := OS.get_cmdline_user_args()
	var lab: Node = load("res://lab/live_lab.gd").new()
	root.add_child(lab)
	await process_frame
	lab.selected = int(a[0])
	lab.car = int(a[1])
	lab.speed = int(a[2])
	lab.course = int(a[3])
	lab._setup()
	lab.speed = int(a[2])
	await lab._run()
	lab._toggle_hud()
	lab.footer.modulate.a = 0.0
	var turns := a[5].split(";")
	var next := 0
	var press := InputEventKey.new()
	press.keycode = KEY_W
	press.physical_keycode = KEY_W
	press.pressed = true
	Input.parse_input_event(press)
	print("FILM starts at frame ", Engine.get_frames_drawn())
	while lab.session.time < float(a[4]):
		if next < turns.size() and lab.session.time >= float(turns[next].get_slice(":", 0)):
			lab.eye.view = int(turns[next].get_slice(":", 1))
			next += 1
		await process_frame
	print("FILM ends at frame ", Engine.get_frames_drawn(), " hits ", lab.session.hits, " worst ", lab.session.worst)
	quit()
