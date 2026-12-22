extends SceneTree
## Headless check of the finite-element car in every load case of the crash range.
## godot --headless --path . -s tools/test_fe_crash.gd
const D := preload("res://lab/dynamics.gd")
const FeCase := preload("res://lab/fe_case.gd")
const Vehicle := preload("res://lab/vehicle.gd")
const MODEL := "nissan_350z_2003"
var bad := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)

## Energy of a falling car, J per kg.
func motion(f: RefCounted) -> float:
	var spin: Vector3 = Basis(f.turn).transposed() * f.w
	return 0.5 * f.v.length_squared() + 9.81 * f.centre.y + 0.5 * (spin * spin).dot(f.GYRATION)

func run() -> void:
	var id := -1
	for i in D.CARS.size():
		if D.CARS[i][1] == MODEL:
			id = i
	var fe := FeCase.of(MODEL)
	check(not fe.is_empty(), "cases load")
	for name in ["front", "offset", "post", "post_l", "post_r", "press", "drop", "slam", "side_l", "side_r", "flank_l", "flank_r", "tail"]:
		check(fe.cases.has(name), "case " + name)
	var before := 0.0
	for speed in [4.0, 10.0, 19.0, 21.0, 25.0, 35.0, 44.0]:
		var reach := FeCase.fall_depth(fe, speed)
		check(reach > before, "a faster landing goes deeper (%.0f m/s)" % speed)
		before = reach
	var car := Vehicle.new()
	root.add_child(car)
	car.build(id)
	check(car.fe_wheels.size() == 4 and car.fe_mats.size() > 50, "visible car is bound")
	# mode, km/h, drop height, post, roof first
	for t in [[1, 64.0, 0.0, 0, false], [1, 120.0, 0.0, 0, false], [1, 64.0, 0.0, 2, false], [1, 64.0, 0.0, 4, false], [3, 0.0, 0.0, 0, false], [4, 0.0, 5.0, 0, false], [4, 0.0, 20.0, 0, false], [4, 0.0, 100.0, 0, false], [4, 0.0, 5.0, 0, true], [9, 60.0, 0.0, 0, false], [6, 40.0, 0.0, 0, false], [7, 80.0, 0.0, 0, false], [0, 200.0, 0.0, 0, false],
			[1, 64.0, 0.0, 1, false], [1, 64.0, 0.0, 3, false], [5, 60.0, 0.0, 0, false], [10, 60.0, 0.0, 0, false], [11, 0.0, 0.0, 0, false], [12, 70.0, 0.0, 0, false], [13, 90.0, 0.0, 0, false], [17, 60.0, 0.0, 0, false], [18, 60.0, 0.0, 0, false], [18, 100.0, 0.0, 0, false], [13, 140.0, 0.0, 0, false]]:
		var d := D.new(t[0], id, t[1], t[2])
		if t[0] == 1:
			d.configure_post(t[3])
		d.inverted = t[4]
		var tag := "mode %d v=%d h=%d post=%d%s" % [t[0], t[1], t[2], t[3], " roof" if t[4] else ""]
		var low := 1.0
		var loaded := d.fe_names()
		var before_fall := -1.0
		var last := 0.0
		for i in 2400:
			if d.done:
				break
			d.step(1.0 if t[0] in [0, 9] or t[0] >= 11 else 0.0)
			if d.fe_fall:
				if before_fall < 0.0 and d.fe_fall.touched:
					before_fall = last
				last = motion(d.fe_fall)
			if i % 6 == 0:
				var s: Dictionary = d.sample()
				car.pose(s)
				for w in car.wheels:
					check(w[0].global_transform.is_finite(), tag + ": wheel transform")
				for g in s.fe_panels:
					check(s.fe_panels[g].is_finite(), tag + ": bumper transform")
					for r in d.fe_panels[g].points:
						low = minf(low, (d.fe_panels[g].centre + Basis(d.fe_panels[g].turn) * r).y - d.floor_y())
		check(d.done, tag + ": comes to an end")
		check(d.pos.is_finite() and d.angle.is_finite(), tag + ": car position")
		for name in d.fe_depths():
			check(name in loaded or d.fe_depths()[name] < 0.02, tag + ": case %s was not loaded before the test" % name)
		var now := d.fe_depths()
		for name in now:
			check(now[name] <= FeCase.maximum(fe.cases[name]) * 1.03 or d.pole > 0, "%s: %s deeper than computed (%.3f of %.3f)" % [tag, name, now[name], FeCase.maximum(fe.cases[name])])
		check(low > -0.08, tag + ": bumper under the road %.3f" % low)
		if d.fe_fall and before_fall > 0.0 and t[0] != 10:
			# the metal takes what the car has lost (folds may run a little ahead of it), and what it rests on is at the road
			check(d.fe_fall.taken < 1.1 * (before_fall - motion(d.fe_fall)) + 5.0, tag + ": crushed %.0f J/kg out of %.0f" % [d.fe_fall.taken, before_fall - motion(d.fe_fall)])
			if d.fe_fall.quiet > 0.2 and d.fe_fall.bowl.z == 0.0:
				var deep := 0.0
				for i in d.fe_fall._now.size():
					if d.fe_fall._wheel[i] < 0:
						deep = minf(deep, (d.fe_fall.centre + Basis(d.fe_fall.turn) * (d.fe_fall._now[i] - d.fe_fall._seat())).y - d.floor_y())
				check(deep > -0.06, tag + ": lies %.3f m in the road" % deep)
		var joints := 0
		for p in d.part_events:
			if p.begins_with("fe "):
				joints += 1
		print(tag, "  crush ", d.crush, " floor %.3f tail %.3f" % [d.bottom_crush, d.tail_crush], " sides %.3f %.3f" % [d.side_left, d.side_right], " joints broken ", joints, " glass ", d.panes, " wheels off ", d.fe_loose.keys(), " loose covers ", d.fe_panels.keys().map(func(g): return "%s, %d clips left" % [D.FE_PANELS[g].get_slice(" ", 0), d.fe_panels[g].pins.size()]))
	print("FE CRASH TEST ", "ok" if bad == 0 else "%d failures" % bad)
	quit(1 if bad > 0 else 0)
