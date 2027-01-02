extends SceneTree
func _init() -> void:
	var p: Dictionary = load("res://models/samarkand/props.res").more
	var l: Dictionary = load("res://models/samarkand/life.res").more
	print("KEYS ", p.keys(), " ", l.keys(), " ", typeof(p.at) if p.has("at") else "")
	var pr := {}
	for k in p: if p[k] is PackedFloat32Array: pr[k] = p[k]
	FileAccess.open(OS.get_environment("WORK") + "/more.json", FileAccess.WRITE).store_string(JSON.stringify({"props": pr, "drops": l.drops}))
	quit()
