extends SceneTree
# the strips of gutter.py go into the pieces of street paint, under the lines (a second run takes the old ones out first)
const CODE := 88
func _init() -> void:
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var path := "res://models/%s/city.res" % d
		var r = load(path)
		var b := FileAccess.get_file_as_bytes("%s/%s_s.bin" % [OS.get_environment("OUT"), d]).to_float32_array()
		var of := {}
		for i in r.meshes.size():
			if r.kinds[i] == "paint":
				of[Vector2i(roundi(r.origins[i].x / 40.0), roundi(r.origins[i].z / 40.0))] = i
		var rows := {}
		var lost := 0
		for k in range(0, b.size(), 17):
			var m := Vector2(b[k] + b[k + 2], b[k + 1] + b[k + 3]) * 0.5
			var best := -1
			var bd := 170.0
			for q: Vector2i in of:
				var v := (m - Vector2(q) * 40.0).abs()
				if maxf(v.x, v.y) < bd:
					bd = maxf(v.x, v.y)
					best = of[q]
			if best < 0:
				lost += 1
			else:
				rows.get_or_add(best, []).append(k)
		var total := 0
		for i in of.values():
			var m: ArrayMesh = r.meshes[i]
			var a := m.surface_get_arrays(0)
			var mat := m.surface_get_material(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for t in range(0, x.size(), 3):
				if c[x[t]].r8 != CODE:
					keep.append_array(x.slice(t, t + 3))
			var had := v.size()
			while had > 0 and c[had - 1].r8 == CODE:
				had -= 1
			v.resize(had)
			n.resize(had)
			c.resize(had)
			u.resize(had)
			var add := PackedInt32Array()
			var o: Vector3 = r.origins[i]
			for k: int in rows.get(i, []):
				var e := v.size()
				for q in 4:
					v.append(Vector3(b[k + q * 2], b[k + 13 + q] + 0.014, b[k + q * 2 + 1]) - o)
					n.append(Vector3.UP)
					var g: float = b[k + 8 + q % 2]
					u.append(Vector2(b[k + 12] * (q % 2), 0.0 if q < 2 else g + 0.95))
					c.append(Color8(CODE, int(g * 100.0), int(b[k + 10 + q % 2] * 255.0), 255))
				var p := [v[e], v[e + 1], v[e + 2]]
				var up: bool = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).y > 0.0
				# (Godot's front faces run clockwise)
				add.append_array([e, e + 2, e + 1, e + 1, e + 2, e + 3] if up else [e, e + 1, e + 2, e + 1, e + 3, e + 2])
				total += 1
			add.append_array(keep)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TEX_UV] = u
			a[Mesh.ARRAY_INDEX] = add
			a[Mesh.ARRAY_TANGENT] = null
			var w := ArrayMesh.new()
			w.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if m.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES else 0)
			w.surface_set_material(0, mat)
			r.meshes[i] = w
		print(d, " strips ", total, " without a piece ", lost, " saved ", ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))
	quit()
