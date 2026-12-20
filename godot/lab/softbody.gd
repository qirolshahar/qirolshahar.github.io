extends RefCounted
## Dense soft body for the front of the struck car (Qirol Test).
##
## The coarse cage (cage.gd, 105 nodes) carries the whole car and is
## calibrated against the crash tests. This finer net of 9 x 4 x 5 nodes
## covers only the front 1.7 m, from the bumper to the bulkhead, and runs as
## a real dynamic mass-spring body: nodes have mass and velocity, beams are
## XPBD constraints that yield (permanent set), stack solid and tear. It is
## stepped at 1000 Hz, but only from first contact until the metal has
## stopped moving. Then it freezes and costs nothing, so a weak laptop pays
## for it during the impact only.
##
## Its rear face is driven by the coarse cage, its nose by the barrier, and
## the car's own deceleration loads it from behind (the engine and the cabin
## keep moving forward). Where it buckles comes out of the solve: small
## geometric imperfections and the stiffness map decide, not a script.
##
## The same net places the parts: headlamps, bumper cover, condenser and
## radiator break when the deformed metal actually reaches them. Stiffness,
## masses and part positions are estimates for a Lacetti/Gentra sized car.

const Cage := preload("res://lab/cage.gd")
const NX := 9
const NY := 4
const NZ := 5
const N := NX * NY * NZ
const DEPTH := 1.70     # covered length behind the nose (m)
const FLOOR := 0.15     # lowest node (m)
const TOP := 1.05       # highest node, just above the bonnet (m)
const RATE := 1000.0    # solver rate while active (Hz)
const DAMP := 28.0      # structural damping (1/s); crumpling metal is lossy
const SETTLE := 0.03    # node speed (m/s) under which the body is at rest
const MASS := 430.0     # front structure, engine and gearbox (kg)
const ENGINE_MASS := 135.0
## Plan-view set-back of the corners across the car, as in cage.gd.
const SETBACK := [0.14, 0.055, 0.0, 0.055, 0.14]

var length_m := 4.515
var width := 1.725
var nose := 2.2575
var origin := Vector3.ZERO
var spacing := Vector3.ONE
var base := PackedVector3Array()
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var inv_mass := PackedFloat32Array()
var driven := PackedByteArray()
var ba := PackedInt32Array()
var bb := PackedInt32Array()
var rest := PackedFloat32Array()
var orig := PackedFloat32Array()
var comp := PackedFloat32Array()
var yield_s := PackedFloat32Array()
var stack := PackedFloat32Array()
var tear := PackedFloat32Array()
var alive := PackedByteArray()
var strain := PackedFloat32Array()
var data := PackedFloat32Array()  # N x (dx, dy, dz, plastic strain)
var active := false
var frozen := false
var started := false
var steps_run := 0
var calls := 0
var torn := 0
var _quiet := 0
var _goal := PackedVector3Array()
var _from := PackedVector3Array()
var _depth_was := PackedFloat32Array()

static func index(ix: int, iy: int, iz: int) -> int:
	return (ix * NY + iy) * NZ + iz

static func box(length: float, w: float) -> Array:
	var n := length * 0.5
	return [Vector3(n - DEPTH, FLOOR, -w * 0.5), Vector3(DEPTH / (NX - 1), (TOP - FLOOR) / (NY - 1), w / (NZ - 1))]

func _coords(i: int) -> Vector3i:
	return Vector3i(i / (NY * NZ), (i / NZ) % NY, i % NZ)

func _engine(c: Vector3i) -> bool:
	return c.x in [3, 4, 5] and c.y in [1, 2] and c.z in [1, 2, 3]

func _init(length := 4.515, w := 1.725, tare:=1265.0) -> void:
	length_m = length
	width = w
	nose = length * 0.5
	var b := box(length, w)
	origin = b[0]
	spacing = b[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7101
	var weights := PackedFloat32Array()
	var total := 0.0
	var engine_nodes := 0
	for ix in NX:
		for iy in NY:
			for iz in NZ:
				var p := origin + Vector3(ix * spacing.x, iy * spacing.y, iz * spacing.z)
				# Pressed panels are never perfectly straight. These offsets
				# of a few millimetres decide which way a member folds: the
				# bonnet crowns upward, the wings bow outward.
				if ix > 0 and ix < NX - 1:
					p += Vector3(rng.randf_range(-0.004, 0.004), rng.randf_range(-0.004, 0.004), rng.randf_range(-0.004, 0.004))
					if iy == NY - 1: p.y += 0.010 + 0.006 * float(ix % 2)
					if iz == 0 or iz == NZ - 1: p.z += signf(p.z) * 0.008 * float((ix + 1) % 2)
				base.append(p)
				pos.append(p)
				vel.append(Vector3.ZERO)
				var c := Vector3i(ix, iy, iz)
				var wgt := 1.0
				if iy == 0: wgt = 1.4          # floor pan and rails
				if iy == NY - 1: wgt = 0.55    # bonnet and wing tops
				if _engine(c):
					engine_nodes += 1
					wgt = 0.0
				weights.append(wgt)
				total += wgt
				driven.append(1 if ix == 0 else 0)
	var per := (MASS - ENGINE_MASS) / total
	for i in N:
		var m: float = weights[i] * per
		if _engine(_coords(i)): m = ENGINE_MASS / engine_nodes
		inv_mass.append(1265.0 / (m*tare))
	for a in N:
		var ca := _coords(a)
		for b2 in range(a + 1, N):
			var cb := _coords(b2)
			var dd := (cb - ca).abs()
			if dd.x > 1 or dd.y > 1 or dd.z > 1: continue
			if dd.x + dd.y + dd.z == 3: continue
			_beam(a, b2, ca, cb, dd)
	strain.resize(N)
	strain.fill(0.0)
	data.resize(N * 4)
	data.fill(0.0)

func _beam(a: int, b: int, ca: Vector3i, cb: Vector3i, dd: Vector3i) -> void:
	var l := base[a].distance_to(base[b])
	var lo := mini(ca.x, cb.x)
	var y := mini(ca.y, cb.y)
	var edge := ca.z == cb.z and (ca.z == 0 or ca.z == NZ - 1)
	var c := 4.0e-7         # compliance (m/N): sheet metal panels
	var ys := 0.018         # yield strain
	var st := 0.22          # solid stack as a share of the length
	var tr := 0.45          # tensile tear strain
	if dd.x == 1 and dd.y == 0 and dd.z == 0:
		# Members along the load path. The rails low at the sides are the
		# strongest, the crash boxes right behind the bumper the weakest.
		if y == 0 or (y == 1 and edge):
			c = 1.2e-7
			ys = 0.024
		if lo == NX - 2:
			c *= 1.8
			ys = 0.012
		if lo <= 1:
			# Bulkhead and the front of the floor: much stiffer.
			c *= 0.25
			ys *= 2.5
	if dd.z == 1 and dd.x == 0 and dd.y == 0 and ca.x == NX - 1 and y == 1:
		c = 0.8e-7          # bumper beam across the front
		ys = 0.03
	if dd.y == 1 and dd.x == 0 and dd.z == 0:
		c *= 1.5             # wing and bonnet sides fold upward easily
	if dd.x + dd.y + dd.z == 2:
		c *= 2.2             # shear panels
		ys *= 1.3
	var bonnet_x := dd.x == 1 and dd.y == 0 and ca.y == NY - 1 and cb.y == NY - 1
	if bonnet_x:
		# Thin bonnet skin: it holds its length long enough to buckle
		# upward into a tent, then folds at the creases.
		c = 3.0e-7
		ys = 0.06
		st = 0.35
	if dd.y == 1 and y == NY - 2 and ca.z in [1, 2, 3] and cb.z in [1, 2, 3] and not _engine(ca):
		# The bonnet rests on its hinges and latch, not on the engine bay:
		# little holds its middle down once it starts to fold.
		c = 1.5e-5
		ys = 0.05
		tr = 0.30
	if _engine(ca) and _engine(cb):
		# Engine and gearbox: one rigid block that cannot crush.
		c = 0.0
		ys = 9.0
		st = 0.999
		tr = 9.0
	ba.append(a)
	bb.append(b)
	rest.append(l)
	orig.append(l)
	comp.append(c)
	yield_s.append(ys)
	stack.append(l * st)
	tear.append(tr)
	alive.append(1)

func _barrier(z: float, depth: float, profile: PackedFloat32Array) -> float:
	var u := clampf((z - origin.z) / spacing.z, 0.0, NZ - 1.0)
	var k := mini(int(u), NZ - 2)
	var setback: float = lerpf(SETBACK[k], SETBACK[k + 1], u - k)
	var d := maxf(0.0, depth - setback)
	if not profile.is_empty():
		var v := clampf(z / 0.225 + 4.0, 0.0, 8.0)
		var j := mini(int(v), 7)
		d = lerpf(profile[j], profile[j + 1], v - j)
	return nose - d

## One crash range update. depth: flat barrier stroke at the centre (m),
## profile: post or offset depths across the car (9 lanes, may be empty),
## coarse: the cage field (cage.gd data), from/step: its lattice, decel:
## the car's deceleration (m/s^2, positive while slowing), elapsed: time
## covered by this update (s).
func advance(depth: float, profile: PackedFloat32Array, coarse: PackedFloat32Array, from: Vector3, step: Vector3, decel: float, elapsed: float) -> void:
	var loaded := depth > 0.0 or not profile.is_empty()
	if not loaded or elapsed <= 0.0: return
	if not started:
		started = true
		active = true
	var moving := _depth_was.size() != profile.size() + 1
	if not moving:
		if absf(_depth_was[0] - depth) > 1e-5: moving = true
		for i in profile.size():
			if absf(_depth_was[i + 1] - profile[i]) > 1e-5: moving = true
	_depth_was = PackedFloat32Array([depth])
	_depth_was.append_array(profile)
	if frozen:
		if not moving and decel < 2.0: return
		frozen = false
		active = true
		_quiet = 0
	calls += 1
	# Targets for the rear face come from the coarse cage.
	_from.resize(N)
	_goal.resize(N)
	for i in N:
		if driven[i] == 0: continue
		var f: Vector4 = Cage.field(coarse, base[i], from, step)
		_from[i] = pos[i]
		_goal[i] = base[i] + Vector3(f.x, f.y, f.z)
	var steps := maxi(1, ceili(elapsed * RATE))
	var h := elapsed / steps
	var top := 0.0
	var keep := exp(-DAMP * h)
	for s in steps:
		var t := float(s + 1) / steps
		var prev := pos.duplicate()
		for i in N:
			if driven[i] == 1:
				pos[i] = _from[i].lerp(_goal[i], t)
				continue
			# In the car's frame its deceleration pushes every free mass
			# forward, into the stopped nose.
			vel[i] = vel[i] * keep + Vector3(decel * h, 0.0, 0.0)
			pos[i] += vel[i] * h
		_solve(h)
		for i in N:
			if driven[i] == 1: continue
			var p := pos[i]
			var wall := _barrier(base[i].z, depth, profile)
			# Everything between this node and the bulkhead can only stack
			# so far; past that the coarse cage carries the stroke.
			var c := _coords(i)
			var rear: Vector3 = pos[index(0, c.y, c.z)]
			wall = maxf(wall, rear.x + c.x * spacing.x * 0.22)
			if p.x > wall:
				# Metal pressed on the face grips it.
				p.x = wall
				p.y = lerpf(p.y, prev[i].y, 0.85)
				p.z = lerpf(p.z, prev[i].z, 0.85)
			if p.y < FLOOR - 0.12: p.y = FLOOR - 0.12
			pos[i] = p
			vel[i] = (p - prev[i]) / h
			if vel[i].length_squared() > 900.0: vel[i] = vel[i].normalized() * 30.0
			top = maxf(top, vel[i].length_squared())
		_plastic()
	steps_run += steps
	if not moving and decel < 2.0 and top < SETTLE * SETTLE:
		_quiet += 1
		if _quiet >= 3:
			frozen = true
			active = false
			for i in N: vel[i] = Vector3.ZERO
	else:
		_quiet = 0
	_publish()

func _solve(h: float) -> void:
	var h2 := h * h
	for j in ba.size():
		var a := ba[j]
		var b := bb[j]
		var wa := 0.0 if driven[a] == 1 else inv_mass[a]
		var wb := 0.0 if driven[b] == 1 else inv_mass[b]
		var w := wa + wb
		if w == 0.0: continue
		var d := pos[b] - pos[a]
		var l := d.length()
		if l < 1e-6: continue
		var target := rest[j]
		var alpha := comp[j] / h2
		if alive[j] == 0:
			if l >= stack[j]: continue
			target = stack[j]
			alpha = 0.0
		elif l < stack[j]:
			target = stack[j]
			alpha = 0.0
		var dl := (target - l) / (w + alpha)
		var corr := d * (dl / l)
		pos[a] -= corr * wa
		pos[b] += corr * wb

func _plastic() -> void:
	for j in ba.size():
		if alive[j] == 0: continue
		var l := pos[ba[j]].distance_to(pos[bb[j]])
		var e := (l - rest[j]) / rest[j]
		if absf(e) > yield_s[j]:
			rest[j] = l - signf(e) * yield_s[j] * rest[j]
			rest[j] = maxf(rest[j], stack[j])
			var s := absf(rest[j] - orig[j]) / orig[j]
			strain[ba[j]] = maxf(strain[ba[j]], s)
			strain[bb[j]] = maxf(strain[bb[j]], s)
		if (l - orig[j]) / orig[j] > tear[j]:
			alive[j] = 0
			torn += 1

func _publish() -> void:
	for i in N:
		var d := pos[i] - base[i]
		data[i * 4] = d.x
		data[i * 4 + 1] = d.y
		data[i * 4 + 2] = d.z
		data[i * 4 + 3] = minf(1.0, strain[i] * 2.0)

## Trilinear blend of the net's displacement at a body-space rest point.
static func at(values: PackedFloat32Array, p: Vector3, from: Vector3, step: Vector3) -> Vector4:
	if values.size() < N * 4: return Vector4.ZERO
	var u := ((p - from) / step).clamp(Vector3.ZERO, Vector3(NX - 1, NY - 1, NZ - 1))
	var i0 := Vector3i(mini(int(u.x), NX - 2), mini(int(u.y), NY - 2), mini(int(u.z), NZ - 2))
	var f := u - Vector3(i0)
	var out := Vector4.ZERO
	for dx in 2:
		for dy in 2:
			for dz in 2:
				var w := (f.x if dx else 1.0 - f.x) * (f.y if dy else 1.0 - f.y) * (f.z if dz else 1.0 - f.z)
				if w == 0.0: continue
				var k := index(i0.x + dx, i0.y + dy, i0.z + dz) * 4
				out += Vector4(values[k], values[k + 1], values[k + 2], values[k + 3]) * w
	return out

## Where a body point that sat at rest x now is, and how far the barrier
## face at that point's z has come (both in body x).
func point_x(p: Vector3) -> float:
	return p.x + at(data, p, origin, spacing).x

func face_x(z: float, depth: float, profile: PackedFloat32Array) -> float:
	return _barrier(z, depth, profile)

## Barrier face at z for the latest update.
func face_now(z: float) -> float:
	if _depth_was.is_empty(): return INF
	return _barrier(z, _depth_was[0], _depth_was.slice(1))
