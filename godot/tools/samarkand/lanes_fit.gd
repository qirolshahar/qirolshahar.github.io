extends SceneTree
## Where do the lanes of a street not fit between its kerbs? Stands at every 3 m of every street, feels how the ground lies across it, and writes
## how far the inner and the outer lane may reach there; lanes_fit.py makes models/samarkand/lanes.json of it (RoadNet squeezes the lanes there).
##   RAWLANES=1 [PART=0/2] godot --headless --path . -s tools/samarkand/lanes_fit.gd -- OUT.json
const STEP := 3.0
const ROOM := 1.12                  ## half a car and a little
const KERB := 0.10                  ## from this on it is a kerb or a strip's edge and no longer just the road's slope

var main: Node


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	_go()


func _go() -> void:
	for i in 120:
		await process_frame
	while main._warming or is_instance_valid(main._boot_cover):
		await process_frame
	var part := OS.get_environment("PART").split("/") if OS.has_environment("PART") else PackedStringArray(["0", "1"])
	var net: RoadNet = main.city.net
	main.traffic.process_mode = Node.PROCESS_MODE_DISABLED
	var sp: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var out := []
	var left := []
	var order := range(net.edges.size()).filter(func(i: int) -> bool: return i % int(part[1]) == int(part[0]))
	# (in squares of 300 m, so that the ground is fetched once)
	order.sort_custom(func(a: int, b: int) -> bool:
		var p: Vector2 = (net.edges[a].pts[0] / 300.0).floor()
		var q: Vector2 = (net.edges[b].pts[0] / 300.0).floor()
		return p.x < q.x or p.x == q.x and (p.y < q.y or p.y == q.y and a < b))
	for e: int in order:
		var ed: RoadNet.Edge = net.edges[e]
		if ed.yard or ed.away or ed.lanes.is_empty() or ed.length < 6.0:
			continue
		var l0: float = ed.lanes[0]
		var l1: float = ed.lanes[-1]
		var any := false
		var knots := []
		var most := 0.0
		var s := 1.5
		while s < ed.length - 1.0:
			var c := net.place(e, s)
			if Vector2(c.x, c.z).distance_to(Vector2(main.hero.global_position.x, main.hero.global_position.z)) > 220.0:
				main.hero.global_position = c + Vector3.UP * 60.0
				main.hero.velocity = Vector3.ZERO
				for k in 12:
					await physics_frame
			# how the ground lies across the street, every quarter of a metre
			var h := PackedFloat32Array()
			var o0 := l0 - 4.0
			var n := int((l1 - l0 + 8.0) * 4.0) + 1
			for k in n:
				var p := net.place(e, s, o0 + k * 0.25)
				var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.4, p - Vector3.UP * 1.6)
				q.exclude = [main.hero.get_rid()]
				var hit := sp.intersect_ray(q)
				h.append(hit.position.y if hit else NAN)
			var cut := [0]
			for k in range(1, n):
				if absf(h[k] - h[k - 1]) > KERB:          # (never true where there is no ground)
					cut.append(k)
				elif k > 1 and k < n - 2 and absf(h[k] - h[k - 1]) > 0.035 and absf(h[k - 1] - h[k - 2]) < 0.015 and absf(h[k + 1] - h[k]) < 0.015:
					cut.append(k)                       # (the edge of a tram's strip)
			cut.append(n)
			# the piece of ground most of the lanes lie on
			var best := -1.0
			var a := 0.0
			var b := 0.0
			for k in cut.size() - 1:
				var u: float = o0 + cut[k] * 0.25
				var v: float = o0 + (cut[k + 1] - 1) * 0.25
				var m := minf(v, l1 + 0.9) - maxf(u, l0 - 0.9)
				if m > best:
					best = m
					a = u
					b = v
			var lo := maxf(l0, minf(a + ROOM, (a + b) * 0.5))
			var hi := minf(l1, maxf(b - ROOM, (a + b) * 0.5))
			knots.append([snappedf(s, 0.1), snappedf(lo - l0, 0.01), snappedf(hi - l1, 0.01)])
			if lo > l0 + 0.15 or hi < l1 - 0.15:
				any = true
				most = maxf(most, maxf(lo - l0, l1 - hi))
				if ed.lanes.size() > 1 and hi - lo < 2.25 * (ed.lanes.size() - 1):
					left.append([e, snappedf(s, 0.1), ed.lanes.size(), snappedf(b - a, 0.01)])
			s += STEP
		if any:
			out.append({"e": e, "x": snappedf(ed.pts[0].x, 0.01), "z": snappedf(ed.pts[0].y, 0.01), "l": snappedf(ed.length, 0.01), "o": Array(ed.lanes), "k": knots})
			print("FIT edge ", e, " rank ", ed.rank, " lanes ", ed.lanes, " most ", snappedf(most, 0.01), " places ", knots.filter(func(k: Array) -> bool: return k[1] > 0.12 or k[2] < -0.12).size(), " of ", knots.size(), " at ", net.place(e, ed.length * 0.5).snapped(Vector3.ONE))
	for t in left:
		print("NARROW edge ", t[0], " s ", t[1], " lanes ", t[2], " ground ", t[3], " m")
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("FIT DONE ", out.size())
	quit()
