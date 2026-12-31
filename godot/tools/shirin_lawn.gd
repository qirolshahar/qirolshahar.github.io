extends SceneTree
## Shirin's lawns as bare triangles in the city's own metres, for tools/samarkand/blender/north/grass.py:
##   godot --headless --path . -s tools/shirin_lawn.gd -- OUT.raw
func _init() -> void:
	var r: SamData = load("res://models/shirin/core.res")
	var at := Vector3(342.8, -66.0, -6769.3)
	var o := PackedVector3Array()
	for i in r.meshes.size():
		if r.kinds[i] != "ground":
			continue
		var a := r.meshes[i].surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var k: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for q in range(0, t.size(), 3):
			if int(k[t[q]].x) == 0:
				for s in 3:
					o.append(v[t[q + s]] + at)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(o.to_byte_array())
	f.close()
	print("LAWN triangles ", o.size() / 3)
	quit()
