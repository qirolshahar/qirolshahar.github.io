extends SceneTree
## Development tool (v71): lighter street trees. Run with a screen, as it renders the tree pictures:
##   xvfb-run godot --rendering-driver opengl3 --path . -s tools/make_lite_trees.gd
## For each tree kind it writes to res://props_lite/:
##   tree_<kind>_bark.res  the trunk and branches, simplified by Godot's own mesh simplifier
##   tree_<kind>_leaf.res  the leaf cards, about half of them kept and each made a little bigger, so the crown
##                         looks as full as before with about half the triangles
##   tree_<kind>_imp.res   a picture of the tree on two crossed cards (4 triangles), for trees further away
## The meshes have the tree's own placement inside its model baked in. city.gd uses them when they exist.

const KINDS := ["poplar", "linden"]
const BARK_SHARE := 0.3     ## share of the trunk triangles to keep (about)
const TRUNK := 3.0          ## metres of trunk kept whole
const LEAF_KEEP := 0.55     ## share of the leaf cards to keep
const LEAF_GROW := 1.32     ## how much bigger each kept card gets (1.32^2 * 0.55 ~ the same leaf area)
const VIEW := 512           ## pixels of one view of the picture


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://props_lite"))
	for kind in KINDS:
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load("res://assets/trees/" + kind + "_bark.jpg")
		bark.roughness = 0.95
		var leaf := StandardMaterial3D.new()
		leaf.albedo_texture = load("res://assets/trees/" + kind + "_leaf.webp")
		leaf.albedo_color = Color(0.55, 0.7, 0.42)
		leaf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf.alpha_scissor_threshold = 0.5
		leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
		var sc := load("res://assets/trees/" + kind + ".glb") as PackedScene
		var holder := Node3D.new()
		var src := sc.instantiate() as Node3D
		holder.add_child(src)
		var bark_full := ArrayMesh.new()
		var leaf_full := ArrayMesh.new()
		for mi in Car._meshes(src):
			var nm := (String(mi.name) + String(mi.get_parent().name)).to_lower()
			var xf := Car._rel_xform(mi, holder)
			var m: Mesh = (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var arrays := _baked(m.surface_get_arrays(s), xf)
				(leaf_full if nm.contains("leaf") else bark_full).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		holder.free()
		# trunk: the simplified triangle list closest to BARK_SHARE
		var bark_lite := _simplified(bark_full, BARK_SHARE)
		var leaf_lite := _thinned(leaf_full)
		print("TREELITE %s bark %d -> %d, leaf %d -> %d" % [kind, _tris(bark_full), _tris(bark_lite), _tris(leaf_full), _tris(leaf_lite)])
		ResourceSaver.save(bark_lite, "res://props_lite/tree_%s_bark.res" % kind)
		if OS.get_cmdline_user_args().has("bark"):   # only the trunks again
			continue
		ResourceSaver.save(leaf_lite, "res://props_lite/tree_%s_leaf.res" % kind)
		# the picture, from the full tree
		var imp: ArrayMesh = await _impostor(kind, bark_full, leaf_full, bark, leaf)
		var err := ResourceSaver.save(imp, "res://props_lite/tree_%s_imp.res" % kind)
		print("TREELITE %s picture saved (err %d)" % [kind, err])
	quit()


func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


## the arrays with the model's own placement applied to positions, normals and tangents
func _baked(arrays: Array, xf: Transform3D) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = xf * v[i]
	arrays[Mesh.ARRAY_VERTEX] = v
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in n.size():
			n[i] = (xf.basis * n[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = n
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in t.size() / 4:
			var tv := (xf.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
			t[i * 4] = tv.x
			t[i * 4 + 1] = tv.y
			t[i * 4 + 2] = tv.z
		arrays[Mesh.ARRAY_TANGENT] = t
	if arrays[Mesh.ARRAY_INDEX] == null:
		var idx := PackedInt32Array()
		for i in v.size():
			idx.append(i)
		arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


## each surface simplified to about `share` of its triangles, with its own distance levels of detail
func _simplified(m: ArrayMesh, share: float) -> ArrayMesh:
	var out := ImporterMesh.new()
	for s in m.get_surface_count():
		var arrays := m.surface_get_arrays(s)
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		im.generate_lods(60.0, 90.0, [])
		var best := full
		var want := full.size() * share
		for l in im.get_surface_lod_count(0):
			var idx := im.get_surface_lod_indices(0, l)
			if idx.size() >= 3 and absf(idx.size() - want) < absf(best.size() - want):
				best = idx
		_compact(arrays, _whole_trunk(arrays[Mesh.ARRAY_VERTEX], full, best))
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.generate_lods(60.0, 90.0, [])
	return out.get_mesh()


## v115: the simplifier tears the trunk open where people stand beside it: up to TRUNK metres it keeps every triangle
func _whole_trunk(v: PackedVector3Array, full: PackedInt32Array, lite: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in full.size() / 3:
		if minf(v[full[t * 3]].y, minf(v[full[t * 3 + 1]].y, v[full[t * 3 + 2]].y)) < TRUNK:
			out.append_array([full[t * 3], full[t * 3 + 1], full[t * 3 + 2]])
	for t in lite.size() / 3:
		if minf(v[lite[t * 3]].y, minf(v[lite[t * 3 + 1]].y, v[lite[t * 3 + 2]].y)) >= TRUNK:
			out.append_array([lite[t * 3], lite[t * 3 + 1], lite[t * 3 + 2]])
	return out


## keeps LEAF_KEEP of the leaf cards (whole connected pieces), each grown by LEAF_GROW about its own middle
func _thinned(m: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in m.get_surface_count():
		var arrays := m.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# pieces: triangles joined through shared vertices
		var parent := PackedInt32Array()
		parent.resize(v.size())
		for i in v.size():
			parent[i] = i
		for t in idx.size() / 3:
			var a := _find(parent, idx[t * 3])
			for k in [1, 2]:
				var b := _find(parent, idx[t * 3 + k])
				if a != b:
					parent[b] = a
		var piece := {}       ## root vertex -> piece number
		var count := 0
		for i in v.size():
			var r := _find(parent, i)
			if not piece.has(r):
				piece[r] = count
				count += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = 7171
		var keep := PackedByteArray()
		keep.resize(count)
		for p in count:
			keep[p] = 1 if rng.randf() < LEAF_KEEP else 0
		var centre := PackedVector3Array()
		centre.resize(count)
		var n := PackedInt32Array()
		n.resize(count)
		for i in v.size():
			var p: int = piece[_find(parent, i)]
			centre[p] += v[i]
			n[p] += 1
		for p in count:
			centre[p] /= maxf(1.0, n[p])
		for i in v.size():
			var p: int = piece[_find(parent, i)]
			v[i] = centre[p] + (v[i] - centre[p]) * LEAF_GROW
		arrays[Mesh.ARRAY_VERTEX] = v
		var kept := PackedInt32Array()
		for t in idx.size() / 3:
			if keep[piece[_find(parent, idx[t * 3])]] == 1:
				kept.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
		_compact(arrays, kept)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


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


## two crossed cards showing the tree from the front and from the side, lit only by even light (the game lights
## the cards itself), with the colour bled into the clear parts so the far, smaller copies have no dark rims
func _impostor(kind: String, bark_m: Mesh, leaf_m: Mesh, bark: Material, leaf: Material) -> ArrayMesh:
	var aabb := bark_m.get_aabb().merge(leaf_m.get_aabb())
	var size := maxf(aabb.size.y, maxf(aabb.size.x, aabb.size.z)) * 1.04
	var c := aabb.get_center()
	var vp := SubViewport.new()
	vp.size = Vector2i(VIEW, VIEW)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for pair in [[bark_m, bark], [leaf_m, leaf]]:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0]
		mi.material_override = pair[1]
		vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.05
	cam.far = size * 4.0
	vp.add_child(cam)
	var atlas := Image.create(VIEW * 2, VIEW, false, Image.FORMAT_RGBA8)
	var bases: Array = []
	for view in 2:
		var dir := Vector3(0, 0, 1) if view == 0 else Vector3(1, 0, 0)
		cam.global_position = c + dir * size * 2.0
		cam.look_at(c, Vector3.UP)
		cam.current = true
		for i in 8:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img, Rect2i(0, 0, VIEW, VIEW), Vector2i(view * VIEW, 0))
		bases.append(cam.global_transform.basis)
	vp.queue_free()
	_bleed(atlas)
	atlas.save_png("/tmp/tree_%s_imp.png" % kind)
	atlas.generate_mipmaps()
	var tex := PortableCompressedTexture2D.new()
	tex.keep_compressed_buffer = true
	tex.create_from_image(atlas, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree_impostor.gdshader")
	mat.set_shader_parameter("tex", tex)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for view in 2:
		var b: Basis = bases[view]
		var right := b.x * size * 0.5
		var up := Vector3.UP * size * 0.5
		var u0 := view * 0.5
		var corners := [[c - right + up, Vector2(u0, 0)], [c + right + up, Vector2(u0 + 0.5, 0)],
			[c + right - up, Vector2(u0 + 0.5, 1)], [c - right - up, Vector2(u0, 1)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(b.z)
			st.set_uv(corners[k][1])
			st.add_vertex(corners[k][0])
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	mesh.resource_name = "tree_%s_imp" % kind
	return mesh


## gives the clear pixels the colour of their nearest filled neighbours (alpha stays 0)
func _bleed(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var filled := PackedByteArray()
	filled.resize(w * h)
	for y in h:
		for x in w:
			filled[y * w + x] = 1 if img.get_pixel(x, y).a > 0.5 else 0
	for pass_n in 12:
		var add: Array = []
		for y in h:
			for x in w:
				if filled[y * w + x] == 1:
					continue
				var sum := Color(0, 0, 0, 0)
				var cnt := 0
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var xx: int = x + d.x
					var yy: int = y + d.y
					if xx >= 0 and yy >= 0 and xx < w and yy < h and filled[yy * w + xx] == 1:
						sum += img.get_pixel(xx, yy)
						cnt += 1
				if cnt > 0:
					add.append([x, y, Color(sum.r / cnt, sum.g / cnt, sum.b / cnt, 0.0)])
		if add.is_empty():
			break
		for a in add:
			img.set_pixel(a[0], a[1], a[2])
			filled[a[1] * w + a[0]] = 1
	# whatever is still empty gets the average colour
	var avg := Color(0, 0, 0)
	var n := 0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var p := img.get_pixel(x, y)
			if p.a > 0.5:
				avg += p
				n += 1
	avg = Color(avg.r / maxf(1, n), avg.g / maxf(1, n), avg.b / maxf(1, n), 0.0)
	for y in h:
		for x in w:
			if filled[y * w + x] == 0:
				img.set_pixel(x, y, avg)
