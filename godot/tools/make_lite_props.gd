extends SceneTree
## Development tool: lighter copies of the heaviest street props (godot --headless --path . -s tools/make_lite_props.gd).
## Each mesh keeps its own vertices, normals, UVs and materials but takes the simplified triangle list Godot's own
## importer already worked out for it (its level-of-detail data), and drops the vertices no longer used. The copies
## go to res://props_lite/<name>.tscn, which the city loads in place of the original model when it exists.

const PROPS := {
	# model: share of the triangles to keep (about)
	"plastic_crate_02.glb": 0.3,
	"wooden_crate_02.glb": 0.35,
	"planter_box_02.glb": 0.3,
	"CoffeeCart_01.glb": 0.35,
	"hand_truck.glb": 0.35,
	"wooden_picnic_table.glb": 0.4,
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://props_lite"))
	for file in PROPS:
		var path: String = "res://assets/props/" + file
		if not ResourceLoader.exists(path):
			print("LITE skip (missing) ", file)
			continue
		var sc := load(path) as PackedScene
		var src := sc.instantiate()
		var root := Node3D.new()
		root.name = file.get_basename()
		var before := 0
		var after := 0
		for mi in _meshes(src):
			var m: Mesh = (mi as MeshInstance3D).mesh
			# built as an imported mesh so the lighter copy gets its own distance levels of detail too, as the original had
			var lite_im := ImporterMesh.new()
			for s in m.get_surface_count():
				var arrays := m.surface_get_arrays(s)
				var idx := _lod_indices(m, s, arrays, PROPS[file])
				before += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arrays[Mesh.ARRAY_INDEX] != null else 0
				after += idx.size() / 3
				_compact(arrays, idx)
				lite_im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, (mi as MeshInstance3D).get_active_material(s))
			lite_im.generate_lods(60.0, 90.0, [])
			var lite := lite_im.get_mesh()
			print("LITE   %s lods %d" % [mi.name, lite_im.get_surface_lod_count(0) if lite_im.get_surface_count() > 0 else 0])
			var out := MeshInstance3D.new()
			out.name = mi.name
			out.mesh = lite
			out.transform = _rel(mi, src)
			root.add_child(out)
			out.owner = root
		var ps := PackedScene.new()
		ps.pack(root)
		var dest: String = "res://props_lite/" + file.get_basename() + ".scn"
		var err := ResourceSaver.save(ps, dest)
		print("LITE %s tris %d -> %d (err %d)" % [file, before, after, err])
		src.free()
		root.free()
	quit()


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


## the triangle list of the level of detail closest to the wanted share of the full mesh's triangles
## (worked out by Godot's own mesh simplifier, as the importer does)
func _lod_indices(m: Mesh, s: int, arrays: Array, share: float) -> PackedInt32Array:
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(60.0, 90.0, [])
	var sizes := []
	for l in im.get_surface_lod_count(0):
		sizes.append(im.get_surface_lod_indices(0, l).size() / 3)
	var best := full
	var want := full.size() * share
	for l in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, l)
		if idx.size() >= 3 and absf(idx.size() - want) < absf(best.size() - want):
			best = idx
	return best


## keeps only the vertices the triangles use and renumbers the triangles
func _compact(arrays: Array, idx: PackedInt32Array) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var remap := PackedInt32Array()
	remap.resize(verts.size())
	remap.fill(-1)
	var keep := PackedInt32Array()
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
		var per: int = src.size() / verts.size() if verts.size() > 0 else 1
		var dst = src.duplicate()
		dst.resize(keep.size() * per)
		for k in keep.size():
			for c in per:
				dst[k * per + c] = src[keep[k] * per + c]
		arrays[a] = dst
	arrays[Mesh.ARRAY_INDEX] = idx
