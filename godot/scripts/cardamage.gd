class_name CarDamage
extends Node
## Crash damage you can see on a car, part by part. The body dents in where it was hit (deeper the harder the hit);
## a hard knock on an end crumples that end back and buckles the bonnet up; a front or rear bumper survives a
## parking knock, is torn loose at one end by a real crash, hangs and swings, and comes off on the next hard knock;
## a headlight hit hard falls out onto the road; the windscreen cracks (it is laminated and holds) while a side or
## rear window hit hard bursts into crumbs; a wheel struck from the side is bent, wobbles as it turns and pulls
## the car to that side; a side hit on the driver's door springs it so it no longer shuts; a blow to the front
## splits the radiator (steam) and wears the engine (smoke, less power), and an engine beaten past saving
## catches fire, burns out and leaves a dead, charred car. Works on the car's own copy of its meshes; the work is spread over several
## frames so a crash never stalls the game, and nothing is done until the car is first hit.

const K := preload("res://scripts/meshkit.gd")
const CrashNet := preload("res://scripts/crashnet.gd")
const Soft_DEPTH := 1.70        ## length of the dense front net (lab/softbody.gd DEPTH)

const CELL := 0.4
const BUDGET := 5000            ## vertices looked at per frame
const MAX_DENT := 0.42          ## no vertex is pushed further than this from where it was (by local dents)
const MAX_CRUMPLE := 0.7        ## ...or by an end crumpling back

var car: Car
var _prev_v := Vector3.ZERO
var _state := 0                 ## 0 nothing done yet, 1 preparing, 2 ready
var _parts: Array = []          ## per mesh instance: {mi, orig_mesh, xf, inv, surfs: [{arrays, pos, cpos, opos, idx, cells, name, mat}], dirty}
var _prep_i := 0                ## preparation progress: part, surface, vertex
var _prep_s := 0
var _prep_v := 0
var _hits: Array = []           ## [point, direction into the car, strength] waiting to be applied
var _work: Array = []           ## [part, surface, PackedInt32Array of vertices, next index, point, dir, depth, radius]
var _rebuild_t := 0.0
var _box := AABB()
var _ends := {}                 ## "f"/"r" -> {state: "ok"/"hang"/"off", node, pivot, ang, angv, side}
var _lamps := {}                ## 1 / -1 -> "ok" / "off"
var _pieces: Array = []         ## pieces lying on the road
var _cool := 0.0
var _first := true
var _glass: Array = []          ## window panes: {pi, si, verts: PackedInt32Array, c: centre, n: facing, kind: "front"/"rear"/"side", state}
var _glass_done := false
var _bent := {}                 ## wheel index -> camber (rad)
var _steam: CPUParticles3D = null
var _steam_t := 0.0
var _fire := {}                 ## {node, flames, light, snd, t}
var _fire_wait := -1.0          ## seconds of black smoke left before a ruined engine catches fire
var _burnt := false
var _warned := false
var _charred: Array = []        ## [mesh instance, surface, material it had] before the fire
static var _crack_tex: Texture2D = null
static var _flame_tex: Texture2D = null
static var _fire_snd: AudioStreamWAV = null


static func attach(c: Car) -> void:
	if c == null or c.has_node("Damage"):
		return
	var d := CarDamage.new()
	d.name = "Damage"
	d.car = c
	c.add_child(d)


func _ready() -> void:
	process_physics_priority = 10
	_prev_v = car.linear_velocity


## nothing to do as long as the car stands (Car.rest)
func idle() -> bool:
	if car.engine_wear >= 0.95 or not _hits.is_empty() or _state == 1 or _steam_t > 0.0 or _fire_wait > 0.0 or not _fire.is_empty():
		return false
	if _state == 0 and _ends.is_empty():
		return true
	if _net_task >= 0 or not _parts_next.is_empty() or not _work.is_empty() or not _building.is_empty():
		return false
	for part in _parts:
		if part.dirty:
			return false
	for k in _ends:
		if _ends[k].state == "hang":
			return false
	return true


func rest(on: bool) -> void:
	set_process(not on)
	set_physics_process(not on)
	if not on:
		_prev_v = car.linear_velocity


func repair() -> void:
	for p in _parts:
		var pm: MeshInstance3D = p.mi
		pm.mesh = p.orig_mesh
		for si in (p.surfs as Array).size():
			if p.surfs[si].has("bmat") and si < pm.mesh.get_surface_count():
				pm.set_surface_override_material(si, p.surfs[si].ovr)
	for ch in _charred:
		if is_instance_valid(ch[0]):
			(ch[0] as MeshInstance3D).set_surface_override_material(ch[1], ch[2])
	_charred.clear()
	for k in _ends:
		var e: Dictionary = _ends[k]
		if e.has("node") and is_instance_valid(e.node):
			(e.node as Node).queue_free()
		if e.has("under") and is_instance_valid(e.under):
			(e.under as Node).queue_free()
	for k in _lamps:
		var hn := get_node_or_null("../LampHole%d" % int(k))
		if hn:
			hn.queue_free()
	for pc in _pieces:
		if is_instance_valid(pc):
			(pc as Node).queue_free()
	_pieces.clear()
	for wi in _bent:
		car.bend_wheel(int(wi), Basis.IDENTITY)
	_bent.clear()
	if _steam and is_instance_valid(_steam):
		_steam.queue_free()
	_steam = null
	_steam_t = 0.0
	if _fire.has("node") and is_instance_valid(_fire.node):
		(_fire.node as Node).queue_free()
	_fire.clear()
	_fire_wait = -1.0
	_burnt = false
	_warned = false
	_glass.clear()
	_glass_done = false
	_parts.clear()
	_building = {}
	_parts_next = []
	_ends.clear()
	_lamps.clear()
	_hits.clear()
	_work.clear()
	_state = 0


func _physics_process(dt: float) -> void:
	var v := car.linear_velocity
	var dv := v - _prev_v
	_prev_v = v
	if _first:
		_first = false
		return
	_cool = maxf(0.0, _cool - dt)
	if car.freeze:
		return
	var hit := Vector3(dv.x, 0, dv.z).length() - dt * 15.0
	if hit > 2.2:
		# a car that runs into something crumples and stays there: it does not fly back like a ball, and nobody is
		# thrown faster than what hit them was going
		var was := v - dv
		var n := Vector3(dv.x, 0, dv.z).normalized()
		var met := car.closing(was, n)
		if met.x >= 0.0:
			var flat := Vector3(v.x, 0, v.z)
			var back := flat.dot(n)
			var may := was.dot(n) + met.x * 1.16 + 0.5
			if back > may:
				flat -= n * (back - may)
			flat = flat.limit_length(maxf(Vector2(was.x, was.z).length(), met.y) + 1.0)
			if flat.distance_to(Vector3(v.x, 0, v.z)) > 0.05:
				v = Vector3(flat.x, minf(v.y, maxf(was.y, 0.0) + 2.5), flat.z)
				car.linear_velocity = v
				_prev_v = v
				dv = v - was
			hit = minf(hit, met.x * 1.12)
	if hit > 2.2 and _cool <= 0.0:
		_cool = 0.12
		if _net_run == "":
			_v_pre_hit = v - dv
		var held := _tear_off(hit, v - dv)
		if held > 0.0:
			# it gave way: the car goes on, lighter by what that took, and is only dented
			var k := car.mass / (car.mass + held)
			car.linear_velocity = Vector3((v - dv).x * k, minf(v.y, 0.6), (v - dv).z * k)
			car.angular_velocity = _prev_w * 0.9
			_prev_v = car.linear_velocity
			_cool = 0.0
			hit *= 0.22
			if hit < 1.2:
				_prev_w = car.angular_velocity
				return
		_on_hit(hit, dv)
	_prev_w = car.angular_velocity


var _prev_w := Vector3.ZERO

## the signs, railings and benches it touches that cannot hold a hit like this: they fly. What they weigh together, or 0.
func _tear_off(hit: float, was: Vector3) -> float:
	if City.it == null:
		return 0.0
	var st := PhysicsServer3D.body_get_direct_state(car.get_rid())
	if st == null:
		return 0.0
	var sum := 0.0
	for i in st.get_contact_count():
		var b := st.get_contact_collider_object(i) as StaticBody3D
		if b == null or absf(st.get_contact_local_normal(i).y) > 0.7:
			continue
		var w := City.it.break_off(b, st.get_contact_collider_shape(i), was, hit)
		if w <= 0.0 and not (b.has_meta("things") and sum > 0.0):
			return 0.0                              # (something that holds is there too)
		sum += w
	return sum


func _on_hit(s: float, dv: Vector3) -> void:
	var inv := car.global_transform.affine_inverse()
	var p := Vector3.INF
	# where the car touched something: the contact that is not the road under it
	var st := PhysicsServer3D.body_get_direct_state(car.get_rid())
	if st:
		# the touching points that are not the road, averaged by how hard each one pushed: two corners of a
		# flat front against a wall give the middle of the front, not one corner
		var sum := Vector3.ZERO
		var wsum := 0.0
		for i in st.get_contact_count():
			var lp := inv * st.get_contact_local_position(i)
			if lp.y < car.floor_y + 0.25:
				continue
			var imp := st.get_contact_impulse(i).length() + 0.001
			sum += lp * imp
			wsum += imp
		if wsum > 0.0:
			p = sum / wsum
			p.y = clampf(p.y, car.floor_y + 0.35, car.floor_y + 0.75)
	if p == Vector3.INF:
		# a sudden change of speed with nothing touching is not a crash (the car was put somewhere, or stopped)
		if car.get_colliding_bodies().is_empty():
			return
		# none reported: the side the car was pushed away from
		var d := inv.basis * (-dv)
		d.y = 0.0
		if d.length() < 0.01:
			return
		d = d.normalized()
		var hl := car.length * 0.5
		var k := minf(car.half_width / maxf(absf(d.x), 0.001), hl / maxf(absf(d.z), 0.001))
		p = d * k + Vector3(0, car.floor_y + 0.75, 0)
	if _state == 0:
		_state = 1
		_begin_prep()
	_hits.append([p, s])


# ---------------------------------------------------------------- preparation (spread over frames)
func _begin_prep() -> void:
	for mi in Car._meshes(car):
		var m: MeshInstance3D = mi
		if _is_wheel(m) or m.mesh == null or not (m.mesh is ArrayMesh):
			continue
		if m.get_parent() is VehicleWheel3D or m.get_parent().get_parent() is VehicleWheel3D:
			continue
		var xf := Car._rel_xform(m, car)
		var part := {"mi": m, "orig_mesh": m.mesh, "xf": xf, "inv": xf.affine_inverse(), "surfs": [], "dirty": false}
		for si in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(si)
			# spare picture coordinates some models carry: nothing draws with them, and a mesh built again cannot take them
			for k in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
				arr[k] = null
			var mat := m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)
			var om := m.mesh.surface_get_material(si)
			var nm := String(om.resource_name) if om else ""
			var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			# a surface without an index list gets one (0, 1, 2, ...), so pieces can be cut out of it the same way
			var ix: PackedInt32Array
			if arr[Mesh.ARRAY_INDEX] == null:
				ix.resize(pos.size())
				for k in pos.size():
					ix[k] = k
			else:
				ix = arr[Mesh.ARRAY_INDEX]
			part.surfs.append({"arrays": arr, "pos": pos, "cpos": PackedVector3Array(), "idx": ix,
				"cells": {}, "name": nm, "mat": mat, "omat": om, "ovr": m.get_surface_override_material(si)})
		_parts.append(part)
	_box = AABB()
	var first := true
	for part in _parts:
		var m: MeshInstance3D = part.mi
		var b: AABB = (part.xf as Transform3D) * m.mesh.get_aabb()
		_box = b if first else _box.merge(b)
		first = false
	_prep_i = 0
	_prep_s = 0
	_prep_v = 0


func _is_wheel(m: Node) -> bool:
	var n := m
	while n != null and n != car:
		if n is VehicleWheel3D or String(n.name).begins_with("W_") or String(n.name).begins_with("H_"):
			return true
		n = n.get_parent()
	return false


## one frame's share of working out every vertex's place in the car and which cell it falls in
func _prep_step() -> void:
	var budget := BUDGET * 2
	while budget > 0 and _prep_i < _parts.size():
		var part: Dictionary = _parts[_prep_i]
		if _prep_s >= part.surfs.size():
			_prep_i += 1
			_prep_s = 0
			_prep_v = 0
			continue
		var sf: Dictionary = part.surfs[_prep_s]
		var pos: PackedVector3Array = sf.pos
		var cpos: PackedVector3Array = sf.cpos
		var cells: Dictionary = sf.cells
		var xf: Transform3D = part.xf
		var n := pos.size()
		var end := mini(n, _prep_v + budget)
		if _prep_v == 0:
			cpos.resize(n)
		for i in range(_prep_v, end):
			var c := xf * pos[i]
			cpos[i] = c
			var key := int(floor(c.x / CELL)) * 4096 + int(floor(c.z / CELL))
			# plain arrays while filling: a packed array taken out of a dictionary is a copy, so appending to it would be lost
			if cells.has(key):
				(cells[key] as Array).append(i)
			else:
				cells[key] = [i]
		sf.cpos = cpos
		budget -= end - _prep_v
		_prep_v = end
		if _prep_v >= n:
			for k in cells.keys():
				cells[k] = PackedInt32Array(cells[k])
			sf.opos = cpos.duplicate()
			_prep_s += 1
			_prep_v = 0
	if _prep_i >= _parts.size():
		_state = 2


# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	_tick_engine(dt)
	if _state == 1:
		_prep_step()
		return
	if _state != 2:
		_swing(dt)
		return
	if _net_task >= 0 and WorkerThreadPool.is_task_completed(_net_task):
		WorkerThreadPool.wait_for_task_completion(_net_task)
		_net_task = -1
		CrashNet.busy = maxi(0, CrashNet.busy - 1)
		var end := _net_run
		_net_run = ""
		_net_finished(end)
	if not _parts_next.is_empty():
		# glass, wheels, door and engine of last frame's knock: a frame later, so one crash is not all one frame's work
		_parts_hit(_parts_next[0], _parts_next[1])
		_parts_next = []
	elif _work.is_empty() and not _hits.is_empty():
		var h: Array = _hits.pop_front()
		if float(h[1]) >= 4.5:              # a parking knock leaves no mark
			_start_dent(h[0], h[1])
		_tear(h[0], h[1])
		_parts_next = [h[0], h[1]]
	var budget := BUDGET
	while budget > 0 and not _work.is_empty():
		budget -= (_crumple_step(_work[0], budget) if (_work[0] as Array).size() > 8 else _dent_step(_work[0], budget))
		if int(_work[0][3]) >= (_work[0][2] as PackedInt32Array).size():
			_work.pop_front()
	_rebuild_t -= dt
	if not _building.is_empty():
		_rebuild_step()
	elif _work.is_empty() and _rebuild_t <= 0.0:
		for part in _parts:
			if part.dirty:
				_rebuild(part)
				_rebuild_t = 0.1
				break
	_swing(dt)


func _start_dent(p: Vector3, s: float) -> void:
	# the depth grows faster than the knock: a 20 km/h knock is a shallow dent, a 50 km/h one a deep one
	var depth := clampf(0.010 * pow(s - 3.0, 1.25), 0.015, 0.34)
	if _crumple(p, s):
		return
	var radius := clampf(0.45 + s * 0.042, 0.5, 1.25)
	# pushed in towards the middle of the car (along its length for a hit on an end)
	var mid := Vector3(0, p.y, clampf(p.z, _box.position.z + 1.0, _box.end.z - 1.0))
	var dir := mid - p
	dir.y = -0.15 * dir.length()
	if dir.length() < 0.01:
		dir = Vector3(0, -1, 0)
	dir = dir.normalized()
	var r := int(ceil(radius / CELL))
	var cx := int(floor(p.x / CELL))
	var cz := int(floor(p.z / CELL))
	for pi in _parts.size():
		var part: Dictionary = _parts[pi]
		for si in part.surfs.size():
			var cells: Dictionary = part.surfs[si].cells
			var list := PackedInt32Array()
			for ix in range(cx - r, cx + r + 1):
				for iz in range(cz - r, cz + r + 1):
					var key := ix * 4096 + iz
					if cells.has(key):
						list.append_array(cells[key])
			if not list.is_empty():
				_work.append([pi, si, list, 0, p, dir, depth, radius])


## push a share of the vertices near the hit in; returns how many were looked at
func _dent_step(w: Array, budget: int) -> int:
	var part: Dictionary = _parts[w[0]]
	var sf: Dictionary = part.surfs[w[1]]
	var list: PackedInt32Array = w[2]
	var from: int = w[3]
	var end := mini(list.size(), from + budget)
	var p: Vector3 = w[4]
	var dir: Vector3 = w[5]
	var depth: float = w[6]
	var r2: float = float(w[7]) * float(w[7])
	var cpos: PackedVector3Array = sf.cpos
	var opos: PackedVector3Array = sf.opos
	var pos: PackedVector3Array = sf.pos
	var ib: Basis = (part.inv as Transform3D).basis
	var moved := false
	for k in range(from, end):
		var i := list[k]
		var c := cpos[i]
		var d2 := c.distance_squared_to(p)
		if d2 >= r2:
			continue
		var f := 1.0 - d2 / r2
		f = f * f
		# a little unevenness, so the dent is crumpled rather than a smooth dish
		var wob := 0.8 + 0.4 * sin(c.x * 23.0 + c.y * 17.0 + c.z * 29.0)
		var nc := c + dir * (depth * f * wob)
		var off := nc - opos[i]
		if off.length() > MAX_DENT and off.length() > (c - opos[i]).length():
			nc = opos[i] + off.normalized() * maxf(MAX_DENT, (c - opos[i]).length())
		pos[i] += ib * (nc - c)
		cpos[i] = nc
		moved = true
	sf.pos = pos
	sf.cpos = cpos
	w[3] = end
	if moved:
		part.dirty = true
	return maxi(end - from, 1)


## the dented part as a new mesh. A big part (a whole body of several surfaces) is built a surface a frame and shown
## once whole, so a crash does not freeze the game for the time it takes to build all of it at once.
var _building := {}
## Qirol Test crash structure for a hard knock on an end (scripts/crashnet.gd):
## per end "f"/"r" -> CrashNet; the one being run, and its knock.
var _nets := {}
var _net_run := ""
var _net_hit := []
var _net_task := -1
## Velocity just before the knock: a crash lasts several physics frames, so
## the speed it took off is measured from here, not from one frame.
var _v_pre_hit := Vector3.ZERO
var _parts_next: Array = []


func _rebuild(part: Dictionary) -> void:
	part.dirty = false
	_building = {"part": part, "am": ArrayMesh.new(), "keep": [], "si": 0}
	_rebuild_step()


func _rebuild_step() -> void:
	var part: Dictionary = _building.part
	var m: MeshInstance3D = part.mi
	if not is_instance_valid(m):
		_building = {}
		return
	var am: ArrayMesh = _building.am
	var keep: Array = _building.keep
	# up to about 6000 vertices a frame, at least one surface
	var done := 0
	while int(_building.si) < part.surfs.size() and (done == 0 or done < 6000):
		var si: int = _building.si
		var sf: Dictionary = part.surfs[si]
		var arr: Array = (sf.arrays as Array).duplicate()
		arr[Mesh.ARRAY_VERTEX] = sf.pos
		if sf.idx != null:
			arr[Mesh.ARRAY_INDEX] = sf.idx
		if sf.has("col"):
			arr[Mesh.ARRAY_COLOR] = sf.col
		if sf.has("nrm"):
			arr[Mesh.ARRAY_NORMAL] = sf.nrm
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if sf.omat:
			am.surface_set_material(si, sf.omat)
		keep.append(sf.bmat if sf.has("bmat") else m.get_surface_override_material(si))
		done += (sf.pos as PackedVector3Array).size()
		_building.si = si + 1
	if int(_building.si) < part.surfs.size():
		return
	m.mesh = am
	for si in keep.size():
		m.set_surface_override_material(si, keep[si])
	_building = {}


# ---------------------------------------------------------------- bumpers and headlights
func _tear(p: Vector3, s: float) -> void:
	var hl_f := _box.end.z
	var hl_r := _box.position.z
	var span := _box.size.z
	var hw := _box.size.x * 0.5
	var end := ""
	if p.z > hl_f - span * 0.2:
		end = "f"
	elif p.z < hl_r + span * 0.2:
		end = "r"
	if end == "":
		return
	var e: Dictionary = _ends.get(end, {"state": "ok"})
	_ends[end] = e
	# a bumper takes a parking knock; a real crash (about 40 km/h) tears it loose at one end, a very hard one
	# (about 70 km/h) off at once, and a loose one comes off at the next solid knock
	if e.state == "ok" and s >= 10.5:
		_bumper_loose(end, -signf(p.x) if absf(p.x) > hw * 0.15 else (-1.0 if p.x >= 0.0 else 1.0), s >= 19.0)
	elif e.state == "hang" and s >= 8.5:
		_drop(e.node, e.get("ang", 0.0))
		e.state = "off"
	# Lamps on an end the crash structure takes are broken by it when the
	# obstacle reaches them (_net_finished); a lighter knock only where hit.
	if end == "f" and s >= 9.0 and s < 10.0 and absf(p.x) > hw * 0.15:
		_lamp_off(signf(p.x))


## cut the triangles that match from the body copy and give them back as a mesh of their own (car frame)
## the triangles of the outer surfaces that lie wholly inside the box lo..hi (car frame), taken out of the car
## and returned as a mesh of their own. keep(sf) says which surfaces to look at. A plain box test in one loop:
## a body has 100 000 or more triangles, and a call per corner froze the game for a tenth of a second.
func _cut(keep: Callable, lo: Vector3, hi: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	var any := false
	var lx := lo.x
	var ly := lo.y
	var lz := lo.z
	var hx := hi.x
	var hy := hi.y
	var hz := hi.z
	for part in _parts:
		for si in part.surfs.size():
			var sf: Dictionary = part.surfs[si]
			if not keep.call(sf):
				continue
			var idx: PackedInt32Array = sf.idx
			var cpos: PackedVector3Array = sf.cpos
			if idx.is_empty():
				continue
			# which vertices are in the box, once each
			var inside := PackedByteArray()
			inside.resize(cpos.size())
			var some := false
			for i in cpos.size():
				var p := cpos[i]
				if p.x > lx and p.x < hx and p.y > ly and p.y < hy and p.z > lz and p.z < hz:
					inside[i] = 1
					some = true
			if not some:
				continue
			var tri := PackedVector3Array()
			var keep_idx := idx
			var n := idx.size()
			for t in range(0, n - 2, 3):
				var ia := idx[t]
				var ib := idx[t + 1]
				var ic := idx[t + 2]
				if inside[ia] == 1 and inside[ib] == 1 and inside[ic] == 1:
					tri.append(cpos[ia])
					tri.append(cpos[ib])
					tri.append(cpos[ic])
					keep_idx[t + 1] = keep_idx[t]
					keep_idx[t + 2] = keep_idx[t]
			if tri.is_empty():
				continue
			sf.idx = keep_idx
			part.dirty = true
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in tri:
				st.add_vertex(v)
			st.generate_normals()
			st.set_material(sf.mat)
			st.commit(out)
			any = true
	return out if any else null


func _bumper_loose(end: String, side: float, at_once: bool) -> void:
	var y0 := car.floor_y + 0.12
	var y1 := car.floor_y + 0.72
	var zf := _box.end.z - 0.34
	var zr := _box.position.z + 0.34
	var big := 1e6
	var mesh := _cut(func(sf): return not Car.glassy(sf.name) and not String(sf.name).begins_with("Lamp"),
		Vector3(-big, y0, zf if end == "f" else -big), Vector3(big, y1, big if end == "f" else zr))
	var e: Dictionary = _ends[end]
	if mesh != null:
		e.under = _under(end, mesh.get_aabb())
	if mesh == null:
		e.state = "off"
		return
	var hw := _box.size.x * 0.5
	var pivot := Node3D.new()
	car.add_child(pivot)
	var hz := _box.end.z - 0.15 if end == "f" else _box.position.z + 0.15
	# the end that stays on: the hinge; the other end drops
	pivot.position = Vector3(side * hw * 0.85, car.floor_y + 0.55, hz)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = -pivot.position
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	e.node = pivot
	e.side = side
	e.ang = 0.0
	e.angv = 2.5
	e.state = "hang"
	if at_once:
		_drop(pivot, 0.0)
		e.state = "off"


func _lamp_off(side: float) -> void:
	if _lamps.get(side, "ok") == "off":
		return
	_lamps[side] = "off"
	var zf := _box.end.z - 0.75
	var big := 1e6
	var kx := _box.size.x * 0.12
	var mesh := _cut(func(sf): return String(sf.name) == "Lamp_White" or Car.glassy(sf.name),
		Vector3(kx if side > 0.0 else -big, -big, zf), Vector3(big if side > 0.0 else -kx, car.floor_y + 1.05, big))
	if mesh == null:
		return
	# the empty socket where the lamp was: a dark housing with its reflector bowl and a loose wire
	var hp := {}
	var la := mesh.get_aabb()
	var hx := la.get_center().x
	var hy := la.get_center().y
	var hz := la.position.z + la.size.z * 0.3
	var hsz := Vector3(la.size.x * 0.8, la.size.y * 0.75, maxf(la.size.z * 0.5, 0.06))
	K.box(StreetKit._st(hp, "matte"), Vector3(hx, hy, hz), hsz, K.lin("2a2c2f"))
	K.disc(StreetKit._st(hp, "steel"), Vector3(hx, hy, hz + hsz.z * 0.5 + 0.004), Vector3(0, 0, 1), minf(hsz.x, hsz.y) * 0.35, 14, K.lin("b9bec3"))
	K.tube(StreetKit._st(hp, "matte"), Vector3(hx, hy - hsz.y * 0.3, hz + hsz.z * 0.5), Vector3(hx - side * 0.05, hy - hsz.y * 0.3 - 0.15, hz + hsz.z * 0.5 + 0.05), 0.008, 0.008, 5, K.lin("b8312b"))
	var hmi := MeshInstance3D.new()
	hmi.name = "LampHole%d" % int(side)
	hmi.mesh = StreetKit.finish(hp)
	car.add_child(hmi)
	var holder := Node3D.new()
	car.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a fallen lamp is not lit
	for si in mesh.get_surface_count():
		var m := mesh.surface_get_material(si)
		if m is StandardMaterial3D:
			var dm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
			dm.emission_enabled = false
			mesh.surface_set_material(si, dm)
	holder.add_child(mi)
	_drop(holder, 0.0)


## what is under a bumper, shown when it comes loose: a dark panel closing the body where the bumper sat, the steel
## crash beam on its two crash boxes just behind the skin, at the front the radiator and the cooler under it, at the
## back the silencer and its pipe, and the tow eye. bb: the bumper's own box in the car's frame.
func _under(end: String, bb: AABB) -> Node3D:
	var fr := end == "f"
	var sg := 1.0 if fr else -1.0
	var outer := bb.end.z if fr else bb.position.z      # where the bumper's face was
	var depth := bb.size.z
	var inner := outer - sg * depth                     # where it met the body
	var w := bb.size.x * 0.9
	var y0 := bb.position.y
	var y1 := bb.end.y
	var yc := (y0 + y1) * 0.5
	var hgt := y1 - y0
	var pp := {}
	var mt := StreetKit._st(pp, "matte")
	var stl := StreetKit._st(pp, "steel")
	var z := func(d: float) -> float: return inner + sg * d    # d forward of the body line
	# the panel the bumper covered, set a little into the body, and a floor under it
	K.box(mt, Vector3(0, yc, z.call(0.02)), Vector3(w * 0.96, hgt * 0.92, 0.04), K.lin("2b2d30"))
	K.box(mt, Vector3(0, y0 + 0.03, z.call(depth * 0.4)), Vector3(w * 0.9, 0.025, depth * 0.8), K.lin("232426"))
	if fr:
		# the radiator: a frame, a core of fins, the top tank; the cooler under it; a hose
		var rw := w * 0.62
		var rh := hgt * 0.62
		var ry := yc + hgt * 0.08
		K.box(mt, Vector3(0, ry, z.call(0.05)), Vector3(rw + 0.05, rh + 0.05, 0.04), K.lin("303235"))
		var fins := StreetKit._st(pp, "steel")
		var n := int(rw / 0.03)
		for i in n:
			K.box(fins, Vector3(-rw * 0.5 + (i + 0.5) * rw / n, ry, z.call(0.075)), Vector3(0.01, rh, 0.008), K.lin("74797e"))
		K.box(mt, Vector3(0, ry + rh * 0.5 + 0.02, z.call(0.06)), Vector3(rw + 0.08, 0.05, 0.06), K.lin("1f2123"))
		K.box(stl, Vector3(0, y0 + hgt * 0.15, z.call(0.06)), Vector3(w * 0.7, hgt * 0.18, 0.04), K.lin("5b6166"))
		K.tube(mt, Vector3(rw * 0.42, ry + rh * 0.45, z.call(0.05)), Vector3(rw * 0.58, ry - rh * 0.3, z.call(0.04)), 0.022, 0.022, 8, K.lin("101010"))
	else:
		K.tube(stl, Vector3(-w * 0.35, y0 + hgt * 0.2, z.call(0.08)), Vector3(w * 0.1, y0 + hgt * 0.2, z.call(0.08)), minf(0.1, hgt * 0.2), minf(0.1, hgt * 0.2), 14, K.lin("6a6660"))
		K.tube(stl, Vector3(-w * 0.3, y0 + hgt * 0.15, z.call(0.08)), Vector3(-w * 0.3, y0 + hgt * 0.13, z.call(depth * 0.85)), 0.032, 0.032, 10, K.lin("9a958f"))
	# the crash beam on its two boxes, just behind where the bumper's face was, and the tow eye
	var bz: float = z.call(maxf(depth - 0.1, 0.1))
	K.box(stl, Vector3(0, yc, bz), Vector3(w * 0.98, minf(0.12, hgt * 0.3), 0.08), K.lin("9a9fa4"))
	K.box(stl, Vector3(0, yc + minf(0.06, hgt * 0.15), bz + sg * 0.035), Vector3(w * 0.96, 0.012, 0.015), K.lin("71767b"))
	for sx in [-1.0, 1.0]:
		var cz: float = (float(z.call(0.02)) + bz) * 0.5
		K.box(stl, Vector3(sx * w * 0.36, yc, cz), Vector3(0.09, 0.09, absf(bz - float(z.call(0.02)))), K.lin("80858c"))
	K.tube(stl, Vector3(w * 0.22, yc - 0.06, bz), Vector3(w * 0.22, yc - 0.06, bz + sg * 0.06), 0.016, 0.016, 8, K.lin("c0c4c8"))
	var mi := MeshInstance3D.new()
	mi.name = "Under_" + end
	mi.mesh = StreetKit.finish(pp)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(mi)
	return mi


## a loose piece leaves the car and tumbles onto the road
func _drop(pivot: Node3D, _ang: float) -> void:
	if pivot == null or not is_instance_valid(pivot):
		return
	var mi: MeshInstance3D = pivot.get_child(0)
	var gx := mi.global_transform
	var aabb := mi.mesh.get_aabb()
	var rb := RigidBody3D.new()
	rb.mass = 6.0
	rb.continuous_cd = true
	rb.collision_layer = 0
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(maxf(aabb.size.x, 0.08), maxf(aabb.size.y, 0.06), maxf(aabb.size.z, 0.08))
	cs.shape = sh
	cs.position = aabb.get_center()
	rb.add_child(cs)
	pivot.remove_child(mi)
	rb.add_child(mi)
	mi.transform = Transform3D.IDENTITY
	car.get_parent().add_child(rb)
	rb.global_transform = gx
	rb.linear_velocity = car.linear_velocity * 0.85 + Vector3(randf_range(-1, 1), 1.2, randf_range(-1, 1))
	rb.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	pivot.queue_free()
	_pieces.append(rb)
	# pieces on the road go after a minute (or when there are too many)
	var t := get_tree().create_timer(60.0)
	t.timeout.connect(func():
		if is_instance_valid(rb):
			rb.queue_free())
	if _pieces.size() > 6:
		var old = _pieces.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## a hanging bumper swings with the car's movement and drags low
func _swing(dt: float) -> void:
	for k in _ends:
		var e: Dictionary = _ends[k]
		if e.state != "hang" or not is_instance_valid(e.node):
			continue
		var pv: Node3D = e.node
		var lv: Vector3 = e.get("lv", car.linear_velocity)
		var acc: Vector3 = (car.linear_velocity - lv) / maxf(dt, 0.001)
		e.lv = car.linear_velocity
		var la: Vector3 = car.global_transform.basis.inverse() * acc
		var target := 0.42
		var ang: float = e.ang
		var angv: float = e.angv
		# the free end falls under its weight, bounces on the bumps and swings with the car's sideways pull
		angv += (-(ang - target) * 26.0 - angv * 2.2 + (la.y * 0.05 + la.x * 0.03 * e.side)) * dt
		ang += angv * dt
		ang = clampf(ang, 0.0, 0.75)
		e.ang = ang
		e.angv = angv
		pv.rotation = Vector3(0.12 * ang * (-1.0 if k == "f" else 1.0), 0, e.side * ang)


# ---------------------------------------------------------------- an end crumpling back, the bonnet buckling
## a hard knock on the front or back pushes the whole end in, most at the face and fading back over a length
## that grows with the knock (the crumple zone), more on the side that took it; the bonnet (or boot lid) folds
## up into a ridge
func _crumple(p: Vector3, s: float) -> bool:
	if s < 10.0:
		return false
	var span := _box.size.z
	var front := p.z > _box.end.z - span * 0.22
	var rear := p.z < _box.position.z + span * 0.22
	if not front and not rear:
		return false
	# The struck end goes through the same structure as the Qirol Test car:
	# one end of one car at a time, only while it is being crushed.
	var end := "f" if front else "r"
	if _net_run == end:
		return true          # this end is being solved already; a knock within it adds to the same crush
	if _net_run == "" and (CrashNet.busy == 0 or _nets.has(end)):
		var net = _nets.get(end)
		if net == null:
			net = CrashNet.new(span, _box.size.x, _box.size.y, car.mass)
			_nets[end] = net
		# lab z is to the right of the struck end: the car's -x at the front, +x at the rear
		var across := clampf((-p.x if front else p.x) / maxf(_box.size.x * 0.5, 0.3), -1.0, 1.0)
		var lost := (_v_pre_hit - car.linear_velocity).length()
		net.crush(clampf(maxf(s, lost), s, s * 2.5), across)
		if not net.done:
			_net_run = end
			_net_hit = [p, s]
			CrashNet.busy += 1
			net.sg = 1.0 if front else -1.0
			net.face = _box.end.z if front else _box.position.z
			net.ground = _box.position.y
			net.jobs = _net_jobs(front, net.face)
			# The structure is solved on a worker thread: the game keeps drawing.
			_net_task = WorkerThreadPool.add_task(net.run, false, "crash net")
		return true
	var face := _box.end.z if front else _box.position.z
	var sg := 1.0 if front else -1.0
	var L := clampf(0.3 + (s - 10.0) * 0.045, 0.3, minf(1.1, span * 0.26))
	var depth := clampf((s - 8.5) * 0.03, 0.05, 0.55)
	var lid_y := car.floor_y + 0.78
	for pi in _parts.size():
		var part: Dictionary = _parts[pi]
		for si in part.surfs.size():
			var sf: Dictionary = part.surfs[si]
			var list := PackedInt32Array()
			for key in sf.cells:
				var iz := int(key) - int(round(float(key) / 4096.0)) * 4096
				var z0 := iz * CELL
				if (front and z0 + CELL > face - L - 0.6) or (rear and z0 < face + L + 0.6):
					list.append_array(sf.cells[key])
			if list.is_empty():
				continue
			var glass := Car.glassy(sf.name)
			_work.append([pi, si, list, 0, p, Vector3(0, 0, -sg), depth, L, 1, face, glass])
			if s >= 11.0 and not glass:
				_work.append([pi, si, list, 0, p, Vector3.UP, clampf((s - 9.0) * 0.012, 0.03, 0.16), L + 0.55, 2, face, lid_y])
	return true


## The vertices of the struck end, surface by surface, for the worker.
func _net_jobs(front: bool, face: float) -> Array:
	var jobs: Array = []
	var reach := Soft_DEPTH + 0.5
	for pi in _parts.size():
		var part: Dictionary = _parts[pi]
		for si in part.surfs.size():
			var sf: Dictionary = part.surfs[si]
			if not sf.has("opos"):
				continue
			var list := PackedInt32Array()
			for key in sf.cells:
				var iz := int(key) - int(round(float(key) / 4096.0)) * 4096
				var z0 := iz * CELL
				if (front and z0 + CELL > face - reach) or (not front and z0 < face + reach):
					list.append_array(sf.cells[key])
			if not list.is_empty():
				var nrm: PackedVector3Array = sf.arrays[Mesh.ARRAY_NORMAL] if sf.arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				if sf.has("nrm"): nrm = sf.nrm
				var nd: PackedVector3Array = sf.netd if sf.has("netd") else PackedVector3Array()
				jobs.append({"pi": pi, "si": si, "list": list, "opos": sf.opos, "cpos": sf.cpos, "netd": nd,
					"idx": sf.idx, "nrm": nrm, "xf": (part.xf as Transform3D).basis})
	return jobs


func _exit_tree() -> void:
	if _net_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_net_task)
		_net_task = -1
		CrashNet.busy = maxi(0, CrashNet.busy - 1)


## The net has come to rest: put its shape on the body, then break the parts
## it reached. Each vertex keeps what the net moved it by last time, so a
## second knock on the same end adds only the difference.
func _net_finished(end: String) -> void:
	var net = _nets[end]
	var front := end == "f"
	var face := _box.end.z if front else _box.position.z
	var reach := Soft_DEPTH + 0.5
	for job in net.jobs:
		if job.has("disp"):
			_work.append([job.pi, job.si, job.list, 0, Vector3.ZERO, Vector3.ZERO, 0.0, reach, 3, face, job.disp])
			if job.has("nrm_new") and (job.nrm as PackedVector3Array).size() > 0:
				var sf: Dictionary = _parts[job.pi].surfs[job.si]
				var n: PackedVector3Array = (job.nrm as PackedVector3Array).duplicate()
				var nn: PackedVector3Array = job.nrm_new
				var lst: PackedInt32Array = job.list
				for k in lst.size(): n[lst[k]] = nn[k]
				sf["nrm"] = n
	net.jobs = []
	var p: Vector3 = _net_hit[0]
	var s: float = _net_hit[1]
	if front:
		for side in [-1.0, 1.0]:
			# lab left (-z) is the car's +x at the front
			if net.lamp_broken(side): _lamp_off(-side)
		# (at 50 km/h the front folds up and the car drives on; steam comes from 80, smoke from 110, fire from 145)
		if s >= 22.0 and net.radiator_split(): _steam_t = maxf(_steam_t, 15.0 + s)
		if s >= 30.0 and net.engine_struck():
			car.engine_wear = maxf(car.engine_wear, 0.8)
			if s >= 40.0:
				car.engine_wear = 1.0
				_fire_wait = 3.0

## the work item for an end crumpling (mode 1) or a lid buckling (mode 2)
func _crumple_step(w: Array, budget: int) -> int:
	var part: Dictionary = _parts[w[0]]
	var sf: Dictionary = part.surfs[w[1]]
	var list: PackedInt32Array = w[2]
	var from: int = w[3]
	var end := mini(list.size(), from + budget)
	var p: Vector3 = w[4]
	var dir: Vector3 = w[5]
	var depth: float = w[6]
	var L: float = w[7]
	var mode: int = w[8]
	var face: float = w[9]
	var sg := -dir.z if mode == 1 else (1.0 if face > 0.0 else -1.0)
	var hw := _box.size.x * 0.5
	var cpos: PackedVector3Array = sf.cpos
	var opos: PackedVector3Array = sf.opos
	var pos: PackedVector3Array = sf.pos
	var ib: Basis = (part.inv as Transform3D).basis
	var moved := false
	for k in range(from, end):
		var i := list[k]
		var c := cpos[i]
		var o := opos[i]
		var back := (face - o.z) * sg          # how far behind the face this point was when new
		if back < -0.05 or back > L:
			continue
		if mode == 3 and (back < 0.0 or back > L):
			continue
		var t := clampf(back / L, 0.0, 1.0)
		# the side that took the knock goes in further
		var lat := 1.0 - 0.45 * clampf(absf(o.x - p.x) / maxf(hw * 2.0, 0.5), 0.0, 1.0)
		var wob := 0.75 + 0.5 * sin(o.x * 19.0 + o.y * 31.0 + o.z * 13.0)
		var nc := c
		if mode == 3:
			var city: Vector3 = (w[10] as PackedVector3Array)[k]
			if not sf.has("netd"):
				var z := PackedVector3Array()
				z.resize(opos.size())
				sf["netd"] = z
			var done_d: PackedVector3Array = sf.netd
			nc = c - done_d[i] + city
			done_d[i] = city
			sf.netd = done_d
		elif mode == 1:
			var f := pow(1.0 - t, 0.8) * lat
			nc = c + dir * depth * f * (0.85 + 0.3 * wob)
			# folds: the panel ripples up and down a little as it is pushed back
			nc.y += sin(back * 22.0 + o.x * 3.0) * 0.025 * f * depth / 0.3
			nc.x += sin(back * 17.0 + o.y * 9.0) * 0.015 * f * depth / 0.3
			if (nc - o).length() > MAX_CRUMPLE:
				nc = o + (nc - o).normalized() * MAX_CRUMPLE
		else:
			# the lid: only its top surface, folding into a ridge across the car a little behind the face
			if o.y < float(w[10]):
				continue
			var ridge := sin(clampf((back - 0.1) / maxf(L - 0.1, 0.1), 0.0, 1.0) * PI)
			var across := cos(clampf(o.x / maxf(hw, 0.3), -1.0, 1.0) * PI * 0.5)
			nc = c + Vector3.UP * depth * ridge * (0.45 + 0.55 * across) * lat * (0.8 + 0.4 * wob)
			if (nc - o).length() > MAX_CRUMPLE:
				continue
		pos[i] += ib * (nc - c)
		cpos[i] = nc
		moved = true
	sf.pos = pos
	sf.cpos = cpos
	w[3] = end
	if moved:
		part.dirty = true
	return maxi(end - from, 1)


# ---------------------------------------------------------------- glass, wheels, doors, radiator and engine
func _parts_hit(p: Vector3, s: float) -> void:
	var span := _box.size.z
	var hw := _box.size.x * 0.5
	var end := ""
	if p.z > _box.end.z - span * 0.2:
		end = "f"
	elif p.z < _box.position.z + span * 0.2:
		end = "r"
	_glass_hit(p, s, end)
	_wheel_hit(p, s, end)
	# the driver's door sprung by a hard side knock on it
	if (end == "" or absf(p.x) > hw * 0.8) and s >= 14.0 and car._door != null and signf(p.x) == signf(car._hinge.x) \
			and p.z < car._hinge.z + 0.3 and p.z > car._hinge.z - car._door_len - 0.3:
		car.door_sprung = true
	# the engine sits in front: a blow there wears it most; the radiator behind the grille splits and steams
	var k := 1.25 if end == "f" else (0.3 if end == "r" else 0.45)
	car.engine_wear = minf(1.0, car.engine_wear + Car.wear_of(s) * k)
	# Radiator and engine on a hard end knock: decided by the crash structure
	# (_net_finished) when it reaches them, never by chance.
	car._damage_look()


func _wheel_hit(p: Vector3, s: float, end: String) -> void:
	if s < 15.0:
		return
	var hw := _box.size.x * 0.5
	for wi in car._wheels.size():
		var vw: VehicleWheel3D = car._wheels[wi]
		var wp: Vector3 = vw.get_meta("axle_local", vw.position)
		if signf(wp.x) != signf(p.x) or absf(p.x) < hw * (0.75 if end == "" else 0.4):
			continue
		if absf(wp.z - p.z) > vw.wheel_radius * 1.8 + (0.4 if end != "" else 0.0):
			continue
		var cam := clampf(float(_bent.get(wi, 0.0)) + (s - 14.0) * 0.014, 0.04, 0.2)
		_bent[wi] = cam
		car.bend_wheel(wi, Basis(Vector3(0, 0, 1), cam * signf(wp.x)) * Basis(Vector3(1, 0, 0), cam * 0.5))
	var pull := 0.0
	var drag := 0.0
	for wi in _bent:
		var vw: VehicleWheel3D = car._wheels[int(wi)]
		var axle: Vector3 = vw.get_meta("axle_local", vw.position)
		pull += signf(axle.x) * float(_bent[wi]) * (0.32 if vw.use_as_steering else 0.15)
		drag += float(_bent[wi]) * 0.9
	car.steer_pull = clampf(pull, -0.08, 0.08)
	car.wheel_drag = minf(drag, 0.35)


## the window panes: each connected island of a glass surface, with its centre and which way it faces
func _find_glass() -> void:
	_glass_done = true
	for pi in _parts.size():
		var part: Dictionary = _parts[pi]
		for si in part.surfs.size():
			var sf: Dictionary = part.surfs[si]
			var nm := String(sf.name)
			if not Car.glassy(nm):
				continue
			var idx: PackedInt32Array = sf.idx
			var cp: PackedVector3Array = sf.cpos
			var n := cp.size()
			var par := PackedInt32Array()
			par.resize(n)
			for i in n:
				par[i] = i
			var find := func(a: int) -> int:
				while par[a] != a:
					par[a] = par[par[a]]
					a = par[a]
				return a
			for t in range(0, idx.size() - 2, 3):
				var a: int = find.call(idx[t])
				for q in [idx[t + 1], idx[t + 2]]:
					var b: int = find.call(q)
					if a != b:
						par[b] = a
			# vertices at the same place (seams) join too, so a pane split along a seam stays one pane
			var at := {}
			for i in n:
				var key := Vector3i(roundi(cp[i].x * 200.0), roundi(cp[i].y * 200.0), roundi(cp[i].z * 200.0))
				if at.has(key):
					var a: int = find.call(i)
					var b: int = find.call(int(at[key]))
					if a != b:
						par[b] = a
				else:
					at[key] = i
			var groups := {}
			var nrm := {}
			for t in range(0, idx.size() - 2, 3):
				var r: int = find.call(idx[t])
				var tn := (cp[idx[t + 1]] - cp[idx[t]]).cross(cp[idx[t + 2]] - cp[idx[t]])
				nrm[r] = nrm.get(r, Vector3.ZERO) + tn * (1.0 if tn.dot(cp[idx[t]] - _box.get_center()) >= 0.0 else -1.0)
			for i in n:
				var r: int = find.call(i)
				if not groups.has(r):
					groups[r] = []
				(groups[r] as Array).append(i)
			for r in groups:
				var vs := PackedInt32Array(groups[r])
				if vs.size() < 3:
					continue
				var c := Vector3.ZERO
				for i in vs:
					c += cp[i]
				c /= vs.size()
				var fn: Vector3 = (nrm.get(r, Vector3.UP) as Vector3)
				fn = fn.normalized() if fn.length() > 0.0001 else Vector3.UP
				var kind := "side"
				if fn.z > 0.35 and absf(fn.x) < 0.6:
					kind = "front"
				elif fn.z < -0.35 and absf(fn.x) < 0.6:
					kind = "rear"
				elif absf(fn.x) < 0.45:
					kind = "roof"
				_glass.append({"pi": pi, "si": si, "verts": vs, "c": c, "n": fn, "kind": kind, "state": "ok", "crack": 0.0})


func _glass_hit(p: Vector3, s: float, end: String) -> void:
	if s < 6.5:
		return
	if not _glass_done:
		_find_glass()
	var hw := _box.size.x * 0.5
	for g in _glass:
		if g.state == "gone":
			continue
		var c: Vector3 = g.c
		match String(g.kind):
			"front":
				# laminated: cracks in a web that spreads with each knock, but holds
				if end == "f" and s >= 7.0:
					_crack(g, clampf((s - 6.0) / 9.0, 0.3, 1.0))
				elif s >= 15.0:
					_crack(g, 0.35)
			"rear":
				if end == "r" and s >= 9.5:
					_shatter(g)
			"side":
				# tempered: a hard knock on that side bursts it into crumbs
				var on_side := end == "" or absf(p.x) > hw * 0.8
				if on_side and signf(c.x) == signf(p.x) and absf(c.z - p.z) < 0.9 + s * 0.03 and s >= 9.5:
					_shatter(g)
				elif end != "" and s >= 17.0 and signf(c.x) == signf(p.x) and absf(c.z - p.z) < span_of_end():
					_shatter(g)


func span_of_end() -> float:
	return _box.size.z * 0.45


## a pane's vertices get a colour that the broken-glass material reads: red = how cracked, green = gone
func _glass_cols(g: Dictionary) -> PackedColorArray:
	var part: Dictionary = _parts[g.pi]
	var sf: Dictionary = part.surfs[g.si]
	if not sf.has("col"):
		var col := PackedColorArray()
		col.resize((sf.pos as PackedVector3Array).size())
		col.fill(Color(0, 0, 0, 1))
		sf.col = col
		var mi: MeshInstance3D = part.mi
		var cur := mi.get_surface_override_material(g.si)
		if cur == null:
			cur = sf.mat
		sf.bmat = _broken_mat(cur)
	return sf.col


func _crack(g: Dictionary, k: float) -> void:
	if g.state == "gone" or k <= float(g.crack):
		return
	g.crack = k
	g.state = "cracked"
	var col := _glass_cols(g)
	for i in (g.verts as PackedInt32Array):
		col[i].r = maxf(col[i].r, k)
	_parts[g.pi].surfs[g.si].col = col
	_parts[g.pi].dirty = true


func _shatter(g: Dictionary) -> void:
	if g.state == "gone":
		return
	g.state = "gone"
	var col := _glass_cols(g)
	for i in (g.verts as PackedInt32Array):
		col[i].g = 1.0
	_parts[g.pi].surfs[g.si].col = col
	_parts[g.pi].dirty = true
	# the crumbs: a burst of small bright cubes falling out of the frame
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 60
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.05, 0.2, 0.35)
	p.direction = (g.n as Vector3)
	p.spread = 60.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var bm := BoxMesh.new()
	bm.size = Vector3(0.018, 0.012, 0.018)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.75, 0.85, 0.85, 0.85)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.metallic_specular = 0.9
	mt.roughness = 0.08
	bm.material = mt
	p.mesh = bm
	car.add_child(p)
	p.position = g.c
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


## the glass material with cracks: the pane's own tint and shine, with a web of white cracks where the vertex
## colour says so, and nothing where the glass has fallen out
func _broken_mat(base: Material) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _broken_shader()
	var tint := Color(0.18, 0.2, 0.22, 0.45)
	var rough := 0.05
	if base is StandardMaterial3D:
		var b := base as StandardMaterial3D
		tint = b.albedo_color
		rough = b.roughness
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("rough", rough)
	sm.set_shader_parameter("cracks", _cracks())
	return sm


static var _bshader: Shader = null

static func _broken_shader() -> Shader:
	if _bshader:
		return _bshader
	_bshader = Shader.new()
	_bshader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
uniform vec4 tint : source_color = vec4(0.18, 0.2, 0.22, 0.45);
uniform float rough = 0.05;
uniform sampler2D cracks : filter_linear_mipmap, repeat_enable;
varying vec3 op;
varying vec3 on;
void vertex() {
	op = VERTEX;
	on = NORMAL;
}
void fragment() {
	if (COLOR.g > 0.5) {
		discard;
	}
	vec3 w = pow(abs(on), vec3(4.0));
	w /= (w.x + w.y + w.z + 0.0001);
	float c = texture(cracks, op.zy * 0.9).r * w.x + texture(cracks, op.xz * 0.9).r * w.y + texture(cracks, op.xy * 0.9).r * w.z;
	float line = c * smoothstep(0.02, 0.35, COLOR.r);
	ALBEDO = mix(tint.rgb, vec3(0.86, 0.88, 0.9), line);
	ALPHA = mix(tint.a, 0.92, line);
	ROUGHNESS = mix(rough, 0.55, line);
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
"""
	return _bshader


## a spider's web of cracks: lines running out from a few impact points and rings crossing them
static func _cracks() -> Texture2D:
	if _crack_tex:
		return _crack_tex
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	var plot := func(x: float, y: float, v: float) -> void:
		var ix := posmod(int(x), n)
		var iy := posmod(int(y), n)
		var o := img.get_pixel(ix, iy).r
		img.set_pixel(ix, iy, Color(maxf(o, v), 0, 0))
	var line := func(a: Vector2, b: Vector2, v: float) -> void:
		var steps := int(a.distance_to(b)) + 1
		for k in steps + 1:
			var q := a.lerp(b, float(k) / steps)
			plot.call(q.x, q.y, v)
			plot.call(q.x + 1, q.y, v * 0.55)
			plot.call(q.x, q.y + 1, v * 0.55)
	for ci in 4:
		var c := Vector2(rng.randf() * n, rng.randf() * n)
		var rays: Array = []
		var nr := rng.randi_range(9, 14)
		for r in nr:
			var ang := TAU * (r + rng.randf_range(-0.3, 0.3)) / nr
			var pts: Array = [c]
			var q := c
			var len := rng.randf_range(90.0, 220.0)
			var d := 0.0
			while d < len:
				var stp := rng.randf_range(8.0, 18.0)
				ang += rng.randf_range(-0.25, 0.25)
				var nq := q + Vector2(cos(ang), sin(ang)) * stp
				line.call(q, nq, 1.0 - 0.4 * d / len)
				q = nq
				pts.append(q)
				d += stp
			rays.append(pts)
		# rings joining neighbouring rays at a few distances
		for ring in 4:
			var f := 0.12 + ring * 0.17 + rng.randf_range(-0.04, 0.04)
			for r in nr:
				var pa: Array = rays[r]
				var pb: Array = rays[(r + 1) % nr]
				var ia := mini(int(f * pa.size()), pa.size() - 1)
				var ib := mini(int(f * pb.size()), pb.size() - 1)
				if rng.randf() < 0.8:
					line.call(pa[ia], pb[ib], 0.8)
	img.generate_mipmaps()
	_crack_tex = ImageTexture.create_from_image(img)
	return _crack_tex


# ---------------------------------------------------------------- radiator steam, engine fire, burnt out
func _tick_engine(dt: float) -> void:
	# steam from a split radiator: thick at first, thinning as the coolant runs out
	if _steam_t > 0.0 and not _burnt:
		_steam_t -= dt
		if _steam == null:
			_steam = _make_steam()
		_steam.emitting = _steam_t > 0.0
		# (amount is not touched here: setting it restarts every particle, which freezes the plume into a blob)
		var thin := 1.0 if _steam_t > 20.0 else 0.5
		if absf(_steam.scale_amount_max - thin) > 0.01:
			_steam.scale_amount_min = thin
			_steam.scale_amount_max = thin
	elif _steam and _steam.emitting:
		_steam.emitting = false
	if car.engine_wear >= 0.95 and _fire_wait < 0.0 and _fire.is_empty() and not _burnt:
		_fire_wait = 6.0
	if _fire_wait > 0.0:
		_fire_wait -= dt
		if _fire_wait <= 0.0:
			_ignite()
	if _fire.is_empty():
		return
	_fire.t += dt
	var t: float = _fire.t
	var fl: CPUParticles3D = _fire.flames
	var li: OmniLight3D = _fire.light
	# the fire takes hold, burns for half a minute and dies down to smoke
	var k := clampf(t / 4.0, 0.0, 1.0) * (1.0 - clampf((t - 30.0) / 8.0, 0.0, 1.0))
	fl.emitting = k > 0.05
	fl.scale_amount_min = 0.5 + k * 0.6
	fl.scale_amount_max = 1.0 + k * 1.2
	li.light_energy = k * (2.2 + 0.8 * sin(t * 23.0) + 0.5 * sin(t * 37.0))
	var snd: AudioStreamPlayer3D = _fire.snd
	snd.volume_db = linear_to_db(k * 0.9 + 0.0001) - 2.0
	if t > 9.0 and not _burnt:
		_burn_out()
	if k <= 0.0 and t > 30.0:
		snd.stop()
		fl.emitting = false
		li.visible = false
		return
	# whoever sits in a burning car, or stands right by it, gets burnt
	var m := get_tree().current_scene
	if m and m.get("hero") and m.get("police") and k > 0.3:
		var hero: Node3D = m.hero
		if car.driver == hero:
			m.police.hurt(9.0 * dt)
			if not _warned:
				_warned = true
				m.show_msg("Mashina yonmoqda! Tezda chiqing (F)", 4.0)
		elif hero.global_position.distance_to(car.global_position) < car.length * 0.5 + 0.8:
			m.police.hurt(4.0 * dt)


func _ignite() -> void:
	if OS.has_environment("HURTLOG"):
		print("IGNITE ", car.name, " at ", car.global_position.snappedf(0.1), " damage=", car.damage)
	car.engine_dead = true
	car.damage = 1.0
	car.engine_wear = 1.0
	car._damage_look()
	var root := Node3D.new()
	root.name = "Fire"
	car.add_child(root)
	root.position = Vector3(0, car.floor_y + 1.0, _box.end.z - minf(0.9, _box.size.z * 0.2))
	var fl := CPUParticles3D.new()
	fl.amount = 64
	fl.lifetime = 0.8
	fl.local_coords = false
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fl.emission_box_extents = Vector3(_box.size.x * 0.32, 0.05, 0.35)
	fl.direction = Vector3.UP
	fl.spread = 14.0
	fl.initial_velocity_min = 1.2
	fl.initial_velocity_max = 2.6
	fl.gravity = Vector3(0, 2.5, 0)
	fl.damping_min = 0.5
	fl.damping_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.6))
	sc.add_point(Vector2(0.4, 1.0))
	sc.add_point(Vector2(1, 0.15))
	fl.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.35, 0.95))
	gr.set_color(1, Color(0.35, 0.06, 0.02, 0.0))
	gr.add_point(0.3, Color(1.0, 0.45, 0.08, 0.9))
	gr.add_point(0.7, Color(0.75, 0.15, 0.03, 0.55))
	fl.color_ramp = gr
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.9)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = _flame()
	mt.disable_receive_shadows = true
	q.material = mt
	fl.mesh = q
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fl)
	var li := OmniLight3D.new()
	li.light_color = Color(1.0, 0.55, 0.2)
	li.omni_range = 7.0
	li.shadow_enabled = false
	li.position = Vector3(0, 0.6, 0)
	root.add_child(li)
	var snd := AudioStreamPlayer3D.new()
	snd.stream = _fire_sound()
	snd.unit_size = 6.0
	snd.max_distance = 60.0
	snd.volume_db = -40.0
	root.add_child(snd)
	snd.play()
	fl.emitting = true
	_fire = {"node": root, "flames": fl, "light": li, "snd": snd, "t": 0.0}
	var m := get_tree().current_scene
	if m and m.get("traffic") and m.traffic.has_method("panic"):
		m.traffic.panic(car.global_position, 30.0)


## what a fire leaves: charred, black paint and trim, every window gone, the engine dead
func _burn_out() -> void:
	_burnt = true
	if not _glass_done and _state == 2:
		_find_glass()
	for g in _glass:
		if g.state != "gone":
			_shatter(g)
	var char_mat := StandardMaterial3D.new()
	char_mat.albedo_color = Color(0.05, 0.045, 0.04)
	char_mat.roughness = 0.95
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.16, 0.08, 0.05)
	rust.roughness = 1.0
	for mi in Car._meshes(car):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var om := m.mesh.surface_get_material(si)
			var nm := String(om.resource_name) if om else ""
			if Car.glassy(nm):
				continue
			_charred.append([m, si, m.get_surface_override_material(si)])
			m.set_surface_override_material(si, rust if (nm.begins_with("Body") and (si + m.get_instance_id()) % 3 == 0) else char_mat)
	if _steam:
		_steam.emitting = false


func _make_steam() -> CPUParticles3D:
	# Vapour from the split core comes out under pressure at the grille and
	# the bonnet's front edge, then rises on its own heat and mixes away
	# within a couple of seconds.
	var p := CPUParticles3D.new()
	p.amount = 34
	p.lifetime = 1.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(_box.size.x * 0.32, 0.12, 0.08)
	p.direction = Vector3(0, 0.55, 1.0)
	p.spread = 35.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, 1.1, 0)
	p.damping_min = 1.6
	p.damping_max = 2.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(0.35, 0.9))
	sc.add_point(Vector2(1, 1.7))
	p.scale_amount_curve = sc
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.add_point(0.08, Color(1, 1, 1, 0.85))
	gr.set_color(gr.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = gr
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	var mt := ShaderMaterial.new()
	mt.shader = preload("res://shaders/steam.gdshader")
	mt.set_shader_parameter("grain", load("res://assets/tex/track_grain.png"))
	q.material = mt
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(p)
	p.position = Vector3(0, car.floor_y + 0.72, _box.end.z - 0.18)
	return p


static func _flame() -> Texture2D:
	if _flame_tex:
		return _flame_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			# a teardrop: narrow at the top, round at the bottom
			var w := lerpf(0.25, 0.85, clampf((v + 1.0) * 0.5, 0.0, 1.0))
			var d := sqrt(pow(u / w, 2.0) + pow(v, 2.0))
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	_flame_tex = ImageTexture.create_from_image(img)
	return _flame_tex


## a fire's roar and crackle, made once: low rumbling noise with sharp pops
static func _fire_sound() -> AudioStreamWAV:
	if _fire_snd:
		return _fire_snd
	var rate := 22050
	var n := rate * 3
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var lp := 0.0
	var lp2 := 0.0
	var pop := 0.0
	for i in n:
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.04
		lp2 += (lp - lp2) * 0.1
		if rng.randf() < 0.0009:
			pop = rng.randf_range(0.4, 0.9)
		var crackle := rng.randf_range(-1.0, 1.0) * pop
		pop *= 0.985
		# fade the ends into each other so the loop has no click
		var e := minf(1.0, minf(float(i), float(n - i)) / 600.0)
		var smp := clampf((lp2 * 2.6 + lp * 0.6 + crackle * 0.5) * e, -1.0, 1.0)
		data.encode_s16(i * 2, int(smp * 30000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = rate
	st.data = data
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = n
	_fire_snd = st
	return _fire_snd
