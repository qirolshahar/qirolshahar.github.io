extends SceneTree
## Focused native regression for the actual Traffic.step, TrafficCar.tick,
## Ped.tick and RingTraffic.step used by Main. No city construction or meshes
## are needed for these deterministic route/permission checks.

const DT := 1.0 / 60.0
const J := 6
const KEY := Vector2i(J, J)
const HERE := Vector3(0, 10.5, 0)
const AWAY := Vector3(5000, 0, 5000)
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	print("CITYFLOW ", "PASS " if ok else "FAIL ", title)
	if not ok:
		failures += 1


func traffic() -> Traffic:
	var tr := Traffic.new()
	tr.car_count = 0
	tr.ped_count = 0
	tr.sleep_unseen = false
	root.add_child(tr)
	return tr


func vehicle(parent: Node, ax: int, ln: int, d: int, s_: float, speed_: float, cruise_: float) -> TrafficCar:
	var t := TrafficCar.new()
	parent.add_child(t)
	t.cruise = cruise_
	t.place(ax, ln, d, s_)
	t.speed = speed_
	return t


func add_car(tr: Traffic, ax: int, ln: int, d: int, distance: float, speed_: float, route: Array) -> TrafficCar:
	var a := City.gl(J) - d * (City.RH + TrafficCar.STOP_OFFSET + 2.25 + distance)
	var t := vehicle(tr, ax, ln, d, a, speed_, 11.5)
	t._planned_key = KEY
	t._planned = route
	tr.cars.append(t)
	tr.car_count = tr.cars.size()
	return t


func walker(tr: Traffic, bx: int, bz: int, corner: int) -> Ped:
	var pd := Ped.new()
	pd.model = Node3D.new()
	pd.add_child(pd.model)
	tr.add_child(pd)
	pd.speed = 0.9
	pd._pause_in = 999.0
	pd.place(bx, bz, Ped.side_len() * corner, 1)
	tr.peds.append(pd)
	tr.ped_count = tr.peds.size()
	return pd


func frame(tr: Traffic, parked: Array = []) -> void:
	tr.step(DT, HERE, Vector3.FORWARD, null, AWAY, parked)


func phase_and_stop() -> void:
	var tr := traffic()
	var overlap := false
	var all_red := 0
	for n in roundi(Traffic.CYCLE * 100.0):
		tr.time = n * 0.01
		var x := tr.light_for(0)
		var z := tr.light_for(1)
		if x != "r" and z != "r":
			overlap = true
		if x == "r" and z == "r":
			all_red += 1
	check(not overlap and all_red >= 390, "two all-red safety intervals; no simultaneous approach green/amber (%d steps)" % all_red)
	for ax in 2:
		for lamp in ["r", "a", "g", "h", "w"]:
			tr._mats["%s%d" % [lamp, ax]] = tr._lamp_mat(Color.WHITE)
	tr.time = Traffic.WALK_WINDOW - 0.005
	tr._update_lamps()
	var before: Color = tr._mats["w0"].albedo_color
	frame(tr)
	var after: Color = tr._mats["w0"].albedo_color
	check(before.r > 0.8 and after.r < 0.1 and tr.light_for(0) == "g", "pedestrian lamp extinguishes at walk-window change, even while vehicle signal stays green")
	tr.free()
	for hz in [30, 60, 120]:
		var t := vehicle(root, 0, J, 1, City.gl(J) - City.RH - TrafficCar.STOP_OFFSET - 2.25 - 0.03, 12.0, 12.0)
		t.tick(1.0 / float(hz), "r")
		check(t.stop_distance(J) >= -0.001 and not t.turning, "red stop bumper clamp at %d Hz (abrupt stop, margin %.3f m)" % [hz, t.stop_distance(J)])
		t.place(0, J, 1, City.gl(J) - City.RH - TrafficCar.STOP_OFFSET - 2.25)
		t.speed = 0.0
		for k in hz:
			t.tick(1.0 / float(hz), "a")
		check(t.speed < 0.001 and t.stop_distance(J) >= -0.001, "stationary driver never starts on yellow, %d Hz" % hz)
		t.free()


func conflicting_turns() -> void:
	var tr := traffic()
	tr.time = 0.0
	var a := add_car(tr, 0, J, 1, 3.0, 0.0, [1, J, -1])
	var b := add_car(tr, 0, J, -1, 3.0, 0.0, [0, J, -1])
	var claims := 0
	var both := false
	var a_got := false
	var b_got := false
	var first_clear := -1
	for n in 1800:
		frame(tr)
		claims = int(a.junction_claim == KEY) + int(b.junction_claim == KEY)
		both = both or claims > 1
		a_got = a_got or a.junction_claim == KEY
		b_got = b_got or b.junction_claim == KEY
		if a_got and a.junction_claim != KEY and first_clear < 0:
			first_clear = n
		if a_got and b_got and a.junction_claim != KEY and b.junction_claim != KEY:
			break
	check(a_got and b_got and not both and first_clear > 0, "opposing left-turn and straight both served with one clearance claim")
	print("CITYFLOW opposing_first_clear_s=", float(first_clear) * DT)
	tr.free()


func compatible_straight() -> void:
	var tr := traffic()
	var a := add_car(tr, 0, J, 1, 2.0, 0.0, [0, J, 1])
	var b := add_car(tr, 0, J, -1, 2.0, 0.0, [0, J, -1])
	var shared := false
	var min_side := INF
	for n in 60 * 12:
		frame(tr)
		if a.junction_claim == KEY and b.junction_claim == KEY:
			shared = true
			min_side = minf(min_side, absf(a.where.z - b.where.z) - a.half_width - b.half_width)
	check(shared and min_side > 2.5, "opposite compatible straight lanes can clear together (side clearance %.2f m)" % min_side)
	tr.free()


func blocked_exit_and_queue() -> void:
	var tr := traffic()
	var a := add_car(tr, 0, J, 1, 8.0, 7.0, [0, J, 1])
	var b := add_car(tr, 0, J, 1, 20.0, 10.0, [0, J, 1])
	var blocks: Array = []
	for opt in [[0, 1], [1, 1], [1, -1]]:
		var block := Car.new()
		root.add_child(block)
		block.freeze = true
		block.global_position = City.lift(TrafficCar.lane_pos(opt[0], J, opt[1], City.gl(J) + opt[1] * 19.0))
		blocks.append(block)
	var min_gap := INF
	var held := true
	# The front car must wait at the zebra and the rear car must never
	# become a ghost despite >9 seconds stuck (v204 ignored nearby NPCs).
	for n in 60 * 22:
		frame(tr, blocks)
		if n > 60:
			var gap := b.dir * (a.s - b.s) - (a.length + b.length) * 0.5
			min_gap = minf(min_gap, gap)
		held = held and a.junction_claim != KEY and b.junction_claim != KEY
	check(held and a.speed < 0.1 and b.speed < 0.1 and b.stuck > 9.0 and min_gap >= 2.45,
		"blocked exit, 22 s queue without ghosts or rear overlap (gap %.2f m, stopped %.1f s)" % [min_gap, b.stuck])
	for block in blocks:
		block.free()
	# Green on the next cycle. Vehicles must recover without a teleport.
	var entered := false
	var entered_b := false
	for n in 60 * 35:
		frame(tr)
		entered = entered or a.junction_claim == KEY
		entered_b = entered_b or b.junction_claim == KEY
		if entered and entered_b:
			break
	check(entered and entered_b, "unblocked queue recovers; both vehicles get their turn")
	tr.free()


func reroute() -> void:
	var tr := traffic()
	var a := add_car(tr, 0, J, 1, 4.0, 0.0, [0, J, 1])
	var block := Car.new()
	root.add_child(block)
	block.freeze = true
	block.global_position = City.lift(TrafficCar.lane_pos(0, J, 1, City.gl(J) + 19.0))
	var took_alternative := false
	for n in 60 * 15:
		frame(tr, [block])
		if a.turning and a._next[0] == 1:
			took_alternative = true
			break
	check(took_alternative, "prolonged blocked straight exit reroutes before entering junction")
	block.free()
	tr.free()


func pedestrian_clearance() -> void:
	var tr := traffic()
	var p := walker(tr, J - 1, J, 1)
	p.prepare_crossing(J, J, 0)
	var t := add_car(tr, 1, J, -1, 2.0, 0.0, [1, J, -1])
	var started := false
	var crossed := false
	var conflict := false
	var pedestrian_green_overlap := false
	var max_step := 0.0
	var worst_stripe := 0.0
	var passed_after := false
	for n in 60 * 33:
		var old := p.position
		frame(tr)
		if p.state == "cross":
			started = true
			if tr.light_for(1) == "g":
				pedestrian_green_overlap = true
			conflict = conflict or t.junction_claim == KEY
			max_step = maxf(max_step, Vector2(p.position.x - old.x, p.position.z - old.z).length())
			if not p._on_pavement():
				worst_stripe = maxf(worst_stripe, absf(p.position.z - (City.gl(J) + City.RH + 2.2)))
		elif started:
			crossed = true
		if crossed and t.junction_claim == KEY:
			passed_after = true
			break
	check(started and crossed and passed_after and pedestrian_green_overlap and not conflict,
		"late-clearing pedestrian protected even after perpendicular green; car proceeds when clear")
	check(worst_stripe <= 0.65 and max_step < 0.06,
		"walker follows actual zebra (centre offset %.2f m, max one-frame movement %.3f m)" % [worst_stripe, max_step])
	# A panic on the roadway does not teleport the walking character.
	p.place(J - 1, J, Ped.side_len(), 1)
	p.prepare_crossing(J, J, 0)
	p.state = "cross"
	for k in 60 * 7:
		p.tick(DT, func(_axis): return true, false)
	var old := p.position
	p.flee(Vector3(-40, 12, 8))
	check(p.state == "cross" and p.position.distance_to(old) < 0.001, "panic midway preserves real pedestrian position")
	for k in 60 * 12:
		p.tick(DT, func(_axis): return true, false)
		if p.state == "flee":
			break
	check(p.state == "flee" and p._on_pavement(), "panicked pedestrian completes zebra then runs along pavement")
	tr.free()


func pedestrian_obstacle_and_spacing() -> void:
	var tr := traffic()
	var p := walker(tr, J - 1, J, 1)
	p.prepare_crossing(J, J, 0)
	var blocker := Car.new()
	root.add_child(blocker)
	blocker.freeze = true
	blocker.global_position = City.lift(Vector3(2.6, 0, City.RH + 2.2))
	for i in 40:
		tr.step(DT, HERE, Vector3.FORWARD, blocker, AWAY, [])
	check(p.state == "wait", "pedestrian looks for a physical vehicle occupying the zebra")
	blocker.global_position = AWAY
	for i in 10:
		tr.step(DT, HERE, Vector3.FORWARD, blocker, AWAY, [])
	check(p.state == "cross", "pedestrian sets off after physical obstacle clears during walk phase")
	blocker.free()
	p.place(J - 1, J, 2.0, 1)
	var other := walker(tr, J - 1, J, 0)
	other.place(J - 1, J, 2.8, 1)
	tr._turn = 3
	tr._update_ped_spacing()
	check(p.follow_pace < 0.2 and other.follow_pace > 0.9, "same-direction walker slows behind a nearby pedestrian")
	other.place(J - 1, J, 2.8, -1)
	tr._update_ped_spacing()
	check(p.follow_pace > 0.9 and absf(p._lane - other._lane) > 1.3, "opposite-direction pedestrian uses separate passing lane")
	tr.free()


func ring_following() -> void:
	var rg := RingTraffic.new()
	root.add_child(rg)
	var r := 1000.0 / TAU
	for i in 500:
		var a := TAU * i / 500.0
		rg.pts.append(Vector3(cos(a) * r, 10, sin(a) * r))
	rg.total = 1000.0
	rg.near = 900.0
	rg._active = true
	var lead := TrafficCar.new()
	var follow := TrafficCar.new()
	rg.add_child(lead)
	rg.add_child(follow)
	var one := {"car": lead, "s": 50.0, "lane": 0, "dir": 1, "speed": 10.0, "cruise": 10.0, "live": true}
	var two := {"car": follow, "s": 20.0, "lane": 0, "dir": 1, "speed": 24.0, "cruise": 24.0, "live": true}
	rg.items = [one, two]
	rg._place(one)
	rg._place(two)
	var min_gap := INF
	for i in 60 * 25:
		rg.step(DT, rg.pts[0], null)
		min_gap = minf(min_gap, rg._following_gap(two, 1))
	check(min_gap >= 2.45 and absf(two.speed - one.speed) < 0.5,
		"highway faster follower settles safely behind slower leader (min %.2f m, final %.2f/%.2f m/s)" % [min_gap, two.speed, one.speed])
	rg.free()


func timing() -> void:
	var tr := traffic()
	seed(204)
	for i in 40:
		var ax := i % 2
		var ln := 4 + (i / 4) % 5
		var d := 1 if i % 4 < 2 else -1
		var along := City.gl(4 + (i / 20) * 2) + 25.0 + float(i % 4) * 9.0
		var t := vehicle(tr, ax, ln, d, along, 8.0, 10.0 + (i % 3))
		tr.cars.append(t)
	tr.car_count = 40
	tr.light = false
	for i in 44:
		var pd := walker(tr, 4 + i % 5, 4 + (i / 5) % 5, i % 4)
		pd.p += i % 3 * 2.0
		pd.position = Ped.ring_pos(pd.bx, pd.bz, pd.p, pd._lane)
	var peak := 0
	var sum := 0
	var steps := 60 * 10
	for i in steps:
		var start := Time.get_ticks_usec()
		tr.step(DT, HERE, Vector3.FORWARD, null, AWAY, [])
		var elapsed := Time.get_ticks_usec() - start
		peak = maxi(peak, elapsed)
		sum += elapsed
	# Logic-only CPU sample (no models/rendering): not a desktop FPS claim.
	print("CITYFLOW logic_only 40 cars/44 peds, avg_us=", sum / steps, " peak_us=", peak, " remaining=", tr.cars.size(), "/", tr.peds.size())
	tr.free()


func run() -> void:
	seed(204)
	Car.grip_k = 1.0
	phase_and_stop()
	conflicting_turns()
	compatible_straight()
	blocked_exit_and_queue()
	reroute()
	pedestrian_clearance()
	pedestrian_obstacle_and_spacing()
	ring_following()
	timing()
	print("CITYFLOW failures=", failures)
	quit(1 if failures else 0)
