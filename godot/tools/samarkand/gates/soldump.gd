extends SceneTree
func _init() -> void:
	var out := OS.get_environment("OUT")
	var idx := []
	for d in ["samarkand", "samarkand2", "samarkand3"]:
		var r: Resource = load("res://models/%s/solid.res" % d)
		for i in r.faces.size():
			var f := FileAccess.open("%s/%s_%d.bin" % [out, d, i], FileAccess.WRITE)
			f.store_buffer((r.faces[i] as PackedVector3Array).to_byte_array())
			var o: Vector3 = r.origins[i]
			idx.append([d, i, r.kinds[i], o.x, o.y, o.z, r.faces[i].size()])
	FileAccess.open(out + "/idx.json", FileAccess.WRITE).store_string(JSON.stringify(idx))
	quit()
