extends SceneTree
## Development tool: one-draw far copies of every car (godot --headless --path . -s tools/make_car_proxies.gd).
## A car up close is 15-40 draws (each part, its paint gloss pass, glass, lamps). From a few tens of metres it is a
## handful of pixels, so the far copy is all of its outside parts merged into one mesh, each part keeping its own
## colour as a vertex colour, the triangles thinned by Godot's own mesh simplifier (as the importer does for its
## levels of detail). The alpha of the vertex colour says what a part is, for the far shader (car_far.gdshader):
##   1.0 a fixed colour, 0.5 the car's paint, 0.25 a red lamp (brake and tail), 0.1 a white lamp (head).
## Output: res://cars_far/<model>.res, which Car and TrafficCar show in place of the full model past FAR_FROM metres.

const SRC := "res://assets/vehicles/"
const OUT := "res://cars_far/"
const TARGET_TRIS := 3500

## parts nobody sees from far away through dark windows
const SKIP := ["Seat_Fabric", "Brake_Disc", "Interior", "Dashboard", "Steering"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_environment("PROXY_ONLY")
	var total_before := 0
	var total_after := 0
	for f in DirAccess.get_files_at(SRC):
		if not f.ends_with(".glb"):
			continue
		if only != "" and not f.begins_with(only):
			continue
		var sc := load(SRC + f) as PackedScene
		if sc == null:
			print("PROXY skip (no scene) ", f)
			continue
		var src := sc.instantiate()
		var r := _merge(src)
		src.free()
		var verts: PackedVector3Array = r[0]
		if verts.is_empty():
			print("PROXY skip (empty) ", f)
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = r[1]
		arrays[Mesh.ARRAY_COLOR] = r[2]
		arrays[Mesh.ARRAY_INDEX] = r[3]
		var before: int = (r[3] as PackedInt32Array).size() / 3
		# a lighter triangle list for the whole car, then distance levels of detail of that for further away
		var lite := ImporterMesh.new()
		lite.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		lite.generate_lods(25.0, 60.0, [])
		var mesh := lite.get_mesh()
		mesh.resource_name = f.get_basename() + "_far"
		var dest := OUT + f.get_basename() + ".res"
		var err := ResourceSaver.save(mesh, dest, ResourceSaver.FLAG_COMPRESS)
		var after := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		total_before += before
		total_after += after
		print("PROXY %s tris %d -> %d lods %d (err %d)" % [f, before, after, lite.get_surface_lod_count(0), err])
	print("PROXY all tris %d -> %d" % [total_before, total_after])
	quit()


## every outside part of the model in the model's own frame: [verts, normals, colours, indices]
func _merge(src: Node) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var wheels: Array = []
	for ch in src.get_children():
		if ch is Node3D and String(ch.name).begins_with("W_"):
			wheels.append(ch)
	var total := 0
	for mi in _meshes(src):
		if not _under_wheel(mi, wheels):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				total += _tri_count((mi as MeshInstance3D).mesh, s)
	var share := clampf(float(TARGET_TRIS) / maxf(total, 1.0), 0.02, 1.0)
	for w in wheels:
		_add_wheel(w, src, verts, norms, cols, idx)
	for mi in _meshes(src):
		if _under_wheel(mi, wheels):
			continue
		var m: Mesh = (mi as MeshInstance3D).mesh
		var xf := _rel(mi, src)
		for s in m.get_surface_count():
			if m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var mat := (mi as MeshInstance3D).get_active_material(s)
			var nm := String(mat.resource_name) if mat else ""
			var skip := false
			for k in SKIP:
				if nm.contains(k):
					skip = true
			if skip:
				continue
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if ix.is_empty():
				for i in v.size():
					ix.append(i)
			# this part's own lighter triangle list (Godot's simplifier, as the importer does), then only its vertices
			if share < 0.95 and ix.size() > 300:
				var pa := []
				pa.resize(Mesh.ARRAY_MAX)
				pa[Mesh.ARRAY_VERTEX] = v
				pa[Mesh.ARRAY_NORMAL] = n if n.size() == v.size() else null
				pa[Mesh.ARRAY_INDEX] = ix
				var pim := ImporterMesh.new()
				pim.add_surface(Mesh.PRIMITIVE_TRIANGLES, pa)
				pim.generate_lods(60.0, 90.0, [])
				var want := ix.size() * share
				var best := ix
				for l in pim.get_surface_lod_count(0):
					var li := pim.get_surface_lod_indices(0, l)
					if li.size() >= 3 and absf(li.size() - want) < absf(best.size() - want):
						best = li
				if best != ix:
					_compact(pa, best)
					v = pa[Mesh.ARRAY_VERTEX]
					n = pa[Mesh.ARRAY_NORMAL] if pa[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
					ix = pa[Mesh.ARRAY_INDEX]
			var c := _colour(mat, nm)
			var base := verts.size()
			var nb := xf.basis.inverse().transposed()
			for i in v.size():
				verts.append(xf * v[i])
				norms.append((nb * n[i]).normalized() if i < n.size() else Vector3.UP)
				cols.append(c)
			for i in ix:
				idx.append(base + i)
	return [verts, norms, cols, idx]


## the colour a part shows from far away, and in its alpha what kind of part it is
func _colour(mat: Material, nm: String) -> Color:
	if nm == "Body" or nm == "Body_Alt":
		return Color(1, 1, 1, 0.5)
	if nm.begins_with("Lamp_Red"):
		return Color(0.55, 0.05, 0.04, 0.25)
	if nm.begins_with("Lamp_White"):
		return Color(0.8, 0.8, 0.78, 0.1)
	if nm.contains("Glass") or nm.begins_with("Tint"):
		return Color(0.07, 0.09, 0.11, 1.0)
	var c := Color(0.5, 0.5, 0.5)
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		c = bm.albedo_color
		if bm.albedo_texture:
			c *= _average(bm.albedo_texture)
	c.a = 1.0
	return c


var _avg := {}


func _average(t: Texture2D) -> Color:
	if _avg.has(t):
		return _avg[t]
	var img := t.get_image()
	var c := Color(0.5, 0.5, 0.5)
	if img:
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(1, 1, Image.INTERPOLATE_BILINEAR)
		c = img.get_pixel(0, 0)
	_avg[t] = c
	return c


func _meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func _rel(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## keeps only the vertices the triangles use and renumbers the triangles
func _compact(arrays: Array, idx: PackedInt32Array) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var remap := PackedInt32Array()
	remap.resize(verts.size())
	remap.fill(-1)
	var keep := PackedInt32Array()
	idx = idx.duplicate()
	for i in idx.size():
		var v := idx[i]
		if remap[v] < 0:
			remap[v] = keep.size()
			keep.append(v)
		idx[i] = remap[v]
	for a in Mesh.ARRAY_MAX:
		if a == Mesh.ARRAY_INDEX or arrays[a] == null:
			continue
		var src = arrays[a]
		var dst = src.duplicate()
		dst.resize(keep.size())
		for k in keep.size():
			dst[k] = src[keep[k]]
		arrays[a] = dst
	arrays[Mesh.ARRAY_INDEX] = idx


func _under_wheel(n: Node, wheels: Array) -> bool:
	var p := n
	while p != null:
		if wheels.has(p):
			return true
		p = p.get_parent()
	return false


func _tri_count(m: Mesh, s: int) -> int:
	var a := m.surface_get_arrays(s)
	return ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3


## a wheel from far away: a 14-sided dark tyre with a grey hub disc on its outer face
func _add_wheel(w: Node3D, src: Node, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array) -> void:
	var box := AABB()
	var first := true
	for mi in _meshes(w):
		var b: AABB = _rel(mi, src) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	# the axle runs along the box's thinnest side
	var ax := 0
	if box.size.y < box.size[ax]:
		ax = 1
	if box.size.z < box.size[ax]:
		ax = 2
	var axis := Vector3.ZERO
	axis[ax] = 1.0
	var u := Vector3.ZERO
	u[(ax + 1) % 3] = 1.0
	var vv := axis.cross(u)
	var c := box.get_center()
	var r := maxf(box.size[(ax + 1) % 3], box.size[(ax + 2) % 3]) * 0.5
	var hw := box.size[ax] * 0.5
	# outer face points away from the car's middle line
	var out := 1.0 if c[ax] >= 0.0 else -1.0
	const SEG := 14
	var tyre := Color(0.06, 0.06, 0.065, 1.0)
	var hub := Color(0.42, 0.43, 0.45, 1.0)
	# tread
	var b0 := verts.size()
	for i in SEG + 1:
		var a := TAU * i / SEG
		var dirv := u * cos(a) + vv * sin(a)
		for sgn in [-1.0, 1.0]:
			verts.append(c + dirv * r + axis * hw * float(sgn))
			norms.append(dirv)
			cols.append(tyre)
	for i in SEG:
		var k := b0 + i * 2
		idx.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	# both side walls, the outer one with the hub
	for sgn in [-1.0, 1.0]:
		var cb := verts.size()
		var face: Vector3 = c + axis * hw * float(sgn)
		verts.append(face)
		norms.append(axis * float(sgn))
		cols.append(hub if sgn == out else tyre)
		for i in SEG:
			var a := TAU * i / SEG
			var dirv := u * cos(a) + vv * sin(a)
			verts.append(face + dirv * r)
			norms.append(axis * float(sgn))
			cols.append(tyre)
		for i in SEG:
			var a1 := cb + 1 + i
			var a2 := cb + 1 + (i + 1) % SEG
			if sgn > 0.0:
				idx.append_array([cb, a1, a2])
			else:
				idx.append_array([cb, a2, a1])
