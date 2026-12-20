extends SceneTree
## Renders the Gentra in the crash cases the node-beam cage covers.
## Usage: godot --path godot --script res://tools/cage_shots.gd -- OUT_DIR [prefix]
const Lab = preload("res://lab/lab.gd")
# name, test, speed, post, drop height, roof first, camera, frame (-1 = last, else seconds after first contact)
const SHOTS := [
	["devor_110", 1, 110, 0, 0, false, 0, -1.0],
	["devor_110_yon", 1, 110, 0, 0, false, 2, -1.0],
	["devor_60", 1, 60, 0, 0, false, 0, -1.0],
	["ncap_devor_56", 1, 56, 0, 0, false, 0, -1.0],
	["ncap_devor_56_tepa", 1, 56, 0, 0, false, 3, -1.0],
	["iihs_ofset_64", 1, 64, 4, 0, false, 0, -1.0],
	["iihs_ofset_64_tepa", 1, 64, 4, 0, false, 3, -1.0],
	["ustun_markaz_72", 1, 72, 1, 0, false, 0, -1.0],
	["ustun_chap_72", 1, 72, 2, 0, false, 0, -1.0],
	["press", 3, 100, 0, 0, false, 2, -1.0],
	["press_kino", 3, 100, 0, 0, false, 4, -1.0],
	["press_orta", 3, 100, 0, 0, false, 0, 2.6],
	["tom_bilan_12m", 4, 0, 0, 12, true, 0, -1.0],
	["maydalagich", 6, 30, 0, 0, false, 3, -1.0],
	["bolga", 9, 100, 0, 0, false, 3, -1.0],
	["gildirak_12m", 4, 0, 0, 12, false, 0, -1.0],
	["poyezd", 7, 80, 0, 0, false, 0, 1.2],
]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]
	var prefix := args[1] if args.size() > 1 else ""
	var only := OS.get_environment("CAGE_ONLY")
	DirAccess.make_dir_recursive_absolute(dir)
	var lab := Lab.new()
	lab.shot_mode = true
	root.add_child(lab)
	for shot in SHOTS:
		if only != "" and not String(shot[0]) in only.split(","): continue
		lab.car = 0
		lab.padded = false
		lab.pole = shot[3]
		lab.roof_first = shot[5]
		lab.selected = shot[1]
		lab.speed = shot[2]
		if shot[4] > 0: lab.height_m = shot[4]
		lab.camera = shot[6]
		lab._setup()
		lab.state = Lab.State.LIVE
		lab.panel.visible = false
		lab._layout()
		var touch := -1
		var t0 := Time.get_ticks_msec()
		while not lab.d.done:
			lab.d.step()
			lab.history.append(lab.d.sample())
			if lab.d.hits > 0 and touch < 0: touch = lab.history.size() - 1
		var ms := Time.get_ticks_msec() - t0
		var k: int = lab.history.size() - 1
		if shot[7] >= 0.0: k = mini(k, maxi(touch, 0) + roundi(shot[7] * 60.0))
		lab.camera = shot[6]
		lab.yard.camera_mode = shot[6]
		lab.telemetry.visible = false
		lab.view.size = Vector2i(1280, 720)
		lab._draw_frame(lab.history[k])
		for n in 3: await process_frame
		await RenderingServer.frame_post_draw
		var path := dir.path_join(prefix + String(shot[0]) + ".jpg")
		lab.view.get_texture().get_image().save_jpg(path, 0.95)
		var s: Dictionary = lab.history[k]
		var note := ""
		if s.has("cage_broken"): note = " beams_broken=%d max_mm=%.0f" % [s.cage_broken, s.cage_max * 1000.0]
		print("CAGESHOT %s frames=%d sim_ms=%d d=%s floor=%.3f%s" % [path, lab.history.size(), ms, str(s.d), s.floor_d, note])
		lab.telemetry.visible = true
	lab._quit()
	for n in 4: await process_frame
	quit()
