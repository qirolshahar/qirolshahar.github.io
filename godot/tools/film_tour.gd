extends RefCounted
## --tour=name,name (with --write-movie out.avi --fixed-fps 30): a film of the city made in the game itself: the boulevard on foot, the bridges of the
## Dagbit road by car, Shirin. STEP=15 OUT=dir: only every fifteenth picture, saved there, to look at the camera's way first.
var m: Node
var step := 1
var out := ""
var root: Window

static func g(u: float, v: float, h: float) -> Vector3:           # Shirin's own measures (see tools/shirin): along the bridge, across, up
	var k := sqrt(180.0 * 180.0 + 700.0 * 700.0)
	var d := Vector2(180.0 / k, 700.0 / k)
	var n := Vector2(d.y, -d.x)
	var o := Vector2((67.01045 - 66.966) * 85707.86 - 342.8, -6769.3 - ((39.653 - 39.70178) * 110990.0 + 52.0))
	var p := o + (u - 900.0) * n + (v + 250.0) * d
	return Vector3(342.8 + p.x, h - 66.0, -6769.3 - p.y)

## a camera on a path: [eye, target] … over so many seconds
func ways() -> Dictionary:
	return {
		"b1": [5.0, [Vector3(-56, 2.6, 292), Vector3(-94, 5.0, 281)], [Vector3(-61, 3.4, 278), Vector3(-94, 5.2, 281)], [Vector3(-68, 5.2, 265), Vector3(-94, 5.4, 281)]],
		"b3": [6.0, [Vector3(-100, 25, 287), Vector3(-10, -2, 238)], [Vector3(-104, 38, 290), Vector3(50, -2, 212)], [Vector3(-111, 58, 295), Vector3(110, -2, 186)]],
		"d1": [7.0, [Vector3(-596, -6, -3590), Vector3(-705, -46, -3780)], [Vector3(-628, -14, -3650), Vector3(-712, -46, -3820)], [Vector3(-662, -30, -3716), Vector3(-728, -47, -3870)]],
		"d3": [5.0, [Vector3(-700.5, -49.2, -3834.5), Vector3(-722, -47, -3812)], [Vector3(-703.5, -49.0, -3830), Vector3(-724, -46.8, -3809)], [Vector3(-705.6, -48.8, -3827), Vector3(-726, -46.6, -3807)]],
		"d4": [5.0, [Vector3(14, -58.5, -2866), Vector3(-36, -70, -2796)], [Vector3(4, -61, -2850), Vector3(-36, -70, -2790)], [Vector3(-6, -64.5, -2832), Vector3(-38, -70, -2784)]],
		"s1": [7.0, [g(913, -210, 14.5), g(899, 10, 24)], [g(911, -110, 14.2), g(899, 40, 24)], [g(908, -20, 15), g(899, 130, 22)]],
		"s2": [7.0, [g(-40, -120, 6), g(0, 700, 40)], [g(-20, -20, 22), g(0, 700, 44)], [g(0, 90, 46), g(0, 700, 46)]],
		"s4": [7.0, [g(900, 215, 8), g(899, 330, 11)], [g(900, 250, 7), g(900, 380, 12)], [g(900, 290, 9), g(900, 430, 20)]],
		"n1": [5.0, [Vector3(-748.5, -45.4, -3914), Vector3(-706, -45, -3800)], [Vector3(-741, -44.2, -3888), Vector3(-700, -44, -3775)], [Vector3(-733, -42.7, -3861), Vector3(-694, -43, -3750)]],
		"n2": [6.0, [g(0, -60, 15), g(0, 700, 44)], [g(0, 30, 24), g(0, 700, 46)], [g(0, 120, 34), g(0, 700, 48)]],
	}

func go(main: Node, names: String) -> void:
	m = main
	root = m.get_tree().root
	step = maxi(int(OS.get_environment("STEP")), 1)
	out = OS.get_environment("OUT")
	m.quality = 3
	m._apply_quality()
	m.city.grass.at_once = true
	m.adaptive_graphics = false
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X if out == "" else Viewport.MSAA_DISABLED
	root.disable_3d = true
	for i in 260:
		await m.get_tree().process_frame
	for q in ["hud_layer"]:
		m.get(q).visible = false
	if m.get("missions") is Node:
		m.missions.set_process(false)
		for k in m.missions.get_children():
			if k is Node3D: k.visible = false
	for n in names.split(",", false):
		if n.begins_with("w"):
			await _walk(n)
		elif n.begins_with("c"):
			await _drive(n)
		else:
			await _fly(n)
	print("TOUR END ", Engine.get_process_frames())
	m.get_tree().quit()

func _frame(n: String, f: int) -> void:
	var seen := f % step == 0
	root.disable_3d = not seen
	if out == "":
		root.scaling_3d_scale = 1.0
		root.msaa_3d = Viewport.MSAA_2X if OS.has_environment("SOFT") else Viewport.MSAA_4X
	await m.get_tree().process_frame
	if seen and out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%03d.jpg" % [out, n, f], 0.85)

func _mark(n: String, what: String) -> void:
	print("TOUR ", n, " ", what, " ", Engine.get_process_frames(), " ", Time.get_ticks_msec() / 1000, " ", root.scaling_3d_scale, " ", root.msaa_3d, " ", root.get_texture().get_size())

func _hero_to(p: Vector3) -> void:
	m.hero.global_position = Vector3(p.x, City.walk_y(p.x, p.z, p.y) + 0.2, p.z)
	m.hero.reset_physics_interpolation()

func _fly(n: String) -> void:
	var w: Array = ways()[n]
	var k := w.slice(1)
	m.test_cam = true
	m.hero.visible = false
	var total := int(float(w[0]) * 30.0)
	var at := func(u: float) -> Array:
		u = lerpf(u, u * u * (3.0 - 2.0 * u), 0.55)
		var a := (1.0 - u) * (1.0 - u)
		var b := 2.0 * u * (1.0 - u)
		var c := u * u
		# the middle key lies on the way, not beside it
		var q := []
		for j in 2:
			var mid: Vector3 = k[1][j] * 2.0 - (k[0][j] + k[2][j]) * 0.5
			q.append(k[0][j] * a + mid * b + k[2][j] * c)
		return q
	root.disable_3d = true
	for f in range(-60, total):
		var q: Array = at.call(maxf(f, 0.0) / total)
		var way: Vector3 = (q[1] - q[0]).normalized()
		if f % 15 == 0:
			_hero_to(q[0] - Vector3(way.x, 0, way.z) * 4.0)
		m.cam.fov = 58.0
		m.cam.global_position = q[0]
		m.cam.look_at(q[1], Vector3.UP)
		if f == 0: _mark(n, "from")
		if f < 0:
			await m.get_tree().process_frame
		else:
			await _frame(n, f)
	_mark(n, "to")

## on foot, behind the player, as one plays it
const WALKS := {
	"w1": [Vector3(-116, 0, 252), 0.0, 8.0],
	"w2": [Vector3(0, 0, 0), 0.0, 8.0],
}
func _walk(n: String) -> void:
	var w: Array = WALKS[n]
	var p: Vector3 = w[0]
	var yaw: float = w[1]
	if n == "w1":
		p = Vector3(84.0, 0, 239.0)                            # (the promenade with the fountains)
		yaw = atan2(-0.915, 0.403)
	if OS.has_environment("WALK"):
		var q := OS.get_environment("WALK").split_floats(",")
		p = Vector3(q[0], q[1], q[2]); yaw = deg_to_rad(q[3])
	elif n == "w2":                                            # (the orange footbridge over the lake)
		p = g(0.0, 200.0, 11.0)
		var to := g(4.5, 255.0, 11.0) - p
		yaw = atan2(-to.x, -to.z)
	m.test_cam = false
	m.hero.visible = true
	m.hero.global_position = Vector3(p.x, City.walk_y(p.x, p.z, p.y if n == "w2" else INF) + 0.2, p.z)
	m.hero.reset_physics_interpolation()
	m.cam_yaw = yaw
	m.cam_pitch = 0.02
	m.hero.yaw = yaw + PI
	root.disable_3d = true
	for i in 40:
		await m.get_tree().process_frame
	Input.action_press("move_fwd")
	var total := int(float(w[2]) * 30.0)
	for f in range(-45, total):
		m.cam_yaw = yaw + 0.10 * sin(float(f) / total * PI)
		if f == 0: _mark(n, "from")
		if f < 0:
			await m.get_tree().process_frame
		else:
			await _frame(n, f)
	_mark(n, "to")
	print("TOUR ", n, " walked to ", m.hero.global_position)
	Input.action_release("move_fwd")

## by car, along the city's own streets: [from, to, metres to skip, seconds, m/s, car]
const DRIVES := {
	"c1": [Vector2(-600, -3520), Vector2(-790, -4090), 165.0, 9.0, 14.0, "chevrolet_gentra"],
	"c2": [Vector2(330, 90), Vector2(-30, 240), 45.0, 10.0, 12.0, "chevrolet_malibu_2022"],
	"c3": [Vector2(), Vector2(), 860.0, 7.0, 13.0, "chevrolet_tracker_redline"],          # (Shirin's ring)
}
func _drive(n: String) -> void:
	var w: Array = DRIVES[n]
	var net := City.roads
	var ends := []
	var way := []
	for i in (160 if n == "c3" else 0):
		way.append(m.hills.loop.at(float(w[2]) + i * 3.0, MountainRoad.LANE))
	for q: Vector2 in ([] if n == "c3" else [w[0], w[1]]):
		var on: Array = net.nearest_edge(Vector3(q.x, City.hy(q.x, q.y), q.y), 90.0, Vector3(w[1].x - w[0].x, 0, w[1].y - w[0].y).normalized(), false, true)
		ends.append(net.at3(on[0], net.edges[on[0]].length * 0.5, net.edges[on[0]].lanes[0]))
	if n != "c3":
		way = Array(net.line(net.route(ends[0], ends[1]), 3.0)).map(func(p: Vector3) -> Vector3: return City.lift(p))
		way = way.slice(int(float(w[2]) / 3.0))
	var d: Vector3 = (way[1] - way[0]).normalized()
	var c := Car.create(w[5])
	m.add_child(c)
	_hero_to(way[0])
	c.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), way[0] + Vector3(0, 0.6, 0))
	c.reset_physics_interpolation()
	m._seat_in(c)
	m.test_cam = true
	var k := 1
	var total := int(float(w[3]) * 30.0)
	var eye: Vector3 = way[0] - d * 7.0 + Vector3(0, 2.2, 0)
	var look: Vector3 = way[0] + d * 6.0
	root.disable_3d = true
	for f in range(-50, total):
		var s := c.get_global_transform_interpolated()
		var p := s.origin
		while k < way.size() - 1 and Vector2(way[k].x - p.x, way[k].z - p.z).length() < 4.0 + c.linear_velocity.length() * 0.45:
			k += 1
		var to: Vector3 = s.basis.inverse() * ((way[k] as Vector3) - p)
		var v := c.linear_velocity.length()
		m._mtn_keys(clampf((float(w[4]) - v) * 0.4, -0.6, 0.85), clampf(atan2(to.x, to.z) * 1.4, -1.0, 1.0), false)
		var h := s.basis.z; h.y = 0.0; h = h.normalized()
		# from behind, then drifting out to the side to show the lanes below
		var u := clampf(float(f) / total, 0.0, 1.0)
		var side := smoothstep(0.35, 0.85, u)
		var want := p - h * lerpf(6.6, 5.2, side) + s.basis.x * lerpf(0.0, 3.4, side) + Vector3(0, lerpf(1.9, 1.5, side), 0)
		eye = eye.lerp(want, 1.0 if f < -20 else 0.22)
		look = look.lerp(p + h * lerpf(7.0, 2.0, side) + Vector3(0, 0.9, 0), 1.0 if f < -20 else 0.25)
		m.cam.fov = 58.0
		m.cam.global_position = eye
		m.cam.look_at(look, Vector3.UP)
		if f == 0: _mark(n, "from")
		if f < 0:
			await m.get_tree().process_frame
		else:
			await _frame(n, f)
	_mark(n, "to")
	print("TOUR ", n, " drove to ", c.global_position, " up=", c.global_basis.y.y, " kmh=", int(c.linear_velocity.length() * 3.6))
