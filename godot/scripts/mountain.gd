class_name MountainRoad
extends Node3D
## The film's mountain road, to be driven: a closed loop of 1.7 km along a cliff at sunset. Every stone, post and bush
## stands where it stood in Blender, and the light on them was worked out there beforehand (tools/mountain), so the
## notebook only has to show it. What moves is the game's own: the car and its long shadow, the dust of a slide, posts
## that get knocked over, the police and, at five stars, the Apache that comes up from below the edge.

const DIR := "res://models/mountain/"
const AT := Vector3(8000.0, 0.0, 0.0)          ## far from the city, in the same world
const EDGE := 6000.0                            ## east of this everything belongs to the mountain
const FAR := 7000.0
const GROUND_LAYER := 1 << 19
const FILES := ["mountain.scn", "ledge_col.webp", "ledge_light.webp", "asphalt.webp", "gravel.webp", "sky.webp", "rock_col.webp",
	"rock_nrm.webp", "steep.webp", "scree.webp", "drop.webp", "mountain.webp", "valley.webp", "far.webp", "plants.webp",
	"boulders.webp"]
const CELLS := 32
const LANE := 1.9
const RADARS := [300.0, 1010.0]
const RADAR_KMH := 90.0
const SUN_POWER := 2.1
const EXPOSURE_SUN := 1.682                     ## the film's +0.75 stops; its contrast and colours come in shaders/sharpen
const EXPOSURE_SHADE := 3.3
const MIRRORS := 8                              ## places along the road whose surroundings the paint can mirror

static var _here: MountainRoad = null
var main: Node
var line := PackedVector3Array()                ## the centre line, a point every metre (in the zone's own place)
var bend := PackedFloat32Array()                ## how tight it turns there (1/m, positive to the left)
var length := 0.0
var to_sun := Vector3.UP
var env: Environment
var sun: DirectionalLight3D
var _shade := PackedFloat32Array()              ## sun on the road: five places across, every two metres
var _parts: Array = []                          ## [mesh, the stretches it can be seen from]
var _cell := -1
var _road_mat: ShaderMaterial
var _posts := PackedFloat32Array()
var _post_mm: Array = []
var _post_down := {}
var _post_mesh: Mesh
var _loose: Array = []
var _hint := 0
var _sun_k := 1.0
var _eye := 1.0                                 ## how much sun the eye is used to: in the shade it opens up, as eyes do
var _dust: Array = []
var _fall_t := 0.0
var _flip_t := 0.0
var _busy := false
var _radar_t := 0.0
var _flee_t := 0.0
var _city_state := {}
var loaner: Car = null                          ## the Tracker waiting here for a player who came on foot
var _mirrors: Array[Texture2D] = []
var slide_time := 0.0                           ## seconds of the slide going on, and the longest so far
var best_slide := 0.0


# ---------------------------------------------------------------- building
static func paths() -> PackedStringArray:
	var o := PackedStringArray()
	for f in FILES:
		o.append(DIR + f)
	for i in MIRRORS:
		o.append(DIR + "mirror%d.webp" % i)
	return o


## how high the ground is under a point of the mountain (for people walking and things standing there)
static func ground(p: Vector3) -> float:
	if _here == null or not is_instance_valid(_here) or not _here.is_inside_tree():
		return 0.0
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 4.0, p.z), Vector3(p.x, p.y - 40.0, p.z), GROUND_LAYER)
	var hit := _here.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else _here.at(_here.near(p).x).y


func setup(m: Node) -> void:
	main = m
	_here = self
	name = "MountainRoad"
	position = AT
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "road.json"))
	length = j.len
	to_sun = Vector3(j.sun[0], j.sun[1], j.sun[2])
	for i in range(0, j.line.size(), 3):
		line.append(Vector3(j.line[i], j.line[i + 1], j.line[i + 2]))
	bend = PackedFloat32Array(j.k)
	_shade = PackedFloat32Array(j.shade)
	_posts = PackedFloat32Array(j.posts)
	_build_land()
	_build_posts()
	_build_walls(j.get("rocks", []))
	_build_light()
	_build_dust()
	for i in MIRRORS:
		_mirrors.append(_tex("mirror%d" % i))


func _tex(n: String) -> Texture2D:
	return load(DIR + n + ".webp") as Texture2D


func _shader(n: String, args: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mtn_%s.gdshader" % n)
	m.set_shader_parameter("to_sun", to_sun)
	for k in args:
		m.set_shader_parameter(k, args[k])
	return m


func _build_land() -> void:
	var st := _tex("steep")
	var sc := _tex("scree")
	_road_mat = _shader("road", {"ground": _tex("ledge_col"), "light_map": _tex("ledge_light"), "asphalt": _tex("asphalt"),
		"gravel": _tex("gravel"), "sky": _tex("sky"), "ka": roundf(length / 1.5) / length, "kg": roundf(length / 2.4) / length})
	var mats := {
		"ledge": _road_mat,
		"cliff": _shader("rock", {"skin": _tex("rock_col"), "relief": _tex("rock_nrm")}),
		"drop": _shader("land", {"lit_map": _tex("drop"), "steep": st, "scree": sc, "strip": true}),
		"mountain": _shader("land", {"lit_map": _tex("mountain"), "steep": st, "scree": sc}),
		"valley": _shader("land", {"lit_map": _tex("valley"), "steep": st, "scree": sc, "reach": 5200.0, "fine": 0.6}),
		"far": _shader("land", {"lit_map": _tex("far"), "steep": st, "scree": sc, "reach": 2600.0, "fine": 0.0}),
		"boulder": _shader("small", {"skin": _tex("boulders")}),
		"plant": _shader("plant", {"leaf": _tex("plants")}),
		"bush": _shader("plant", {"leaf": _tex("plants"), "cut": 0.45}),
	}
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
		if kind == "plant":
			mi.visibility_range_end = 110.0
		_parts.append([mi, mi.get_meta("cells")])
		if kind == "ledge":
			var cs := CollisionShape3D.new()
			cs.shape = mi.mesh.create_trimesh_shape()
			floor_.add_child(cs)


func _build_posts() -> void:
	var mat := _shader("post", {"many": true})
	var n := _posts.size() / 10
	var per := ceili(n / 16.0)
	for k in 16:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = _post_mesh
		mm.instance_count = mini(per, n - k * per)
		for i in mm.instance_count:
			mm.set_instance_transform(i, _post_xf(k * per + i))
			var q := (k * per + i) * 10
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(_posts[q + 4], _posts[q + 5], _posts[q + 6], _posts[q + 7]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_post_mm.append(mm)


func _post_xf(i: int) -> Transform3D:
	var q := i * 10
	return Transform3D(Basis(Vector3.UP, _posts[q + 3]), Vector3(_posts[q], _posts[q + 1], _posts[q + 2]))


## what a car can hit besides the road: the rock on the inside, and the bigger stones
func _build_walls(rocks: Array) -> void:
	var tris := PackedVector3Array()
	var n := line.size()
	for i in range(0, n, 3):
		var j := (i + 3) % n
		var a := line[i] + right_at(i) * -7.1
		var b := line[j] + right_at(j) * -7.1
		for t in [[a, b, 0.0, 5.0]]:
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
	add_child(body)


func _build_light() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = _shader("sky", {"pic": _tex("sky"), "screen": RenderingServer.get_current_rendering_method() == "gl_compatibility"})
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXPOSURE_SUN
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.755, 0.42).linear_to_srgb()
	sun.light_energy = SUN_POWER
	sun.light_angular_distance = 0.6
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = false
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.UP)


# ---------------------------------------------------------------- the road
## which way "right" (towards the drop) is at a point of the line
func right_at(i: int) -> Vector3:
	var n := line.size()
	var d := line[(i + 1) % n] - line[(i - 1 + n) % n]
	d.y = 0.0
	return d.normalized().cross(Vector3.UP)


## a place on the road, in the world: s metres along, off metres to the right of the middle
func at(s: float, off := 0.0) -> Vector3:
	var n := line.size()
	var x := fposmod(s, length)
	var i := mini(int(x), n - 1)
	var span := length - (n - 1) if i == n - 1 else 1.0
	var p := line[i].lerp(line[(i + 1) % n], clampf((x - i) / span, 0.0, 1.0))
	return AT + p + right_at(i) * off


func along(s: float) -> Vector3:
	var d := at(s + 1.5) - at(s - 1.5)
	return d.normalized()


## where on the road a point of the world is: x = metres along, y = metres to the right
func near(p: Vector3, hint := -1) -> Vector2:
	var q := p - AT
	var n := line.size()
	var best := 0
	var bd := INF
	if hint >= 0:
		for k in range(-30, 31, 3):
			var i := (hint + k + n) % n
			var d := Vector2(q.x - line[i].x, q.z - line[i].z).length_squared()
			if d < bd:
				bd = d
				best = i
	if hint < 0 or bd > 3600.0:
		bd = INF
		for i in range(0, n, 8):
			var d := Vector2(q.x - line[i].x, q.z - line[i].z).length_squared()
			if d < bd:
				bd = d
				best = i
	var c := best
	for k in range(-8, 9):
		var i := (c + k + n) % n
		var d := Vector2(q.x - line[i].x, q.z - line[i].z).length_squared()
		if d < bd:
			bd = d
			best = i
	var r := right_at(best)
	var f := Vector3.UP.cross(r)
	var v := q - line[best]
	return Vector2(fposmod(best + v.dot(f), length), v.dot(r))


## how far along the road from a to b, the short way round (negative: backwards)
func gap(a: float, b: float) -> float:
	return wrapf(b - a, -length * 0.5, length * 0.5)


## 0 in the shade of the mountain .. 1 in full sun
func sunlit(s: float, off: float) -> float:
	var rows := _shade.size() / 5
	var i := int(fposmod(s, length) / 2.0) % rows
	var x := clampf((off + 4.5) / 2.25, 0.0, 3.999)
	return lerpf(_shade[i * 5 + int(x)], _shade[i * 5 + int(x) + 1], x - int(x))


# ---------------------------------------------------------------- coming and going
func enter(on_foot: bool) -> void:
	main.police.reset()
	for k in ["city", "traffic", "buses", "ring_traffic", "mtn_traffic", "dealer", "interiors", "missions", "crash_gate", "weather", "sun"]:
		var n = main.get(k)
		if n is Node3D or n is CanvasLayer:
			_city_state[k] = n.visible
			n.visible = false
	for c in main.cars:
		if c != main.car:
			c.visible = false
	_city_state["time"] = main.time_mode
	_city_state["far"] = main.cam.far
	main.daynight.set_mode(1)
	Car.grip_k = 1.0
	CarGloss.set_weather(0.0, 0.0)
	CarGloss.set_light(1.0)
	main.cam.environment = env
	main.cam.far = FAR
	var c: Car = main.car
	_city_state["home"] = c.global_transform if c else Transform3D(Basis(), main.hero.global_position)
	if on_foot or c == null:
		_city_state["home"] = Transform3D(Basis(), main.hero.global_position)
		loaner = Car.create(Car.TRACKER_ID)
		loaner.process_mode = Node.PROCESS_MODE_PAUSABLE
		main.add_child(loaner)
		main.cars.append(loaner)
		put(loaner, 14.0, LANE)
		main._seat_in(loaner)
	else:
		put(c, 14.0, LANE)
	_hint = 14
	_see(14.0)
	main._car_cam_yaw = main.car.global_rotation.y
	main.cam.global_position = main.car.global_position - along(14.0) * 6.0 + Vector3.UP * 2.0
	main.car.drift_k = 1.0


## everything back as it was in the city
func leave() -> void:
	main.police.reset()
	for m in _loose:
		if is_instance_valid(m[0]):
			m[0].queue_free()
	var c: Car = main.car
	if c:
		c.drift_k = 0.0
	if loaner and is_instance_valid(loaner):
		if main.car == loaner:
			main.car = null
			main._stand_up()
		main.cars.erase(loaner)
		loaner.queue_free()
	elif c:
		c.global_transform = _city_state.home
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
		main.sound._prev_vel = Vector3.ZERO
	if main.car == null:
		main.hero.global_position = (_city_state.home as Transform3D).origin + Vector3.UP * 0.1
		main.hero.velocity = Vector3.ZERO
		main.hero.reset_physics_interpolation()
	for k in _city_state:
		if k in ["time", "far", "home"]:
			continue
		var n = main.get(k)
		if n:
			n.visible = _city_state[k]
	for o in main.cars:
		o.visible = true
	main.cam.environment = null
	CarGloss.set_place()
	main.cam.far = _city_state.far
	main.daynight.set_mode(_city_state.time)
	queue_free()


## set a car on the road, still, facing along it
func put(c: Car, s: float, off: float, back := false) -> void:
	var f := along(s) * (-1.0 if back else 1.0)
	c.freeze = false
	c.sleeping = false
	c.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), at(s, off) + Vector3.UP * 0.35)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	c.idle()
	if c == main.car and main.sound:
		main.sound._prev_vel = Vector3.ZERO                 # being set down is not a crash


func _see(s: float) -> void:
	var c := int(fposmod(s, length) / length * CELLS) % CELLS
	if c == _cell:
		return
	_cell = c
	for p in _parts:
		(p[0] as Node3D).visible = (p[1] as PackedInt32Array).has(c)


# ---------------------------------------------------------------- every tick
func physics(dt: float) -> void:
	var c: Car = main.car
	var p: Vector3 = c.global_position if c else main.hero.global_position
	var w := near(p, _hint)
	_hint = int(w.x)
	_see(w.x)
	_radar_t = maxf(_radar_t - dt, 0.0)
	if c:
		if absf(w.y) < 9.0:
			_knock(c, w)
		_radar(c, w)
		# a slide: how long the car has been going sideways, held by throttle and steering
		var v := c.linear_velocity
		var side := absf(v.dot(c.global_basis.x))
		if v.length() > 7.0 and side > 3.0 and c.ground_contact_ratio > 0.4:
			slide_time += dt
			# held on the throttle the slide follows the bend, as a practised driver's would; wheel and brakes still rule it
			if c._hold > 0.2:
				var go := v.normalized()
				var turn := asin(clampf(go.cross(along(w.x + v.length() * 0.45) * signf(go.dot(along(w.x)) + 0.001)).y, -1.0, 1.0)) * 2.2
				turn += clampf(w.y * signf(go.dot(along(w.x))), -3.0, 3.0) * 0.10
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
				put(c, w.x, clampf(w.y, -3.0, 3.0))
		else:
			_flip_t = 0.0
	# over the edge
	var road_y := at(w.x).y
	if p.y < road_y - 3.0:
		_fall_t += dt
		if _fall_t > 2.2 and not _busy:
			_back_on_road(w.x)
	else:
		_fall_t = 0.0
	if main.police.stars > 0:
		_flee(dt, c)
	for i in range(_loose.size() - 1, -1, -1):
		var m: Array = _loose[i]
		m[1] -= dt
		if m[1] <= 0.0:
			m[0].queue_free()
			_loose.remove_at(i)


func _back_on_road(s: float) -> void:
	_busy = true
	_fall_t = 0.0
	if main.car:
		var c: Car = main.car
		put(c, s, 0.0)
		c.hit(6.5)
	else:
		main.hero.global_position = at(s, 0.0) + Vector3.UP * 0.2
		main.hero.velocity = Vector3.ZERO
		main.hero.reset_physics_interpolation()
	main.show_msg("Jarlikka uchib ketdingiz — yo‘lga qaytarildingiz", 3.5)
	_busy = false


## the posts at the edge: struck by a car one breaks off and flies
func _knock(c: Car, w: Vector2) -> void:
	if c.linear_velocity.length() < 2.0:
		return
	var n := _posts.size() / 10
	var k := int(roundf((w.x - 1.0) / 2.6))
	for d in range(-2, 3):
		var i := posmod(k + d, n)
		if _post_down.has(i):
			continue
		var xf := _post_xf(i)
		var l: Vector3 = c.global_transform.affine_inverse() * (AT + xf.origin)
		if absf(l.x) > c.half_width + 0.12 or absf(l.z) > c.length * 0.5 + 0.15 or absf(l.y) > 1.6:
			continue
		_post_down[i] = true
		var per: int = ceili(n / 16.0)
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
		var q := i * 10
		mi.material_override = _shader("post", {"share": Vector4(_posts[q + 5], _posts[q + 5], 0.8, 0.8)})
		b.add_child(mi)
		main.add_child(b)
		b.global_transform = Transform3D(xf.basis, AT + xf.origin + Vector3.UP * 0.1)
		var v := c.linear_velocity
		b.linear_velocity = v * 1.1 + Vector3.UP * (1.5 + v.length() * 0.10)
		b.angular_velocity = Vector3(v.z, randf_range(-2, 2), -v.x) * 0.5
		_loose.append([b, 9.0])
		c.apply_central_impulse(-v * c.mass * 0.03)
		main.sound.impact(clampf(v.length() * 0.35, 3.0, 9.0), b.global_position)


## the speed cameras: too fast past one and the police know
func _radar(c: Car, w: Vector2) -> void:
	if _radar_t > 0.0 or c.speed_kmh() < RADAR_KMH:
		return
	for r in RADARS:
		if absf(gap(w.x, r)) < 4.0:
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


## the film's grade and the sun's glare in the game's last picture pass
func grade(mat: ShaderMaterial, on: bool) -> void:
	mat.set_shader_parameter("film", on)
	if not on:
		return
	var c: Camera3D = main.cam
	var far_ := c.global_position + Vector3(0.46859, 0.06171, -0.88127) * 1000.0
	if c.is_position_behind(far_):
		mat.set_shader_parameter("sun_up", 0.0)
		return
	var size := c.get_viewport().get_visible_rect().size
	var at_ := c.unproject_position(far_) / size
	var out_ := maxf(maxf(-at_.x, at_.x - 1.0), maxf(-at_.y, at_.y - 1.0))
	mat.set_shader_parameter("sun_at", at_)
	mat.set_shader_parameter("sun_up", clampf(1.0 - out_ * 20.0, 0.0, 1.0))


func draw(dt: float) -> void:
	var c: Car = main.car
	var p: Vector3 = c.get_global_transform_interpolated().origin if c else main.hero.global_position
	var w := near(p, _hint)
	_sun_k = lerpf(_sun_k, sunlit(w.x, w.y), 1.0 - exp(-8.0 * dt))
	sun.light_energy = SUN_POWER * _sun_k
	var bright := 0.0
	for k in 5:
		bright += sunlit(w.x + k * 14.0 - 14.0, 0.0) * 0.2
	_eye = lerpf(_eye, bright, 1.0 - exp(-0.9 * dt))
	env.tonemap_exposure = lerpf(EXPOSURE_SHADE, EXPOSURE_SUN, smoothstep(0.0, 0.7, _eye))
	# lamps on, as anyone would up here at this hour; in the shade they show on the road
	var lamps := lerpf(0.55, 0.25, _eye)
	if absf(lamps - Car.night_k) > 0.02:
		Car.night_k = lamps
		for hm in Car.head_mats:
			(hm as StandardMaterial3D).emission_energy_multiplier = lamps * 5.0
	_road_mat.set_shader_parameter("lamps", lerpf(0.30, 0.10, _eye))
	env.ambient_light_energy = lerpf(0.75, 1.0, _sun_k)
	_shadows(c)
	_tick_dust(dt, c, w)
	CarGloss.set_viewer(Vector3(0, -1000, 0) if c else main.hero.global_position, true)
	var x := fposmod(w.x, length) / length * MIRRORS
	var i := int(x) % MIRRORS
	CarGloss.set_place(_mirrors[i], _mirrors[(i + 1) % MIRRORS], maxf(x - int(x), 0.001))


## the cars whose shadows the road has to show: the player's and the nearest others
func _shadows(c: Car) -> void:
	var list: Array = []
	if c:
		list.append(c)
	var eye: Vector3 = main.cam.global_position
	var rest: Array = []
	for u in main.police.units:
		rest.append(u.car)
	if loaner and is_instance_valid(loaner) and loaner != c:
		rest.append(loaner)
	rest.sort_custom(func(a, b): return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	for r in rest:
		if list.size() < (4 if main.quality >= 2 else 3) and r.global_position.distance_to(eye) < 90.0:
			list.append(r)
	var inv: Array = []
	var box: Array = []
	for r: Car in list:
		inv.append(Projection(r.get_global_transform_interpolated().affine_inverse()))
		box.append(Vector4(r.half_width * 0.97, r.length * 0.49, _height(r), 0.17))
	var n := inv.size()
	while inv.size() < 4:
		inv.append(Projection())
		box.append(Vector4.ZERO)
	_road_mat.set_shader_parameter("cars", n)
	_road_mat.set_shader_parameter("car_in", inv)
	_road_mat.set_shader_parameter("car_box", box)


func _height(c: Car) -> float:
	if not c.has_meta("tall"):
		var top := 0.0
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh and m.is_visible_in_tree():
				var b: AABB = (c.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
				if b.size.y < 3.5:
					top = maxf(top, b.end.y)
		c.set_meta("tall", clampf(top, 1.1, 2.6))
	return c.get_meta("tall")


# ---------------------------------------------------------------- dust
const PUFFS := 44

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
	mi.custom_aabb = AABB(Vector3(-600, -100, -800), Vector3(1200, 200, 1200))
	mi.sorting_offset = 5.0
	add_child(mi)
	_dust = [mm, [], 0, 0.0]


## the tyres throw up the road's sand: more when they slide, more on the gravel, and it hangs in the low sun
func _tick_dust(dt: float, c: Car, w: Vector2) -> void:
	var mm: MultiMesh = _dust[0]
	var live: Array = _dust[1]
	if live.is_empty():
		for i in PUFFS:
			live.append({"t": 9.0, "life": 1.0, "p": Vector3.ZERO, "v": Vector3.ZERO, "r": 1.0, "s": 0.0, "a": 0.0, "k": 0.0})
	if c and c.ground_contact_ratio > 0.2:
		var v := c.linear_velocity
		var speed := v.length()
		var side := absf(v.dot(c.global_basis.x))
		var loose := smoothstep(3.6, 4.6, absf(w.y))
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
			d.k = sunlit(w.x, w.y)
	for i in PUFFS:
		var d: Dictionary = live[i]
		if d.t >= d.life:
			if d.t < 90.0:
				d.t = 99.0
				mm.set_instance_color(i, Color(0, 0, 0, 0))
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
			continue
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
	var p := near(po._player_pos())
	var c: Car = main.car
	var way := 1.0
	if c and c.linear_velocity.length() > 3.0:
		way = signf(c.linear_velocity.dot(along(p.x)))
	var s := p.x - way * randf_range(75.0, 120.0)
	var f := along(s) * way
	po.spawn_unit_at(at(s, LANE * way) + Vector3.UP * 0.4, f, 16.0)


## round the bends after the player: aim a little ahead along the road, and brake for what the bend allows
func police_drive(po: Police, u: Dictionary, dt: float) -> bool:
	var c: Car = u.car
	var here := near(c.global_position)
	if c.global_position.y < at(here.x).y - 5.0:
		u.prog_t = 99.0                                     # over the edge: that one is out of it
		c.drive(dt, 0.0, 0.0, false)
		return true
	var goal := near(po._player_pos(), _hint)
	var g := gap(here.x, goal.x)
	if absf(g) < 13.0:
		return false                                        # close by it drives as it does in the city
	var way := signf(g)
	var speed := c.linear_velocity.length()
	var aim := at(here.x + way * (7.0 + speed * 0.55), clampf(goal.y, -2.4, 2.4) if absf(g) < 40.0 else LANE * way)
	var l: Vector3 = c.global_transform.affine_inverse() * aim
	var ang := atan2(l.x, l.z)
	var top := 60.0
	for k in 7:
		var d := k * 7.0
		var b := absf(bend[int(fposmod(here.x + way * d, length)) % bend.size()])
		top = minf(top, sqrt(6.4 / maxf(b, 0.0012) + 2.0 * 6.0 * d))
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
	var w := near(p, _hint)
	var c: Car = main.car
	var way := signf(c.linear_velocity.dot(along(w.x))) if c and c.linear_velocity.length() > 3.0 else 1.0
	return at(w.x + way * 45.0, 34.0) + Vector3.DOWN * 46.0


## and where it keeps itself: over the drop, level with the road, the way it flew in the film
func heli_goal(p: Vector3) -> Vector3:
	var w := near(p, _hint)
	var c: Car = main.car
	var v := c.linear_velocity.dot(along(w.x)) if c else 0.0
	var way := signf(v) if absf(v) > 2.0 else (signf(c.global_basis.z.dot(along(w.x))) if c else 1.0)
	return at(w.x + way * 40.0 + clampf(v * 0.8, -20.0, 20.0), 20.0) + Vector3.UP * 7.5
