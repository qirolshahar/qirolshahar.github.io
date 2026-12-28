class_name Relief
extends Node3D
## The land around the city: hills that rise towards the mountains in the north, the Anhor canal running past the
## east side, and the ring road (Halqa yo'l) that climbs over the hills, crosses the canal on high bridges and is
## joined to the ends of the city's avenues by ramps. The city itself stays flat; everything here is outside it.

const R := 650.0             ## half size of the ring road's centre line: a square with round corners
const RC := 120.0            ## corner radius
const A := R - RC            ## half size of the square the corners are drawn around
const RW := 16.0             ## ring road width: two lanes each way
const CW := 12.0             ## ramp width: one lane each way
const EDGE := City.END + City.RH   ## the outer edge of the city's last road
const BLEND := 24.0          ## how far out the land eases from the city's edge height to its own
const BASE_Y := 7.0          ## the ring's height where the ramps meet it
const WATER_Y := -1.4
const BED_Y := -4.2
const STEP := 4.0            ## road sampling along its length, metres
const TS := 8.0              ## terrain grid spacing near the city
const TN := 351              ## terrain grid points per side: TS * (TN - 1) = 2800 m
const FAR := 3600.0          ## the coarse far terrain reaches this far
const FS := 40.0
## the ring's height at each corner: hills of different heights so every side climbs and dips differently
const CORNER_H := {Vector2i(1, -1): 14.0, Vector2i(-1, -1): 9.0, Vector2i(1, 1): 12.0, Vector2i(-1, 1): 15.0}
const RAMP_T := [-270.0, 0.0, 270.0]   ## where the ramps meet each side: the ends of avenues 3, 6 and 9

var light := false
var heights := PackedFloat32Array()   ## TN * TN terrain heights, x fastest
var ring := PackedVector3Array()      ## ring centre line samples (closed loop), with height
var billboards: Array = []           ## [board centre, ring index] of each ring billboard, for the screenshots
var ramps: Array = []                 ## [Vector3 start, Vector3 end] for each ramp, start at the city
var river := PackedVector2Array()     ## the canal's centre line (x, z)
var lamp_heads := PackedVector3Array()
var _noise := FastNoiseLite.new()
var _mats := {}
var _road_faces := PackedVector3Array()   ## collision triangles of roads, decks and barriers
var _pillars: Array = []                  ## Transform3D of bridge pillars (unit cylinder scaled)
var _lamps: Array = []
var _beams: Array = []                    ## Transform3D of the cross beams on top of each pair of pillars
var mtn := PackedVector3Array()          ## the mountain road's centre line, from the ring up to the lookout
var _mtn_ready := false
var _mtn_cells := {}                      ## Vector2i(cell) -> segment indices near it
var _rv_a := Vector2.ZERO                 ## the ravine the mountain road bridges: a line through _rv_a along _rv_d
var _rv_d := Vector2.RIGHT
var _rv_on := false


func build(city: City) -> void:
	var t0 := Time.get_ticks_msec()
	_noise.seed = 77
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / 900.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_make_materials(city)
	_make_river()
	_make_ring()
	_make_ramps()
	_make_mountain_road()
	_build_terrain()
	_build_far_terrain()
	_build_water()
	var boats: Node3D = preload("res://scripts/boats.gd").new()
	boats.name = "Boats"
	boats.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(boats)
	boats.setup(WATER_Y)
	_build_ring_road()
	_build_ramps()
	_build_mountain_road()
	_build_shirin_link()
	_build_pillars()
	_build_suspension()
	_build_lamps(city)
	_build_hill_sign()
	_build_ramp_signs()
	_build_billboards()
	_build_tower()
	_plant(city)
	_build_collision()
	print("RELIEF built in ", Time.get_ticks_msec() - t0, " ms, trees=", tree_count, " pillars=", _pillars.size(),
		" mountain road=", mtn.size() * int(STEP), "m top=", snappedf(mtn[mtn.size() - 1].y, 0.1) if mtn.size() > 0 else 0.0)


# ---------------------------------------------------------------- shapes
## the point of the ring's centre line nearest to p (x, z)
static func ring_near(p: Vector2) -> Vector2:
	var q := Vector2(clampf(p.x, -A, A), clampf(p.y, -A, A))
	var v := p - q
	var l := v.length()
	if l > 0.001:
		return q + v / l * RC
	if A - absf(p.x) < A - absf(p.y):
		return Vector2(R if p.x >= 0.0 else -R, p.y)
	return Vector2(p.x, R if p.y >= 0.0 else -R)


## distance from the ring's centre line, negative inside the ring
static func ring_sd(p: Vector2) -> float:
	var q := Vector2(clampf(p.x, -A, A), clampf(p.y, -A, A))
	var l := (p - q).length()
	if l > 0.001:
		return l - RC
	return -(RC + minf(A - absf(p.x), A - absf(p.y)))


## the ring road's height at a point of its centre line: level at the ramps, over small rises between them and up over
## a hill at each corner
static func ring_y(c: Vector2) -> float:
	var g := minf(absf(c.x), absf(c.y))
	var corner := Vector2i(1 if c.x >= 0.0 else -1, 1 if c.y >= 0.0 else -1)
	var bump := smoothstep(290.0, 480.0, g)
	var s := sin(clampf(g, 0.0, 270.0) * PI / 135.0)
	return BASE_Y + 2.5 * s * s * s * (1.0 - bump) + bump * float(CORNER_H[corner])


func _make_river() -> void:
	# from the mountains in the north, down past the east side of the city between it and the ring road, and away south
	for p in [Vector2(980, -3600), Vector2(820, -2500), Vector2(700, -1500), Vector2(630, -1000), Vector2(600, -720),
			Vector2(600, -400), Vector2(600, 400), Vector2(604, 720), Vector2(660, 1200), Vector2(800, 2100), Vector2(1000, 3600)]:
		river.append(p)


func _river_d(p: Vector2) -> float:
	var best := 1e9
	for i in river.size() - 1:
		var a := river[i]
		var b := river[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, (p - (a + ab * t)).length())
	return best


func _make_ring() -> void:
	var pts := PackedVector2Array()
	var corners := [[Vector2(A, -A), -PI / 2.0], [Vector2(A, A), 0.0], [Vector2(-A, A), PI / 2.0], [Vector2(-A, -A), PI]]
	var starts := [Vector2(-A, -R), Vector2(R, -A), Vector2(A, R), Vector2(-R, A)]
	var dirs := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	var n_side := int(round(2.0 * A / STEP))
	var n_arc := int(round(PI / 2.0 * RC / STEP))
	for k in 4:
		for i in n_side:
			pts.append(starts[k] + dirs[k] * (2.0 * A * i / n_side))
		for i in n_arc:
			var a: float = corners[k][1] + PI / 2.0 * i / n_arc
			pts.append(corners[k][0] + Vector2(cos(a), sin(a)) * RC)
	for p in pts:
		ring.append(Vector3(p.x, ring_y(p), p.y))


func _make_ramps() -> void:
	for side in 4:
		for t: float in RAMP_T:
			var out: Vector2
			var along: Vector2
			match side:
				0: out = Vector2(0, -1); along = Vector2(1, 0)
				1: out = Vector2(1, 0); along = Vector2(0, 1)
				2: out = Vector2(0, 1); along = Vector2(1, 0)
				_: out = Vector2(-1, 0); along = Vector2(0, 1)
			var a := along * t + out * EDGE
			var b := along * t + out * (R - RW / 2.0)
			ramps.append([Vector3(a.x, City.hy(a.x, a.y), a.y), Vector3(b.x, ring_y(along * t + out * R), b.y)])


func _ramp_y(r: Array, f: float) -> float:
	return lerpf(r[0].y, r[1].y, smoothstep(0.0, 1.0, f))


## the ground's height: flat in the city, the ring's embankment, the canal's banks and hills beyond
func height(x: float, z: float) -> float:
	var h0 := _native_height(x,z)
	if z > -658.0:
		return h0
	var cut := 1.0 - smoothstep(18.0, 200.0, absf(x + 270.0))
	var basin := smoothstep(1390.0, 1680.0, -z) * (1.0 - smoothstep(1960.0, 2350.0, absf(x - 170.0)))
	var bank := lerpf(road_level(-z)-0.65, -4.0, smoothstep(1580.0,1780.0,-z))
	return lerpf(h0, minf(h0,bank), maxf(cut,basin))

static func road_level(d: float) -> float:
	return 7.0 - 4.6*smoothstep(680.0,1540.0,d) - 2.16*smoothstep(2139.0,2210.0,d)

func _native_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	if maxf(absf(x), absf(z)) <= EDGE:
		return City.hy(x, z) - 0.03
	var sd := ring_sd(p)
	var h := 0.0
	if sd > 0.0:
		var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
		var n2 := _noise.get_noise_2d(x * 3.4 + 517.0, z * 3.4 - 211.0) * 0.5 + 0.5
		var north := smoothstep(-900.0, -2600.0, z)
		h = smoothstep(0.0, 110.0, sd) * (5.0 + 48.0 * pow(n2, 1.6) + 95.0 * n * smoothstep(80.0, 900.0, sd)) + north * (40.0 + 230.0 * n * n)
		for c in CORNER_H:
			var cp := Vector2(c.x, c.y) * R
			h += float(CORNER_H[c]) * 1.3 * exp(-(p - cp).length_squared() / (2.0 * 220.0 * 220.0)) * smoothstep(0.0, 50.0, sd)
		if _rv_on:
			h -= _ravine(p)
	if _mtn_ready and z < -620.0 and x > -260.0 and x < 640.0:
		h = _mtn_ground(p, h)
	# the ring road's embankment
	var yr := ring_y(ring_near(p))
	var w := 1.0 - smoothstep(RW / 2.0 + 5.0, RW / 2.0 + 48.0, absf(sd))
	h = lerpf(h, yr - 0.35, w)
	# the ramps' embankments
	var near_city := maxf(absf(x), absf(z)) < R + 40.0
	for r in (ramps if near_city else []):
		var a := Vector2(r[0].x, r[0].z)
		var b := Vector2(r[1].x, r[1].z)
		var ab := b - a
		var f := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var dc := (p - (a + ab * f)).length()
		if dc < CW / 2.0 + 26.0:
			var wr := 1.0 - smoothstep(CW / 2.0 + 3.0, CW / 2.0 + 24.0, dc)
			h = lerpf(h, _ramp_y(r, f) - 0.3, wr)
	# the canal cut through everything
	var dv := _river_d(p) if (x > 520.0 and x < 1080.0) else 1e9
	if dv < 40.0:
		h = lerpf(BED_Y, h, smoothstep(10.0, 30.0, dv))
	# meet the city's edge level
	return lerpf(City.hy(clampf(x, -EDGE, EDGE), clampf(z, -EDGE, EDGE)) - 0.03, h, smoothstep(EDGE, EDGE + BLEND, maxf(absf(x), absf(z))))


# ---------------------------------------------------------------- mountain road
## from the north side of the ring, a two-lane road winds up the hills, crosses a ravine on a tall bridge and ends
## at a lookout behind the big letters, looking back over them at the city
const MTN_CTRL := [Vector2(130, -658), Vector2(132, -700), Vector2(160, -800), Vector2(250, -890), Vector2(370, -950),
	Vector2(460, -1040), Vector2(490, -1160), Vector2(420, -1270), Vector2(290, -1325), Vector2(150, -1330),
	Vector2(40, -1300), Vector2(-10, -1285)]
const MTN_GRADE := 0.085
const LOOKOUT_R := 26.0


func _make_mountain_road() -> void:
	# a smooth curve through the control points (Catmull-Rom), sampled about every STEP metres
	var flat := PackedVector2Array()
	var c := MTN_CTRL
	for i in c.size() - 1:
		var p0: Vector2 = c[maxi(i - 1, 0)]
		var p1: Vector2 = c[i]
		var p2: Vector2 = c[i + 1]
		var p3: Vector2 = c[mini(i + 2, c.size() - 1)]
		var segs := maxi(2, int(p1.distance_to(p2) / STEP))
		for k in segs:
			var t := float(k) / segs
			var t2 := t * t
			var t3 := t2 * t
			flat.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	flat.append(c[c.size() - 1])
	var n := flat.size()
	# heights: the natural ground, smoothed, with the climb limited; the ravine is crossed level
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		raw[i] = height(flat[i].x, flat[i].y)
	var ys := PackedFloat32Array()
	ys.resize(n)
	for i in n:
		var acc := 0.0
		var cnt := 0
		for k in range(maxi(0, i - 12), mini(n, i + 13)):
			acc += raw[k]
			cnt += 1
		ys[i] = acc / cnt
	ys[0] = ring_y(ring_near(flat[0]))
	for i in range(1, n):
		var lim := Vector2(flat[i] - flat[i - 1]).length() * MTN_GRADE
		ys[i] = clampf(ys[i], ys[i - 1] - lim, ys[i - 1] + lim)
	# the first metres run level off the ring
	for i in mini(4, n):
		ys[i] = ys[0]
	for i in range(4, n):
		var lim := Vector2(flat[i] - flat[i - 1]).length() * MTN_GRADE
		ys[i] = clampf(ys[i], ys[i - 1] - lim, ys[i - 1] + lim)
	# the lookout is level with the road where the road reaches it
	var lend := flat[n - 1]
	for i in n:
		if flat[i].distance_to(lend) < LOOKOUT_R + 4.0:
			for j in range(i + 1, n):
				ys[j] = ys[i]
			break
	for i in n:
		mtn.append(Vector3(flat[i].x, ys[i], flat[i].y))
	# the ravine: across the road about two fifths of the way up
	var ri := int(n * 0.42)
	var t := (flat[mini(ri + 1, n - 1)] - flat[maxi(ri - 1, 0)]).normalized()
	_rv_a = flat[ri]
	_rv_d = Vector2(-t.y, t.x)
	_rv_on = true
	# segments by 50 m cell, for quick nearest-point lookups
	for i in n - 1:
		var a := flat[i]
		var b := flat[i + 1]
		var lo := Vector2i(floori((minf(a.x, b.x) - 60.0) / 50.0), floori((minf(a.y, b.y) - 60.0) / 50.0))
		var hi := Vector2i(floori((maxf(a.x, b.x) + 60.0) / 50.0), floori((maxf(a.y, b.y) + 60.0) / 50.0))
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var key := Vector2i(cx, cz)
				if not _mtn_cells.has(key):
					_mtn_cells[key] = []
				(_mtn_cells[key] as Array).append(i)
	_mtn_ready = true


## how much the ravine lowers the ground at p
func _ravine(p: Vector2) -> float:
	var q := p - _rv_a
	var along := q.dot(_rv_d)
	var across := q.dot(Vector2(_rv_d.y, -_rv_d.x))
	return 52.0 * exp(-across * across / (2.0 * 18.0 * 18.0)) * (1.0 - smoothstep(220.0, 420.0, absf(along)))


## distance from p to the mountain road's centre line and the road's height there (or [1e9, 0])
func _mtn_near(p: Vector2) -> Array:
	var key := Vector2i(floori(p.x / 50.0), floori(p.y / 50.0))
	if not _mtn_cells.has(key):
		return [1e9, 0.0, -1]
	var bd := 1e9
	var by := 0.0
	var bi := -1
	for i: int in _mtn_cells[key]:
		var a := Vector2(mtn[i].x, mtn[i].z)
		var b := Vector2(mtn[i + 1].x, mtn[i + 1].z)
		var ab := b - a
		var f := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_to(a + ab * f)
		if d < bd:
			bd = d
			by = lerpf(mtn[i].y, mtn[i + 1].y, f)
			bi = i
	return [bd, by, bi]


## the ground cut down to the road and filled up under it (but left open under the ravine bridge), and the lookout
func _mtn_ground(p: Vector2, h: float) -> float:
	var q := _mtn_near(p)
	var end := Vector2(mtn[mtn.size() - 1].x, mtn[mtn.size() - 1].z)
	var de := p.distance_to(end)
	if de < LOOKOUT_R + 40.0:
		h = lerpf(h, mtn[mtn.size() - 1].y - 0.3, 1.0 - smoothstep(LOOKOUT_R - 2.0, LOOKOUT_R + 10.0, de))
	if q[0] > CW / 2.0 + 46.0:
		return h
	var ry: float = q[1] - 0.3
	var w := 1.0 - smoothstep(CW / 2.0 + 3.0, CW / 2.0 + 44.0, q[0])
	if h < ry:
		# no fill in the ravine, so the bridge stands over open air
		var rv := absf((p - _rv_a).dot(Vector2(_rv_d.y, -_rv_d.x)))
		w *= smoothstep(28.0, 70.0, rv)
	return lerpf(h, ry, w)


func _build_mountain_road() -> void:
	if mtn.size() < 2:
		return
	_ribbon(mtn, CW, false, _mats["ramp"], [[-1.0, 14.0]], 64, true)
	_pillars_along(mtn, CW, false)
	# lamps up the winding road, swapping sides, so it shows as a lit ribbon up the hill at night
	var side := 1.0
	for i in range(20, mtn.size() - 8, 11):
		var t := _tangent(mtn, i, false)
		var d := t.cross(Vector3.UP).normalized() * side
		_lamps.append([mtn[i] + d * (CW / 2.0) + Vector3(0, 0.9, 0), atan2(-d.x, -d.z)])
		side = -side
	# the lookout: a round paved space with a low wall on the city side
	var end := mtn[mtn.size() - 1]
	var disc := CylinderMesh.new()
	disc.top_radius = LOOKOUT_R
	disc.bottom_radius = LOOKOUT_R
	disc.height = 0.6
	disc.radial_segments = 40
	disc.material = _mats["pave"]
	var dm := MeshInstance3D.new()
	dm.mesh = disc
	dm.position = end + Vector3(0, -0.29, 0)
	add_child(dm)
	var pad := CylinderShape3D.new()
	pad.radius = LOOKOUT_R
	pad.height = 0.6
	var pb := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	pcs.shape = pad
	pb.add_child(pcs)
	pb.position = dm.position
	add_child(pb)
	# a low wall round the south half, facing the city over the letters
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	for k in segs:
		var a0 := PI * 0.08 + PI * 0.84 * k / segs
		var a1 := PI * 0.08 + PI * 0.84 * (k + 1) / segs
		var pa := end + Vector3(cos(a0), 0, sin(a0)) * (LOOKOUT_R - 0.4)
		var pb2 := end + Vector3(cos(a1), 0, sin(a1)) * (LOOKOUT_R - 0.4)
		_barrier(st, pa, pb2, Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)))
	var wm := MeshInstance3D.new()
	wm.mesh = st.commit()
	wm.material_override = _mats["barrier"]
	add_child(wm)
	_lookout_props(end)


## benches and coin viewers along the lookout's wall, and the national flag at its back
func _lookout_props(end: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	wood.roughness = 0.8
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.12, 0.13, 0.14)
	iron.metallic = 0.7
	iron.roughness = 0.4
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.1, 0.38, 0.28)
	green.metallic = 0.5
	green.roughness = 0.4
	var body := StaticBody3D.new()
	add_child(body)
	var parts := []   # [mesh, material, transform]
	for a: float in [0.3, 0.5, 0.7]:
		var d := Vector3(cos(PI * a), 0, sin(PI * a))
		var xf := Transform3D(Basis(d.cross(Vector3.UP).normalized(), Vector3.UP, -d), end + d * (LOOKOUT_R - 4.0))
		parts.append([Vector3(2.4, 0.08, 0.5), wood, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.48, 0))])
		parts.append([Vector3(2.4, 0.45, 0.07), wood, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.78, 0.24))])
		for sx in [-1.0, 1.0]:
			parts.append([Vector3(0.08, 0.48, 0.5), iron, xf * Transform3D(Basis.IDENTITY, Vector3(sx, 0.24, 0))])
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 0.9, 0.6)
		cs.shape = box
		cs.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0.05))
		body.add_child(cs)
	for a: float in [0.4, 0.6]:
		var d := Vector3(cos(PI * a), 0, sin(PI * a))
		var xf := Transform3D(Basis(d.cross(Vector3.UP).normalized(), Vector3.UP, -d), end + d * (LOOKOUT_R - 1.8))
		parts.append([Vector3(0.14, 1.1, 0.14), green, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0))])
		parts.append([Vector3(0.36, 0.34, 0.5), green, xf * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.25, 0))])
		parts.append([Vector3(0.42, 0.14, 0.12), iron, xf * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 1.3, -0.28))])
	var st := SurfaceTool.new()
	for mat in [wood, iron, green]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for pr in parts:
			if pr[1] != mat:
				continue
			var bm := BoxMesh.new()
			bm.size = pr[0]
			st.append_from(bm, 0, pr[2])
			any = true
		if not any:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.visibility_range_end = 260.0
		add_child(mi)
	# the flag: a pole and a cloth that ripples in the wind
	var at := end + Vector3(0, 0, -(LOOKOUT_R - 3.0))
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.12
	pm.height = 14.0
	pm.radial_segments = 8
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.85, 0.86, 0.88)
	pole_mat.metallic = 0.8
	pole_mat.roughness = 0.3
	pm.material = pole_mat
	pole.mesh = pm
	pole.position = at + Vector3(0, 7.0, 0)
	add_child(pole)
	var cloth := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.8, 2.4)
	plane.subdivide_width = 24
	plane.subdivide_depth = 8
	plane.orientation = PlaneMesh.FACE_Z
	plane.center_offset = Vector3(2.4, 0, 0)
	var sh := Shader.new()
	sh.code = FLAG_SHADER
	var fm := ShaderMaterial.new()
	fm.shader = sh
	plane.material = fm
	cloth.mesh = plane
	cloth.position = at + Vector3(0, 12.6, 0)
	cloth.rotation.y = 0.6
	cloth.visibility_range_end = 900.0
	add_child(cloth)


const FLAG_SHADER := """
shader_type spatial;
render_mode cull_disabled;
void vertex() {
	float k = clamp(VERTEX.x / 4.8, 0.0, 1.0);
	float w = sin(VERTEX.x * 1.7 - TIME * 4.2) * 0.22 + sin(VERTEX.x * 3.1 - TIME * 6.3 + VERTEX.y) * 0.07;
	VERTEX.z += w * k;
	VERTEX.y -= k * k * 0.18;
	NORMAL = normalize(vec3(-cos(VERTEX.x * 1.7 - TIME * 4.2) * 0.37 * k, 0.0, 1.0));
}
void fragment() {
	vec2 uv = UV;
	vec3 blue = vec3(0.0, 0.6, 0.71);
	vec3 green = vec3(0.12, 0.71, 0.23);
	vec3 red = vec3(0.81, 0.07, 0.15);
	vec3 col = vec3(0.97);
	if (uv.y < 0.32) col = blue;
	else if (uv.y < 0.345) col = red;
	else if (uv.y > 0.68) col = green;
	else if (uv.y > 0.655) col = red;
	// the crescent and the twelve stars on the blue band
	vec2 p = vec2(uv.x * 2.0, uv.y);
	float moon = step(length(p - vec2(0.2, 0.16)), 0.1) * (1.0 - step(length(p - vec2(0.235, 0.16)), 0.09));
	float stars = 0.0;
	for (int r = 0; r < 3; r++) {
		for (int c = 0; c < 5; c++) {
			if ((r == 0 && c < 2) || (r == 1 && c < 1)) continue;
			vec2 sp = vec2(0.36 + float(c) * 0.075, 0.07 + float(r) * 0.085);
			stars += step(length(p - sp), 0.018);
		}
	}
	col = mix(col, vec3(1.0), clamp(moon + stars, 0.0, 1.0) * step(uv.y, 0.32));
	ALBEDO = col;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25);
}
"""


## the ground height under a point, read from the baked grid (only inside the near terrain)
func ground_at(x: float, z: float) -> float:
	var fx := (x + TS * (TN - 1) / 2.0) / TS
	var fz := (z + TS * (TN - 1) / 2.0) / TS
	if fx < 0.0 or fz < 0.0 or fx >= TN - 1 or fz >= TN - 1:
		return height(x, z)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * TN + ix]
	var h10 := heights[iz * TN + ix + 1]
	var h01 := heights[(iz + 1) * TN + ix]
	var h11 := heights[(iz + 1) * TN + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


# ---------------------------------------------------------------- materials
func _make_materials(city: City) -> void:
	var terrain := ShaderMaterial.new()
	terrain.shader = load("res://shaders/terrain.gdshader")
	terrain.set_shader_parameter("grass_tex", city._tex("grass_c.jpg"))
	_mats["terrain"] = terrain
	var road := ShaderMaterial.new()
	road.shader = load("res://shaders/road.gdshader")
	road.set_shader_parameter("asphalt_n",city._tex("ph_asphalt_n.jpg"))
	road.set_shader_parameter("asphalt_tex", city._tex("ph_asphalt_c.jpg"))
	road.set_shader_parameter("width", RW)
	road.set_shader_parameter("lanes", 1.0)
	_mats["ring"] = road
	var ramp := road.duplicate() as ShaderMaterial
	ramp.set_shader_parameter("width", CW)
	ramp.set_shader_parameter("lanes", 0.0)
	_mats["ramp"] = ramp
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.8, 0.78, 0.74)
	concrete.roughness = 0.9
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["concrete"] = concrete
	var barrier := StandardMaterial3D.new()
	barrier.albedo_color = Color(0.88, 0.87, 0.84)
	barrier.roughness = 0.8
	barrier.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["barrier"] = barrier
	var pave := StandardMaterial3D.new()
	pave.albedo_texture = city._tex("ph_pave_c.jpg")
	pave.normal_enabled = true
	pave.normal_texture = city._tex("ph_pave_n.jpg")
	pave.uv1_triplanar = true
	pave.uv1_scale = Vector3(0.35, 0.35, 0.35)
	pave.albedo_color = Color(0.95, 0.92, 0.88)
	pave.roughness = 0.85
	_mats["pave"] = pave
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/water.gdshader")
	_mats["water"] = water
	_mats["lamp"] = city._mats["lamp"]


# ---------------------------------------------------------------- terrain
func _build_terrain() -> void:
	heights.resize(TN * TN)
	var half := TS * (TN - 1) / 2.0
	for iz in TN:
		for ix in TN:
			heights[iz * TN + ix] = height(-half + ix * TS, -half + iz * TS)
	# chunks of 35 x 35 cells, each its own mesh so the far ones are culled
	var CH := 35
	for cz in range(0, TN - 1, CH):
		for cx in range(0, TN - 1, CH):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for iz in range(cz, mini(cz + CH, TN - 1)):
				for ix in range(cx, mini(cx + CH, TN - 1)):
					var x0 := -half + ix * TS
					var z0 := -half + iz * TS
					# skip cells that lie wholly inside the city
					if maxf(absf(x0), absf(z0)) < EDGE - TS and maxf(absf(x0 + TS), absf(z0 + TS)) < EDGE - TS:
						continue
					any = true
					var q := [Vector2i(ix, iz), Vector2i(ix + 1, iz), Vector2i(ix + 1, iz + 1), Vector2i(ix, iz + 1)]
					for k in [0, 1, 2, 0, 2, 3]:
						var g: Vector2i = q[k]
						st.set_normal(_grid_normal(g.x, g.y))
						st.add_vertex(Vector3(-half + g.x * TS, heights[g.y * TN + g.x], -half + g.y * TS))
			if not any:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = _mats["terrain"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


func _grid_normal(ix: int, iz: int) -> Vector3:
	var l := heights[iz * TN + maxi(ix - 1, 0)]
	var r := heights[iz * TN + mini(ix + 1, TN - 1)]
	var d := heights[maxi(iz - 1, 0) * TN + ix]
	var u := heights[mini(iz + 1, TN - 1) * TN + ix]
	return Vector3(l - r, 2.0 * TS, d - u).normalized()


func _build_far_terrain() -> void:
	# a coarse skirt from the edge of the near terrain out to the mountains, a little lower where they overlap
	var inner := TS * (TN - 1) / 2.0 - FS
	var n := int(FAR * 2.0 / FS) + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			var x := -FAR + ix * FS
			var z := -FAR + iz * FS
			hs[iz * n + ix] = height(x, z) - (1.5 if maxf(absf(x), absf(z)) <= inner + FS else 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in n - 1:
		for ix in n - 1:
			var x0 := -FAR + ix * FS
			var z0 := -FAR + iz * FS
			if maxf(absf(x0), absf(z0)) < inner and maxf(absf(x0 + FS), absf(z0 + FS)) < inner:
				continue
			for k in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var gx: int = ix + k.x
				var gz: int = iz + k.y
				var l := hs[gz * n + maxi(gx - 1, 0)]
				var r := hs[gz * n + mini(gx + 1, n - 1)]
				var d := hs[maxi(gz - 1, 0) * n + gx]
				var u := hs[mini(gz + 1, n - 1) * n + gx]
				st.set_normal(Vector3(l - r, 2.0 * FS, d - u).normalized())
				st.add_vertex(Vector3(-FAR + gx * FS, hs[gz * n + gx], -FAR + gz * FS))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mats["terrain"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := 17.0
	for i in river.size() - 1:
		var a := river[i]
		var b := river[i + 1]
		var d := (b - a).normalized()
		var nrm := Vector2(-d.y, d.x) * hw
		var a1 := a - d * 20.0
		var b1 := b + d * 20.0
		var q := [Vector3(a1.x + nrm.x, WATER_Y, a1.y + nrm.y), Vector3(b1.x + nrm.x, WATER_Y, b1.y + nrm.y),
			Vector3(b1.x - nrm.x, WATER_Y, b1.y - nrm.y), Vector3(a1.x - nrm.x, WATER_Y, a1.y - nrm.y)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[k])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mats["water"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- roads
## a road strip along a centre line: top (uv: metres across, metres along), side skirts and, where asked, barriers.
## gaps: Array of [from, to] distances along where the left (inner) barrier is left out
func _ribbon(pts: PackedVector3Array, width: float, closed: bool, mat: Material, left_gaps: Array, chunk := 50, both := false, right_gaps := []) -> void:
	var n := pts.size()
	var cnt := n if closed else n - 1
	var s := 0.0
	var i0 := 0
	while i0 < cnt:
		var top := SurfaceTool.new()
		top.begin(Mesh.PRIMITIVE_TRIANGLES)
		var side := SurfaceTool.new()
		side.begin(Mesh.PRIMITIVE_TRIANGLES)
		var i1 := mini(i0 + chunk, cnt)
		for i in range(i0, i1):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			var ta := _tangent(pts, i, closed)
			var tb := _tangent(pts, (i + 1) % n, closed)
			var la := Vector3(-ta.z, 0, ta.x).normalized() * width * 0.5    # to the left of the way of travel
			var lb := Vector3(-tb.z, 0, tb.x).normalized() * width * 0.5
			var seg := a.distance_to(b)
			var na := la.normalized().cross(ta).normalized()
			if na.y < 0.0:
				na = -na
			var nb := lb.normalized().cross(tb).normalized()
			if nb.y < 0.0:
				nb = -nb
			var v := [[a + la, Vector2(-width * 0.5, s), na], [b + lb, Vector2(-width * 0.5, s + seg), nb],
				[b - lb, Vector2(width * 0.5, s + seg), nb], [a - la, Vector2(width * 0.5, s), na]]
			if absf(a.x+270.0)<.1 and a.z<=-549 and a.z> -576:
				for vertex in v:
					var point: Vector3 = vertex[0]
					point.y += (City.hy(point.x,-549)-City.hy(-270,-549))*(1.-smoothstep(549.,575.,-point.z))
					vertex[0]=point
			for k in [0, 2, 1, 0, 3, 2]:
				top.set_uv(v[k][1])
				top.set_normal(v[k][2])
				top.add_vertex(v[k][0])
				_road_faces.append(v[k][0])
			# the deck's edges, down to below the ground
			for sgn in [1.0, -1.0]:
				var pa: Vector3 = a + la * sgn
				var pb: Vector3 = b + lb * sgn
				var out: Vector3 = la.normalized() * sgn
				var deep := -2.2 if (pa.y - height(pa.x, pa.z) > 2.5) else -1.3
				var f := [pa, pb, pb + Vector3(0, deep, 0), pa + Vector3(0, deep, 0)]
				for k in [0, 1, 2, 0, 2, 3]:
					side.set_normal(out)
					side.add_vertex(f[k])
				# a concrete barrier along the edge, with gaps where ramps join
				var gap := false
				if sgn > 0.0 or both:
					for g in left_gaps:
						if s + seg > g[0] and s < g[1]:
							gap = true
				if sgn < 0.0:
					for g in right_gaps:
						if s + seg > g[0] and s < g[1]:
							gap = true
				if not gap:
					_barrier(side, pa - out * 0.25, pb - out * 0.25, out)
			s += seg
		var mi := MeshInstance3D.new()
		mi.mesh = top.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var ms := MeshInstance3D.new()
		ms.mesh = side.commit()
		ms.material_override = _mats["barrier"]
		ms.visibility_range_end = 900.0
		add_child(ms)
		i0 = i1


## a low concrete barrier from pa to pb (both on the road's edge line), out = towards the outside of the road
func _barrier(st: SurfaceTool, pa: Vector3, pb: Vector3, out: Vector3) -> void:
	var H := 0.9
	var Tb := 0.25    # half thickness at the bottom
	var Tt := 0.1     # at the top
	var up := Vector3.UP
	var ia := pa - out * Tb
	var ib := pb - out * Tb
	var ita := pa - out * Tt + up * H
	var itb := pb - out * Tt + up * H
	var ota := pa + out * Tt + up * H
	var otb := pb + out * Tt + up * H
	var oa := pa + out * Tb
	var ob := pb + out * Tb
	for f in [[ia, ib, itb, ita, -out], [ita, itb, otb, ota, up], [ota, otb, ob, oa, out]]:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(f[4])
			st.add_vertex(f[k])
		for k in [0, 1, 2, 0, 2, 3]:
			_road_faces.append(f[k])


func _tangent(pts: PackedVector3Array, i: int, closed: bool) -> Vector3:
	var n := pts.size()
	var a: Vector3 = pts[(i - 1 + n) % n] if (closed or i > 0) else pts[i]
	var b: Vector3 = pts[(i + 1) % n] if (closed or i < n - 1) else pts[i]
	var t := b - a
	t.y = 0.0
	return t.normalized()


func _build_ring_road() -> void:
	# inner barrier gaps where each ramp comes in: distances along the loop
	var gaps: Array = []
	var out_gaps: Array = []
	var s := 0.0
	var n := ring.size()
	for i in n:
		var p := ring[i]
		if absf(p.x+270.0)<9.0 and p.z< -640.0:
			out_gaps.append([s-3.0,s+3.0])
		if not mtn.is_empty() and absf(p.x - mtn[0].x) < CW / 2.0 + 1.5 and absf(p.z - mtn[0].z) < RW:
			out_gaps.append([s - 2.0, s + 2.0])
		for r in ramps:
			var c := Vector2(r[1].x, r[1].z)
			var near := ring_near(c)
			if Vector2(p.x, p.z).distance_to(near) < CW / 2.0 + 1.5:
				gaps.append([s - 2.0, s + 2.0])
		s += p.distance_to(ring[(i + 1) % n])
	# the loop runs clockwise seen from above, so its left side is the inside of the ring
	_ribbon(ring, RW, true, _mats["ring"], gaps, 50, false, out_gaps)
	_pillars_along(ring, RW, true)
	s = 0.0
	for i in n:
		var p := ring[i]
		if i % 9 == 0 and not (absf(p.x+270.0)<10.0 and p.z< -640.0):
			var t := _tangent(ring, i, true)
			var outward := -Vector3(-t.z, 0, t.x).normalized()
			_lamps.append([p + outward * (RW / 2.0) + Vector3(0, 0.9, 0), atan2(-outward.x, -outward.z)])


func _build_ramps() -> void:
	for r in ramps:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var pts := PackedVector3Array()
		var len := Vector2(b.x - a.x, b.z - a.z).length()
		var n := int(ceil(len / STEP))
		for i in n + 1:
			var f := float(i) / n
			var p := a.lerp(b, f)
			p.y = _ramp_y(r, f)
			pts.append(p)
		# no barriers for the first metres, where the ramp leaves the city street
		_ribbon(pts, CW, false, _mats["ramp"], [[-1.0, 10.0]], 64, true)
		_pillars_along(pts, CW, false)


## a pillar every 20 m wherever the road stands more than 2.5 m above the ground
func _pillars_along(pts: PackedVector3Array, width: float, closed: bool) -> void:
	for i in range(0, pts.size(), 5):
		var p := pts[i]
		var g := height(p.x, p.z)
		if _in_susp_span(p):
			continue
		if p.y - g > 2.5:
			var t := _tangent(pts, i, closed)
			var side := Vector3(-t.z, 0, t.x).normalized() * (width * 0.28)
			for sgn in [-1.0, 1.0]:
				var base: Vector3 = p + side * sgn
				var bottom := g - 1.0
				var h := p.y - 1.25 - bottom
				_pillars.append(Transform3D(Basis().scaled(Vector3(1.1, h, 1.1)), Vector3(base.x, bottom + h * 0.5, base.z)))
			var sx := side.normalized()
			_beams.append(Transform3D(Basis(sx * (width * 0.8), Vector3.UP * 1.1, sx.cross(Vector3.UP) * 1.5), p + Vector3(0, -1.85, 0)))


func _build_pillars() -> void:
	if _pillars.is_empty():
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.material = _mats["concrete"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	mm.instance_count = _pillars.size()
	for i in _pillars.size():
		mm.set_instance_transform(i, _pillars[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	var box := BoxMesh.new()
	box.material = _mats["concrete"]
	var bm := MultiMesh.new()
	bm.transform_format = MultiMesh.TRANSFORM_3D
	bm.mesh = box
	bm.instance_count = _beams.size()
	for i in _beams.size():
		bm.set_instance_transform(i, _beams[i])
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = bm
	add_child(bmi)
	var body := StaticBody3D.new()
	add_child(body)
	for xf in _pillars:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.55
		sh.height = (xf as Transform3D).basis.get_scale().y
		cs.shape = sh
		cs.position = (xf as Transform3D).origin
		body.add_child(cs)



# ---------------------------------------------------------------- suspension bridges
## the three ramps that cross the canal on the east side hang from two towers each, with main cables that
## sag between the tower tops, back stays down to the deck and hangers every 4 m. Lights along the cables glow at night.
const SUSP_X := 600.0        ## the canal's centre line where the east ramps cross it
const SUSP_HALF := 22.0      ## towers stand this far either side of it
const SUSP_TOP := 19.0       ## tower height above the deck
const SUSP_BACK := 40.0      ## the back stays come down to the deck this far from the centre
const SUSP_CZ := 6.7         ## the cables' distance from the deck's centre line
const SUSP_LZ := 8.1         ## the tower legs' distance from it
var susp_towers := PackedVector3Array()   ## the top of each tower, for the screenshots and tests


func _in_susp_span(p: Vector3) -> bool:
	return absf(p.x - SUSP_X) < SUSP_HALF - 2.0 and absf(p.z) < 320.0


func _susp_ramps() -> Array:
	var out: Array = []
	for r in ramps:
		if r[0].x > 500.0 and r[1].x > 600.0:
			out.append(r)
	return out


## the deck height of the east ramp nearest z, at x (for views and tests)
func susp_deck_at(x: float, z: float) -> float:
	var best: Array = []
	for r in _susp_ramps():
		if best.is_empty() or absf(r[0].z - z) < absf(best[0].z - z):
			best = r
	return _susp_deck(best, x) if not best.is_empty() else 0.0


func _susp_deck(r: Array, x: float) -> float:
	return _ramp_y(r, clampf((x - r[0].x) / (r[1].x - r[0].x), 0.0, 1.0))


## the main cable's height over x: a parabola between the tower tops, its lowest point just above the deck
## in the middle; outside the towers a gentler sag down to the anchors on the deck
func _susp_cable_y(r: Array, x: float) -> float:
	var x1 := SUSP_X - SUSP_HALF
	var x2 := SUSP_X + SUSP_HALF
	var t1 := _susp_deck(r, x1) + SUSP_TOP
	var t2 := _susp_deck(r, x2) + SUSP_TOP
	if x >= x1 and x <= x2:
		var u := (x - x1) / (x2 - x1)
		var line := lerpf(t1, t2, u)
		var low := _susp_deck(r, SUSP_X) + 2.2
		var sag := lerpf(t1, t2, 0.5) - low
		return line - sag * (1.0 - pow(2.0 * u - 1.0, 2.0))
	var xa := SUSP_X - SUSP_BACK if x < x1 else SUSP_X + SUSP_BACK
	var xt := x1 if x < x1 else x2
	var ya := _susp_deck(r, xa) + 0.9
	var yt := _susp_deck(r, xt) + SUSP_TOP
	var u2 := (x - xa) / (xt - xa)
	return lerpf(ya, yt, u2) - 1.6 * (1.0 - pow(2.0 * u2 - 1.0, 2.0))


## a thin box from a to b, thickness w
func _seg(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var d := b - a
	var len := d.length()
	var y := d / len
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x * w, y * len, z * w), (a + b) * 0.5)


func _build_susp_mm(xfs: Array, mat: Material, shadows: bool) -> void:
	if xfs.is_empty():
		return
	var box := BoxMesh.new()
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_suspension() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.86, 0.87, 0.88)
	steel.metallic = 0.35
	steel.roughness = 0.45
	_mats["susp_steel"] = steel
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(0.16, 0.17, 0.19)
	cable.metallic = 0.6
	cable.roughness = 0.4
	_mats["susp_cable"] = cable
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.95, 0.85)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.86, 0.6)
	lamp.emission_energy_multiplier = 0.0
	_mats["susp_light"] = lamp
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(0.7, 0.1, 0.08)
	beacon.emission_enabled = true
	beacon.emission = Color(1.0, 0.12, 0.08)
	beacon.emission_energy_multiplier = 0.4
	_mats["susp_beacon"] = beacon
	var towers: Array = []
	var cables: Array = []
	var lights: Array = []
	var beacons: Array = []
	var body := StaticBody3D.new()
	add_child(body)
	for r in _susp_ramps():
		var z0: float = r[0].z
		for xt in [SUSP_X - SUSP_HALF, SUSP_X + SUSP_HALF]:
			var deck := _susp_deck(r, xt)
			var top := deck + SUSP_TOP
			susp_towers.append(Vector3(xt, top, z0))
			for sz in [-1.0, 1.0]:
				var lz: float = z0 + sz * SUSP_LZ
				var bottom := height(xt, lz) - 1.5
				var h := top + 1.2 - bottom
				# the leg, a little wider at its foot
				towers.append(Transform3D(Basis().scaled(Vector3(1.5, h, 1.5)), Vector3(xt, bottom + h * 0.5, lz)))
				towers.append(Transform3D(Basis().scaled(Vector3(2.2, 3.0, 2.2)), Vector3(xt, bottom + 1.5, lz)))
				towers.append(Transform3D(Basis().scaled(Vector3(1.9, 0.6, 1.9)), Vector3(xt, top + 1.5, lz)))
				var cs := CollisionShape3D.new()
				var sh := BoxShape3D.new()
				sh.size = Vector3(1.6, h, 1.6)
				cs.shape = sh
				cs.position = Vector3(xt, bottom + h * 0.5, lz)
				body.add_child(cs)
				beacons.append(Transform3D(Basis().scaled(Vector3(0.5, 0.5, 0.5)), Vector3(xt, top + 2.05, lz)))
			# cross beams: one under the deck, two above the traffic
			var span := 2.0 * SUSP_LZ + 1.5
			towers.append(Transform3D(Basis().scaled(Vector3(1.3, 1.2, span)), Vector3(xt, deck - 1.4, z0)))
			towers.append(Transform3D(Basis().scaled(Vector3(1.3, 1.4, span)), Vector3(xt, deck + 11.0, z0)))
			towers.append(Transform3D(Basis().scaled(Vector3(1.3, 1.6, span)), Vector3(xt, top + 0.4, z0)))
		for sz in [-1.0, 1.0]:
			var cz: float = z0 + sz * SUSP_CZ
			# a block on each end where the back stay is tied down
			for xa in [SUSP_X - SUSP_BACK, SUSP_X + SUSP_BACK]:
				towers.append(Transform3D(Basis().scaled(Vector3(2.2, 1.7, 1.3)), Vector3(xa, _susp_deck(r, xa) + 0.5, cz + sz * 0.1)))
			var x := SUSP_X - SUSP_BACK
			var prev := Vector3(x, _susp_cable_y(r, x), cz)
			while x < SUSP_X + SUSP_BACK - 0.01:
				x += 2.0
				var cur := Vector3(x, _susp_cable_y(r, x), cz)
				cables.append(_seg(prev, cur, 0.32))
				prev = cur
				var off := x - SUSP_X
				if absf(fmod(absf(off), 4.0)) < 0.01 and absf(absf(off) - SUSP_HALF) > 1.0 and absf(off) < SUSP_BACK - 3.0:
					var dy := _susp_deck(r, x) + 0.85
					if cur.y - dy > 0.6:
						cables.append(_seg(Vector3(x, dy, cz), cur, 0.09))
					lights.append(Transform3D(Basis().scaled(Vector3(0.5, 0.5, 0.5)), cur + Vector3(0, 0.32, 0)))
	_build_susp_mm(towers, steel, true)
	_build_susp_mm(cables, cable, false)
	_build_susp_mm(lights, lamp, false)
	_build_susp_mm(beacons, beacon, false)
	print("SUSPENSION bridges=", _susp_ramps().size(), " towers=", susp_towers.size(), " cable parts=", cables.size(), " lights=", lights.size())

func _build_lamps(city: City) -> void:
	if _lamps.is_empty():
		return
	var mesh := city._lamp_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = _lamps.size()
	for i in _lamps.size():
		var p: Vector3 = _lamps[i][0]
		var xf := Transform3D(Basis(Vector3.UP, _lamps[i][1]), p)
		mm.set_instance_transform(i, xf)
		lamp_heads.append(xf * Vector3(0, 8.45, 2.55))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	# the multimesh sits at the origin, so a range would hide every ring lamp once the player is out on the ring
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## big white letters on the hill north of the city, lit at night: the city's name seen from every avenue heading north
const SIGN_TEXT := "QIROL SHAHAR"
const SIGN_Z := -1150.0
const SIGN_STEP := 19.0

func _build_hill_sign() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.97, 0.96, 0.93)
	mat.roughness = 0.55
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.95, 0.82)
	mat.emission_energy_multiplier = 0.35
	_mats["sign"] = mat
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.32, 0.31, 0.3)
	post_mat.roughness = 0.8
	var body := StaticBody3D.new()
	add_child(body)
	var n := SIGN_TEXT.length()
	# one straight row: every letter at the same height, high enough to clear the hill's bumps in front of it
	var top := -1e9
	for i in n:
		var xx := (i - (n - 1) / 2.0) * SIGN_STEP
		for dz in [0.0, 40.0, 80.0]:
			top = maxf(top, height(xx, SIGN_Z + dz) - dz * 0.12)
	# a dark board behind the letters, and the same words on its back: from the lookout behind the sign it reads
	# the right way round instead of showing the letters' mirrored backs
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.13, 0.13, 0.14)
	board_mat.roughness = 0.85
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(SIGN_STEP + 0.7, 27.8, 0.5)
	board_mesh.material = board_mat
	for i in n:
		var x := (i - (n - 1) / 2.0) * SIGN_STEP
		var g := minf(height(x - 5.0, SIGN_Z + 2.0), height(x + 5.0, SIGN_Z + 2.0))
		g = minf(g, height(x, SIGN_Z))
		var base := Vector3(x, top + 12.0, SIGN_Z)
		# leaning back a little into the hill, and turned slightly toward the middle like a fan
		var lean := Basis(Vector3.UP, -x / 900.0) * Basis(Vector3.RIGHT, -0.12)
		var slot := Transform3D(lean, base)
		var board := MeshInstance3D.new()
		board.mesh = board_mesh
		board.visibility_range_end = 4000.0
		board.transform = slot * Transform3D(Basis(), Vector3(0, -1.9, -1.05))
		add_child(board)
		var ch := SIGN_TEXT[i]
		if ch != " ":
			add_child(_sign_letter(ch, mat, slot))
		var back_ch := SIGN_TEXT[n - 1 - i]
		if back_ch != " ":
			# a little smaller and higher than the front ones: the lookout's wall would hide their feet (L read as I)
			add_child(_sign_letter(back_ch, mat, slot * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(0.8, 0.8, 1.0)), Vector3(0, 4.5, -2.1))))
		for sx in [-3.2, 3.2]:
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			var ph := base.y - 4.0 - (g - 1.0)
			bm.size = Vector3(0.4, ph, 0.4)
			bm.material = post_mat
			post.mesh = bm
			post.position = Vector3(x + sx, g - 1.0 + ph * 0.5, SIGN_Z - 3.6)
			post.visibility_range_end = 1600.0
			add_child(post)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(SIGN_STEP, 24.0, 3.8)
		cs.shape = sh
		cs.position = base + Vector3(0, -2.5, -1.0)
		body.add_child(cs)


func _sign_letter(ch: String, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var tm := TextMesh.new()
	tm.text = ch
	tm.font_size = 128
	tm.pixel_size = 0.21
	tm.depth = 1.2
	tm.curve_step = 2.0
	tm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.visibility_range_end = 4000.0
	mi.transform = xf
	return mi


## green signs over each ramp where it leaves the city: "Halqa yo'l"
func _build_ramp_signs() -> void:
	var board := StandardMaterial3D.new()
	board.albedo_color = Color(0.05, 0.42, 0.24)
	board.roughness = 0.5
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.55, 0.56, 0.58)
	post_mat.metallic = 0.6
	post_mat.roughness = 0.4
	for r in ramps:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var out := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := out.cross(Vector3.UP).normalized()
		var at := a + out * 6.0
		var root := Node3D.new()
		# the board faces drivers coming out of the city
		root.transform = Transform3D(Basis(side, Vector3.UP, -out), at)
		add_child(root)
		for sx in [-CW / 2.0 - 0.6, CW / 2.0 + 0.6]:
			var post := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.16
			cm.bottom_radius = 0.18
			cm.height = 7.2
			cm.radial_segments = 8
			cm.material = post_mat
			post.mesh = cm
			post.position = Vector3(sx, 3.6, 0)
			root.add_child(post)
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(CW + 1.6, 0.25, 0.25)
		bm.material = post_mat
		beam.mesh = bm
		beam.position = Vector3(0, 6.9, 0)
		root.add_child(beam)
		var pane := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(7.4, 1.9, 0.12)
		pm.material = board
		pane.mesh = pm
		pane.position = Vector3(0, 6.3, 0.2)
		root.add_child(pane)
		var lbl := Label3D.new()
		lbl.text = "HALQA YO'L  ↑"
		lbl.font_size = 96
		lbl.outline_size = 0
		lbl.pixel_size = 0.0082
		lbl.modulate = Color(0.98, 0.98, 0.96)
		lbl.position = Vector3(0, 6.3, 0.3)
		lbl.double_sided = false
		lbl.visibility_range_end = 220.0
		root.add_child(lbl)
		for node in root.get_children():
			if node is MeshInstance3D:
				(node as MeshInstance3D).visibility_range_end = 400.0


## lit billboards on the outer side of the ring, angled at the drivers: made-up local firms, to make the ring feel lived in
const BILLBOARDS := [
	["QIROL SHAHAR\nXUSH KELIBSIZ!", Color(0.72, 0.1, 0.12)],
	["SAMARQAND NONI\nissiq, har kuni", Color(0.86, 0.55, 0.08)],
	["TEZKOR TAKSI\n1050", Color(0.95, 0.78, 0.05)],
	["QIROL MOTORS\nyangi modellar", Color(0.08, 0.2, 0.55)],
	["OSH MARKAZI\n2 km", Color(0.12, 0.45, 0.2)],
	["SHAHAR RADIOSI\n101.5 FM", Color(0.42, 0.1, 0.5)],
	["MOVIY GUMBAZ\nmehmonxona", Color(0.05, 0.45, 0.6)],
]


func _build_billboards() -> void:
	var n := ring.size()
	_mats["billboards"] = []
	var body := StaticBody3D.new()
	add_child(body)
	var placed := 0
	for j in BILLBOARDS.size():
		var i := int(n * (j + 0.35) / BILLBOARDS.size())
		# step along until clear of the ramps and of the mountain road's start
		for tries in 40:
			var q := Vector2(ring[i].x, ring[i].z)
			var ok := true
			for r in ramps:
				if q.distance_to(Vector2(r[1].x, r[1].z)) < 70.0:
					ok = false
			if not mtn.is_empty() and q.distance_to(Vector2(mtn[0].x, mtn[0].z)) < 90.0:
				ok = false
			if ok:
				break
			i = (i + 3) % n
		var t := _tangent(ring, i, true)
		var outward := Vector3(t.z, 0, -t.x)
		var base := ring[i] + outward * (RW / 2.0 + 9.0)
		var g := height(base.x, base.z)
		var top := maxf(g, ring[i].y) + 13.0
		var f := (-t * 0.75 - outward * 0.66).normalized()
		var x := Vector3.UP.cross(f).normalized()
		var root := Node3D.new()
		root.transform = Transform3D(Basis(x, Vector3.UP, f), Vector3(base.x, top, base.z))
		add_child(root)
		billboards.append([root.position, i])
		# v61: a printed poster face on a real steel billboard (column, truss, catwalk, floodlights)
		var tex := load("res://assets/decals/bb_%d.webp" % j) as Texture2D
		var bm := StandardMaterial3D.new()
		bm.albedo_texture = tex
		bm.roughness = 0.55
		bm.emission_enabled = true
		bm.emission_texture = tex
		bm.emission = Color(1, 1, 1)
		bm.emission_energy_multiplier = 0.0
		(_mats["billboards"] as Array).append(bm)
		if not _mats.has("bb_lamp"):
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.85, 0.86, 0.82)
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.95, 0.82)
			lm.emission_energy_multiplier = 0.0
			lm.roughness = 0.2
			_mats["bb_lamp"] = lm
		var drop := top - g + 0.3
		var mi := MeshInstance3D.new()
		mi.mesh = StreetKit.billboard_mesh(bm, _mats["bb_lamp"], drop)
		mi.visibility_range_end = 700.0
		root.add_child(mi)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.3, drop, 1.3)
		cs.shape = box
		cs.transform = root.transform * Transform3D(Basis.IDENTITY, Vector3(0, -drop / 2.0, -1.1))
		body.add_child(cs)
		placed += 1


## a radio mast on the ridge beside the lookout, with a red light at the top that blinks day and night
func _build_tower() -> void:
	if mtn.is_empty():
		return
	var end := mtn[mtn.size() - 1]
	var at := end + Vector3(-58.0, 0, -34.0)
	var g := height(at.x, at.z)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.78, 0.2, 0.16)
	steel.metallic = 0.5
	steel.roughness = 0.5
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.9, 0.88)
	white.metallic = 0.5
	white.roughness = 0.5
	var root := Node3D.new()
	root.position = Vector3(at.x, g - 0.5, at.z)
	add_child(root)
	var hgt := 64.0
	var bands := 8
	for k in bands:
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var y0 := hgt * k / bands
		var y1 := hgt * (k + 1) / bands
		cm.bottom_radius = lerpf(2.4, 0.35, y0 / hgt)
		cm.top_radius = lerpf(2.4, 0.35, y1 / hgt)
		cm.height = y1 - y0
		cm.radial_segments = 4
		cm.material = steel if k % 2 == 0 else white
		seg.mesh = cm
		seg.position = Vector3(0, (y0 + y1) / 2.0, 0)
		root.add_child(seg)
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7
	sm.height = 1.4
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() {\n\tfloat on = step(0.55, fract(TIME * 0.6));\n\tALBEDO = mix(vec3(0.25, 0.02, 0.02), vec3(1.0, 0.08, 0.05) * 4.0, on);\n}\n"
	var lm := ShaderMaterial.new()
	lm.shader = sh
	sm.material = lm
	lamp.mesh = sm
	lamp.position = Vector3(0, hgt + 0.6, 0)
	root.add_child(lamp)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.0
	cyl.height = 20.0
	cs.shape = cyl
	cs.position = Vector3(at.x, g + 9.5, at.z)
	body.add_child(cs)
	add_child(body)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	# slippery, so a car that rubs a barrier slides along it rather than sticking
	var pm := PhysicsMaterial.new()
	pm.friction = 0.15
	body.physics_material_override = pm
	add_child(body)
	# the ground: a height map with the same samples as the near terrain
	var hm := HeightMapShape3D.new()
	hm.map_width = TN
	hm.map_depth = TN
	hm.map_data = heights
	var cs := CollisionShape3D.new()
	cs.shape = hm
	cs.scale = Vector3(TS, 1.0, TS)
	body.add_child(cs)
	# roads, decks and barriers
	var cp := ConcavePolygonShape3D.new()
	cp.backface_collision = true
	cp.set_faces(_road_faces)
	var cs2 := CollisionShape3D.new()
	cs2.shape = cp
	body.add_child(cs2)


func set_night(k: float) -> void:
	(_mats["water"] as ShaderMaterial).set_shader_parameter("night", k)
	(_mats["terrain"] as ShaderMaterial).set_shader_parameter("night", k)
	if _mats.has("sign"):
		(_mats["sign"] as StandardMaterial3D).emission_energy_multiplier = 0.35 + k * 2.0
	if _mats.has("crown"):
		(_mats["crown"] as ShaderMaterial).set_shader_parameter("night", k)
	if _mats.has("susp_light"):
		(_mats["susp_light"] as StandardMaterial3D).emission_energy_multiplier = k * 4.5
		(_mats["susp_beacon"] as StandardMaterial3D).emission_energy_multiplier = 0.4 + k * 3.0
	if _mats.has("billboards"):
		for m: StandardMaterial3D in _mats["billboards"]:
			m.emission_energy_multiplier = k * 0.32
	if _mats.has("bb_lamp"):
		(_mats["bb_lamp"] as StandardMaterial3D).emission_energy_multiplier = k * 2.5
	# pale concrete catches the moon too strongly: dim it a little at night so the lamps lead
	(_mats["barrier"] as StandardMaterial3D).albedo_color = Color(0.88, 0.87, 0.84).lerp(Color(0.5, 0.52, 0.56), k)
	(_mats["concrete"] as StandardMaterial3D).albedo_color = Color(0.8, 0.78, 0.74).lerp(Color(0.46, 0.48, 0.52), k)


# ---------------------------------------------------------------- trees
## plane trees along the canal walk, and woods of round trees over the hills
func _plant(city: City) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	# the canal walk on the city side: a row of plane trees between the city's last road and the water
	var link_rng := RandomNumberGenerator.new()
	link_rng.seed=782
	for d in range(696,1870,13):
		if abs(d-742)<19 or abs(d-1402)<19:continue
		for side in [-1,1]:
			var xlink: float = -270.0+side*link_rng.randf_range(14,19)
			var ylink := ground_at(xlink,-d) if d<1390 else -.14
			city._tree(Vector3(xlink,ylink-.28,-d),link_rng.randf_range(.84,1.34),"poplar" if d%5<2 else "linden")
	var z := -520.0
	while z < 520.0:
		var skip := false
		for t in RAMP_T:
			if absf(z - t) < 16.0:
				skip = true
		if not skip:
			city._tree(Vector3(EDGE + 11.0, height(EDGE + 11.0, z), z), rng.randf_range(0.8, 0.95), "linden")
		z += 15.0
	# woods: patches where a noise is high, kept off roads, water, cliffs and the mountain tops
	var forest := FastNoiseLite.new()
	forest.seed = 31
	forest.frequency = 1.0 / 380.0
	var xfs: Array = []
	var tries := 40000 if not light else 18000
	for i in tries:
		var x := rng.randf_range(-2600.0, 2600.0)
		var zz := rng.randf_range(-2600.0, 2600.0)
		if zz < -658 and (absf(x+270)<12 or zz< -1420):continue
		var p := Vector2(x, zz)
		var sd := ring_sd(p)
		if sd < RW / 2.0 + 22.0:
			continue
		if forest.get_noise_2d(x, zz) < -0.05 + rng.randf() * 0.3:
			continue
		if x > 520.0 and x < 1100.0 and _river_d(p) < 34.0:
			continue
		# keep the slope in front of the hill sign clear
		if absf(x) < 130.0 and zz > SIGN_Z - 30.0 and zz < SIGN_Z + 260.0:
			continue
		# and the mountain road, its lookout and the mast beside it
		if not mtn.is_empty() and zz < -600.0 and x > -280.0 and x < 660.0:
			var me := mtn[mtn.size() - 1]
			var lp := Vector2(me.x, me.z)
			if p.distance_to(lp) < LOOKOUT_R + 8.0 or p.distance_to(lp + Vector2(-58.0, -34.0)) < 8.0:
				continue
			if float(_mtn_near(p)[0]) < CW / 2.0 + 6.0:
				continue
		var h := height(x, zz)
		if h > 150.0:
			continue
		var slope := absf(height(x + 4.0, zz) - h) + absf(height(x, zz + 4.0) - h)
		if slope > 2.6:
			continue
		var s := rng.randf_range(0.8, 1.5)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), Vector3(x, h - 0.2, zz)))
	var mesh := _blob_tree(city)
	var by := {}
	for xf in xfs:
		var o: Vector3 = (xf as Transform3D).origin
		var k := Vector2i(int(floor(o.x / 500.0)), int(floor(o.z / 500.0)))
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append(xf)
	for k in by:
		var list: Array = by[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 1500.0 if not light else 900.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	tree_count = xfs.size()


var tree_count := 0


## a low round tree for the hills: a short trunk under two leafy lumps
func _blob_tree(city: City) -> Mesh:
	var am := ArrayMesh.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.32
	trunk.height = 3.0
	trunk.radial_segments = 5
	trunk.rings = 0
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.36, 0.28, 0.2)
	bark.roughness = 1.0
	city._part(am, trunk, Vector3(0, 1.5, 0), bark)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in [[Vector3(0, 4.6, 0), 2.6], [Vector3(0.9, 3.8, 0.5), 1.9], [Vector3(-0.8, 4.0, -0.6), 2.0]]:
		var sm := SphereMesh.new()
		sm.radius = l[1]
		sm.height = l[1] * 1.7
		sm.radial_segments = 8
		sm.rings = 4
		var arr := sm.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in idx:
			st.set_normal(nn[k])
			st.add_vertex((l[0] as Vector3) + v[k] * (1.0 + 0.1 * sin(v[k].x * 9.0 + v[k].z * 7.0)))
	st.commit(am)
	var crown := (city._mats["bush"] as ShaderMaterial).duplicate() as ShaderMaterial
	_mats["crown"] = crown
	am.surface_set_material(am.get_surface_count() - 1, crown)
	return am

func _build_shirin_link() -> void:
	var pts := PackedVector3Array()
	for d in range(658,2211,4):
		pts.append(Vector3(-270,road_level(d),-d))
		if d%40==18 and d>670 and d<2160:
			for side in [-1,1]:
				_lamps.append([Vector3(-270+side*5.86,road_level(d)+0.7,-d),-side*PI/2])
	_ribbon(pts,CW,false,_mats["ramp"],[[-2,10],[1482,1560]],64,true)
	_pillars_along(pts,CW,false)
	for side in [-1,1]:
		var walkway:=PackedVector3Array()
		for d in range(1860,2211,2):
			walkway.append(Vector3(-270+side*7.3,road_level(d)+.13,-d))
		var pavement := StandardMaterial3D.new()
		pavement.albedo_color=Color("ada595")
		pavement.roughness=.94
		var openings := [[-1.,14.],[318.,360.]]
		_ribbon(walkway,2.6,false,pavement,openings if side>0 else [[-1.,400.]],64,false,openings if side<0 else [[-1.,400.]])
	for d in [492,742,1402,1882,2098]:
		for sign_dir in [-1,1]:
			var board := Label3D.new()
			board.text = "  ↑  SHIRIN   " + str(2286-d) + " m  " if sign_dir==1 else "  ↑  MARKAZ   " + str(d) + " m  "
			board.font_size=76
			board.pixel_size=.0078
			board.outline_size=5
			board.no_depth_test=false
			board.visibility_range_end=210
			board.double_sided=false
			var y := City.hy(-270,-d) if d<540 else road_level(d)
			var x := -270.0 + float(sign_dir)*(11.0 if d<540 else (9.3 if d>=1860 else 8.7))
			board.position=Vector3(x,y+4.25,-d+.11*sign_dir)
			board.rotation.y=0. if sign_dir==1 else PI
			add_child(board)
			for post in [false,true]:
				var obj:=MeshInstance3D.new()
				var box:=BoxMesh.new()
				box.size=Vector3(.18,8.4,.18) if post else Vector3(6.3,1.25,.18)
				var mat:=StandardMaterial3D.new()
				mat.albedo_color=Color("849099") if post else Color("075c4b")
				box.material=mat
				obj.mesh=box
				obj.position=Vector3(x,y+(0.0 if post else 4.25),-d)
				obj.visibility_range_end=240
				add_child(obj)
