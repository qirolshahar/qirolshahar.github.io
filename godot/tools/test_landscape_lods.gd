extends SceneTree
## Asset-only audit: no city startup, graphics, or import needed.
## godot --headless --path godot --script res://tools/test_landscape_lods.gd
func _initialize() -> void:
	var passed := true
	for spec in [
		["res://assets/trees/real_broadleaf.glb","Leaves","res://landscape_leaf_lods.dat",42279],
		["res://assets/trees/real_bermuda.glb","ActualBermudaGrass","res://landscape_grass_lods.dat",614]
	]:
		var packed := load(spec[0]) as PackedScene
		if not packed:
			push_error("Missing source landscape scene")
			passed = false
			continue
		var node := packed.instantiate()
		var found := false
		for c in Car._meshes(node):
			if not String(c.name).containsn(spec[1]):
				continue
			found = true
			var source: Mesh = c.mesh
			var actual := City._leaf_mesh_with_lods(source,spec[2])
			var before := source.surface_get_arrays(0)
			var after := actual.surface_get_arrays(0)
			var rd := RenderingServer.mesh_get_surface(actual.get_rid(), 0)
			var ok: bool = actual != source and before[Mesh.ARRAY_VERTEX] == after[Mesh.ARRAY_VERTEX] and before[Mesh.ARRAY_INDEX] == after[Mesh.ARRAY_INDEX] and before[Mesh.ARRAY_INDEX].size() == int(spec[3]) * 3 and rd.has("lods")
			print("LANDSCAPE_LOD ",spec[1]," exact base geometry and LOD=",ok," tris=",before[Mesh.ARRAY_INDEX].size()/3)
			passed = passed and ok
		if not found:
			push_error("Missing source foliage surface "+str(spec[1]))
		passed = passed and found
		node.free()
	var holder := Node3D.new()
	root.add_child(holder)
	var b := BldGen.new(holder,true)
	for st in ["modern","classic","brick","fins"]:
		var data := b._real_window(st)
		if data.is_empty():
			push_error("Actual facade asset missing "+st)
			passed = false
			continue
		var mesh: Mesh = data.mesh
		var box: AABB = data.adjust * mesh.get_aabb()
		var rd := RenderingServer.mesh_get_surface(mesh.get_rid(),0)
		var ok: bool = box.position.y >= -0.001 and box.end.y <= BldGen.STYLES[st].floor + 0.001 and rd.has("lods")
		print("LANDSCAPE_LOD facade ",st," original importer LOD and storey fit=",ok)
		passed = passed and ok
	print("LANDSCAPE_LOD PASS=",passed)
	quit(0 if passed else 2)
