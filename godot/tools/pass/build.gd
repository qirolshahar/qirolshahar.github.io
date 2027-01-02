extends SceneTree
## godot --headless --path godot -s res://tools/pass/build.gd -- DIR : the mountain as tools/pass/make.py left it (DIR/geo.json,
## geo.bin) -> models/pass/pass.scn: small pieces, each knowing from which stretches of the road it can be seen, with
## thinner copies for far away. A rock also knows how it is turned (CUSTOM0), so that the sun may stand anywhere.

const LODS := ["cliff", "mountain", "foot", "boulder", "drop"]      # (not the skirt: thinned out it would dip under the plain)
const OUT := "res://models/pass/pass.scn"


func _init() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var h: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/geo.json"))
	var f := FileAccess.open(dir + "/geo.bin", FileAccess.READ)
	var root := Node3D.new()
	root.name = "Pass"
	var tris := 0
	for p: Dictionary in h.parts:
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = _vec(f, p.v, 3)
		ar[Mesh.ARRAY_NORMAL] = _vec(f, p.n, 3)
		if p.has("c"):
			ar[Mesh.ARRAY_COLOR] = _vec(f, p.c, 4)
		if p.has("u"):
			ar[Mesh.ARRAY_TEX_UV] = _vec(f, p.u, 2)
		if p.has("u2"):
			ar[Mesh.ARRAY_TEX_UV2] = _vec(f, p.u2, 2)
		f.seek(int(p.i[0]))
		ar[Mesh.ARRAY_INDEX] = f.get_buffer(int(p.i[1])).to_int32_array()
		tris += (ar[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var flags := 0
		if p.has("q"):
			f.seek(int(p.q[0]))
			var q := f.get_buffer(int(p.q[1])).to_float32_array()
			var b := PackedByteArray()
			b.resize(q.size())
			for i in q.size():
				b.encode_s8(i, roundi(q[i] * 127.0))
			ar[Mesh.ARRAY_CUSTOM0] = b
			flags = Mesh.ARRAY_CUSTOM_RGBA8_SNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var im := ImporterMesh.new()
		if String(p.kind) in ["cliff", "boulder"]:
			flags |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, null, "", flags)
		if String(p.kind) in LODS:
			im.generate_lods(25.0, 60.0, [])
		var mi := MeshInstance3D.new()
		mi.name = "Post" if p.kind == "post" else String(p.name)
		mi.mesh = im.get_mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = p.kind != "post"
		mi.set_meta("kind", String(p.kind))
		mi.set_meta("cells", PackedInt32Array(p.cells))
		if p.kind == "sign":
			mi.set_meta("share", p.share)
		root.add_child(mi)
		mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print("PASS parts=", h.parts.size(), " tris=", tris, " saved=", error_string(err), " KB=", FileAccess.get_file_as_bytes(OUT).size() / 1024)
	quit()


func _vec(f: FileAccess, at: Array, n: int) -> Variant:
	f.seek(int(at[0]))
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u32(0, {2: TYPE_PACKED_VECTOR2_ARRAY, 3: TYPE_PACKED_VECTOR3_ARRAY, 4: TYPE_PACKED_COLOR_ARRAY}[n])
	b.encode_u32(4, int(at[1]) / (n * 4))
	b.append_array(f.get_buffer(int(at[1])))
	return bytes_to_var(b)
