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
	var ok := wheels_ok and car._door != null and car.length > 4.0 and car.length < 5.0
	print("350Z HD TEST ok=", ok, " length=", car.length, " city_wheels=", car._wheels.size(), " lab_wheels=", lab.wheels.size())
	quit(0 if ok else 1)
