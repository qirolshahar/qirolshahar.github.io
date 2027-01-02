class_name HillPass
extends Node3D
## v162: the mountain made in Blender is back, and in its own place: the wide road that leaves the roundabout northwards
## and used to end in a field runs on into it. It climbs through the foothills in long bends and comes out on the film's
## road, a loop of 1.7 km along a cliff. Every stone, post and bush stands where it stood in Blender; where the sun has
## moved on, the shade comes from the city's own sheet (sunway.gd). Who goes over the edge really tumbles down to the
## plain. It is read in while one is still far off and put away again, a piece a frame (tools/pass).

const DIR := "res://models/pass/"
const NL := 32                                  ## stretches of the loop, then of the road up to it, then the town's view
const NS := 14
const CITY := NL + NS
const FORK := 2008.0                            ## where on the way to Shirin the road up turns off, at the roundabout
const LINK := [[-1356.4, -5959.2, 22.1, 13.3, -66.03], [-1359.6, -6001.3, 15.6, 6.85, -66.2], [-1365.2, -6068.0, 14.6, 5.9, -66.29],
	[-1368.75, -6135.6, 13.9, 5.1, -66.29], [-1372.6, -6174.4, 13.6, 4.8, -66.29], [-1375.2, -6199.4, 13.5, 4.7, -66.29], [-1377.0, -6238.0, 13.4, 4.67, -66.285],
	[-1377.3, -6262.0, 11.4, 3.6, -66.2]]     ## the town's own road up to there: middle, half its width, where one drives, how high
const NEAR := 5200.0                            ## this near it is read in, and beyond the other it is put away
const GONE := 6200.0
const PICS := ["asphalt", "boulders", "drop", "drop_amb", "foot", "foot_amb", "gravel", "ledge_col", "ledge_light", "mountain", "mountain_amb",
	"plants", "rock_col", "rock_nrm", "spur_col", "spur_light", "stone", "stone_n"]

var road: MountainRoad
var main: Node
var at := Vector3.ZERO
var ring: MountainRoad.Way
var up: MountainRoad.Way                        ## from the roundabout to the loop
var join := 0.0                                 ## where on the loop it comes out
var link := 0.0                                 ## how much of it is the town's own road
var middle := Vector3.ZERO
var ready_ := false                             ## it stands
var _posts := PackedFloat32Array()
var _post_grid := {}
var _post_mm: Array = []
var _post_mesh: Mesh
var _post_down := {}
var _loose: Array = []
var _loose_mat: ShaderMaterial
var _parts: Array = []                          ## [mesh, the stretches it is seen from]
var _cell := -9
var _j := {}
var _asked := false
var _todo: Array[Callable] = []
var _res := {}
var _job := -1
var _hard: Array = []
var _floor: StaticBody3D
var _root: Node3D
var _mats: Array = []


func setup(m: Node, r: MountainRoad) -> void:
	main = m
	road = r
	name = "HillPass"
	_j = JSON.parse_string(FileAccess.get_file_as_string(DIR + "road.json"))
	at = Vector3(_j.at[0], _j.at[1], _j.at[2])
	position = at
	join = _j.join
	ring = MountainRoad.Way.new(_j.loop, true, 0, NL, at)
	# the road up: the town's own from the roundabout, then the mountain's
	var c := Curve3D.new()
	c.bake_interval = 1.0
	var spur: Dictionary = _j.spur
	var first := Vector3(spur.line[0], spur.line[1], spur.line[2])
	var pts: Array = [r.climb.at(FORK)]
	for q: Array in LINK:
		pts.append(Vector3(q[0], q[4], q[1]))
	pts.append(first + at)
	pts.append(Vector3(spur.line[30], spur.line[31], spur.line[32]) + at)
	for i in pts.size() - 1:
		var t: Vector3 = (pts[i + 1] - pts[maxi(i - 1, 0)]) / 6.0
		c.add_point(pts[i] - at, -t, t)
	var n := int(c.get_baked_length())
	var line := []
	var half := []
	var lanes := PackedFloat32Array()
	for i in n:
		var p := c.sample_baked(i * c.get_baked_length() / n)
		line.append_array([p.x, p.y, p.z])
		var z := p.z + at.z
		var k := 0
		while k < LINK.size() - 1 and LINK[k + 1][1] > z:
			k += 1
		var b: Array = LINK[k + 1] if k < LINK.size() - 1 else [0.0, first.z + at.z, spur.half[0], MountainRoad.LANE]
		var f := clampf((z - float(LINK[k][1])) / (float(b[1]) - float(LINK[k][1])), 0.0, 1.0)
		half.append(lerpf(LINK[k][2], b[2], f))
		lanes.append(lerpf(LINK[k][3], b[3], f))
	link = n
	var bend := []
	for i in n:
		var a := Vector3(line[maxi(i - 4, 0) * 3], 0, line[maxi(i - 4, 0) * 3 + 2])
		var b := Vector3(line[i * 3], 0, line[i * 3 + 2])
		var d := Vector3(line[mini(i + 4, n - 1) * 3], 0, line[mini(i + 4, n - 1) * 3 + 2])
		bend.append((b - a).signed_angle_to(d - b, Vector3.UP) / 4.0 if i > 3 and i < n - 4 else 0.0)
	line.append_array(spur.line)
	half.append_array(spur.half)
	bend.append_array(spur.k)
	up = MountainRoad.Way.new({"len": n + float(spur.len), "line": line, "half": half, "k": bend, "shade": []}, false, NL, NS, at)
	up.lanes = lanes
	middle = at + Vector3(0.0, 0.0, 400.0)
	visible = false


# ---------------------------------------------------------------- reading it in
## every drawn frame: eye, the place one looks from
func step(eye: Vector3) -> void:
	var d := Vector2(eye.x - middle.x, eye.z - middle.z).length()
	if not _asked:
		if d < NEAR:
			_ask()
		return
	if d > GONE:
		if _todo.is_empty() and _job < 0:
			_put_away()
		return
	if _job >= 0:
		if d < 1100.0:
			finish()
		elif WorkerThreadPool.is_task_completed(_job) and _all_read():
			_take()
		return
	if not _todo.is_empty():
		if d < 1100.0:
			finish()
		else:
			(_todo.pop_front() as Callable).call()


## at once, whoever stands at its foot already must not fall through it
func finish() -> void:
	if not _asked:
		_ask()
	if _job >= 0:
		_take()
	while not _todo.is_empty():
		(_todo.pop_front() as Callable).call()


func _ask() -> void:
	_asked = true
	ResourceLoader.load_threaded_request(DIR + "pass.scn")
	for n: String in PICS:
		ResourceLoader.load_threaded_request(DIR + n + ".webp")
	_job = WorkerThreadPool.add_task(_read_hard)


func _all_read() -> bool:
	for n: String in PICS:
		if ResourceLoader.load_threaded_get_status(DIR + n + ".webp") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return ResourceLoader.load_threaded_get_status(DIR + "pass.scn") != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## (on another thread) what one can drive on, in squares of 120 m
func _read_hard() -> void:
	var raw := FileAccess.get_file_as_bytes(DIR + "hard.dat").to_float32_array()
	var cells := {}
	for i in range(0, raw.size(), 9):
		var k := Vector2i(floori(raw[i] / 120.0), floori(raw[i + 2] / 120.0))
		if not cells.has(k):
			cells[k] = PackedVector3Array()
		for q in 3:
			(cells[k] as PackedVector3Array).append(Vector3(raw[i + q * 3], raw[i + q * 3 + 1], raw[i + q * 3 + 2]))
	_hard = cells.values()


func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	for n: String in PICS:
		_res[n] = ResourceLoader.load_threaded_get(DIR + n + ".webp")
	_res["pass"] = ResourceLoader.load_threaded_get(DIR + "pass.scn")
	_floor = StaticBody3D.new()
	_floor.name = "Ground"
	_floor.collision_layer = 1 | MountainRoad.GROUND_LAYER
	add_child(_floor)
	for f: PackedVector3Array in _hard:
		_todo.append(_lay.bind(f))
	_hard = []
	_todo.append(_build_land)
	_todo.append(_build_posts)
	_todo.append(_build_walls)
	_todo.append(_build_taper)
	_todo.append(func():
		visible = true
		ready_ = true
		_cell = -9
		_see(CITY))


func _lay(f: PackedVector3Array) -> void:
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(f)
	var c := CollisionShape3D.new()
	c.shape = sh
	_floor.add_child(c)


func _put_away() -> void:
	_asked = false
	ready_ = false
	visible = false
	for c in get_children():
		c.queue_free()
	_parts.clear()
	_post_mm.clear()
	_post_grid.clear()
	_post_down.clear()
	_res.clear()
	_loose_mat = null
	_post_mesh = null
	_floor = null
	_root = null
	main.city.forget(_mats)
	_mats.clear()


func _shader(n: String, args: Dictionary, ground_ := false) -> ShaderMaterial:
	var m := road._shader("hill_" + n, args, ground_)
	_mats.append(m)
	return m


func _build_land() -> void:
	var land := func(n: String, more := {}) -> ShaderMaterial:
		var a := {"col_map": _res[n], "amb_map": _res[n + "_amb"], "stone": _res.stone, "stone_n": _res.stone_n, "noise": load("res://models/samarkand/noise.webp")}
		a.merge(more)
		return _shader("land", a)
	var lane := func(n: String, len_: float) -> ShaderMaterial:
		return _shader("road", {"ground": _res[n + "_col"], "light_map": _res[n + "_light"], "asphalt": _res.asphalt,
			"gravel": _res.gravel, "stone": _res.stone, "ka": roundf(len_ / 1.5) / len_, "kg": roundf(len_ / 2.4) / len_}, true)
	var mats := {
		"ledge": lane.call("ledge", ring.length),
		"spur": lane.call("spur", up.length - link),
		"cliff": _shader("rock", {"skin": _res.rock_col, "relief": _res.rock_nrm}),
		"drop": land.call("drop", {"strip": true}),
		"mountain": land.call("mountain"),
		"foot": land.call("foot"),
		"skirt": _shader("skirt", {"stone": _res.stone, "stone_n": _res.stone_n, "noise": load("res://models/samarkand/noise.webp"), "stuff": load(MountainRoad.DIR + "stuff.webp")}),
		"boulder": _shader("small", {"skin": _res.boulders}),
		"plant": _shader("plant", {"leaf": _res.plants}),
		"bush": _shader("plant", {"leaf": _res.plants, "cut": 0.45}),
	}
	(mats.spur as ShaderMaterial).set_shader_parameter("town", 0.0)
	_res["taper"] = lane.call("spur", up.length - link)
	(_res.taper as ShaderMaterial).set_shader_parameter("taper", true)
	(_res.taper as ShaderMaterial).set_shader_parameter("town", 0.0)
	_root = (_res.pass as PackedScene).instantiate()
	add_child(_root)
	for mi: MeshInstance3D in _root.get_children():
		if mi.name == &"Post":
			_post_mesh = mi.mesh
			continue
		var kind: String = mi.get_meta("kind")
		if kind == "sign":
			var s: Array = mi.get_meta("share")
			mi.material_override = _shader("post", {"share": Vector4(s[0], s[0], 0.85, 0.9), "square": true})
		else:
			mi.material_override = mats[kind]
		mi.visibility_range_end = {"plant": 130.0, "boulder": 420.0, "bush": 420.0, "sign": 520.0, "cliff": 1700.0}.get(kind, 0.0)
		_parts.append([mi, mi.get_meta("cells")])
		if kind == "ledge" or kind == "spur":
			var cs := CollisionShape3D.new()
			cs.shape = mi.mesh.create_trimesh_shape()
			_floor.add_child(cs)


## between the town's last metre and the mountain's first: eight lanes become two
func _build_taper() -> void:
	var s0 := up.near(Vector3(-1377.0, 0, -6239.0)).x
	var n := 26
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0
	for i in n + 1:
		var s := lerpf(s0, link + 0.8, float(i) / n)
		var h := up.wide(s)
		var t := clampf(float(i) / n, 0.0, 1.0)
		var f := up.along(s)
		var o := [-h - 6.5, -h - 2.4, -h - 0.7, -h + 0.3, -h * 0.5, -0.6, 0.6, h * 0.5, h - 0.3, h + 0.7, h + 2.4, h + 6.5]
		w = o.size()
		for q in w:
			var wob := 0.0 if q > 1 and q < w - 2 else sin(s * 0.9 + q) * 0.5 + sin(s * 0.37) * 0.6
			var p := up.at(s, float(o[q]) + wob)
			p.y += [-0.62, -0.22, -0.08, 0.0][mini(mini(q, w - 1 - q), 3)] - (0.02 if i == n else 0.0)
			st.set_normal(Vector3.UP)
			st.set_color(Color(f.x * 0.5 + 0.5, -f.z * 0.5 + 0.5, [1.0, 1.0, 0.75, 0.0][mini(mini(q, w - 1 - q), 3)], lerpf(12.9, 3.42, smoothstep(0.0, 1.0, t)) / 16.0))
			st.set_uv(Vector2(s - link, float(o[q]) + wob))
			st.set_uv2(Vector2(0.9357 - 0.0082 * clampf(o[q], -5.0, 5.0), 0.463))
			st.add_vertex(p - at)
	for i in n:
		for q in w - 1:
			var a := i * w + q
			for k in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.name = "Taper"
	mi.mesh = st.commit()
	mi.material_override = _res.taper
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	_floor.add_child(cs)


func _build_posts() -> void:
	_posts = PackedFloat32Array(_j.posts)
	var mat := _shader("post", {"many": true})
	var n := _posts.size() / 8
	var per := ceili(n / 16.0)
	for i in n:
		var key := Vector2i(floori(_posts[i * 8] / 4.0), floori(_posts[i * 8 + 2] / 4.0))
		if not _post_grid.has(key):
			_post_grid[key] = PackedInt32Array()
		_post_grid[key].append(i)
	for k in 16:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = _post_mesh
		mm.instance_count = mini(per, n - k * per)
		for i in mm.instance_count:
			mm.set_instance_transform(i, _post_xf(k * per + i))
			var q := (k * per + i) * 8
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(_posts[q + 4], _posts[q + 5], _posts[q + 6], _posts[q + 7]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		add_child(mi)
		_post_mm.append(mm)


func _post_xf(i: int) -> Transform3D:
	var q := i * 8
	return Transform3D(Basis(Vector3.UP, _posts[q + 3]), Vector3(_posts[q], _posts[q + 1], _posts[q + 2]))


## what a car can hit besides the road: the rock on the inside of the loop, the crags and the bigger stones
func _build_walls() -> void:
	var tris := PackedVector3Array()
	var n := ring.line.size()
	for i in range(0, n, 3):
		var j := (i + 3) % n
		var a := ring.line[i] - at + ring.right_at(i) * -7.1
		var b := ring.line[j] - at + ring.right_at(j) * -7.1
		var lo := Vector3.UP * -1.0
		var hi := Vector3.UP * 5.0
		tris.append_array([a + lo, a + hi, b + lo, b + lo, a + hi, b + hi])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(tris)
	var body := StaticBody3D.new()
	body.name = "Rock"
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	for r: Array in _j.rocks:
		var box := BoxShape3D.new()
		box.size = Vector3(r[3], r[4], r[5]) * 0.8
		var c := CollisionShape3D.new()
		c.shape = box
		c.position = Vector3(r[0], r[1], r[2])
		body.add_child(c)
	for h: Array in _j.hulls:
		var pts := PackedVector3Array()
		for i in range(0, h.size(), 3):
			pts.append(Vector3(h[i], h[i + 1], h[i + 2]))
		var hull := ConvexPolygonShape3D.new()
		hull.points = pts
		var c := CollisionShape3D.new()
		c.shape = hull
		body.add_child(c)
	add_child(body)


# ---------------------------------------------------------------- what is seen
func _see(c: int) -> void:
	if c == _cell:
		return
	_cell = c
	for p in _parts:
		var in_: PackedInt32Array = p[1]
		# (at the town's end the first stretches' stones and scrub are there already)
		(p[0] as Node3D).visible = in_.has(c) or c < 0 and (in_.has(CITY) or in_.has(NL) or in_.has(NL + 1)) or c == -2


## from where the player is now: w, the place on the roads
func look(w: MountainRoad.Spot, p: Vector3) -> void:
	if not ready_:
		return
	if w and w.way == ring and w.d < 14.0:
		_see(ring.cell(w.s))
	elif w and w.way == up and w.s > link and w.d < 30.0:
		_see(NL + mini(int((w.s - link) / (up.length - link) * NS), NS - 1))
	elif w and (w.way == ring or w.way == up and w.s > link - 60.0):
		_see(-2)                                            # (down at the foot, or off over the hills: all of it)
	else:
		_see(-1 if p.z < -5800.0 and absf(p.x - up.at(0.0).x) < 500.0 else CITY)


## is a place in reach of these roads at all?
func by(p: Vector3) -> bool:
	return p.z < -5900.0 and p.x > at.x - 1100.0 and p.x < at.x + 1100.0


# ---------------------------------------------------------------- every tick
func physics(dt: float, c: Car) -> void:
	for i in range(_loose.size() - 1, -1, -1):
		var m: Array = _loose[i]
		m[1] -= dt
		if m[1] <= 0.0:
			if is_instance_valid(m[0]):
				m[0].queue_free()
			_loose.remove_at(i)
	if c and ready_ and c.global_position.z < at.z + 1160.0:
		_knock(c)


## the posts at the edge: struck by a car one breaks off and flies
func _knock(c: Car) -> void:
	if c.linear_velocity.length() < 2.0:
		return
	var o := c.global_position - at
	var inv := c.global_transform.affine_inverse()
	for kx in range(-1, 2):
		for kz in range(-1, 2):
			for i: int in _post_grid.get(Vector2i(floori(o.x / 4.0) + kx, floori(o.z / 4.0) + kz), PackedInt32Array()):
				if _post_down.has(i):
					continue
				var xf := _post_xf(i)
				var l: Vector3 = inv * (at + xf.origin)
				if absf(l.x) > c.half_width + 0.12 or absf(l.z) > c.length * 0.5 + 0.15 or absf(l.y) > 1.6:
					continue
				_break_post(c, i, xf)


func _break_post(c: Car, i: int, xf: Transform3D) -> void:
	_post_down[i] = true
	var per: int = ceili(_posts.size() / 8 / 16.0)
	(_post_mm[i / per] as MultiMesh).set_instance_transform(i % per, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
	var b := RigidBody3D.new()
	b.mass = 22.0
	b.collision_layer = 0
	b.collision_mask = 1
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 0.8, 0.2)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position.y = 0.45
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _post_mesh
	if _loose_mat == null:
		_loose_mat = _shader("post", {"share": Vector4(0.9, 0.9, 0.8, 0.8)})
	mi.material_override = _loose_mat
	b.add_child(mi)
	main.add_child(b)
	b.global_transform = Transform3D(xf.basis, at + xf.origin + Vector3.UP * 0.1)
	var v := c.linear_velocity
	b.linear_velocity = v * 1.1 + Vector3.UP * (1.5 + v.length() * 0.10)
	b.angular_velocity = Vector3(v.z, randf_range(-2, 2), -v.x) * 0.5
	_loose.append([b, 9.0])
	c.apply_central_impulse(-v * c.mass * 0.03)
	main.sound.impact(clampf(v.length() * 0.35, 3.0, 9.0), b.global_position)
