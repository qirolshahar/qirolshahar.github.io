extends SceneTree
## The mountain's land bent to the strip along the station road: hills that stood where the road runs are brought down to
## the strip's edge, further off they are as they were; what lay on the strip itself is cut out along its edge.
## godot --headless --path godot -s tools/samarkand/bend.gd -- ORIGINALS FOLDER
## ORIGINALS: mountain.scn, road.json, hard.dat; FOLDER: bendin.json, bend.bin (py/newland.py: height at the edge, share), north.dat
const DIR := "res://models/mountain/"
const LAND := ["valley", "far", "mountain", "foot"]
var g := PackedFloat32Array()
var gx := 0.0
var gz := 0.0
var gw := 0
var gh := 0
var ring := PackedVector2Array()
var box := Rect2()
var at := MountainRoad.AT


## x: the height the land shall have, y: how much of that counts
func bend(x: float, z: float) -> Vector2:
	var u := (x - gx) / 10.0
	var v := (z - gz) / 10.0
	if u < 0.0 or v < 0.0 or u >= gw - 1 or v >= gh - 1:
		return Vector2.ZERO
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var k := (j * gw + i) * 2
	var n := gw * 2
	return Vector2(lerpf(lerpf(g[k], g[k + 2], u), lerpf(g[k + n], g[k + n + 2], u), v), lerpf(lerpf(g[k + 1], g[k + 3], u), lerpf(g[k + n + 1], g[k + n + 3], u), v))


func on_strip(x: float, z: float) -> bool:
	return box.has_point(Vector2(x, z)) and Geometry2D.is_point_in_polygon(Vector2(x, z), ring)


func new_y(x: float, y: float, z: float) -> float:
	var b := bend(x, z)
	return lerpf(y, b.x, b.y)


## one corner: place in the world, picture place, second picture place
func _mid(a: Array, b: Array, t := 0.5) -> Array:
	return [(a[0] as Vector3).lerp(b[0], t), (a[1] as Vector2).lerp(b[1], t), (a[2] as Vector2).lerp(b[2], t), (a[3] as Vector3).lerp(b[3], t)]


## how long an edge may be here (the same for both triangles that share it)
func _fine(a: Vector3, b: Vector3) -> float:
	var m := (a + b) * 0.5
	var w := maxf(bend(m.x, m.z).y, maxf(bend(a.x, a.z).y, bend(b.x, b.z).y))
	if maxf(a.z, b.z) > -1000.0 and minf(a.z, b.z) > -1030.0 and w > 0.3:
		return 10.0                             # (along the town's border it follows the town's ground)
	return 26.0 if w > 0.93 else 44.0 if w > 0.02 else 1e9


func _split(t: Array, out: Array, depth := 0) -> void:
	var cut := -1
	var most := 1.0
	for i in 3:
		var a: Vector3 = t[i][0]
		var b: Vector3 = t[(i + 1) % 3][0]
		var r := Vector2(a.x - b.x, a.z - b.z).length() / _fine(a, b)
		if r > most * 1.0001:
			most = r
			cut = i
	if cut < 0 or depth > 12:
		out.append(t)
		return
	var p: Array = t[cut]
	var q: Array = t[(cut + 1) % 3]
	var o: Array = t[(cut + 2) % 3]
	var m := _mid(p, q)
	_split([p, m, o], out, depth + 1)
	_split([m, q, o], out, depth + 1)


## (the hills reach 40 cm under the town's edge: where the strip meets the town that ribbon would lie across the street)
var town := PackedVector2Array([Vector2(-312, -980), Vector2(-62, -980), Vector2(-62, -970), Vector2(-312, -970)])

func _clip(t: Array, out: Array) -> void:
	var some := []
	_clip_by(t, ring, box, some)
	for q: Array in some:
		_clip_by(q, town, Rect2(-312, -980, 250, 10), out)


## what of a triangle lies outside a shape, as triangles
func _clip_by(t: Array, ring: PackedVector2Array, box: Rect2, out: Array) -> void:
	var p := PackedVector2Array()
	for c in t:
		p.append(Vector2(c[0].x, c[0].z))
	var b := Rect2(p[0], Vector2.ZERO).expand(p[1]).expand(p[2])
	if not b.intersects(box):
		out.append(t)
		return
	var turn := (p[1] - p[0]).cross(p[2] - p[0])
	if absf(turn) < 0.01:
		if not Geometry2D.is_point_in_polygon((p[0] + p[1] + p[2]) / 3.0, ring):
			out.append(t)
		return
	for poly: PackedVector2Array in Geometry2D.clip_polygons(p, ring):
		if poly.size() < 3:
			continue
		if poly.size() == 3 and poly.has(p[0]) and poly.has(p[1]) and poly.has(p[2]):
			out.append(t)
			return
		var id := Geometry2D.triangulate_polygon(poly)
		for i in range(0, id.size(), 3):
			var n := []
			for k in 3:
				var q := poly[id[i + k]]
				var w1 := (p[1] - q).cross(p[2] - q) / turn
				var w2 := (p[2] - q).cross(p[0] - q) / turn
				var w3 := 1.0 - w1 - w2
				n.append([Vector3(q.x, t[0][0].y * w1 + t[1][0].y * w2 + t[2][0].y * w3, q.y), t[0][1] * w1 + t[1][1] * w2 + t[2][1] * w3, t[0][2] * w1 + t[1][2] * w2 + t[2][2] * w3,
					t[0][3] * w1 + t[1][3] * w2 + t[2][3] * w3])
			var c := Vector2(n[1][0].x - n[0][0].x, n[1][0].z - n[0][0].z).cross(Vector2(n[2][0].x - n[0][0].x, n[2][0].z - n[0][0].z))
			if absf(c) < 0.02:
				continue
			if (c > 0.0) != (turn > 0.0):
				n = [n[0], n[2], n[1]]
			out.append(n)


func _touches(b: AABB) -> bool:
	for i in 25:
		for j in 25:
			if bend(b.position.x + b.size.x * i / 24.0, b.position.z + b.size.z * j / 24.0).y > 0.001:
				return true
	return false


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1] + "/bendin.json"))
	g = FileAccess.get_file_as_bytes(a[1] + "/bend.bin").to_float32_array()
	gx = j.bend.x
	gz = j.bend.z
	gw = int(j.bend.nx)
	gh = int(j.bend.nz)
	for i in range(0, j.ring.size(), 2):
		ring.append(Vector2(j.ring[i], j.ring[i + 1]))
	box = Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var s := (ResourceLoader.load(a[0] + "/mountain.scn", "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	var maps := {}
	for c: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var kind: String = c.get_meta("kind", "")
		var o := c.position + at
		var ab := c.mesh.get_aabb()
		ab.position += o
		if kind in ["", "ledge", "spur"] or not _touches(ab):
			continue
		var land := kind in LAND
		var m := ArrayMesh.new()
		var before := 0
		var after := 0
		for q in c.mesh.get_surface_count():
			var r: Array = c.mesh.surface_get_arrays(q)
			var v: PackedVector3Array = r[0]
			var n: PackedVector3Array = r[1]
			var u: PackedVector2Array = r[4] if r[4] != null else PackedVector2Array()
			var u2: PackedVector2Array = r[5] if r[5] != null else PackedVector2Array()
			var ix: PackedInt32Array = r[12] if r[12] != null else PackedInt32Array(range(v.size()))
			var flags: int = (c.mesh as ArrayMesh).surface_get_format(q) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			before += ix.size() / 3
			if not land:
				# stones and bushes go up and down with the ground, those on the strip go
				var keep := PackedInt32Array()
				for i in range(0, ix.size(), 3):
					var p := (v[ix[i]] + v[ix[i + 1]] + v[ix[i + 2]]) / 3.0 + o
					if not on_strip(p.x, p.z):
						keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
				for i in v.size():
					v[i].y = new_y(v[i].x + o.x, v[i].y + o.y, v[i].z + o.z) - o.y
				r[0] = v
				r[12] = keep
				after += keep.size() / 3
				if keep.size() > 0:
					m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r, [], {}, flags)
				continue
			if kind in ["valley", "far"] and not maps.has(kind + String(c.name)):
				# (where the picture of this piece lies over the land: for py/skins.py)
				var i0 := 0
				var i1 := 0
				var i2 := 0
				for i in v.size():
					if v[i].x < v[i0].x: i0 = i
					if v[i].x > v[i1].x: i1 = i
				for i in v.size():
					if absf(v[i].z - v[i0].z) > absf(v[i2].z - v[i0].z): i2 = i
				var row := []
				for i: int in [i0, i1, i2]:
					row.append_array([v[i].x + o.x, v[i].z + o.z, u[i].x, u[i].y])
				maps[kind + String(c.name)] = row
			var tris := []
			for i in range(0, ix.size(), 3):
				var t := []
				for k in 3:
					var h := ix[i + k]
					t.append([v[h] + o, u[h] if u.size() else Vector2.ZERO, u2[h] if u2.size() else Vector2.ZERO, n[h]])
				var parts := []
				_split(t, parts)
				for w: Array in parts:
					_clip(w, tris)
			# (corners at one place are one corner, but where the picture is torn)
			var id := {}
			var ov := PackedVector3Array()
			var on := PackedVector3Array()
			var ou := PackedVector2Array()
			var ou2 := PackedVector2Array()
			var oi := PackedInt32Array()
			var ws := PackedFloat32Array()
			for t: Array in tris:
				var f := PackedInt32Array()
				for w: Array in t:
					var p: Vector3 = w[0]
					var key := Vector4(snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(p.y, 0.05), snappedf(w[1].x, 0.0002) * 7.0 + snappedf(w[1].y, 0.0002))
					if not id.has(key):
						id[key] = ov.size()
						var b := bend(p.x, p.z)
						ov.append(Vector3(p.x, lerpf(p.y, b.x, b.y), p.z) - o)
						on.append(w[3])
						ou.append(w[1])
						ou2.append(w[2])
						ws.append(b.y)
					f.append(id[key])
				if f[0] != f[1] and f[1] != f[2] and f[0] != f[2]:
					oi.append_array(f)
			var sum := PackedVector3Array()
			sum.resize(ov.size())
			for i in range(0, oi.size(), 3):
				var x := (ov[oi[i + 2]] - ov[oi[i]]).cross(ov[oi[i + 1]] - ov[oi[i]])
				for k in 3:
					sum[oi[i + k]] += x
			for i in ov.size():
				if ws[i] > 0.01:
					on[i] = on[i].lerp(sum[i].normalized(), minf(ws[i] * 6.0, 1.0)).normalized()
			after += oi.size() / 3
			if oi.is_empty():
				continue
			r[0] = ov
			r[1] = on
			for k in range(2, 12):
				r[k] = null
			r[4] = ou if u.size() else null
			r[5] = ou2 if u2.size() else null
			r[12] = oi
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r, [], {}, flags)
		if land or before != after:
			print("BEND ", c.name, " ", kind, " ", before, " -> ", after)
		if m.get_surface_count() == 0:
			c.get_parent().remove_child(c)
			c.free()
		else:
			c.mesh = m
	# the rock is fine enough to stand beside: from the town and the station road a coarser one will do
	for c: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		if not c.get_meta("kind", "") in ["cliff", "mountain", "foot", "far", "ledge", "spur", "drop"]:
			continue
		var im := ImporterMesh.new()
		for q in c.mesh.get_surface_count():
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c.mesh.surface_get_arrays(q), [], {}, null, "", (c.mesh as ArrayMesh).surface_get_format(q) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		if c.get_meta("kind") == "cliff":
			var n := []
			for q in im.get_surface_lod_count(0):
				n.append(im.get_surface_lod_indices(0, q).size() / 3)
			print("LOD ", c.name, " ", (c.mesh.surface_get_arrays(0)[12] as PackedInt32Array).size() / 3, " ", n)
		c.mesh = im.get_mesh()
	var pack := PackedScene.new()
	pack.pack(s)
	print("BEND saved ", ResourceSaver.save(pack, DIR + "mountain.scn", ResourceSaver.FLAG_COMPRESS))
	FileAccess.open(a[1] + "/skins.json", FileAccess.WRITE).store_string(JSON.stringify(maps))
	var rd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0] + "/road.json"))
	for k in ["posts", "rocks", "hulls"]:
		var keep := []
		if k == "posts":
			var w: Array = rd.posts
			for i in range(0, w.size(), 8):
				if not on_strip(at.x + w[i], at.z + w[i + 2]):
					w[i + 1] = new_y(at.x + w[i], at.y + w[i + 1], at.z + w[i + 2]) - at.y
					keep.append_array(w.slice(i, i + 8))
		else:
			for q: Array in rd[k]:
				if on_strip(at.x + q[0], at.z + q[2]):
					continue
				var dy: float = new_y(at.x + q[0], at.y + q[1], at.z + q[2]) - at.y - q[1]
				for i in range(0, q.size() if k == "hulls" else 3, 3):
					q[i + 1] += dy
				keep.append(q)
		print("BEND ", k, " ", rd[k].size(), " -> ", keep.size())
		rd[k] = keep
	rd.north = j.north
	FileAccess.open(DIR + "road.json", FileAccess.WRITE).store_string(JSON.stringify(rd))
	DirAccess.copy_absolute(a[1] + "/north.dat", ProjectSettings.globalize_path(DIR + "north.dat"))
	var h := FileAccess.get_file_as_bytes(a[0] + "/hard.dat").to_float32_array()
	var out := PackedFloat32Array()
	for i in range(0, h.size(), 9):
		var t := []
		var far := true
		for k in 3:
			var p := Vector3(h[i + k * 3], h[i + k * 3 + 1], h[i + k * 3 + 2]) + at
			far = far and bend(p.x, p.z).y < 0.001
			t.append([p, Vector2.ZERO, Vector2.ZERO, Vector3.UP])
		if far:
			out.append_array(h.slice(i, i + 9))
			continue
		var parts := []
		_split(t, parts)
		var tris := []
		for w: Array in parts:
			_clip(w, tris)
		for w: Array in tris:
			for k in 3:
				var p: Vector3 = w[k][0]
				out.append_array([p.x - at.x, new_y(p.x, p.y, p.z) - at.y, p.z - at.z])
	print("BEND hard ", h.size() / 9, " -> ", out.size() / 9)
	FileAccess.open(DIR + "hard.dat", FileAccess.WRITE).store_buffer(out.to_byte_array())
	quit()
