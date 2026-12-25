extends SceneTree
## godot --headless --path . -s tools/mountain/build.gd -- GEO.json GEO.bin
## Turns the meshes written out of Blender into models/mountain/mountain.scn: small pieces, each knowing from which
## stretches of the road it can be seen, with thinner copies for far away.

const LODS := ["cliff", "mountain", "foot", "boulder", "valley"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var h: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var f := FileAccess.open(a[1], FileAccess.READ)
	var root := Node3D.new()
	root.name = "Mountain"
	var tris := 0
	for p: Dictionary in h.parts:
		var nv := int(p.nv)
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = _v3(f, nv)
		ar[Mesh.ARRAY_NORMAL] = _v3(f, nv)
		if p.uv:
			ar[Mesh.ARRAY_TEX_UV] = _v2(f, nv)
		if p.uv2:
			ar[Mesh.ARRAY_TEX_UV2] = _v2(f, nv)
		if p.col:
			ar[Mesh.ARRAY_COLOR] = _col(f, nv)
		ar[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.ni) * 4).to_int32_array()
		tris += int(p.ni) / 3
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if p.name in ["cliff", "boulder"] else 0)
		if String(p.name) in LODS:
			im.generate_lods(25.0, 60.0, [])
		var mi := MeshInstance3D.new()
		mi.name = "%s_%d" % [p.name, int(p.chunk)]
		mi.mesh = im.get_mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("kind", String(p.name))
		mi.set_meta("cells", PackedInt32Array(p.cells))
		if String(p.name) == "sign":
			mi.set_meta("share", h.signs[str(int(p.chunk))])
		root.add_child(mi)
		mi.owner = root
	var pa := []
	pa.resize(Mesh.ARRAY_MAX)
	pa[Mesh.ARRAY_VERTEX] = _list3(h.post.v)
	pa[Mesh.ARRAY_NORMAL] = _list3(h.post.n)
	var c := PackedColorArray()
	for i in range(0, h.post.c.size(), 3):
		c.append(Color(h.post.c[i], h.post.c[i + 1], h.post.c[i + 2]))
	pa[Mesh.ARRAY_COLOR] = c
	var pm := ArrayMesh.new()
	pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa)
	var post := MeshInstance3D.new()
	post.name = "Post"
	post.mesh = pm
	post.visible = false
	root.add_child(post)
	post.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, "res://models/mountain/mountain.scn", ResourceSaver.FLAG_COMPRESS)
	print("MOUNTAIN parts=", h.parts.size(), " tris=", tris, " saved=", err, " KB=", FileAccess.get_file_as_bytes("res://models/mountain/mountain.scn").size() / 1024)
	quit()


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	o.resize(n)
	for i in n:
		o[i] = Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2])
	return o


func _v2(f: FileAccess, n: int) -> PackedVector2Array:
	var x := f.get_buffer(n * 8).to_float32_array()
	var o := PackedVector2Array()
	o.resize(n)
	for i in n:
		o[i] = Vector2(x[i * 2], x[i * 2 + 1])
	return o


func _col(f: FileAccess, n: int) -> PackedColorArray:
	var x := f.get_buffer(n * 16).to_float32_array()
	var o := PackedColorArray()
	o.resize(n)
	for i in n:
		o[i] = Color(x[i * 4], x[i * 4 + 1], x[i * 4 + 2], x[i * 4 + 3])
	return o


func _list3(x: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in range(0, x.size(), 3):
		o.append(Vector3(x[i], x[i + 1], x[i + 2]))
	return o
