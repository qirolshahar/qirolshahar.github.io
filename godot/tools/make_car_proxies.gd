extends SceneTree
## Development tool: one-draw far copies of every car, second half.
##   python3 tools/fleet/far.py WORKDIR           what is seen of each car from outside, coloured per corner and thinned
##   godot --headless --path . -s tools/make_car_proxies.gd -- WORKDIR
## A car up close is dozens of draws (each material, its paint gloss pass, glass, lamps). From a few tens of metres it is a
## hundred pixels, so the far copy is one mesh with the colours of the car's own pictures as vertex colours. The alpha of
## the vertex colour says what a part is, for the far shader (shaders/car_far.gdshader). The coarser levels
## for further away come from the same file. Output: res://cars_far/<model>.res, which Car and TrafficCar show past FAR_FROM metres.

const OUT := "res://cars_far/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var from: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(from):
		if not f.ends_with(".far"):
			continue
		var b := FileAccess.get_file_as_bytes(from.path_join(f))
		var nv := b.decode_u32(0)
		var nt := b.decode_u32(4)
		var fl := b.slice(8, 8 + nv * 40).to_float32_array()
		var idx := b.slice(8 + nv * 40, 8 + nv * 40 + nt * 12).to_int32_array()
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		for i in nv:
			var k := i * 10
			verts.append(Vector3(fl[k], fl[k + 1], fl[k + 2]))
			norms.append(Vector3(fl[k + 3], fl[k + 4], fl[k + 5]).normalized())
			cols.append(Color(fl[k + 6], fl[k + 7], fl[k + 8], fl[k + 9]))
		# glTF winds its triangles the other way round than Godot
		for t in range(0, idx.size(), 3):
			var a := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = a
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var lods := {}
		var at := 8 + nv * 40 + nt * 12
		while at < b.size():
			var n := b.decode_u32(at)
			var less := b.slice(at + 8, at + 8 + n * 12).to_int32_array()
			for t in range(0, less.size(), 3):
				var c := less[t + 1]
				less[t + 1] = less[t + 2]
				less[t + 2] = c
			lods[b.decode_float(at + 4)] = less
			at += 8 + n * 12
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		mesh.resource_name = f.get_basename() + "_far"
		var err := ResourceSaver.save(mesh, OUT + f.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
		print("PROXY %s tris %d corners %d lods %d (err %d)" % [f.get_basename(), nt, nv, lods.size(), err])
	quit()
