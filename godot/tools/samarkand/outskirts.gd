extends SceneTree
## Works out the quarters round the city (scripts/outskirts.gd) and saves them for the game.
##   godot --headless --path . -s tools/samarkand/outskirts.gd
## Again whenever the city's edge or the land outside has changed (net.res, mountain/north.dat).


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var c := City.new()
	root.add_child(c)
	c.build()
	var t := Time.get_ticks_msec()
	var o := Outskirts.new()
	var r := o.grow(c)
	var tris := 0
	var more := 0
	for i in r.meshes.size():
		var k: int = r.meshes[i].surface_get_array_index_len(0) / 3
		if r.kinds[i] == "house":
			tris += k
		else:
			more += k
	print("OUTSKIRTS plots ", o.count[0], " blocks ", o.count[1], " trees ", o.count[2], " pieces ", o.houses.size(), " triangles ", tris, " shadows ", more,
		" ", (Time.get_ticks_msec() - t) / 1000.0, " s saved ", ResourceSaver.save(r, Outskirts.FILE, ResourceSaver.FLAG_COMPRESS))
	quit()
