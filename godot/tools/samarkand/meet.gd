extends SceneTree
## The mountain's land follows the city's when the ground of the city is made anew: everything beside the border is
## lifted or lowered as much as the border itself, and less and less of it up to REACH metres away.
## godot --headless --path godot -s tools/samarkand/meet.gd -- ORIGINALS old_net.bin new_net.bin nx nz
## ORIGINALS: mountain.scn, road.json, hard.dat and north.dat as they came out of Blender for the old ground.
const DIR := "res://models/mountain/"
const GX := -2600.0
const GZ := -1600.0
const STEP := 20.0
const REACH := 450.0
var d := PackedFloat32Array()
var nx := 261
var nz := 161
var r := Rect2(City.X0 - City.RIM, City.Z0, City.X1 - City.X0 + 2.0 * City.RIM, City.Z1 - City.Z0 + City.RIM)


func off(x: float, z: float) -> float:
	var q := Vector2(clampf(x, r.position.x, r.end.x), clampf(z, r.position.y, r.end.y))
	var far := q.distance_to(Vector2(x, z))
	if far >= REACH:
		return 0.0
	var u := clampf((q.x - GX) / STEP, 0.0, nx - 1.001)
	var v := clampf((q.y - GZ) / STEP, 0.0, nz - 1.001)
	var k := int(v) * nx + int(u)
	u -= int(u)
	v -= int(v)
	return lerpf(lerpf(d[k], d[k + 1], u), lerpf(d[k + nx], d[k + nx + 1], u), v) * (1.0 - smoothstep(0.0, REACH, far))


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var old := FileAccess.get_file_as_bytes(a[1]).slice(0, nx * nz * 4).to_float32_array()
	d = FileAccess.get_file_as_bytes(a[2]).slice(0, nx * nz * 4).to_float32_array()
	for i in d.size():
		d[i] -= old[i]
	var at := MountainRoad.AT
	var s := (ResourceLoader.load(a[0] + "/mountain.scn", "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	var n := 0
	var most := 0.0
	for c: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var m := c.mesh as ArrayMesh
		var o := c.position + at
		var srf: Array = m.get("_surfaces")
		var hit := false
		for q: Dictionary in srf:
			var v: PackedByteArray = q.vertex_data
			var cnt: int = q.vertex_count
			var box: AABB = q.aabb
			if int(q.format) & (1 << 29):                    # places as shares of the box, 16 bits each
				var ys := PackedFloat32Array()
				ys.resize(cnt)
				var lo := INF
				var hi := -INF
				for i in cnt:
					var p := box.position + box.size * Vector3(v.decode_u16(i * 8), v.decode_u16(i * 8 + 2), v.decode_u16(i * 8 + 4)) / 65535.0
					var t := off(o.x + p.x, o.z + p.z)
					hit = hit or absf(t) > 0.001
					ys[i] = p.y + t
					lo = minf(lo, ys[i])
					hi = maxf(hi, ys[i])
				if not hit:
					continue
				for i in cnt:
					v.encode_u16(i * 8 + 2, roundi((ys[i] - lo) / maxf(hi - lo, 0.0001) * 65535.0))
				box.position.y = lo
				box.size.y = hi - lo
			else:
				var lo := INF
				var hi := -INF
				for i in cnt:
					var t := off(o.x + v.decode_float(i * 12), o.z + v.decode_float(i * 12 + 8))
					lo = minf(lo, v.decode_float(i * 12 + 4) + t)
					hi = maxf(hi, v.decode_float(i * 12 + 4) + t)
					if t != 0.0:
						hit = true
						most = maxf(most, absf(t))
						v.encode_float(i * 12 + 4, v.decode_float(i * 12 + 4) + t)
				box.position.y = lo
				box.size.y = hi - lo
			q.vertex_data = v
			q.aabb = box
		if hit:
			m.set("_surfaces", srf)
			n += 1
	var pack := PackedScene.new()
	pack.pack(s)
	print("MEET ", n, " meshes, at most ", snappedf(most, 0.01), " m, saved ", ResourceSaver.save(pack, DIR + "mountain.scn", ResourceSaver.FLAG_COMPRESS))
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0] + "/road.json"))
	for w: Dictionary in [j.loop, j.spur]:
		for i in range(0, w.line.size(), 3):
			w.line[i + 1] += off(at.x + w.line[i], at.z + w.line[i + 2])
	for i in range(0, j.posts.size(), 8):
		j.posts[i + 1] += off(at.x + j.posts[i], at.z + j.posts[i + 2])
	for q: Array in j.rocks:
		q[1] += off(at.x + q[0], at.z + q[2])
	for q: Array in j.hulls:
		for i in range(0, q.size(), 3):
			q[i + 1] += off(at.x + q[i], at.z + q[i + 2])
	FileAccess.open(DIR + "road.json", FileAccess.WRITE).store_string(JSON.stringify(j))
	var h := FileAccess.get_file_as_bytes(a[0] + "/hard.dat").to_float32_array()
	for i in range(0, h.size(), 3):
		h[i + 1] += off(at.x + h[i], at.z + h[i + 2])
	FileAccess.open(DIR + "hard.dat", FileAccess.WRITE).store_buffer(h.to_byte_array())
	h = FileAccess.get_file_as_bytes(a[0] + "/north.dat").to_float32_array()
	for i in h.size():
		h[i] += off(j.north.x + (i % int(j.north.w)) * 10.0, j.north.z + int(i / int(j.north.w)) * 10.0)
	FileAccess.open(DIR + "north.dat", FileAccess.WRITE).store_buffer(h.to_byte_array())
	quit()
