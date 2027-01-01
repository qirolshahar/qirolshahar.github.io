extends SceneTree
# turns the faces kerbside.py found looking into the ground (the same walk over the meshes as gutter_dump.gd)
func _init() -> void:
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var path := "res://models/%s/city.res" % d
		var r = load(path)
		var turn := FileAccess.get_file_as_bytes("%s/%s_t.bin" % [OS.get_environment("OUT"), d])
		var at := 0
		var done := 0
		var split := 0
		for i in r.meshes.size():
			if not r.kinds[i] in ["ground", "edge"]:
				continue
			var m: ArrayMesh = r.meshes[i]
			assert(m.get_surface_count() == 1)
			var a := m.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var use := PackedByteArray()        # 1: a face that stays has this corner, 2: one that is turned, 3: both
			use.resize(v.size())
			var which := PackedInt32Array()
			for t in range(0, x.size(), 3):
				var w := 1
				if c[x[t]].r8 in [9, 10, 11, 13, 14, 15] and absf(n[x[t]].y) < 0.3:
					if turn[at] == 1:
						w = 2
						which.append(t)
					at += 1
				for q in 3:
					use[x[t + q]] |= w
			if which.is_empty():
				continue
			var twin := {}
			for t in which:
				for q in 3:
					var k := x[t + q]
					if use[k] == 3:
						if not twin.has(k):
							twin[k] = v.size()
							v.append(v[k])
							n.append(-n[k])
							c.append(c[k])
							u.append(u[k])
							split += 1
						x[t + q] = twin[k]
				var s := x[t + 1]
				x[t + 1] = x[t + 2]
				x[t + 2] = s
				done += 1
			for k in use.size():
				if use[k] == 2:
					n[k] = -n[k]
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
		print(d, " faces ", at, " of ", turn.size(), " turned ", done, " corners doubled ", split, " saved ", ResourceSaver.save(r, path, ResourceSaver.FLAG_COMPRESS))
	quit()
