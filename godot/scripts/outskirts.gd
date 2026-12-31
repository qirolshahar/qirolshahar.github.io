class_name Outskirts
extends RefCounted
## The quarters round the city, seen over its walls, from its bridges and hills: rows of houses with their yards, gates and
## sheds along narrow streets, here and there blocks of flats, further out gardens and fields. Nobody gets there, so all of
## it is worked out once (tools/samarkand/outskirts.gd) and stands in one light file, models/samarkand/outskirts.res:
## for every square of 400 m what stands there, the shadows it throws, and where its trees are.

const FILE := "res://models/samarkand/outskirts.res"
const CELL := 20.0
const REGION := 240.0                        ## metres in which the streets run one way
const PIECE := 400.0
const WIDE := 15.6                           ## a plot along its street
const DEEP := 17.0
const LANE := 5.4
enum { WALL, ROOF, FENCE, FLATS, GATE, YARD, STREET }
const PAINT := [Color(0.725, 0.684, 0.601), Color(0.684, 0.62, 0.485), Color(0.577, 0.464, 0.295), Color(0.502, 0.383, 0.227),
	Color(0.583, 0.443, 0.256), Color(0.753, 0.739, 0.691), Color(0.408, 0.213, 0.116), Color(0.453, 0.433, 0.383),
	Color(0.705, 0.639, 0.524), Color(0.577, 0.464, 0.295), Color(0.678, 0.524, 0.249), Color(0.626, 0.403, 0.141),
	Color(0.684, 0.513, 0.374), Color(0.62, 0.342, 0.227), Color(0.422, 0.547, 0.62), Color(0.474, 0.577, 0.438)]
const SLATE := [Color(0.27, 0.262, 0.25), Color(0.32, 0.31, 0.29), Color(0.23, 0.22, 0.21), Color(0.29, 0.275, 0.25), Color(0.36, 0.345, 0.32)]
const METAL := [Color(0.271, 0.037, 0.031), Color(0.374, 0.058, 0.046), Color(0.22, 0.058, 0.036), Color(0.024, 0.124, 0.071),
	Color(0.066, 0.213, 0.126), Color(0.042, 0.134, 0.295), Color(0.128, 0.245, 0.403), Color(0.231, 0.308, 0.365),
	Color(0.333, 0.383, 0.412), Color(0.458, 0.491, 0.502), Color(0.172, 0.213, 0.249), Color(0.408, 0.333, 0.22)]
const SUN := Vector3(0.6862, 0.6293, 0.3649)


class Piece:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var i := PackedInt32Array()

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		if not n.is_empty():
			arr[Mesh.ARRAY_NORMAL] = n
			arr[Mesh.ARRAY_COLOR] = c
			arr[Mesh.ARRAY_TEX_UV] = a
			arr[Mesh.ARRAY_TEX_UV2] = b
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, 0 if n.is_empty() else Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		return m


var city: City
var rng := RandomNumberGenerator.new()
var houses := {}
var shades := {}
var trees := {}
var count := [0, 0, 0]
var _d := PackedFloat32Array()               ## metres to the city from every square of 20 m
var _x0 := 0.0
var _z0 := 0.0
var _nx := 0
var _nz := 0
var _p: Piece
var _s: Piece
var _o := Vector2.ZERO                       ## the plot's middle, its way along the street and away from it
var _u := Vector2.RIGHT
var _w := Vector2.DOWN
var _seed := 0.0


func grow(c: City) -> SamData:
	city = c
	rng.seed = 417
	_measure()
	var lie := FastNoiseLite.new()
	lie.seed = 5
	lie.frequency = 1.0 / 300.0
	lie.fractal_octaves = 2
	for rj in ceili(_nz * CELL / REGION):
		for ri in ceili(_nx * CELL / REGION):
			_region(Vector2(_x0 + (ri + 0.5) * REGION, _z0 + (rj + 0.5) * REGION), lie)
	var out := SamData.new()
	for k: Vector2i in houses:
		out.kinds.append("house")
		out.origins.append(Vector3.ZERO)
		out.meshes.append((houses[k] as Piece).mesh())
		if shades.has(k):
			out.kinds.append("shadow")
			out.origins.append(Vector3.ZERO)
			out.meshes.append((shades[k] as Piece).mesh())
	out.more = {"trees": trees}
	return out


func _measure() -> void:
	var from := Vector2(City.X0, City.Z0)
	for q in City.ring:
		from = from.min(q)
	_x0 = floorf((from.x - 460.0) / REGION) * REGION
	_z0 = floorf((from.y - 460.0) / REGION) * REGION
	_nx = ceili((City.X1 + City.RIM - _x0) / CELL)
	_nz = ceili((City.Z1 + City.RIM - _z0) / CELL)
	_d.resize(_nx * _nz)
	for j in _nz:
		for i in _nx:
			_d[j * _nx + i] = 0.0 if City.inside(_x0 + (i + 0.5) * CELL, _z0 + (j + 0.5) * CELL) else 1e6
	for turn in 2:
		for q in _nx * _nz:
			var k := q if turn == 0 else _nx * _nz - 1 - q
			var i := k % _nx
			var j := k / _nx
			var s := -1 if turn == 0 else 1
			var m := _d[k]
			if i + s >= 0 and i + s < _nx:
				m = minf(m, _d[k + s] + CELL)
			if j + s >= 0 and j + s < _nz:
				m = minf(m, _d[k + s * _nx] + CELL)
				if i > 0:
					m = minf(m, _d[k + s * _nx - 1] + CELL * 1.414)
				if i < _nx - 1:
					m = minf(m, _d[k + s * _nx + 1] + CELL * 1.414)
			_d[k] = m


func _away(p: Vector2) -> float:
	var a := (p - Vector2(_x0, _z0)) / CELL - Vector2(0.5, 0.5)
	var i := clampi(floori(a.x), 0, _nx - 2)
	var j := clampi(floori(a.y), 0, _nz - 2)
	var t := (a - Vector2(i, j)).clamp(Vector2.ZERO, Vector2.ONE)
	var k := j * _nx + i
	return lerpf(lerpf(_d[k], _d[k + 1], t.x), lerpf(_d[k + _nx], _d[k + _nx + 1], t.x), t.y)


func _free(p: Vector2, r: float) -> bool:
	for q: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r) * 0.71, Vector2(-r, r) * 0.71, Vector2(r, -r) * 0.71, Vector2(-r, -r) * 0.71]:
		if City.inside(p.x + q.x, p.y + q.y):
			return false
	for k in city.gates:
		var l: Vector3 = (city.gates[k] as Transform3D).affine_inverse() * Vector3(p.x, 0, p.y)
		if absf(l.x) < 58.0 + r and l.z < 34.0 + r and l.z > -90.0 - r:
			return false
	if p.y < City.Z0 and city._by_hill_road(p.x, p.y) < 28.0 + r:     # (they line the road out as they do in the real place)
		return false
	return City.slope_at(p.x, p.y).length() < 0.27


func _region(mid: Vector2, lie: FastNoiseLite) -> void:
	var near := _away(mid)
	if near > City.RIM or near <= 0.0 and _away(mid + Vector2(120, 120)) <= 0.0 and _away(mid - Vector2(120, 120)) <= 0.0 \
			and _away(mid + Vector2(120, -120)) <= 0.0 and _away(mid - Vector2(120, -120)) <= 0.0:
		return
	# the streets run along the city's edge near by, any way further out
	var up := Vector2(_away(mid + Vector2(60, 0)) - _away(mid - Vector2(60, 0)), _away(mid + Vector2(0, 60)) - _away(mid - Vector2(0, 60)))
	var w := up.normalized() if up.length() > 30.0 and near < 330.0 else Vector2.from_angle(rng.randf() * TAU)
	var u := Vector2(-w.y, w.x)
	var flats := rng.randf() < 0.10 and near > 50.0 and near < 460.0
	var half := REGION * 0.5 - 9.0
	if flats:
		for j in range(-3, 4):
			for i in range(-2, 3):
				var p := mid + u * (i * 52.0) + w * (j * 40.0)
				if absf(p.x - mid.x) < half - 18.0 and absf(p.y - mid.y) < half - 18.0 and _free(p, 27.0) and rng.randf() < 0.9:
					_start(p, u, w)
					_flat_block()
		return
	var pair := 2.0 * DEEP + LANE
	for j in range(-5, 6):
		for side: float in [1.0, -1.0]:
			for i in range(-11, 12):
				var p := mid + u * (i * WIDE) + w * (j * pair + side * (LANE + DEEP) * 0.5)
				if absf(p.x - mid.x) > half or absf(p.y - mid.y) > half or posmod(i, 9) == 4:
					continue
				var d := _away(p)
				if d > City.RIM - 30.0 or d < 9.0:
					continue
				var thick := lie.get_noise_2d(p.x, p.y) * 0.5 + 0.5
				var lives := rng.randf() < 0.94 if d < 130.0 else thick > lerpf(0.38, 0.72, minf((d - 130.0) / 480.0, 1.0)) and rng.randf() < 0.92
				if not lives:
					# a garden, or a field with a tree at its edge
					if rng.randf() < 0.045 and _free(p, 4.0):
						_tree(p, rng.randf_range(0.55, 0.95))
					continue
				if not _free(p, 12.0):
					continue
				_start(p, u * side, w * side)
				_plot(d)


func _start(p: Vector2, u: Vector2, w: Vector2) -> void:
	_o = p
	_u = u if rng.randf() < 0.5 else -u
	_w = w
	_seed = rng.randf()
	var key := Vector2i(floori(p.x / PIECE), floori(p.y / PIECE))
	if not houses.has(key):
		houses[key] = Piece.new()
		shades[key] = Piece.new()
	_p = houses[key]
	_s = shades[key]


func _tree(p: Vector2, tall: float) -> void:
	var key := Vector2i(floori(p.x / (PIECE * 2.0)), floori(p.y / (PIECE * 2.0)))
	if not trees.has(key):
		trees[key] = PackedFloat32Array()
	trees[key].append_array([p.x, City.hy(p.x, p.y) - 0.1, p.y, tall, rng.randf()])
	count[2] += 1


# ---------------------------------------------------------------- one plot
func _g(x: float, z: float) -> Vector3:
	var q := _o + _u * x + _w * z
	return Vector3(q.x, City.hy(q.x, q.y), q.y)


func _quad(q: Array, nrm: Vector3, col: Color, uv: Array, kind: int) -> void:
	var k := _p.v.size()
	for t in 4:
		_p.v.append(q[t])
		_p.n.append(nrm)
		_p.c.append(col)
		_p.a.append(uv[t])
		_p.b.append(Vector2(_seed, kind))
	_p.i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])


func _tri(q: Array, nrm: Vector3, col: Color, uv: Array, kind: int) -> void:
	var k := _p.v.size()
	for t in 3:
		_p.v.append(q[t])
		_p.n.append(nrm)
		_p.c.append(col)
		_p.a.append(uv[t])
		_p.b.append(Vector2(_seed, kind))
	_p.i.append_array([k, k + 1, k + 2])


## an upright piece from one place on the ground to another
func _upright(a: Vector2, b: Vector2, tall: float, col: Color, kind: int) -> void:
	var p := _g(a.x, a.y)
	var q := _g(b.x, b.y)
	var l := a.distance_to(b)
	var way := (q - p) * Vector3(1, 0, 1)
	var low := Vector3(0, 0.3, 0)
	_quad([p - low, q - low, q + Vector3(0, tall, 0), p + Vector3(0, tall, 0)], way.cross(Vector3.UP).normalized(), col,
		[Vector2(0, -0.3), Vector2(l, -0.3), Vector2(l, tall), Vector2(0, tall)], kind)


## four walls and a roof; the plot's own metres; gives back the floor's height
func _house(x0: float, z0: float, x1: float, z1: float, tall: float, rise: float, over: float, paint: Color, tiles: Color, kind := WALL) -> float:
	var at := [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]
	var foot := []
	var level := -INF
	for c: Vector2 in at:
		foot.append(_g(c.x, c.y))
		level = maxf(level, foot[-1].y)
	level += 0.1
	var top := level + tall
	for t in 4:
		var a: Vector3 = foot[t]
		var b: Vector3 = foot[(t + 1) % 4]
		var l: float = at[t].distance_to(at[(t + 1) % 4])
		var n := maxf(roundf(l / (3.0 if kind == FLATS else 2.7)), 1.0)
		var out := ((b - a) * Vector3(1, 0, 1)).cross(Vector3.UP).normalized()
		if out.dot((a + b) * 0.5 - (foot[0] + foot[2]) * 0.5) < 0.0:
			out = -out
		_quad([a - Vector3(0, 0.4, 0), b - Vector3(0, 0.4, 0), Vector3(b.x, top, b.z), Vector3(a.x, top, a.z)], out, paint,
			[Vector2(0, a.y - 0.4 - level), Vector2(n, b.y - 0.4 - level), Vector2(n, tall), Vector2(0, tall)], kind)
	var mid := Vector2(x0 + x1, z0 + z1) * 0.5
	var h := Vector2(x1 - x0, z1 - z0) * 0.5 + Vector2(over, over)
	var up := func(x: float, z: float, y: float) -> Vector3:
		var q := _o + _u * (mid.x + x) + _w * (mid.y + z)
		return Vector3(q.x, y, q.y)
	var edge := top - 0.06
	if rise <= 0.0:
		_quad([up.call(-h.x, -h.y, edge), up.call(h.x, -h.y, edge), up.call(h.x, h.y, edge), up.call(-h.x, h.y, edge)], Vector3.UP, tiles,
			[Vector2(0, 0), Vector2(2.0 * h.x, 0), Vector2(2.0 * h.x, 2.0 * h.y), Vector2(0, 2.0 * h.y)], ROOF)
	else:
		var long := h.x >= h.y                                           # (the ridge runs along the longer side)
		var a := h.x if long else h.y
		var b := h.y if long else h.x
		var hip := rng.randf() < 0.62 or tall > 4.0
		var r := a - b if hip else a
		var e := func(s: float, t: float, y: float) -> Vector3: return up.call(s, t, y) if long else up.call(t, s, y)
		var ax := Vector3(_u.x, 0, _u.y) if long else Vector3(_w.x, 0, _w.y)
		var az := Vector3(_w.x, 0, _w.y) if long else Vector3(_u.x, 0, _u.y)
		var slope := sqrt(b * b + rise * rise)
		for s: float in [1.0, -1.0]:
			_quad([e.call(-a, s * b, edge), e.call(a, s * b, edge), e.call(r, 0.0, edge + rise), e.call(-r, 0.0, edge + rise)],
				(az * s * rise + Vector3.UP * b).normalized(), tiles, [Vector2(-a, 0), Vector2(a, 0), Vector2(r, slope), Vector2(-r, slope)], ROOF)
			if hip:
				_tri([e.call(s * a, -b, edge), e.call(s * a, b, edge), e.call(s * r, 0.0, edge + rise)], (ax * s * rise + Vector3.UP * b).normalized(), tiles,
					[Vector2(-b, 0), Vector2(b, 0), Vector2(0, slope)], ROOF)
			else:
				_tri([e.call(s * (a - over), -b + over, edge), e.call(s * (a - over), b - over, edge), e.call(s * (a - over), 0.0, edge + rise * 0.93)], ax * s, paint * 0.9,
					[Vector2(0, 4.6), Vector2(0, 4.6), Vector2(0, 5.6)], WALL)
	# its shadow on the ground
	var high := tall + maxf(rise, 0.0) * 0.45
	var pts := PackedVector2Array()
	for c: Vector3 in foot:
		pts.append(Vector2(c.x, c.z))
		pts.append(Vector2(c.x, c.z) - Vector2(SUN.x, SUN.z) / SUN.y * (high + level - c.y))
	var hull := Geometry2D.convex_hull(pts)
	var k := _s.v.size()
	for q in hull.size() - 1:
		_s.v.append(Vector3(hull[q].x, City.hy(hull[q].x, hull[q].y) + 0.12, hull[q].y))
		if q > 1:
			_s.i.append_array([k, k + q - 1, k + q])
	return level


func _flat_block() -> void:
	var t := 0.86 + rng.randf() * 0.28
	var paint := Color(0.46, 0.44, 0.40) * t if rng.randf() < 0.7 else Color(0.47, 0.40, 0.31) * t
	_house(-22.0, -6.0, 22.0, 6.0, 15.6 if rng.randf() < 0.6 else 12.6, 0.0, 0.15, paint, Color(0.20, 0.19, 0.18), FLATS)
	count[1] += 1
	for i in 3:
		if rng.randf() < 0.6:
			var q := _o + _u * rng.randf_range(-22.0, 22.0) + _w * rng.randf_range(-15.0, -11.0)
			_tree(q, rng.randf_range(0.6, 0.95))


func _plot(d: float) -> void:
	count[0] += 1
	var t := 0.84 + rng.randf() * 0.30
	var paint: Color = PAINT[rng.randi() % PAINT.size()] * t
	var tiles: Color = (METAL[rng.randi() % METAL.size()] if rng.randf() < 0.72 else SLATE[rng.randi() % SLATE.size()]) * (0.85 + rng.randf() * 0.3)
	var fence: Color = (PAINT[2 + rng.randi() % 5] as Color) * (0.78 + rng.randf() * 0.3)
	var a := WIDE * 0.5
	var b := DEEP * 0.5
	# the ground: the yard and half of the street before it
	var floor_ := Color(0.27, 0.245, 0.205) * t if rng.randf() < 0.55 else Color(0.29, 0.28, 0.26) * t
	_quad([_g(-a, -b), _g(a, -b), _g(a, b), _g(-a, b)], Vector3.UP, floor_, [Vector2(-a, -b), Vector2(a, -b), Vector2(a, b), Vector2(-a, b)], YARD)
	if d < 300.0:
		_quad([_g(-a, -b - LANE * 0.5), _g(a, -b - LANE * 0.5), _g(a, -b), _g(-a, -b)], Vector3.UP, Color(0.155, 0.148, 0.138),
			[Vector2(-a, 0), Vector2(a, 0), Vector2(a, LANE * 0.5), Vector2(-a, LANE * 0.5)], STREET)
	var near := d < 160.0
	var way := rng.randf()
	var gate: Color = [Color(0.055, 0.10, 0.075), Color(0.10, 0.055, 0.035), Color(0.045, 0.075, 0.115), Color(0.13, 0.125, 0.12), Color(0.17, 0.10, 0.05)][rng.randi() % 5]
	if way < 0.34:
		# the house along the street, the gate beside it
		var x := rng.randf_range(1.5, 3.4)
		_house(-a + 0.1, -b, x, -b + rng.randf_range(6.4, 7.6), rng.randf_range(3.1, 3.7), rng.randf_range(1.4, 2.0), 0.45, paint, tiles)
		_upright(Vector2(x, -b), Vector2(x + 0.7, -b), 2.3, fence, FENCE)
		_upright(Vector2(x + 0.7, -b), Vector2(x + 3.7, -b), 2.35, gate, GATE)
		_upright(Vector2(x + 3.7, -b), Vector2(a, -b), 2.3, fence, FENCE)
		if near:
			_house(-a + 0.2, b - 3.6, rng.randf_range(-3.5, 1.0), b - 0.2, 2.4, 0.0, 0.2, fence, SLATE[rng.randi() % 5] * 0.8)
	elif way < 0.60:
		# over the whole width, one drives in through it
		_house(-a + 0.1, -b, a - 0.1, -b + rng.randf_range(6.0, 7.2), rng.randf_range(3.2, 3.8), rng.randf_range(1.4, 1.9), 0.45, paint, tiles)
		var x := rng.randf_range(1.6, 3.8)
		_upright(Vector2(x, -b - 0.07), Vector2(x + 3.0, -b - 0.07), 2.5, gate, GATE)
		if near:
			_house(a - 5.2, 0.5, a - 0.2, b - 0.2, 2.7, 0.0, 0.25, paint, tiles)
	elif way < 0.86:
		# at the back of the yard
		var x := rng.randf_range(-4.5, 1.0)
		_upright(Vector2(-a, -b), Vector2(x, -b), 2.3, fence, FENCE)
		_upright(Vector2(x, -b), Vector2(x + 3.1, -b), 2.4, gate, GATE)
		_upright(Vector2(x + 3.1, -b), Vector2(a, -b), 2.3, fence, FENCE)
		_house(-a + 0.3, rng.randf_range(0.6, 2.0), a - rng.randf_range(0.3, 2.6), b - 0.1, rng.randf_range(3.1, 3.7), rng.randf_range(1.5, 2.1), 0.5, paint, tiles)
	else:
		# a new house of two floors
		var x := rng.randf_range(0.8, 2.8)
		_house(-a + 0.2, -b + 0.3, x, 0.6, 6.5, 2.0, 0.5, PAINT[[0, 1, 5, 8][rng.randi() % 4]] * t, METAL[rng.randi() % METAL.size()])
		_upright(Vector2(x, -b), Vector2(x + 0.8, -b), 2.6, paint, FENCE)
		_upright(Vector2(x + 0.8, -b), Vector2(x + 4.1, -b), 2.6, gate, GATE)
		_upright(Vector2(x + 4.1, -b), Vector2(a, -b), 2.6, paint, FENCE)
	if near:
		_upright(Vector2(a, -b), Vector2(a, b), 2.1, fence, FENCE)
	_upright(Vector2(-a, b), Vector2(a, b), 2.1, fence, FENCE)
	if rng.randf() < 0.36:
		_tree(_o + _u * rng.randf_range(-4.0, 5.0) + _w * rng.randf_range(1.0, 5.5) * (-0.6 if way >= 0.60 and way < 0.86 else 1.0), rng.randf_range(0.42, 0.78))
