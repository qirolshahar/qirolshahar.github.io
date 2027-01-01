extends SceneTree
# for kerbside.py and gutter.py: OUT/<sheet>_g.bin = ground triangles (x y z ×3, layer), OUT/<sheet>_k.bin = the upright triangles of kerbs,
# slabs and ditches (x y z ×3, n x, n z, layer), in the order kerbside_in.gd meets them
func _init() -> void:
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var r = load("res://models/%s/city.res" % d)
		var g := PackedFloat32Array()
		var k := PackedFloat32Array()
		for i in r.meshes.size():
			if not r.kinds[i] in ["ground", "edge"]:
				continue
			var m: ArrayMesh = r.meshes[i]
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var o: Vector3 = r.origins[i]
				for t in range(0, x.size(), 3):
					var l := c[x[t]].r8
					if l in [9, 10, 11, 13, 14, 15] and absf(n[x[t]].y) < 0.3:
						for q in 3:
							var p := v[x[t + q]] + o
							k.append(p.x)
							k.append(p.y)
							k.append(p.z)
						k.append(n[x[t]].x)
						k.append(n[x[t]].z)
						k.append(l)
					elif l != 10 and n[x[t]].y > 0.6:
						for q in 3:
							var p := v[x[t + q]] + o
							g.append(p.x)
							g.append(p.y)
							g.append(p.z)
						g.append(l)
		for w: Array in [["g", g], ["k", k]]:
			var f := FileAccess.open("%s/%s_%s.bin" % [OS.get_environment("OUT"), d, w[0]], FileAccess.WRITE)
			f.store_buffer((w[1] as PackedFloat32Array).to_byte_array())
		print(d, " ground ", g.size() / 10, " kerb faces ", k.size() / 12)
	quit()
