extends SceneTree
# lays asphalt into the gaps seams.py found: a strip from the open edge over to the next asphalt, a hair lower than both
func _init() -> void:
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var path := "res://models/%s/city.res" % d
		var r = load(path)
		var h := FileAccess.get_file_as_bytes("%s/%s_h.bin" % [OS.get_environment("OUT"), d]).to_float32_array()
		var want := {}
		for i in range(0, h.size(), 7):
			for q in 2:
				want[Vector2i(roundi(h[i + q * 2] * 100.0), roundi(h[i + q * 2 + 1] * 100.0))] = true
		var done := 0
		for i in r.meshes.size():
			if r.kinds[i] != "ground":
				continue
			var m: ArrayMesh = r.meshes[i]
			var a := m.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var o: Vector3 = r.origins[i]
			var at := {}
			for k in v.size():
				if c[k].r8 <= 3 and n[k].y > 0.5:
					for e: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var key := Vector2i(roundi((v[k].x + o.x) * 100.0), roundi((v[k].z + o.z) * 100.0)) + e
						if want.has(key) and not (at.has(key) and e != Vector2i.ZERO):
							at[key] = k
			var was := done
			for g in range(0, h.size(), 7):
				var ka = at.get(Vector2i(roundi(h[g] * 100.0), roundi(h[g + 1] * 100.0)))
				var kb = at.get(Vector2i(roundi(h[g + 2] * 100.0), roundi(h[g + 3] * 100.0)))
				if ka == null or kb == null or ka == kb:
					continue
				var w := Vector3(h[g + 4], 0, h[g + 5]) * (h[g + 6] + 0.03)
				var low := Vector3(0, -0.003, 0)
				var f := v.size()
				v.append_array([v[ka] + low, v[kb] + low, v[kb] + w + low, v[ka] + w + low])
				for k: int in [ka, kb, kb, ka]:
					n.append(n[ka])
					c.append(c[k])
					u.append(u[k])
				var up := (v[f + 1] - v[f]).cross(v[f + 2] - v[f]).y
				x.append_array([f, f + 2, f + 1, f, f + 3, f + 2] if up > 0.0 else [f, f + 1, f + 2, f, f + 2, f + 3])
				done += 1
			if done == was:
				continue
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = n
			a[Mesh.ARRAY_COLOR] = c
			a[Mesh.ARRAY_TEX_UV] = u
			a[Mesh.ARRAY_INDEX] = x
			a[Mesh.ARRAY_TANGENT] = null
			var w2 := ArrayMesh.new()
			w2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(0) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			w2.surface_set_material(0, m.surface_get_material(0))
			r.meshes[i] = w2
		print(d, " seams ", h.size() / 7, " filled ", done, " saved ", ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS) if done else "-")
	quit()
