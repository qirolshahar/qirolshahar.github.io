class_name Traffic
extends Node3D
## City life near the player: traffic lights at every crossing, cars that drive by the rules and pedestrians on the
## pavements. Cars and people are kept in a ring around the player; far ones are recycled to new spots.

const CYCLE := 36.0
const GREEN_TIME := 13.0
const AMBER_TIME := 3.0
const WALK_WINDOW := 6.0
## Each 18 s directional phase finishes with two seconds all-red.
## Pedestrians already on a zebra remain protected locally until they clear it.
## models that stay parked: show cars, a racing car, trucks too long for the lanes' turns
const NOT_DRIVEN := ["audi_q7_2015", "generic_sedan_1998", "volvo_ex30_2024", "fiat_ducato_2014"]
const TAXI_IDS := ["chevrolet_cobalt_2014", "daewoo_nexia_2", "toyota_corolla_2014"]
const VAN_IDS := ["mercedes_sprinter_2006", "iveco_daily_2019"]
const PEOPLE := ["rb_f05", "rb_m03", "rb_f06", "rb_m15", "rb_s1", "rb_f02", "rb_m07", "rb_p02", "rb_m02", "rb_f09",
	"rb_m17", "rb_f11", "rb_m05", "rb_f07", "rb_m14", "rb_p03", "rb_s2", "rb_g1"]

var light := false
var car_count := 30
var ped_count := 26
var cars: Array[TrafficCar] = []
var peds: Array[Ped] = []
var time := 0.0
var _mats := {}          ## "r0", "a0", "g0", "r1"... lamp materials per road axis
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
		car_count = Phone.CARS
		ped_count = Phone.PEOPLE
	_rng.randomize()
	_build_signals()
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
	for k in car_count:
		_new_pooled_car()
	if not _people.is_empty():
		for k in ped_count:
			var pd := Ped.new()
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
	_park_car(t)


func _park_car(t: TrafficCar) -> void:
	# (not PROCESS_MODE_DISABLED: that takes the body out of physics, and on return the physics state would
	# put the car back where it was parked)
	t.visible = false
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


# ---------------------------------------------------------------- traffic lights
## state of the lights for cars on roads along an axis: "g", "a" or "r"
func light_for(axis: int) -> String:
	var t := fposmod(time, CYCLE)
	var half := CYCLE / 2.0
	var local := t if axis == 0 else fposmod(t - half, CYCLE)
	if local < GREEN_TIME:
		return "g"
	if local < GREEN_TIME + AMBER_TIME:
		return "a"
	return "r"


## people may cross along an axis when the cars they walk across have red
func walk_allowed(axis: int) -> bool:
	return light_for(axis) == "g" and fposmod(time, CYCLE / 2.0) < WALK_WINDOW


func _lamp_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _build_signals() -> void:
	for ax in 2:
		_mats["r%d" % ax] = _lamp_mat(Color.RED)
		_mats["a%d" % ax] = _lamp_mat(Color.ORANGE)
		_mats["g%d" % ax] = _lamp_mat(Color.GREEN)
		_mats["h%d" % ax] = _lamp_mat(Color.RED)     # don't walk
		_mats["w%d" % ax] = _lamp_mat(Color.WHITE)   # walk
	var poles: Array = []
	var body := StaticBody3D.new()
	add_child(body)
	for i in City.NB + 1:
		for j in City.NB + 1:
			var c := Vector3(City.gl(i), 0, City.gl(j))
			for ax in 2:
				for d in [-1, 1]:
					# the approach must be a road inside the city
					var idx := i if ax == 0 else j
					if idx - d < 0 or idx - d > City.NB:
						continue
					var fwd := TrafficCar.fwd_of(ax, d)
					var right := Vector3(0, 0, d) if ax == 0 else Vector3(-d, 0, 0)
					# a mast arm on the far right corner, reaching back over the lanes towards the waiting cars
					var base := c + fwd * (City.RH + 0.9) + right * (City.RH + 0.9) + Vector3(0, City.SIDEWALK_H, 0)
					base = City.lift(base)
					var xf := Transform3D(Basis.looking_at(fwd, Vector3.UP), base)
					poles.append([xf, ax])
					var cs := CollisionShape3D.new()
					var sh := CylinderShape3D.new()
					sh.radius = 0.2
					sh.height = 7.0
					cs.shape = sh
					cs.position = base + Vector3(0, 3.5, 0)
					body.add_child(cs)
	# v117: a mast is one mesh with its lenses, all masts of a block are one draw (it was six: four materials, two lots of
	# lenses). Every lens picks its colour from the shared table by its own number and its mast's road.
	_lens_mat = StreetKit.kit_mat()
	_lens_keys = ["r0", "a0", "g0", "h0", "w0", "r1", "a1", "g1", "h1", "w1"]
	_mm_masts(StreetKit.signal_mesh(), poles)
	_update_lamps()


var _lens_keys: Array = []
var _lens_mat: ShaderMaterial


## one MultiMesh per city block, drawn only near the camera
func _mm_masts(mesh: Mesh, items: Array) -> void:
	var by_chunk := {}
	for it in items:
		var k := City._chunk((it[0] as Transform3D).origin)
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(it)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true          # white: the light renderer takes the custom data for a colour when there is none
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(float(list[i][1]), 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 170.0 if light else 280.0
		mmi.visibility_range_end_margin = 20.0
		add_child(mmi)


func _update_lamps() -> void:
	if _mats.is_empty():
		return
	for ax in 2:
		var st := light_for(ax)
		(_mats["r%d" % ax] as StandardMaterial3D).albedo_color = Color(1, 0.08, 0.05) if st == "r" else Color(0.18, 0.03, 0.03)
		(_mats["a%d" % ax] as StandardMaterial3D).albedo_color = Color(1, 0.6, 0.05) if st == "a" else Color(0.18, 0.12, 0.02)
		(_mats["g%d" % ax] as StandardMaterial3D).albedo_color = Color(0.1, 1, 0.35) if st == "g" else Color(0.02, 0.15, 0.05)
		var walk := walk_allowed(ax)
		(_mats["h%d" % ax] as StandardMaterial3D).albedo_color = Color(0.15, 0.04, 0.02) if walk else Color(1, 0.35, 0.08)
		(_mats["w%d" % ax] as StandardMaterial3D).albedo_color = Color(0.9, 0.95, 1.0) if walk else Color(0.06, 0.07, 0.08)
	if _lens_mat:
		var cols := PackedColorArray()
		for k in _lens_keys:
			cols.append((_mats[k] as StandardMaterial3D).albedo_color)
		_lens_mat.set_shader_parameter("cols", cols)


# ---------------------------------------------------------------- spawning
func _spawn_car(focus: Vector3, look: Vector3, near_ok: bool) -> TrafficCar:
	for attempt in 30:
		var ax := _rng.randi() % 2
		# Sample the local road grid first rather than throwing most of
		# the attempts across the entire 1 km city. This refills the
		# visible neighbourhood reliably without increasing car_count.
		var road_coord := focus.z if ax == 0 else focus.x
		var along_coord := focus.x if ax == 0 else focus.z
		var ln := clampi(roundi((road_coord - City.ORG) / City.PITCH) + _rng.randi_range(-3, 3), 0, City.NB)
		var d := 1 if _rng.randf() < 0.5 else -1
		var seg := clampi(floori((along_coord - City.ORG) / City.PITCH) + _rng.randi_range(-3, 3), 0, City.NB - 1)
		var along := City.gl(seg) + City.RH + 7.0 + _rng.randf() * (City.PITCH - 2.0 * City.RH - 14.0)
		var pos := TrafficCar.lane_pos(ax, ln, d, along)
		var dist := pos.distance_to(Vector3(focus.x, 0, focus.z))
		var far := 200.0 if light else 260.0
		if dist < 12.0 or dist > far or (not near_ok and (dist < 90.0 or (dist < 160.0 and (pos - focus).dot(look) > 0.0))):
			continue
		var clear := true
		for o in cars:
			if o.where.distance_to(pos) < 14.0:
				clear = false
				break
		if not clear:
			continue
		if _car_pool.is_empty():
			return null
		var t: TrafficCar = _car_pool.pop_at(_rng.randi() % _car_pool.size())
		t.visible = true
		t.place(ax, ln, d, along)
		cars.append(t)
		return t
	return null


func _spawn_ped(focus: Vector3, look: Vector3, near_ok: bool) -> void:
	if _ped_pool.is_empty():
		return
	for attempt in 20:
		var bx := clampi(int(floor((focus.x - City.ORG) / City.PITCH)) + _rng.randi_range(-2, 2), 0, City.NB - 1)
		var bz := clampi(int(floor((focus.z - City.ORG) / City.PITCH)) + _rng.randi_range(-2, 2), 0, City.NB - 1)
		var pp := _rng.randf() * 4.0 * Ped.side_len()
		var pos := Ped.ring_pos(bx, bz, pp)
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
		pd.place(bx, bz, pp, 1 if _rng.randf() < 0.5 else -1)
		peds.append(pd)
		# now and then two friends (two men or two women) stand talking on the pavement
		if _rng.randf() < 0.14:
			for k in _ped_pool.size():
				var q: Ped = _ped_pool[k]
				if q.female != pd.female:
					continue
				_ped_pool.remove_at(k)
				q.place(bx, bz, pp + 1.05, -pd.dir)
				q._lane = pd._lane
				q.position = Ped.ring_pos(bx, bz, q.p, q._lane)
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
	var prev_x := light_for(0)
	var prev_z := light_for(1)
	var prev_walk_x := walk_allowed(0)
	var prev_walk_z := walk_allowed(1)
	time += dt
	if light_for(0) != prev_x or light_for(1) != prev_z or walk_allowed(0) != prev_walk_x or walk_allowed(1) != prev_walk_z:
		_update_lamps()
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
		var cc: Car = c
		var at := cc.global_position
		if at.distance_squared_to(focus) < 90000.0:
			ob_p.append(at)
			ob_r.append(cc.length * 0.5)
			ob_w.append(cc.half_width)
			ob_o.append(cc)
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
		if pd.state not in ["knocked","dead"]:
			ob_p.append(pd.position)
			ob_r.append(0.4)
			ob_w.append(0.4)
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
	for i in range(cars.size() - 1, -1, -1):
		var t := cars[i]
		if not planes.is_empty():
			var awake := t.where.distance_squared_to(focus) < 1600.0 or seen(planes, t.where + Vector3(0, 0.8, 0), t.length * 0.5 + 4.0)
			if awake and t.asleep:
				t.wake()
				t._apply(Vector3(t.where.x, 0.0, t.where.z), t._fwd)
				t.reset_physics_interpolation()
			elif not awake and not t.asleep:
				t.asleep = true
		var pos := t.where
		t.stand_off(pos.distance_squared_to(cpos) > (1600.0 if not t.far_off else 1369.0) and cam0 != null)
		# v117: it looks ahead every other step (every sixth when nobody can see it), every step when the road is not
		# clear; in between it counts down the free road it saw
		if t.free_road < 14.0 or (i + _turn) % (6 if t.asleep else 2) == 0:
			var fwd := t.forward()
			var fx := fwd.x
			var fz := fwd.z
			var gap := 1e9
			var half := t.length * 0.5
			for k in ob_p.size():
				var o := ob_p[k]
				var rx := o.x - pos.x
				var rz := o.z - pos.z
				var ahead := rx * fx + rz * fz
				if ahead <= 0.0 or ahead > 40.0:
					continue
				var wide := t.half_width + ob_w[k] + (0.65 if t.turning else 0.15)
				if absf(o.y - pos.y) > 3.5 or absf(rx * fz - rz * fx) > wide:
					continue
				var other = ob_o[k]
				if other == t:
					continue
				gap = minf(gap, ahead - half - ob_r[k])
			t.free_road = gap
		else:
			t.free_road -= t.speed * dt
		t.gap = t.free_road
	# All gaps and junction permissions are based on one position snapshot,
	# not the order in which individual cars happen to update.
	_control_junctions(ob_p, ob_r, ob_w, ob_o)
	for i in range(cars.size() - 1, -1, -1):
		var t := cars[i]
		var pos := t.where
		var alive := t.tick(dt, light_for(t.axis))
		if not alive or pos.distance_to(focus) > far:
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
		var alive := pd.tick(dt, _can_ped_cross.bind(pd), near_cam,in_view)
		# Report the collision once; a body already down must not trigger it each tick.
		if player_car and pd.state not in ["knocked","dead"]:
			var local := player_car.global_transform.affine_inverse() * pd.position
			if absf(local.x) < player_car.half_width + 0.35 and absf(local.z) < player_car.length * 0.5 + 0.35 \
					and local.y > -1.0 and local.y < 2.0 and player_car.linear_velocity.length() > 3.0:
				pd.knock(player_car.linear_velocity)
				emit_signal("ped_hit", pd.position)
		if not alive or d > 150.0:
			peds.remove_at(i)
			_park_ped(pd)
	us_peds += Time.get_ticks_usec() - t_peds


## Local safety interlock: conflicting manoeuvres cannot share a
## junction, but opposite straight lanes can go together. A crossing
## pedestrian remains protected until they clear the zebra.
var _junction_owners := {}
var _ped_crossings := {}
var _ped_starts := {}


func _control_junctions(ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> void:
	_junction_owners.clear()
	_ped_crossings.clear()
	_ped_starts.clear()
	for t in cars:
		t.junction_permit = false
		if t.junction_claim != TrafficCar.NO_JUNCTION:
			_add_owner(t.junction_claim, t)
			t.junction_permit = true
	for pd in peds:
		if pd.state == "cross":
			_ped_crossings[pd.crossing_key()] = true
	# A waiting group gets priority at the beginning of its walk phase,
	# provided no driver has already committed to the junction.
	for pd in peds:
		if pd.state == "wait" and walk_allowed(pd._cross_axis):
			var key := pd.crossing_key()
			if not _junction_owners.has(key) and _crosswalk_clear(pd, ob_p, ob_r, ob_o):
				_ped_crossings[key] = true
				_ped_starts[pd] = true
	var candidates := {}
	var grip := clampf(Car.grip_k, 0.7, 1.0)
	for t in cars:
		if t.turning or t.junction_claim != TrafficCar.NO_JUNCTION:
			continue
		var j := t.next_junction()
		if j < 0 or j > City.NB:
			continue
		var key := t.junction_key(j)
		if _ped_crossings.has(key):
			continue
		var dist := t.stop_distance(j)
		# Look far enough ahead to keep cruising if the road is clear;
		# a car waiting far away must not reserve the whole junction.
		if dist > minf(36.0, maxf(10.0, t.speed * t.speed / (6.5 * grip) + 4.0)):
			continue
		if not t.may_enter(light_for(t.axis), dist, grip) or t.gap < maxf(0.0, dist) + TrafficCar.FOLLOW_SPACE:
			continue
		var route := t.plan_junction(j)
		if route.is_empty():
			continue
		if not _exit_clear(t, key, route, ob_p, ob_r, ob_w, ob_o):
			# A prolonged stationary queue can choose another legal exit
			# before it has committed. Do not drive through a blocked car.
			if t.junction_wait < 7.0:
				continue
			var alternate: Array = []
			for option in t.junction_routes(j):
				var next: Array = (option as Array).slice(0, 3)
				if next != route and _exit_clear(t, key, next, ob_p, ob_r, ob_w, ob_o):
					alternate = next
					break
			if alternate.is_empty():
				continue
			t._planned = alternate
		# Nearest front car, with a small wait bonus so one stream does
		# not starve the opposite approach in a crowded intersection.
		var score := dist - minf(30.0, t.junction_wait) * 0.35
		if not candidates.has(key):
			candidates[key] = []
		(candidates[key] as Array).append([score, t])
	for key in candidates:
		var list: Array = candidates[key]
		list.sort_custom(func(a, b): return a[0] < b[0])
		for item in list:
			var t: TrafficCar = item[1]
			if _compatible_junction(key, t):
				t.junction_permit = true
				_add_owner(key, t)


func _add_owner(key: Vector2i, t: TrafficCar) -> void:
	if not _junction_owners.has(key):
		_junction_owners[key] = []
	(_junction_owners[key] as Array).append(t)


func _compatible_junction(key: Vector2i, t: TrafficCar) -> bool:
	var owners: Array = _junction_owners.get(key, [])
	if owners.is_empty():
		return true
	if owners.size() > 1 or t._planned.is_empty() or t._planned[0] != t.axis or t._planned[2] != t.dir:
		return false
	var other: TrafficCar = owners[0]
	# The claim records the incoming lane even after the leading car's
	# body has begun to exit. Before it commits, use its planned route.
	if other.junction_claim == key:
		return other.claim_straight and other.claim_axis == t.axis and other.claim_dir == -t.dir
	return not other._planned.is_empty() and other._planned[0] == other.axis and other._planned[2] == other.dir and other.axis == t.axis and other.dir == -t.dir


## Never enter a box whose selected exit already has a queue spilling into
## it. At least a complete vehicle plus following space must fit beyond
## the zebra. Adjacent/oncoming lanes and parked cars at the kerb are not
## considered blockers unless their bodies actually overlap this lane.
func _exit_clear(t: TrafficCar, key: Vector2i, route: Array, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_w: PackedFloat32Array, ob_o: Array) -> bool:
	var ax: int = route[0]
	var ln: int = route[1]
	var d: int = route[2]
	var centre := City.gl(key.x if ax == 0 else key.y)
	var start := TrafficCar.lane_pos(ax, ln, d, centre)
	var fwd := TrafficCar.fwd_of(ax, d)
	var end := City.RH + TrafficCar.STOP_OFFSET + t.length + TrafficCar.FOLLOW_SPACE
	for k in ob_p.size():
		if ob_o[k] == t:
			continue
		var rel := ob_p[k] - start
		var along := rel.dot(fwd)
		if along + ob_r[k] < City.RH or along - ob_r[k] > end:
			continue
		if absf(rel.x * fwd.z - rel.z * fwd.x) < t.half_width + ob_w[k] + 0.15:
			return false
	return true


## Do not step out in front of a physical vehicle occupying (or driving
## toward) the actual zebra. The player may ignore the lights, so also
## consider its velocity. NPC turn claims already handle moving traffic.
func _crosswalk_clear(pd: Ped, ob_p: PackedVector3Array, ob_r: PackedFloat32Array, ob_o: Array) -> bool:
	if pd._cross_points.size() < 2:
		return true
	var a := pd._cross_points[0]
	var b := pd._cross_points[1]
	var path := b - a
	path.y = 0.0
	var line := path.normalized()
	for k in ob_p.size():
		if ob_r[k] < 1.0 or absf(ob_p[k].y - City.rise(ob_p[k])) > 4.0:
			continue
		var rel := ob_p[k] - a
		var along := rel.dot(line)
		if along < -ob_r[k] or along > path.length() + ob_r[k]:
			continue
		var lateral := rel.x * line.z - rel.z * line.x
		if absf(lateral) < ob_r[k] + 1.7:
			return false
		if ob_o[k] is Car:
			var v: Vector3 = (ob_o[k] as Car).linear_velocity
			var toward := v.x * line.z - v.z * line.x
			if lateral * toward < 0.0 and absf(lateral + toward * 1.3) < ob_r[k] + 1.7:
				return false
	return true


func _can_ped_cross(axis: int, pd: Ped) -> bool:
	var key := pd.crossing_key()
	return walk_allowed(axis) and _ped_starts.has(pd) and not _junction_owners.has(key)


## Same-direction pavement users slow gently behind the walker ahead.
## Only update every third step; sideways passing happens in separate
## walking lanes and the speed factor is smoothed by Ped itself.
func _update_ped_spacing() -> void:
	if _turn % 3 != 0:
		return
	var blocks := {}
	for pd in peds:
		pd.follow_pace = 1.0
		if pd.state in ["cross", "knocked", "dead"]:
			continue
		var key := Vector2i(pd.bx, pd.bz)
		if not blocks.has(key):
			blocks[key] = []
		(blocks[key] as Array).append(pd)
	for group in blocks.values():
		for pd: Ped in group:
			if pd.state != "walk":
				continue
			for other: Ped in group:
				if other == pd or absf(other._lane - pd._lane) > 0.7:
					continue
				var ahead := fposmod((other.p - pd.p) * pd.dir, 4.0 * Ped.side_len())
				if ahead < 2.0:
					pd.follow_pace = minf(pd.follow_pace, clampf((ahead - 0.65) / 1.35, 0.0, 1.0))


signal ped_hit(at: Vector3)


## gunfire or a crash at pos: the people near enough to hear it run
func panic(pos: Vector3, radius := 40.0) -> void:
	for pd in peds:
		if pd.position.distance_to(pos) < radius:
			pd.flee(pos)


func take(t: TrafficCar) -> void:
	cars.erase(t)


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
