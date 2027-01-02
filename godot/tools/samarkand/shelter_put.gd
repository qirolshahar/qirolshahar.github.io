extends SceneTree
# Puts the shelter of shelter.py into the city: its shapes and where each one stands (place.json of shelter_place.py).
#   godot --headless --path . -s tools/samarkand/shelter_put.gd -- shelter.json place.json
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var pl: Array = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var pr: Resource = load("res://models/samarkand/props.res")
	var net: Resource = load("res://models/samarkand/net.res")
	for k: String in ["0", "1", "glass"]:
		pr.shapes["st_" + k if k != "glass" else "stg_0"] = _mesh(sh[k])
	var st := PackedFloat32Array()
	var stops := []
	for i in pl.size():
		if pl[i] == null or i == 65:                       # (two shelters stood side by side at the seam of the two sheets)
			continue
		var q: Array = pl[i]
		var yaw := atan2(-float(q[4]), float(q[5]))          # its front (+z) to the road
		st.append_array([q[1], q[2], q[3], yaw, 1.0])
		stops.append([q[1], q[2], q[3], yaw])
	pr.more["st"] = st
	pr.more["stg"] = st.duplicate()
	net.more["stops"] = stops
	print("PUT ", stops.size(), " ", ResourceSaver.save(pr, "res://models/samarkand/props.res", ResourceSaver.FLAG_COMPRESS), " ", ResourceSaver.save(net, "res://models/samarkand/net.res", ResourceSaver.FLAG_COMPRESS))
	quit()
func _mesh(d: Dictionary) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array()
	for i in d.p.size() / 3:
		v.append(Vector3(d.p[i * 3], d.p[i * 3 + 1], d.p[i * 3 + 2]))
		n.append(Vector3(d.n[i * 3], d.n[i * 3 + 1], d.n[i * 3 + 2]))
		c.append(Color(d.c[i * 4], d.c[i * 4 + 1], d.c[i * 4 + 2], d.c[i * 4 + 3]))
		u.append(Vector2(d.u[i * 2], d.u[i * 2 + 1]))
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = n; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_TEX_UV] = u
	var idx := PackedInt32Array()
	for i in d.i: idx.append(int(i))
	ar[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m
