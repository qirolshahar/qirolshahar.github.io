class_name KerbCars
extends Node3D
## The cars that stand along Samarkand's streets and in its car parks: some three thousand places (City.parking_spots).
## Only the few nearest to the player are real cars, taken from a small stock and put where they are needed: they can be
## opened, stolen, driven and wrecked. All the others are light copies, every model of them one draw, in three
## levels of detail. A car the player moved or dented leaves its place empty and stays an ordinary car.

const CELL := 48.0
const REAL_FAR := 36.0                       ## a real car stands in for the copy from here
const ROW := 20
const STOCK := 49
const LODS := [20.0, 55.0]                   ## metres at which a copy gets lighter
const WALK := 0.95                           ## metres between two cars in a row, for people to get through
const ROOM := [16, 40, 64]                   ## the most copies of one model in one level
## how often one meets a model at the kerb (once a deck when it is not named here), and those one rarely does
const OFTEN := {"chevrolet_cobalt_2014": 7, "chevrolet_gentra": 7, "daewoo_nexia_2": 7, "generic_van_1992": 5, "toyota_corolla_2014": 2}
const RARE := ["nissan_350z_2003", "mini_countryman_2017", "audi_tt_2014_roadster", "mercedes_sl65amg_2008_black", "volvo_v60_polestar_2013",
	"nissan_skyline_gtr_1989", "honda_prelude_1983", "gmc_hummer_2021", "generic_suv_1965", "iveco_daily_2019", "fiat_ducato_2014",
	"mitsubishi_delica_1986", "mercedes_g_class_2008", "tesla_model3_2017", "volvo_ex30_2024", "generic_wagon_1980"]
## race cars and show cars: hardly ever at a kerb (and a painted car's light copy, coloured corner by corner, is a blur)
const WILD := ["audi_q7_2015", "generic_sedan_1998", "generic_compact_2007", "generic_sedan_1991", "fiat_ducato_2014", "volvo_ex30_2024",
	"nissan_skyline_gtr_1989", "nissan_350z_2003", "mazda_titan_1992", "shacman_x6000_2019"]
## what colours cars have here: mostly white, then silver, black, grey
const COLOURS := [Color(0.80, 0.81, 0.82), Color(0.80, 0.81, 0.82), Color(0.76, 0.77, 0.78), Color(0.79, 0.80, 0.79),
	Color(0.52, 0.54, 0.56), Color(0.38, 0.40, 0.43), Color(0.03, 0.03, 0.035), Color(0.045, 0.05, 0.06),
	Color(0.80, 0.81, 0.82), Color(0.60, 0.61, 0.62), Color(0.05, 0.11, 0.24), Color(0.34, 0.03, 0.035), Color(0.36, 0.33, 0.27)]

var main: Node
var kinds: Array[String] = []
var loose: Array[Car] = []                   ## cars that stand or drive somewhere else than in their kerb place
var held := 0                                ## how many real cars stand in their places now
var drawn := 0
var tris := 0

var _xf: Array[Transform3D] = []             ## where a car's root stands, before its springs
var _kind := PackedInt32Array()
var _half := PackedFloat32Array()            ## kind -> half its length
var _near := {}                              ## 8 m square -> places in it
var _near_n := 0
var _paint := PackedColorArray()
var _gone := PackedByteArray()
var _cells := {}
var _real := {}                              ## place -> Car
var _stock := {}                             ## kind -> [Car] waiting out of the world
var _out: Array[Car] = []                    ## cars of the stock the player took
var _last: Car = null
var _rel: Array = []                         ## kind -> the copy's place in the car's frame
var _box: Array = []                         ## kind -> half width, half length, height
var _lift := PackedFloat32Array()
var _rows: Array = []                        ## place -> the 20 floats of its copy
var _mm: Array = []                          ## kind -> three MultiMeshes
var _n_tris: Array = []
var _shade: MultiMesh
var _eye := Vector3(INF, 0, 0)
var _way := Vector3.ZERO
var _tick := 0
var _dirty := true
var _blocks: Array[StaticBody3D] = []        ## plain boxes for the copies near by that no real car stands in for: nothing gets through them
var _blocked := {}                           ## place -> its box


func setup(m: Node, models: Array) -> void:
	main = m
	name = "KerbCars"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var spots: Array = main.city.parking_spots
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for id: String in models:
		if ResourceLoader.exists("res://cars_far/" + id + ".res"):
			kinds.append(id)
			_half.append((load("res://cars_far/" + id + ".res") as ArrayMesh).get_aabb().size.x * 0.5)
	for spot in spots:
		var q := Vector2i(floori(spot[0].x / 8.0), floori(spot[0].z / 8.0))
		if not _near.has(q):
			_near[q] = []
		(_near[q] as Array).append(_near_n)
		_near_n += 1
	# a deck with the usual cars in it several times: neighbours differ, and the street is full of what one really meets
	var deck: Array[int] = []
	for spot in spots:
		var i := _xf.size()
		if deck.is_empty():
			for k in kinds.size():
				if rng.randf() < (0.08 if kinds[k] in WILD else 0.3 if kinds[k] in RARE else 1.0):
					for t in OFTEN.get(kinds[k], 1):
						deck.append(k)
			for k in range(deck.size() - 1, 0, -1):
				var j := rng.randi() % (k + 1)
				var was := deck[k]
				deck[k] = deck[j]
				deck[j] = was
		var p: Vector3 = spot[0]
		var room := _room_at(spots, i)
		var pick := deck.size() - 1
		var small := pick
		while pick >= 0 and _half[deck[pick]] > room:
			if _half[deck[pick]] < _half[deck[small]]:
				small = pick
			pick -= 1
		if pick < 0:
			pick = small
		var kind: int = deck[pick]
		deck.remove_at(pick)
		var s := City.slope_at(p.x, p.z)
		var up := Vector3(-s.x, 1.0, -s.y).normalized()
		var f := Vector3(sin(spot[1]), 0, cos(spot[1])).slide(up).normalized()
		_xf.append(Transform3D(Basis(up.cross(f), up, f), p))
		_kind.append(kind)
		var plain: bool = kinds[kind] in Car.USUAL or kinds[kind].begins_with("generic")
		_paint.append(COLOURS[rng.randi() % COLOURS.size()] if plain else Car.AS_MADE)
		_gone.append(0)
		_rows.append(PackedFloat32Array())
		var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not _cells.has(c):
			_cells[c] = []
		(_cells[c] as Array).append(i)
	_rel.resize(kinds.size())
	_box.resize(kinds.size())
	_lift.resize(kinds.size())
	_lift.fill(NAN)


## half the length a car may have in place i, so that people can still pass between it and the ones before and behind it
func _room_at(spots: Array, i: int) -> float:
	var p: Vector3 = spots[i][0]
	var f := Vector2(sin(spots[i][1]), cos(spots[i][1]))
	var room := 9.0
	var q := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for j: int in _near.get(q + Vector2i(dx, dz), []):
				if j == i:
					continue
				var d := Vector2(spots[j][0].x - p.x, spots[j][0].z - p.z)
				if absf(d.cross(f)) > 1.9:
					continue
				var other: float = _half[_kind[j]] if j < i else 2.3
				room = minf(room, absf(d.dot(f)) - WALK - other)
	return room


## the places nearest to where the player begins: the first is kept for the player's own car, the next get the stock
func fill(at: Vector3) -> int:
	var order := range(_xf.size())
	order.sort_custom(func(a, b): return _xf[a].origin.distance_squared_to(at) < _xf[b].origin.distance_squared_to(at))
	if order.is_empty():
		return -1
	_gone[order[0]] = 1
	var want := {}
	var left := Phone.kerb() if Phone.on() else STOCK
	for t in 6:
		for k in kinds.size():
			var most: int = mini(OFTEN.get(kinds[k], 2), 6)
			if t < most and left > 0:
				want[k] = want.get(k, 0) + 1
				left -= 1
	for i: int in order.slice(1):
		var k := _kind[i]
		if want.get(k, 0) > 0:
			want[k] -= 1
			var c := Car.create(kinds[k], -1, _paint[i])
			if c == null:
				continue
			c.process_mode = Node.PROCESS_MODE_PAUSABLE
			main.add_child(c)
			# set down on its wheels and left to settle on its springs for a moment, then held still
			var xf := _xf[i]
			xf.origin += Vector3(0, 0.12, 0)
			c.global_transform = xf
			c.reset_physics_interpolation()
			c.idle()
			main.cars.append(c)
			main.parked.append(c)
			_real[i] = c
			if c._far and _rel[k] == null:
				_rel[k] = c.global_transform.affine_inverse() * c._far.global_transform
				_box[k] = Vector3(c.half_width * 0.97, c.length * 0.49, CityShade.tall(c))
	_build()
	return order[0]


## the copies: the far mesh of every model, and the same corners with fewer triangles
func _build() -> void:
	for k in kinds.size():
		var mesh := load("res://cars_far/" + kinds[k] + ".res") as ArrayMesh
		var thin: Array = (mesh.get("_surfaces") as Array)[0].get("lods", [])       # [detail, corners, detail, corners]
		var arr := mesh.surface_get_arrays(0)
		var lists: Array = [arr[Mesh.ARRAY_INDEX]]
		for l in range(1, thin.size(), 2):
			var raw: PackedByteArray = thin[l]
			var ix := PackedInt32Array()
			if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65536:
				ix.resize(raw.size() / 2)
				for q in ix.size():
					ix[q] = raw.decode_u16(q * 2)
			else:
				ix = raw.to_int32_array()
			lists.append(ix)
		while lists.size() < 3:
			lists.append(lists[-1])
		if _rel[k] == null:
			_rel[k] = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
			var b := mesh.get_aabb().size
			_box[k] = Vector3(b.z * 0.44, b.x * 0.49, b.y)
		var row: Array = []
		var nt: Array = []
		for l in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = mesh if l == 0 else _thin(arr, lists[l])
			mm.instance_count = ROOM[l]
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = main.city.mats.kerb
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-3000, -300, -3000), Vector3(6000, 900, 6000))
			mi.visible = false
			add_child(mi)
			row.append(mi)
			nt.append((lists[l] as PackedInt32Array).size() / 3)
		_mm.append(row)
		_n_tris.append(nt)
	_shade = MultiMesh.new()
	_shade.transform_format = MultiMesh.TRANSFORM_3D
	_shade.use_colors = true
	_shade.use_custom_data = true
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	_shade.mesh = p
	_shade.instance_count = 128
	_shade.visible_instance_count = 0
	var si := MultiMeshInstance3D.new()
	si.multimesh = _shade
	si.material_override = main.city.mats.shade
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	si.layers = RoadMirror.LAYER_NO_MIRROR
	si.custom_aabb = AABB(Vector3(-3000, -300, -3000), Vector3(6000, 900, 6000))
	add_child(si)


static func _thin(arr: Array, ix: PackedInt32Array) -> ArrayMesh:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var at := PackedInt32Array()
	at.resize(v.size())
	at.fill(-1)
	var v2 := PackedVector3Array()
	var n2 := PackedVector3Array()
	var c2 := PackedColorArray()
	var i2 := PackedInt32Array()
	for q in ix:
		if at[q] < 0:
			at[q] = v2.size()
			v2.append(v[q])
			n2.append(n[q])
			c2.append(c[q])
		i2.append(at[q])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v2
	out[Mesh.ARRAY_NORMAL] = n2
	out[Mesh.ARRAY_COLOR] = c2
	out[Mesh.ARRAY_INDEX] = i2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


func _around(p: Vector3, r: float) -> Array:
	var out := []
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for z in range(floori((p.z - r) / CELL), floori((p.z + r) / CELL) + 1):
			var c: Variant = _cells.get(Vector2i(x, z))
			if c != null:
				out.append_array(c)
	return out


## ten times a second: which places have a real car
func step() -> void:
	_tick += 1
	if _tick % 6 != 0:
		return
	if main.car:
		_last = main.car
	var focus: Vector3 = main.car.global_position if main.car else main.hero.global_position
	var run := Vector3.ZERO
	if main.car:
		run = main.car.linear_velocity * 0.9
		run.y = 0.0
	# a car somebody got into, pushed or hit is an ordinary car from now on
	for i: int in _real.keys():
		var c: Car = _real[i]
		if not is_instance_valid(c):
			_real.erase(i)
			_gone[i] = 1
			_dirty = true
			continue
		if not c.has_meta("sat"):
			if c.freeze:
				c.set_meta("sat", true)
				if is_nan(_lift[_kind[i]]):
					_lift[_kind[i]] = clampf((c.global_position - _xf[i].origin).dot(_xf[i].basis.y), -0.15, 0.15)
			continue
		if c == main.car or c.driver != null or (main.seat and main.seat.car == c) or c.damage > 0.0 \
				or c.global_position.distance_squared_to(_xf[i].origin) > 0.12:
			_real.erase(i)
			_gone[i] = 1
			_out.append(c)
			_dirty = true
	var most: int = [4, 5, 6, 10, 14][main.quality]
	if main._light():
		most = mini(most, 5)
	var far := REAL_FAR
	var near: Array = []
	var b := focus + run
	for i in _around((focus + b) * 0.5, far + run.length() * 0.5):
		if _gone[i]:
			continue
		var q := _xf[i].origin
		var d := q.distance_to(Geometry3D.get_closest_point_to_segment(q, focus, b))
		if _real.has(i):
			d -= 3.0
		if d < far:
			near.append([d + q.distance_to(focus) * 0.3, i])        # of a row, the ones one comes to first
	near.sort_custom(func(x, y): return x[0] < y[0])
	var rest := near.slice(most)
	if near.size() > most:
		near.resize(most)
	var keep := {}
	for e: Array in near:
		keep[e[1]] = true
	for i: int in _real.keys():
		var c: Car = _real[i]
		if not keep.has(i) and c.has_meta("sat") and (near.size() >= most or _xf[i].origin.distance_to(focus) > far + 4.0):
			_real.erase(i)
			_stow(c)
			_dirty = true
	var budget := 3 if run.length_squared() > 100.0 else 1
	for e: Array in near:
		if budget <= 0:
			break
		if not _real.has(e[1]) and _set_out(e[1]):
			budget -= 1
			_dirty = true
	held = _real.size()
	for e: Array in near:
		if not _real.has(e[1]):
			rest.push_front(e)
	_block(rest.slice(0, 24))
	_give_back(focus)
	loose.clear()
	var here := {}
	for c: Car in _real.values():
		here[c] = true
	for c: Car in main.cars:
		if is_instance_valid(c) and c.visible and not here.has(c):
			loose.append(c)


## what stands there only as a copy is solid too
func _block(l: Array) -> void:
	var want := {}
	for e: Array in l:
		want[e[1]] = true
	for i: int in _blocked.keys():
		if not want.has(i):
			var b: StaticBody3D = _blocked[i]
			_blocked.erase(i)
			b.process_mode = Node.PROCESS_MODE_DISABLED
			_blocks.append(b)
	for i: int in want:
		if _blocked.has(i):
			continue
		var b: StaticBody3D = _blocks.pop_back() if not _blocks.is_empty() else null
		if b == null:
			b = StaticBody3D.new()
			b.name = "Parked"
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			b.add_child(cs)
			add_child(b)
		var x: Vector3 = _box[_kind[i]]
		var sh := b.get_child(0) as CollisionShape3D
		(sh.shape as BoxShape3D).size = Vector3(x.x * 1.9, x.z * 0.8, x.y * 1.96)
		sh.position = Vector3.UP * x.z * 0.55
		b.global_transform = _xf[i]
		b.process_mode = Node.PROCESS_MODE_INHERIT
		_blocked[i] = b


func _stow(c: Car) -> void:
	c.freeze = true
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c.global_position = Vector3(40.0 * kinds.find(c.model_id), -640.0, 12.0 * (_tick % 97))
	c.reset_physics_interpolation()
	var k := kinds.find(c.model_id)
	if not _stock.has(k):
		_stock[k] = []
	(_stock[k] as Array).append(c)


func _set_out(i: int) -> bool:
	var k := _kind[i]
	for o: Car in get_tree().get_nodes_in_group(&"car"):          # (somebody else's car has come to stand there)
		if o.visible and o.global_position.distance_squared_to(_xf[i].origin) < 12.0:
			_gone[i] = 1
			_dirty = true
			return false
	var wait: Array = _stock.get(k, [])
	if wait.is_empty():
		return false
	var pick := 0
	for n in wait.size():
		if (wait[n] as Car).paint_color == _paint[i]:
			pick = n
	var c: Car = wait.pop_at(pick)
	if c.paint_color != _paint[i]:
		c.repaint(_paint[i] if _paint[i].a > 0.0 else Car.shown_paint(c.model_id, _paint[i]))
		c.paint_color = _paint[i]
	c.global_transform = _stands(i)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	c.visible = true
	c.freeze = true
	c.reset_physics_interpolation()
	c.idle()
	_real[i] = c
	return true


func _stands(i: int) -> Transform3D:
	var xf := _xf[i]
	var l := _lift[_kind[i]]
	xf.origin += xf.basis.y * (0.0 if is_nan(l) else l)
	return xf


static func _hurt(c: Car) -> bool:
	var d := c.get_node_or_null("Damage") as CarDamage
	return c.damage > 0.0 or c.engine_wear > 0.0 or (d != null and d._state != 0)


## a car of the stock that the player left behind far away goes back to it, mended
func _give_back(focus: Vector3) -> void:
	for c: Car in _out:
		if not is_instance_valid(c) or not c in main.cars:
			_out.erase(c)
			return
		if c == main.car or c == _last or c.driver != null or c in main.parked.slice(0, 1) or c.global_position.distance_to(focus) < 230.0:
			continue
		_out.erase(c)
		if _hurt(c):
			c.repair()
		if Police.Chase.is_spiked(c):
			Police.Chase.unspike(c)
		_stow(c)
		return


func _process(_dt: float) -> void:
	var cam: Camera3D = main.cam
	if cam == null or _mm.is_empty():
		return
	var eye := cam.global_position
	var way := -cam.global_basis.z
	if not _dirty and eye.distance_squared_to(_eye) < 4.0 and way.dot(_way) > 0.990:
		return
	_eye = eye
	_way = way
	_dirty = false
	_show(cam)


func _row(i: int) -> PackedFloat32Array:
	var k := _kind[i]
	var t: Transform3D = _stands(i) * (_rel[k] as Transform3D)
	var p := Car.shown_paint(kinds[k], _paint[i]).srgb_to_linear()
	var b := t.basis
	var r := PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y,
		b.x.z, b.y.z, b.z.z, t.origin.z, 1.0, 1.0, 1.0, 1.0, p.r, p.g, p.b, 1.0])
	if not is_nan(_lift[k]):
		_rows[i] = r
	return r


func _show(cam: Camera3D) -> void:
	var on: bool = main.city.visible
	var lists: Array = []
	for k in kinds.size():
		lists.append([PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()])
	var shade := PackedFloat32Array()
	drawn = 0
	tris = 0
	if on:
		var far := minf(Car.draw_range + 40.0, 190.0)
		var side := cos(minf(deg_to_rad(cam.fov * 0.5) * 1.9, 1.35) + 0.16)
		var flat := Vector3(_way.x, 0, _way.z)
		var tilt := flat.length()
		flat = flat.normalized()
		var s0: float = LODS[0] if main.quality > 0 else 8.0
		var s1: float = LODS[1] if main.quality > 0 else 30.0
		var dim := 45.0 if main.quality == 0 else 90.0
		for i in _around(_eye, far):
			if _gone[i] or _real.has(i):
				continue
			var to := _xf[i].origin - _eye
			var d := to.length()
			if d > far or (d > 9.0 and tilt > 0.35 and Vector3(to.x, 0, to.z).normalized().dot(flat) < side):
				continue
			var l := 0 if d < s0 else 1 if d < s1 else 2
			var into: PackedFloat32Array = lists[_kind[i]][l]
			if into.size() >= ROOM[l] * ROW:
				continue
			var row: PackedFloat32Array = _rows[i]
			into.append_array(row if row.size() else _row(i))
			lists[_kind[i]][l] = into
			drawn += 1
			if d < dim and shade.size() < 128 * ROW:
				var t := _xf[i]
				var b := t.basis
				var x: Vector3 = _box[_kind[i]]
				shade.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y,
					b.x.z, b.y.z, b.z.z, t.origin.z, 1.0, 1.0, 1.0, 1.0, x.x, x.y, x.z, 0.0]))
	for k in kinds.size():
		for l in 3:
			var f: PackedFloat32Array = lists[k][l]
			var mi: MultiMeshInstance3D = _mm[k][l]
			var n := f.size() / ROW
			mi.visible = n > 0
			if n == 0:
				continue
			tris += n * int(_n_tris[k][l])
			f.resize(ROOM[l] * ROW)
			mi.multimesh.buffer = f
			mi.multimesh.visible_instance_count = n
	var m := shade.size() / ROW
	_shade.visible_instance_count = m
	if m > 0:
		shade.resize(128 * ROW)
		_shade.buffer = shade
		_shade.visible_instance_count = m
