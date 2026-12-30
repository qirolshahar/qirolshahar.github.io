# monslab.gd : the upper floor of the madrasa north of Registan ran straight through its portal and stood in the niche as a white
# beam: it is cut out between the portal's two sides.  godot --headless --path . -s tools/samarkand/blender/monslab.gd
extends SceneTree
const A := Vector3(793.55, 4.9, -250.67)      # the floor's corners, metres in the city
const B := Vector3(856.21, 4.9, -263.71)
const FROM := 18.4                            # the portal stands between these, metres along the floor
const TO := 44.6
func _init() -> void:
	var r: Resource = load("res://models/samarkand/mon.res")
	var way := (B - A).normalized()
	for i in r.meshes.size():
		var m: ArrayMesh = r.meshes[i]
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var o: Vector3 = r.origins[i]
		var keep := PackedInt32Array()
		var cut := []
		for k in range(0, t.size(), 3):
			var p := v[t[k]] + o
			var q := v[t[k + 1]] + o
			var s := v[t[k + 2]] + o
			if absf(p.y - 4.9) < 0.02 and absf(q.y - 4.9) < 0.02 and absf(s.y - 4.9) < 0.02 and (q - p).cross(s - p).length() * 0.5 > 150.0 and p.distance_to(A) < 66.0 and q.distance_to(A) < 66.0 and s.distance_to(A) < 66.0:
				cut.append([t[k], t[k + 1], t[k + 2]])
			else:
				keep.append_array([t[k], t[k + 1], t[k + 2]])
		if cut.is_empty():
			continue
		print("mesh ", i, ": triangles of the floor ", cut.size())
		for c: Array in cut:
			for side in 2:
				_clip(a, keep, c, o, way, side)
		a[Mesh.ARRAY_INDEX] = keep
		var n := ArrayMesh.new()
		n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		r.meshes[i] = n
	print("saved ", ResourceSaver.save(r, "res://models/samarkand/mon.res", ResourceSaver.FLAG_COMPRESS))
	quit()
# the part of a triangle before FROM (side 0) or past TO (side 1)
func _clip(a: Array, keep: PackedInt32Array, c: Array, o: Vector3, way: Vector3, side: int) -> void:
	var poly := []
	for e in 3:
		var i: int = c[e]
		var j: int = c[(e + 1) % 3]
		var si: float = (a[0][i] + o - A).dot(way) - (FROM if side == 0 else TO)
		var sj: float = (a[0][j] + o - A).dot(way) - (FROM if side == 0 else TO)
		if side == 0:
			si = -si
			sj = -sj
		if si >= 0.0:
			poly.append(i)
		if si * sj < 0.0:
			var f := si / (si - sj)
			for k in a.size():
				if a[k] == null or k == Mesh.ARRAY_INDEX:
					continue
				if k == Mesh.ARRAY_TANGENT:
					for w in 4:
						a[k].append(a[k][i * 4 + w])
				else:
					a[k].append(a[k][i].lerp(a[k][j], f))
			poly.append(a[0].size() - 1)
	for e in range(1, poly.size() - 1):
		keep.append_array([poly[0], poly[e], poly[e + 1]])
