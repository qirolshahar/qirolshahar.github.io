extends SceneTree
func _init() -> void:
	var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("WORK") + "/seatsout.json"))
	for d in out:
		if out[d].seats.is_empty(): continue
		var r: Resource = load("res://models/%s/life.res" % d)
		var q: PackedFloat32Array = r.more.seats
		var n := PackedFloat32Array()
		for i in q.size() / 4:
			if not out[d].seats.has(float(i)): n.append_array(q.slice(i * 4, i * 4 + 4))
		r.more.seats = n
		print("SC ", d, " ", q.size() / 4, " -> ", n.size() / 4, " ", ResourceSaver.save(r, "res://models/%s/life.res" % d, ResourceSaver.FLAG_COMPRESS))
	quit()
