extends RefCounted
## The Qirol Test crash structure, for a car in the city: the calibrated
## node-beam cage (lab/cage.gd) and the dense dynamic front net
## (lab/softbody.gd), run for the struck end of the one car that was hit,
## only while that end is being crushed, then frozen. One update per frame,
## so a crash never stalls the game; at most one net works at a time.
##
## Coordinates: the lab's body space has x along the car (struck end +x),
## y up from the ground, z to the right. CarDamage converts its car frame
## (z forward, x to the left) into this space and back.

const Cage := preload("res://lab/cage.gd")
const Soft := preload("res://lab/softbody.gd")
## Stroke per m/s of speed lost, from the range: 584 mm when a Gentra hits a
## rigid wall at 56 km/h and rebounds about 10 %.
const STROKE_PER_MS := 0.034
const UPDATES := 9          ## frames over which the stroke is applied
const SETTLE := 4           ## frames after it for the metal to come to rest
const UPDATE_S := 1.0 / 120.0
## Part positions in the lab's body space, behind the nose (m), and the
## same rules the range uses (lab/dynamics.gd).
const LAMP := Vector3(-0.0575, 0.70, 0.58)
const RADIATOR := Vector3(-0.27, 0.47, 0.0)
const ENGINE_FRONT := 0.64
const STACK_AHEAD := 0.045

static var busy := 0

var cage
var soft
var length_m := 4.5
var width := 1.8
var height := 1.45
var depth := 0.0
var lanes := PackedFloat32Array()
var decel := 0.0
var step_i := 0
var done := false
var grid: Array

func _init(length: float, w: float, h: float, mass: float) -> void:
	length_m = length
	width = w
	height = h
	cage = Cage.new(0, length, h, mass, w)
	cage.select_section(false, 0)
	soft = Soft.new(length, w, mass)
	grid = Cage.lattice(0, length, h)
	grid[0] = Vector3(-length * 0.5, 0.0, -w * 0.5)
	grid[1] = Vector3(length / (Cage.NX - 1), h / (Cage.NY - 1), w / (Cage.NZ - 1))

## Start (or deepen) a crush of the struck end. speed_lost: m/s the car
## lost in the hit; side: where across the end it was struck, -1 (left) to
## 1 (right) in the lab's z; a hit near a corner loads that side only, like
## the 40 % offset test.
func crush(speed_lost: float, side: float) -> void:
	var stroke := clampf(STROKE_PER_MS * speed_lost, 0.0, length_m * 0.33)
	if stroke <= depth: return
	depth = stroke
	lanes = PackedFloat32Array()
	if absf(side) > 0.35:
		lanes.resize(9)
		var s := signf(side)
		for k in 9:
			var z := (k - 4) * 0.225
			var off := maxf(0.0, -(z * s) + 0.15)
			lanes[k] = depth * clampf(1.0 - off / 0.55, 0.12, 1.0)
	decel = speed_lost / 0.09
	step_i = 0
	done = false

## One update. Returns true once the metal is at rest.
func step() -> bool:
	if done: return true
	var k := mini(step_i + 1, UPDATES)
	var t := float(k) / UPDATES
	var now := depth * t
	var now_lanes := PackedFloat32Array()
	for v in lanes: now_lanes.append(v * t)
	cage.advance(0.0 if not now_lanes.is_empty() else now, now_lanes, 0.0, 0.0, 0.0, false, 0.0, UPDATE_S)
	soft.advance(0.0 if not now_lanes.is_empty() else now, now_lanes, cage.data, grid[0], grid[1], decel if step_i < UPDATES else 0.0, UPDATE_S)
	step_i += 1
	if step_i >= UPDATES + SETTLE:
		done = true
	return done

## Displacement of a body-space rest point, blended as body.gdshader does.
func displacement(p: Vector3) -> Vector3:
	var c: Vector4 = Cage.field(cage.data, p, grid[0], grid[1])
	var u: Vector3 = (p - soft.origin) / soft.spacing
	var w := smoothstep(-0.6, 0.4, u.x) * (1.0 - smoothstep(2.8, 3.5, u.y))
	if w > 0.0:
		var f: Vector4 = Soft.at(soft.data, p, soft.origin, soft.spacing)
		f.x = minf(f.x, c.x + 0.06)
		c = c.lerp(f, w)
	return Vector3(c.x, c.y, c.z)

func _nose() -> float:
	return length_m * 0.5

## Headlamp on the left (-1) or right (1) reached by the barrier.
func lamp_broken(side: float) -> bool:
	return soft.started and soft.face_now(LAMP.z * side) <= _nose() + LAMP.x

## Radiator split: the stack ahead of it is solid against the obstacle.
func radiator_split() -> bool:
	if not soft.started: return false
	for z in [-0.3, 0.0, 0.3]:
		var p := Vector3(_nose() + RADIATOR.x, RADIATOR.y, z)
		if soft.face_now(z) <= soft.point_x(p) + STACK_AHEAD: return true
	return false

## The engine block itself was struck.
func engine_struck() -> bool:
	return soft.started and soft.face_now(0.0) <= _nose() - ENGINE_FRONT

## Worker-thread job: run the whole crush, then work out how far every
## listed vertex moves. Touches only this object and the arrays it was
## given, so the game thread keeps drawing frames meanwhile.
## jobs: [{opos: PackedVector3Array, list: PackedInt32Array}], one per surface.
## Each job gets disp: PackedVector3Array (car frame), aligned with list.
var jobs: Array = []
var sg := 1.0
var face := 0.0
var ground := 0.0

func run() -> void:
	while not step():
		pass
	var half := length_m * 0.5
	for job in jobs:
		var opos: PackedVector3Array = job.opos
		var list: PackedInt32Array = job.list
		var xf: Basis = job.xf          # mesh -> car frame
		var inv: Basis = xf.inverse()
		var nrm: PackedVector3Array = job.nrm
		var disp := PackedVector3Array()
		disp.resize(list.size())
		for k in list.size():
			var vi := list[k]
			var o := opos[vi]
			var back := (face - o.z) * sg
			if back < 0.0 or back > Soft.DEPTH + 0.5:
				continue
			var lab := Vector3(half - back, o.y - ground, -o.x * sg)
			var d := displacement(lab)
			# Accordion folds: sheet shortened to a ratio r along the car keeps
			# its length by folding out of plane, amplitude (L/pi)*sqrt(1-r*r)
			# for a fold length L of 16 cm, like the range's body shader.
			var ahead := displacement(lab + Vector3(0.1, 0.0, 0.0))
			var r := clampf(1.0 + (ahead.x - d.x) / 0.1, 0.05, 1.0)
			var amp := minf(0.16 / PI * sqrt(1.0 - r * r), 0.05)
			if amp > 0.002 and vi < nrm.size():
				var n := (xf * nrm[vi]).normalized()
				var n_lab := Vector3(n.z * sg, n.y, -n.x * sg)
				var jitter := 1.9 * sin(2.3 * lab.z + 1.1 * lab.y) + 0.8 * sin(7.1 * lab.y - 3.3 * lab.z)
				d += n_lab * amp * sin(TAU * back / 0.16 + jitter)
			disp[k] = Vector3(-d.z * sg, d.y, d.x * sg)
		job["disp"] = disp
		# New normals for the moved vertices, so the folds catch the light.
		if job.has("idx") and job.has("cpos"):
			var cpos: PackedVector3Array = (job.cpos as PackedVector3Array).duplicate()
			var old: PackedVector3Array = job.netd
			for k in list.size():
				var vi := list[k]
				cpos[vi] += disp[k] - (old[vi] if vi < old.size() else Vector3.ZERO)
			var moved := {}
			for k in list.size(): moved[list[k]] = k
			var acc := PackedVector3Array()
			acc.resize(list.size())
			var idx: PackedInt32Array = job.idx
			for t in range(0, idx.size() - 2, 3):
				var a := idx[t]
				var b := idx[t + 1]
				var c := idx[t + 2]
				if not (moved.has(a) or moved.has(b) or moved.has(c)): continue
				var fn := (cpos[b] - cpos[a]).cross(cpos[c] - cpos[a])
				for v in [a, b, c]:
					if moved.has(v): acc[moved[v]] += fn
			var out := PackedVector3Array()
			out.resize(list.size())
			for k in list.size():
				var vi := list[k]
				var n := acc[k]
				if n.length_squared() < 1e-12:
					out[k] = nrm[vi] if vi < nrm.size() else Vector3.UP
					continue
				var nl := (inv * n).normalized()
				# keep the mesh's own winding: face the way the old normal did
				if vi < nrm.size() and nl.dot(nrm[vi]) < 0.0: nl = -nl
				out[k] = nl
			job["nrm_new"] = out
