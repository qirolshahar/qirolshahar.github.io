extends SceneTree
# all ground-like triangles (ground, edge, paint) of the first sheet with corners in world place, layer and uv
func _init() -> void:
	var out := OS.get_environment("OUT")
	var idx := []
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var r: Resource = load("res://models/%s/city.res" % d)
		for i in r.kinds.size():
			var k: String = r.kinds[i]
			if not k in ["ground", "edge", "paint"]: continue
			var a: Array = r.meshes[i].surface_get_arrays(0)
			var f := FileAccess.open("%s/%s_%d.bin" % [out, d, i], FileAccess.WRITE)
			f.store_buffer((a[0] as PackedVector3Array).to_byte_array()); f.store_buffer((a[1] as PackedVector3Array).to_byte_array())
			f.store_buffer((a[3] as PackedColorArray).to_byte_array()); f.store_buffer((a[4] as PackedVector2Array).to_byte_array())
			f.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
			var o: Vector3 = r.origins[i]
			idx.append([d, i, k, o.x, o.y, o.z, a[0].size(), a[Mesh.ARRAY_INDEX].size()])
	FileAccess.open(out + "/idx.json", FileAccess.WRITE).store_string(JSON.stringify(idx))
	quit()
