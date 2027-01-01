class_name Signals
extends Node3D
## v139: the traffic lights. They stand where the streets' own plan (RoadNet) makes the cars wait: at every lit crossing, for
## every street that comes to it, on the right-hand kerb before the crossing. Black heads with three LED lamps, beside them a
## board that counts the seconds down in the lamp's colour, on wide streets a second head on an arm over the lanes, a strip
## of light down the post as in our cities, a halo that is seen from afar; at the zebras small ones for the people who walk.
## All of it goes by the clock the cars and walkers obey; the shader works it out, nothing moves here.

const CELL := 120.0
const R := 0.15                              ## a lamp's radius

var posts: Array = []                        ## [place, the way the cars come, a sign hangs on it already]
var _mats: Array = []
var _halo: ShaderMaterial


## net: the streets; sheet_at: the light of the ground at a place; solid: puts something hard there
## from: the first street and the first zebra to look at, plain: the light things stand in where the city has no picture of it
func setup(city: Node, net: RoadNet, solid: Callable, from := [0, 0], plain: ShaderMaterial = null) -> int:
	name = "Signals"
	var heads := {"post": _post(false), "arm": _post(true), "walk": _walk()}
	var far := {"post": _post(false, true), "arm": _post(true, true)}
	var halo := {"post": _halos([Vector3(0.0, 3.0, 0.14)]), "arm": _halos([Vector3(0.0, 3.0, 0.14), Vector3(-1.0, 5.45, 0.14)])}
	_halo = ShaderMaterial.new()
	_halo.shader = load("res://shaders/sam_halo.gdshader")
	_mats.append(_halo)
	city.adopt(_halo)
	var put := {}                            # [kind, cell] -> rows
	var n := 0
	for i in range(int(from[0]), net.edges.size()):
		var e := net.edges[i]
		if e.phase < 0 or e.length < 6.0 or net.cross_lit[e.b] == 0:
			continue
		var s := clampf(e.stop + 0.5, 0.5, e.length)
		var d := net.way(i, s)
		var p := net.at(i, s, e.width * 0.5 + 0.55)
		var wide := e.lanes.size() >= 2 or e.width >= 11.5
		# (where streets meet at a flat angle the corner lies in another one: it stands a little further back, or out)
		var free := false
		for q: Vector2 in [Vector2(0, 0), Vector2(2, 0), Vector2(4, 0), Vector2(0, 1), Vector2(7, 0), Vector2(0, 2), Vector2(10, 0), Vector2(4, 2), Vector2(14, 0), Vector2(0, 4), Vector2(7, 4), Vector2(20, 0), Vector2(0, 7), Vector2(26, 0), Vector2(14, 7)]:
			if q.x > e.length * 0.5:
				continue
			var t := net.at(i, maxf(0.5, s - q.x), e.width * 0.5 + 0.55 + q.y)
			if not net.in_lane(t, 1.25) and not _in_turn(net, e.b, t):
				p = t
				free = true
				break
		if not free:
			continue                             # (no room for a post anywhere beside it)
		# how far the arm reaches in: over the middle of one's own lanes
		var reach := 0.0
		if wide:
			var m := 0.0
			for l in e.lanes:
				m += l / e.lanes.size()
			reach = clampf(e.width * 0.5 + 0.55 - m, 2.2, 7.0)
		_add(put, "arm" if wide else "post", p, -d, reach, float(e.phase), net.cross_off[e.b])
		solid.call(Vector3(p.x, City.hy(p.x, p.y) + 1.5, p.y))
		posts.append([p, d, false])
		n += 1
	for zi in range(int(from[1]), net.zebras.size()):
		var z: Dictionary = net.zebras[zi]
		if int(z.lit) < 0:
			continue
		var a: Vector2 = z.a
		var b: Vector2 = z.b
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x) * 1.75
		# each looks over the street at the one who waits on the other side
		for q: Array in [[a - d * 0.45 + side, d], [b + d * 0.45 - side, -d]]:
			_add(put, "walk", q[0], q[1], 0.0, float(int(z.phase)), net.cross_off[int(z.lit)])
	var sheets := {}
	for k: Array in put:
		var kind: String = k[0]
		var o := Vector3((k[1] + 0.5) * CELL, 0, (k[2] + 0.5) * CELL)
		var r0: Array = put[k][0]
		var light: ShaderMaterial = plain if plain else city._sheet_at(o.x, o.z).prop if City.inside(r0[3], r0[11]) else Quarters.plain(city)
		if not sheets.has(light):
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/sam_signal.gdshader")
			for u in ["sun_map", "amb_map", "area"]:
				m.set_shader_parameter(u, light.get_shader_parameter(u))
			city.adopt(m)
			_mats.append(m)
			sheets[light] = m
		var buf := PackedFloat32Array()
		for r: Array in put[k]:
			buf.append_array(r)
			buf[-17] -= o.x                  # (the rows hold places in the world, the cells their own)
			buf[-9] -= o.z
		var near: MultiMeshInstance3D = city._many(self, heads[kind], buf, put[k].size(), o, sheets[light])
		near.visibility_range_end = 95.0 if kind == "walk" else 150.0
		if far.has(kind):
			var f: MultiMeshInstance3D = city._many(self, far[kind], buf, put[k].size(), o, sheets[light])
			f.visibility_range_begin = 150.0
			f.visibility_range_end = 480.0
			var h: MultiMeshInstance3D = city._many(self, halo[kind], buf, put[k].size(), o, _halo)
			h.visibility_range_end = 700.0
			h.custom_aabb = AABB(Vector3(-CELL, -80, -CELL), Vector3(CELL * 2, 200, CELL * 2))
	return n


## whether a car that turns at this crossing comes by within four feet
var _turns := {}

func _in_turn(net: RoadNet, c: int, p: Vector2) -> bool:
	if not _turns.has(c):
		var all: Array = []
		for i: int in net.into[c]:
			var e := net.edges[i]
			if e.dead or e.yard:
				continue
			for o: Array in e.next:
				var q := net.edges[o[0]]
				var ang: float = o[1]
				if q.dead or q.yard or absf(ang) < 0.3:
					continue
				var l := e.lanes.size() - 1 if ang > 0.0 else 0
				for nl in q.lanes.size():
					var s := TrafficCar.cut(e, q, l, nl, ang)
					var s0 := maxf(e.length - s, 0.5)
					var s1 := minf(s, q.length * 0.45)
					all.append(TrafficCar.bow(net.at(i, s0, e.lanes[l]), net.way(i, s0), net.at(o[0], s1, q.lanes[nl]), net.way(o[0], s1), ang))
		_turns[c] = all
	for w: PackedVector2Array in _turns[c]:
		for k in w.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, w[k], w[k + 1]).distance_to(p) < 1.3:
				return true
	return false


## a road sign that would stand before a light and hide it: the first hangs on the light's own post, over the head, as it
## is done; there is no room for another. a: x, height, z, turn, size of each
func clear_signs(a: PackedFloat32Array, net: RoadNet) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for i in range(0, a.size(), 5):
		var p := Vector2(a[i], a[i + 2])
		if net.in_lane(p, 1.1):                # (at the end of a narrow strip between two streets there is no room for one)
			continue
		var row := a.slice(i, i + 5)
		for q: Array in posts:
			var r: Vector2 = p - q[0]
			if r.length_squared() > 260.0:
				continue
			var d: Vector2 = q[1]
			var along := r.dot(d)
			if along < -15.0 or along > 1.5 or absf(r.dot(Vector2(-d.y, d.x))) > 2.2:
				continue
			if q[2]:
				row = PackedFloat32Array()
				break
			q[2] = true
			var at: Vector2 = q[0] - d * 0.10
			row[0] = at.x
			row[1] = City.hy(at.x, at.y) + 1.58
			row[2] = at.y
			break
		o.append_array(row)
	return o


func clock(t: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("clock", fposmod(t, 36000.0))


## one more of a kind: the place of its foot, where it looks (+Z of the shape), how far its arm reaches (to its -X), its half
## of the lights and the crossing's own time
func _add(put: Dictionary, kind: String, p: Vector2, look: Vector2, reach: float, phase: float, off: float) -> void:
	var k := [kind, floori(p.x / CELL), floori(p.y / CELL)]
	if not put.has(k):
		put[k] = []
	var y := City.hy(p.x, p.y) + 0.10
	var z := Vector3(look.x, 0, look.y)
	var x := Vector3.UP.cross(z)
	put[k].append([x.x, 0.0, z.x, p.x, 0.0, 1.0, 0.0, y, x.z, 0.0, z.z, p.y,   1.0, 1.0, 1.0, 1.0,   y, phase, off, reach])


# ---------------------------------------------------------------- the shapes (code in the colour's alpha, see the shader)
const STEEL := Color(0.40, 0.41, 0.42)
const BLACK := Color(0.018, 0.019, 0.021)

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _w := PackedVector2Array()               ## x: 1 where the point goes out with the arm


func _begin() -> void:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_uv = PackedVector2Array()
	_w = PackedVector2Array()


func _end() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _w
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-8, 0, -1), Vector3(9, 7, 2))
	return m


## out: 0 at the post, 1 carried out to the arm's end, for four corners
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nn: Vector3, col: Color, code: int, o := [0, 0, 0, 0]) -> void:
	var q := [a, b, c, d]
	var u := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var turn := [0, 2, 1, 0, 3, 2] if (b - a).cross(c - a).dot(nn) > 0.0 else [0, 1, 2, 0, 2, 3]      # clockwise from the front
	for i: int in turn:
		_v.append(q[i])
		_n.append(nn)
		_c.append(Color(col.r, col.g, col.b, code / 255.0))
		_uv.append(u[i])
		_w.append(Vector2(o[i], 0))


func _box(a: Vector3, b: Vector3, col: Color, code := 255, o := 0) -> void:
	var w := [o, o, o, o]
	_quad(Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(0, 0, 1), col, code, w)
	_quad(Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(0, 0, -1), col, code, w)
	_quad(Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(1, 0, 0), col, code, w)
	_quad(Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, b.y, a.z), Vector3(-1, 0, 0), col, code, w)
	_quad(Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(0, 1, 0), col, code, w)
	_quad(Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3(0, -1, 0), col, code, w)


func _pipe(y0: float, y1: float, r0: float, r1: float, seg: int, col := STEEL) -> void:
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		var p := Vector3(cos(a), 0, sin(a))
		var q := Vector3(cos(b), 0, sin(b))
		_quad(p * r0 + Vector3(0, y0, 0), q * r0 + Vector3(0, y0, 0), q * r1 + Vector3(0, y1, 0), p * r1 + Vector3(0, y1, 0), (p + q).normalized(), col, 230)


## a head of three lamps with its hoods, the counting board on its left; (x, y): the middle of the amber lamp
func _head(x: float, y: float, o := 0, plain := false) -> void:
	var w := 0.20
	var f := 0.12
	_box(Vector3(x - w, y - 0.56, -0.06), Vector3(x + w, y + 0.56, f), BLACK, 255, o)
	# the white-edged plate behind it, so that it stands out against trees and houses
	if not plain:
		_box(Vector3(x - w - 0.09, y - 0.66, -0.085), Vector3(x + w + 0.09, y + 0.66, -0.065), Color(0.80, 0.81, 0.80), 255, o)
		_box(Vector3(x - w - 0.065, y - 0.635, -0.064), Vector3(x + w + 0.065, y + 0.635, -0.055), BLACK, 255, o)
	var k := [o, o, o, o]
	var lamp := 0
	for c: Array in [[0.36, 96, Color(1.0, 0.035, 0.015)], [0.0, 64, Color(1.0, 0.50, 0.02)], [-0.36, 32, Color(0.01, 0.95, 0.42)]]:
		var m := Vector3(x, y + float(c[0]), f + 0.004)
		var r := R + 0.012
		_quad(m + Vector3(-r, -r, 0), m + Vector3(r, -r, 0), m + Vector3(r, r, 0), m + Vector3(-r, r, 0), Vector3(0, 0, 1), c[2], c[1], k)
		if not plain:
			# the hood: half a pipe over the lamp
			var last := Vector3.ZERO
			for i in 9:
				var a := lerpf(-0.15, PI + 0.15, i / 8.0)
				var p := m + Vector3(cos(a), sin(a), 0) * (R + 0.02)
				if i > 0:
					var deep := Vector3(0, 0, 0.17)
					var nn := ((p + last) * 0.5 - m).normalized()
					_quad(last, p, p + deep, last + deep, nn, BLACK, 255, k)
					_quad(last, p, p + deep, last + deep, -nn, BLACK, 255, k)
				last = p
		lamp += 1
	# the seconds: a board of LEDs as tall as two lamps' room
	var bx := x + w + 0.47 if o == 0 else x - w - 0.47
	_box(Vector3(bx - 0.42, y - 0.36, -0.05), Vector3(bx + 0.42, y + 0.36, 0.07), BLACK, 255, o)
	_quad(Vector3(bx - 0.38, y - 0.32, 0.075), Vector3(bx + 0.38, y - 0.32, 0.075), Vector3(bx + 0.38, y + 0.32, 0.075), Vector3(bx - 0.38, y + 0.32, 0.075), Vector3(0, 0, 1), Color(1, 1, 1), 200, k)
	_box(Vector3(minf(x, bx) + 0.15, y - 0.03, -0.05), Vector3(maxf(x, bx) - 0.15, y + 0.03, -0.01), BLACK, 255, o)


func _post(arm: bool, far := false) -> ArrayMesh:
	_begin()
	var top := 6.05 if arm else 3.75
	_pipe(0.0, top, 0.095 if arm else 0.062, 0.07 if arm else 0.055, 5 if far else 10)
	if not far:
		_pipe(0.0, 0.32, 0.15 if arm else 0.10, 0.15 if arm else 0.10, 10, STEEL * 0.8)
		_box(Vector3(-0.16, 0.0, -0.16), Vector3(0.16, 0.025, 0.16), STEEL * 0.7)
		# clamps
		for y: float in ([2.6, 3.4] if not arm else [2.6, 3.4]):
			_box(Vector3(-0.08, y - 0.03, -0.08), Vector3(0.12, y + 0.03, 0.08), BLACK)
	# the head beside the post, on the pavement's side of it so that no lorry takes it along; its board further out
	_head(0.0, 3.0, 0, far)
	var strip := 0.0115
	_quad(Vector3(-strip * 2.0, 0.6, 0.104 if arm else 0.072), Vector3(strip * 2.0, 0.6, 0.104 if arm else 0.072), Vector3(strip * 2.0, 2.32, 0.098 if arm else 0.068), Vector3(-strip * 2.0, 2.32, 0.098 if arm else 0.068), Vector3(0, 0, 1), Color(1, 1, 1), 201)
	if arm:
		_quad(Vector3(-strip * 2.0, 3.7, 0.094), Vector3(strip * 2.0, 3.7, 0.094), Vector3(strip * 2.0, 5.7, 0.085), Vector3(-strip * 2.0, 5.7, 0.085), Vector3(0, 0, 1), Color(1, 1, 1), 201)
		# the arm: a square pipe from the post out over the lanes (its far end goes out with the reach)
		var a := 5.86
		var b := 5.98
		var z := 0.055
		var o := [0, 1, 1, 0]
		_quad(Vector3(0, a, z), Vector3(-0.3, a, z), Vector3(-0.3, b, z), Vector3(0, b, z), Vector3(0, 0, 1), STEEL, 230, o)
		_quad(Vector3(0, a, -z), Vector3(-0.3, a, -z), Vector3(-0.3, b, -z), Vector3(0, b, -z), Vector3(0, 0, -1), STEEL, 230, o)
		_quad(Vector3(0, b, z), Vector3(-0.3, b, z), Vector3(-0.3, b, -z), Vector3(0, b, -z), Vector3(0, 1, 0), STEEL, 230, o)
		_quad(Vector3(0, a, z), Vector3(-0.3, a, z), Vector3(-0.3, a, -z), Vector3(0, a, -z), Vector3(0, -1, 0), STEEL, 230, o)
		_quad(Vector3(-0.3, a, z), Vector3(-0.3, a, -z), Vector3(-0.3, b, -z), Vector3(-0.3, b, z), Vector3(-1, 0, 0), STEEL, 230, [1, 1, 1, 1])
		_quad(Vector3(-0.12, a + 0.035, z + 0.006), Vector3(-0.25, a + 0.035, z + 0.006), Vector3(-0.25, a + 0.075, z + 0.006), Vector3(-0.12, a + 0.075, z + 0.006), Vector3(0, 0, 1), Color(1, 1, 1), 201, o)
		if not far:
			# the stay from the post's top
			_quad(Vector3(0, 6.02, 0.012), Vector3(-0.12, 5.97, 0.012), Vector3(-0.12, 5.99, 0.012), Vector3(0, 6.05, 0.012), Vector3(0, 0, 1), STEEL, 230, [0, 1, 1, 0])
		_head(0.0, 5.30, 1, far)
	return _end()


## for those who walk: the red one stands, the green one walks, and the seconds
func _walk() -> ArrayMesh:
	_begin()
	_pipe(0.0, 2.85, 0.045, 0.04, 8)
	_box(Vector3(-0.15, 2.05, 0.03), Vector3(0.15, 2.80, 0.17), BLACK)
	for c: Array in [[2.66, 97, Color(1.0, 0.035, 0.015)], [2.19, 33, Color(0.01, 0.95, 0.42)]]:
		var m := Vector3(0, c[0], 0.174)
		_quad(m + Vector3(-0.115, -0.115, 0), m + Vector3(0.115, -0.115, 0), m + Vector3(0.115, 0.115, 0), m + Vector3(-0.115, 0.115, 0), Vector3(0, 0, 1), c[2], c[1])
	_quad(Vector3(-0.11, 2.335, 0.174), Vector3(0.11, 2.335, 0.174), Vector3(0.11, 2.515, 0.174), Vector3(-0.11, 2.515, 0.174), Vector3(0, 0, 1), Color(1, 1, 1), 202)
	return _end()


## the glow round the lit lamp: a card that always faces the eye; its normal carries the middle of the head it belongs to
func _halos(at: Array) -> ArrayMesh:
	_begin()
	for p: Vector3 in at:
		var out := 1 if p.y > 4.0 else 0
		var m := Vector3(0.0, p.y if out == 0 else 5.30, 0.16)
		var k := _v.size()
		_quad(m, m, m, m, Vector3(0, 0, 1), Color(1, 1, 1), 255, [out, out, out, out])
	return _end()
