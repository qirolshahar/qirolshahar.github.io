extends SceneTree
# wall, roof, street and streets meshes of the three sheets -> raw files
func _init() -> void:
	var out := OS.get_environment("OUT")
	var idx := []
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var r: Resource = load("res://models/%s/city.res" % d)
		for i in r.kinds.size():
			var k: String = r.kinds[i]
			if not k in ["wall", "roof", "street", "streets"]: continue
			var a: Array = r.meshes[i].surface_get_arrays(0)
			var f := FileAccess.open("%s/%s_%d.bin" % [out, d, i], FileAccess.WRITE)
			var n: int = a[0].size()
			f.store_buffer((a[0] as PackedVector3Array).to_byte_array())
			f.store_buffer((a[1] as PackedVector3Array).to_byte_array())
			f.store_buffer((a[3] as PackedColorArray).to_byte_array())
			f.store_buffer((a[4] as PackedVector2Array).to_byte_array())
			if a[5]: f.store_buffer((a[5] as PackedVector2Array).to_byte_array())
			f.store_buffer((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
			var o: Vector3 = r.origins[i]
			idx.append([d, i, k, o.x, o.y, o.z, n, a[Mesh.ARRAY_INDEX].size(), 1 if a[5] else 0])
		var un := []
		for i in r.unit_front.size():
			var o: Vector3 = r.unit_origin[i]
			var b: PackedFloat32Array = r.unit_buffer[i]
			for q in r.unit_count[i]: un.append([r.fronts[r.unit_front[i]], i, q, b[q * 20 + 3] + o.x, b[q * 20 + 7], b[q * 20 + 11] + o.z, b[q * 20], b[q * 20 + 8], b[q * 20 + 2], b[q * 20 + 10]])
		FileAccess.open("%s/units_%s.json" % [out, d], FileAccess.WRITE).store_string(JSON.stringify(un))
	var nd: Dictionary = load("res://models/samarkand/net.res").more
	var lots := []
	for l in nd.lots: lots.append({"k": l.kind, "x": l.x, "z": l.z, "yaw": l.yaw, "df": l.df, "db": l.db, "hw": l.hw})
	FileAccess.open(out + "/net.json", FileAccess.WRITE).store_string(JSON.stringify({"paths": nd.paths, "lots": lots, "zebras": nd.zebras, "park": nd.park}))
	FileAccess.open(out + "/idx.json", FileAccess.WRITE).store_string(JSON.stringify(idx))
	quit()
