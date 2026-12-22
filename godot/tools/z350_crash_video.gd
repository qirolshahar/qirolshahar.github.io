extends SceneTree
## Full HD portrait (1080x1920) crash-test video of the Nissan 350Z, rendered at that size (no upscaling).
## xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1080x1920 -s tools/z350_crash_video.gd -- OUTPUT_DIR [kmh] [barrier]
## barrier: 0 rigid concrete, 1 crushable 80 cm, 2-4 steel pole, 5 40% offset
const Lab = preload("res://lab/lab.gd")
const D = preload("res://lab/dynamics.gd")
const Movie = preload("res://lab/reel.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(2)
		return
	var lab := Lab.new()
	lab.shot_mode = true
	lab.export_dir = args[0]
	lab.export_size = Vector2i(1080, 1920)
	root.add_child(lab)
	for i in D.CARS.size():
		if D.CARS[i][1] == "nissan_350z_2003":
			lab.car = i
	lab.selected = 1
	lab.speed = int(args[1]) if args.size() > 1 else 64
	lab.pole = int(args[2]) if args.size() > 2 else 0
	lab.padded = false
	lab.portrait = true
	lab._setup()
	lab._run()
	lab.panel.hide()
	lab.telemetry.hide()
	var hit := -1
	for i in 600:
		if lab.d.done:
			break
		lab.d.step(0.0, 0.0, false, false)
		lab.history.append(lab.d.sample())
		if hit < 0 and lab.history[-1].hits > 0:
			hit = lab.history.size() - 1
	# keep a short run-up and the aftermath, not seconds of empty approach
	var first := maxi(0, hit - 90)
	lab.history = lab.history.slice(first, mini(lab.history.size(), hit + 240))
	print("Z350_VIDEO samples=", lab.history.size(), " impact=", hit)
	hit -= first
	# real time (every other 60 Hz sample at 30 fps), then the impact again at half speed from the side
	var plan: Array = []
	for i in range(0, lab.history.size(), 2):
		plan.append([i, 0])
	for i in range(maxi(0, hit - 24), mini(lab.history.size(), hit + 96)):
		plan.append([i, 2])
	if args.size() > 3 and args[3] == "preview":
		lab.exporting = true
		lab.state = Lab.State.EXPORT
		lab._layout()
		for k in [hit - 6, hit + 20, hit + 60, lab.history.size() - 1]:
			for cam in [0, 2]:
				lab.camera = cam
				lab._draw_frame(lab.history[clampi(k, 0, lab.history.size() - 1)])
				await RenderingServer.frame_post_draw
				lab.view.get_texture().get_image().save_jpg(String(args[0]).path_join("p%03d_c%d.jpg" % [k, cam]), 0.9)
		print("Z350_VIDEO preview d=", lab.history[-1].d)
		quit(0)
		return
	var writer := Movie.new()
	var path := String(args[0]).path_join("350Z-krash-1080x1920.avi")
	if not writer.start(path, 1080, 1920):
		quit(4)
		return
	lab.exporting = true
	lab.state = Lab.State.EXPORT
	lab._layout()
	var ok := true
	for step in plan:
		lab.camera = step[1]
		lab._draw_frame(lab.history[step[0]])
		await RenderingServer.frame_post_draw
		if not writer.append(lab.view.get_texture().get_image(), lab.history[step[0]]):
			ok = false
			break
	ok = writer.finish() and ok
	print("Z350_VIDEO frames=", plan.size(), " ok=", ok, " ", path)
	quit(0 if ok else 4)
