class_name Buses
extends Node3D
## City buses: long white-and-green city buses drive the streets with the other traffic, pull in to the kerb at a
## bus shelter, open their doors, let people off and take on the people waiting there, close the doors and pull
## back out. People stand waiting at the shelters near the player. Built from simple shapes (no model file), with
## no lights of their own (glowing materials only), so the built-in graphics cost stays where it was.

const PULL := 4.85         ## how far the bus moves out of its lane to stand at the kerb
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
		var sc := load("res://assets/%s/%s.glb" % ["people_sd" if is_light else "people", n]) as PackedScene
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
	var L := 6.08
	var W := 1.92
	const H := 2.6
	const MODEL := "mercedes_sprinter_2006"
	var _door: MeshInstance3D = null      ## the sliding door picture on the kerb side
	var _door_base := Vector3.ZERO
	var _door_off := Vector3.ZERO           ## its full slide, in its own parent's frame
	var _door_out := Vector3.ZERO
	var _doorway: MeshInstance3D = null

	## a real van body (the OpenX Sprinter), fitted out as a city route minibus: glass all round,
	## a sliding kerb-side door, the green city stripe, a lit route board behind the windscreen
	func build(route: Array) -> void:
		set_meta("bus", true)
		model_id = MODEL
		paint = Color(0.93, 0.94, 0.93)
		var sc := load("res://assets/vehicles/" + MODEL + ".glb") as PackedScene
		var m := sc.instantiate() as Node3D
		_setup(m)
		cruise = randf_range(8.5, 10.0)
		L = length
		W = 1.92
		var body := m.find_child("Body", true, false) as MeshInstance3D
		var key := MODEL + "|bus"
		var dy := m.position.y
		# side windows (left flank: picture runs front to back; right flank: back to front)
		for sd in [1.0, -1.0]:
			var n := Vector3(-sd, 0, 0)
			var u := n.cross(Vector3.UP).normalized()
			var nm := "bus_win_l" if sd > 0.0 else "bus_win_r"
			Livery.project(self, m, key + nm, nm, Vector3(sd * 0.97, 1.69 + dy, -1.11), u, Vector3.UP, n,
				Vector3(3.34, 0.78, 0.6), _paint)
			_glassy(body, nm)
			var st := "bus_stripe_l" if sd > 0.0 else "bus_stripe_r"
			Livery.project(self, m, key + st, st, Vector3(sd * 0.97, 0.9 + dy, -0.685), u, Vector3.UP, n,
				Vector3(4.27, 0.6, 0.6), _paint)
		# the back doors' windows
		Livery.project(self, m, key + "bus_rear", "bus_rear", Vector3(0, 1.68 + dy, -2.9), Vector3(-1, 0, 0), Vector3.UP,
			Vector3(0, 0, 1), Vector3(1.72, 0.76, 0.5), _paint)
		_glassy(body, "bus_rear")
		# the sliding door and the dark doorway behind it
		var dn := Vector3(1, 0, 0)
		var du := dn.cross(Vector3.UP).normalized()
		var dc := Vector3(-0.97, 1.215 + dy, -0.04)
		Livery.project(self, m, key + "bus_doorway", "bus_doorway", dc, du, Vector3.UP, dn, Vector3(1.2, 1.77, 0.6), _paint)
		Livery.project(self, m, key + "bus_door", "bus_door", dc, du, Vector3.UP, dn, Vector3(1.2, 1.77, 0.6), _paint)
		_doorway = _decal(body, "bus_doorway")
		_door = _decal(body, "bus_door")
		if _door:
			var dm := (Livery.mat("bus_door").duplicate() as StandardMaterial3D)
			dm.metallic = 0.45
			dm.roughness = 0.24
			dm.clearcoat_enabled = true
			dm.clearcoat = 0.8
			_door.material_override = dm
			var rel := Car._rel_xform(body, self).basis.inverse()
			_door_base = _door.position
			_door_off = rel * Vector3(0, 0, -1.06)
			_door_out = rel * Vector3(-0.075, 0, 0)
			_door.position = _door_base + rel * Vector3(-0.003, 0, 0)
		if _doorway:
			_doorway.visible = false
		Livery.plates(self, m, MODEL)
		# a lit route board behind the top of the windscreen, the number on the back doors and on both flanks
		var board := _mat(Color(0.03, 0.03, 0.03), 0.6, 0.0)
		_box(Vector3(1.3, 0.2, 0.03), Vector3(0, 1.92 + dy, 1.44), board)
		var sign_f := _text("%s  %s" % [route[0], route[1]], Vector3(0, 1.92 + dy, 1.46), 0.0, 30, Color(1.0, 0.62, 0.12))
		sign_f.modulate = Color(1.0, 0.62, 0.12)
		var card := _mat(Color(0.97, 0.97, 0.95), 0.6, 0.0)
		_box(Vector3(0.42, 0.3, 0.01), Vector3(0.42, 1.72 + dy, -2.875), card)
		var bn := _text(route[0], Vector3(0.42, 1.72 + dy, -2.882), PI, 60, Color(0.05, 0.05, 0.05))
		bn.modulate = Color(0.05, 0.05, 0.05)
		for sd in [1.0, -1.0]:
			var z := -2.35
			_box(Vector3(0.01, 0.3, 0.42), Vector3(sd * 0.978, 1.72 + dy, z), card)
			var sn := _text(route[0], Vector3(sd * 0.985, 1.72 + dy, z), sd * PI / 2.0, 60, Color(0.05, 0.05, 0.05))
			sn.modulate = Color(0.05, 0.05, 0.05)

	func _paint(mat_name: String) -> bool:
		return mat_name == "Body" or mat_name == "Body_Alt"

	## the picture just projected onto this mesh under that name
	func _decal(body: MeshInstance3D, nm: String) -> MeshInstance3D:
		if body == null:
			return null
		var want := Livery.mat(nm)
		for ch in body.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override == want:
				return ch
		return null

	## window pictures get a glass finish: sharp sky reflections, no metal
	func _glassy(body: MeshInstance3D, nm: String) -> void:
		var gm: StandardMaterial3D = Livery.mat(nm).duplicate() as StandardMaterial3D
		gm.roughness = 0.04
		gm.metallic = 0.0
		gm.metallic_specular = 0.9
		if body == null:
			return
		for ch in body.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override == Livery.mat(nm):
				(ch as MeshInstance3D).material_override = gm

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
		if _door:
			# out first, then back along the flank
			var o := clampf(_door_t * 3.0, 0.0, 1.0)
			var sl := clampf((_door_t - 0.25) / 0.75, 0.0, 1.0)
			_door.position = _door_base + _door_out * o + _door_off * sl + _door_out * 0.04 * (1.0 - o)
		if _doorway:
			_doorway.visible = _door_t > 0.02
		return super.tick(dt, light)

	func _apply(pos: Vector3, fwd: Vector3) -> void:
		var o := Vector3(0, 0, dir) if axis == 0 else Vector3(-dir, 0, 0)
		var f := fwd
		if not turning and speed > 0.3:
			f = (fwd * speed + o * _lat_v).normalized()
		super._apply(pos + o * _lat, f)

	## where a person steps in or out: just outside a door on the kerb side
	func door_pos(front: bool) -> Vector3:
		return global_transform * Vector3(-W * 0.5 - 0.55, 0.0, 0.15 if front else -0.25)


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
