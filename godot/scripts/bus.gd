class_name Buses
extends Node3D
## City buses: long white-and-green city buses drive the streets with the other traffic, pull in to the kerb at a
## bus shelter, open their doors, let people off and take on the people waiting there, close the doors and pull
## back out. People stand waiting at the shelters near the player. Built from simple shapes (no model file), with
## no lights of their own (glowing materials only), so the built-in graphics cost stays where it was.

const PULL := 4.6          ## how far the bus moves out of its lane to stand at the kerb
const SCENES := ["rb_f05", "rb_m03", "rb_f06", "rb_m15", "rb_m10", "rb_f02"]

var traffic: Traffic
var buses: Array = []
var riders: Array = []
var stops: Array = []      ## {a, ln, d, s, xf, key}
var by_road := {}          ## "a:ln:d" -> stops on that side of that road, by s
var _people: Array = []
var _rng := RandomNumberGenerator.new()
var _scan := 0.0


func setup(tr: Traffic, bus_stops: Array, is_light: bool) -> void:
	traffic = tr
	_rng.randomize()
	for xf in bus_stops:
		var st := _stop_record(xf)
		if not st.is_empty():
			stops.append(st)
			if not by_road.has(st.key):
				by_road[st.key] = []
			by_road[st.key].append(st)
	for k in by_road:
		(by_road[k] as Array).sort_custom(func(a, b): return a.s < b.s)
	for n in SCENES:
		var sc := load("res://assets/people_sd/" + n + ".glb") as PackedScene
		if sc:
			_people.append(sc)
	var routes := [["12", "MARKAZ"], ["7", "QIROL BOZOR"], ["21", "TOG' YO'LI"]]
	for k in (1 if is_light else 2):
		var b := Bus.new()
		b.mgr = self
		b.build(routes[k % routes.size()])
		traffic.add_child(b)
		b.global_position = Traffic.AWAY + Vector3(-60.0 - k * 20.0, 0, 0)
		b.where = b.global_position
		b.visible = false
		b.cool = 1.0 + k * 8.0
		buses.append(b)
	if not _people.is_empty():
		for k in (4 if is_light else 7):
			var r := Rider.new()
			add_child(r)
			r.setup(_people[k % _people.size()])
			riders.append(r)


## which road, side and place along it a shelter stands at; {} when it is not by a city road
func _stop_record(xf: Transform3D) -> Dictionary:
	var nrm := Vector3(xf.basis.z.x, 0, xf.basis.z.z).normalized()
	var kerb := xf.origin + nrm * 2.4
	var centre := kerb + nrm * City.RH
	var a := 0 if absf(nrm.z) > absf(nrm.x) else 1
	var c := centre.z if a == 0 else centre.x
	var ln := roundi((c - City.ORG) / City.PITCH)
	if ln < 0 or ln > City.NB or absf(City.gl(ln) - c) > 1.0:
		return {}
	var d := 0
	if a == 0:
		d = 1 if kerb.z > City.gl(ln) else -1
	else:
		d = -1 if kerb.x > City.gl(ln) else 1
	var s := kerb.x if a == 0 else kerb.z
	return {"a": a, "ln": ln, "d": d, "s": s, "xf": xf, "key": "%d:%d:%d" % [a, ln, d]}


## the next shelter ahead of a bus on the road it is on (not the one it just left)
func next_stop(b: Bus) -> Dictionary:
	var list: Array = by_road.get("%d:%d:%d" % [b.axis, b.line, b.dir], [])
	var best := {}
	var bd := 1e9
	for st in list:
		if st == b.served:
			continue
		var dd: float = b.dir * (float(st.s) - b.s)
		if dd > 2.0 and dd < bd:
			bd = dd
			best = st
	return best


## called every frame right after Traffic.step
func step(dt: float, focus: Vector3, look: Vector3) -> void:
	for b in buses:
		var bus: Bus = b
		if traffic._car_pool.has(bus):
			# the traffic sent it away (too far from the player): it comes back later near a shelter
			traffic._car_pool.erase(bus)
			bus.active = false
			bus.cool = _rng.randf_range(4.0, 10.0)
		if not bus.active:
			bus.cool -= dt
			if bus.cool <= 0.0 and not _spawn(bus, focus, look):
				bus.cool = 2.0
	_scan -= dt
	if _scan <= 0.0:
		_scan = 1.5
		_place_waiting(focus)
	for r in riders:
		(r as Rider).tick(dt)


## the buses, so they can be drawn once while loading (compiles their shaders up front)
func pooled() -> Array:
	return buses.duplicate()


## put a bus on the road some way before a shelter that is not too near and not right in front of the player
func _spawn(bus: Bus, focus: Vector3, look: Vector3) -> bool:
	if stops.is_empty():
		return false
	for attempt in 16:
		var st: Dictionary = stops[_rng.randi() % stops.size()]
		var back := _rng.randf_range(30.0, 44.0)
		var along: float = float(st.s) - st.d * back
		# stay inside the block (the start of the block side is City.RH past the crossing)
		var seg := int(floor((along - City.ORG) / City.PITCH))
		var lo := City.gl(seg) + City.RH + 7.0
		var hi := City.gl(seg + 1) - City.RH - 7.0
		if along < lo or along > hi:
			continue
		var pos := TrafficCar.lane_pos(st.a, st.ln, st.d, along)
		var rel := pos - Vector3(focus.x, 0, focus.z)
		var dist := rel.length()
		if dist < 75.0 or dist > 220.0 or (dist < 150.0 and rel.dot(look) > 0.0):
			continue
		var clear := true
		for o in traffic.cars:
			if (o as TrafficCar).where.distance_to(pos) < 20.0:
				clear = false
				break
		if not clear:
			continue
		spawn_at(bus, st, back)
		return true
	return false


func spawn_at(bus: Bus, st: Dictionary, back: float) -> void:
	if traffic.cars.has(bus):
		traffic.cars.erase(bus)
	traffic._car_pool.erase(bus)
	bus.visible = true
	bus.active = true
	bus.served = {}
	bus.cur = {}
	bus.dwell = 0.0
	bus._pull = 0.0
	bus._lat = 0.0
	bus._lat_v = 0.0
	bus._door_t = 0.0
	bus._opened = false
	bus.place(st.a, st.ln, st.d, float(st.s) - st.d * back)
	traffic.cars.append(bus)


# ---------------------------------------------------------------- people at the shelters
## the free riders stand at the shelters nearest the player (and at the one a nearby bus is heading for)
func _place_waiting(focus: Vector3) -> void:
	if riders.is_empty():
		return
	var near: Array = []
	for st in stops:
		var p: Vector3 = (st.xf as Transform3D).origin
		var d := Vector2(p.x - focus.x, p.z - focus.z).length()
		if d < 110.0:
			near.append([d, st])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var want: Array = []
	for b in buses:
		var bus: Bus = b
		if bus.active and not bus.cur.is_empty() and not want.has(bus.cur):
			want.append(bus.cur)
	for n in near:
		if want.size() >= 3:
			break
		if not want.has(n[1]):
			want.append(n[1])
	# riders at a shelter no longer wanted go away (only when out of sight of the player)
	var at := {}
	for r in riders:
		var rd: Rider = r
		if rd.state == "wait":
			if not want.has(rd.stop) and rd.global_position.distance_to(focus) > 60.0:
				rd.hide_away()
			else:
				at[rd.stop.key + str(rd.stop.s)] = int(at.get(rd.stop.key + str(rd.stop.s), 0)) + 1
	for st in want:
		var id: String = st.key + str(st.s)
		var have: int = at.get(id, 0)
		var goal := 1 + int(absf(float(st.s)) * 7.0) % 2 + (1 if _close_bus(st) else 0)
		while have < goal:
			var r := _free_rider(focus)
			if r == null:
				return
			var xf: Transform3D = st.xf
			# not where the player is looking from close by: a person popping up in view looks wrong
			if xf.origin.distance_to(focus) < 25.0:
				break
			r.wait_at(st, have)
			have += 1
			at[id] = have


func _close_bus(st: Dictionary) -> bool:
	for b in buses:
		if (b as Bus).cur == st:
			return true
	return false


func _free_rider(focus: Vector3) -> Rider:
	for r in riders:
		var rd: Rider = r
		if rd.state == "idle":
			return rd
	return null


var opened_n := 0     ## how many times a bus has opened its doors at a shelter (tests read it)
var boarded_n := 0


## a bus has stopped with its doors open at a shelter: some people get off, the people waiting get on
func doors_open(bus: Bus, st: Dictionary) -> void:
	opened_n += 1
	var out_n := _rng.randi() % 3
	for r in riders:
		var rd: Rider = r
		if rd.state == "wait" and rd.stop == st:
			rd.board(bus)
	for r in riders:
		if out_n <= 0:
			break
		var rd: Rider = r
		if rd.state == "idle":
			rd.alight(bus, st)
			out_n -= 1


# ================================================================ the bus
class Bus extends TrafficCar:
	var mgr: Buses
	var active := false
	var cool := 0.0
	var cur := {}           ## the shelter it is heading for
	var served := {}        ## the one it just left
	var dwell := 0.0
	var _pull := 0.0
	var _lat := 0.0
	var _lat_v := 0.0
	var _door_t := 0.0
	var _opened := false
	var _leaves: Array = []     ## [node, closed z, open direction]
	const L := 11.6
	const W := 2.5
	const H := 3.05

	func build(route: Array) -> void:
		sync_to_physics = true
		model_id = "city_bus"
		set_meta("bus", true)
		length = L
		half_width = W * 0.5
		cruise = randf_range(8.5, 10.0)
		var white := _mat(Color(0.93, 0.94, 0.93), 0.35, 0.25)
		var green := _mat(Color(0.07, 0.5, 0.29), 0.3, 0.2)
		var glass := _mat(Color(0.05, 0.07, 0.09), 0.05, 0.6)
		var dark := _mat(Color(0.09, 0.09, 0.1), 0.6, 0.0)
		var tyre := _mat(Color(0.05, 0.05, 0.05), 0.9, 0.0)
		var rim := _mat(Color(0.72, 0.73, 0.75), 0.3, 0.8)
		var head := _mat(Color(1.0, 0.97, 0.88), 0.2, 0.0)
		head.emission_enabled = true
		head.emission = Color(1.0, 0.95, 0.82)
		head.emission_energy_multiplier = 1.5
		var tail := _mat(Color(0.55, 0.02, 0.02), 0.3, 0.0)
		tail.emission_enabled = true
		tail.emission = Color(1.0, 0.05, 0.03)
		tail.emission_energy_multiplier = 0.4
		set_meta("brake_mat", tail)
		var led := _mat(Color(0.02, 0.02, 0.02), 0.5, 0.0)
		var hl := L * 0.5
		# body: white lower half and roof, a dark glass band all round, a green stripe under the windows
		_box(Vector3(W, 2.73, L), Vector3(0, 0.32 + 1.365, 0), white)
		_box(Vector3(W - 0.2, 0.16, L - 0.6), Vector3(0, 3.13, 0), white)
		_box(Vector3(1.6, 0.3, 2.4), Vector3(0, 3.33, -1.8), _mat(Color(0.82, 0.83, 0.84), 0.5, 0.2))
		_box(Vector3(W + 0.02, 0.2, L - 0.3), Vector3(0, 1.12, 0), green)
		_box(Vector3(W + 0.02, 0.32, L + 0.02), Vector3(0, 0.48, 0), _mat(Color(0.25, 0.27, 0.28), 0.7, 0.1))
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.03, 1.32, L - 1.4), Vector3(sx * (W * 0.5 + 0.005), 1.92, -0.25), glass)
			for z in range(-4, 5):
				_box(Vector3(0.04, 1.32, 0.07), Vector3(sx * (W * 0.5 + 0.012), 1.92, z * 1.22 - 0.25), dark)
		# front: a big windscreen, the route sign above it, lamps, the bumper
		_box(Vector3(W - 0.14, 1.75, 0.03), Vector3(0, 1.95, hl + 0.005), glass)
		_box(Vector3(W - 0.3, 0.3, 0.04), Vector3(0, 2.92, hl + 0.01), led)
		_box(Vector3(W + 0.06, 0.3, 0.12), Vector3(0, 0.42, hl + 0.04), dark)
		_box(Vector3(W - 0.2, 0.12, 0.03), Vector3(0, 1.0, hl + 0.01), green)
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.34, 0.16, 0.04), Vector3(sx * 0.92, 0.78, hl + 0.01), head)
			_box(Vector3(0.06, 0.06, 0.5), Vector3(sx * (W * 0.5 + 0.22), 2.45, hl - 0.15), dark)
			_box(Vector3(0.05, 0.42, 0.24), Vector3(sx * (W * 0.5 + 0.45), 2.2, hl + 0.06), dark)
		# back: a small window, the route number, tail lights
		_box(Vector3(W - 0.5, 0.8, 0.03), Vector3(0, 2.15, -hl - 0.005), glass)
		_box(Vector3(W + 0.06, 0.3, 0.12), Vector3(0, 0.42, -hl - 0.04), dark)
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.18, 0.55, 0.04), Vector3(sx * 1.08, 1.1, -hl - 0.01), tail)
		var sign_f := _text("%s  %s" % [route[0], route[1]], Vector3(0, 2.92, hl + 0.04), 0.0, 40, Color(1.0, 0.62, 0.12))
		sign_f.modulate = Color(1.0, 0.62, 0.12)
		_text(route[0], Vector3(0, 2.75, -hl - 0.03), PI, 64, Color(1.0, 0.62, 0.12))
		for sx in [-1.0, 1.0]:
			_text("QIROL SHAHAR  ·  AVTOBUS", Vector3(sx * (W * 0.5 + 0.03), 0.8, -0.6), sx * PI / 2.0, 46, Color(0.07, 0.42, 0.25))
			_text(route[0], Vector3(sx * (W * 0.5 + 0.04), 2.75, hl - 1.2), sx * PI / 2.0, 72, Color(1.0, 0.62, 0.12))
		# doors on the kerb side (the right, -x): one in front of the front wheels, one in the middle
		for dz in [hl - 1.05, -0.9]:
			_box(Vector3(0.05, 2.25, 1.32), Vector3(-W * 0.5 - 0.01, 1.47, dz), dark)
			for side in [-1.0, 1.0]:
				var leaf := Node3D.new()
				add_child(leaf)
				leaf.position = Vector3(-W * 0.5 - 0.035, 1.47, dz + side * 0.31)
				_box(Vector3(0.04, 2.18, 0.6), Vector3.ZERO, white, leaf)
				_box(Vector3(0.045, 1.7, 0.42), Vector3(0, 0.12, 0), glass, leaf)
				_leaves.append([leaf, leaf.position.z, side])
		# wheels: two axles, each wheel turning about its own axle
		for wz in [hl - 2.65, -hl + 3.0]:
			for sx in [-1.0, 1.0]:
				_box(Vector3(0.06, 0.62, 1.22), Vector3(sx * (W * 0.5 + 0.005), 0.55, wz), dark)
				var wn := Node3D.new()
				wn.name = "W_%d" % _wheels.size()
				add_child(wn)
				wn.position = Vector3(sx * (W * 0.5 - 0.18), 0.5, wz)
				wn.rotation.y = -PI / 2.0
				var t := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = 0.5
				cy.bottom_radius = 0.5
				cy.height = 0.3
				cy.radial_segments = 16
				t.mesh = cy
				t.material_override = tyre
				t.rotation.x = PI / 2.0
				wn.add_child(t)
				var hub := MeshInstance3D.new()
				var hm := CylinderMesh.new()
				hm.top_radius = 0.3
				hm.bottom_radius = 0.3
				hm.height = 0.32
				hm.radial_segments = 8
				hub.mesh = hm
				hub.material_override = rim
				hub.rotation.x = PI / 2.0
				wn.add_child(hub)
				_wheels.append(wn)
				_range(t)
				_range(hub)
		_wheel_r = 0.5
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(W * 0.98, H * 0.85, L * 0.98)
		cs.shape = sh
		cs.position = Vector3(0, H * 0.5 + 0.1, 0)
		add_child(cs)

	func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		return m

	func _box(size: Vector3, at: Vector3, m: Material, parent: Node3D = null) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = m
		mi.position = at
		(parent if parent else self).add_child(mi)
		_range(mi)

	func _range(mi: GeometryInstance3D) -> void:
		mi.visibility_range_end = Car.draw_range
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _text(t: String, at: Vector3, yaw: float, size: int, col: Color) -> Label3D:
		var l := Label3D.new()
		l.text = t
		l.font_size = size
		l.pixel_size = 0.005
		l.modulate = col
		l.outline_size = 0
		l.double_sided = false
		l.position = at
		l.rotation.y = yaw
		l.visibility_range_end = 120.0
		add_child(l)
		return l

	func tick(dt: float, light: String) -> bool:
		var want := 0.0
		if dwell > 0.0:
			dwell -= dt
			gap = 0.0
			if not _opened and _door_t > 0.95:
				_opened = true
				mgr.doors_open(self, cur)
			_door_t = move_toward(_door_t, 1.0 if dwell > 1.3 else 0.0, dt * 1.3)
			want = 1.0
			if dwell <= 0.0:
				served = cur
				cur = {}
				_opened = false
		elif not turning:
			_door_t = move_toward(_door_t, 0.0, dt * 1.3)
			var key := "%d:%d:%d" % [axis, line, dir]
			if cur.is_empty() or cur.key != key:
				cur = mgr.next_stop(self)
			if not cur.is_empty():
				var dd: float = dir * (float(cur.s) - s)
				if dd < -1.5:
					served = cur
					cur = {}
				else:
					gap = minf(gap, maxf(dd, 0.0) * 0.8 + 2.5)
					want = clampf(1.0 - (dd - 3.0) / 38.0, 0.0, 1.0)
					if dd < 0.9 and speed < 0.5:
						dwell = randf_range(6.0, 8.0)
						speed = 0.0
		var rate := maxf(speed, 1.5) / (26.0 if want > _pull else 22.0)
		if turning:
			rate *= 3.0
		_pull = move_toward(_pull, want, dt * rate)
		var e := _pull * _pull * (3.0 - 2.0 * _pull)
		_lat_v = lerpf(_lat_v, (e * PULL - _lat) / maxf(dt, 0.001), 1.0 - exp(-8.0 * dt))
		_lat = e * PULL
		for lf in _leaves:
			var n: Node3D = lf[0]
			n.position.z = float(lf[1]) + float(lf[2]) * 0.5 * _door_t
			n.position.x = -W * 0.5 - 0.035 - 0.1 * clampf(_door_t * 3.0, 0.0, 1.0)
		return super.tick(dt, light)

	func _apply(pos: Vector3, fwd: Vector3) -> void:
		var o := Vector3(0, 0, dir) if axis == 0 else Vector3(-dir, 0, 0)
		var f := fwd
		if not turning and speed > 0.3:
			f = (fwd * speed + o * _lat_v).normalized()
		super._apply(pos + o * _lat, f)

	## where a person steps in or out: just outside a door on the kerb side
	func door_pos(front: bool) -> Vector3:
		return global_transform * Vector3(-W * 0.5 - 0.55, 0.0, (L * 0.5 - 1.05) if front else -0.9)


# ================================================================ a person at a shelter
class Rider extends Node3D:
	var model: Node3D
	var skel: Skeleton3D
	var loco: Loco.Player
	var state := "idle"      ## idle (out of sight), wait, board, alight
	var stop := {}
	var bus: Bus = null
	var yaw := 0.0
	var target := Vector3.ZERO
	var _walk := 0.0
	var _front := true
	var _ext := 0.0

	func setup(scene: PackedScene) -> void:
		model = scene.instantiate() as Node3D
		add_child(model)
		skel = Hero._find_skel(model)
		if skel:
			Hero.fit_rig(model, skel, self)
			if Loco.load_data():
				loco = Loco.Player.new(skel, false, "Walk")
		for mi in Car._meshes(model):
			(mi as GeometryInstance3D).visibility_range_end = 110.0
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hide_away()

	func hide_away() -> void:
		state = "idle"
		visible = false
		stop = {}
		bus = null
		position = Traffic.AWAY + Vector3(randf() * 30.0, 0, 30.0)

	func wait_at(st: Dictionary, k: int) -> void:
		var xf: Transform3D = st.xf
		stop = st
		state = "wait"
		visible = true
		var side := xf.basis.x * (-1.4 + k * 1.1 + randf_range(-0.2, 0.2))
		var p := xf.origin + side + xf.basis.z * randf_range(0.9, 1.5)
		position = City.lift(Vector3(p.x, City.SIDEWALK_H, p.z))
		yaw = atan2(xf.basis.z.x, xf.basis.z.z) + randf_range(-0.5, 0.5)
		model.rotation.y = yaw
		reset_physics_interpolation()

	func board(b: Bus) -> void:
		bus = b
		state = "board"
		_front = true
		_walk = 0.0

	func alight(b: Bus, st: Dictionary) -> void:
		bus = b
		stop = st
		state = "alight"
		visible = true
		var p := b.door_pos(false)
		position = City.lift(Vector3(p.x, City.SIDEWALK_H, p.z))
		var xf: Transform3D = st.xf
		# off the bus, across the pavement, then along it one way or the other
		var along := xf.basis.x * (1.0 if randf() < 0.5 else -1.0)
		target = City.lift(Vector3(position.x, City.SIDEWALK_H, position.z) - xf.basis.z * 1.6 + along * 14.0)
		target.y = position.y
		_ext = 0.6 + randf() * 0.5
		reset_physics_interpolation()

	func tick(dt: float) -> void:
		if state == "idle":
			return
		var v := 0.0
		match state:
			"wait":
				pass
			"board":
				if bus == null or not is_instance_valid(bus) or not bus.active or bus.dwell <= 0.6:
					hide_away()
					return
				var to := bus.door_pos(true)
				var d := Vector3(to.x - position.x, 0, to.z - position.z)
				if d.length() < 0.35:
					(get_parent() as Buses).boarded_n += 1
					hide_away()
					return
				v = 1.25
				position += d.normalized() * minf(v * dt, d.length())
				position.y = City.rise(position) + City.SIDEWALK_H
				yaw = lerp_angle(yaw, atan2(d.x, d.z), 1.0 - exp(-8.0 * dt))
			"alight":
				if _ext > 0.0:
					_ext -= dt
					return
				var d := Vector3(target.x - position.x, 0, target.z - position.z)
				if d.length() < 0.4:
					hide_away()
					return
				v = 1.15
				position += d.normalized() * minf(v * dt, d.length())
				position.y = City.rise(position) + City.SIDEWALK_H
				yaw = lerp_angle(yaw, atan2(d.x, d.z), 1.0 - exp(-7.0 * dt))
		model.rotation.y = yaw
		if loco:
			loco.tick(dt, v, true)
