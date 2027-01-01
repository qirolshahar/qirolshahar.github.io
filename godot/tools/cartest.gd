extends RefCounted
## CARS=1 --bumptest: cars met on foot. Does a car hop when it becomes a real one? Is there somebody in every car that
## drives? Does the player always end at the wheel, whichever side they come from? Does whoever is pulled out keep their
## size and stay on the ground?
var t_: RefCounted
var main: Node


func run(test: RefCounted, m: Node) -> void:
	t_ = test
	main = m
	var tree: SceneTree = main.get_tree()
	var tf: Traffic = main.traffic
	while main._warming or is_instance_valid(main._boot_cover):
		await tree.physics_frame
	for i in 60:
		await tree.physics_frame
	var spot: Vector3 = main.hero.global_position
	var without := 0
	var riders := 0
	for c: TrafficCar in tf.cars + tf._car_pool:
		if c.has_meta("bus"):
			continue
		without += int(Sitter.of(c) == null)
		riders += Sitter.all(c).size() - 1
	t_.say(without == 0 and tf.cars.size() > 5, "cars of the traffic without a driver: %d of %d; %d people ride along" % [without, tf.cars.size() + tf._car_pool.size(), riders])
	# ---- a car of the traffic becomes a real one
	var tried := {}
	for c: TrafficCar in tf.cars.duplicate() if OS.get_environment("CARS") != "in" else []:
		if tried.has(c.model_id) or c.has_meta("bus") or tried.size() >= 7:
			continue
		tried[c.model_id] = true
		c.speed = 0.0
		main.hero.global_position = c.where + c.global_basis.x.normalized() * 4.0 + Vector3.UP * 0.1      # (far from the player it would be held still)
		main.hero.reset_physics_interpolation()
		var g := c.global_position.y
		var q: Car = main._to_physical(c)
		if q == null:
			continue
		q.linear_velocity = Vector3.ZERO
		q.freeze = false
		var lo := INF
		var hi := -INF
		var way := ""
		for i in 70:
			await tree.physics_frame
			var y := q.global_position.y + q.floor_y - g
			lo = minf(lo, y)
			hi = maxf(hi, y)
			if i in [0, 1, 2, 4, 8, 15, 30, 69]:
				way += " %.3f" % y
		t_.say(hi - lo < 0.045 and absf(hi) < 0.06, "%s becomes real: stands between %.3f and %.3f m of where it was%s" % [q.model_id, lo, hi, (" (held)" if q.freeze else "") + way])
		main.cars.erase(q)
		q.queue_free()
	# ---- getting in from the other side, every model that has its seat measured
	var ids: Array = ["honda_prelude_1983", "mini_countryman_2017", "generic_wagon_1980", "chevrolet_gentra", "chevrolet_cobalt_2014", "hyundai_tucson_2015"]
	if OS.get_environment("CARS") == "in":
		ids = ["chevrolet_gentra", "hyundai_tucson_2015"]
	if OS.get_environment("CARS") == "all":
		ids = Seat.PLACES.keys()
	if OS.get_environment("CARS") == "all":   # (out on the roadway, clear of posts)
		var on := tf.net.nearest_edge(spot, 120.0)
		if not on.is_empty():
			var at := tf.net.at3(int(on[0]), float(on[1]), 0.0)
			spot = Vector3(at.x, City.walk_y(at.x, at.z), at.z)
			print("SPOT ", spot, " width ", tf.net.edges[int(on[0])].width)
	# (back where it began, with time for the ground there to be laid)
	main.hero.global_position = spot + Vector3(-5.0, 0.3, 0)
	main.hero.reset_physics_interpolation()
	for i in 150:
		await tree.physics_frame
	if OS.has_environment("ONLY"):
		ids = Array(OS.get_environment("ONLY").split(","))
	if OS.has_environment("HALF"):            # (two runs side by side, each with every second model)
		var half := int(OS.get_environment("HALF"))
		ids = range(half, ids.size(), 2).map(func(k: int) -> String: return ids[k])
	for id: String in ids:
		var q := Car.create(id)
		if q == null:
			continue
		main.hero.global_position = spot + Vector3(-5.0, 0.3, 0)
		main.hero.reset_physics_interpolation()
		for i in 3:                      # (out of the way before the next one is set down)
			await tree.physics_frame
		main.add_child(q)
		main.cars.append(q)
		q.global_transform = Transform3D(Basis(), Vector3(spot.x, City.walk_y(spot.x, spot.z) - q.floor_y + 0.02, spot.z))
		q.reset_physics_interpolation()
		var who: PackedScene = tf._people[randi() % tf._people.size()]
		Sitter.put(q, id, q.floor_y, who)
		Sitter.put(q, id, q.floor_y, tf._people[0], "ride")
		main.police.reset()                                # (a car taken after another brings the police, who would take the player away)
		for t: TrafficCar in tf.cars.duplicate():          # (nobody drives through the trial)
			if t.where.distance_to(spot) < 45.0:
				tf.cars.erase(t)
				tf._park_car(t)
		var trail := ""
		if OS.has_environment("ONLY"):
			var sp := PhysicsServer3D.body_get_space(q.get_rid())
			for k in PhysicsServer3D.body_get_shape_count(q.get_rid()):
				var pq := PhysicsShapeQueryParameters3D.new()
				pq.shape_rid = PhysicsServer3D.body_get_shape(q.get_rid(), k)
				pq.transform = q.global_transform * PhysicsServer3D.body_get_shape_transform(q.get_rid(), k)
				pq.exclude = [q.get_rid()]
				for h in PhysicsServer3D.space_get_direct_state(sp).intersect_shape(pq, 8):
					print("TOUCH ", id, " shape ", k, " ", h.collider.get_path() if h.collider else h.rid, " at ", (h.collider as Node3D).global_position - spot if h.collider is Node3D else Vector3.ZERO)
		for i in 20:
			await tree.physics_frame
			if OS.has_environment("ONLY"):
				trail += " %s" % (q.global_position - spot).snappedf(0.01)
		if trail != "":
			print("TRAIL ", id, trail)
		var at := q.global_transform * Vector3(-(q.half_width + 0.8), q.floor_y, 0.2)
		main.hero.global_position = Vector3(at.x, City.walk_y(at.x, at.z) + 0.05, at.z)
		main.hero.reset_physics_interpolation()
		await tree.physics_frame
		var n0: int = main.drivers.size()
		main._begin_entry()
		var tall := 0.0
		var small := INF
		var up := 0.0
		var got := 0.0
		var when := {}
		var d: JackedDriver = null
		for i in 900:
			await tree.physics_frame
			got += 1.0 / 60.0
			var ph: String = main._entry.get("phase", "over")
			when[ph] = float(when.get(ph, 0.0)) + 1.0 / 60.0
			if OS.get_environment("CARS") == "in" and ph == "walk" and i % 15 == 0:
				var l: Vector3 = q.global_transform.affine_inverse() * main.hero.global_position
				var g: Vector3 = q.global_transform.affine_inverse() * main.hero.auto_to
				print("WAY %.2f at %.2f %.2f to %.2f %.2f v %.2f yaw off %.2f" % [got, l.x, l.z, g.x, g.z, main.hero.velocity.length(), wrapf(main.hero.yaw - main.hero.auto_face, -PI, PI)])
			if d == null and main.drivers.size() > n0:
				d = main.drivers[n0]
			if d and is_instance_valid(d):
				var s: float = d.model.global_basis.get_scale().y
				tall = maxf(tall, s)
				small = minf(small, s)
				var feet := minf(_y(d, "LeftToeBase"), _y(d, "RightToeBase"))
				up = maxf(up, minf(feet, _y(d, "Hips")) - City.walk_y(d.position.x, d.position.z))
			if main.car == q and main._entry.is_empty() and i > 360:
				break
		var hips := Vector3.ZERO
		if main.hero.skel:
			hips = q.global_transform.affine_inverse() * (main.hero.skel.global_transform * main.hero.skel.get_bone_global_pose(main.hero.skel.find_bone("Hips")).origin)
		t_.say(main.car == q and hips.x > 0.15 and q.side > 0.0, "%s: from the right-hand side, at the wheel, hips %.2f m left of the middle %s" % [id, hips.x, when])
		t_.say(d != null and is_instance_valid(d) and d.who == who and tall - small < 0.005 and up < 0.5, "%s: pulled out: size %.3f..%.3f, feet at most %.2f m off the ground, mood %s; %d people got out; left inside %d" % [
			id, small, tall, up, d.mood if d and is_instance_valid(d) else "-", main.drivers.size() - n0, Sitter.all(q).size()])
		if main.car != q:
			var l: Vector3 = q.global_transform.affine_inverse() * main.hero.global_position
			var hit := []
			for k in main.hero.get_slide_collision_count():
				hit.append(main.hero.get_slide_collision(k).get_collider().name)
			print("NOTIN %s hero %s (in its frame %s) car %s spot %s stars %d entry %s touching %s others %s" % [id, main.hero.global_position, l, q.global_position, spot, main.police.stars, main._entry, hit,
				main.cars.filter(func(x: Car) -> bool: return x != q and x.global_position.distance_to(q.global_position) < 9.0).map(func(x: Car) -> String: return x.model_id)])
		if main.car == q:
			main._leave_car(0.0)
		for x in main.drivers:
			x.queue_free()
		main.drivers.clear()
		main.cars.erase(q)
		q.queue_free()
		for i in 5:
			await tree.physics_frame


func _y(d: Ped, bone: String) -> float:
	return (d.skel.global_transform * d.skel.get_bone_global_pose(d.skel.find_bone(bone)).origin).y
