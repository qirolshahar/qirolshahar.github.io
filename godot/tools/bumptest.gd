extends RefCounted
## --bumptest: does everything that stands in the street stop, hold or give way as it should, and nobody go through anybody?
var main: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
	print("BUMPTEST ", "ok   " if ok else "FAIL ", what)


func run(m: Node) -> void:
	main = m
	main._mend_t = -1e9                  # (what is far from the player would stand again before it is looked at)
	var tree := main.get_tree()
	var city: City = main.city
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	for i in 30:
		await tree.physics_frame
	if OS.get_environment("CROWD"):
		for i in 600:
			await main.get_tree().physics_frame
		await crowd(main.traffic)
		main.get_tree().quit()
		return
	if OS.get_environment("CARS"):
		await load("res://tools/cartest.gd").new().run(self, main)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	# ---- 1. every kind of thing has something hard where it is seen
	var kinds := {}
	var a: Dictionary = city._res("props").more
	for n: String in a:
		if n in ["wires", "jets", "stg"] or n.begins_with("fl") or n.begins_with("rt") or n.begins_with("sg") and not n.begins_with("sg_"):
			continue
		var l: PackedFloat32Array = a[n]
		if n.begins_with("sg_"):
			l = city.signals.clear_signs(l, city.net)
		for i in range(0, l.size(), 5):
			kinds.get_or_add("sg_" if n.begins_with("sg_") else "bd" if n.begins_with("bd") else n, []).append([Vector3(l[i], l[i + 1], l[i + 2]), l[i + 3], n])
	for t: Array in JSON.parse_string(FileAccess.get_file_as_string("res://models/shirin/life.json")).things:
		kinds.get_or_add("shirin " + ("sg_" if String(t[0]).begins_with("sg_") else String(t[0])), []).append([Vector3(t[1], main.hills.shirin.life.level + 0.14, t[2]), float(t[3]), t[0]])
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	for n: String in kinds:
		var l: Array = kinds[n]
		var hit := 0
		var tried := 0
		for i in range(0, l.size(), maxi(1, l.size() / 60)):
			var kd: String = l[i][2]
			var mid := Vector3(0, 0.7, 0)
			if City.FURNITURE.has(kd):
				mid = (City.FURNITURE[kd][1] as Vector3)
			elif kd.begins_with("ga"):
				mid = Vector3(0, 0.7, float(kd.substr(2)))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform.origin = (l[i][0] as Vector3) + Basis(Vector3.UP, -float(l[i][1])) * mid
			tried += 1
			hit += int(not space.intersect_shape(q, 1).is_empty())
		say(hit == tried, "%s: hard %d of %d (all %d)" % [n, hit, tried, l.size()])
	# ---- 2. a car driven into each of them
	var ram := {"lr": [], "ls": [], "lp": [], "sg_": [], "be": [], "bw": [], "ra": [], "fc": [], "pf": [], "tree": []}
	for n: String in kinds:
		if ram.has(n):
			ram[n] = kinds[n]
	var tr: PackedFloat32Array = (city._res("net") as SamData).more.trees
	for i in range(0, tr.size(), 13 * 40):
		ram.tree.append([Vector3(tr[i + 1], City.walk_y(tr[i + 1], tr[i + 3]), tr[i + 3]), 0.0, "tree"])
	if OS.get_environment("DIPS"):   # streets that fold: the slope changes by more than a fifth within eight metres
		var n := 0
		for e in City.roads.edges.size():
			var ys := PackedFloat32Array()
			for i in int(City.roads.edges[e].length / 2.0) + 1:
				var g: Vector3 = City.roads.at3(e, i * 2.0)
				ys.append(City.walk_y(g.x, g.z))
			var i := 4
			if OS.get_environment("DIPS").split(",").has(str(e)):
				var way := ""
				for k in mini(ys.size(), 60):
					var g: Vector3 = City.roads.at3(e, k * 2.0)
					way += " %.1f/%.1f" % [ys[k], g.y]
				print("BUMPTEST way e%d from %s%s" % [e, City.roads.at3(e, 0.0).snappedf(1.0), way])
			while i < ys.size() - 4:
				var fold := (ys[i + 4] - ys[i]) / 8.0 - (ys[i] - ys[i - 4]) / 8.0
				if absf(fold) > 0.19:
					var g: Vector3 = City.roads.at3(e, i * 2.0)
					print("BUMPTEST fold e%d at %d of %d m (%.0f, %.0f) w %.0f: %.0f%%" % [e, i * 2, int(City.roads.edges[e].length), g.x, g.z, City.roads.edges[e].width, fold * 100.0])
					n += 1
					i += 8
				i += 1
		print("BUMPTEST folds ", n, " in ", City.roads.edges.size(), " streets")
		tree.quit()
		return
	if OS.get_environment("EDGE"):   # how a street rises and falls, metre by metre
		var ed := City.roads.edges[int(OS.get_environment("EDGE"))]
		var last := 0.0
		for i in int(ed.length) + 1:
			var g: Vector3 = City.roads.at3(int(OS.get_environment("EDGE")), i)
			var y := City.walk_y(g.x, g.z)
			print("BUMPTEST edge %d m (%.1f, %.1f) y %.2f slope %.0f%%" % [i, g.x, g.z, y, (y - last) * 100.0])
			last = y
		tree.quit()
		return
	if OS.get_environment("RIDE"):
		await _ride(tree)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	if OS.get_environment("LANES"):
		_lanes(space)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	main.city.quarters.pinned = OS.get_environment("CROSS") or OS.get_environment("OUTER")
	if OS.get_environment("CROSS"):
		await _cross(space, tree)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	if OS.get_environment("OUTER"):
		await _outer(space, tree)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	if OS.get_environment("TURNS"):
		_turns(space)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	if OS.get_environment("FLOW"):
		await _flow(tree, space)
		print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
		tree.quit()
		return
	for kmh: float in [16.0, 60.0, 130.0]:
		for n: String in ram:
			await _ram(n, ram[n], kmh / 3.6, space, tree)
	await _people(tree)
	await _flow(tree, space)
	print("BUMPTEST ", "PASS" if bad == 0 else "FAILED %d" % bad)
	tree.quit()


func _ram(n: String, l: Array, v: float, space: PhysicsDirectSpaceState3D, tree: SceneTree) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.0, 9.0)
	for attempt in 400:
		if l.is_empty():
			break
		var q: Array = l[rng.randi() % l.size()]
		var at: Vector3 = q[0]
		if (at as Vector3).distance_to(Vector3(0, at.y, 0)) > 3500.0:
			continue
		var turn := Basis(Vector3.UP, -float(q[1]))
		var mid := at
		if City.FURNITURE.has(q[2]):
			mid = at + turn * ((City.FURNITURE[q[2]][1] as Vector3) * Vector3(1, 0, 1))
		var face := turn * (Vector3.BACK if n in ["ra", "fc", "pf"] else Vector3.RIGHT)
		if n in ["lr", "ls", "lp", "sg_", "tree"]:
			face = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.5:
			face = -face
		# is the way there free and flat?
		var see := PhysicsShapeQueryParameters3D.new()
		see.shape = box
		var from := mid - face * 7.4
		if not City.inside(from.x, from.z):
			continue
		var y0 := City.walk_y(from.x, from.z)
		if absf(y0 - City.walk_y(mid.x, mid.z)) > 0.25:
			continue
		see.transform = Transform3D(Basis.looking_at(-face, Vector3.UP), Vector3(from.x, y0 + 1.0, from.z))
		if not space.intersect_shape(see, 1).is_empty():
			continue
		var c := Car.create("dacia_duster_2010")
		main.add_child(c)
		c.global_transform = Transform3D(Basis.looking_at(-face, Vector3.UP), Vector3(from.x, y0 + 0.35, from.z) - face * 1.6)
		c.reset_physics_interpolation()
		for i in 25:
			await tree.physics_frame
		c.linear_velocity = face * v
		var most := -99.0
		var top := 0.0
		var v1 := v
		for i in int(clampf(16.0 / v, 0.9, 3.5) * 60.0):
			await tree.physics_frame
			var g := c.global_position - mid
			if absf(g.dot(face.cross(Vector3.UP))) < c.half_width + 0.1:
				most = maxf(most, g.dot(face) + c.length * 0.5)
			top = maxf(top, c.global_position.y - y0)
			if i == int(8.0 / v * 60.0) + 6:
				v1 = c.linear_velocity.length()
		var down := (main.city as City)._down.any(func(t: City.Thing) -> bool: return t.at.distance_to(at) < 0.3)
		var gives: bool = City.FURNITURE.has("sg_" if n == "sg_" else n) and City.FURNITURE["sg_" if n == "sg_" else n][2] > 0.0
		var limit: float = City.FURNITURE["sg_" if n == "sg_" else n][2] if gives else 0.0
		var ok := (most < 1.3 or down) and top < (1.2 if v < 30.0 else 1.7) and (down == (gives and v > limit) or not gives or v > limit * 0.7 and v < limit * 1.6)
		say(ok, "%s at %d km/h: %s, went %.1f m past, rose %.2f, speed after %.0f km/h, at %s" % [n, roundi(v * 3.6), "torn off" if down else "holds", most, top, v1 * 3.6, at.snappedf(0.1)])
		c.queue_free()
		await tree.physics_frame
		return
	say(false, "%s: no free way to one found" % n)


func _people(tree: SceneTree) -> void:
	var tf: Traffic = main.traffic
	var hero: CharacterBody3D = main.hero
	var j: Jostle = main.jostle
	var pick := func() -> Ped:
		var best: Ped = null
		for p in tf.peds:
			if p.state == "walk" and p._idle_t <= 0.0 and p.position.distance_to(hero.global_position) < 70.0 and (best == null or p.position.distance_to(hero.global_position) < best.position.distance_to(hero.global_position)):
				best = p
		return best
	# the player walks, then runs, into somebody
	for run_: bool in [false, true]:
		var pd: Ped = pick.call()
		if pd == null:
			say(false, "nobody about")
			return
		var f := Vector3(sin(pd.yaw), 0, cos(pd.yaw))
		hero.global_position = pd.position + f * 2.6 + Vector3.UP * 0.1
		hero.reset_physics_interpolation()
		var near := 9.0
		var lean := 0.0
		for i in 150:
			hero.auto = true
			hero.auto_to = pd.position - f * (3.0 if run_ else 0.6)
			await tree.physics_frame
			var d := hero.global_position - pd.position
			d.y = 0.0
			near = minf(near, d.length())
			lean = maxf(lean, pd.model.rotation.x if absf(pd.model.rotation.x) > absf(pd.model.rotation.z) else absf(pd.model.rotation.z))
		hero.auto = false
		say(near > 0.36, "the player %s into somebody: nearest %.2f m, sway %.2f, pushes %d" % ["runs" if run_ else "walks", near, lean, j.pushed])
	# a car at three speeds; a traffic car
	for kmh: float in [5.0, 30.0, 70.0]:
		for attempt in 4:                     # (a post or a parked car stood between them: somebody else, then)
			var pd: Ped = pick.call()
			if pd == null:
				break
			var side := Vector3(cos(pd.yaw), 0, -sin(pd.yaw))
			var c := Car.create("dacia_duster_2010")
			main.add_child(c)
			var from := pd.position - side * 6.0
			c.global_transform = Transform3D(Basis.looking_at(-side, Vector3.UP), Vector3(from.x, City.walk_y(from.x, from.z) + 0.4, from.z))
			c.reset_physics_interpolation()
			main.cars.append(c)
			for i in 20:
				await tree.physics_frame
			var inside := 0
			var was := pd.state
			var v := kmh / 3.6
			var met := false
			for i in int(clampf(9.0 / v, 0.8, 5.0) * 60.0):
				if not met and pd.state != "knocked":           # (it goes on for whoever walks away from it)
					var to_ := (pd.position - c.global_position).slide(Vector3.UP).normalized()
					c.global_basis = Basis.looking_at(-to_, Vector3.UP)
					c.linear_velocity = Vector3(to_.x * v, c.linear_velocity.y, to_.z * v)
				met = met or c.global_position.distance_to(pd.position) < c.length * 0.5 + 0.5 and i > 60
				await tree.physics_frame
				var q := c.global_transform.affine_inverse() * pd.position
				if absf(q.x) < c.half_width - 0.15 and absf(q.z) < c.length * 0.5 - 0.15 and pd.state not in ["knocked", "dead"]:
					inside += 1
			var reached := met or inside > 1 or pd.state == "knocked" or attempt == 3
			if reached:
				say(inside <= 1 and (kmh < 10.0 or pd.state == "knocked"), "a car at %d km/h meets somebody: %s -> %s, ticks inside the car %d" % [int(kmh), was, pd.state, inside])
			main.cars.erase(c)
			c.queue_free()
			await tree.physics_frame
			if reached:
				break
	# the player before a traffic car that cannot stop
	var t: TrafficCar = null
	for i in 900:
		await tree.physics_frame
		for o in tf.cars:
			if o.speed > 7.0 and o.turn() == null or o.speed > 9.0:
				t = o
				break
		if t:
			break
	if t:
		var h0: float = main.police.health
		var t_v := t.speed
		hero.global_position = t.where + t.forward() * (t.length * 0.5 + 1.2) + Vector3.UP * 0.1
		hero.reset_physics_interpolation()
		var flew := 0.0
		var y0 := hero.global_position.y
		for i in 90:
			await tree.physics_frame
			flew = maxf(flew, hero.global_position.y - y0)
		say(j.hero_hit > 0 and main.police.health < h0, "a traffic car at %d km/h hits the player: hits %d, flew %.2f m up, health %d -> %d" % [int(t_v * 3.6), j.hero_hit, flew, int(h0), int(main.police.health)])
	# a minute of the crowd by itself: does anybody walk through posts, benches, trees or each other?
	hero.global_position += Vector3.UP * 0.1
	await crowd(tf)


func crowd(tf: Traffic) -> void:
	var hero: Node3D = main.hero
	var tree := main.get_tree()
	# (where somebody walks: the street where the traffic car was met may be an empty one)
	for p in tf.peds:
		if not p.state in ["knocked", "dead"]:
			hero.global_position = p.position + Vector3(2.0, 0.3, 0.0)
			hero.reset_physics_interpolation()
			break
	var ticks := 0
	var in_post := 0
	var in_folk := 0
	for i in 1500:
		await tree.physics_frame
		if i % 5:
			continue
		for a in tf.peds.size():
			var p := tf.peds[a]
			if p.state in ["knocked", "dead"] or p.position.distance_to(hero.global_position) > 60.0:
				continue
			ticks += 1
			for o in City.posts.get(Vector2i(floori(p.position.x / 3.0), floori(p.position.z / 3.0)), PackedVector3Array()):
				if Vector2(o.x - p.position.x, o.y - p.position.z).length() < o.z + 0.05:
					in_post += 1
					break
			for b in range(a + 1, tf.peds.size()):
				if tf.peds[b].position.distance_squared_to(p.position) < 0.07:
					in_folk += 1
	say(ticks > 0 and in_post < ticks * 0.004 and in_folk < ticks * 0.01, "the crowd: %d looks, inside a post %d, inside each other %d" % [ticks, in_post, in_folk])


## the traffic by itself, at eight places of the city: does a car or a bus ever drive through a post, a wall, a tree, another car?
func _flow(tree: SceneTree, space: PhysicsDirectSpaceState3D) -> void:
	var tf: Traffic = main.traffic
	var hero: CharacterBody3D = main.hero
	var box := BoxShape3D.new()
	var looks := 0
	var hits := {}
	var pairs := {}
	var dips := 0
	for at: Vector2 in [Vector2(0, 280), Vector2(420, -300), Vector2(-700, 200), Vector2(300, 900), Vector2(-300, -1500), Vector2(-900, -2300), Vector2(-700, -3500), Vector2(600, 1400)]:
		var on := -1
		var far := 1e9
		for e in City.roads.edges.size():
			var ed := City.roads.edges[e]
			if ed.dead or ed.low or ed.lanes.is_empty() or ed.length < 30.0 or not ed.main:
				continue
			var d: float = Vector2(ed.pts[0].x, ed.pts[0].y).distance_squared_to(at)
			if d < far:
				far = d
				on = e
		var g: Vector3 = City.roads.at3(on, 5.0, City.roads.edges[on].width * 0.5 + 1.2)
		hero.global_position = Vector3(g.x, City.walk_y(g.x, g.z) + 0.1, g.z)
		hero.reset_physics_interpolation()
		for i in 900:
			await tree.physics_frame
			if i < 60 or i % 6:
				continue
			for a in tf.cars.size():
				var t := tf.cars[a]
				var f := t.forward()
				looks += 1
				box.size = Vector3(t.half_width * 2.0 - 0.24, 0.8, t.length - 0.4)
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = box
				# (the car's own direction is level: on a steep street its body leans with the ground)
				var hl := t.length * 0.4
				var rise := City.hy(t.where.x + f.x * hl, t.where.z + f.z * hl, t.where.y + 0.6) - City.hy(t.where.x - f.x * hl, t.where.z - f.z * hl, t.where.y + 0.6)
				var tf_ := (f * 2.0 * hl + Vector3.UP * rise).normalized() if absf(rise) < 2.0 else f
				var side := Vector3.UP.cross(tf_).normalized()
				q.transform = Transform3D(Basis(side, tf_.cross(side), tf_), t.where + Vector3.UP * 1.05)
				q.collision_mask = 1
				for h in space.intersect_shape(q, 6):
					if h.collider is StaticBody3D and not h.collider is AnimatableBody3D:
						# (a bus is straight and a dip in the road is not: its box may touch the road itself, before and behind)
						# (so may any car's where the street sags by a quarter of a metre within its own length)
						var sag := (City.hy(t.where.x + f.x * hl, t.where.z + f.z * hl, t.where.y + 0.6) + City.hy(t.where.x - f.x * hl, t.where.z - f.z * hl, t.where.y + 0.6)) * 0.5 - City.hy(t.where.x, t.where.z, t.where.y + 0.6)
						if (t.length > 8.0 or sag > 0.25) and "ground" in str(h.collider.name):
							dips += 1
							continue
						hits.get_or_add("%s %s e%d %.1f m%s" % [h.collider.name.rstrip("0123456789"), t.where.snappedf(3.0), t.edge, t.length, " turning" if t.turning else ""], [0])[0] += 1
				for b in range(a + 1, tf.cars.size()):
					var o := tf.cars[b]
					if o.where.distance_squared_to(t.where) < 4.0 and absf(o.where.y - t.where.y) < 2.0:
						pairs.get_or_add("%s" % t.where.snappedf(5.0), [0])[0] += 1
	say(hits.is_empty(), "traffic: %d looks, places where one drives through something %d (long ones in a dip: %d)" % [looks, hits.size(), dips])
	for k in hits.keys().slice(0, 25):
		print("BUMPTEST      ", k, " x", hits[k][0])
	say(pairs.is_empty(), "traffic through traffic: places %d %s" % [pairs.size(), str(pairs.keys().slice(0, 5))])


## a car's body along every lane of every street: is there anything solid in its way?
func _lanes(space: PhysicsDirectSpaceState3D) -> void:
	var net := City.roads
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 0.7, 2.0)
	var n := 0
	var found := {}
	for e in net.edges.size():
		var ed := net.edges[e]
		if ed.dead or ed.yard and not OS.get_environment("YARDS"):
			continue
		var by := -INF if net.dips(e) else INF
		for l: float in ed.lanes:
			var s := 1.0
			var lev := by
			while s < ed.length - 1.0:
				var a := net.at3(e, s - 1.0, l)
				var b := net.at3(e, s + 1.0, l)
				a.y = City.hy(a.x, a.z, lev)
				lev = a.y + 0.4
				b.y = City.hy(b.x, b.z, lev)
				s += 2.0
				n += 1
				var f := (b - a).normalized()
				if f.length() < 0.5:
					continue
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = box
				var sd := Vector3.UP.cross(f).normalized()
				q.transform = Transform3D(Basis(sd, f.cross(sd), f), (a + b) * 0.5 + Vector3.UP * 1.0)
				q.collision_mask = 1
				for h in space.intersect_shape(q, 4):
					if h.collider is StaticBody3D and not h.collider is AnimatableBody3D:
						if OS.get_environment("LANES") == "all":
							var c := space.collide_shape(q, 2)
							print("BUMPTEST      > e%d lane %.2f s %.0f " % [e, l, s], q.transform.origin.snappedf(0.1), " ", h.collider.name, " touches ", c[1].snappedf(0.1) if c.size() > 1 else c)
						found.get_or_add("e%d %s/%s" % [e, h.collider.get_parent().name, h.collider.name.rstrip("0123456789")], [0, (a + b) * 0.5, l, absf(b.y - a.y)])[0] += 1
	say(found.is_empty(), "lanes: %d places of a car looked at, something solid in %d streets" % [n, found.size()])
	var k := found.keys()
	k.sort_custom(func(x, y): return found[x][0] > found[y][0])
	for x: String in k.slice(0, 400):
		print("BUMPTEST      ", x, " x", found[x][0], " at ", (found[x][1] as Vector3).snappedf(0.1), " lane ", found[x][2])


## RIDE=1: 144 km/h through the quarters for a minute and a half, along their streets. Is there ground below all the way, and how long does a
## picture take when new squares come? (run with nothing else on the computer, or the times say nothing)
func _ride(tree: SceneTree) -> void:
	var net := City.roads
	var e := -1
	for i in net.edges.size():
		var ed := net.edges[i]
		if not ed.dead and ed.width > 9.0 and ed.length > 60.0 and ed.pts[0].x > 1500.0 and Quarters.here(ed.pts[0].x, ed.pts[0].y):
			e = i
			break
	var s := 0.0
	var been := {}
	var ms: Array = []
	var air := 0
	var gone := 0.0
	main.hero.set_physics_process(false)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var g := net.at3(e, 0.0, net.edges[e].lanes[0])
	g.y = City.walk_y(g.x, g.z)
	main.hero.global_position = g + Vector3.UP * 0.1
	for i in 120:
		await tree.process_frame
	var t := Time.get_ticks_usec()
	var clock := t
	while Time.get_ticks_usec() - clock < 90000000:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - t) / 1e6
		t = now
		ms.append(dt * 1000.0)
		s += 40.0 * minf(dt, 0.1)
		gone += 40.0 * minf(dt, 0.1)
		while s > net.edges[e].length:
			s -= net.edges[e].length
			been[e] = int(been.get(e, 0)) + 1
			var best := -1
			for o: Array in net.edges[e].next:
				var q := net.edges[o[0]]
				if q.dead or o[0] == net.edges[e].rev:
					continue
				if best < 0 or int(been.get(o[0], 0)) * 10.0 - q.width < int(been.get(best, 0)) * 10.0 - net.edges[best].width:
					best = o[0]
			e = best if best >= 0 else net.edges[e].rev
			if e < 0:
				break
		if e < 0:
			break
		g = net.at3(e, s, net.edges[e].lanes[0])
		g.y = City.walk_y(g.x, g.z)
		main.hero.global_position = g + Vector3.UP * 0.1
		if ms.size() % 20 == 0:
			var r := PhysicsRayQueryParameters3D.create(g + Vector3.UP * 2.0, g - Vector3.UP * 3.0, 1)
			r.hit_back_faces = true
			if space.intersect_ray(r).is_empty():
				air += 1
				if air < 8:
					print("BUMPTEST    no ground at ", g.snappedf(0.1), " street ", e, " here ", Quarters.here(g.x, g.z), " walk ", City.walk_y(g.x, g.z))
	ms.sort()
	var n := ms.size()
	print("BUMPTEST ride: %d m, %d pictures; half of them under %.1f ms, 99 of 100 under %.1f ms, the longest %.0f ms; over 50 ms: %d" % [gone, n, ms[n / 2], ms[int(n * 0.99)], ms[-1],
		ms.filter(func(x: float) -> bool: return x > 50.0).size()])
	say(air == 0, "ride: ground below all the way (%d places without)" % air)


## a car's body round every corner the traffic may take (the very curve of TrafficCar, from every lane into every lane)
## all lanes of the rest of the city, hundred metres by hundred metres, with everything there as hard as it is for somebody who drives there
func _outer(space: PhysicsDirectSpaceState3D, tree: SceneTree) -> void:
	var net := City.roads
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.7, 2.0)
	var at := {}
	for e in net.edges.size():
		var ed := net.edges[e]
		if ed.dead:
			continue
		for l: float in ed.lanes:
			var s := 1.0
			while s < ed.length - 1.0:
				var g := net.at3(e, s, l)
				if Quarters.here(g.x, g.z):
					at.get_or_add(Vector2i(floori(g.x / 100.0), floori(g.z / 100.0)), []).append([e, s, l])
				s += 2.0
	var n := 0
	var shut := {}
	var steep := {}
	for c: Vector2i in at:
		main.city.quarters.follow(Vector2(c) * 100.0 + Vector2(50, 50), true)
		await tree.physics_frame
		await tree.physics_frame
		for q: Array in at[c]:
			n += 1
			var a := net.at3(q[0], q[1] - 1.0, q[2])
			var b := net.at3(q[0], q[1] + 1.0, q[2])
			a.y = City.hy(a.x, a.z)
			b.y = City.hy(b.x, b.z)
			var f := (b - a).normalized()
			if f.length() < 0.5:
				continue
			var o := PhysicsShapeQueryParameters3D.new()
			o.shape = box
			var sd := Vector3.UP.cross(f).normalized()
			o.transform = Transform3D(Basis(sd, f.cross(sd), f), (a + b) * 0.5 + Vector3.UP * 1.0)
			o.collision_mask = 1
			for h in space.intersect_shape(o, 4):
				if h.collider is StaticBody3D and not h.collider is AnimatableBody3D and h.collider.name != &"Floor":      # (how steep it is, is looked at below)
					var k := "e%d %s/%s" % [q[0], h.collider.get_parent().name, String(h.collider.name).rstrip("0123456789")]
					shut.get_or_add(k, [0, (a + b) * 0.5, q[2]])[0] += 1
			if absf(f.y) > 0.3:
				steep.get_or_add(q[0], [0, (a + b) * 0.5, f.y])[0] += 1
	say(shut.is_empty(), "the rest of the city: %d places of a car looked at, something solid in %d streets, steeper than 30%% %d" % [n, shut.size(), steep.size()])
	for k: String in shut:
		print("BUMPTEST      ", k, " x", shut[k][0], " at ", (shut[k][1] as Vector3).snappedf(0.1), " lane ", snappedf(shut[k][2], 0.01))
	for k: int in steep:
		print("BUMPTEST      steep e", k, " x", steep[k][0], " at ", (steep[k][1] as Vector3).snappedf(0.1), " ", snappedf(steep[k][2], 0.01))


## every street that leaves what is built street by street for the rest of the city: can a car go on there, is the ground one?
func _cross(space: PhysicsDirectSpaceState3D, tree: SceneTree) -> void:
	var net := City.roads
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 0.7, 2.0)
	var n := 0
	var shut := 0
	var steps := 0
	var holes := 0
	for e in net.edges.size():
		var ed := net.edges[e]
		if ed.dead or ed.length < 4.0:
			continue
		var was := 0
		var s := 0.0
		while s <= ed.length:
			var g := net.at3(e, s)
			var now := 1 if City.inside(g.x, g.z) else 2 if Quarters.here(g.x, g.z) else 0
			if was + now == 3 and was != now:
				n += 1
				for w in 6:
					main.city.quarters.follow(Vector2(g.x, g.z), true)
					await tree.physics_frame
				await tree.physics_frame
				await tree.physics_frame
				for l: float in ed.lanes:
					var t := maxf(1.0, s - 40.0)
					while t < minf(ed.length - 1.0, s + 40.0):
						var a := net.at3(e, t - 1.0, l)
						var b := net.at3(e, t + 1.0, l)
						var m := (a + b) * 0.5
						var want := City.hy(m.x, m.z)
						var r := PhysicsRayQueryParameters3D.create(Vector3(m.x, want + 2.2, m.z), Vector3(m.x, want - 3.0, m.z), 1)
						var h := space.intersect_ray(r)
						var at := "e%d lane %.1f (%.1f, %.1f)" % [e, l, m.x, m.z]
						if h.is_empty():
							holes += 1
							r.from.y = want + 60.0
							r.to.y = want - 60.0
							var far := space.intersect_ray(r)
							print("BUMPTEST      no ground ", at, " should be ", snappedf(want, 0.1), " is ", snappedf(far.position.y, 0.1) if far else NAN, " ", far.collider.name if far else &"", " in the sheet " if City.north(m.x, m.z) else " ", "quarter ", Quarters.here(m.x, m.z), " ", snappedf(Quarters.height(m.x, m.z), 0.1))
						else:
							var y: float = h.position.y
							var f := (b - a)
							f.y = 0.0
							f = f.normalized()
							var q := PhysicsShapeQueryParameters3D.new()
							q.shape = box
							q.transform = Transform3D(Basis(Vector3.UP.cross(f).normalized(), Vector3.UP, f), Vector3(m.x, maxf(y, want) + 1.05, m.z))
							q.collision_mask = 1
							for hit in space.intersect_shape(q, 4):
								if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D and hit.collider.name != &"Floor":
									shut += 1
									print("BUMPTEST      something solid ", at, " ", hit.collider.name, " of ", hit.collider.get_parent().name)
						t += 2.0
					# the seam itself, a hand's breadth at a time
					var last := INF
					t = maxf(0.0, s - 3.0)
					while t < minf(ed.length, s + 3.0):
						var m := net.at3(e, t, l)
						var want := City.hy(m.x, m.z)
						var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(m.x, want + 2.2, m.z), Vector3(m.x, want - 3.0, m.z), 1))
						var y: float = h.position.y if h else INF
						if y < INF and last < INF and absf(y - last) > 0.13:
							steps += 1
							print("BUMPTEST      a step of %.2f m e%d lane %.1f (%.1f, %.1f) " % [y - last, e, l, m.x, m.z], h.collider.name)
						last = y
						t += 0.2
			if now:
				was = now
			s += 1.0
	say(n > 20 and shut == 0 and steps == 0 and holes == 0, "streets that go on into the rest of the city: %d; solid in the way %d, steps %d, holes %d" % [n, shut, steps, holes])


func _turns(space: PhysicsDirectSpaceState3D) -> void:
	var net := City.roads
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.7, 4.2)
	var n := 0
	var bad := {}
	for i in net.edges.size():
		var e := net.edges[i]
		if e.dead or e.yard:
			continue
		for o: Array in e.next:
			var q := net.edges[o[0]]
			if q.dead or q.yard:
				continue
			var ang: float = o[1]
			for l in e.lanes.size():
				if absf(ang) >= 0.5 and l != (e.lanes.size() - 1 if ang > 0.0 else 0):
					continue
				for nl in q.lanes.size():
					if absf(ang) < 0.5 and absi(nl - maxi(q.lanes.size() - (e.lanes.size() - l), 0)) > 1:
						continue
					var c := TrafficCar.cut(e, q, l, nl, ang)
					var s0 := maxf(e.length - c, 0.5)
					var s1 := minf(c, q.length * 0.45)
					# from 5 m before the curve to 5 m after it, a point each half metre; the body lies on its two axles
					var raw := PackedVector2Array()
					for k in 10:
						raw.append(net.at(i, maxf(s0 - 5.0 + k * 0.5, 0.0), e.lanes[l]))
					raw.append(net.at(i, s0, e.lanes[l]))
					raw.append_array(TrafficCar.bow(raw[10], net.way(i, s0), net.at(o[0], s1, q.lanes[nl]), net.way(o[0], s1), ang))
					for k in range(1, 11):
						raw.append(net.at(o[0], minf(s1 + k * 0.5, q.length), q.lanes[nl]))
					var way := PackedVector2Array([raw[0]])
					for k in range(1, raw.size()):
						var u := raw[k - 1]
						for w in range(1, maxi(roundi(u.distance_to(raw[k]) * 2.0), 1) + 1):
							way.append(u.lerp(raw[k], float(w) / maxi(roundi(u.distance_to(raw[k]) * 2.0), 1)))
					var lev := -INF if net.dips(i) else INF
					n += 1
					for k in range(0, way.size() - 5, 2):
						var a := Vector3(way[k].x, City.hy(way[k].x, way[k].y, lev), way[k].y)
						lev = a.y + 0.4
						var b := Vector3(way[k + 5].x, City.hy(way[k + 5].x, way[k + 5].y, lev), way[k + 5].y)
						var f := b - a
						if f.length() < 1.0 or absf(f.y) > f.length() * 0.5:
							continue
						f = f.normalized()
						var p := PhysicsShapeQueryParameters3D.new()
						p.shape = box
						var sd := Vector3.UP.cross(f).normalized()
						p.transform = Transform3D(Basis(sd, f.cross(sd), f), (a + b) * 0.5 + Vector3.UP * 1.0)
						p.collision_mask = 1
						for h in space.intersect_shape(p, 4):
							if h.collider is StaticBody3D and not h.collider is AnimatableBody3D:
								var t := space.collide_shape(p, 2)
								var r: Array = bad.get_or_add("e%d>%d" % [i, o[0]], [{}, _what(h), t[1] if t.size() > 1 else p.transform.origin, ang])
								r[0]["%d%d" % [l, nl]] = 1
	say(bad.is_empty(), "turns: %d corners driven, something solid in %d" % [n, bad.size()])
	for x: String in bad:
		var r: Array = bad[x]
		print("BUMPTEST      %s lanes %s %s at %s angle %.2f" % [x, ",".join(r[0].keys()), r[1], (r[2] as Vector3).snappedf(0.1), r[3]])


## what was touched: whose body and which shape
static func _what(h: Dictionary) -> String:
	var c := h.collider as CollisionObject3D
	var sh := c.shape_owner_get_shape(c.shape_find_owner(h.shape), 0)
	var n := String(c.name).rstrip("0123456789")
	if sh is BoxShape3D:
		return "%s/%s box %s" % [c.get_parent().name, n, sh.size.snappedf(0.01)]
	return "%s/%s %s" % [c.get_parent().name, n, "post %.2f" % sh.radius if sh is CylinderShape3D else sh.get_class()]
