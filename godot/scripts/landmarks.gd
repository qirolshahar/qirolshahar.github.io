class_name Landmarks
extends RefCounted
## The city's landmarks: madrasas and a mosque in the style of Samarkand and Bukhara. Baked brick in a
## basket-weave, glazed tile in cobalt and turquoise, a tall portal (peshtoq) with its pointed arch, a ribbed
## turquoise dome on a tiled drum, slim minarets with tile bands. Built from boxes, cylinders and a hemisphere,
## with the patterns drawn by shaders: a few draws each and no textures to load.

static var _mats := {}
static var night := 0.0


static func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	if kind == "dome":
		m.shader = load("res://shaders/dome.gdshader")
	elif kind == "dome_gold":
		m.shader = load("res://shaders/dome.gdshader")
		m.set_shader_parameter("tile", Color(0.2, 0.42, 0.75))
	else:
		m.shader = load("res://shaders/koshin.gdshader")
		match kind:
			"brick":
				m.set_shader_parameter("mode", 0)
				m.set_shader_parameter("base_col", Color(0.78, 0.6, 0.42))
			"tile":
				m.set_shader_parameter("mode", 1)
				m.set_shader_parameter("cell", 0.8)
			"tile_small":
				m.set_shader_parameter("mode", 1)
				m.set_shader_parameter("cell", 0.45)
			"niche":
				m.set_shader_parameter("mode", 2)
				m.set_shader_parameter("base_col", Color(0.45, 0.36, 0.28))
			"stone":
				m.set_shader_parameter("mode", 3)
				m.set_shader_parameter("base_col", Color(0.86, 0.8, 0.69))
	_mats[kind] = m
	return m


static func set_night(k: float) -> void:
	night = k
	for key in _mats:
		if _mats[key] is ShaderMaterial:
			(_mats[key] as ShaderMaterial).set_shader_parameter("night", k)


class Builder:
	var root: Node3D
	var body: StaticBody3D
	var range_end := 900.0

	func _init(parent: Node3D, at: Transform3D, r: float) -> void:
		root = Node3D.new()
		root.transform = at
		parent.add_child(root)
		body = StaticBody3D.new()
		root.add_child(body)
		range_end = r

	## v117: the parts are gathered here and drawn as one mesh per material, so a madrasa is eight draws and not 130
	var _parts := {}          ## [material, casts a shadow] -> [vertices, normals, uv, uv2, indices]

	func _add(mesh: Mesh, m: Material, xf: Transform3D, shadow := true) -> void:
		var key := [m, shadow]
		if not _parts.has(key):
			_parts[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
		var to: Array = _parts[key]
		var arr := (mesh as PrimitiveMesh).get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var first := (to[0] as PackedVector3Array).size()
		var nb := xf.basis.inverse().transposed()
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var own := PackedVector2Array()
		var own_y := PackedVector2Array()
		for i in v.size():
			vs.append(xf * v[i])
			ns.append((nb * n[i]).normalized())
			# where the point is on its own part: the dome's ribs are drawn round its own middle (dome.gdshader)
			own.append(Vector2(v[i].x, v[i].z))
			own_y.append(Vector2(v[i].y, 0.0))
		var flip := xf.basis.determinant() < 0.0
		var ix := PackedInt32Array()
		for i in range(0, idx.size(), 3):
			ix.append(first + idx[i])
			ix.append(first + idx[i + (2 if flip else 1)])
			ix.append(first + idx[i + (1 if flip else 2)])
		to[0].append_array(vs)
		to[1].append_array(ns)
		to[2].append_array(own)
		to[3].append_array(own_y)
		to[4].append_array(ix)

	func done() -> void:
		for shadow in [true, false]:
			var am := ArrayMesh.new()
			for key in _parts:
				if key[1] != shadow:
					continue
				var from: Array = _parts[key]
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = from[0]
				arr[Mesh.ARRAY_NORMAL] = from[1]
				arr[Mesh.ARRAY_TEX_UV] = from[2]
				arr[Mesh.ARRAY_TEX_UV2] = from[3]
				arr[Mesh.ARRAY_INDEX] = from[4]
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				am.surface_set_material(am.get_surface_count() - 1, key[0])
			if am.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.visibility_range_end = range_end
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		_parts.clear()

	## a box standing on y0 (bottom), centred on x, z
	func box(kind: String, c: Vector3, s: Vector3, solid := false, rot := Basis()) -> void:
		var bm := BoxMesh.new()
		bm.size = s
		_add(bm, Landmarks.mat(kind), Transform3D(rot, c + Vector3(0, s.y * 0.5, 0)), s.y > 1.5)
		if solid:
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = s
			cs.shape = sh
			cs.transform = Transform3D(rot, c + Vector3(0, s.y * 0.5, 0))
			body.add_child(cs)

	func cyl(kind: String, c: Vector3, r0: float, r1: float, h: float, segs := 24, solid := false) -> void:
		var cm := CylinderMesh.new()
		cm.bottom_radius = r0
		cm.top_radius = r1
		cm.height = h
		cm.radial_segments = segs
		cm.rings = 1
		_add(cm, Landmarks.mat(kind), Transform3D(Basis(), c + Vector3(0, h * 0.5, 0)), true)
		if solid:
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = maxf(r0, r1)
			sh.height = h
			cs.shape = sh
			cs.position = c + Vector3(0, h * 0.5, 0)
			body.add_child(cs)

	## a bulbous dome on its base ring at c: a hemisphere, stretched up, with a small finial
	func dome(c: Vector3, r: float, stretch := 1.3, kind := "dome") -> void:
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r
		sm.is_hemisphere = true
		sm.radial_segments = 40
		sm.rings = 14
		_add(sm, Landmarks.mat(kind), Transform3D(Basis.from_scale(Vector3(1, stretch, 1)), c), true)
		# the finial: a gold rod with a ball
		var top := c + Vector3(0, r * stretch, 0)
		var fin := CylinderMesh.new()
		fin.top_radius = r * 0.02
		fin.bottom_radius = r * 0.05
		fin.height = r * 0.35
		fin.radial_segments = 8
		_add(fin, _gold(), Transform3D(Basis(), top + Vector3(0, r * 0.17, 0)), false)
		var ball := SphereMesh.new()
		ball.radius = r * 0.06
		ball.height = r * 0.12
		ball.radial_segments = 10
		ball.rings = 6
		_add(ball, _gold(), Transform3D(Basis(), top + Vector3(0, r * 0.3, 0)), false)

	func _gold() -> Material:
		if not Landmarks._mats.has("gold"):
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.85, 0.66, 0.3)
			g.metallic = 0.9
			g.roughness = 0.3
			Landmarks._mats["gold_std"] = g
			Landmarks._mats["gold"] = g
		return Landmarks._mats["gold"]

	## the portal: a tall tiled block with a pointed-arch niche, standing proud of the facade at z = front
	func portal(x: float, front: float, w: float, h: float, d: float) -> void:
		box("tile", Vector3(x, 0, front - d * 0.5), Vector3(w, h, d), true)
		# a band of plain brick framing the tile panel, and the parapet on top
		box("brick", Vector3(x, h, front - d * 0.5), Vector3(w + 0.4, 0.8, d + 0.2))
		var nw := w * 0.5
		var nh := h * 0.55
		# the niche: a rectangle and, on top of it, a square turned 45 degrees: its upper half is the pointed arch
		box("niche", Vector3(x, 0.4, front + 0.02), Vector3(nw, nh, 0.12))
		var sq := nw / sqrt(2.0)
		var diamond := Basis(Vector3(0, 0, 1), PI / 4.0).scaled(Vector3(1, 1, 1))
		var bm := BoxMesh.new()
		bm.size = Vector3(sq, sq, 0.12)
		_add(bm, Landmarks.mat("niche"), Transform3D(Basis.from_scale(Vector3(1, 0.85, 1)) * diamond, Vector3(x, 0.4 + nh, front + 0.02)), false)
		# a white tile frame around the arch
		for sx in [-1.0, 1.0]:
			box("tile_small", Vector3(x + sx * (nw * 0.5 + 0.35), 0, front + 0.01), Vector3(0.5, nh + nw * 0.45, 0.14))
		box("tile_small", Vector3(x, nh + nw * 0.45 + 0.2, front + 0.01), Vector3(nw + 1.2, 0.5, 0.14))
		# the door at the back of the niche
		box("niche", Vector3(x, 0.4, front + 0.05), Vector3(nw * 0.35, nh * 0.45, 0.1))

	## a minaret: tapering brick shaft with tile rings, a lantern with arches, a small dome
	func minaret(c: Vector3, r: float, h: float) -> void:
		cyl("brick", c, r, r * 0.75, h, 20, true)
		for k in 3:
			var y := h * (0.35 + k * 0.22)
			var rr := lerpf(r, r * 0.75, y / h) + 0.06
			cyl("tile", c + Vector3(0, y, 0), rr, rr, h * 0.035, 20)
		var lr := r * 0.75 + 0.35
		cyl("tile", c + Vector3(0, h, 0), lr, lr, r * 1.2, 20)
		cyl("brick", c + Vector3(0, h + r * 1.2, 0), lr + 0.15, lr + 0.15, 0.3, 20)
		dome(c + Vector3(0, h + r * 1.2 + 0.3, 0), lr * 0.9, 1.15)


## a madrasa facing +z of its transform: four wings round a courtyard, the portal in the middle of the front, a big
## dome on a drum behind it, corner towers and two minarets at the back
static func madrasa(parent: Node3D, at: Transform3D, range_end: float) -> Node3D:
	var b := Builder.new(parent, at, range_end)
	var S := 36.0
	var H := 9.0
	b.box("stone", Vector3(0, 0, 0), Vector3(S + 6.0, 0.35, S + 6.0), true)
	var y0 := 0.35
	# wings
	b.box("brick", Vector3(0, y0, S * 0.5 - 4.0), Vector3(S, H, 8.0), true)
	b.box("brick", Vector3(0, y0, -S * 0.5 + 4.0), Vector3(S, H, 8.0), true)
	b.box("brick", Vector3(S * 0.5 - 4.0, y0, 0), Vector3(8.0, H, S - 16.0), true)
	b.box("brick", Vector3(-S * 0.5 + 4.0, y0, 0), Vector3(8.0, H, S - 16.0), true)
	# tile frieze under the parapet, all round
	for f in [[Vector3(0, 0, S * 0.5), Vector3(S + 0.2, 1.6, 0.2)], [Vector3(0, 0, -S * 0.5), Vector3(S + 0.2, 1.6, 0.2)],
			[Vector3(S * 0.5, 0, 0), Vector3(0.2, 1.6, S + 0.2)], [Vector3(-S * 0.5, 0, 0), Vector3(0.2, 1.6, S + 0.2)]]:
		b.box("tile_small", (f[0] as Vector3) + Vector3(0, y0 + H - 2.0, 0), f[1])
	# two rows of arched niches (hujra windows) along the front and sides
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2.0)
		for i in range(-3, 4):
			var x := i * 4.4
			if side == 0 and absi(i) <= 1:
				continue
			for row in 2:
				var y := y0 + 0.9 + row * 3.4
				var p: Vector3 = rot * Vector3(x, 0, S * 0.5 + 0.06)
				b.box("niche", p + Vector3(0, y, 0), Vector3(1.8, 2.4, 0.1) if side % 2 == 0 else Vector3(0.1, 2.4, 1.8))
				var tp: Vector3 = rot * Vector3(x, 0, S * 0.5 + 0.04)
				b.box("tile_small", tp + Vector3(0, y + 2.4, 0), Vector3(2.4, 0.35, 0.1) if side % 2 == 0 else Vector3(0.1, 0.35, 2.4))
	# the portal
	b.portal(0.0, S * 0.5 + 2.6, 15.0, 17.0, 3.2)
	for sx in [-1.0, 1.0]:
		b.cyl("tile", Vector3(sx * 7.9, 0, S * 0.5 + 2.4), 0.75, 0.6, 18.5, 16, true)
		b.dome(Vector3(sx * 7.9, 18.5, S * 0.5 + 2.4), 0.8, 1.2)
	# the drum and the big dome over the back wing
	b.cyl("tile", Vector3(0, y0 + H, -S * 0.5 + 6.0), 6.6, 6.6, 5.5, 40, true)
	b.cyl("brick", Vector3(0, y0 + H + 5.5, -S * 0.5 + 6.0), 6.9, 6.9, 0.5, 40)
	b.dome(Vector3(0, y0 + H + 6.0, -S * 0.5 + 6.0), 7.1, 1.35)
	# corner towers (guldasta) with small domes
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * S * 0.5, 0, sz * S * 0.5)
			b.cyl("brick", c, 1.8, 1.55, y0 + H + 2.0, 20, true)
			b.cyl("tile", c + Vector3(0, y0 + H - 0.6, 0), 1.68, 1.62, 1.4, 20)
			b.dome(c + Vector3(0, y0 + H + 2.0, 0), 1.7, 1.2)
	# minarets at the back corners, a little way out
	for sx in [-1.0, 1.0]:
		b.minaret(Vector3(sx * (S * 0.5 + 4.0), 0, -S * 0.5 - 4.0), 2.0, 32.0)
	b.done()
	return b.root


## a small neighbourhood mosque: a cube with a dome, a portal and one minaret
static func mosque(parent: Node3D, at: Transform3D, range_end: float) -> Node3D:
	var b := Builder.new(parent, at, range_end)
	b.box("stone", Vector3.ZERO, Vector3(24.0, 0.3, 24.0), true)
	b.box("brick", Vector3(0, 0.3, 0), Vector3(16.0, 8.0, 16.0), true)
	b.box("tile_small", Vector3(0, 6.6, 0), Vector3(16.2, 1.4, 16.2))
	b.cyl("tile", Vector3(0, 8.3, 0), 5.4, 5.4, 2.6, 36)
	b.dome(Vector3(0, 10.9, 0), 5.8, 1.3, "dome_gold")
	b.portal(0.0, 8.0 + 1.2, 9.0, 10.5, 2.2)
	b.minaret(Vector3(10.0, 0, -6.0), 1.5, 24.0)
	b.done()
	return b.root
