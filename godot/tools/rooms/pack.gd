extends SceneTree
## godot --headless --path godot --script res://tools/rooms/pack.gd -- FILE.dat NAME : Blender's output -> models/rooms/NAME.res


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var f := FileAccess.open(a[0], FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var at := f.get_position()
	var rd := func(p) -> PackedByteArray:
		f.seek(at + int(p[0]))
		return f.get_buffer(int(p[1])).decompress(int(p[2]), FileAccess.COMPRESSION_ZSTD)
	var d := RoomData.new()
	var n := 0
	for p: Dictionary in head.parts:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = _vec(rd.call(p.pos), 3)
		arr[Mesh.ARRAY_NORMAL] = _vec(rd.call(p.nor), 3)
		arr[Mesh.ARRAY_TEX_UV] = _vec(rd.call(p.uv), 2)
		if p.uv2 != null:
			arr[Mesh.ARRAY_TEX_UV2] = _vec(rd.call(p.uv2), 2)
		arr[Mesh.ARRAY_CUSTOM0] = rd.call(p.c0).to_float32_array()
		arr[Mesh.ARRAY_CUSTOM1] = rd.call(p.c1).to_float32_array()
		arr[Mesh.ARRAY_COLOR] = _vec(rd.call(p.col), 4)
		arr[Mesh.ARRAY_INDEX] = rd.call(p.idx).to_int32_array()
		_spread(arr)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		d.meshes.append(m)
		d.kinds.append(p.kind)
		d.zones.append(int(p.zone))
		n += int(p.tris)
	for p in head.light:
		d.light.append(Image.create_from_data(int(head.atlas), int(head.atlas), false, Image.FORMAT_RGBE9995, rd.call(p)))
	var k: int = head.zones.size()
	for i in k * 2:
		(d.refl_day if i < k else d.refl_lamp).append(Image.create_from_data(int(head.pano[0]), int(head.pano[1]), true, Image.FORMAT_RGBE9995, rd.call(head.refl[i])))
	for q in ["parts", "light", "refl"]:
		head.erase(q)
	d.more = head
	var to := "res://models/rooms/%s.res" % a[1]
	var e := ResourceSaver.save(d, to, ResourceSaver.FLAG_COMPRESS)
	print("PACKED ", to, " ", error_string(e), " meshes ", d.meshes.size(), " triangles ", n, " ", FileAccess.get_file_as_bytes(to).size() / 1024, " KB")
	quit()


## A plain thing has one and the same place on its sheet for all its corners. Drivers that divide by the size a pixel has
## there get nothing (black dots); a hair's breadth of the sheet for every metre settles it.
func _spread(arr: Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var plain := PackedByteArray()
	plain.resize(v.size())
	for i in range(0, idx.size(), 3):
		var a := uv[idx[i]]
		var b := uv[idx[i + 1]] - a
		var c := uv[idx[i + 2]] - a
		if absf(b.x) + absf(b.y) + absf(c.x) + absf(c.y) < 2e-5:
			plain[idx[i]] = 1
			plain[idx[i + 1]] = 1
			plain[idx[i + 2]] = 1
	for i in v.size():
		if plain[i] == 1:
			uv[i] += Vector2(v[i].x + v[i].y * 0.37, v[i].z + v[i].y * 0.73) * 0.001
	arr[Mesh.ARRAY_TEX_UV] = uv


## raw floats as an array of vectors (in the engine's own way of writing a variable down)
func _vec(raw: PackedByteArray, n: int) -> Variant:
	var h := PackedByteArray()
	h.resize(8)
	h.encode_u32(0, [TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY][n - 2])
	h.encode_u32(4, raw.size() / (4 * n))
	h.append_array(raw)
	return bytes_to_var(h)


func _process(_dt: float) -> bool:
	return true         # whatever happened above, do not hang about
