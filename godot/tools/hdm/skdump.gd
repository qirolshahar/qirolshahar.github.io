extends SceneTree
## Writes tools/hdm/sk.json: the hero skeleton's bones, parents and rest poses, for the HDM05 retargeting.
## godot --headless --path . --script res://tools/hdm/skdump.gd
func _init():
	var sc = load("res://assets/people/qahramon.glb").instantiate()
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var out := {}
	for i in sk.get_bone_count():
		var r := sk.get_bone_rest(i)
		var g := sk.get_bone_global_rest(i)
		var q := r.basis.get_rotation_quaternion()
		var gq := g.basis.get_rotation_quaternion()
		out[sk.get_bone_name(i)] = {"i": i, "p": sk.get_bone_parent(i), "o": [r.origin.x, r.origin.y, r.origin.z],
			"q": [q.x, q.y, q.z, q.w], "go": [g.origin.x, g.origin.y, g.origin.z], "gq": [gq.x, gq.y, gq.z, gq.w]}
	var f := FileAccess.open("res://tools/hdm/sk.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	sc.free()
	quit()
