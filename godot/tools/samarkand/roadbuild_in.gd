extends SceneTree
# puts roadbuild.py's and roadbuild_things.py's work into the city. IN=DIR
var DIR := OS.get_environment("IN")
func _ints(p: String) -> PackedInt32Array: return FileAccess.get_file_as_bytes(p).to_int32_array() if FileAccess.file_exists(p) else PackedInt32Array()
func _floats(p: String) -> PackedFloat32Array: return FileAccess.get_file_as_bytes(p).to_float32_array() if FileAccess.file_exists(p) else PackedFloat32Array()

## a mesh without some of its triangles, with what is left of others and with new ones. cut: 11 numbers a row: which triangle, whether a piece of it stays, the piece's corners in its own weights; add: 12 a corner: place, normal, colour, uv
func _mesh(m: ArrayMesh, cut: PackedFloat32Array, add: PackedFloat32Array) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var gone := PackedByteArray()
	gone.resize(ix.size() / 3)
	for i in range(0, cut.size(), 11): gone[int(cut[i])] = 1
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
	for i in range(0, cut.size(), 11):
		if cut[i + 1] < 0.5: continue
		var t := int(cut[i])
		for k in 3:
			keep.append(b[0].size())
			for c in a.size():
				if a[c] == null or c == Mesh.ARRAY_INDEX: continue
				var w: int = a[c].size() / n
				for q in w:
					var v = a[c][ix[t * 3] * w + q] * cut[i + 2 + k * 3] + a[c][ix[t * 3 + 1] * w + q] * cut[i + 3 + k * 3] + a[c][ix[t * 3 + 2] * w + q] * cut[i + 4 + k * 3]
					b[c].append(v.normalized() if c == Mesh.ARRAY_NORMAL else v)
	for i in range(0, add.size(), 12):
		keep.append(b[0].size())
		b[0].append(Vector3(add[i], add[i + 1], add[i + 2]))
		b[Mesh.ARRAY_NORMAL].append(Vector3(add[i + 3], add[i + 4], add[i + 5]))
		if b[Mesh.ARRAY_TANGENT] != null: b[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([1, 0, 0, 1]))
		if b[Mesh.ARRAY_COLOR] != null: b[Mesh.ARRAY_COLOR].append(Color(add[i + 6], add[i + 7], add[i + 8], add[i + 9]))
		if b[Mesh.ARRAY_TEX_UV] != null: b[Mesh.ARRAY_TEX_UV].append(Vector2(add[i + 10], add[i + 11]))
		if b[Mesh.ARRAY_TEX_UV2] != null: b[Mesh.ARRAY_TEX_UV2].append(Vector2(add[i + 10], add[i + 11]))
	b[Mesh.ARRAY_INDEX] = keep
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, m.surface_get_format(0) & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)))
	return out

func _init() -> void:
	var p := "res://models/samarkand/"
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/man.json"))
	var r: Resource = load(p + "city.res")
	var ms = r.meshes
	for k: String in man.mesh:
		var i := int(k)
		var was: int = ms[i].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
		ms[i] = _mesh(ms[i], _floats("%s/m_%d.cut" % [DIR, i]), _floats("%s/m_%d.add" % [DIR, i]))
		print("RB ", i, " ", r.kinds[i], " ", was, " -> ", ms[i].surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3)
	r.meshes = ms
	print("RB city ", ResourceSaver.save(r, p + "city.res", ResourceSaver.FLAG_COMPRESS))
	r = load(p + "solid.res")
	var fs = r.faces
	for k: String in man.solid:
		var i := int(k)
		var f: PackedVector3Array = fs[i]
		var gone := {}
		for t in _ints("%s/s_%d.cut" % [DIR, i]): gone[t] = true
		var g := PackedVector3Array()
		for t in f.size() / 3:
			if not gone.has(t): g.append_array(f.slice(t * 3, t * 3 + 3))
		var add := _floats("%s/s_%d.add" % [DIR, i])
		for q in range(0, add.size(), 3): g.append(Vector3(add[q], add[q + 1], add[q + 2]))
		print("RB solid ", i, " ", f.size() / 3, " -> ", g.size() / 3)
		fs[i] = g
	r.faces = fs
	print("RB solid ", ResourceSaver.save(r, p + "solid.res", ResourceSaver.FLAG_COMPRESS))
	var th: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "/things.json"))
	r = load(p + "net.res")
	var nd: Dictionary = r.more
	for k: String in th.edges:
		var e: Dictionary = nd.edges[int(k)]
		e.w = th.edges[k].w
		e.v = th.edges[k].v
		e.lo = PackedFloat32Array(th.edges[k].lo) if e.lo is PackedFloat32Array else th.edges[k].lo
	for k: String in th.paths:
		var e: Dictionary = nd.paths[int(k)]
		e.p = PackedFloat32Array(th.paths[k].p)
		e.l = PackedFloat32Array(th.paths[k].l)
	var left := []
	for i in nd.paths.size():
		if int(th.to[i]) < 0: continue
		var l = nd.paths[i].l
		for q in range(1, l.size(), 6): l[q] = float(th.to[int(l[q])])
		nd.paths[i].l = l
		left.append(nd.paths[i])
	nd.paths = left
	for k: String in th.zebras:
		for q in 4: nd.zebras[int(k)][q] = th.zebras[k][q]
	var tr: PackedFloat32Array = nd.trees
	var t2 := PackedFloat32Array()
	var out := {}
	for i in th.trees_out: out[int(i)] = true
	for i in tr.size() / 13:
		if not out.has(i): t2.append_array(tr.slice(i * 13, i * 13 + 13))
	for q in th.trees_in: t2.append_array(PackedFloat32Array(q))
	nd.trees = t2
	var lp: PackedFloat32Array = nd.lamps
	for q in th.lamps:
		for c in 3: lp[int(q[0]) * 4 + c] += q[c + 1]
	nd.lamps = lp
	var kd: PackedByteArray = nd.kind
	for i in range(0, th.kind.size(), 3): kd[int(th.kind[i + 1]) * 2540 + int(th.kind[i])] = int(th.kind[i + 2])
	nd.kind = kd
	r.more = nd
	print("RB net paths ", left.size(), " trees ", tr.size() / 13, " -> ", t2.size() / 13, " ", ResourceSaver.save(r, p + "net.res", ResourceSaver.FLAG_COMPRESS))
	r = load(p + "props.res")
	nd = r.more
	for k: String in th.props:
		var a: PackedFloat32Array = nd[k]
		for q in th.props[k]:
			for c in 3: a[int(q[0]) * 5 + c] += q[c + 1]
		nd[k] = a
	var w: PackedFloat32Array = nd.wires
	for q in th.wires:
		for c in 3: w[int(q[0]) + c] += q[c + 1]
	nd.wires = w
	r.more = nd
	print("RB props ", ResourceSaver.save(r, p + "props.res", ResourceSaver.FLAG_COMPRESS))
	r = load(p + "life.res")
	nd = r.more
	var d: PackedFloat32Array = nd.drops
	for q in th.drops:
		for c in 3: d[int(q[0]) * 6 + c] += q[c + 1]
	nd.drops = d
	r.more = nd
	print("RB life ", ResourceSaver.save(r, p + "life.res", ResourceSaver.FLAG_COMPRESS))
	quit()
