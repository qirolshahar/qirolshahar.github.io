extends SceneTree
# cuts the town's own ground off where the town ends (edgecut.py): it reached up to a square past its edge and stood out of the land beyond.
# OUT=DIR: without DIR/<sheet>_cut.bin it writes the triangles, with it it cuts them. The same for what is painted on the ground and for the solid ground
func _init() -> void:
	var out := OS.get_environment("OUT")
	for d: String in ["samarkand", "samarkand2", "samarkand3"]:
		var path := "res://models/%s/city.res" % d
		var r = load(path)
		var cut := FileAccess.get_file_as_bytes("%s/%s_cut.bin" % [out, d]).to_float32_array() if FileAccess.file_exists("%s/%s_cut.bin" % [out, d]) else PackedFloat32Array()
		var todo := {}                                                 # mesh -> triangle -> corners (three numbers each, how much of a, b, c)
		for i in range(0, cut.size(), 12):
			var me := int(cut[i])
			if not todo.has(me):
				todo[me] = {}
			if not todo[me].has(int(cut[i + 1])):
				todo[me][int(cut[i + 1])] = []
			if cut[i + 2] > 0.0:
				todo[me][int(cut[i + 1])].append(cut.slice(i + 3, i + 12))
		var raw := PackedFloat32Array()
		var gone := 0
		var made := 0
		for i in r.meshes.size():
			if not r.kinds[i] in ["ground", "paint", "edge"]:
				continue
			var m: ArrayMesh = r.meshes[i]
			var a := m.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var o: Vector3 = r.origins[i]
			if cut.is_empty():
				for t in range(0, x.size(), 3):
					raw.append_array([i, t])
					for k in 3:
						var q := v[x[t + k]] + o
						raw.append_array([q.x, q.y, q.z])
				continue
			if not todo.has(i):
				continue
			for k in a.size():
				if a[k] != null and not k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX, Mesh.ARRAY_TANGENT]:
					push_error("edgecut: an array this tool does not know: %d" % k)
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var u2 = a[Mesh.ARRAY_TEX_UV2]
			var y := PackedInt32Array()
			for t in range(0, x.size(), 3):
				if not todo[i].has(t):
					y.append_array([x[t], x[t + 1], x[t + 2]])
					continue
				gone += 1
				for w: PackedFloat32Array in todo[i][t]:
					for k in 3:
						var p := [x[t], x[t + 1], x[t + 2]]
						var b := [w[k * 3], w[k * 3 + 1], w[k * 3 + 2]]
						y.append(v.size())
						v.append(v[p[0]] * b[0] + v[p[1]] * b[1] + v[p[2]] * b[2])
						n.append((n[p[0]] * b[0] + n[p[1]] * b[1] + n[p[2]] * b[2]).normalized())
						c.append(c[p[0]] * b[0] + c[p[1]] * b[1] + c[p[2]] * b[2])
						u.append(u[p[0]] * b[0] + u[p[1]] * b[1] + u[p[2]] * b[2])
						if u2 != null:
							u2.append(u2[p[0]] * b[0] + u2[p[1]] * b[1] + u2[p[2]] * b[2])
					made += 1
			if y.is_empty():                                           # (nothing of it is left: a mesh has to have something)
				y.append_array([0, 0, 0])
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TEX_UV] = u
			if u2 != null:
				a[Mesh.ARRAY_TEX_UV2] = u2
			a[Mesh.ARRAY_INDEX] = y
			a[Mesh.ARRAY_TANGENT] = null
			var w2 := ArrayMesh.new()
			w2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			w2.surface_set_material(0, m.surface_get_material(0))
			r.meshes[i] = w2
		if cut.is_empty():
			FileAccess.open("%s/%s_tri.bin" % [out, d], FileAccess.WRITE).store_buffer(raw.to_byte_array())
			print(d, " triangles ", raw.size() / 11)
		else:
			print(d, " cut ", gone, " into ", made, " saved ", ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))
		_solid(out, d)
	quit()


func _solid(out: String, d: String) -> void:
	var path := "res://models/%s/solid.res" % d
	var r = load(path)
	var f := "%s/%s_solid_cut.bin" % [out, d]
	var cut := FileAccess.get_file_as_bytes(f).to_float32_array() if FileAccess.file_exists(f) else PackedFloat32Array()
	var raw := PackedFloat32Array()
	var todo := {}
	for i in range(0, cut.size(), 12):
		var key := Vector2i(int(cut[i]), int(cut[i + 1]))
		if not todo.has(key):
			todo[key] = []
		if cut[i + 2] > 0.0:
			todo[key].append(cut.slice(i + 3, i + 12))
	for i in r.faces.size():
		if r.kinds[i] != "ground":
			continue
		var v: PackedVector3Array = r.faces[i]
		var o: Vector3 = r.origins[i]
		var y := PackedVector3Array()
		for t in range(0, v.size(), 3):
			if cut.is_empty():
				raw.append_array([i, t])
				for k in 3:
					raw.append_array([v[t + k].x + o.x, v[t + k].y + o.y, v[t + k].z + o.z])
			elif not todo.has(Vector2i(i, t)):
				y.append_array([v[t], v[t + 1], v[t + 2]])
			else:
				for w: PackedFloat32Array in todo[Vector2i(i, t)]:
					for k in 3:
						y.append(v[t] * w[k * 3] + v[t + 1] * w[k * 3 + 1] + v[t + 2] * w[k * 3 + 2])
		if not cut.is_empty():
			r.faces[i] = y
	if cut.is_empty():
		FileAccess.open("%s/%s_solid_tri.bin" % [out, d], FileAccess.WRITE).store_buffer(raw.to_byte_array())
		print(d, " solid triangles ", raw.size() / 11)
	else:
		print(d, " solid cut ", todo.size(), " saved ", ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))
