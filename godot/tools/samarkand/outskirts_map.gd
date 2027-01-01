extends SceneTree
## The roofs and lanes of the quarters round the city (models/samarkand/outskirts.res) as plain triangles, for the big map's picture:
##   OUT=/some/where/roofs.bin godot --headless --path . -s tools/samarkand/outskirts_map.gd
##   python tools/samarkand/blender/outmap2.py /some/where/roofs.bin


func _init() -> void:
	var r: SamData = load(Outskirts.FILE)
	var f := FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	for i in r.meshes.size():
		if r.kinds[i] != "house":
			continue
		var a: Array = r.meshes[i].surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var w: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var o: Vector3 = r.origins[i]
		var out := PackedFloat32Array()
		for k in range(0, ix.size(), 3):
			var p := v[ix[k]]
			var q := v[ix[k + 1]]
			var s := v[ix[k + 2]]
			var n := (q - p).cross(s - p)
			var kind := roundi(w[ix[k]].y)
			if absf(n.y) > n.length() * 0.5 and kind in [1, 6]:      # (Outskirts.ROOF, Outskirts.STREET)
				out.append_array([kind, p.x + o.x, p.z + o.z, q.x + o.x, q.z + o.z, s.x + o.x, s.z + o.z])
		f.store_buffer(out.to_byte_array())
	quit()
