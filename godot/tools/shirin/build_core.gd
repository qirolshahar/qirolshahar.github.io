extends SceneTree
## Shirin's centre from the numbers of tools/shirin/film/bake.py into models/shirin/core.res:
## $G --headless --path . -s tools/shirin/build_core.gd -- FOLDER
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/core.json"))
	var raw := FileAccess.get_file_as_bytes(dir + "/geo.bin")
	var o := SamData.new()
	var sizes := {"p": 12, "nn": 12, "u": 8, "k": 8, "col": 4, "t": 12}
	for q: Dictionary in j.pieces:
		var a := {}
		for k: String in sizes:
			var at := int(q[k][0])
			a[k] = raw.slice(at, at + int(q[k][1]) * int(sizes[k]))
		var col := PackedColorArray()
		var cb: PackedByteArray = a.col
		col.resize(cb.size() / 4)
		for i in col.size():
			col[i] = Color8(cb[i * 4], cb[i * 4 + 1], cb[i * 4 + 2], cb[i * 4 + 3])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _v3(a.p)
		arr[Mesh.ARRAY_NORMAL] = _v3(a.nn)
		arr[Mesh.ARRAY_TEX_UV] = _v2(a.u)
		arr[Mesh.ARRAY_TEX_UV2] = _v2(a.k)
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = (a.t as PackedByteArray).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		o.meshes.append(m)
		o.kinds.append(String(q.n))
		o.origins.append(Vector3.ZERO)
	var w := int(j.w)
	var more := {}
	for k in ["rt", "up", "to", "lo", "iu", "iv", "amb"]:
		more[k] = PackedFloat32Array(j[k])
	more.w = w
	more.trees = PackedFloat32Array(j.trees)
	more.lamps = PackedFloat32Array(j.lamps)
	more.solid = []
	for s: Dictionary in j.solid:
		more.solid.append([PackedFloat32Array(s.r), float(s.a), float(s.b)])
	more.sun = Image.create_from_data(w, w, false, Image.FORMAT_RG8, FileAccess.get_file_as_bytes(dir + "/sun.bin"))
	more.sky = Image.create_from_data(int(j.aw), int(j.ah), false, Image.FORMAT_RG8, FileAccess.get_file_as_bytes(dir + "/amb.bin"))
	o.more = more
	var err := ResourceSaver.save(o, "res://models/shirin/core.res", ResourceSaver.FLAG_COMPRESS)
	print("CORE pieces ", o.meshes.size(), " trees ", more.trees.size() / 9, " saved ", err)
	quit()


func _v3(b: PackedByteArray) -> PackedVector3Array:
	var f := b.to_float32_array()
	var o := PackedVector3Array()
	o.resize(f.size() / 3)
	for i in o.size():
		o[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return o


func _v2(b: PackedByteArray) -> PackedVector2Array:
	var f := b.to_float32_array()
	var o := PackedVector2Array()
	o.resize(f.size() / 2)
	for i in o.size():
		o[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return o
