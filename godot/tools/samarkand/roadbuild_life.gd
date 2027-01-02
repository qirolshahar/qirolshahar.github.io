extends SceneTree
# MODE=dump: the small things of the streets (life.res) near X,Z,R into OUT; MODE=cut: what roadbuild_life.py has listed is taken out
func _init() -> void:
	var out := OS.get_environment("OUT")
	var r: Resource = load("res://models/samarkand/life.res")
	var ms: Array = r.meshes
	if OS.get_environment("MODE") == "dump":
		DirAccess.make_dir_recursive_absolute(out)
		var at := OS.get_environment("AT").split_floats(",")
		var idx := []
		for i in ms.size():
			var o: Vector3 = r.origins[i]
			if absf(o.x - at[0]) > at[2] or absf(o.z - at[1]) > at[2]: continue
			var a: Array = ms[i].surface_get_arrays(0)
			var f := FileAccess.open("%s/%d.bin" % [out, i], FileAccess.WRITE)
			f.store_buffer(a[Mesh.ARRAY_VERTEX].to_byte_array())
			f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array())
			idx.append([i, o.x, o.y, o.z, a[Mesh.ARRAY_VERTEX].size(), a[Mesh.ARRAY_INDEX].size()])
		FileAccess.open(out + "/idx.json", FileAccess.WRITE).store_string(JSON.stringify(idx))
		print("RL pieces ", idx.size())
	else:
		var gone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + "/cut.json"))
		var origins = r.origins
		var empty := []
		for k: String in gone:
			var m: ArrayMesh = ms[int(k)]
			var a := m.surface_get_arrays(0)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var no := {}
			for t in gone[k]: no[int(t)] = true
			var nx := PackedInt32Array()
			for t in ix.size() / 3:
				if not no.has(t): nx.append_array(ix.slice(t * 3, t * 3 + 3))
			if nx.is_empty():
				empty.append(int(k))
				continue
			a[Mesh.ARRAY_INDEX] = nx
			var n := ArrayMesh.new()
			# (CUSTOM0 keeps its kind: without it wires and pipes lose their place)
			n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(0) & (Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)))
			n.surface_set_material(0, m.surface_get_material(0))
			ms[int(k)] = n
			print("RL ", k, " ", ix.size() / 3, " -> ", nx.size() / 3)
		empty.sort()
		empty.reverse()
		for i: int in empty:
			ms.remove_at(i)
			origins.remove_at(i)
		r.meshes = ms
		r.origins = origins
		print("RL emptied ", empty.size(), " left ", ms.size(), " ", origins.size())
		print("RL life ", ResourceSaver.save(r, "res://models/samarkand/life.res", ResourceSaver.FLAG_COMPRESS))
	quit()
