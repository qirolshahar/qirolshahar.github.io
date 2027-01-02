extends SceneTree
## How the player's car feels, in numbers: pull, top speed, how tightly it turns, whether it goes over, how it drifts.
## Godot --headless --fixed-fps 60 --path godot --script res://tools/drivefeel.gd -- cobalt tracker …
const DT := 1.0 / 60.0
const ALL := {"cobalt": "chevrolet_cobalt_2014", "tracker": "chevrolet_tracker_redline", "gentra": "chevrolet_gentra", "350z": "nissan_350z_2003",
	"tahoe": "chevrolet_tahoe_2007", "van": "generic_van_1992", "sprinter": "mercedes_sprinter_2006", "malibu": "chevrolet_malibu_2022"}
var stage: Node3D
var bad := 0

func _initialize() -> void:
	_run.call_deferred()

func _block(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	b.rotation = turn
	stage.add_child(b)
	return b

func _car(id: String, at := Vector3.ZERO, yaw := 0.0) -> Car:
	var c := Car.create(id)
	c.position = at + Vector3(0, -c.floor_y + 0.1, 0)
	c.rotation.y = yaw
	stage.add_child(c)
	for i in 50:
		c.drive(DT, 0.0, 0.0, false)
		await physics_frame
	return c

func _v(c: Car) -> float:
	return Vector2(c.linear_velocity.x, c.linear_velocity.z).length()

func _push(c: Car, v: Vector3) -> void:
	c.sleeping = false
	c.linear_velocity = v
	for w in c._wheels:
		pass

func _gone(c: Car) -> void:
	c.queue_free()
	await physics_frame

func _run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	_block(Vector3(0, -0.5, 0), Vector3(6000, 1, 6000))
	var names := Array(OS.get_cmdline_user_args())
	if names.is_empty():
		names = ["cobalt", "tracker", "350z", "tahoe", "van"]
	for n: String in names:
		await _one(n, ALL[n])
	print("FEEL done bad=", bad)
	quit(0 if bad == 0 else 1)

func _one(n: String, id: String) -> void:
	var r := {}
	# pull and top speed
	var c := await _car(id)
	var t := 0.0
	var t60 := 0.0
	var t100 := 0.0
	while t < 40.0:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
		t += DT
		if t60 == 0.0 and _v(c) > 16.67: t60 = t
		if t100 == 0.0 and _v(c) > 27.78: t100 = t
	r.t60 = snappedf(t60, 0.1)
	r.t100 = snappedf(t100, 0.1)
	r.top = int(_v(c) * 3.6)
	await _gone(c)
	# full lock held at a speed: how fast it turns, and how far it leans
	for kmh in [40, 70, 110]:
		c = await _car(id)
		_push(c, c.global_basis.z * kmh / 3.6)
		for i in 30:
			c.drive(DT, 0.4, 0.0, false)
			await physics_frame
		var h0 := c.global_rotation.y
		var turned := 0.0
		var up := 1.0
		var first := 0.0
		for i in 90:
			c.drive(DT, 0.5 if _v(c) * 3.6 < kmh else 0.0, 1.0, false)
			await physics_frame
			turned += wrapf(c.global_rotation.y - h0, -PI, PI)
			h0 = c.global_rotation.y
			up = minf(up, c.global_basis.y.y)
			if i == 29: first = turned
		r["turn%d" % kmh] = "%d°/0.5s %d°/1.5s lean%d" % [rad_to_deg(first), rad_to_deg(turned), rad_to_deg(acos(clampf(up, -1, 1)))]
		if up < 0.8: bad += 1
		await _gone(c)
	# hard left, hard right at 100
	var ups := {}
	c = await _car(id)
	_push(c, c.global_basis.z * 28.0)
	var up := 1.0
	for i in 240:
		c.drive(DT, 0.6, 1.0 if i < 45 else (-1.0 if i < 130 else (1.0 if i < 190 else 0.0)), false)
		await physics_frame
		up = minf(up, c.global_basis.y.y)
	ups.slalom = snappedf(up, 0.01)
	await _gone(c)
	# sliding sideways into a kerb
	for kmh in [30, 50, 70]:
		var k := _block(Vector3(12, 0.075, 0), Vector3(6, 0.15, 60))
		c = await _car(id, Vector3(2, 0, 0))
		_push(c, Vector3(kmh / 3.6 * 1.15, 0, 3))
		up = 1.0
		for i in 200:
			c.drive(DT, 0.3, 0.0, false)
			await physics_frame
			up = minf(up, c.global_basis.y.y)
		ups["kerb%d" % kmh] = snappedf(up, 0.01)
		k.queue_free()
		await _gone(c)
	# one side of the car over a block (somebody's bonnet, a heap of earth)
	for hgt in [0.35, 0.6]:
		var k := _block(Vector3(0.9, 0.0, 30), Vector3(1.0, hgt * 2.0, 5.0), Vector3(0, 0, 0))
		var w := _block(Vector3(0.9, 0.0, 27.0), Vector3(1.0, hgt * 2.0 * 0.99, 3.0), Vector3(0, 0, 0))
		w.rotation.x = -atan(hgt / 3.0)
		w.position.y = -hgt * 0.5
		c = await _car(id)
		_push(c, c.global_basis.z * 16.0)
		up = 1.0
		for i in 240:
			c.drive(DT, 0.5, 0.0, false)
			await physics_frame
			up = minf(up, c.global_basis.y.y)
		ups["ramp%d" % int(hgt * 100)] = "%.2f>%.2f" % [up, c.global_basis.y.y]
		k.queue_free()
		w.queue_free()
		await _gone(c)
	# struck in the side by another car at 55
	c = await _car(id)
	var o := await _car("chevrolet_cobalt_2014", Vector3(-9, 0, 0.3), PI * 0.5)
	_push(c, c.global_basis.z * 8.0)
	o.global_position.z = 4.5
	_push(o, o.global_basis.z * 15.5)
	up = 1.0
	for i in 200:
		c.drive(DT, 0.4, 0.0, false)
		o.drive(DT, 0.0, 0.0, false)
		await physics_frame
		up = minf(up, c.global_basis.y.y)
	ups.rammed = "%.2f>%.2f" % [up, c.global_basis.y.y]
	await _gone(o)
	await _gone(c)
	r.up = ups
	# the drift: handbrake and wheel for half a second at 60, then the throttle with the wheel
	c = await _car(id)
	c.drift_k = 1.0
	_push(c, c.global_basis.z * 17.0)
	for i in 20:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
	var held := 0.0
	var most := 0.0
	var v_mid := 0.0
	var at_entry := 0.0
	up = 1.0
	var turned := 0.0
	var h := c.global_rotation.y
	for i in 300:
		c.drive(DT, 1.0, 1.0 if i < 240 else 0.0, i < 32)
		await physics_frame
		var side := absf(atan2(c.linear_velocity.dot(c.global_basis.x), maxf(c.linear_velocity.dot(c.global_basis.z), 0.5)))
		turned += wrapf(c.global_rotation.y - h, -PI, PI)
		h = c.global_rotation.y
		if i < 240:
			most = maxf(most, side)
			if side > 0.3: held += DT
		if i == 31: at_entry = side
		if i == 180: v_mid = _v(c) * 3.6
		up = minf(up, c.global_basis.y.y)
	r.drift = {"angle": int(rad_to_deg(most)), "entry": int(rad_to_deg(at_entry)), "held_s": snappedf(held, 0.1), "kmh_mid": int(v_mid), "turned": int(rad_to_deg(turned)),
		"after": int(rad_to_deg(absf(atan2(c.linear_velocity.dot(c.global_basis.x), maxf(c.linear_velocity.dot(c.global_basis.z), 0.5))))), "up": snappedf(up, 0.01)}
	await _gone(c)
	print("FEEL ", n, " ", JSON.stringify(r))
