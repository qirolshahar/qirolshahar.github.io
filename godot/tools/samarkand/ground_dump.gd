extends SceneTree
# the ground triangles of each sheet as the game has them: OUT/<sheet>.bin = count, then x z (3 corners) and the layer
func _init() -> void:
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var r = load("res://models/%s/city.res" % d)
		var o := PackedFloat32Array()
		for i in r.meshes.size():
			if not r.kinds[i] in ["ground"]:
				continue
			var m: ArrayMesh = r.meshes[i]
			for s in m.get_surface_count():
				var a := m.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				var x: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for k in range(0, x.size(), 3):
					var l := roundf(c[x[k]].r * 255.0)
					for q in 3:
						var p: Vector3 = v[x[k + q]] + r.origins[i]
						o.append(p.x)
						o.append(p.z)
					o.append(l)
		var f := FileAccess.open(OS.get_environment("OUT") + "/" + d + ".bin", FileAccess.WRITE)
		f.store_buffer(o.to_byte_array())
		print(d, " ", o.size() / 7, " triangles ", r.kinds.count("ground"))
	quit()
