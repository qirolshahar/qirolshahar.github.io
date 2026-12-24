extends SceneTree
## Actual player Car.create()/drive() on an isolated level asphalt proving ground.
## Godot 4.4.1; run --headless --fixed-fps 60 --path godot --script res://tools/test_city_driving.gd
## Pass -- --baseline to print measurements on the original, without new acceptance limits.
const DT := 1.0 / 60.0
const MODELS := ["chevrolet_cobalt_2014", "chevrolet_tracker_redline", "nissan_350z_2003", "chevrolet_tahoe_2007"]
var stage: Node3D
var failures := 0
var baseline := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	print("DRIVETEST ", "PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1

func _make_floor() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1500.0, 0.4, 1500.0)
	cs.shape = box
	floor.add_child(cs)
	floor.position.y = -0.2
	stage.add_child(floor)

func _spawn(id: String) -> Car:
	var c := Car.create(id)
	if c == null:
		check(false, "vehicle model actually loaded: " + id)
		quit(1)
		return null
	c.position = Vector3(0, -c.floor_y + 0.12, -200)
	stage.add_child(c)
	for i in 100:
		c.drive(DT, 0.0, 0.0, false)
		await physics_frame
	return c

func _contacts(c: Car) -> int:
	var n := 0
	for w in c._wheels:
		if w.is_in_contact():
			n += 1
	return n

func _horizontal_speed(c: Car) -> float:
	return Vector2(c.linear_velocity.x, c.linear_velocity.z).length()

func _yaw_delta(c: Car, start: Vector3) -> float:
	var a := Vector2(start.x, start.z).normalized()
	var b := Vector2(c.global_basis.z.x, c.global_basis.z.z).normalized()
	return absf(rad_to_deg(a.angle_to(b)))

func _drop(id: String) -> Dictionary:
	var c := await _spawn(id)
	var y0 := c.position.y
	var drop := 0.13
	c.global_position.y += drop
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.sleeping = false
	c.reset_physics_interpolation()
	var first_contact := -1
	var after_peak := 0.0
	var settle_max := 0.0
	for i in 150:
		c.drive(DT, 0.0, 0.0, false)
		await physics_frame
		if first_contact < 0 and _contacts(c) > 0:
			first_contact = i
		if first_contact >= 0 and i - first_contact > 6:
			after_peak = maxf(after_peak, c.position.y - y0)
		if i > 100:
			settle_max = maxf(settle_max, absf(c.position.y - y0))
	var result := {"rebound_m": snappedf(after_peak, 0.001), "settle_error_m": snappedf(settle_max, 0.001), "end_contact": _contacts(c)}
	c.queue_free()
	await physics_frame
	return result

func _stop(id: String, traction: float) -> Dictionary:
	Car.grip_k = traction
	var c := await _spawn(id)
	var initial_y := c.position.y
	var driven := c._wheels.filter(func(w): return w.use_as_traction).size()
	var i := 0
	for k in 1200:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
		i = k + 1
		if _horizontal_speed(c) >= 80.0 / 3.6:
			break
	var start := c.position
	var heading := c.global_basis.z
	var start_kmh := _horizontal_speed(c) * 3.6
	var n := 0
	var side := 0.0
	var min_up := 1.0
	for k in 600:
		c.drive(DT, -1.0, 0.0, false)
		await physics_frame
		min_up = minf(min_up, c.global_basis.y.y)
		side = maxf(side, absf(c.global_basis.x.dot(c.position - start)))
		n = k + 1
		if _horizontal_speed(c) < 0.6:
			break
	var d := Vector2(c.position.x - start.x, c.position.z - start.z).length()
	var drive_front := c._wheels.filter(func(w): return w.use_as_traction and w.use_as_steering).size()
	var drive_rear := driven - drive_front
	var result := {"driven": driven, "driven_front": drive_front, "driven_rear": drive_rear, "from_kmh": snappedf(start_kmh, 0.1), "accel_s": snappedf(i * DT, 0.01), "stop_s": snappedf(n * DT, 0.01), "stop_m": snappedf(d, 0.1), "yaw_deg": snappedf(_yaw_delta(c, heading), 0.1), "lateral_m": snappedf(side, 0.01), "min_up": snappedf(min_up, 0.001), "settled_y": snappedf(initial_y, 0.01)}
	c.queue_free()
	await physics_frame
	return result

func _turn(id: String, traction: float, drift: bool) -> Dictionary:
	Car.grip_k = traction
	var c := await _spawn(id)
	var wanted := 45.0 if drift else 65.0
	for i in 900:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
		if _horizontal_speed(c) * 3.6 >= wanted:
			break
	var heading := c.global_basis.z
	var min_up := 1.0
	var max_slip := 0.0
	var max_side := 0.0
	var max_yaw := 0.0
	var end_slip := 0.0
	var speed0 := _horizontal_speed(c) * 3.6
	for i in 150:
		var sliding := drift and i < 48
		c.drive(DT, 0.65 if i < 105 else 0.25, 0.85 if i < 90 else 0.0, sliding)
		await physics_frame
		min_up = minf(min_up, c.global_basis.y.y)
		max_slip = maxf(max_slip, c.tyre_slip())
		max_side = maxf(max_side, absf(c.linear_velocity.dot(c.global_basis.x)))
		max_yaw = maxf(max_yaw, absf(c.angular_velocity.y))
		end_slip = c.tyre_slip()
	var result := {"from_kmh": snappedf(speed0, 0.1), "end_kmh": snappedf(_horizontal_speed(c) * 3.6, 0.1), "max_side_mps": snappedf(max_side, 0.01), "max_yaw_rad_s": snappedf(max_yaw, 0.01), "heading_deg": snappedf(_yaw_delta(c, heading), 0.1), "max_slip": snappedf(max_slip, 0.01), "end_slip": snappedf(end_slip, 0.01), "min_up": snappedf(min_up, 0.001)}
	c.queue_free()
	await physics_frame
	return result

## Existing workshop upgrades and S-to-brake/reverse controls remain functional.
func _controls_test() -> void:
	var speeds: Array[float] = []
	for level in [0, 3]:
		var c := await _spawn("dacia_duster_2010")
		c.tune = level
		for i in 90:
			c.drive(DT, 1.0, 0.0, false)
			await physics_frame
		speeds.append(_horizontal_speed(c) * 3.6)
		c.queue_free()
		await physics_frame
	var c := await _spawn(MODELS[0])
	for i in 120:
		c.drive(DT, -1.0, 0.0, false)
		await physics_frame
	var reverse := c.linear_velocity.dot(c.global_basis.z)
	var peak_brake := 0.0
	for i in 150:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
		peak_brake = maxf(peak_brake, c.braking)
		if c.linear_velocity.dot(c.global_basis.z) > 0.6:
			break
	print("DRIVETEST CONTROLS ", JSON.stringify({"upgrade_kmh":[snappedf(speeds[0],0.1),snappedf(speeds[1],0.1)],"reverse_mps":snappedf(reverse,0.1),"direction_change_brake":snappedf(peak_brake,0.01)}))
	check(speeds[1] > speeds[0] * 1.07, "three workshop upgrade levels still increase pull")
	check(reverse < -1.0 and reverse > -12.5 and peak_brake > 0.4, "reverse and brake-first forward direction change")
	c.queue_free()
	await physics_frame

## Use only the existing vehicle audio recordings and real mixer, without creating a city
## Soundscape (that also has unrelated ambience, people and horns). No sample is generated.
func _sound_test() -> void:
	# Dynamic property access here lets the same script's --baseline mode parse against v204.
	var c: Variant = await _spawn(MODELS[0])
	var mix := Soundscape.new()
	stage.add_child(mix)
	for r in Soundscape.RPMS:
		mix._on.append(mix._player2d(null, -80.0))
		mix._off.append(mix._player2d(null, -80.0))
	mix._road = mix._player2d(mix._sfx("road"), -80.0)
	mix._wind = mix._player2d(mix._sfx("wind"), -80.0)
	mix._skid = mix._player2d(mix._sfx("skid"), -80.0)
	mix._scrape = mix._player2d(mix._sfx("scrape"), -80.0)
	mix._use_engine(Soundscape.engine_of(c.model_id))
	var all_streams := true
	for p in mix._on + mix._off:
		all_streams = all_streams and (p as AudioStreamPlayer).stream != null
	check(all_streams, "all existing engine recordings load")
	var peak_layer_db := -80.0
	var rpm_min := 100000.0
	var shift_count := 0
	var previous_gear := 1
	for i in 420:
		c.drive(DT, 1.0, 0.0, false)
		await physics_frame
		mix._tick_engine(DT, c)
		if c.drive_gear != previous_gear:
			previous_gear = c.drive_gear
			shift_count += 1
		rpm_min = minf(rpm_min, mix._rpm)
		for p in mix._on + mix._off:
			peak_layer_db = maxf(peak_layer_db, (p as AudioStreamPlayer).volume_db)
	var gas_load := mix._load
	var rpm_peak: float = mix.stats.rpm_max
	for i in 180:
		c.drive(DT, -1.0, 0.0, false)
		await physics_frame
		mix._tick_engine(DT, c)
		if _horizontal_speed(c) < 1.0:
			break
	var brake_load := mix._load
	var rpm_error := absf(mix._rpm - c.drive_rpm)
	for i in 70:
		mix._tick_engine(DT, null)
		await process_frame
	var still_playing := 0
	for p in mix._on + mix._off + [mix._road, mix._wind, mix._skid, mix._scrape]:
		if (p as AudioStreamPlayer).playing:
			still_playing += 1
	print("DRIVETEST SOUND ", JSON.stringify({"rpm_idle":snappedf(rpm_min,1.0), "rpm_peak":snappedf(rpm_peak,1.0), "gears":shift_count, "peak_layer_db":snappedf(peak_layer_db,0.1), "gas_load":snappedf(gas_load,0.01), "brake_load":snappedf(brake_load,0.01), "rpm_error":snappedf(rpm_error,1.0), "still_playing_after_exit":still_playing}))
	check(shift_count >= 1 and rpm_peak > 3000.0 and rpm_peak < 6500.0, "engine pitch follows actual drivetrain shifts")
	check(gas_load > 0.6 and brake_load < 0.2 and rpm_error < 650.0 and peak_layer_db < -6.0, "load, brake fade, mixer headroom")
	check(still_playing == 0, "all layers fade and stop when driver leaves")
	mix.queue_free()
	c.queue_free()
	await physics_frame

func _run() -> void:
	seed(73459)
	baseline = OS.get_cmdline_user_args().has("--baseline")
	_make_floor()
	Car.grip_k = 1.0
	var results := {}
	for id in MODELS:
		var dry := await _stop(id, 1.0)
		print("DRIVETEST STOP ", id, " ", JSON.stringify(dry))
		results[id] = dry
		check(dry.from_kmh >= 79.0 and dry.stop_s < 10.0 and dry.min_up > 0.7, id + " acceleration and braking complete")
	var wet := await _stop(MODELS[0], 0.82)
	print("DRIVETEST WET ", JSON.stringify(wet))
	Car.grip_k = 1.0
	var normal := await _turn(MODELS[0], 1.0, false)
	var drift := await _turn(MODELS[2], 1.0, true)
	print("DRIVETEST TURN ", JSON.stringify(normal))
	print("DRIVETEST DRIFT ", JSON.stringify(drift))
	var bump := await _drop(MODELS[1])
	print("DRIVETEST BUMP ", JSON.stringify(bump))
	check(normal.min_up > 0.7 and drift.min_up > 0.7, "normal turn and handbrake remain upright")
	check(bump.end_contact >= 3, "suspension returns to road after drop")
	if not baseline:
		check(results[MODELS[0]].driven_front == 2 and results[MODELS[0]].driven_rear == 0 and results[MODELS[1]].driven_front == 2 and results[MODELS[1]].driven_rear == 0 and results[MODELS[2]].driven_front == 0 and results[MODELS[2]].driven_rear == 2 and results[MODELS[3]].driven_front == 2 and results[MODELS[3]].driven_rear == 2, "FWD, RWD and 4WD actual driven wheels")
		check(results[MODELS[0]].accel_s > results[MODELS[2]].accel_s and results[MODELS[3]].accel_s > results[MODELS[0]].accel_s, "sport, compact and heavy vehicle acceleration differ")
		check(results[MODELS[0]].stop_m > 22.0 and results[MODELS[0]].stop_m < 45.0 and results[MODELS[1]].stop_m < 45.0 and results[MODELS[3]].stop_m < 45.0 and results[MODELS[3]].stop_m > results[MODELS[0]].stop_m, "mass/vehicle class dry 80 km/h braking, straight and not instant")
		check(wet.stop_m > results[MODELS[0]].stop_m * 1.10, "wet stop longer than dry")
		check(normal.max_side_mps < 2.0 and normal.max_slip < 0.55 and normal.max_yaw_rad_s < 0.7 and normal.heading_deg > 10.0, "normal steering stable and responsive")
		check(drift.max_side_mps > 1.0 and drift.max_slip > normal.max_slip and drift.end_slip < 0.35 and drift.min_up > 0.8, "handbrake produces actual lateral slide, then grip recovers")
		var crossover_turn := await _turn(MODELS[1], 0.82, true)
		print("DRIVETEST WET_HANDBRAKE_TRACKER ", JSON.stringify(crossover_turn))
		check(crossover_turn.min_up > 0.8 and crossover_turn.end_slip < 0.4, "wet crossover handbrake does not roll or spin uncontrollably")
		check(bump.settle_error_m < 0.045, "standing ride height settles to within 4.5 cm")
		await _controls_test()
		await _sound_test()
	print("DRIVETEST RESULT failures=", failures)
	quit(failures)
