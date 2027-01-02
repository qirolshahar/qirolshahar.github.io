extends RefCounted
## v166: does a phone always have the ground and the streets round the player? (-- --phone --streamtest[=DIR for pictures])
## The player is taken along streets at 55 m/s, then set down all over the town, at Shirin and back.

func go(m: Node, dir: String) -> void:
	var tree := m.get_tree()
	for i in 600:
		await tree.process_frame
		if not m._warming and not m._boot_building:
			break
	var city: City = m.city
	var ground := func(p: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p - Vector3.UP * 6.0, 1)
		return not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var standing := func() -> Array:
		return [city._tracts.filter(func(t): return t.drawn == 2).size(), city._tracts.filter(func(t): return t.solid == 2).size()]
	print("STREAM tracts ", city._tracts.size(), " at the start ", standing.call())
	m.hero.set_physics_process(false)
	# along the streets
	var worst := 0.0
	var gone := 0
	var far := 0
	var n := 0
	var at: int = 0
	var best := 1e9
	for i in city.net.edges.size():
		var d: float = city.net.edges[i].pts[0].distance_to(Vector2(m.hero.global_position.x, m.hero.global_position.z))
		if d < best and not city.net.edges[i].next.is_empty():
			best = d
			at = i
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := 0.0
	var t := 0.0
	while t < (40.0 if dir == "" else 1.0):           # (pictures on a computer without a graphics card come slowly)
		var dt := minf(1.0 / 30.0, maxf(m.get_process_delta_time(), 0.004))
		t += dt
		s += 55.0 * dt
		var e = city.net.edges[at]
		while s > e.length:
			s -= e.length
			if e.next.is_empty():
				break
			at = int(e.next[rng.randi() % e.next.size()][0])
			e = city.net.edges[at]
		var k := 0
		while k < e.cum.size() - 2 and e.cum[k + 1] < s:
			k += 1
		var p: Vector2 = e.pts[k].lerp(e.pts[k + 1], clampf((s - e.cum[k]) / maxf(e.cum[k + 1] - e.cum[k], 0.01), 0.0, 1.0))
		m.hero.global_position = Vector3(p.x, City.hy(p.x, p.y) + 0.1, p.y)
		var was := Time.get_ticks_usec()
		await tree.process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - was) / 1000.0)
		await tree.physics_frame
		n += 1
		if not ground.call(m.hero.global_position):
			gone += 1
			if gone < 6:
				var q0: Array = city._tracts.filter(func(t2): return t2.d < 1.0)
				print("STREAM no ground at ", m.hero.global_position, " eye ", city.get_viewport().get_camera_3d().global_position, " under the road ", e.low, " tract ", q0.map(func(t2): return [t2.file, t2.drawn, t2.solid]))
		for q in city._tracts:
			far += int(q.d < 450.0 and q.drawn != 2)
	print("STREAM driven ", snappedf(t * 55.0, 1.0), " m, no ground in ", gone, " of ", n, ", near tracts missing ", far, ", longest frame ", snappedf(worst, 0.1), " ms, standing ", standing.call())
	Phone.mem("driven")
	# set down here and there
	var bad := []
	var spots := [[-100, 300], [700, -700], [-2200, -3000], [-700, 1500], [500, 1900], [-3000, -2500], [200, 100]]
	for i in spots.size():
		var near: Vector2 = Vector2(spots[i][0], spots[i][1])
		best = 1e9
		var p := near
		for e in city.net.edges:
			var q: Vector2 = e.pts[e.pts.size() / 2]
			if q.distance_to(near) < best and not e.low:
				best = q.distance_to(near)
				p = q
		m.hero.global_position = Vector3(p.x, City.hy(p.x, p.y) + 0.1, p.y)
		for f in 4:
			await tree.physics_frame
			await tree.process_frame
		var ok: bool = ground.call(m.hero.global_position)
		for f in (75 if dir == "" else 24):
			await tree.process_frame
		var miss: int = city._tracts.filter(func(t2): return t2.d < 640.0 and t2.drawn != 2).size()
		if not ok or miss > 0:
			bad.append([p, ok, miss])
		if dir != "":
			m.get_viewport().get_texture().get_image().save_jpg(dir + "/s%d.jpg" % i, 0.88)
	print("STREAM set down at ", spots.size(), " places, wrong: ", bad, " standing ", standing.call())
	# Shirin
	var near_ones: Array = m.hills.shirin._loose.filter(func(l): return l.kind == "near")
	var most := 0
	for i in 3:
		m.hero.global_position = m.hills.shirin.to_global(near_ones[i * 15].c * Vector3(1, 0, 1) + Vector3(20, 4, 20))
		for f in (80 if dir == "" else 24):
			await tree.process_frame
		most = maxi(most, m.hills.shirin._loose.filter(func(l): return l.node != null).size())
		if dir != "":
			m.get_viewport().get_texture().get_image().save_jpg(dir + "/shirin%d.jpg" % i, 0.88)
	Phone.mem("shirin")
	m.hero.global_position = city.spawn_point
	for f in 90:
		await tree.process_frame
	var left: int = m.hills.shirin._loose.filter(func(l): return l.node != null).size()
	Phone.mem("home again")
	print("STREAM shirin near pieces ", most, " there, ", left, " at home; standing ", standing.call())
	print("STREAM ok=", gone == 0 and far == 0 and bad.is_empty() and most > 3 and left == 0)
	tree.quit()
