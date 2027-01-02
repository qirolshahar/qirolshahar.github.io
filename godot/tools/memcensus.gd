extends RefCounted
## v165: what the memory is spent on, when MEMLOG=2: every mesh, picture, shape and crowd in the scene, by where it came from
static func run(tree: SceneTree) -> void:
	var tex := {}
	var mesh := {}
	var shape := {}
	var mm := {}
	var nodes := [0, 0]
	var todo: Array = [tree.root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		nodes[0] += 1
		for c in n.get_children(true):
			todo.append(c)
		if n is GeometryInstance3D:
			nodes[1] += 1
			_mat(n.material_override, tex, n); _mat(n.material_overlay, tex, n)
		if n is MeshInstance3D and n.mesh:
			_mesh(n.mesh, mesh, tex, n)
			for i in n.get_surface_override_material_count():
				_mat(n.get_surface_override_material(i), tex, n)
		if n is MultiMeshInstance3D and n.multimesh:
			if not mm.has(n.multimesh):
				mm[n.multimesh] = [n.multimesh.instance_count * (12 + (4 if n.multimesh.use_colors else 0) + (4 if n.multimesh.use_custom_data else 0)) * 4, str(n.get_path())]
			if n.multimesh.mesh:
				_mesh(n.multimesh.mesh, mesh, tex, n)
		if n is CollisionShape3D and n.shape and not shape.has(n.shape):
			var b := 0
			if n.shape is ConcavePolygonShape3D:
				b = n.shape.get_faces().size() * 12
			elif n.shape is HeightMapShape3D:
				b = n.shape.map_data.size() * 4
			elif n.shape is ConvexPolygonShape3D:
				b = n.shape.points.size() * 12
			shape[n.shape] = [b, _where(n.shape, n)]
		for prop in ["texture", "environment", "stream"]:
			var v: Variant = n.get(prop)
			if v is Texture2D:
				_tex(v, tex, n)
	print("CENSUS nodes ", nodes)
	var per := {}
	todo = [[tree.root, ""]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var n: Node = e[0]
		var d: int = str(n.get_path()).split("/").size()
		var k: String = e[1]
		if d <= 7:
			var nm := String(n.name)
			while nm != "" and nm[-1] in "0123456789@_-":
				nm = nm.left(-1)
			k = e[1] + "/" + nm
		if n is GeometryInstance3D:
			var q := k + "  " + n.get_class()
			per[q] = per.get(q, 0) + 1
		for c in n.get_children(true):
			todo.append([c, k])
	var pk: Array = per.keys()
	pk.sort_custom(func(a, b): return per[a] > per[b])
	for k in pk.slice(0, 45):
		print("   NODES %6d %s" % [per[k], k])
	var f := FileAccess.open(OS.get_environment("CENSUS") if OS.get_environment("CENSUS") != "" else "user://census.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"tex": tex.values(), "mesh": mesh.values(), "shape": shape.values()}))
		f.close()
	_sum("TEX", tex)
	_sum("MESH", mesh)
	_sum("SHAPE", shape)
	_sum("MM", mm)
	print("OBJECTS ", Performance.get_monitor(Performance.OBJECT_COUNT), " resources ", Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))

static func _where(r: Resource, n: Node) -> String:
	return r.resource_path if r.resource_path != "" else "@" + str(n.get_path())

static func _mesh(m: Mesh, mesh: Dictionary, tex: Dictionary, n: Node) -> void:
	if mesh.has(m):
		return
	var b := 0
	for i in m.get_surface_count():
		if m is ArrayMesh:
			var f: int = m.surface_get_format(i)
			var v: int = m.surface_get_array_len(i)
			b += v * (RenderingServer.mesh_surface_get_format_vertex_stride(f, v) + RenderingServer.mesh_surface_get_format_normal_tangent_stride(f, v)
				+ RenderingServer.mesh_surface_get_format_attribute_stride(f, v) + RenderingServer.mesh_surface_get_format_skin_stride(f, v)) \
				+ m.surface_get_array_index_len(i) * (2 if v <= 65536 else 4)
		_mat(m.surface_get_material(i), tex, n)
	mesh[m] = [b, _where(m, n)]

static func _mat(m: Material, tex: Dictionary, n: Node) -> void:
	if m == null or tex.has(m):
		return
	tex[m] = [0, "material"]
	_mat(m.next_pass, tex, n)
	if m is ShaderMaterial:
		if m.shader:
			for u in m.shader.get_shader_uniform_list():
				var v: Variant = m.get_shader_parameter(u.name)
				if v is Texture:
					_tex(v, tex, n)
	else:
		for p in m.get_property_list():
			if p.type == TYPE_OBJECT and p.usage & PROPERTY_USAGE_STORAGE:
				var v: Variant = m.get(p.name)
				if v is Texture:
					_tex(v, tex, n)

static func _tex(t: Texture, tex: Dictionary, n: Node) -> void:
	if tex.has(t):
		return
	var b := 0
	if t is Texture2D:
		var im: Image = t.get_image()
		b = im.get_data_size() if im else 0
		tex[t] = [b, _where(t, n), "%dx%d %d" % [t.get_width(), t.get_height(), im.get_format() if im else -1]]
	elif t is TextureLayered:
		var im2: Image = t.get_layer_data(0)
		b = im2.get_data_size() * t.get_layers()
		tex[t] = [b, _where(t, n), "%dx%dx%d %d" % [t.get_width(), t.get_height(), t.get_layers(), t.get_format()]]

static func _sum(what: String, d: Dictionary) -> void:
	var by := {}
	var total := 0
	var all: Array = d.values()
	for e in all:
		total += e[0]
		var w: String = e[1]
		var k := "/".join(w.replace("res://", "").split("/").slice(0, 3)) if not w.begins_with("@") else "/".join(w.split("/").slice(0, 6))
		if not by.has(k):
			by[k] = [0, 0]
		by[k][0] += e[0]; by[k][1] += 1
	print("== %s %d things, %.1f MB" % [what, all.size(), total / 1048576.0])
	var ks: Array = by.keys()
	ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for k in ks.slice(0, 22):
		print("   %7.1f MB %5d  %s" % [by[k][0] / 1048576.0, by[k][1], k])
	all.sort_custom(func(a, b): return a[0] > b[0])
	for e in all.slice(0, 14):
		print("      big %6.1f MB %s %s" % [e[0] / 1048576.0, e[1], e[2] if e.size() > 2 else ""])
