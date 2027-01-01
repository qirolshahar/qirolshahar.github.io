extends RefCounted
## --suntest: the sun goes round without a jump, the shade it throws holds still under a moving eye, and what it costs.
var main: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("SUNTEST ", "ok   " if ok else "FAIL ", what)


func _look(eye: Vector3, at: Vector3) -> void:
	main.cam.global_position = eye
	main.cam.look_at(at, Vector3.UP)


## the picture as it is now, small: 32 x 18 fields
func _small() -> PackedByteArray:
	var im: Image = main.get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(32, 18, Image.INTERPOLATE_TRILINEAR)
	return im.get_data()


func _apart(a: PackedByteArray, b: PackedByteArray) -> float:
	var s := 0.0
	for i in a.size():
		s += absi(a[i] - b[i])
	return s / a.size()


## how strongly every leaf in the city sways
func _wind(much: float) -> void:
	for g in main.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = [g.material_override]
		var mesh: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null
		if mesh:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
		for mt in mats:
			if mt is ShaderMaterial and mt.shader and "leaf" in mt.shader.resource_path:
				mt.set_shader_parameter("wind", much)


func run(m: Node) -> void:
	main = m
	var tree: SceneTree = main.get_tree()
	while main._warming:
		await tree.process_frame
	var dn: DayNight = main.daynight
	var way: SunWay = dn.way
	say(way._file != null, "heights are there: %d squares" % way._tiles.size())
	say(rad_to_deg(SunWay.at(9.585).angle_to(SunWay.WAS)) < 0.4, "at 9:35 the sun stands where the light was baked")
	var up := rad_to_deg(asin(SunWay.at(12.5).y))
	say(up > 55.0 and up < 60.0 and SunWay.at(17.0).x < 0.0 and SunWay.at(12.5).z > 0.5, "noon %.1f degrees high in the south, evening in the west" % up)
	# the reckoning for people and cars against the baked light, at the hour it was baked for
	var same := 0
	var n := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	while n < 3000:
		var x := rng.randf_range(-1000.0, 1100.0)
		var z := rng.randf_range(-900.0, 1050.0)
		n += 1
		var y := City.hy(x, z)
		same += int((City._sunlit(x, z) > 0.5) == (way._clear(x, y + 0.9, z) > 0.45))
	say(same > n * 0.80, "sun or shade on the ground as Blender has it: %.1f %%" % (100.0 * same / n))
	dn.mode = 0
	main.time_mode = 0
	main.test_cam = true
	main.hero.global_position = Vector3(60, City.walk_y(60, 340) + 0.2, 340)
	var here := Vector3(60, 2.5, 330)
	var there := Vector3(-40, 3, 230)
	dn.hours = 7.6
	dn.apply(true)
	for i in 40:
		await tree.process_frame
		_look(here, there)
		dn.hours = 7.6
	if OS.get_environment("SUN_COST") != "":   # what the view over the city's edge costs, from a street and from a roof
		for v: Array in [["street", Vector3(-880, -5, -960), Vector3(-880, -5, -1200)], ["centre", here, there], ["roofs", Vector3(-880, 40, -850), Vector3(-880, 0, -1300)], ["west", Vector3(-1150, 8, 300), Vector3(-1500, 4, 300)]]:
			for i in 12:
				_look(v[1], v[2])
				await tree.process_frame
			var t := Time.get_ticks_usec()
			for i in 12:
				_look(v[1], v[2])
				await tree.process_frame
			print("SUNTEST view %s: %.0f ms, %.2f million triangles, %d draws" % [v[0], (Time.get_ticks_usec() - t) / 12000.0, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		tree.quit()
		return
	if OS.get_environment("SUN_EVE") != "":   # one evening, slowly: what makes the sky change
		dn.hours = 18.24
		for i in 24:
			dn.hours += 0.01
			for j in 3:
				await tree.process_frame
				_look(here, there)
			var im: Image = main.get_viewport().get_texture().get_image()
			var env: Environment = main.env
			print("SUNTEST eve %.3f sky %s glow %s night %.3f fog %s %.4f sat %.3f con %.3f bri %.3f top %s" % [dn.hours, im.get_pixel(400, 40).to_html(false) + " " + im.get_pixel(250, 90).to_html(false), env.glow_enabled, dn.night, env.fog_enabled, env.fog_density, env.adjustment_saturation, env.adjustment_contrast, env.adjustment_brightness, RenderingServer.global_shader_parameter_get(&"sky_now_top") if Engine.is_editor_hint() else ""])
		tree.quit()
		return
	# ---- a whole day goes by, a minute and a half a frame: the picture may only creep on
	var last := _small()
	var full: Image
	var steps := []
	var worst := 0.0
	var when := 0.0
	var k := 0
	# (the wind holds its breath meanwhile: leaves swaying close to the camera are no jump of light)
	_wind(0.0)
	while dn.hours < 19.6:
		dn.hours += 0.025
		await tree.process_frame
		_look(here, there)
		k += 1
		if k % 4 == 0:
			var now := _small()
			var d := _apart(now, last)
			steps.append(d)
			if d > worst:
				worst = d
				when = dn.hours
				if d > 6.0 and OS.get_environment("SUN_DIR") != "":
					full.save_jpg(OS.get_environment("SUN_DIR") + "/jump_a.jpg")
					main.get_viewport().get_texture().get_image().save_jpg(OS.get_environment("SUN_DIR") + "/jump_b.jpg")
			full = main.get_viewport().get_texture().get_image()
			if OS.get_environment("SUN_ALL") != "":
				var wx: Weather = main.weather
				var en: Environment = main.env
				print("SUNTEST at %.2f sky %s wx %s cloud %.2f q %.2f fog %.2f storm %.2f | fog %.5f %s sky %.2f | sun %.2f %s glow %s night %.3f" % [dn.hours, full.get_pixel(400, 40).to_html(false), wx.state, wx.cloud, wx.cloud_q, wx.fog, wx.storm_q, en.fog_density, en.fog_light_color.to_html(false), en.fog_sky_affect, main.sun.light_energy, main.sun.light_color.to_html(false), en.glow_enabled, dn.night])
				full.save_jpg("%s/d%05.2f.jpg" % [OS.get_environment("SUN_DIR"), dn.hours])
			last = now
	_wind(1.0)
	# dusk falls evenly, many steps in a row: a jump is one step that stands out from those before and after it
	var out := 0.0
	var where := 0.0
	for i in range(1, steps.size() - 1):
		var o: float = steps[i] - maxf(steps[i - 1], steps[i + 1])
		if o > out:
			out = o
			where = 7.6 + 0.1 * (i + 1)
	var tail := steps.slice(-8).map(func(v): return snappedf(v, 0.1))
	steps.sort()
	print("SUNTEST day: pictures ", way.made, " step middle %.2f worst %.2f at %.2f, standing out %.2f at %.1f, evening %s" % [steps[steps.size() / 2], worst, when, out, where, tail])
	say(worst < 14.0 and out < 4.0, "no jump of light during the day")
	# ---- the eye glides over the border where the sheet is laid anew: no frame may flash
	dn.hours = 16.8
	dn.apply(true)
	for i in 40:
		await tree.process_frame
		dn.hours = 16.8
		_look(Vector3(20, 30, 300), Vector3(20, 0, 240))
	var a := _small()
	var was := []
	for i in 60:
		dn.hours = 16.8
		await tree.process_frame
		var z := 300.0 - i * 1.2
		_look(Vector3(20 - i * 0.6, 30, z), Vector3(20 - i * 0.6, 0, z - 60))
		var b := _small()
		was.append(_apart(a, b))
		a = b
	var sorted := was.duplicate()
	sorted.sort()
	say(sorted[-1] < sorted[30] * 2.2 + 1.0, "gliding on: middle %.2f worst %.2f (frame %d)" % [sorted[30], sorted[-1], was.find(sorted[-1])])
	# ---- what it costs
	for turn: Array in [["baked", 9.585], ["turned", 16.8], ["baked", 9.585], ["turned", 16.8]]:
		dn.hours = turn[1]
		dn.apply(true)
		for i in 25:
			await tree.process_frame
			dn.hours = turn[1]
			_look(here, there)
		var t := Time.get_ticks_usec()
		for i in 20:
			await tree.process_frame
			dn.hours = turn[1]
			_look(here, there)
		print("SUNTEST cost %s: %.1f ms a frame" % [turn[0], (Time.get_ticks_usec() - t) / 20000.0])
	print("SUNTEST DONE bad=", bad)
	tree.quit(0 if bad == 0 else 1)
