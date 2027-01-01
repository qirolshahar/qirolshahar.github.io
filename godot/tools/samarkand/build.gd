extends SceneTree
## The city worked out in Blender -> meshes the game can load at once.
## godot --headless --path godot -s tools/samarkand/build.gd -- <folder with bin/ and tree/> <out folder>

const Pack := preload("res://tools/samarkand/light_pack.gd")     # (bytes in CUSTOM do not reach the light renderer)

var _f: FileAccess
var _out := "res://models/samarkand/"


func _bytes(r: Array) -> PackedByteArray:
	_f.seek(int(r[0]))
	return _f.get_buffer(int(r[1]))


func _v3(r: Array) -> PackedVector3Array:
	var a := _bytes(r).to_float32_array()
	var o := PackedVector3Array()
	o.resize(a.size() / 3)
	for i in o.size():
		o[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
	return o


func _v2(r: Array) -> PackedVector2Array:
	var a := _bytes(r).to_float32_array()
	var o := PackedVector2Array()
	o.resize(a.size() / 2)
	for i in o.size():
		o[i] = Vector2(a[i * 2], a[i * 2 + 1])
	return o


func _col(r: Array, shape := false) -> PackedColorArray:
	var a := _bytes(r)
	var o := PackedColorArray()
	o.resize(a.size() / 4)
	for i in o.size():
		if shape:
			o[i] = Color(1, 1, 1, a[i * 4 + 1] / 255.0)
		else:
			o[i] = Color8(a[i * 4], a[i * 4 + 1], a[i * 4 + 2], a[i * 4 + 3])
	return o


func _mesh(r: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(r.p)
	a[Mesh.ARRAY_NORMAL] = _v3(r.n)
	a[Mesh.ARRAY_TEX_UV] = _v2(r.uv)
	if r.has("uv2"):
		a[Mesh.ARRAY_TEX_UV2] = _v2(r.uv2)
	if r.has("col"):
		a[Mesh.ARRAY_COLOR] = _col(r.col, r.kind == "shape")
	var idx := _bytes(r.i).to_int32_array()
	# Godot's front faces run clockwise
	for i in range(0, idx.size(), 3):
		var t := idx[i + 1]
		idx[i + 1] = idx[i + 2]
		idx[i + 2] = t
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if r.kind in ["shape", "mon"] else Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	return m


func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var src: String = arg[0]
	if arg.size() > 1:
		_out = arg[1]
	var what: PackedStringArray = (arg[2] if arg.size() > 2 else "city,tree").split(",")
	if "city" in what:
		_city(src)
	if "tree" in what:
		_trees(src)
	if "life" in what:
		_life(src)
	if "props" in what:
		_props(src)
	if "scan" in what:
		_scans(src)
	if "signs" in what:
		_signs(src)
	if "mon" in what:
		_mons(src)
	if "net" in what:
		_net(src)
	if "own" in what:
		_own(src)
	quit()


func _city(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/city.json"))
	_f = FileAccess.open(src + "/bin/city.bin", FileAccess.READ)
	var t0 := Time.get_ticks_msec()
	var look := SamData.new()
	var solid := SamData.new()
	look.fronts = PackedStringArray(d.fronts)
	look.area = PackedFloat32Array(d.area)
	for r: Dictionary in d.parts:
		var o := Vector3(r.o[0], 0, r.o[2]) if r.has("o") else Vector3.ZERO
		match r.kind:
			"solid":
				for k: String in ["ground", "walls"]:
					var v := _v3(r[k])
					if v.size() < 3:
						continue
					if k == "ground":              # (solid from above only: its triangles have to look up)
						for i in range(0, v.size() - 2, 3):
							var t := v[i + 1]
							v[i + 1] = v[i + 2]
							v[i + 2] = t
					solid.kinds.append(k)
					solid.origins.append(o)
					solid.faces.append(v)
			"units":
				var mm := PackedFloat32Array(_bytes(r.buf).to_float32_array())
				look.unit_front.append(d.fronts.find(r.name))
				look.unit_origin.append(o)
				look.unit_count.append(int(r.n))
				look.unit_buffer.append(mm)
			"shape":
				look.shapes["%s_%d" % [r.name, int(r.lod)]] = _mesh(r)
			_:
				look.kinds.append(r.kind)
				look.origins.append(o)
				look.meshes.append(_mesh(r))
	look.ids = Image.create_from_data(1024, int(d.ids_h), false, Image.FORMAT_RGBAF, _bytes(d.ids))
	print("SAVE ", ResourceSaver.save(look, _out + "city.res", ResourceSaver.FLAG_COMPRESS), " ", ResourceSaver.save(solid, _out + "solid.res", ResourceSaver.FLAG_COMPRESS), " ", (Time.get_ticks_msec() - t0) / 1000.0, "s parts ", look.meshes.size(), " units ", look.unit_buffer.size(), " solids ", solid.faces.size())


func _trees(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/tree/trees.json"))
	_f = FileAccess.open(src + "/tree/trees.bin", FileAccess.READ)
	var out := SamData.new()
	for n: String in d:
		for w: String in ["wood", "leaf"]:
			var r: Dictionary = d[n][w]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _v3(r.p)
			a[Mesh.ARRAY_NORMAL] = _v3(r.n)
			a[Mesh.ARRAY_TEX_UV] = _v2(r.uv)
			a[Mesh.ARRAY_COLOR] = _col(r.col)
			for j in 4:
				a[Mesh.ARRAY_CUSTOM0 + j] = _bytes(r.sun[j])
			a[Mesh.ARRAY_INDEX] = _bytes(r.i).to_int32_array()
			var fl := 0
			for j in 4:
				fl |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + j * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
			out.shapes[n + "_" + w] = Pack.packed(m)
			if n == "mul0" and w == "leaf":
				# a piece of hedge: one card in six, larger
				var idx := PackedInt32Array()
				var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var id: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				for c in range(0, p.size() / 5, 6):
					var mid := p[c * 5 + 4]
					for j in 5:
						p[c * 5 + j] = mid + (p[c * 5 + j] - mid) * 1.9
					idx.append_array(id.slice(c * 12, c * 12 + 12))
				a[Mesh.ARRAY_VERTEX] = p
				a[Mesh.ARRAY_INDEX] = idx
				var hm := ArrayMesh.new()
				hm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, fl)
				out.shapes["hedge_leaf"] = Pack.packed(hm)
	print("TREES ", ResourceSaver.save(out, _out + "trees.res", ResourceSaver.FLAG_COMPRESS), " ", out.shapes.size())


## lamps, signs, signals, fences, benches: a full and a light shape of each, and where they stand
func _props(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/props.json"))
	_f = FileAccess.open(src + "/bin/props.bin", FileAccess.READ)
	var out := SamData.new()
	for n: String in d:
		if n.begins_with("_"):
			continue
		out.shapes[n] = _mesh(d[n])
	var at := {}
	for n: String in d._place:
		at[n] = _bytes(d._place[n].d).to_float32_array()      # x, y, z, yaw, scale
	at["wires"] = _bytes(d._wires).to_float32_array()
	at["jets"] = _bytes(d._jets).to_float32_array()
	out.more = at
	print("PROPS ", ResourceSaver.save(out, _out + "props.res", ResourceSaver.FLAG_COMPRESS), " ", out.shapes.size())


## what people have put on their houses and before them (life.py): a mesh for every 60 m, wires, posts and benches
func _life(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/life.json"))
	_f = FileAccess.open(src + "/life.bin", FileAccess.READ)
	var out := SamData.new()
	for r: Dictionary in d.cells:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(r.p)
		a[Mesh.ARRAY_NORMAL] = _v3(r.n)
		a[Mesh.ARRAY_TEX_UV] = _v2(r.uv)
		a[Mesh.ARRAY_COLOR] = _col(r.col)
		a[Mesh.ARRAY_CUSTOM0] = _bytes(r.li)
		a[Mesh.ARRAY_INDEX] = _bytes(r.i).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		out.kinds.append("life")
		out.origins.append(Vector3(r.o[0], 0.0, r.o[1]))
		out.meshes.append(Pack.packed(m))
	for k: String in ["drops", "posts", "seats"]:
		out.more[k] = _bytes(d[k]).to_float32_array()
	print("LIFE ", ResourceSaver.save(out, _out + "life.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size())


func _scans(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/scan.json"))
	_f = FileAccess.open(src + "/bin/scan.bin", FileAccess.READ)
	var out := SamData.new()
	for r: Dictionary in d.parts:
		var c := PackedByteArray()
		out.meshes.append(_mesh(r))
		out.origins.append(Vector3(r.o[0], r.o[1], r.o[2]))
		out.kinds.append("%s %d %d" % [r.mon, int(r.res), int(r.layer)])
	print("SCANS ", ResourceSaver.save(out, _out + "scan.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size())


## name boards over the doors, and the big advertising screens
func _signs(src: String) -> void:
	var out := SamData.new()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/boards.json"))
	_f = FileAccess.open(src + "/bin/boards.bin", FileAccess.READ)
	for r: Dictionary in d.parts:
		out.meshes.append(_mesh(r))
		out.origins.append(Vector3(r.o[0], r.o[1], r.o[2]))
	if not FileAccess.file_exists(src + "/bin/ads.json"):      # (no screens on this sheet)
		print("SIGNS ", ResourceSaver.save(out, _out + "signs.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size())
		return
	d = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/ads.json"))
	_f = FileAccess.open(src + "/bin/ads.bin", FileAccess.READ)
	out.shapes["screen"] = _mesh(d.shape)
	out.more = {"face": PackedFloat32Array(d.face), "at": d.at}
	print("SIGNS ", ResourceSaver.save(out, _out + "signs.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size(), " ", d.at.size())


## the monuments built anew: tiles by number, a sheet of light for each of them
func _mons(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/mon.json"))
	_f = FileAccess.open(src + "/bin/mon.bin", FileAccess.READ)
	var out := SamData.new()
	for r: Dictionary in d.parts:
		out.meshes.append(_mesh(r))
		out.origins.append(Vector3(r.o[0], r.o[1], r.o[2]))
		out.kinds.append("%s %d" % [r.mon, int(r.sheet)])
	print("MONUMENTS ", ResourceSaver.save(out, _out + "mon.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size())


## the underpasses and the station: every face with a strip of its own in a picture of light
func _own(src: String) -> void:
	var d: Array = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/own.json"))
	_f = FileAccess.open(src + "/bin/own.bin", FileAccess.READ)
	var out := SamData.new()
	out.more = {"at": []}
	for r: Dictionary in d:
		out.meshes.append(_mesh(r))
		out.origins.append(Vector3(r.o[0], r.o[1], r.o[2]))
		out.kinds.append(r.name)
		out.faces.append(_v3(r.solid))
		var l := PackedVector3Array()
		for q: Array in r.lamps:
			l.append(Vector3(q[0], q[1], q[2]))
		out.more.at.append({"lamps": l, "plinth": r.get("plinth", {})})
	print("OWN ", ResourceSaver.save(out, _out + "own.res", ResourceSaver.FLAG_COMPRESS), " ", out.meshes.size())


## streets, crossings, pavements, heights
func _net(src: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/net.json"))
	var out := SamData.new()
	for e: Dictionary in d.edges:
		for k in ["p", "lo", "zb", "nx"]:
			e[k] = PackedFloat32Array(e[k])
	for e: Dictionary in d.paths:
		e.p = PackedFloat32Array(e.p)
		e.l = PackedFloat32Array(e.l)
	var f := FileAccess.open(src + "/bin/net.bin", FileAccess.READ)
	var a: Array = d.area
	var w := int(a[2] - a[0])
	var h := int(a[3] - a[1])
	d["h"] = f.get_buffer(int(d.land.nx * d.land.nz) * 4).to_float32_array()
	d["kind"] = f.get_buffer(w * h)
	d["up"] = f.get_buffer(w * h)
	if d.has("north"):                            # the strip along the station road: its own heights and kinds of ground
		var q: Dictionary = d.north
		q["h"] = f.get_buffer(int(q.nx * q.nz) * 4).to_float32_array()
		q["kind"] = f.get_buffer(int(q.w * q.d))
		q["up"] = f.get_buffer(int(q.w * q.d))
	out.more = d
	var t := FileAccess.get_file_as_bytes(src + "/bin/trees.bin")
	d["trees"] = t.to_float32_array()
	d["lamps"] = FileAccess.get_file_as_bytes(src + "/bin/lamps.bin").to_float32_array()
	var fl: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src + "/tree/far.json")) if FileAccess.file_exists(src + "/tree/far.json") else {}
	d["far_size"] = fl.get("size", [])
	d["far_n"] = fl.get("n", 17)
	# the floors of the scanned places
	var fl2: Array = JSON.parse_string(FileAccess.get_file_as_string(src + "/bin/floor.json"))
	for q: Dictionary in fl2:
		q.h = PackedFloat32Array(q.h)
	d["floors"] = fl2
	print("NET ", ResourceSaver.save(out, _out + "net.res", ResourceSaver.FLAG_COMPRESS))
