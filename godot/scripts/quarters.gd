class_name Quarters
extends Node3D
## The rest of the real city, from the edge of what is built street by street up to Shirin: 830 streets and 68 thousand houses
## where the open map and the pictures from above have them (tools/samarkand/blender/outer). It is kept in one file, a square of
## 400 m at a time. Squares come as one gets near and go when one leaves: their ground, houses and trees to be seen, and closer
## by what one bumps into.

const FILE := "res://models/samarkand/outer.dat"
const PIECE := 400.0
const CELL := 100.0
const HOUSES := 1700.0              ## how far they are drawn
const TRIM := 420.0                 ## yard walls, edges of roofs
const FLOOR := 620.0                ## how near a square's ground can be stood on
const SOLID := 150.0                ## and its houses bumped into


class Square:
	var k := Vector2i.ZERO
	var info := {}
	var mid := Vector2.ZERO
	var node: Node3D
	var job := -1
	var got := {}                   ## what the worker has read: ground, house, trim -> arrays
	var faces := {}                 ## ground, house, trim -> [corners, numbers]
	var trees := PackedFloat32Array()
	var poles := PackedFloat32Array()
	var wires := PackedFloat32Array()
	var heads := PackedVector3Array()
	var floor_: StaticBody3D
	var cells := {}                 ## 0..15 -> what one bumps into there
	var wood := {}                  ## 0..15 -> its trees near by


static var it: Quarters
var pinned := false                     ## (for the tests: only they say where one is)
static var _h := PackedFloat32Array()
static var _on := PackedByteArray()
static var _x := 0.0
static var _z := 0.0
static var _s := 20.0
static var _n := 0
static var _m := 0
static var _lot: Array = []

var city: City
var mats := {}
var far := 1900.0
var squares := {}
var _start := 0
var _t := 0.0
var _shapes := {}
var _at := Vector2(1e9, 1e9)        ## where one was the last time


## is a place on this ground?
static func here(x: float, z: float) -> bool:
	if _n == 0:
		return false
	var i := int((x - _x) / _s)
	var j := int((z - _z) / _s)
	return x > _x and z > _z and i < _n and j < _m and _on[j * _n + i] == 1 and not City.inside(x, z)


static func height(x: float, z: float) -> float:
	return City._tri(_h, _n, _m, (x - _x) / _s, (z - _z) / _s)


## with the height of a pavement, where there is one
static func walk(x: float, z: float) -> float:
	return height(x, z)


static func load_land() -> void:
	_n = 0
	if not FileAccess.file_exists(FILE):
		return
	var f := FileAccess.open(FILE, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var base := int(f.get_position())
	_h = _blob(f, base, d.h).to_float32_array()
	_on = _blob(f, base, d.on)
	_x = d.x
	_z = d.z
	_s = d.step
	_n = int(d.nx)
	_m = int(d.nz)


## the town's streets, and those of the rest of the city joined to them
static func with_streets(nd: Dictionary) -> Dictionary:
	if _n == 0:
		return nd
	var f := FileAccess.open(FILE, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	_lot = d.get("lot", [])
	if not d.has("net"):
		return nd
	var o: Dictionary = JSON.parse_string(_blob(f, int(f.get_position()), d.net).get_string_from_utf8())
	if int(o.first) != nd.edges.size():
		push_error("outer.dat was made for other streets")
		return nd
	var all := nd.duplicate()
	all.cross = (nd.cross as Array) + (o.cross as Array)
	var edges: Array = (nd.edges as Array).duplicate()
	for k in o.get("shut", []):
		edges[int(k)] = (edges[int(k)] as Dictionary).duplicate()
		edges[int(k)].dead = 1
	for k: String in o.patch:
		var e: Dictionary = (edges[int(k)] as Dictionary).duplicate()
		var nx := Array(e.nx)
		nx.append_array(o.patch[k])
		e.nx = nx
		edges[int(k)] = e
	for e: Dictionary in o.edges:
		e.p = PackedFloat32Array(e.p)
		e.lo = PackedFloat32Array(e.lo)
		e.out = 0
		e.zb = []
		edges.append(e)
	all.edges = edges
	return all


## where the test ground is: x, z, and which way it lies from the street
static func lot() -> Array:
	return _lot


static func _blob(f: FileAccess, base: int, at: Array) -> PackedByteArray:
	f.seek(base + int(at[0]))
	return f.get_buffer(int(at[1])).decompress(int(at[2]), FileAccess.COMPRESSION_ZSTD)


func setup(c: City, nd: Dictionary) -> void:
	it = self
	city = c
	name = "Quarters"
	if _n == 0:
		return
	var f := FileAccess.open(FILE, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	_start = int(f.get_position())
	var l: Array = d.light
	var args := {"light_map": load("res://models/samarkand/outer_light.webp"), "soft_map": load("res://models/samarkand/outer_soft.webp"),
		"area": Vector4(l[0], l[1], l[2], l[3]), "noise": city._tex("noise"),
		"land_map": ImageTexture.create_from_image(Image.create_from_data(_n, _m, false, Image.FORMAT_RF, _h.to_byte_array())), "land_box": Vector4(_x, _z, _s, 1.0)}
	mats.house = city._mat("quarter", args.merged({"front": city._tex("front"), "trim": city._tex("trim")}))
	mats.ground = city._mat("quarter_ground", args.merged({"tex": city._tex("ground")}))
	city._grounds.append(mats.ground)
	mats.prop = plain(city)
	mats.wire = StandardMaterial3D.new()
	mats.wire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats.wire.albedo_color = Color(0.09, 0.09, 0.09)
	for e: Dictionary in d.squares:
		var q := Square.new()
		q.k = Vector2i(int(e.k[0]), int(e.k[1]))
		q.mid = (Vector2(q.k) + Vector2(0.5, 0.5)) * PIECE
		q.info = e
		squares[q.k] = q




## things of the street in the open: the town's own stand in its worked-out light, out here there is none for them
static func plain(c: City) -> ShaderMaterial:
	if not c.mats.has("outer_prop"):
		var im := Image.create(1, 1, false, Image.FORMAT_RGB8)
		im.fill(Color(1, 1, 1))
		var t := ImageTexture.create_from_image(im)
		im.fill(Color(0.72, 0.0, 0.0))
		c.mats.outer_prop = c._mat("prop", {"sun_map": t, "amb_map": ImageTexture.create_from_image(im), "signs": c._tex("signs"), "goods": c._tex("goods"), "area": Vector4(0, 0, 1, 1)})
	return c.mats.outer_prop


## the lamps' lights near a place
func heads_near(p: Vector3) -> PackedVector3Array:
	var o := PackedVector3Array()
	var k := Vector2i(floori(p.x / PIECE), floori(p.z / PIECE))
	for i in range(-1, 2):
		for j in range(-1, 2):
			var q: Square = squares.get(k + Vector2i(i, j))
			if q:
				o.append_array(q.heads)
	return o


var _safe := Transform3D.IDENTITY
var _was := false
var _lost := 0.0

## past the last houses one is set back to where one left the streets
func bounds(dt: float, m: Node) -> void:
	var b: Node3D = m.car if is_instance_valid(m.car) else m.hero
	var p := b.global_position
	if City.inside(p.x, p.z) or here(p.x, p.z) or m.hills == null or _n == 0:
		_lost = 0.0
		if b.global_basis.y.y > 0.8 and absf(p.y - City.walk_y(p.x, p.z, p.y)) < 1.5:
			_safe = b.global_transform
			_was = true
		return
	if p.z < City.Z0 or not _was:
		return                               # (the hills north of the city look after themselves)
	_lost += dt
	if _lost < 2.5:
		return
	_lost = 0.0
	b.global_transform = _safe.translated(Vector3.UP * 0.3).rotated_local(Vector3.UP, PI)
	if b is RigidBody3D:
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	else:
		b.velocity = Vector3.ZERO
	b.reset_physics_interpolation()
	m.show_msg("Shahar shu yerda tugaydi — orqaga qaytarildingiz", 3.0)


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or squares.is_empty():
		return
	_t = 0.15
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	follow(p, p.distance_to(_at) > 250.0)
	_at = p


## the squares round a place; `now`: one has just come here, so wait until what lies near by is there. And nobody gets to a square
## before its ground does.
func follow(p: Vector2, now: bool) -> void:
	if pinned and not now:
		return
	var busy := 0
	var near: Array = []
	for k: Vector2i in squares:
		var q: Square = squares[k]
		var d := maxf(0.0, maxf(absf(p.x - q.mid.x), absf(p.y - q.mid.y)) - PIECE * 0.5)
		if d < far:
			near.append([d, q])
		elif d > far + 250.0 and q.node and q.job < 0:
			_drop(q)
		busy += int(q.job >= 0)
	near.sort_custom(func(a, b): return a[0] < b[0])
	var made := 0
	for e: Array in near:
		var q: Square = e[1]
		if q.node == null and q.job < 0 and (busy < 3 or e[0] < (700.0 if now else 60.0)):
			q.job = WorkerThreadPool.add_task(_read.bind(q))
			busy += 1
	for e: Array in near:
		var q: Square = e[1]
		var must: bool = e[0] < (700.0 if now else 60.0)
		if q.job >= 0 and (must or made == 0 and WorkerThreadPool.is_task_completed(q.job)):
			WorkerThreadPool.wait_for_task_completion(q.job)
			q.job = -1
			_stand(q)
			made += 1
	for e: Array in near:
		if e[0] > FLOOR + 150.0:
			break
		_solid(e[1], p, e[0], now)


func _drop(q: Square) -> void:
	q.node.queue_free()
	q.node = null
	q.floor_ = null
	q.cells.clear()
	q.wood.clear()
	q.faces.clear()
	q.trees = PackedFloat32Array()


## in a worker: unpacks a square and makes its meshes
func _read(q: Square) -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	for what: String in ["ground", "house", "trim"]:
		if not q.info.has(what):
			continue
		var b: Array = bytes_to_var(_blob(f, _start, q.info[what].at))
		var v: PackedVector3Array = b[0]
		var i: PackedInt32Array = b[5]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = b[1]
		if what != "ground":
			arr[Mesh.ARRAY_COLOR] = b[2]
		arr[Mesh.ARRAY_TEX_UV] = b[3]
		arr[Mesh.ARRAY_TEX_UV2] = b[4]
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		q.got[what] = m
		q.faces[what] = [v, i]
	if q.info.has("trees"):
		q.trees = _off_the_range(_blob(f, _start, q.info.trees.at).to_float32_array())
	if q.info.has("poles"):
		q.poles = _blob(f, _start, q.info.poles.at).to_float32_array()
	if q.info.has("wires"):
		q.wires = _blob(f, _start, q.info.wires.at).to_float32_array()


## no tree on the paved yard of the crash test centre or where the lift game's house stands
func _off_the_range(t: PackedFloat32Array) -> PackedFloat32Array:
	if city == null or not city.gates.has("crash"):
		return t
	var back: Transform3D = (city.gates.crash as Transform3D).affine_inverse()
	var out := PackedFloat32Array()
	for i in range(0, t.size(), 9):
		var p := back * Vector3(t[i + 1], t[i + 2], t[i + 3])
		if absf(p.x) < 43.5 and p.z < 1.0 and p.z > -67.5 or p.x > 16.0 and p.x < 36.0 and p.z > -3.0 and p.z < 12.0:
			continue
		out.append_array(t.slice(i, i + 9))
	return out


func _stand(q: Square) -> void:
	q.node = Node3D.new()
	q.node.name = "Square_%d_%d" % [q.k.x, q.k.y]
	q.node.position = Vector3(q.mid.x, 0, q.mid.y)
	add_child(q.node)
	for what: String in q.got:
		var mi := MeshInstance3D.new()
		mi.mesh = q.got[what]
		mi.material_override = mats.ground if what == "ground" else mats.house
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = TRIM + 283.0 if what == "trim" else HOUSES + 283.0 if what == "house" else 0.0
		q.node.add_child(mi)
	q.got.clear()
	_far_trees(q)
	_lamps(q)


const LAMPS := [["lr", Vector2(2.3, 9.25)], ["ls", Vector2(1.2, 7.35)]]

func _lamps(q: Square) -> void:
	q.heads.clear()
	var r := city._res("props")
	for kind in 2:
		var buf := PackedFloat32Array()
		for i in range(0, q.poles.size(), 5):
			if int(q.poles[i]) != kind:
				continue
			var c := cos(q.poles[i + 4])
			var s := sin(q.poles[i + 4])
			var at := Vector3(q.poles[i + 1], q.poles[i + 2], q.poles[i + 3])
			buf.append_array([c, 0.0, -s, at.x - q.mid.x, 0.0, 1.0, 0.0, at.y, s, 0.0, c, at.z - q.mid.y, 1.0, 1.0, 1.0, 1.0, at.y, -1.0, 0.0, fposmod(at.x * 7.3 + at.z, 1.0)])
			var l: Vector2 = LAMPS[kind][1]
			q.heads.append(at + Vector3(c * l.x, l.y, s * l.x))
		if buf.is_empty():
			continue
		for lod in 2:
			var mi := city._many(q.node, r.shapes["%s_%d" % [LAMPS[kind][0], lod]], buf, buf.size() / 20, Vector3.ZERO, mats.prop)
			mi.custom_aabb = AABB(Vector3(-205, -90, -205), Vector3(410, 120, 410))
			mi.visibility_range_begin = 0.0 if lod == 0 else 330.0
			mi.visibility_range_end = 330.0 if lod == 0 else 760.0
	if NightGlow.balls and not q.heads.is_empty():
		var g := NightGlow.round_heads(q.heads, q.node.position)
		g.custom_aabb = AABB(Vector3(-205, -90, -205), Vector3(410, 140, 410))
		g.visibility_range_end = 1100.0
		q.node.add_child(g)


## the wires over a place, sagging from pole to pole
func _wires(b: Node3D, q: Square, at: Vector2) -> void:
	var v := PackedVector3Array()
	for i in range(0, q.wires.size(), 6):
		var p := Vector3(q.wires[i] - q.mid.x, q.wires[i + 1], q.wires[i + 2] - q.mid.y)
		var e := Vector3(q.wires[i + 3] - q.mid.x, q.wires[i + 4], q.wires[i + 5] - q.mid.y)
		var m := (p + e) * 0.5 + Vector3(q.mid.x, 0, q.mid.y)
		if absf(m.x - at.x) > CELL * 0.5 or absf(m.z - at.y) > CELL * 0.5:
			continue
		for side: float in [-0.35, 0.0, 0.35]:
			var out := (e - p).cross(Vector3.UP).normalized() * side
			for j in 8:
				for t: float in [j / 8.0, (j + 1) / 8.0]:
					v.append(p.lerp(e, t) + out - Vector3.UP * (4.0 * t * (1.0 - t) * p.distance_to(e) * 0.022))
	if v.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, a)
	city._mesh(b, m, Vector3.ZERO, mats.wire).visibility_range_end = 130.0


## every tree's picture, for further off
func _far_trees(q: Square) -> void:
	var t := q.trees
	if t.is_empty():
		return
	var buf := PackedFloat32Array()
	for i in range(0, t.size(), 9):
		var v := int(t[i])
		buf.append_array(City.far_tree(v, Vector3(t[i + 1] - q.mid.x, t[i + 2], t[i + 3] - q.mid.y), t[i + 4] * TAU / 16.0, Vector2(t[i + 5], t[i + 6]),
			t[i + 7], 1.0, 0.05, 0.75, 0.0 if v >= 11 else 1.35))
	var mi := city._many(q.node, city._card, buf, buf.size() / 20, Vector3.ZERO, city.mats.far)
	mi.custom_aabb = AABB(Vector3(-212, -90, -212), Vector3(424, 130, 424))


func _solid(q: Square, p: Vector2, d: float, now: bool) -> void:
	if q.node == null:
		return
	if q.floor_ == null and d < FLOOR and q.faces.has("ground"):
		q.floor_ = StaticBody3D.new()
		q.floor_.name = "Floor"
		_shape(q.floor_, q, [["ground", 0, 16]], false)
		_sheet(q.floor_, q)
		q.node.add_child(q.floor_)
		if not now:
			return
	elif q.floor_ and d > FLOOR + 120.0:
		q.floor_.queue_free()
		q.floor_ = null
	var near_t: float = city.near_trees
	for c in 16:
		var at := Vector2(q.k) * PIECE + Vector2(c % 4 + 0.5, c / 4 + 0.5) * CELL
		var away := maxf(0.0, maxf(absf(p.x - at.x), absf(p.y - at.y)) - CELL * 0.5)
		if away < SOLID and not q.cells.has(c):
			var b := StaticBody3D.new()
			b.name = "Hard%d" % c
			_shape(b, q, [["house", c, c + 1], ["trim", c, c + 1]], true)
			_posts(b, q, at)
			_wires(b, q, at)
			q.node.add_child(b)
			q.cells[c] = b
			if not now:
				return
		elif away > SOLID + 60.0 and q.cells.has(c):
			q.cells[c].queue_free()
			q.cells.erase(c)
		if away < near_t + 15.0 and not q.wood.has(c):
			q.wood[c] = _near_trees(q, at)
		elif away > near_t + 50.0 and q.wood.has(c):
			q.wood[c].queue_free()
			q.wood.erase(c)


func _shape(b: StaticBody3D, q: Square, of: Array, both: bool) -> void:
	var faces := PackedVector3Array()
	for w: Array in of:
		if not q.faces.has(w[0]):
			continue
		var v: PackedVector3Array = q.faces[w[0]][0]
		var i: PackedInt32Array = q.faces[w[0]][1]
		for n in range(int(q.info[w[0]].cells[w[1]]) * 3, int(q.info[w[0]].cells[w[2]]) * 3):
			faces.append(v[i[n]])
	if faces.is_empty():
		return
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = both
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)


## the drawn ground is cut into many pieces, and a wheel's ray can slip between two of them: right under it lies the land
## itself, in one piece (not where there is water, or a street of another kind)
func _sheet(b: StaticBody3D, q: Square) -> void:
	var n := int(PIECE / _s)
	var low := PackedByteArray()
	low.resize(n * n)
	var v: PackedVector3Array = q.faces["ground"][0]
	for p in v:
		if p.y < height(p.x + q.mid.x, p.z + q.mid.y) - 0.15:
			low[clampi(int((p.z + PIECE * 0.5) / _s), 0, n - 1) * n + clampi(int((p.x + PIECE * 0.5) / _s), 0, n - 1)] = 1
	var faces := PackedVector3Array()
	for j in n:
		for i in n:
			if low[j * n + i]:
				continue
			var x := q.mid.x - PIECE * 0.5 + i * _s
			var z := q.mid.y - PIECE * 0.5 + j * _s
			if not (here(x + 1.0, z + 1.0) and here(x + _s - 1.0, z + 1.0) and here(x + 1.0, z + _s - 1.0) and here(x + _s - 1.0, z + _s - 1.0)):
				continue
			var c: Array[Vector3] = []
			for o: Vector2 in [Vector2(0, 0), Vector2(_s, 0), Vector2(0, _s), Vector2(_s, _s)]:
				c.append(Vector3(x + o.x - q.mid.x, _h[int((z + o.y - _z) / _s + 0.5) * _n + int((x + o.x - _x) / _s + 0.5)] - 0.02, z + o.y - q.mid.y))
			faces.append_array([c[0], c[1], c[2], c[1], c[3], c[2]])
	if faces.is_empty():
		return
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)


## trunks and poles
func _posts(b: StaticBody3D, q: Square, at: Vector2) -> void:
	for i in range(0, q.trees.size(), 9):
		var x := q.trees[i + 1]
		var z := q.trees[i + 3]
		if absf(x - at.x) <= CELL * 0.5 and absf(z - at.y) <= CELL * 0.5:
			_post(b, Vector3(x - q.mid.x, q.trees[i + 2] + 1.4, z - q.mid.y), snappedf(clampf(0.24 * q.trees[i + 5], 0.1, 0.4), 0.05))
	for i in range(0, q.poles.size(), 5):
		var x := q.poles[i + 1]
		var z := q.poles[i + 3]
		if absf(x - at.x) <= CELL * 0.5 and absf(z - at.y) <= CELL * 0.5:
			_post(b, Vector3(x - q.mid.x, q.poles[i + 2] + 1.4, z - q.mid.y), 0.15)


func _post(b: StaticBody3D, at: Vector3, r: float) -> void:
	if not _shapes.has(r):
		var cy := CylinderShape3D.new()
		cy.radius = r
		cy.height = 3.2
		_shapes[r] = cy
	var cs := CollisionShape3D.new()
	cs.shape = _shapes[r]
	cs.position = at
	b.add_child(cs)


func _near_trees(q: Square, at: Vector2) -> Node3D:
	var root := Node3D.new()
	q.node.add_child(root)
	var by := {}
	var t := q.trees
	var o := Vector3(at.x, 0, at.y)
	for i in range(0, t.size(), 9):
		if absf(t[i + 1] - at.x) > CELL * 0.5 or absf(t[i + 3] - at.y) > CELL * 0.5:
			continue
		var v := int(t[i])
		if not by.has(v):
			by[v] = PackedFloat32Array()
		var a := t[i + 4] * TAU / 16.0
		var c := cos(a) * t[i + 5]
		var s := sin(a) * t[i + 5]
		by[v].append_array([c, 0.0, s, t[i + 1] - o.x, 0.0, t[i + 6], 0.0, t[i + 2], -s, 0.0, c, t[i + 3] - o.z, 1.0, 1.0, 1.0, 1.0, t[i + 4], t[i + 7], 1.0, 0.05])
	var r := city._res("trees")
	for v: int in by:
		var kind: String = City.TREES[v].rstrip("012")
		for w in ["wood", "leaf"]:
			var m: Mesh = r.shapes.get("%s_%s" % [City.TREES[v], w])
			if m:
				city._many(root, m, by[v], by[v].size() / 20, o - q.node.position, city.mats.leaf[kind] if w == "leaf" else city.mats.wood[kind])
	return root


func _exit_tree() -> void:
	for k in squares:
		if squares[k].job >= 0:
			WorkerThreadPool.wait_for_task_completion(squares[k].job)
	if it == self:
		it = null
