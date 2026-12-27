class_name MountainRoad
extends Node3D
## The mountain by the city, part of the same world: Daxbet street goes on past the last houses, climbs through the
## foothills in long bends and joins the film's road, a loop of 1.7 km along a cliff, from which the whole city can be
## seen. Every stone, post and bush stands where it stood in Blender, and the light on them was worked out there for the
## city's own sun, so the hour and the weather are the city's too. What moves is the game's own: the dust of a slide,
## posts that get knocked over, the police and, at five stars, the Apache that comes up from below the edge.

const DIR := "res://models/mountain/"
const AT := Vector3(369.0, 37.0, -2105.0)       ## where Blender's zero stands in the city's world
const GROUND_LAYER := 1 << 19
const FAR := 6500.0
const NL := 32                                  ## stretches of the loop, then of the road up to it, then the city's view
const NS := 14
const CITY := NL + NS
const LANE := 1.9
const ROAM := 58.0                              ## how far from the road up one may stray over the hills
const RADARS := [300.0, 1010.0]
const RADAR_KMH := 90.0
const PUFFS := 44

static var _here: MountainRoad = null


## One road: its middle line, a point every metre
class Way:
	var line := PackedVector3Array()
	var bend := PackedFloat32Array()            ## how tight it turns there (1/m, positive to the left)
	var half := PackedFloat32Array()            ## half the asphalt's width
	var shade := PackedFloat32Array()           ## sun on the road: five places across, every two metres
	var length := 0.0
	var closed := false
	var first := 0                              ## its first stretch and how many there are
	var cells := 1

	func _init(j: Dictionary, round_: bool, f: int, n: int) -> void:
		length = j.len
		closed = round_
		first = f
		cells = n
		for i in range(0, j.line.size(), 3):
			line.append(Vector3(j.line[i], j.line[i + 1], j.line[i + 2]) + AT)
		bend = PackedFloat32Array(j.k)
		half = PackedFloat32Array(j.half)
		shade = PackedFloat32Array(j.shade)

	func on(s: float) -> float:
		return fposmod(s, length) if closed else clampf(s, 0.0, length)

	func _i(s: float) -> int:
		return mini(int(on(s)), line.size() - 1)

	func _next(i: int, k: int) -> int:
		return posmod(i + k, line.size()) if closed else clampi(i + k, 0, line.size() - 1)

	## which way "right" is at a point of the line
	func right_at(i: int) -> Vector3:
		var d := line[_next(i, 1)] - line[_next(i, -1)]
		d.y = 0.0
		return d.normalized().cross(Vector3.UP)

	## s metres along, off metres to the right of the middle
	func at(s: float, off := 0.0) -> Vector3:
		var x := on(s)
		var i := mini(int(x), line.size() - 1)
		var span := length - (line.size() - 1) if closed and i == line.size() - 1 else 1.0
		return line[i].lerp(line[_next(i, 1)], clampf((x - i) / maxf(span, 0.01), 0.0, 1.0)) + right_at(i) * off

	func along(s: float) -> Vector3:
		return (at(s + 1.5) - at(s - 1.5)).normalized()

	func turn(s: float) -> float:
		return bend[mini(_i(s), bend.size() - 1)]

	func wide(s: float) -> float:
		return half[mini(_i(s), half.size() - 1)]

	## x: metres along, y: metres to the right, z: metres away
	func near(p: Vector3, hint := -1) -> Vector3:
		var best := 0
		var bd := INF
		if hint >= 0:
			for k in range(-30, 31, 3):
				var i := _next(hint, k)
				var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
				if d < bd:
					bd = d
					best = i
		if hint < 0 or bd > 2500.0:
			bd = INF
			for i in range(0, line.size(), 8):
				var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
				if d < bd:
					bd = d
					best = i
		var c := best
		for k in range(-8, 9):
			var i := _next(c, k)
			var d := Vector2(p.x - line[i].x, p.z - line[i].z).length_squared()
			if d < bd:
				bd = d
				best = i
		var r := right_at(best)
		var v := p - line[best]
		return Vector3(on(best + v.dot(Vector3.UP.cross(r))), v.dot(r), sqrt(bd))

	## how far along from a to b (round the loop the short way; negative: backwards)
	func gap(a: float, b: float) -> float:
		return wrapf(b - a, -length * 0.5, length * 0.5) if closed else b - a

	## 0 in the shade of the mountain .. 1 in full sun
	func sunlit(s: float, off: float) -> float:
		var i := mini(int(on(s) / 2.0), shade.size() / 5 - 1)
		var x := clampf((off + 4.5) / 2.25, 0.0, 3.999)
		return lerpf(shade[i * 5 + int(x)], shade[i * 5 + int(x) + 1], x - int(x))

	func cell(s: float) -> int:
		return first + mini(int(on(s) / length * cells), cells - 1)


## a place on one of the two roads
class Spot:
	var way: Way
	var s := 0.0
	var off := 0.0
	var d := 0.0

	func _init(w: Way, n: Vector3) -> void:
		way = w
		s = n.x
		off = n.y
		d = n.z

	func at(ahead := 0.0, side := 0.0) -> Vector3:
		return way.at(s + ahead, side)


var main: Node
var loop: Way
var climb: Way                                  ## from the end of Daxbet street (0) up to the loop
var join := 0.0                                 ## where on the loop it comes out
var here: Spot                                  ## the player's place, while they are up here
var _parts: Array = []                          ## [mesh, the stretches it can be seen from]
var _cell := -9
var _posts := PackedFloat32Array()
var _post_mm: Array = []
var _post_down := {}
var _post_grid := {}
var _post_mesh: Mesh
var _loose: Array = []
var _dust: Array = []
var _lost_t := 0.0
var _flip_t := 0.0
var _radar_t := 0.0
var _flee_t := 0.0
var _mirrors: Array[Texture2D] = []
var _mirror_at := PackedVector3Array()
var _mirrored := false
var slide_time := 0.0                           ## seconds of the slide going on, and the longest so far
var best_slide := 0.0


# ---------------------------------------------------------------- building
static func beyond_city(p: Vector3) -> bool:
	return _here != null and p.z < City.Z0 and p.x > -1131.0 and p.x < 1669.0 and not City.north(p.x, p.z)


## how high the ground is under a point north of the city (for people walking and things standing there)
static func ground(x: float, z: float) -> float:
	if _here == null or not is_instance_valid(_here) or not _here.is_inside_tree() or City.north(x, z):
		return City.hy(x, z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 150.0, z), Vector3(x, -120.0, z), GROUND_LAYER)
	var hit := _here.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else City.hy(x, z)


## the sun that reaches a place on or beside the roads up here
static func sunlit(x: float, z: float) -> float:
	if _here == null:
		return 1.0
	var p := _here.place(Vector3(x, 0, z))
	return p.way.sunlit(p.s, p.off) if absf(p.off) < p.way.wide(p.s) + 3.5 else 1.0


func setup(m: Node) -> void:
	main = m
	_here = self
	name = "MountainRoad"
	position = AT
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "road.json"))
	loop = Way.new(j.loop, true, 0, NL)
	climb = Way.new(j.spur, false, NL, NS)
	join = j.join
	_posts = PackedFloat32Array(j.posts)
	_build_land()
	_build_posts()
	_build_walls(j.rocks, j.hulls)
	_build_dust()
	for q: Array in j.get("mirrors", []):
		_mirrors.append(_tex("mirror%d" % _mirrors.size()))
		_mirror_at.append(Vector3(q[0], q[1], q[2]) + AT)
	_see(CITY)


func _tex(n: String) -> Texture2D:
	return load(DIR + n + ".webp") as Texture2D


func _shader(n: String, args: Dictionary, ground_ := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hill_%s.gdshader" % n)
	for k in args:
		m.set_shader_parameter(k, args[k])
	main.city.adopt(m, ground_)                 # it takes the city's sun, sky, air and rain
	return m


func _build_land() -> void:
	var st := _tex("steep")
	var sc := _tex("scree")
	var land := func(n: String, more := {}) -> ShaderMaterial:
		var a := {"col_map": _tex(n), "amb_map": _tex(n + "_amb"), "steep": st, "scree": sc}
		a.merge(more)
		return _shader("land", a)
	var road := func(n: String, w: Way) -> ShaderMaterial:
		return _shader("road", {"ground": _tex(n + "_col"), "light_map": _tex(n + "_light"), "asphalt": _tex("asphalt"),
			"gravel": _tex("gravel"), "ka": roundf(w.length / 1.5) / w.length, "kg": roundf(w.length / 2.4) / w.length}, true)
	var mats := {
		"ledge": road.call("ledge", loop),
		"spur": road.call("spur", climb),
		"cliff": _shader("rock", {"skin": _tex("rock_col"), "relief": _tex("rock_nrm")}),
		"drop": land.call("drop", {"strip": true}),
		"mountain": land.call("mountain"),
		"foot": land.call("foot"),
		"valley": land.call("valley", {"fine": 0.6}),
		"far": land.call("far", {"fine": 0.0}),
		"boulder": _shader("small", {"skin": _tex("boulders")}),
		"plant": _shader("plant", {"leaf": _tex("plants")}),
		"bush": _shader("plant", {"leaf": _tex("plants"), "cut": 0.45}),
	}
	(mats.spur as ShaderMaterial).set_shader_parameter("town", 0.0)
	var root := (load(DIR + "mountain.scn") as PackedScene).instantiate()
	add_child(root)
	var floor_ := StaticBody3D.new()
	floor_.name = "Ground"
	floor_.collision_layer = 1 | GROUND_LAYER
	add_child(floor_)
	for mi: MeshInstance3D in root.get_children():
		if mi.name == &"Post":
			_post_mesh = mi.mesh
			continue
		var kind: String = mi.get_meta("kind")
		if kind == "sign":
			var s: Array = mi.get_meta("share")
			mi.material_override = _shader("post", {"share": Vector4(s[0], s[0], 0.85, 0.9), "square": true})
		else:
			mi.material_override = mats[kind]
		mi.visibility_range_end = {"plant": 110.0, "boulder": 420.0, "bush": 420.0, "sign": 520.0, "cliff": 1500.0}.get(kind, 0.0)
		_parts.append([mi, mi.get_meta("cells")])
		if kind == "ledge" or kind == "spur":
			var cs := CollisionShape3D.new()
			cs.shape = mi.mesh.create_trimesh_shape()
			floor_.add_child(cs)
	# the hills on both sides of the road up
	var raw := FileAccess.get_file_as_bytes(DIR + "hard.dat").to_float32_array()
	var tris := PackedVector3Array()
	tris.resize(raw.size() / 3)
	for i in tris.size():
		tris[i] = Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
	var hills := ConcavePolygonShape3D.new()
	hills.set_faces(tris)
	var c := CollisionShape3D.new()
	c.shape = hills
	floor_.add_child(c)


func _build_posts() -> void:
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
func _build_walls(rocks: Array, hulls: Array) -> void:
	var tris := PackedVector3Array()
	var n := loop.line.size()
	for i in range(0, n, 3):
		var j := (i + 3) % n
		var a := loop.line[i] - AT + loop.right_at(i) * -7.1
		var b := loop.line[j] - AT + loop.right_at(j) * -7.1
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
	for r: Array in rocks:
		var box := BoxShape3D.new()
		box.size = Vector3(r[3], r[4], r[5]) * 0.8
		var c := CollisionShape3D.new()
		c.shape = box
		c.position = Vector3(r[0], r[1], r[2])
		body.add_child(c)
	for h: Array in hulls:
		var pts := PackedVector3Array()
		for i in range(0, h.size(), 3):
			pts.append(Vector3(h[i], h[i + 1], h[i + 2]))
		var hull := ConvexPolygonShape3D.new()
		hull.points = pts
		var c := CollisionShape3D.new()
		c.shape = hull
		body.add_child(c)
	add_child(body)


# ---------------------------------------------------------------- the two roads as one
## the nearest place on either road
func place(p: Vector3, was: Spot = null) -> Spot:
	var a := loop.near(p, int(was.s) if was and was.way == loop else -1)
	var b := climb.near(p, int(was.s) if was and was.way == climb else -1)
	if a.z > loop.wide(a.x) + 0.2 and b.z - climb.wide(b.x) < a.z - loop.wide(a.x):      # (where they meet it is the loop's)
		return Spot.new(climb, b)
	return Spot.new(loop, a)


## metres by road from one place to another, and which way to set off (+1 along the first one's road, -1 back)
func by_road(a: Spot, b: Spot) -> Vector2:
	if a.way == b.way:
		var g := a.way.gap(a.s, b.s)
		return Vector2(absf(g), signf(g))
	var g := a.way.gap(a.s, join if a.way == loop else climb.length)
	return Vector2(absf(g) + absf(b.way.gap(join if b.way == loop else climb.length, b.s)), signf(g))


## the place d metres on along the way from a to b: [way, s, direction]
func toward(a: Spot, b: Spot, d: float) -> Array:
	if a.way == b.way:
		var g := a.way.gap(a.s, b.s)
		return [a.way, a.s + signf(g) * minf(d, absf(g)), signf(g)]
	var g := a.way.gap(a.s, join if a.way == loop else climb.length)
	if d < absf(g):
		return [a.way, a.s + signf(g) * d, signf(g)]
	var start := join if b.way == loop else climb.length
	var h := b.way.gap(start, b.s)
	return [b.way, start + signf(h) * minf(d - absf(g), absf(h)), signf(h)]


## set a car on the road, still, facing along it
func put(c: Car, way: Way, s: float, off: float, back := false) -> void:
	var f := way.along(s) * (-1.0 if back else 1.0)
	c.freeze = false
	c.sleeping = false
	c.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), way.at(s, off) + Vector3.UP * 0.35)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	c.idle()
	if c == main.car and main.sound:
		main.sound._prev_vel = Vector3.ZERO                 # being set down is not a crash


func _see(c: int) -> void:
	if c == _cell:
		return
	_cell = c
	for p in _parts:
		var in_: PackedInt32Array = p[1]
		# (at the last crossing before the gate the first stretch's stones and scrub are there already)
		(p[0] as Node3D).visible = in_.has(c) or c < 0 and (in_.has(CITY) or in_.has(NL)) or c < -1 and (in_.has(9) or in_.has(11) or in_.has(13))


# ---------------------------------------------------------------- every tick
## whether the player is up here now, and all that goes on around them
func physics(dt: float) -> void:
	var c: Car = main.car
	var p: Vector3 = c.global_position if c else main.hero.global_position
	for i in range(_loose.size() - 1, -1, -1):
		var m: Array = _loose[i]
		m[1] -= dt
		if m[1] <= 0.0:
			if is_instance_valid(m[0]):
				m[0].queue_free()
			_loose.remove_at(i)
	var up := p.z < City.Z0 + (1.0 if here else -1.0) and beyond_city(Vector3(p.x, p.y, minf(p.z, City.Z0 - 1.0)))
	if up != (main.mountain != null):
		main.mountain = self if up else null
		if not up:
			here = null
			slide_time = 0.0
		main.on_hills(up)
	if c:
		c.drift_k = 1.0 if up else 0.0
	if not up:
		_see(-2 if p.z < City.Z0 - 1.0 and p.x < 40.0 else -1 if p.z < City.Z0 + 330.0 else CITY)
		return
	here = place(p, here)
	_see(here.way.cell(here.s))
	_radar_t = maxf(_radar_t - dt, 0.0)
	if c:
		_knock(c)
		_radar(c)
		# a slide: how long the car has been going sideways, held by throttle and steering
		var v := c.linear_velocity
		var side := absf(v.dot(c.global_basis.x))
		if v.length() > 7.0 and side > 3.0 and c.ground_contact_ratio > 0.4:
			slide_time += dt
			# held on the throttle the slide follows the bend, as a practised driver's would; wheel and brakes still rule it
			if c._hold > 0.2:
				var go := v.normalized()
				var way := signf(go.dot(here.way.along(here.s)) + 0.001)
				var turn := asin(clampf(go.cross(here.way.along(here.s + v.length() * 0.45 * way) * way).y, -1.0, 1.0)) * 2.2
				turn += clampf(here.off * way, -3.0, 3.0) * 0.10
				var push := clampf((turn - c._course_rate) * v.length(), -5.0, 5.0) * c._hold
				c.apply_central_force(Vector3(go.z, 0.0, -go.x) * push * c.mass)
			best_slide = maxf(best_slide, slide_time)
		else:
			if slide_time > 1.4 and main.police.stars == 0:
				main.show_msg("Drift: %.1f soniya" % slide_time + (" — rekord!" if slide_time >= best_slide else ""), 2.5)
			slide_time = 0.0
		if c.global_basis.y.y < 0.2 and v.length() < 2.0:
			_flip_t += dt
			if _flip_t > 2.5:
				_flip_t = 0.0
				put(c, here.way, here.s, clampf(here.off, -3.0, 3.0))
		else:
			_flip_t = 0.0
	# over the edge, or too far out over the hills
	var on_hills := climb.near(p, int(here.s) if here.way == climb else -1).z < ROAM
	if not on_hills and (p.y < here.at().y - 3.0 or here.d > 14.0) or p.y < AT.y - 170.0:
		_lost_t += dt
		if _lost_t > 2.2:
			_back_on_road()
	else:
		_lost_t = 0.0
	if main.police.stars > 0:
		_flee(dt, c)


func _back_on_road() -> void:
	_lost_t = 0.0
	var fell: bool = here.way == loop
	if main.car:
		var c: Car = main.car
		put(c, here.way, here.s, 0.0)
		if fell:
			c.hit(6.5)
	else:
		main.hero.global_position = here.at() + Vector3.UP * 0.2
		main.hero.velocity = Vector3.ZERO
		main.hero.reset_physics_interpolation()
	main.show_msg("Jarlikka uchib ketdingiz — yo‘lga qaytarildingiz" if fell else "Yo‘ldan uzoqlashib ketdingiz — yo‘lga qaytarildingiz", 3.5)


## the posts at the edge: struck by a car one breaks off and flies
func _knock(c: Car) -> void:
	if c.linear_velocity.length() < 2.0:
		return
	var o := c.global_position - AT
	var inv := c.global_transform.affine_inverse()
	for kx in range(-1, 2):
		for kz in range(-1, 2):
			for i: int in _post_grid.get(Vector2i(floori(o.x / 4.0) + kx, floori(o.z / 4.0) + kz), PackedInt32Array()):
				if _post_down.has(i):
					continue
				var xf := _post_xf(i)
				var l: Vector3 = inv * (AT + xf.origin)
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
	b.global_transform = Transform3D(xf.basis, AT + xf.origin + Vector3.UP * 0.1)
	var v := c.linear_velocity
	b.linear_velocity = v * 1.1 + Vector3.UP * (1.5 + v.length() * 0.10)
	b.angular_velocity = Vector3(v.z, randf_range(-2, 2), -v.x) * 0.5
	_loose.append([b, 9.0])
	c.apply_central_impulse(-v * c.mass * 0.03)
	main.sound.impact(clampf(v.length() * 0.35, 3.0, 9.0), b.global_position)

var _loose_mat: ShaderMaterial


## the speed cameras: too fast past one and the police know
func _radar(c: Car) -> void:
	if _radar_t > 0.0 or here.way != loop or c.speed_kmh() < RADAR_KMH:
		return
	for r in RADARS:
		if absf(loop.gap(here.s, r)) < 4.0:
			_radar_t = 10.0
			main.police.add_star()
			main.show_msg("Radar: %d km/soat, chegara %d. Yulduz qo‘shildi!" % [int(c.speed_kmh()), int(RADAR_KMH)], 3.5)
			return


## on the run up here the search gets bigger the longer it goes on
func _flee(dt: float, c: Car) -> void:
	if c and c.linear_velocity.length() > 9.0 and main.police._unseen < 1.0:
		_flee_t += dt
		if _flee_t > 20.0:
			_flee_t = 0.0
			if main.police.stars < 5:
				main.police.add_star()
	else:
		_flee_t = maxf(_flee_t - dt * 0.3, 0.0)


## every drawn frame: the dust, and what the car's paint mirrors up here
func draw(dt: float) -> void:
	var up: bool = here != null
	if up or _dust_on:
		_tick_dust(dt, main.car if up else null)
	if _mirrors.is_empty():
		return
	if not up:
		if _mirrored:
			_mirrored = false
			CarGloss.set_place()
		return
	_mirrored = true
	var p: Vector3 = main.cam.global_position
	var a := 0
	var b := 0
	var da := INF
	var db := INF
	for i in _mirror_at.size():
		var d := _mirror_at[i].distance_to(p)
		if d < da:
			b = a
			db = da
			a = i
			da = d
		elif d < db:
			b = i
			db = d
	CarGloss.set_place(_mirrors[a], _mirrors[b], maxf(da / maxf(da + db, 0.1), 0.001))

var _dust_on := false


# ---------------------------------------------------------------- dust
func _build_dust() -> void:
	var tex := load(DIR + "dust.webp") as Texture2D
	var q := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = PUFFS
	for i in PUFFS:
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Dust"
	mi.multimesh = mm
	mi.material_override = _shader("dust", {"puff": tex})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.custom_aabb = AABB(Vector3(-600, -100, -400), Vector3(1200, 200, 1700))
	mi.sorting_offset = 5.0
	add_child(mi)
	_dust = [mm, [], 0, 0.0]


## the tyres throw up the road's sand: more when they slide, more on the gravel, and it hangs in the air
func _tick_dust(dt: float, c: Car) -> void:
	var mm: MultiMesh = _dust[0]
	var live: Array = _dust[1]
	if live.is_empty():
		for i in PUFFS:
			live.append({"t": 9.0, "life": 1.0, "p": Vector3.ZERO, "v": Vector3.ZERO, "r": 1.0, "s": 0.0, "a": 0.0, "k": 0.0})
	if c and c.ground_contact_ratio > 0.2:
		var v := c.linear_velocity
		var speed := v.length()
		var side := absf(v.dot(c.global_basis.x))
		var loose := smoothstep(-0.3, 0.7, absf(here.off) - here.way.wide(here.s))
		var rate := clampf(side * 0.12 - 0.2, 0.0, 1.0) * lerpf(0.75, 1.0, loose) + loose * smoothstep(5.0, 18.0, speed) * 0.6
		if c.handbraking and speed > 6.0:
			rate = maxf(rate, 0.6)
		_dust[3] += rate * dt * 48.0
		while _dust[3] >= 1.0:
			_dust[3] -= 1.0
			var i: int = _dust[2]
			_dust[2] = (i + 1) % PUFFS
			var d: Dictionary = live[i]
			var sd := 1.0 if randf() < 0.5 else -1.0
			d.p = c.get_global_transform_interpolated() * Vector3(sd * (c.half_width - 0.15), 0.12, -c.wheelbase * 0.5 - 0.25) - AT
			d.v = v * randf_range(0.18, 0.42) + Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.5), randf_range(-0.8, 0.8))
			d.t = 0.0
			d.life = randf_range(1.6, 2.9)
			d.r = randf() * TAU
			d.s = randf_range(0.5, 0.8)
			d.a = clampf(rate, 0.3, 1.0) * randf_range(0.34, 0.5)
			d.k = here.way.sunlit(here.s, here.off)
	_dust_on = false
	for i in PUFFS:
		var d: Dictionary = live[i]
		if d.t >= d.life:
			if d.t < 90.0:
				d.t = 99.0
				mm.set_instance_color(i, Color(0, 0, 0, 0))
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
			continue
		_dust_on = true
		d.t += dt
		var u: float = d.t / d.life
		d.v = d.v.lerp(Vector3(0.5, 0.25, 0.2), 1.0 - exp(-1.9 * dt))
		d.p += d.v * dt
		var size: float = d.s + 3.4 * (1.0 - exp(-u * 2.2))
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), d.p + Vector3.UP * size * 0.36))
		mm.set_instance_color(i, Color(1, 1, 1, d.a * smoothstep(0.0, 0.08, u) * pow(1.0 - u, 1.3)))
		mm.set_instance_custom_data(i, Color(d.r, d.k, float(i % 4), u))


# ---------------------------------------------------------------- the police up here
## a police car comes up from behind (or down the road from ahead) where the player cannot see it appear
func police_spawn(po: Police) -> void:
	var p := place(po._player_pos())
	var c: Car = main.car
	var way := 1.0
	if c and c.linear_velocity.length() > 3.0:
		way = signf(c.linear_velocity.dot(p.way.along(p.s)))
	var back := randf_range(75.0, 120.0)
	var w := p.way
	var s := p.s - way * back
	if w == climb and s > climb.length:                     # (coming down from the loop)
		s = join + (s - climb.length)
		w = loop
		way = -1.0
	elif w == climb and s < 6.0:
		s = 6.0 if p.s > 60.0 else p.s + back
		if p.s <= 60.0:
			way = -1.0
	po.spawn_unit_at(w.at(s, LANE * way) + Vector3.UP * 0.4, w.along(s) * way, 16.0)


## round the bends after the player: aim a little ahead along the road, and brake for what the bend allows
func police_drive(po: Police, u: Dictionary, dt: float) -> bool:
	var c: Car = u.car
	var me := place(c.global_position)
	if c.global_position.y < me.at().y - 5.0 and me.way == loop:
		u.prog_t = 99.0                                     # over the edge: that one is out of it
		c.drive(dt, 0.0, 0.0, false)
		return true
	var goal := here if here else Spot.new(climb, Vector3.ZERO)      # (they have gone back to town: down after them)
	var g := by_road(me, goal)
	if g.x < 13.0:
		return false                                        # close by it drives as it does in the city
	var speed := c.linear_velocity.length()
	var a := toward(me, goal, 7.0 + speed * 0.55)
	var aim: Vector3 = (a[0] as Way).at(a[1], clampf(goal.off, -2.4, 2.4) if g.x < 40.0 else LANE * float(a[2]))
	var l: Vector3 = c.global_transform.affine_inverse() * aim
	var ang := atan2(l.x, l.z)
	var top := 60.0
	for k in 7:
		var d := k * 7.0
		var q := toward(me, goal, d)
		top = minf(top, sqrt(6.4 / maxf(absf((q[0] as Way).turn(q[1])), 0.0012) + 2.0 * 6.0 * d))
	if me.way != goal.way:                                  # the turn at the junction is taken slowly
		top = minf(top, sqrt(36.0 + 2.0 * 6.0 * maxf(absf(me.way.gap(me.s, join if me.way == loop else climb.length)) - 8.0, 0.0)))
	var th := clampf((top - speed) * 0.5, -1.0, 1.0)
	if u.reverse > 0.0:
		u.reverse -= dt
		c.drive(dt, -1.0, -clampf(ang * 1.8, -1.0, 1.0), false)
		return true
	if th > 0.3 and speed < 1.0:
		u.stuck += dt
		if u.stuck > 1.6:
			u.stuck = 0.0
			u.reverse = 1.4
	else:
		u.stuck = maxf(u.stuck - dt, 0.0)
	c.drive(dt, th, clampf(ang * 2.0, -1.0, 1.0), false)
	return true


## where the Apache comes from: out of the depth beside the road, a little way ahead
func heli_from(p: Vector3) -> Vector3:
	var w := place(p, here)
	var c: Car = main.car
	var way := signf(c.linear_velocity.dot(w.way.along(w.s))) if c and c.linear_velocity.length() > 3.0 else 1.0
	if w.way == climb:
		return w.at(way * 60.0, 120.0) + Vector3.UP * 30.0
	return w.at(way * 45.0, 34.0) + Vector3.DOWN * 46.0


## and where it keeps itself: over the drop, level with the road, the way it flew in the film
func heli_goal(p: Vector3) -> Vector3:
	var w := place(p, here)
	var c: Car = main.car
	var f := w.way.along(w.s)
	var v := c.linear_velocity.dot(f) if c else 0.0
	var way := signf(v) if absf(v) > 2.0 else (signf(c.global_basis.z.dot(f)) if c else 1.0)
	var g := w.at(way * 40.0 + clampf(v * 0.8, -20.0, 20.0), 20.0)
	return g + Vector3.UP * (7.5 if w.way == loop else 24.0)
