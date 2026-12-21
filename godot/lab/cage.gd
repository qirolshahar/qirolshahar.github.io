extends RefCounted
## Node-beam body cage for the Qirol Test crash range.
##
## A lattice of 7 stations along the car x 3 heights x 5 columns across it
## (105 nodes) is joined by beams. Each beam is an XPBD distance constraint
## with its own compliance, a yield strain beyond which its rest length
## flows (permanent set), a solid-stack length it cannot be crushed below
## and a tension strain at which it breaks. Crumple zones front and rear
## are soft and yield early, the passenger cell is stiff, the roof panel and
## pillars sit in between. Contacts come from the crash range's own load
## cases. Projected load capacity feeds back to the guided impact and press.
##
## The mesh follows the lattice in body.gdshader: every vertex is moved by
## the trilinear blend of the 8 surrounding nodes (free-form deformation),
## and the plastic strain of those nodes drives the small folds, scraped
## paint and cracked glass.
##
## Approach after dicnunz/vehicle-physics (MIT, 63-node XPBD cage with
## plastic beams) and RoniSaroniemi/car-sim-lowpoly (MIT, coarse physical
## nodes driving the mesh plus a shader for small damage). No code copied.
## All stiffness and yield values are gameplay estimates, not factory data.

const NX := 7
const NY := 3
const NZ := 5
const N := NX * NY * NZ
## Body widths in metres, same order as dynamics.gd CARS.
const WIDTH := [1.725, 1.735, 1.662, 1.854, 2.009, 1.76, 1.815, 1.78, 1.85, 1.82, 1.82, 1.88, 1.97, 1.83, 1.96, 1.86, 1.69, 1.76, 1.85, 1.89, 1.84, 2.2, 1.99, 2.05, 2.0, 2.04, 1.7, 1.69, 2.53, 1.56, 1.71, 1.69, 1.9, 1.62, 1.7, 1.68, 1.87, 1.73, 1.76, 1.67, 2.01, 1.78]
## Plan-view set-back of the nose corners behind the bumper centre (m),
## per column across the car. A flat barrier crushes the corners by that
## much less, which gives the measured static crush profile: NHTSA NCAP
## 56 km/h full-width test of a 2004 Chevrolet Malibu (report CAL-04-01),
## C1..C6 = 335, 407, 484, 487, 427, 368 mm across the front, corners at
## about 0.69 to 0.76 of the deepest point.
const SETBACK := [0.14, 0.055, 0.0, 0.055, 0.14]
## Frontal section capacity of the Gentra relative to the generic range
## law. Set so the coupled 56 km/h full-width stroke matches the 585 mm
## NHTSA NCAP static crush of the reference sedan above.
const FRONT_CALIBRATION := 1.07
## Engine and gearbox: the middle of the engine bay cannot be crushed
## shorter than this share of the station spacing, so a deep frontal stroke
## drives the block into the bulkhead and the passenger cell starts to give.
const ENGINE := 0.70
## Body width and tare are specific to each game model.
const SUBSTEPS := 3
const ITERATIONS := 4
const HZ := 60.0
## Furthest a contact face moves into the body per frame (m).
const MAX_STEP := 0.12

var length_m := 4.515
var roof := 1.445
var width := 1.725
var spacing := Vector3.ONE
var origin := Vector3.ZERO
var base := PackedVector3Array()   # start positions (with small imperfections)
var pos := PackedVector3Array()
var prev := PackedVector3Array()
var inv_mass := PackedFloat32Array()
var roof_gap := PackedFloat32Array()
var gap_x := PackedFloat32Array()  # solid length to the next station forward
var lock := PackedByteArray()      # bit 0 x, bit 1 y, bit 2 z held at base
var ba := PackedInt32Array()
var bb := PackedInt32Array()
var rest_len := PackedFloat32Array()
var orig_len := PackedFloat32Array()
var compliance := PackedFloat32Array()
var yield_strain := PackedFloat32Array()
var min_len := PackedFloat32Array()
var break_strain := PackedFloat32Array()
var lam := PackedFloat32Array()
var alive := PackedByteArray()
var broken := 0
var max_disp := 0.0
var plastic_work := 0.0
## For the shader, two rows of N texels: row 0 = (dx, dy, dz, strain),
## row 1 = (x, y, z) length ratio of the most compressed member through the
## node along each axis (1 = untouched), which sets the accordion folds.
var data := PackedFloat32Array()
var _key := PackedFloat32Array()
var _moving := false
var last_travel := 0.0

static func uses(car: int) -> bool:
	return car>=0 and car<WIDTH.size()

static func index(ix: int, iy: int, iz: int) -> int:
	return (ix * NY + iy) * NZ + iz

func _init(car := 0, length := 4.515, height := 1.445, tare:=1265.0, body_width := -1.0) -> void:
	length_m = length
	roof = height
	# Cars in the city pass their own width; the range uses its table.
	width = body_width if body_width > 0.0 else WIDTH[car]
	origin = Vector3(-length_m * 0.5, 0.0, -width * 0.5)
	spacing = Vector3(length_m / (NX - 1), roof / (NY - 1), width / (NZ - 1))
	var masses := PackedFloat32Array()
	var total := 0.0
	for ix in NX:
		for iy in NY:
			for iz in NZ:
				var p := origin + Vector3(ix * spacing.x, iy * spacing.y, iz * spacing.z)
				# Geometric imperfections decide which way a loaded member
				# folds: the bonnet rises, the pillars and doors bow outward.
				if iy == 1 and ix == NX - 2 and iz in [1, 2, 3]: p.y += 0.016
				if iy == 1 and ix == 1 and iz in [1, 2, 3]: p.y += 0.012
				if iy == 1 and ix in [2, 3, 4] and iz in [0, NZ - 1]: p.z += 0.011 * signf(p.z)
				if iy == 2 and ix in [2, 3, 4] and iz == 2: p.y += 0.006
				base.append(p)
				pos.append(p)
				prev.append(p)
				var gap := 0.0
				var weight := [1.6, 1.0, 0.5][iy] as float
				if _virtual(ix, iy):
					# Empty space above the bonnet and the boot lid. The node
					# stands in for the panel at h_mat below it.
					var h_mat := roof * (0.6 if ix >= NX - 2 else 0.7)
					gap = roof - h_mat
					weight = 0.15
				roof_gap.append(gap)
				masses.append(weight)
				total += weight
				lock.append(0)
	for m in masses:
		inv_mass.append(total / (tare * m))
	for a in N:
		var ai := _coords(a)
		for b in range(a + 1, N):
			var bi := _coords(b)
			var dd := (bi - ai).abs()
			if dd.x > 1 or dd.y > 1 or dd.z > 1: continue
			var steps := dd.x + dd.y + dd.z
			if steps == 3: continue # body diagonals add nothing to rigidity here
			_beam(a, b, ai, bi)
	gap_x.resize(N)
	gap_x.fill(0.0)
	for j in ba.size():
		var ca := _coords(ba[j])
		var cb := _coords(bb[j])
		if cb.x == ca.x + 1 and cb.y == ca.y and cb.z == ca.z:
			gap_x[ba[j]] = min_len[j]
	lam.resize(ba.size())
	lam.fill(0.0)
	alive.resize(ba.size())
	alive.fill(1)
	data.resize(N * 8)
	data.fill(0.0)
	for i in N:
		data[N * 4 + i * 4] = 1.0
		data[N * 4 + i * 4 + 1] = 1.0
		data[N * 4 + i * 4 + 2] = 1.0

func _virtual(ix: int, iy: int) -> bool:
	return iy == NY - 1 and (ix <= 1 or ix >= NX - 2)

func _coords(i: int) -> Vector3i:
	return Vector3i(i / (NY * NZ), (i / NZ) % NY, i % NZ)

func _beam(a: int, b: int, ai: Vector3i, bi: Vector3i) -> void:
	var mid_x := (base[a].x + base[b].x) * 0.5 / (length_m * 0.5)
	var crumple := mid_x > 0.45 or mid_x < -0.45
	var k := 4.5e5 if crumple else 6.0e6
	var ys := 0.006 if crumple else 0.03
	var stack := 0.15 if crumple else 0.45
	var tear := 0.30 if crumple else 0.55
	var top := ai.y == NY - 1 and bi.y == NY - 1
	var pillar := (ai.y == NY - 1) != (bi.y == NY - 1)
	var floor_pan := ai.y == 0 and bi.y == 0
	if top:
		k *= 0.35
		ys = minf(ys, 0.010)
		stack = minf(stack, 0.30)
	elif pillar:
		k *= 0.5
		ys = minf(ys, 0.012)
		stack = minf(stack, 0.25)
	elif floor_pan:
		k *= 1.6
	if _virtual(ai.x, ai.y) or _virtual(bi.x, bi.y):
		k = 1.2e4
		ys = 0.0
		stack = 0.05
		tear = 99.0
	# Engine bay between the bulkhead station and the radiator station,
	# floor and belt layers: engine in the middle, wheel, strut tower and
	# hinge pillar at the sides, all a solid block once collapsed.
	var block := mini(ai.x, bi.x) == NX - 3 and maxi(ai.x, bi.x) == NX - 2 \
		and ai.y == bi.y and ai.y < NY - 1 and ai.z == bi.z
	if block: stack = ENGINE
	var length := base[a].distance_to(base[b])
	ba.append(a)
	bb.append(b)
	rest_len.append(length)
	orig_len.append(length)
	compliance.append(1.0 / k)
	yield_strain.append(ys)
	min_len.append(length * stack)
	break_strain.append(tear)

## Load case in body space (x forward, y up from the floor, z to the right):
## front: uniform barrier depth; profile: 9 lane depths across z (post);
## platen: roof crush; left/right: side crush; local_side: side load is a
## hammer at mid-length instead of a full-length wall; rise: the sills and
## floor pan driven up by the wheels on a drop (the roof holds, the car is
## lowered onto its collapsed floor by the caller).
func advance(front: float, profile: PackedFloat32Array, platen: float, left: float, right: float, local_side := false, rise := 0.0, elapsed := 1.0/HZ) -> void:
	var goal := PackedFloat32Array([front, platen, left, right, 1.0 if local_side else 0.0, rise])
	goal.append_array(profile)
	if goal == _key and not _moving:
		return
	if _key.size() != goal.size():
		_key = PackedFloat32Array()
		_key.resize(goal.size())
		_key.fill(0.0)
	var was := _key.duplicate()
	# A load case can jump in one frame (a hammer lands, a drop touches
	# down). The faces walk in at most MAX_STEP per frame, in short
	# substeps, so the skin pushes the metal behind it into a stack instead
	# of passing it, and one frame never costs more than a few milliseconds.
	var jump := 0.0
	for i in goal.size():
		_key[i] = move_toward(was[i], goal[i], MAX_STEP)
		jump = maxf(jump, absf(_key[i] - was[i]))
	_key[4] = goal[4]
	var key := _key
	_set_anchors(key[0] > 0.0 or not profile.is_empty(), key[1] > 0.0, key[2], key[3], key[5] > 0.0)
	var steps := clampi(ceili(jump / 0.035), maxi(1,roundi(elapsed*HZ*SUBSTEPS)), 4)
	var h := elapsed / steps
	var travel := 0.0
	var lanes := PackedFloat32Array()
	lanes.resize(profile.size())
	for sub in steps:
		var t := float(sub + 1) / steps
		for i in profile.size(): lanes[i] = lerpf(was[6 + i], key[6 + i], t)
		# Quasi-static: the crash range already resolves the rigid motion and
		# the load history, so nodes carry no velocity between substeps.
		for i in N:
			prev[i] = pos[i]
		lam.fill(0.0)
		for it in ITERATIONS:
			_solve_beams(h)
			if it==ITERATIONS-1 and max_disp>0.55:self_contact()
			_contacts(lerpf(was[0], key[0], t), lanes, lerpf(was[1], key[1], t), lerpf(was[2], key[2], t), lerpf(was[3], key[3], t), local_side, lerpf(was[5], key[5], t))
			_stack(key[0] > 0.0 or not profile.is_empty(), key[1] > 0.0, key[2] > 0.0, key[3] > 0.0, lerpf(was[2],key[2],t),lerpf(was[3],key[3],t))
		_plastic()
		for i in N:
			travel = maxf(travel, pos[i].distance_squared_to(prev[i]))
	last_travel = sqrt(travel)
	_moving = jump > 0.0 or _key != goal or travel > 2.5e-7
	_publish()

func _set_anchors(front: bool, platen: bool, left: float, right: float, sink: bool) -> void:
	lock.fill(0)
	if sink:
		for ix in NX:
			for iz in NZ:
				if not _virtual(ix, NY - 1): lock[index(ix, NY - 1, iz)] |= 2
		lock[index(3, NY - 1, 2)] |= 5
	if front:
		# The rear half carries its own inertia into the cabin; its crumple
		# zone is not loaded by a frontal hit. Hold it as the reference.
		for ix in 3:
			for iy in NY:
				for iz in NZ:
					lock[index(ix, iy, iz)] = 7
	if platen:
		for ix in NX:
			for iz in NZ:
				lock[index(ix, 0, iz)] |= 2
		lock[index(3, 0, 2)] |= 5
	if left > 0.0 or right > 0.0:
		lock[index(3, 0, 2)] |= 1
		if left > 0.0 and right > 0.0:
			for ix in NX:
				for iy in NY:
					lock[index(ix, iy, 2)] |= 4
		else:
			var far := NZ - 1 if left > 0.0 else 0
			for ix in NX:
				for iy in NY:
					lock[index(ix, iy, far)] |= 4

func _solve_beams(h: float) -> void:
	var h2 := h * h
	for j in ba.size():
		var a := ba[j]
		var b := bb[j]
		if alive[j] == 0:
			# A torn member still cannot pass through the metal it hit.
			if pos[a].distance_squared_to(pos[b]) >= min_len[j] * min_len[j]: continue
		var wa := 0.0 if lock[a] == 7 else inv_mass[a]
		var wb := 0.0 if lock[b] == 7 else inv_mass[b]
		var w := wa + wb
		if w == 0.0: continue
		var d := pos[b] - pos[a]
		var l := d.length()
		if l < 1e-6: continue
		var target := rest_len[j] if alive[j] == 1 else min_len[j]
		var alpha := compliance[j] / h2
		if l < min_len[j]:
			# Collapsed metal stacks up: no further shortening.
			target = min_len[j]
			alpha = 0.0
		var dl := (target - l - alpha * lam[j]) / (w + alpha)
		lam[j] += dl
		var corr := d * (dl / l)
		pos[a] -= corr * wa
		pos[b] += corr * wb

func _contacts(front: float, profile: PackedFloat32Array, platen: float, left: float, right: float, local_side: bool, rise: float) -> void:
	var nose := length_m * 0.5
	var half := width * 0.5
	var plane := roof - platen
	for i in N:
		var p := pos[i]
		var l := lock[i]
		if l & 1: p.x = base[i].x
		if l & 2: p.y = base[i].y
		if l & 4: p.z = base[i].z
		if l == 7:
			pos[i] = p
			continue
		var depth := front
		if not profile.is_empty():
			var u := clampf(p.z / 0.225 + 4.0, 0.0, 8.0)
			var k := mini(int(u), 7)
			depth = lerpf(profile[k], profile[k + 1], u - k)
		# Metal pressed against a face grips it: a node in contact keeps
		# its position along the face (friction), so the roof cannot slide
		# off under the platen and the nose does not skate along the wall.
		var c := _coords(i)
		# The nose skin is where the barrier or the post profile says it is:
		# pressed flat against the face, not drawn back behind it.
		if (depth > 0.0 or not profile.is_empty()) and c.x == NX - 1:
			if profile.is_empty(): depth = maxf(0.0, depth - SETBACK[c.z])
			p.x = base[i].x - depth
			p.y = lerpf(p.y, prev[i].y, 0.8)
			p.z = lerpf(p.z, prev[i].z, 0.8)
		if platen > 0.0 and c.y == NY - 1:
			var top := plane + roof_gap[i]
			if p.y > top:
				p.y = top
				p.x = prev[i].x
				p.z = prev[i].z
		if p.y < 0.0: p.y = 0.0
		if rise > 0.0 and c.y == 0 and p.y < rise: p.y = rise
		var reach := 1.0
		if local_side:
			reach = 1.0 - smoothstep(0.85, 1.9, absf(base[i].x))
		if left > 0.0 and c.z == 0 and p.z < -half + left * reach:
			p.z = -half + left * reach
			p.x = lerpf(p.x, prev[i].x, 0.8)
		if right > 0.0 and c.z == NZ - 1 and p.z > half - right * reach:
			p.z = half - right * reach
			p.x = lerpf(p.x, prev[i].x, 0.8)
		pos[i] = p

## Crushed metal piles up in the order it was hit: a station never passes
## the one in front of it, a column never passes the one beside it. The
## beams do most of this; the pass catches what a few iterations miss.
func _stack(front: bool, platen: bool, left: bool, right: bool, wall_l:float, wall_r:float) -> void:
	var gx := spacing.x * 0.1
	var gy := spacing.y * 0.1
	var gz := spacing.z * 0.1
	if front:
		for iy in NY:
			for iz in NZ:
				for ix in range(NX - 2, 0, -1):
					var i := index(ix, iy, iz)
					var limit := pos[index(ix + 1, iy, iz)].x - maxf(gx, gap_x[i])
					if pos[i].x > limit: pos[i].x = limit
	if front and not left and not right and not platen:
		# A frontal stroke folds the bay up and out, but by much less than
		# it shortens it: rails and the bonnet stay attached to the body.
		for i in N:
			var d := pos[i] - base[i]
			var reach := absf(d.x)
			var side := 0.12 + 0.2 * reach
			var lift := 0.12 + 0.35 * reach
			pos[i].z = base[i].z + clampf(d.z, -side, side)
			pos[i].y = base[i].y + clampf(d.y, -lift, lift)
		# Uneven nose loads (posts, offset face) shear the bay sideways; the
		# columns still keep their order across the car.
		for ix in NX:
			for iy in NY:
				for iz in range(1, NZ):
					var a := index(ix, iy, iz - 1)
					var b := index(ix, iy, iz)
					var short := pos[a].z + gz - pos[b].z
					if short > 0.0:
						pos[a].z -= short * 0.5
						pos[b].z += short * 0.5
	if platen:
		for ix in NX:
			for iz in NZ:
				var i := index(ix, 1, iz)
				var limit := pos[index(ix, 2, iz)].y - gy
				if pos[i].y > limit: pos[i].y = maxf(limit, pos[index(ix, 0, iz)].y + gy)
	if left and right:
		# Project every column into the feasible interval, reserving space
		# for all neighbours. Outer columns can otherwise swap under shear.
		for i in N:
			var column:=i%NZ
			var lo:=-width*0.5+wall_l+column*gz
			var hi:=width*0.5-wall_r-(NZ-1-column)*gz
			pos[i].z=clampf(pos[i].z,lo,hi)
	if left:
		for ix in NX:
			for iy in NY:
				for iz in range(1, NZ - 1 if right else NZ):
					var i := index(ix, iy, iz)
					var limit := pos[index(ix, iy, iz - 1)].z + gz
					if pos[i].z < limit: pos[i].z = limit
	if right:
		for ix in NX:
			for iy in NY:
				for iz in range(NZ - 2, 0 if left else -1, -1):
					var i := index(ix, iy, iz)
					var limit := pos[index(ix, iy, iz + 1)].z - gz
					if pos[i].z > limit: pos[i].z = limit

func _plastic() -> void:
	for j in ba.size():
		if alive[j] == 0: continue
		var l := pos[ba[j]].distance_to(pos[bb[j]])
		var o := orig_len[j]
		if l / o - 1.0 > break_strain[j]:
			alive[j] = 0
			broken += 1
			continue
		var e := (l - rest_len[j]) / o
		var ys := yield_strain[j]
		var flow := 0.0
		if e > ys: flow = e - ys
		elif e < -ys: flow = e + ys
		if flow != 0.0:
			rest_len[j] = maxf(min_len[j], rest_len[j] + flow * o)
			plastic_work += absf(flow * o) / compliance[j] * ys * o

func _publish() -> void:
	var strain := PackedFloat32Array()
	strain.resize(N)
	strain.fill(0.0)
	for j in ba.size():
		var s := 1.0
		if alive[j] == 1:
			var o := orig_len[j]
			if yield_strain[j] == 0.0: continue # placeholder nodes carry no metal
			s = clampf(absf(rest_len[j] - o) / o * 5.5, 0.0, 1.0)
		strain[ba[j]] = maxf(strain[ba[j]], s)
		strain[bb[j]] = maxf(strain[bb[j]], s)
	var squeeze := PackedVector3Array()
	squeeze.resize(N)
	squeeze.fill(Vector3.ONE)
	for j in ba.size():
		if yield_strain[j] == 0.0: continue
		var a := ba[j]
		var b := bb[j]
		var axis := (base[b] - base[a]).abs()
		var k := 0
		if axis.y > axis.x and axis.y > axis.z: k = 1
		elif axis.z > axis.x and axis.z > axis.y: k = 2
		if axis[k] < axis.length() * 0.99: continue # diagonals only shear
		var ratio := pos[a].distance_to(pos[b]) / orig_len[j]
		var qa := squeeze[a]
		qa[k] = minf(qa[k], ratio)
		squeeze[a] = qa
		var qb := squeeze[b]
		qb[k] = minf(qb[k], ratio)
		squeeze[b] = qb
	for i in N:
		data[N * 4 + i * 4] = squeeze[i].x
		data[N * 4 + i * 4 + 1] = squeeze[i].y
		data[N * 4 + i * 4 + 2] = squeeze[i].z
	max_disp = 0.0
	for i in N:
		var d := pos[i] - base[i]
		max_disp = maxf(max_disp, d.length())
		data[i * 4] = d.x
		data[i * 4 + 1] = d.y
		data[i * 4 + 2] = d.z
		data[i * 4 + 3] = strain[i]
	if mirrored:mirror_field()

## Lattice origin and node spacing in body space for a car.
static func lattice(car: int, length: float, height: float) -> Array:
	var w: float = WIDTH[car]
	return [Vector3(-length * 0.5, 0.0, -w * 0.5), Vector3(length / (NX - 1), height / (NY - 1), w / (NZ - 1))]

## Trilinear blend of the lattice field at a body-space point (CPU copy of
## the shader lookup, used for the wheel hubs).
static func field(values: PackedFloat32Array, at: Vector3, from: Vector3, step: Vector3) -> Vector4:
	if values.size() < N * 4: return Vector4.ZERO
	var u := ((at - from) / step).clamp(Vector3.ZERO, Vector3(NX - 1, NY - 1, NZ - 1))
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

## Front-only crush fields for coupled cars that are not simulated (the
## cars the train pushes together), keyed by depth in 2 cm steps.
static var _tables := {}
static func front_field(car: int, length: float, height: float, depth: float) -> PackedFloat32Array:
	if not _tables.has(car):
		var c = load("res://lab/cage.gd").new(car, length, height)
		var table := [c.data.duplicate()]
		var d := 0.0
		while d < length * 0.44:
			d += 0.02
			for n in 3: c.advance(d, PackedFloat32Array(), 0.0, 0.0, 0.0)
			table.append(c.data.duplicate())
		_tables[car] = table
	var rows: Array = _tables[car]
	var u := clampf(depth / 0.02, 0.0, rows.size() - 1.0)
	var k := mini(int(u), rows.size() - 2)
	var t := u - k
	var a: PackedFloat32Array = rows[k]
	var b: PackedFloat32Array = rows[k + 1]
	var out := PackedFloat32Array()
	out.resize(a.size())
	for i in a.size():
		out[i] = lerpf(a[i], b[i], t)
	return out

# Project axial yield loads onto the active section. The scalar reduction
# preserves the calibrated strip law for intact metal. A parallel load
# path represents unmeshed components (engine, seats and packed panels).
var reference_load := 0.0
var section := PackedInt32Array()
var mirrored:=false
var axis := 0

func select_section(press:bool, lane:int) -> void:
	mirrored=lane==3
	if mirrored:lane=2
	axis = 1 if press else 0
	section.clear()
	for j in ba.size():
		var a := _coords(ba[j])
		var b := _coords(bb[j])
		if yield_strain[j] <= 0 or a[axis] == b[axis]: continue
		if press:
			if maxi(a.y,b.y) != NY-1: continue
		else:
			if mini(a.x,b.x) < NX-3: continue
			var strip := a.z+b.z
			if lane==4 and strip>3: continue
			if lane in [1,2,3] and absi(strip-int([0,4,2,6][lane]))>1: continue
		section.append(j)
	reference_load = projected_load()

func projected_load() -> float:
	var total := 0.0
	for j in section:
		if not alive[j]: continue
		var link := pos[ba[j]]-pos[bb[j]]
		var projection := absf(link[axis])/maxf(link.length(),0.00001)
		total += projection*yield_strain[j]*orig_len[j]/compliance[j]
	return total

func resistance() -> float:
	if reference_load<=0: return 1.0
	return 0.35+0.65*projected_load()/reference_load

# Solve mirrored post loads in the same node order, then reflect the
# published displacement and squeeze fields into vehicle coordinates.
func mirror_field() -> void:
	for i in N:
		var other:=i+NZ-1-2*(i%NZ)
		if i>other: continue
		for k in 4:
			for start in [0,N*4]:
				var sign_z:float=-1.0 if start==0 and k==2 else 1.0
				var tmp:=data[start+4*i+k]
				data[start+4*i+k]=sign_z*data[start+4*other+k]
				data[start+4*other+k]=sign_z*tmp

# Short-range non-neighbour contact. Sweep on x; skip the volume
# represented by virtual roof nodes and the lattice's local cells.
const CLEARANCE:=0.115
func self_contact() -> void:
	var order:=range(N)
	order.sort_custom(func(a,b):return pos[a].x<pos[b].x)
	for k in N:
		var i:int=order[k]
		if roof_gap[i]>0:continue
		for l in range(k+1,N):
			var j:int=order[l]
			var delta:=pos[j]-pos[i]
			if delta.x>CLEARANCE:break
			if roof_gap[j]>0 or delta.length_squared()>=CLEARANCE*CLEARANCE:continue
			var gap:=(_coords(j)-_coords(i)).abs()
			if maxi(gap.x,maxi(gap.y,gap.z))<=1:continue
			var normal:=delta.normalized() if delta.length_squared()>1e-10 else (base[j]-base[i]).normalized()
			var wi:=normal*inv_mass[i]
			var wj:=normal*inv_mass[j]
			for k_axis in 3:
				if lock[i] & (1<<k_axis):wi[k_axis]=0
				if lock[j] & (1<<k_axis):wj[k_axis]=0
			var denom:=normal.dot(wi+wj)
			if denom<1e-8: continue
			var amount:=(CLEARANCE-delta.length())/denom
			pos[i]-=amount*wi
			pos[j]+=amount*wj

# Broken structural connections at the front door pillar, in solver space.
func pillar_failed(column:int) -> bool:
	if broken<3:return false
	var count:=0
	for j in ba.size():
		if alive[j] or yield_strain[j]<=0:continue
		for id in [ba[j],bb[j]]:
			var c:=_coords(id)
			if c.x==NX-3 and c.y>=1 and absi(c.z-column)<=1:
				count+=1
				break
	return count>=3

func mount_failed(column:int)->bool:
	var failed:=0
	for j in ba.size():
		if alive[j] or yield_strain[j]<=0:continue
		for id in [ba[j],bb[j]]:
			var c:=_coords(id)
			if c.x==NX-2 and c.y<NY-1 and c.z==column:
				failed+=1
				break
	return failed>=2
