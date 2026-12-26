extends SceneTree
## The motorway test without a screen: does the plate give the speed asked for, does the hammer come down on the car, do the
## crushers break it. godot --headless --path godot -s tools/crash_zone/motorway_test.gd [-- plate|hits|lay]
var failures := 0


func _initialize() -> void:
	go.call_deferred()


func run(lab: Node, mode: int, car: int, kmh: int, course: int) -> void:
	lab.selected = mode
	lab.car = car
	lab.speed = kmh
	lab.course = course
	lab._setup()
	lab.speed = kmh
	lab.course = course
	await lab._run()
	lab.session.gas = 1.0


func go() -> void:
	var lab: Node = load("res://lab/live_lab.gd").new()
	lab.shot_mode = true
	root.add_child(lab)
	await process_frame
	var only := OS.get_cmdline_user_args()
	var all := only.is_empty()
	if all or "plate" in only:
		for c in [[0, 60], [0, 300], [30, 120], [8, 1000], [5, 600]]:
			await run(lab, 19, c[0], c[1], 4)
			var best := 0.0
			var left := 0.0
			var side := 0.0
			var when := 0.0
			for i in 900:
				lab.session.advance(1.0 / 60.0)
				var o: PackedFloat32Array = lab.session.main()
				var v := Vector3(o[8], o[9], o[10]).length() * 3.6
				best = maxf(best, v)
				side = maxf(side, absf(o[3]))
				if lab.session.hits > 0 and not lab.session.worst.has("said"):
					lab.session.worst.said = true
					print("   hit at x=%.1f y=%.2f z=%.2f, %.0f km/h, %s" % [o[1], o[2], o[3], v, lab.session.worst])
				if o[1] < 18.0:
					when = i / 60.0
				if o[1] > (94.0 if c[1] < 700 else 225.0) and left == 0.0:
					left = v
					break
			var ok: bool = left > c[1] * 0.93 - 2.0 and best < c[1] * 1.03 + 3.0 and side < 1.2 and lab.session.hits == 0
			print("PLATE car=%d asked=%d best=%.0f farther on=%.0f aside=%.2f m start=%.1f s hits=%d %s" % [c[0], c[1], best, left, side, when, lab.session.hits, "ok" if ok else "WRONG"])
			failures += int(not ok)
	if all or "hits" in only:
		for c in [[0, 120, 1], [2, 300, 2], [0, 200, 3], [30, 150, 1], [8, 300, 0]]:
			await run(lab, 19, c[0], c[1], c[2])
			var t0 := Time.get_ticks_msec()
			var hammer := 0.0
			var crusher := 0.0
			var deepest := 0.0
			for i in 900:
				lab.session.advance(1.0 / 60.0)
				var o: PackedFloat32Array = lab.session.main()
				if o[1] < 270.0:
					hammer = maxf(hammer, o[28] * 3.6)
				else:
					crusher = maxf(crusher, o[28] * 3.6)
				for v in lab.place.cars[0].depth:
					deepest = maxf(deepest, absf(v))
				for v in o:
					if not is_finite(v):
						failures += 1
						print("NOT A NUMBER at ", i)
						break
				if i > 300 and lab.session.calm():
					break
			var o: PackedFloat32Array = lab.session.main()
			var ok: bool = (hammer > 20.0 if c[2] in [1, 2] else true) and (crusher > 20.0 if c[2] == 3 else true)
			print("HITS car=%d %d km/h course=%d: before the hammer's end %.0f km/h, after it %.0f km/h, crushed %.2f m, stopped at %.0f m, passed %d, news %d, %.1f s of computing %s" % [c[0], c[1], c[2], hammer, crusher, deepest, o[1], lab.place.result, lab.session.news.size(), (Time.get_ticks_msec() - t0) / 1000.0, "ok" if ok else "WRONG"])
			failures += int(not ok)
	if all or "lay" in only:
		for mode in [0, 1, 5, 8, 9, 12, 13, 15, 3, 11]:
			await run(lab, mode, 0, 200, 0)
			lab.session.gas = 0.0
			lab.session.advance(1.0 / 60.0)
			var laid: bool = lab.place.lay_ahead()
			lab.session.gas = 1.0
			var best := 0.0
			for i in 150:
				lab.session.advance(1.0 / 60.0)
				var o: PackedFloat32Array = lab.session.main()
				best = maxf(best, Vector3(o[8], o[9], o[10]).length() * 3.6)
			var ok: bool = laid == (mode not in [3, 11]) and (best > 180.0 or not laid)
			print("LAY mode=%d laid=%s best=%.0f km/h %s" % [mode, laid, best, "ok" if ok else "WRONG"])
			failures += int(not ok)
	print("MOTORWAY failures=", failures)
	quit(failures)
