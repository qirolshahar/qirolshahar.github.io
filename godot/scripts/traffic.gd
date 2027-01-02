class_name Traffic
extends Node3D
## City life near the player: cars that drive Samarkand's streets by the rules and pedestrians on its pavements. Cars and
## people are kept in a ring around the player; far ones are recycled to new spots.

## models that stay parked: show cars, a racing car, trucks too long for the lanes' turns
const NOT_DRIVEN := ["audi_q7_2015", "generic_sedan_1998", "volvo_ex30_2024", "fiat_ducato_2014"]
const TAXI_IDS := ["chevrolet_cobalt_2014", "daewoo_nexia_2", "toyota_corolla_2014"]
const VAN_IDS := ["mercedes_sprinter_2006", "iveco_daily_2019"]
const PEOPLE := ["rb_f05", "rb_m03", "rb_f06", "rb_m15", "rb_f02", "rb_m07", "rb_m02", "rb_f09",
	"rb_m17", "rb_f11", "rb_m05", "rb_f07", "rb_m14"]           # (nobody in uniform: the police have their own people, police.gd)

var light := false
var car_count := 30
var ped_count := 26
var cars: Array[TrafficCar] = []
var peds: Array[Ped] = []
var time := 0.0
var net: RoadNet
var _people: Array = []
var _car_scenes := {}    ## model id -> PackedScene, all loaded up front
var _models: Array = []    ## the same models, each as often as it should be met
var _car_pool: Array[TrafficCar] = []   ## built at start, parked out of sight; spawning reuses them
var _ped_pool: Array[Ped] = []
const AWAY := Vector3(0, -400, 0)
var _rng := RandomNumberGenerator.new()
var _refill := 2.0


# Overlap high resolution scene loading with city construction. Instantiate on the main thread.
var _requested_people := {}

func prefetch_people() -> void:
	for n in PEOPLE:
		var path := "res://assets/people/%s.glb" % n
		if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			_requested_people[path] = true


func setup(is_light: bool) -> void:
	light = is_light
	# a busier street: more cars and people, kept closer to the player so the cost stays about the same
	car_count = 22 if light else 40
	ped_count = 22 if light else 44
	if Phone.on():
		car_count = Phone.cars()
		ped_count = Phone.people()
	_rng.randomize()
	net = (get_parent().city as City).net
	var names: Array = PEOPLE.slice(0, (5 if Phone.on() else 8) if light else PEOPLE.size())
	for n in names:
		var path := "res://assets/%s/%s.glb" % ["people_sd" if is_light else "people", n]
		var sc: PackedScene
		if _requested_people.erase(path):
			sc = ResourceLoader.load_threaded_get(path) as PackedScene
		if sc == null:
			sc = load(path) as PackedScene
		if sc:
			_people.append(sc)
	# everything is created now, while loading, instead of in the middle of play (that is what made frames hitch)
	for id in Car.todays(get_parent().CAR_IDS, is_light, false):
		if not (id in NOT_DRIVEN or _car_scenes.has(id)):
			var cs := load("res://assets/vehicles/" + id + ".glb") as PackedScene
			if cs:
				_car_scenes[id] = cs
	# the usual ones come twice as often as the rest
	_models = _car_scenes.keys()
	_models.append_array(_models.filter(func(id): return id in Car.USUAL and id != "mercedes_sprinter_2006"))
	if OS.get_environment("QS_VANS") == "1":          # (for the jam check: only wide ones, the worst case on narrow streets)
		_models = _models.filter(func(id): return id in VAN_IDS)
	for k in car_count:
		_new_pooled_car()
	if not _people.is_empty():
		for k in ped_count:
			var pd := Ped.new()
			pd.net = net
			add_child(pd)
			pd.setup(_people[k % _people.size()])
			_park_ped(pd)


func _new_pooled_car() -> void:
	if _models.is_empty():
		return
	var id: String = _models[_rng.randi() % _models.size()]
	# some of the cars carry the owner's liveries: Qirol Taxi sedans, advert vans, an ambulance now and then
	var col := Car.AS_MADE
	var dress := ""
	var r := _rng.randf()
	if id in TAXI_IDS and r < 0.3:
		dress = "taxi"
		col = Color(0.93, 0.93, 0.91)
	elif id in VAN_IDS:
		if r < 0.15:
			dress = "amb"
		elif r < 0.75:
			dress = Livery.ADS[_rng.randi() % Livery.ADS.size()]
	var t := TrafficCar.make(id, col, _car_scenes[id], dress)
	add_child(t)
	Sitter.crew(t, id, _people, _rng, dress == "taxi")
	t.net = net
	_park_car(t)


func _park_car(t: TrafficCar) -> void:
	# (not PROCESS_MODE_DISABLED: that takes the body out of physics, and on return the physics state would
	# put the car back where it was parked)
	t.visible = false
	t.collision_layer = 0                 # (it goes there in one tick: whatever it touches now must not be taken along)
	t.collision_mask = 0
	t.global_position = AWAY + Vector3(_car_pool.size() * 8.0, 0, 0)
	t.where = t.global_position
	_car_pool.append(t)


func _park_ped(pd: Ped) -> void:
	pd.visible = false
	pd.position = AWAY
	_ped_pool.append(pd)


## every pooled car and person, so they can be drawn once while loading (compiles their shaders up front)
func pooled() -> Array:
	var a: Array = []
	a.append_array(_car_pool)
	a.append_array(_ped_pool)
	return a


# ---------------------------------------------------------------- spawning
var _near_e: Array = []
var _near_p: Array = []
var _near_at := Vector3(1e9, 0, 0)


## the streets and pavements about the player, looked up again every 30 metres
func _look_round(focus: Vector3) -> void:
	if Vector2(focus.x - _near_at.x, focus.z - _near_at.z).length() < 30.0:
		return
	_near_at = focus
	_near_e.clear()
	_near_p.clear()
	for i: int in net.edges_near(focus, 200.0 if light else 250.0):
		var e := net.edges[i]
		if e.yard or e.dead or e.length < 24.0 or e.next.is_empty():
			continue
		# (a wide street carries more cars than an alley)
		for k in ceili(e.length / 60.0 * e.lanes.size() * maxf(e.rank, 1.0) * 0.7):
			_near_e.append(i)
	for i: int in net.paths_near(focus, 120.0):
		for k in ceili(net.paths[i].length / 50.0 * (1.5 if net.paths[i].rank >= 3 else 1.0)):
			_near_p.append(i)


func _spawn_car(focus: Vector3, look: Vector3, near_ok: bool) -> TrafficCar:
	_look_round(focus)
	if _car_pool.is_empty() or _near_e.is_empty():
		return null
	for attempt in 24:
		var i: int = _near_e[_rng.randi() % _near_e.size()]
		var e := net.edges[i]
		var s := _rng.randf_range(7.0, e.length - 14.0)
		var pos := net.at3(i, s)
		var dist := pos.distance_to(Vector3(focus.x, 0, focus.z))
		var far := 200.0 if light else 260.0
		if dist < 12.0 or dist > far or (not near_ok and (dist < 90.0 or (dist < 160.0 and (pos - focus).dot(look) > 0.0))):
			continue
		var clear := true
		for o in cars:
			if Vector2(o.where.x - pos.x, o.where.z - pos.z).length_squared() < 200.0:
				clear = false
				break
		# (nor on top of any other car there, or right before one that is under way: it would be thrown across the town)
		for c: Car in (get_tree().get_nodes_in_group(&"car") if clear else []):
			if Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length_squared() < (150.0 if c.freeze or c.linear_velocity.length_squared() < 1.0 else 2500.0):
				clear = false
				break
		if not clear:
			continue
		var t: TrafficCar = _car_pool.pop_at(_rng.randi() % _car_pool.size())
		t.collision_layer = 1
		t.collision_mask = 1
		t.visible = true
		t.place(i, s)
		cars.append(t)
		return t
	return null


func _spawn_ped(focus: Vector3, look: Vector3, near_ok: bool) -> void:
	_look_round(focus)
	if _ped_pool.is_empty() or _near_p.is_empty():
		return
	for attempt in 20:
		var k: int = _near_p[_rng.randi() % _near_p.size()]
		var pp := _rng.randf() * net.paths[k].length
		var flat := net.path_at(k, pp)
		var pos := Vector3(flat.x, City.hy(flat.x, flat.y), flat.y)
		var dist := pos.distance_to(focus)
		if dist < 3.0 or dist > 120.0 or (not near_ok and (dist < 45.0 or (dist < 90.0 and (pos - focus).dot(look) > 0.0))):
			continue
		# The initial fill also respects people already on the same pavement.
		var clear := true
		for other in peds:
			if other.position.distance_squared_to(pos) < 2.25:
				clear = false
				break
		if not clear:
			continue
		var pd: Ped = _ped_pool.pop_at(_rng.randi() % _ped_pool.size())
		pd.place(k, pp, 1 if _rng.randf() < 0.5 else -1)
		peds.append(pd)
		# now and then two friends (two men or two women) stand talking on the pavement
		if _rng.randf() < 0.14:
			for j in _ped_pool.size():
				var q: Ped = _ped_pool[j]
				if q.female != pd.female:
					continue
				_ped_pool.remove_at(j)
				q.place(k, clampf(pp + 1.05, 0.0, net.paths[k].length), -pd.dir)
				q._lane = pd._lane
				q.position = q.spot(q.p)
				q.reset_physics_interpolation()
				peds.append(q)
				var stay := _rng.randf_range(25.0, 50.0)
				for x in [pd, q]:
					x.state = "talk"
					x.talk_t = stay
				pd.mate = q
				q.mate = pd
				pd.leads = true
				break
		return


# ---------------------------------------------------------------- update
## focus: player position; look: camera forward; player_car: the car the player drives (or null);
## solids: other things cars must not drive into (positions)
## off-screen cars and people sleep (tests switch it off to compare)
var sleep_unseen := OS.get_environment("QS_NOSLEEP") == ""


static func _close(about: PackedVector3Array, p: Vector3) -> bool:
	for q in about:
		if q.distance_squared_to(p) < 2000.0:
			return true
	return false


## a ball at p with radius r is at least partly inside the camera's view
static func seen(planes: Array[Plane], p: Vector3, r: float) -> bool:
	for pl in planes:
		if pl.distance_to(p) > r:
			return false
	return true


var _turn := 0          ## which share of the cars looks ahead this step

## microseconds spent moving cars and people (read by the --hitch check)
var us_cars := 0
var us_peds := 0


func step(dt: float, focus: Vector3, look: Vector3, player_car: Car, hero_pos: Vector3, parked: Array) -> void:
	time += dt
	(get_parent().city as City).set_clock(time)
	var first := cars.is_empty() and peds.is_empty()
	# at most one new car and one new person a frame once play has started
	while cars.size() < car_count and not _car_pool.is_empty():
		if _spawn_car(focus, look, first) == null or not first:
			break
	while peds.size() < ped_count and not _ped_pool.is_empty():
		var before := peds.size()
		_spawn_ped(focus, look, first)
		if peds.size() == before or not first:
			break
	# a car the player took over is replaced, one build at a time, well after the fact
	if cars.size() + _car_pool.size() < car_count:
		_refill -= dt
		if _refill <= 0.0:
			_refill = 2.0
			_new_pooled_car()
	# what each car must keep clear of (packed: every car looks through it)
	_turn += 1
	var ob_p := PackedVector3Array()
	var ob_r := PackedFloat32Array()
	var ob_w := PackedFloat32Array()
	var ob_o: Array = []
	for o in cars:
		ob_p.append(o.where)
		ob_r.append(o.length * 0.5)
		ob_w.append(o.half_width)
		ob_o.append(o)
	for c in parked:
		if not is_instance_valid(c):
			continue
		var cc: Car = c
		var at := cc.global_position
		if at.distance_squared_to(focus) < 90000.0:
			ob_p.append(at)
			ob_r.append(cc.length * 0.5)
			ob_w.append(cc.half_width)
			ob_o.append(cc)
	for fc: TrafficCar in (get_parent().online.cars() if get_parent().online else []):
		ob_p.append(fc.where)                 # (a friend's car)
		ob_r.append(fc.length * 0.5)
		ob_w.append(fc.half_width)
		ob_o.append(fc)
	if player_car:
		ob_p.append(player_car.global_position)
		ob_r.append(player_car.length * 0.5)
		ob_w.append(player_car.half_width)
		ob_o.append(player_car)
	else:
		ob_p.append(hero_pos)
		ob_r.append(0.4)
		ob_w.append(0.4)
		ob_o.append(null)
	for pd in peds:
		# (nobody drives over somebody lying in the road either)
		var lies := pd.state == "knocked" or pd.state == "dead"
		ob_p.append(pd.position)
		ob_r.append(1.0 if lies else 0.4)
		ob_w.append(0.8 if lies else 0.4)
		ob_o.append(null)
	var t_cars := Time.get_ticks_usec()
	var far := 230.0 if light else 290.0
	# what the camera can see this step (a little wider than the screen, so nothing wakes up in view)
	var vp0 := get_viewport()
	var cam0 := vp0.get_camera_3d() if vp0 else null
	var planes: Array[Plane] = []
	if cam0 and sleep_unseen:
		planes = cam0.get_frustum()
	var cpos := cam0.global_position if cam0 else focus
	# (one that sleeps goes on in leaps, and would strike whatever it meets with the speed of the leap: near the police and
	# near any other car under way it is awake, seen or not)
	var about := PackedVector3Array()
	for c: Car in get_tree().get_nodes_in_group(&"car"):
		if not c.freeze and c.linear_velocity.length_squared() > 1.0:
			about.append(c.global_position)
	for i in range(cars.size() - 1, -1, -1):
		var t := cars[i]
		if not planes.is_empty():
			var awake := t.where.distance_squared_to(focus) < 1600.0 or _close(about, t.where) or seen(planes, t.where + Vector3(0, 0.8, 0), t.length * 0.5 + 4.0)
			if awake and t.asleep:
				t.wake()
				t._apply()
				t.reset_physics_interpolation()
			elif not awake and not t.asleep:
				t.asleep = true
		var pos := t.where
		t.stand_off(pos.distance_squared_to(cpos) > (1600.0 if not t.far_off else 1369.0) and cam0 != null)
		# v117: it looks ahead every other step (every sixth when nobody can see it), every step when the road is not
		# clear; in between it counts down the free road it saw
		if t.free_road < 14.0 or (i + _turn) % (6 if t.asleep else 2) == 0:
			t.free_road = _free_road(t, ob_p, ob_r, ob_w, ob_o)
		else:
			t.free_road -= t.speed * dt
		t.gap = t.free_road
	# All gaps and junction permissions are based on one position snapshot,
	# not the order in which individual cars happen to update.
	_control(ob_p, ob_r, ob_w, ob_o)
	_obs = [ob_p, ob_r, ob_w, ob_o]
	for i in range(cars.size() - 1, -1, -1):
		var t := cars[i]
		var pos := t.where
		var q := t.turn()
		t.siren = maxf(t.siren - dt, 0.0)
		var alive := t.tick(dt, _light_of(t, q) if q else "g")
		# (one that has stood for long where nobody looks starts somewhere else)
		if not alive or pos.distance_to(focus) > far or (t.stuck > 30.0 and t.asleep):
			cars.remove_at(i)
			_park_car(t)
	us_cars += Time.get_ticks_usec() - t_cars
	var t_peds := Time.get_ticks_usec()
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	_update_ped_spacing()
	var body_planes: Array[Plane] = planes
	if body_planes.is_empty() and cam:
		body_planes = cam.get_frustum()
	for i in range(peds.size() - 1, -1, -1):
		var pd := peds[i]
		var d := pd.position.distance_to(focus)
		var dc := pd.position.distance_to(cpos)
		var near_cam := cam != null and dc < 45.0
		if planes.is_empty():
			pd.anim_every = 3
		elif not seen(planes, pd.position + Vector3(0, 0.9, 0), 2.5):
			# behind the camera or off the side: the body still walks, the bones rest until it comes into view
			pd.anim_every = 0
			near_cam = false
		else:
			pd.anim_every = 3 if dc < 90.0 else 6
		var in_view:=true
		if pd.state in ["knocked","dead"] and not body_planes.is_empty():
			in_view=seen(body_planes,pd.position+Vector3.UP*0.6,2.5)
		var alive := pd.tick(dt, _can_ped_cross, near_cam,in_view)
		if not alive or d > 150.0:
			peds.remove_at(i)
			_park_ped(pd)
	us_peds += Time.get_ticks_usec() - t_peds


## metres of free road before a car, along the way it is going to take
func _free_road(t: TrafficCar, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> float:
	var pos := t.where
	var fwd := t.forward()
	var fx := fwd.x
	var fz := fwd.z
	t.behind = null
	t.soft = false
	var gap := 1e9
	var half := t.length * 0.5
	# is the way straight for as far as it has to look?
	var reach := minf(40.0, 12.0 + t.speed * 2.4)
	var end := t.way_at(t.d + reach)
	var ex := end.x - pos.x
	var ez := end.y - pos.z
	var straight := absf(ex * fz - ez * fx) < 0.45
	for k in ob_p.size():
		var o := ob_p[k]
		var rx := o.x - pos.x
		var rz := o.z - pos.z
		var ahead := rx * fx + rz * fz
		if ahead <= 0.0 or ahead > 40.0 or absf(o.y - pos.y) > 3.5:
			continue
		var off := absf(rx * fz - rz * fx)
		var wide := t.half_width + ob_w[k] + 0.15
		if straight:
			if off > wide:
				continue
		elif off > 24.0:
			continue
		if ob_o[k] == t:
			continue
		if t.speed < 0.3 and ob_o[k] is TrafficCar and is_same((ob_o[k] as TrafficCar).behind, t) and (ob_o[k] as TrafficCar).speed < 0.3 \
				and t.get_instance_id() < (ob_o[k] as TrafficCar).get_instance_id():
			continue                          # each waits for the other: this one goes first
		if wide > 2.05:
			# wide ones on a narrow street squeeze by each other and by the parked cars
			wide = 2.05
			if straight and off > wide:
				continue
		if not straight:
			# a bend: how near does the way itself pass?
			var p2 := Vector2(o.x, o.z)
			var i := t._index(t.d + half * 0.6)
			var best := 1e9
			while i < t.cum.size() - 1 and t.cum[i] < t.d + reach + 4.0:
				var a := t.pts[i]
				var b := t.pts[i + 1]
				var c := Geometry2D.get_closest_point_to_segment(p2, a, b)
				var r := c.distance_to(p2)
				# (a long body across the way is wider than it is)
				if r < wide + 0.1:
					best = t.cum[i] + a.distance_to(c) - t.d
					break
				i += 1
			if best > 1e8:
				continue
			var g := best - half - minf(ob_r[k], ob_w[k] + 1.0)
			if g < gap:
				gap = g
				t.behind = ob_o[k]
				t.soft = ob_o[k] == null and ob_r[k] < 0.5
			continue
		var g2 := ahead - half - ob_r[k]
		if g2 < gap:
			gap = g2
			t.behind = ob_o[k]
			t.soft = ob_o[k] == null and ob_r[k] < 0.5
	return gap


## Who may go over each crossing: cars whose ways across it do not meet can go together, others one after the other. The
## smaller street gives way, a left turn waits for those coming the other way, people on a zebra are let over.
var _owners := {}          ## crossing -> cars that have it
var _busy := {}            ## zebras with people on them, or about to step out
var _ped_starts := {}


func _control(ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> void:
	_owners.clear()
	_busy.clear()
	_ped_starts.clear()
	for t in cars:
		t.permit = false
		t.hold = 1e9
		if t.claimed and t.turn():
			_own(t.turn().cross, t)
			t.permit = true
	for pd in peds:
		if pd.zebra < 0:
			continue
		if pd.state == "cross":
			if not _busy.has(pd.zebra):
				_busy[pd.zebra] = []
			if _busy[pd.zebra] is Array:
				(_busy[pd.zebra] as Array).append(pd)
		elif pd.state == "wait" and net.walk_ok(pd.zebra, time) and _crosswalk_clear(pd, ob_p, ob_r, ob_o):
			_busy[pd.zebra] = true
			_ped_starts[pd] = true
		elif pd.state == "wait" and net.zebras[pd.zebra].lit < 0 and pd.waited > 0.8:
			_busy[pd.zebra] = true          # drivers see somebody waiting at the kerb and stop, if they still can
	var grip := clampf(Car.grip_k, 0.7, 1.0)
	var ask := {}
	for t in cars:
		for z: Array in t.zebras:
			var dz: float = z[0] - t.d - t.length * 0.5 - 2.6
			if dz > 34.0:
				break
			if dz > -1.0 and _on_zebra(t, z) and dz > t.speed * t.speed / (9.0 * grip) - 0.6:
				t.hold = maxf(dz, 0.0)
				break
		var q := t.turn()
		if q == null or not q.ctl or t.claimed:
			continue
		var dist := t.stop_distance()
		# Look far enough ahead to keep cruising if the road is clear;
		# a car waiting far away must not reserve the whole junction.
		if dist > minf(36.0, maxf(10.0, t.speed * t.speed / (6.5 * grip) + 4.0)):
			continue
		if not t.may_enter(_light_of(t, q), dist, grip) or t.gap < maxf(0.0, dist) + TrafficCar.FOLLOW_SPACE or t.hold < dist:
			continue
		if not _exit_clear(t, q, ob_p, ob_r, ob_w, ob_o):
			# A prolonged stationary queue can choose another legal exit
			# before it has committed. Do not drive through a blocked car.
			if t.wait < t.asked:
				t.asked = 0.0
			if t.wait > t.asked + 7.0:
				t.asked = t.wait
				t.rethink()
			continue
		if not ask.has(q.cross):
			ask[q.cross] = []
		(ask[q.cross] as Array).append([_rank(q) * 30.0 + dist - minf(30.0, t.wait) * 0.6 - (200.0 if t.wait > 20.0 else 0.0), t])
	for key: int in ask:
		var list: Array = ask[key]
		list.sort_custom(func(a, b): return a[0] < b[0])
		var next_up: Array = []                # those who have waited too long: nobody else may start across their way
		for item: Array in list:
			var t: TrafficCar = item[1]
			var q := t.turn()
			var ok := true
			for o: TrafficCar in _owners.get(key, []):
				var oq := o.turn()
				if oq and oq.from != q.from and _meet(q.line, oq.line, t.half_width + o.half_width + 0.5):
					ok = false
					break
			for o: TrafficCar in next_up:
				var oq := o.turn()
				if ok and oq.from != q.from and _meet(q.line, oq.line, t.half_width + o.half_width + 0.5):
					ok = false
			if ok and _rank(q) > 0 and t.wait < 14.0:
				ok = not _someone_comes(t, q)
			if ok:
				t.permit = true
				_own(key, t)
			elif t.wait > 20.0:
				next_up.append(t)


## is anyone on a zebra in this car's way: right before it, or coming towards it from up to a lane away? (Whoever has
## passed it, or is still far over on the other side of a wide street, does not hold it up)
func _on_zebra(t: TrafficCar, z: Array) -> bool:
	if not _busy.has(z[1]):
		return false
	if not _busy[z[1]] is Array:
		return true
	var p := t.way_at(z[0])
	var w := (t.way_at(z[0] + 1.0) - p).normalized()
	var side := Vector2(-w.y, w.x)
	for pd: Ped in _busy[z[1]]:
		var off := (Vector2(pd.position.x, pd.position.z) - p).dot(side)
		var to := pd._cross_points[pd._cross_points.size() - 1] - pd.position if not pd._cross_points.is_empty() else Vector3.ZERO
		var going := Vector2(to.x, to.z).dot(side)
		if absf(off) < t.half_width + 1.0 or (absf(off) < 6.5 and off * going < 0.0):
			return true
	return false


## who gives way to whom: 0 straight on or right along the bigger street, 1 left off it, 2 from the smaller street
func _rank(q: TrafficCar.Turn) -> int:
	return (2 if net.edges[q.from].phase == -2 else 0) + (1 if q.angle < -0.5 else 0)


## a car with the right of way that would be there within four seconds
func _someone_comes(t: TrafficCar, q: TrafficCar.Turn) -> bool:
	for o in cars:
		if o == t or o.claimed:
			continue
		var oq := o.turn()
		if oq == null or oq.cross != q.cross or oq.from == q.from or _rank(oq) >= _rank(q):
			continue
		var far := oq.d0 - o.d
		if far > 60.0 or (o.speed < 1.0 and far > 9.0) or far > o.speed * 4.0 + 4.0:
			continue
		if net.light_for(oq.from, time) != "r" and _meet(q.line, oq.line, t.half_width + o.half_width + 0.5):
			return true
	return false


static func _meet(a: PackedVector2Array, b: PackedVector2Array, near: float) -> bool:
	var n2 := near * near
	for i in range(1, a.size()):
		for j in range(1, b.size()):
			if a[i].distance_squared_to(b[j]) < n2:
				return true
			if Geometry2D.segment_intersects_segment(a[i - 1], a[i], b[j - 1], b[j]) != null:
				return true
	return false


func _own(key: int, t: TrafficCar) -> void:
	if not _owners.has(key):
		_owners[key] = []
	(_owners[key] as Array).append(t)


## Never enter a crossing whose selected exit already has a queue spilling into it: at least a complete vehicle plus
## following space must fit beyond it.
func _exit_clear(t: TrafficCar, q: TrafficCar.Turn, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> bool:
	return _exit_block(t, q, ob_p, ob_r, ob_w, ob_o) == -1


## who is in the way there: the number of the obstacle, -2 somebody on the zebra, -1 nobody
func _exit_block(t: TrafficCar, q: TrafficCar.Turn, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> int:
	for z: Array in t.zebras:
		if z[0] > q.d0 and z[0] < q.d1 + 12.0 and _on_zebra(t, z):
			return -2
	var a := net.at(q.to, q.s1, net.edges[q.to].lanes[q.lane])
	var w := net.way(q.to, q.s1 + 2.0)
	var end := t.length + TrafficCar.FOLLOW_SPACE + 1.5
	for k in ob_p.size():
		var rx := ob_p[k].x - a.x
		var rz := ob_p[k].z - a.y
		if rx * rx + rz * rz > 240.0 or ob_o[k] == t or absf(ob_p[k].y - t.where.y) > 4.0:
			continue
		var along := rx * w.x + rz * w.y
		if along + ob_r[k] < 0.0 or along - ob_r[k] > end:
			continue
		# (wide ones squeeze by each other on a narrow street, as in _free_road: or two vans waiting face to face at the
		# lights would each take the other for a queue in its way, for ever)
		if absf(rx * w.y - rz * w.x) < minf(t.half_width + ob_w[k] + 0.15, 2.05):
			if ob_o[k] is TrafficCar and (ob_o[k] as TrafficCar).speed > 4.0 and along > 2.0:
				continue                  # it is moving off
			return k
	return -1


## Do not step out in front of a physical vehicle occupying (or driving
## toward) the actual zebra. The player may ignore the lights, so also
## consider its velocity.
func _crosswalk_clear(pd: Ped, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_o: Array) -> bool:
	if pd._cross_points.size() < 2:
		return true
	var a := pd._cross_points[0]
	var b := pd._cross_points[1]
	var path := b - a
	path.y = 0.0
	var line := path.normalized()
	var lit: bool = net.zebras[pd.zebra].lit >= 0
	for k in ob_p.size():
		if ob_r[k] < 1.0 or absf(ob_p[k].y - a.y) > 4.0:
			continue
		var rel := ob_p[k] - a
		var along := rel.dot(line)
		if along < -ob_r[k] or along > path.length() + ob_r[k]:
			continue
		var lateral := rel.x * line.z - rel.z * line.x
		if absf(lateral) < ob_r[k] + 1.7:
			return false
		var v := Vector3.ZERO
		if ob_o[k] is Car:
			v = (ob_o[k] as Car).linear_velocity
		elif ob_o[k] is TrafficCar and not lit:
			v = (ob_o[k] as TrafficCar).forward() * (ob_o[k] as TrafficCar).speed
		else:
			continue
		var toward := v.x * line.z - v.z * line.x
		if lateral * toward < 0.0 and absf(lateral + toward * (1.3 if lit else 2.6)) < ob_r[k] + 1.7 + absf(toward) * (0.0 if lit else 1.3):
			return false
	return true


func _can_ped_cross(pd: Ped) -> bool:
	return pd.zebra < 0 or _ped_starts.has(pd)


## Same-direction pavement users slow gently behind the walker ahead.
## Only update every third step; sideways passing happens in separate
## walking lanes and the speed factor is smoothed by Ped itself.
func _update_ped_spacing() -> void:
	if _turn % 3 != 0:
		return
	var by := {}
	for pd in peds:
		pd.follow_pace = 1.0
		if pd.state in ["cross", "back", "knocked", "dead"]:
			continue
		if not by.has(pd.path):
			by[pd.path] = []
		(by[pd.path] as Array).append(pd)
	for group in by.values():
		for pd: Ped in group:
			if pd.state != "walk":
				continue
			for other: Ped in group:
				if other == pd or absf(other._lane - pd._lane) > 0.7:
					continue
				var ahead := (other.p - pd.p) * pd.dir
				if ahead > 0.0 and ahead < 2.0:
					pd.follow_pace = minf(pd.follow_pace, clampf((ahead - 0.65) / 1.35, 0.0, 1.0))


signal ped_hit(at: Vector3)            ## the player's car has thrown somebody down (Jostle)
signal ped_struck(at: Vector3)         ## some other car has


## gunfire or a crash at pos: the people near enough to hear it run
func panic(pos: Vector3, radius := 40.0) -> void:
	for pd in peds:
		if pd.position.distance_to(pos) < radius:
			pd.flee(pos)


func take(t: TrafficCar) -> void:
	cars.erase(t)
	_car_pool.erase(t)


## a traffic car the player is near enough to take over (or null)
func near_car(p: Vector3, max_d: float) -> TrafficCar:
	var best: TrafficCar = null
	var bd := max_d
	for t in cars:
		if t.has_meta("bus"):
			continue
		var d := t.where.distance_to(p) - t.half_width
		if d < bd:
			bd = d
			best = t
	return best


## what the crossing ahead shows a car; one with a siren right behind it goes all the same
func _light_of(t: TrafficCar, q: TrafficCar.Turn) -> String:
	return "g" if t.siren > 0.0 else net.light_for(q.from, time)


## (for the checks) what a standing car is waiting for, in words
func why(t: TrafficCar) -> String:
	var q := t.turn()
	var o := "%s street=%d stood=%.0f gap=%.1f hold=%.1f" % [t.where.snappedf(0.1), t.edge, t.stuck, minf(t.gap, 999.0), minf(t.hold, 999.0)]
	if t.gap < 30.0:
		o += " behind=%s" % (str((t.behind as Node3D).global_position.snappedf(0.1)) if t.behind is Node3D else "someone on foot")
	if q:
		o += " | crossing %d %d>%d ctl=%s light=%s rank=%d stop in %.1f permit=%s claimed=%s wait=%.0f exit_clear=%s" % [q.cross, q.from, q.to, q.ctl, net.light_for(q.from, time), _rank(q),
			t.stop_distance(), t.permit, t.claimed, t.wait, _exit_clear(t, q, _obs[0], _obs[1], _obs[2], _obs[3])]
		var k := _exit_block(t, q, _obs[0], _obs[1], _obs[2], _obs[3])
		if k >= 0:
			var a := net.at(q.to, q.s1, net.edges[q.to].lanes[q.lane])
			var w := net.way(q.to, q.s1 + 2.0)
			var r := Vector2(_obs[0][k].x - a.x, _obs[0][k].z - a.y)
			o += " exit held by %s at %s w=%.2f mine=%.2f side=%.2f along=%.1f" % [_obs[3][k].get_class() if _obs[3][k] is Object else str(_obs[3][k]), _obs[0][k].snappedf(0.1), _obs[2][k], t.half_width, absf(r.x * w.y - r.y * w.x), r.dot(w)]
			if _obs[3][k] is TrafficCar:
				o += " traffic street=%d facing=%.2f" % [(_obs[3][k] as TrafficCar).edge, Vector2((_obs[3][k] as TrafficCar).forward().x, (_obs[3][k] as TrafficCar).forward().z).dot(w)]
		for c: TrafficCar in _owners.get(q.cross, []):
			if c != t:
				o += " owner %s %d>%d v=%.1f stood=%.0f" % [c.where.snappedf(0.1), c.turn().from if c.turn() else -1, c.turn().to if c.turn() else -1, c.speed, c.stuck]
	if t.hold < 20.0:
		for z: Array in t.zebras:
			if _busy.has(z[1]):
				for pd in peds:
					if pd.zebra == z[1]:
						o += " zebra %d: %s at %s waited %.0f" % [z[1], pd.state, pd.position.snappedf(0.1), pd.waited]
				break
	return o


var _obs: Array = []
