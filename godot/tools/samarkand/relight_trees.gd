extends SceneTree
# the trees' leaves and wood as bare triangles for relight.py. OUT=DIR
func _init() -> void:
	var r: Resource = load("res://models/samarkand/trees.res")
	for k: String in r.shapes:
		if not (k.ends_with("_leaf") or k.ends_with("_wood")): continue
		var p := PackedVector3Array()
		for s in r.shapes[k].get_surface_count():
			var a: Array = r.shapes[k].surface_get_arrays(s)
			for i in a[Mesh.ARRAY_INDEX]: p.append(a[0][i])
		FileAccess.open("%s/%s.bin" % [OS.get_environment("OUT"), k], FileAccess.WRITE).store_buffer(p.to_byte_array())
		print("TREE ", k, " ", p.size() / 3, " ", r.shapes[k].get_aabb())
	quit()
