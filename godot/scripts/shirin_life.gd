class_name ShirinLife
extends Node3D
## What moves and stands in Shirin's streets (models/shirin/life.json, made by tools/shirin/film/streets.py and things.py):
## its own lanes, crossings with lights and zebras joined to the city's network, so that the city's cars and people go there too;
## further off light copies of both, the trains on the raised line, the wheel, fountains, benches and signs.
const CARS := 120
const PEOPLE := 1700
const HIDE := 165.0                    ## nearer than this the real cars go about, the light ones are not drawn
const PAINT := [Color(0.62, 0.63, 0.64), Color(0.72, 0.72, 0.70), Color(0.72, 0.72, 0.70), Color(0.05, 0.05, 0.055), Color(0.13, 0.14, 0.15), Color(0.30, 0.31, 0.32), Color(0.30, 0.03, 0.03), Color(0.04, 0.09, 0.22), Color(0.70, 0.52, 0.06), Color(0.24, 0.22, 0.18)]
const CLOTH := [Color(0.05, 0.06, 0.09), Color(0.50, 0.48, 0.45), Color(0.32, 0.05, 0.05), Color(0.06, 0.12, 0.26), Color(0.14, 0.16, 0.12), Color(0.46, 0.32, 0.16), Color(0.10, 0.10, 0.10), Color(0.30, 0.34, 0.40), Color(0.52, 0.20, 0.26), Color(0.60, 0.58, 0.52)]

var net: RoadNet
var city: City
var level := 0.0
var _q := {}                           ## [street, lane] -> its cars, the first one first
var _edge := PackedInt32Array()
var _from := PackedInt32Array()        ## the street it comes from while it crosses
var _lane := PackedInt32Array()
var _s := PackedFloat32Array()
var _v := PackedFloat32Array()
var _room := PackedFloat32Array()
var _size := PackedFloat32Array()
var _mm: MultiMesh
var _turn := 0
var _dt := 0.0
var _trains: Array[Node3D] = []
var _wheel: Node3D
var _hub := Vector3.ZERO
var _axis := Vector3.FORWARD
var _line := Vector3.RIGHT
var _time := 0.0


func setup(core: Shirin, c: City, phone: bool) -> void:
	name = "Life"
	top_level = true
	global_transform = Transform3D.IDENTITY   # (it is given places in the world, not in Shirin's own frame)
	city = c
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF    # (all of it moves with the picture, not with the wheels)
	net = c.net
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/shirin/life.json"))
	level = d.level
	var from := net.join(d.net)
	var plain := _plain()
	var poles := {}
	var thin := CylinderShape3D.new()
	thin.radius = 0.14
	thin.height = 3.0
	var lights := Signals.new()
	add_child(lights)
	lights.setup(c, net, func(at: Vector3): c._solid_at(poles, thin, at), from, plain)
	c.signals._mats.append_array(lights._mats)
	_furnish(d.things, plain, poles, thin, phone)
	c._stand(poles, "ShirinPoles")
	_fountains(d.jets)
	_far_cars(int(from[0]), core, 45 if phone else CARS)
	_crowd(d.net.paths, core, 500 if phone else PEOPLE)
	_line = Vector3(d.line[0], 0, d.line[1])
	_hub = Vector3(d.wheel[0], d.wheel[1], d.wheel[2])
	_axis = Vector3(d.wheel[3], 0, d.wheel[4]).cross(Vector3.UP).normalized()
	for mi in core.get_children():
		if String(mi.name).begins_with("train"):
			_trains.append(mi)
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		elif String(mi.name).begins_with("wheel"):
			_wheel = mi
			mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## the light benches and signs stand in: open sky, sun, a little of the lamps
func _plain() -> ShaderMaterial:
	var a := Image.create(1, 1, false, Image.FORMAT_RGB8)
	a.fill(Color(0.92, 0.92, 0.92))
	var b := Image.create(1, 1, false, Image.FORMAT_RGB8)
	b.fill(Color(0.66, 0.42, 0.0))
	return city._mat("prop", {"sun_map": ImageTexture.create_from_image(a), "amb_map": ImageTexture.create_from_image(b), "signs": city._tex("signs"),
		"goods": city._tex("goods"), "area": Vector4(0, 0, 1, 1)})


func _furnish(a: Array, mat: ShaderMaterial, poles: Dictionary, thin: Shape3D, phone: bool) -> void:
	var shapes: Dictionary = city._res("props").shapes
	var by := {}
	var held := {}
	for t: Array in a:
		var k := [t[0], floori(t[1] / 120.0), floori(t[2] / 120.0)]
		if not by.has(k):
			by[k] = PackedFloat32Array()
		var o := Vector3((k[1] + 0.5) * 120.0, 0, (k[2] + 0.5) * 120.0)
		var c := cos(float(t[3])) * float(t[4])
		var s := sin(float(t[3])) * float(t[4])
		var y := level + 0.14
		(by[k] as PackedFloat32Array).append_array([c, 0.0, -s, t[1] - o.x, 0.0, t[4], 0.0, y, s, 0.0, c, t[2] - o.z, 1.0, 1.0, 1.0, 1.0, y, -1.0, 0.0, fposmod(t[1] * 7.3 + t[2], 1.0)])
		var th := city.hard(poles, t[0], Vector3(t[1], y, t[2]), float(t[3]), float(t[4]))
		if th:
			held.get_or_add(k, []).append([th, by[k].size() / 20 - 1])
	for k: Array in by:
		var o := Vector3((k[1] + 0.5) * 120.0, 0, (k[2] + 0.5) * 120.0)
		for lod in 2:
			var m: Mesh = shapes.get("%s_%d" % [k[0], lod])
			if m == null:
				continue
			var mi := city._many(self, m, by[k], by[k].size() / 20, o, mat)
			for q: Array in held.get(k, []):
				(q[0] as City.Thing).shown.append([mi, q[1]])
			mi.visibility_range_begin = 0.0 if lod == 0 else 110.0
			mi.visibility_range_end = 110.0 if lod == 0 else 190.0 if phone else 330.0


func _fountains(jets: Array) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.95, 5.2)
	qm.center_offset = Vector3(0, 2.6, 0)
	for j: Array in jets:
		city._mesh(self, qm, Vector3(j[0], j[2], j[1]), city.mats.jet).visibility_range_end = 150.0


# ---------------------------------------------------------------- cars far off
static func _box(st: SurfaceTool, a: Vector3, b: Vector3, top: Vector3, part: float) -> void:
	## a box from a to b whose top is drawn in by top.x (sides), top.y (front), top.z (rear); part tells the shader what it is
	var lo := [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z)]
	var hi := [Vector3(a.x + top.x, b.y, b.z - top.y), Vector3(b.x - top.x, b.y, b.z - top.y), Vector3(b.x - top.x, b.y, a.z + top.z), Vector3(a.x + top.x, b.y, a.z + top.z)]
	st.set_uv(Vector2(part, 0.0))
	for i in 5:
		var q: Array = [lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]] if i < 4 else hi
		st.set_normal((q[1] - q[0]).cross(q[3] - q[0]).normalized())
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_uv2(Vector2(i, 0))
			st.add_vertex(q[k])


static func _car_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-0.90, 0.30, -2.25), Vector3(0.90, 0.86, 2.25), Vector3(0.05, 0.10, 0.06), 0.0)     # the body
	_box(st, Vector3(-0.80, 0.84, -1.70), Vector3(0.80, 1.44, 1.05), Vector3(0.17, 0.72, 0.42), 1.0)      # the cabin's glass
	_box(st, Vector3(-0.60, 1.40, -1.24), Vector3(0.60, 1.47, 0.30), Vector3(0.03, 0.05, 0.05), 0.0)      # its roof
	for z in [-1.42, 1.42]:
		_box(st, Vector3(-0.93, 0.0, z - 0.33), Vector3(0.93, 0.62, z + 0.33), Vector3(0.0, 0.10, 0.10), 2.0)
	_box(st, Vector3(-0.82, 0.55, 2.16), Vector3(0.82, 0.74, 2.27), Vector3.ZERO, 3.0)                    # lamps before and behind
	_box(st, Vector3(-0.82, 0.60, -2.27), Vector3(0.82, 0.76, -2.17), Vector3.ZERO, 4.0)
	return st.commit()


func _far_cars(e0: int, core: Shirin, n: int) -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = _car_mesh()
	_mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = core.life_mat(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.custom_aabb = AABB(Vector3(2300, -90, -7400), Vector3(3000, 80, 2300))
	mi.visibility_range_end = 0.0
	add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var where: Array = []
	for i in range(e0, net.edges.size()):
		var e := net.edges[i]
		for l in e.lanes.size():
			_q[[i, l]] = []
			for k in ceili(e.length / 45.0 * (1.5 if e.rank >= 4 else 1.0)):
				where.append([i, l, (k + 0.5) * 30.0])
	var taken := {}
	for k in n:
		for _try in 30:
			var w: Array = where[rng.randi() % where.size()]
			if w[2] > net.edges[w[0]].length - 8.0 or taken.has(w):
				continue
			taken[w] = true
			_edge.append(w[0])
			_from.append(-1)
			_lane.append(w[1])
			_s.append(w[2])
			_v.append(8.0)
			_room.append(0.0)
			_size.append(1.0 if rng.randf() < 0.86 else 1.22)
			_q[[w[0], w[1]]].append(_edge.size() - 1)
			_mm.set_instance_color(_edge.size() - 1, PAINT[rng.randi() % PAINT.size()])
			break
	_mm.visible_instance_count = _edge.size()
	for key in _q:
		_q[key].sort_custom(func(a, b): return _s[a] > _s[b])


func _drive(dt: float, eye: Vector3) -> void:
	for key: Array in _q.keys():
		var row: Array = _q[key]
		if row.is_empty():
			continue
		var e := net.edges[key[0]]
		var ahead := 1e9
		var red := e.phase >= 0 and net.light_for(key[0], city.clock) != "g"
		var gone := false
		for i: int in row:
			var gap := ahead - _s[i] - 7.0 * _size[i]
			if red and _s[i] < e.stop - 1.0:
				gap = minf(gap, e.stop - 2.6 - _s[i])
			var want := minf(e.speed * (0.78 + 0.05 * (i % 5)), sqrt(4.4 * maxf(gap, 0.0)))
			_v[i] = move_toward(_v[i], want, (2.0 if want > _v[i] else 6.0) * dt)
			_s[i] += _v[i] * dt
			ahead = _s[i]
			if _s[i] >= e.length:
				gone = _over(i, e) or gone
				_s[i] = minf(_s[i], e.length + 0.01) if _edge[i] == key[0] else _s[i]
		if gone:
			_q[key] = row.filter(func(i: int) -> bool: return _edge[i] == key[0] and _lane[i] == key[1])
	for i in _edge.size():
		var e := net.edges[_edge[i]]
		var p: Vector2
		var w: Vector2
		if _s[i] < 0.0 and _from[i] >= 0:
			var f := net.edges[_from[i]]
			var a := net.at(_from[i], f.length, f.lanes[mini(_lane[i], f.lanes.size() - 1)])
			var b := net.at(_edge[i], 0.0, e.lanes[_lane[i]])
			var t := clampf(1.0 + _s[i] / maxf(_room[i], 0.1), 0.0, 1.0)
			var wa := net.way(_from[i], f.length)
			var wb := net.way(_edge[i], 0.0)
			var k := a.distance_to(b) * 0.4
			p = a.bezier_interpolate(a + wa * k, b - wb * k, b, t)
			w = wa.slerp(wb, t) if wa.dot(wb) > -0.9 else wb
		else:
			p = net.at(_edge[i], _s[i], e.lanes[_lane[i]])
			w = net.way(_edge[i], _s[i])
		var at := Vector3(p.x, level, p.y)
		var d := at.distance_to(eye)
		var g := 0.0 if d < HIDE else _size[i]
		var z := Vector3(w.x, 0, w.y)
		_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(z) * g, Vector3.UP * g, z * g), at))


## on into the next street, straight ahead when there is one; it waits when the lane there is full
func _over(i: int, e: RoadNet.Edge) -> bool:
	var best: Array = []
	var worst := 9.0
	for n: Array in e.next:
		var a := absf(n[1]) + 0.9 * fposmod(sin(float(i) * 12.9 + float(n[0]) * 78.2 + floorf(_time / 7.0)) * 43758.5, 1.0) * (1.0 if e.next.size() > 1 else 0.0)
		if a < worst:
			worst = a
			best = n
	if best.is_empty():
		_s[i] = 0.0
		return false
	var to := net.edges[best[0]]
	var l := mini(_lane[i], to.lanes.size() - 1)
	var row: Array = _q[[int(best[0]), l]]
	var a := net.at(_edge[i], e.length, e.lanes[_lane[i]])
	var room := a.distance_to(net.at(best[0], 0.0, to.lanes[l])) * 1.06
	if not row.is_empty() and _s[row[-1]] < 8.0 - room:
		_v[i] = 0.0
		return false
	_from[i] = _edge[i]
	_edge[i] = best[0]
	_lane[i] = l
	_room[i] = room
	_s[i] = -room
	row.append(i)
	return true


# ---------------------------------------------------------------- people far off
static func _body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-0.21, 0.80, -0.12), Vector3(0.21, 1.46, 0.12), Vector3(0.03, 0.02, 0.02), 0.0)
	_box(st, Vector3(-0.17, 0.0, -0.08), Vector3(-0.02, 0.86, 0.09), Vector3(-0.02, 0.0, 0.0), 1.0)
	_box(st, Vector3(0.02, 0.0, -0.08), Vector3(0.17, 0.86, 0.09), Vector3(-0.02, 0.0, 0.0), 2.0)
	_box(st, Vector3(-0.30, 0.78, -0.06), Vector3(-0.21, 1.42, 0.06), Vector3.ZERO, 4.0)
	_box(st, Vector3(0.21, 0.78, -0.06), Vector3(0.30, 1.42, 0.06), Vector3.ZERO, 5.0)
	_box(st, Vector3(-0.095, 1.48, -0.11), Vector3(0.095, 1.74, 0.11), Vector3(0.03, 0.04, 0.03), 3.0)
	return st.commit()


func _crowd(all: Array, core: Shirin, most: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# straight pieces of the walks, up to 70 m
	var legs: Array = []
	var total := 0.0
	for p: Dictionary in all:
		if int(p.k) < 2:
			continue
		var n: int = p.h.size()
		var i := 0
		while i < n - 1:
			var a := Vector3(p.p[i * 2], p.h[i], p.p[i * 2 + 1])
			var j := i + 1
			while j < n - 1 and Vector3(p.p[j * 2 + 2], p.h[j + 1], p.p[j * 2 + 3]).distance_to(a) < 70.0:
				var b := Vector3(p.p[j * 2 + 2], p.h[j + 1], p.p[j * 2 + 3])
				var off := 0.0
				for q in range(i + 1, j + 1):
					var m := Vector3(p.p[q * 2], p.h[q], p.p[q * 2 + 1])
					off = maxf(off, m.distance_to(Geometry3D.get_closest_point_to_segment(m, a, b)) + 4.0 * absf(m.y - Geometry3D.get_closest_point_to_segment(m, a, b).y))
				if off > 0.7:
					break
				j += 1
			var e := Vector3(p.p[j * 2], p.h[j], p.p[j * 2 + 1])
			if a.distance_to(e) > 5.0:
				var w := a.distance_to(e) * (3.4 if int(p.k) >= 3 else 1.0)
				total += w
				legs.append([a, e, total])
			i = j
	# (in cells of 300 m: only those in view and not too far cost anything)
	var cells := {}
	for k in most:
		var at := rng.randf() * total
		var lo := 0
		var hi := legs.size() - 1
		while lo < hi:
			var mid := (lo + hi) / 2
			if legs[mid][2] < at:
				lo = mid + 1
			else:
				hi = mid
		var a: Vector3 = legs[lo][0]
		var g: Vector3 = legs[lo][1] - a
		var c := Vector2i(floori((a.x + g.x * 0.5) / 300.0), floori((a.z + g.z * 0.5) / 300.0))
		if not cells.has(c):
			cells[c] = PackedFloat32Array()
		var buf: PackedFloat32Array = cells[c]
		var o := Vector3((c.x + 0.5) * 300.0, level, (c.y + 0.5) * 300.0)
		var beat := rng.randf()
		var side := rng.randf_range(0.2, 1.1)
		for two in (2 if rng.randf() < 0.35 else 1):
			var h := rng.randf_range(0.92, 1.05)
			var col: Color = CLOTH[rng.randi() % CLOTH.size()]
			# (the basis carries the size, its own pace and how far to the right it keeps)
			buf.append_array([h, 0.0, 0.0, a.x - o.x, beat, h, 0.0, a.y - o.y, side + two * 0.62, 0.0, h, a.z - o.z, col.r, col.g, col.b, 1.0, g.x, g.z, g.y, beat])
		cells[c] = buf
	var mesh := _body_mesh()
	var mat := core.life_mat(true)
	for c: Vector2i in cells:
		var mi := city._many(self, mesh, cells[c], cells[c].size() / 20, Vector3((c.x + 0.5) * 300.0, level, (c.y + 0.5) * 300.0), mat)
		mi.custom_aabb = AABB(Vector3(-190, -4, -190), Vector3(380, 16, 380))
		mi.visibility_range_end = 860.0


# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var on := eye.z < -4300.0 and eye.x > 1500.0
	visible = on
	if not on:
		return
	_time += dt
	_dt += dt
	_turn += 1
	if _turn % 2 == 0:
		_drive(minf(_dt, 0.1), eye)
		_dt = 0.0
	if _wheel:
		var r := Basis(_axis, fposmod(_time * 0.045, TAU))
		_wheel.global_transform = Transform3D(r, _hub - r * (_hub - _wheel.get_parent().global_position))
	for i in _trains.size():
		var u := _run(fposmod(_time + i * 47.0, 150.0)) * (1.0 if i == 0 else -1.0)
		_trains[i].position = _line * u


## where a train is after t seconds: from the western end to the station, a stop, on to the eastern end, and back
static func _run(t: float) -> float:
	var back := t >= 75.0
	t = fposmod(t, 75.0)
	var u := -485.0 if t < 8.0 else lerpf(-485.0, 0.0, smoothstep(8.0, 34.0, t)) if t < 34.0 else 0.0 if t < 46.0 else lerpf(0.0, 480.0, smoothstep(46.0, 72.0, t)) if t < 72.0 else 480.0
	return -u - 5.0 if back else u
