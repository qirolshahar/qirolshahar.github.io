extends SceneTree
## The crash zone worked out in Blender (pack.py) -> one file of meshes the game loads at once.
## godot --headless --path godot -s tools/crash_zone/build.gd -- <folder of pack.py's numbers> [<folder of machines.py's>]

var at := ""


func _raw(name_: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(at + "/" + name_ + ".bin")


func _mesh(name_: String) -> ArrayMesh:
	var v := _raw(name_ + "_v").to_float32_array()
	var u := _raw(name_ + "_u").to_float32_array()
	var c := _raw(name_ + "_c")
	var n := v.size() / 3
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var t := PackedVector2Array()
	var k := PackedColorArray()
	p.resize(n)
	t.resize(n)
	k.resize(n)
	for i in n:
		p[i] = Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2])
		t[i] = Vector2(u[i * 2], u[i * 2 + 1])
		k[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_TEX_UV] = t
	a[Mesh.ARRAY_COLOR] = k
	if FileAccess.file_exists(at + "/" + name_ + "_n.bin"):      # what the game lights itself
		var w := _raw(name_ + "_n").to_float32_array()
		var e := _raw(name_ + "_w").to_float32_array()
		var q := PackedVector3Array()
		var g := PackedVector2Array()
		q.resize(n)
		g.resize(n)
		for i in n:
			q[i] = Vector3(w[i * 3], w[i * 3 + 1], w[i * 3 + 2])
			g[i] = Vector2(e[i * 2], e[i * 2 + 1])
		a[Mesh.ARRAY_NORMAL] = q
		a[Mesh.ARRAY_TEX_UV2] = g
	a[Mesh.ARRAY_INDEX] = _raw(name_ + "_f").to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _init() -> void:
	at = OS.get_cmdline_user_args()[0]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at + "/pack.json"))
	var r := Resource.new()
	for kind in ["prop", "front", "signs", "road", "land"]:
		var l := []
		for e in j[kind]:
			l.append([_mesh(e.n), float(e.far), e.n])
		r.set_meta(kind, l)
	var models := {}
	for e in j.models:
		models[e.n] = _mesh("m_" + e.n)
	r.set_meta("models", models)
	var plants := {}
	for e in j.plants:
		plants[e.n] = _raw("i_" + e.n).to_float32_array()
	r.set_meta("plants", plants)
	if OS.get_cmdline_user_args().size() > 1:
		at = OS.get_cmdline_user_args()[1]
		var machines := {}
		for e in JSON.parse_string(FileAccess.get_file_as_string(at + "/machines.json")):
			machines[e] = _mesh(e)
		r.set_meta("machines", machines)
	print("ZONE ", ResourceSaver.save(r, "res://models/zone/zone.res", ResourceSaver.FLAG_COMPRESS), " ", models.size(), " models")
	quit()
