extends SceneTree
## How high the land lies every 8 m over the whole of the game's Samarkand, and the houses outside the city, for the heights the moving sun is
## reckoned with (blender/heights.py).
##   godot --headless --path . -s tools/samarkand/ground.gd -- DIR


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var c := City.new()
	root.add_child(c)
	c.build()
	var a := SunWay.AREA
	var nx := int(a.size.x / SunWay.GROUND) + 1
	var nz := int(a.size.y / SunWay.GROUND) + 1
	var h := PackedFloat32Array()
	h.resize(nx * nz)
	var under := City.unders
	City.unders = []                              # (the land as it was before they dug)
	for j in nz:
		for i in nx:
			h[j * nx + i] = City.hy(a.position.x + i * SunWay.GROUND, a.position.y + j * SunWay.GROUND)
	City.unders = under
	var cut := PackedFloat32Array()
	for u: City.Under in under:
		for j in int(u.box.size.y * 2.0):
			for i in int(u.box.size.x * 2.0):
				var p := u.box.position + Vector2(i, j) * 0.5
				var y := u.floor_at(p, INF)
				if y < INF:
					cut.append_array([p.x, p.y, y, 1.0 if u.up else 0.0])
	FileAccess.open(dir + "/under.f32", FileAccess.WRITE).store_buffer(cut.to_byte_array())
	FileAccess.open(dir + "/ground.f32", FileAccess.WRITE).store_buffer(h.to_byte_array())
	var r := load(Outskirts.FILE) as SamData
	var f := FileAccess.open(dir + "/outside.f32", FileAccess.WRITE)
	for i in r.meshes.size():
		if r.kinds[i] == "house":
			var s := r.meshes[i].surface_get_arrays(0)
			var v: PackedVector3Array = s[Mesh.ARRAY_VERTEX]
			var o := PackedVector3Array()
			for k: int in s[Mesh.ARRAY_INDEX]:
				o.append(v[k] + r.origins[i])
			f.store_buffer(o.to_byte_array())
	f.close()
	var t := PackedFloat32Array()
	for k in r.more.trees:
		t.append_array(r.more.trees[k])
	FileAccess.open(dir + "/trees.f32", FileAccess.WRITE).store_buffer(t.to_byte_array())
	print("GROUND ", nx, " x ", nz, " trees ", t.size() / 5, " cut ", cut.size() / 4)
	quit()
