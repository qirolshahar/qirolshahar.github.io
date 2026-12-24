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
	for hz in [30, 60, 120]:
		var dt := 1.0 / float(hz)
		Car.grip_k = 1.0
		var car := Car.new()
		root.add_child(car)
		for i in int(hz / 10):
			car.drive(dt, 0, 1, false)
		var early := car._steer
		check(early > 0.17 and early < 0.32, "progressive keyboard response at 0.1s")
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
		# check the physically meaningful bicycle-model lateral demand a=v²*tan(delta)/L.
		# Full low-speed lock remains available; highway steering remains nonzero but <1g.
		var medium_ay := 225.0 * tan(medium) / car.wheelbase
		var dry_ay := 1225.0 * tan(high) / car.wheelbase
		check(low > 0.5 and low <= car.max_steer + 0.001, "full low-speed steering lock")
		check(medium > 0.06 and medium < 0.14 and medium < low and medium_ay > 7.3 and medium_ay < 9.0, "responsive medium-speed steering")
		check(high > 0.012 and high < 0.024 and high < medium and dry_ay > 7.3 and dry_ay < 9.0, "nonzero, traction-safe highway steering")
		Car.grip_k = 0.82
		for i in hz:
			car.drive(dt, 0, 1, false)
		var wet := car._steer
		var wet_ay := 1225.0 * tan(wet) / car.wheelbase
		check(wet > 0.009 and wet < high and wet_ay > 5.5 and wet_ay < 7.5, "wet highway steering reduces lateral demand")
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
			root.add_child(t)
			t.place(0, 2, 1, City.gl(3) - City.RH - 40.0)
			t.speed = 11.0
			for i in hz * 8:
				t.tick(dt, "r")
			var margin := City.gl(3) - City.RH - 4.5 - t.length * 0.5 - t.s
			check(absf(margin) < 0.05 and t.speed < 0.05, "red light")
			t.gap = 12.5
			for i in hz * 3:
				t.tick(dt, "g")
			check(t.speed <= 8.01 * grip, "following distance")
			t.turning = true
			t.axis = 0
			t._next = [1, 3, 1]
			t._t = 0.0
			t._p0 = Vector3.ZERO
			t._p1 = Vector3(6, 0, 0)
			t._p2 = Vector3(6, 0, 6)
			t.gap = 1e9
			t.speed = 8.0
			var prev := Vector3.ZERO
			for frame in hz:
				t.tick(dt, "g")
				var here := Vector3(t.where.x, 0, t.where.z)
				check(absf(prev.distance_to(here) - t.speed * dt) < 0.002, "corner travel")
				prev = here
			check(t.speed < 4.3 and t.speed > 3.6, "corner speed")
			t.free()
	Car.grip_k = 1.0
	print("v80 failures: ", failures)
	quit(1 if failures else 0)
