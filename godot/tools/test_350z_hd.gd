extends SceneTree
## Verifies both runtime loaders use the HD asset without losing the original wheel/door contract.
const MODEL := "nissan_350z_2003"
const LabCar := preload("res://lab/vehicle.gd")
const Dynamics := preload("res://lab/dynamics.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var car := Car.create(MODEL, -1, Color("f15a16"))
	if car == null:
		push_error("350Z HD asset is missing")
		quit(1)
		return
	root.add_child(car)
	var spec := -1
	for i in Dynamics.CARS.size():
		if Dynamics.CARS[i][1] == MODEL:
			spec = i
			break
	if spec < 0:
		push_error("350Z is missing from the crash-test lineup")
		quit(1)
		return
	var lab := LabCar.new()
	root.add_child(lab)
	lab.build(spec)
	var frame := Dynamics.new(1, spec, 72.0)
	lab.pose(frame.sample())
	var wheels_ok := car._wheels.size() == 4 and lab.wheels.size() == 4
	for wheel in car._wheels:
		wheels_ok = wheels_ok and wheel.transform.is_finite() and wheel.wheel_radius > 0.25
	var wobble := 0.0
	for wheel in lab.wheels:
		wobble = maxf(wobble, _wobble(wheel[3]))
	wheels_ok = wheels_ok and wobble < 1.5
	var ok := wheels_ok and car._door != null and car.length > 4.0 and car.length < 5.0
	print("350Z HD TEST ok=", ok, " length=", car.length, " city_wheels=", car._wheels.size(), " lab_wheels=", lab.wheels.size(), " lab_wobble=%.2f deg" % wobble)
	quit(0 if ok else 1)


## How far (degrees) the plane of the tyre leans away from the axle it turns about: such a wheel wobbles.
func _wobble(spinner: Node3D) -> float:
	var points := PackedVector3Array()
	for m in Car._meshes(spinner):
		for i in m.mesh.get_surface_count():
			points.append_array(Car._rel_xform(m, spinner) * (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var radius := 0.0
	for p in points:
		radius = maxf(radius, Vector2(p.x, p.y).length())
	var low := PackedFloat32Array()
	var high := PackedFloat32Array()
	low.resize(36)
	high.resize(36)
	low.fill(9.0)
	high.fill(-9.0)
	for p in points:
		if Vector2(p.x, p.y).length() > radius * 0.9:
			var k := int(fposmod(atan2(p.y, p.x), TAU) / TAU * 36.0) % 36
			low[k] = minf(low[k], p.z)
			high[k] = maxf(high[k], p.z)
	var sum := Vector2.ZERO
	var seen := 0
	for k in 36:
		if high[k] > -8.0:
			sum += Vector2.from_angle((k + 0.5) / 36.0 * TAU) * (low[k] + high[k]) * 0.5
			seen += 1
	return rad_to_deg((sum * 2.0 / maxf(seen, 1.0) / radius).length())
