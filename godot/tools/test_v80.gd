extends SceneTree

# godot --headless --path godot --script res://tools/test_v80.gd
var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var steering_reference := Vector4.ZERO
	# the real streets, and one of them that runs straight on to a crossing with lights
	var net := RoadNet.new()
	net.setup(load("res://models/samarkand/net.res").more)
	var straight := -1
	for k in net.edges.size():
		var e: RoadNet.Edge = net.edges[k]
		if not e.yard and not e.dead and not e.out and e.phase >= 0 and e.length > 90.0 and absf(net.way(k, e.length - 70.0).angle_to(net.way(k, e.length - 1.0))) < 0.05:
			straight = k
			break
	check(straight >= 0, "a straight street with lights")
	for hz in [30, 60, 120]:
		var dt := 1.0 / float(hz)
		Car.grip_k = 1.0
		var car := Car.new()
		root.add_child(car)
		for i in int(hz / 10):
			car.drive(dt, 0, 1, false)
		var early := car._steer
		check(early > 0.17 and early < 0.40, "progressive keyboard response at 0.1s")
		for i in hz:
			car.drive(dt, 0, 1, false)
		var low := car._steer
		car.linear_velocity = Vector3(0, 0, 15)
		for i in hz:
			car.drive(dt, 0, 1, false)
		var medium := car._steer
		car.linear_velocity = Vector3(0, 0, 35)
		for i in hz:
			car.drive(dt, 0, 1, false)
		var high := car._steer
		# The old hard 0.10..0.15-radian requirement at 35 m/s implied 4.8..7.3g
		# for this 2.6m wheelbase. Under the new speed-dependent road-wheel lock,
		# (v162: the player asked for cars that turn in fully; the tyres carry 13 m/s2 and no car tips, see tools/cartest.gd)
		# check the physically meaningful bicycle-model lateral demand a=v²*tan(delta)/L.
		# Full low-speed lock remains available; highway steering remains nonzero but <1g.
		var medium_ay := 225.0 * tan(medium) / car.wheelbase
		var dry_ay := 1225.0 * tan(high) / car.wheelbase
		check(low > 0.5 and low <= car.max_steer + 0.001, "full low-speed steering lock")
		check(medium > 0.06 and medium < 0.17 and medium < low and medium_ay > 10.5 and medium_ay < 14.0, "responsive medium-speed steering")
		check(high > 0.012 and high < 0.032 and high < medium and dry_ay > 10.5 and dry_ay < 14.0, "nonzero, traction-safe highway steering")
		Car.grip_k = 0.82
		for i in hz:
			car.drive(dt, 0, 1, false)
		var wet := car._steer
		var wet_ay := 1225.0 * tan(wet) / car.wheelbase
		check(wet > 0.009 and wet < high and wet_ay > 8.5 and wet_ay < 11.5, "wet highway steering reduces lateral demand")
		var observed := Vector4(low, medium, high, wet)
		if hz == 30:
			steering_reference = observed
		else:
			check(observed.distance_to(steering_reference) < 0.0001, "steering lock consistent across physics rates")
		print("STEERING v80 ", hz, " Hz ", {"early_rad": early, "low_rad": low, "15mps_rad": medium, "35mps_rad": high, "wet_35mps_rad": wet, "dry_ay": dry_ay, "wet_ay": wet_ay})
		for i in int(hz / 2):
			car.drive(dt, 0, 0, false)
		check(is_zero_approx(car._steer), "steering return within 0.5s")
		Car.grip_k = 1.0
		car.linear_velocity = Vector3.ZERO
		car.drive(dt, 1, 0, false)
		check(car._drive_force > 0 and car._drive_force < car.max_engine * 0.2, "torque ramp")
		car.drive(dt, 0, 0, false)
		check(is_zero_approx(car._drive_force), "lift off")
		car.free()
		var npc := Npc.new()
		root.add_child(npc)
		npc.points = [Vector3(0, 0, 2)]
		npc.tick(dt)
		check(npc._pace < 0.1, "start")
		for i in hz * 3:
			npc.tick(dt)
		check(npc.position.z > 1.84 and npc.position.z <= 2.0 and npc._pace == 0.0, "arrival")
		npc.free()
		for grip in [1.0, 0.82]:
			Car.grip_k = grip
			var t := TrafficCar.new()
			t.net = net
			t.length = 4.5
			root.add_child(t)
			t.place(straight, net.edges[straight].length - 60.0, 0)
			t.speed = 11.0
			for i in hz * 9:
				t.permit = false
				t.gap = 1e9
				t.tick(dt, "r")
			check(absf(t.stop_distance()) < 0.6 and t.stop_distance() > -0.31 and t.speed < 0.05, "red light: stands %.2f m before its line" % t.stop_distance())
			t.permit = true
			t.gap = 12.5
			for i in hz * 3:
				t.tick(dt, "g")
			check(t.speed <= 8.01 * grip, "following distance")
			t.gap = 1e9
			var prev := t.where
			var slow := 99.0
			for frame in hz * 8:
				t.permit = true
				t.tick(dt, "g")
				var moved := Vector2(t.where.x - prev.x, t.where.z - prev.z).length()
				check(moved < t.speed * dt + 0.03, "corner travel")
				prev = t.where
				if t.turning:
					slow = minf(slow, t.speed)
			check(slow < 9.0 or slow == 99.0, "corner speed")
			t.free()
	Car.grip_k = 1.0
	print("v80 failures: ", failures)
	quit(1 if failures else 0)
