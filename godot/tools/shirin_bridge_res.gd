# The bridge of tools/shirin/film/bridge.py as the game loads it: godot --headless --path . -s tools/shirin_bridge_res.gd -- DIR_OF_RAW_ARRAYS
extends SceneTree
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var set_ := {}
	for part: String in ["main", "small", "far", "wire", "cable", "road"]:
		var read := func(k: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s/%s_%s.bin" % [dir, part, k])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _three(read.call("V").to_float32_array())
		a[Mesh.ARRAY_NORMAL] = _three(read.call("N").to_float32_array())
		a[Mesh.ARRAY_TEX_UV] = _two(read.call("U").to_float32_array())
		a[Mesh.ARRAY_TEX_UV2] = _two(read.call("L").to_float32_array())
		var c: PackedFloat32Array = read.call("C").to_float32_array()
		var col := PackedColorArray()
		for k in range(0, c.size(), 4):
			col.append(Color(c[k], c[k + 1], c[k + 2], c[k + 3]))
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = read.call("T").to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.resource_name = part
		set_[part] = m
		print(part, " ", a[0].size(), " ", a[Mesh.ARRAY_INDEX].size() / 3, " ", m.get_aabb())
	var r := MeshLibrary.new()
	var i := 0
	for part: String in set_:
		r.create_item(i)
		r.set_item_name(i, part)
		r.set_item_mesh(i, set_[part])
		i += 1
	print("saved ", ResourceSaver.save(r, "res://models/shirin/bridge.res", ResourceSaver.FLAG_COMPRESS))
	quit()

func _three(f: PackedFloat32Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for k in range(0, f.size(), 3):
		o.append(Vector3(f[k], f[k + 1], f[k + 2]))
	return o
func _two(f: PackedFloat32Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in range(0, f.size(), 2):
		o.append(Vector2(f[k], f[k + 1]))
	return o
