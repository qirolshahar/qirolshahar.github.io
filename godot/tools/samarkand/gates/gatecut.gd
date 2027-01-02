extends SceneTree
# takes the walls that close nothing out of the city and carries the others on to the houses beside them (gatecut.py says which and where). IN=DIR
var DIR := OS.get_environment("IN")
func _ints(p: String) -> PackedInt32Array: return FileAccess.get_file_as_bytes(p).to_int32_array() if FileAccess.file_exists(p) else PackedInt32Array()
func _floats(p: String) -> PackedFloat32Array: return FileAccess.get_file_as_bytes(p).to_float32_array() if FileAccess.file_exists(p) else PackedFloat32Array()

## a mesh without some of its triangles and with others; null when nothing is left
func _mesh(m: ArrayMesh, cut: PackedInt32Array, add: PackedFloat32Array) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var gone := PackedByteArray()
	gone.resize(ix.size() / 3)
	for t in cut: gone[t] = 1
	var n: int = a[0].size()
	var to := PackedInt32Array(); to.resize(n); to.fill(-1)
	var back := PackedInt32Array()
	var keep := PackedInt32Array()
	for t in gone.size():
		if gone[t]: continue
		for k in 3:
			var q := ix[t * 3 + k]
			if to[q] < 0:
				to[q] = back.size()
				back.append(q)
			keep.append(to[q])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	for c in a.size():
		if a[c] == null or c == Mesh.ARRAY_INDEX: continue
		var w: int = a[c].size() / n
		var x = a[c].duplicate()
		x.resize(back.size() * w)
		for k in back.size():
			for q in w: x[k * w + q] = a[c][back[k] * w + q]
		b[c] = x
	for i in range(0, add.size(), 14):
		keep.append(b[0].size())
		b[0].append(Vector3(add[i], add[i + 1], add[i + 2]))
		b[Mesh.ARRAY_NORMAL].append(Vector3(add[i + 3], add[i + 4], add[i + 5]))
		if b[Mesh.ARRAY_TANGENT] != null: b[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([add[i + 5], 0, -add[i + 3], 1]))
		b[Mesh.ARRAY_COLOR].append(Color(add[i + 6], add[i + 7], add[i + 8], add[i + 9]))
		b[Mesh.ARRAY_TEX_UV].append(Vector2(add[i + 10], add[i + 11]))
		if b[Mesh.ARRAY_TEX_UV2] != null: b[Mesh.ARRAY_TEX_UV2].append(Vector2(add[i + 12], add[i + 13]))
	if keep.is_empty(): return null
	b[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, m.surface_get_format(0) & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)))
	return out

func _init() -> void:
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/man.json"))
	for d: String in ["samarkand", "samarkand2", "samarkand3"]:
		var p := "res://models/%s/" % d
		var r: Resource = load(p + "city.res")
		var gone := []
		var ms = r.meshes
		for i in man.city.get(d, []):
			i = int(i)
			var m := _mesh(ms[i], _ints("%s/c_%s_%d.cut" % [DIR, d, i]), _floats("%s/c_%s_%d.add" % [DIR, d, i]))
			if m == null: gone.append(i)
			else: ms[i] = m
		gone.sort()
		gone.reverse()
		var kinds = r.kinds; var origins = r.origins
		for i in gone:
			ms.remove_at(i); kinds.remove_at(i); origins.remove_at(i)
		r.meshes = ms; r.kinds = kinds; r.origins = origins
		# the fronts in full shape
		var uf = r.unit_front; var uo = r.unit_origin; var uc = r.unit_count; var ub = r.unit_buffer
		var none := []
		var took := 0
		for k: String in man.units.get(d, {}):
			var i := int(k)
			var out := {}
			for q in man.units[d][k]: out[int(q)] = true
			var b: PackedFloat32Array = ub[i]
			var w := b.size() / int(uc[i])
			var nb := PackedFloat32Array()
			for q in int(uc[i]):
				if not out.has(q): nb.append_array(b.slice(q * w, q * w + w))
			took += out.size()
			ub[i] = nb
			uc[i] = nb.size() / w
			if nb.is_empty(): none.append(i)
		none.sort()
		none.reverse()
		for i in none:
			uf.remove_at(i); uo.remove_at(i); uc.remove_at(i); ub.remove_at(i)
		r.unit_front = uf; r.unit_origin = uo; r.unit_count = uc; r.unit_buffer = ub
		print("GC ", d, " pieces changed ", man.city.get(d, []).size(), " emptied ", gone.size(), " fronts out ", took, " save ", ResourceSaver.save(r, p + "city.res", ResourceSaver.FLAG_COMPRESS))
		var s: Resource = load(p + "solid.res")
		var fs = s.faces
		for i in man.solid.get(d, []):
			i = int(i)
			var f: PackedVector3Array = fs[i]
			var out := {}
			for t in _ints("%s/s_%s_%d.cut" % [DIR, d, i]): out[t] = true
			var n := PackedVector3Array()
			for t in f.size() / 3:
				if not out.has(t): n.append_array([f[t * 3], f[t * 3 + 1], f[t * 3 + 2]])
			n.append_array(_v3(_floats("%s/s_%s_%d.add" % [DIR, d, i])))
			if n.is_empty(): n.append_array([Vector3.ZERO, Vector3(0, 0, 0.01), Vector3(0.01, 0, 0)])
			fs[i] = n
		s.faces = fs
		print("GC solid ", ResourceSaver.save(s, p + "solid.res", ResourceSaver.FLAG_COMPRESS))
		var l: Resource = load(p + "life.res")
		ms = l.meshes; origins = l.origins
		gone = []
		for i in man.life.get(d, []):
			i = int(i)
			var m := _mesh(ms[i], _ints("%s/l_%s_%d.cut" % [DIR, d, i]), PackedFloat32Array())
			if m == null: gone.append(i)
			else: ms[i] = m
		gone.sort(); gone.reverse()
		for i in gone: ms.remove_at(i); origins.remove_at(i)
		l.meshes = ms; l.origins = origins
		print("GC life emptied ", gone.size(), " ", ResourceSaver.save(l, p + "life.res", ResourceSaver.FLAG_COMPRESS))
	quit()
func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in range(0, f.size(), 3): o.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return o
