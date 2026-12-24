extends SceneTree
## Actual imported car, bus and human assets exercise the same route and
## pedestrian code, without constructing the entire city. Run after import.
const DT := 1.0 / 60.0
const KEY := Vector2i(6, 6)
const HERE := Vector3(0, 10.5, 0)
const AWAY := Vector3(5000, 0, 5000)
var errors := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	print("CITYMODELS ", "PASS " if ok else "FAIL ", title)
	if not ok:
		errors += 1


func run() -> void:
	seed(204)
	var tr := Traffic.new()
	tr.sleep_unseen = false
	root.add_child(tr)
	var c := TrafficCar.create("chevrolet_cobalt_2014", Car.AS_MADE)
	var n := TrafficCar.create("daewoo_nexia_2", Car.AS_MADE)
	var person_scene := load("res://assets/people/rb_m03.glb") as PackedScene
	if c == null or n == null or person_scene == null:
		check(false, "required imported Cobalt, Nexia, human assets")
		quit(1)
		return
	tr.add_child(c)
	tr.add_child(n)
	var bus_mgr := Buses.new()
	tr.add_child(bus_mgr)
	var bus := Buses.Bus.new()
	bus.mgr = bus_mgr
	bus.build(["12", "MARKAZ"])
	tr.add_child(bus)
	tr.cars = [c, n, bus]
	tr.car_count = 3
	c.place(0, 6, 1, -City.RH - TrafficCar.STOP_OFFSET - c.length * 0.5 - 4.0)
	c.cruise = 7.0
	c.speed = 0.0
	c._planned_key = KEY
	c._planned = [0, 6, 1]
	n.place(0, 6, -1, City.RH + TrafficCar.STOP_OFFSET + n.length * 0.5 + 4.0)
	n.cruise = 7.0
	n.speed = 0.0
	n._planned_key = KEY
	n._planned = [0, 6, -1]
	bus.place(1, 6, -1, City.RH + TrafficCar.STOP_OFFSET + bus.length * 0.5 + 4.0)
	bus.cruise = 7.0
	bus.speed = 0.0
	bus._planned_key = KEY
	bus._planned = [1, 6, -1]
	var pd := Ped.new()
	tr.add_child(pd)
	pd.setup(person_scene)
	pd.place(5, 6, Ped.side_len(), 1)
	pd.speed = 0.95
	pd._pause_in = 999.0
	pd.prepare_crossing(6, 6, 0)
	tr.peds = [pd]
	tr.ped_count = 1
	check(c._wheels.size() >= 4 and n._wheels.size() >= 4 and bus._wheels.size() >= 4,
		"real vehicle wheels imported (Cobalt, Nexia, minibus)")
	check(pd.skel != null and pd.model != null, "real imported pedestrian skeleton")
	var wheel_before := (c._wheels[0] as Node3D).basis if not c._wheels.is_empty() else Basis()
	var claims := {}
	var crossed := false
	var overlap := false
	var max_ped_step := 0.0
	for k in 60 * 60:
		var previous := pd.position
		tr.step(DT, HERE, Vector3.FORWARD, null, AWAY, [])
		if pd.state == "cross":
			max_ped_step = maxf(max_ped_step, Vector2(pd.position.x - previous.x, pd.position.z - previous.z).length())
			for t in [c, n, bus]:
				overlap = overlap or t.junction_claim == KEY
		if pd.bx == 6:
			crossed = true
		for t in [c, n, bus]:
			if t.junction_claim == KEY:
				claims[t] = true
		if claims.size() == 3 and crossed:
			break
	check(crossed and not overlap and max_ped_step < 0.08, "rigged pedestrian traverses zebra without conflicting vehicle entry")
	check(claims.size() == 3, "all three real models served after crosswalk clears")
	check(not c._wheels.is_empty() and not (c._wheels[0] as Node3D).basis.is_equal_approx(wheel_before),
		"real NPC wheels turn while moving")
	tr.free()
	print("CITYMODELS failures=", errors)
	quit(1 if errors else 0)
