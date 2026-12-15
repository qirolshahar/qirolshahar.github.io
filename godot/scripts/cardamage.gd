class_name CarDamage
extends Node
## Crash damage you can see on a car: the body dents in where it was hit (deeper the harder the hit), a front or
## rear bumper torn loose at one end hangs and swings, and comes off on the next hard knock, and a headlight hit
## hard falls out onto the road. Works on the car's own copy of its meshes; the work is spread over several
## frames so a crash never stalls the game, and nothing is done until the car is first hit.

const K := preload("res://scripts/meshkit.gd")

const CELL := 0.4
const BUDGET := 5000            ## vertices looked at per frame
const MAX_DENT := 0.42          ## no vertex is pushed further than this from where it was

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


func repair() -> void:
	for p in _parts:
		(p.mi as MeshInstance3D).mesh = p.orig_mesh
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
	_parts.clear()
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
	if hit > 2.2 and _cool <= 0.0:
		_cool = 0.12
		_on_hit(hit, dv)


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
				"cells": {}, "name": nm, "mat": mat, "omat": om})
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
		if n is VehicleWheel3D or String(n.name).begins_with("W_"):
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
	if _state == 1:
		_prep_step()
		return
	if _state != 2:
		_swing(dt)
		return
	if _work.is_empty() and not _hits.is_empty():
		var h: Array = _hits.pop_front()
		_start_dent(h[0], h[1])
		_tear(h[0], h[1])
	var budget := BUDGET
	while budget > 0 and not _work.is_empty():
		budget -= _dent_step(_work[0], budget)
		if int(_work[0][3]) >= (_work[0][2] as PackedInt32Array).size():
			_work.pop_front()
	_rebuild_t -= dt
	if _work.is_empty() and _rebuild_t <= 0.0:
		for part in _parts:
			if part.dirty:
				_rebuild(part)
				_rebuild_t = 0.1
				break
	_swing(dt)


func _start_dent(p: Vector3, s: float) -> void:
	var depth := clampf((s - 2.5) * 0.032, 0.025, 0.34)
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
		if off.length() > MAX_DENT:
			nc = opos[i] + off.normalized() * MAX_DENT
		pos[i] += ib * (nc - c)
		cpos[i] = nc
		moved = true
	sf.pos = pos
	sf.cpos = cpos
	w[3] = end
	if moved:
		part.dirty = true
	return maxi(end - from, 1)


func _rebuild(part: Dictionary) -> void:
	part.dirty = false
	var m: MeshInstance3D = part.mi
	var am := ArrayMesh.new()
	var keep: Array = []
	for si in part.surfs.size():
		var sf: Dictionary = part.surfs[si]
		var arr: Array = (sf.arrays as Array).duplicate()
		arr[Mesh.ARRAY_VERTEX] = sf.pos
		if sf.idx != null:
			arr[Mesh.ARRAY_INDEX] = sf.idx
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if sf.omat:
			am.surface_set_material(si, sf.omat)
		keep.append(m.get_surface_override_material(si))
	m.mesh = am
	for si in keep.size():
		m.set_surface_override_material(si, keep[si])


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
	if e.state == "ok" and s >= 6.5:
		_bumper_loose(end, -signf(p.x) if absf(p.x) > hw * 0.15 else (1.0 if randf() < 0.5 else -1.0), s >= 13.0)
	elif e.state == "hang" and s >= 5.5:
		_drop(e.node, e.get("ang", 0.0))
		e.state = "off"
	if end == "f" and s >= 7.5:
		if absf(p.x) > hw * 0.15:
			_lamp_off(signf(p.x))
		elif s >= 12.0:
			_lamp_off(1.0)
			_lamp_off(-1.0)
		else:
			_lamp_off(1.0 if randf() < 0.5 else -1.0)


## cut the triangles that match from the body copy and give them back as a mesh of their own (car frame)
func _cut(test: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	var any := false
	for part in _parts:
		for si in part.surfs.size():
			var sf: Dictionary = part.surfs[si]
			if not test.call(sf, null):
				continue
			var idx: PackedInt32Array = sf.idx
			var cpos: PackedVector3Array = sf.cpos
			if idx.is_empty():
				continue
			var tri := PackedVector3Array()
			var keep_idx := idx
			var n := idx.size()
			for t in range(0, n - 2, 3):
				var a := cpos[idx[t]]
				var b := cpos[idx[t + 1]]
				var c := cpos[idx[t + 2]]
				if test.call(sf, a) and test.call(sf, b) and test.call(sf, c):
					tri.append(a)
					tri.append(b)
					tri.append(c)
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
	var mesh := _cut(func(sf, v):
		if v == null:
			return not String(sf.name).contains("Glass") and not String(sf.name).begins_with("Lamp")
		var vv: Vector3 = v
		return vv.y > y0 and vv.y < y1 and (vv.z > zf if end == "f" else vv.z < zr))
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
	var mesh := _cut(func(sf, v):
		if v == null:
			return String(sf.name) == "Lamp_White" or String(sf.name).contains("Glass")
		var vv: Vector3 = v
		return vv.z > zf and vv.x * side > _box.size.x * 0.12 and vv.y < car.floor_y + 1.05)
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
