class_name Traffic
extends Node3D
## City life near the player: traffic lights at every crossing, cars that drive by the rules and pedestrians on the
## pavements. Cars and people are kept in a ring around the player; far ones are recycled to new spots.

const CYCLE := 32.0
const CAR_IDS := ["chevrolet_cobalt_2014", "chevrolet_cobalt_2014", "toyota_corolla_2014", "generic_sedan_2003",
	"generic_sedan_1999", "tesla_model3_2017", "hyundai_tucson_2015", "dacia_duster_2010", "generic_hatchback_2011",
	"generic_sedan_1995", "hyundai_ioniq_5_2022", "volvo_ex30_2024", "mercedes_sprinter_2006", "generic_compact_2007",
	"bmw_x4_2014", "audi_q7_2015", "fiat_ducato_2014", "generic_sedan_1998",
	"daewoo_nexia_2", "daewoo_nexia_2", "chevrolet_malibu_2022", "chevrolet_tahoe_2007", "chevrolet_gentra", "chevrolet_gentra"]
const TAXI_IDS := ["chevrolet_cobalt_2014", "daewoo_nexia_2", "toyota_corolla_2014", "generic_sedan_2003", "generic_sedan_1999"]
const VAN_IDS := ["mercedes_sprinter_2006", "fiat_ducato_2014"]
const PEOPLE := ["rb_f05", "rb_m03", "rb_f06", "rb_m15", "rb_s1", "rb_f02", "rb_m10", "rb_p02", "rb_m02", "rb_f09",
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
	_rng.randomize()
	_build_signals()
	var names: Array = PEOPLE.slice(0, 8 if light else PEOPLE.size())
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
	for id in CAR_IDS:
		if not _car_scenes.has(id):
			var cs := load("res://assets/vehicles/" + id + ".glb") as PackedScene
			if cs:
				_car_scenes[id] = cs
	for k in car_count:
		_new_pooled_car()
	if not _people.is_empty():
		for k in ped_count:
			var pd := Ped.new()
			add_child(pd)
			pd.setup(_people[k % _people.size()])
			_park_ped(pd)


func _new_pooled_car() -> void:
	var id: String = CAR_IDS[_rng.randi() % CAR_IDS.size()]
	if not _car_scenes.has(id):
		return
	# some of the cars carry the owner's liveries: Qirol Taxi sedans, advert vans, an ambulance now and then
	var col: Color = Car.PAINTS[_rng.randi() % Car.PAINTS.size()]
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
		if dress != "":
			col = Color(0.94, 0.94, 0.93)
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
	if local < half - 3.0:
		return "g"
	if local < half:
		return "a"
	return "r"


## people may cross along an axis when the cars they walk across have red
func walk_allowed(axis: int) -> bool:
	return light_for(1 - axis) == "r" and fposmod(time, CYCLE / 2.0) < CYCLE / 2.0 - 5.0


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
	var lamps := {}
	for k in _mats:
		lamps[k] = []
	var lamp_pos := StreetKit.signal_lamps()
	var ped_pos := StreetKit.signal_ped_lamps()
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
					poles.append(xf)
					for li in 3:
						var key: String = ["r", "a", "g"][li] + str(ax)
						for p in lamp_pos[li]:
							(lamps[key] as Array).append(xf * Transform3D(Basis(), p))
					# walkers along the arm cross the road of the other axis
					var pax := 1 - ax
					(lamps["h%d" % pax] as Array).append(xf * Transform3D(Basis(), ped_pos[0]))
					(lamps["w%d" % pax] as Array).append(xf * Transform3D(Basis(), ped_pos[1]))
					var cs := CollisionShape3D.new()
					var sh := CylinderShape3D.new()
					sh.radius = 0.2
					sh.height = 7.0
					cs.shape = sh
					cs.position = base + Vector3(0, 3.5, 0)
					body.add_child(cs)
	_mm(StreetKit.signal_mesh(), null, poles, Vector3.ZERO)
	var lens := StreetKit.lens_mesh()
	var ped := StreetKit.ped_lens_mesh()
	# all lenses of a block in two draws (car lights, walk lights) instead of ten: one shared material whose colour
	# table changes with the lights, each lens picking its own lamp by number
	_lens_keys = _mats.keys()
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = preload("res://shaders/signal_lens.gdshader")
	var car_l: Array = []
	var walk_l: Array = []
	for k in lamps:
		var id := float(_lens_keys.find(k))
		for xf in lamps[k]:
			if (k as String).begins_with("h") or (k as String).begins_with("w"):
				walk_l.append([xf, id])
			else:
				car_l.append([xf, id])
	_mm_lens(lens, car_l)
	_mm_lens(ped, walk_l)
	_update_lamps()


var _lens_keys: Array = []
var _lens_mat: ShaderMaterial


func _mm_lens(mesh: Mesh, items: Array) -> void:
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
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_custom_data(i, Color(list[i][1], 0, 0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _lens_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 170.0 if light else 280.0
		mmi.visibility_range_end_margin = 20.0
		add_child(mmi)


## one MultiMesh per city block, drawn only near the camera
func _mm(mesh: Mesh, mat: Material, xfs: Array, off: Vector3, flip := false) -> void:
	var by_chunk := {}
	for xf in xfs:
		var k := City._chunk((xf as Transform3D).origin)
		if not by_chunk.has(k):
			by_chunk[k] = []
		(by_chunk[k] as Array).append(xf)
	for k in by_chunk:
		var list: Array = by_chunk[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var xf: Transform3D = list[i]
			if flip:
				xf.basis = xf.basis * Basis(Vector3.UP, PI)
			mm.set_instance_transform(i, xf.translated_local(off))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 170.0 if light else 280.0
		mmi.visibility_range_end_margin = 20.0
		add_child(mmi)


func _update_lamps() -> void:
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
		var ln := _rng.randi() % (City.NB + 1)
		var d := 1 if _rng.randf() < 0.5 else -1
		var seg := _rng.randi() % City.NB
		var along := City.gl(seg) + City.RH + 7.0 + _rng.randf() * (City.PITCH - 2.0 * City.RH - 14.0)
		var pos := TrafficCar.lane_pos(ax, ln, d, along)
		var dist := pos.distance_to(Vector3(focus.x, 0, focus.z))
		var far := 200.0 if light else 260.0
		if dist > far or (not near_ok and (dist < 90.0 or (dist < 160.0 and (pos - focus).dot(look) > 0.0))):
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
		if dist > 120.0 or (not near_ok and (dist < 45.0 or (dist < 90.0 and (pos - focus).dot(look) > 0.0))):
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
				q._lane = pd._lane
				q.place(bx, bz, pp + 1.05, -pd.dir)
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


## microseconds spent moving cars and people (read by the --hitch check)
var us_cars := 0
var us_peds := 0


func step(dt: float, focus: Vector3, look: Vector3, player_car: Car, hero_pos: Vector3, parked: Array) -> void:
	var prev_x := light_for(0)
	var prev_z := light_for(1)
	time += dt
	if light_for(0) != prev_x or light_for(1) != prev_z:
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
	# what each car must keep clear of
	var obstacles: Array = []
	for o in cars:
		obstacles.append([o.where, o.length * 0.5, o])
	for c in parked:
		var cc: Car = c
		if cc.global_position.distance_squared_to(focus) < 90000.0:
			obstacles.append([cc.global_position, cc.length * 0.5, cc])
	if player_car:
		obstacles.append([player_car.global_position, player_car.length * 0.5, player_car])
	else:
		obstacles.append([hero_pos, 0.4, null])
	for pd in peds:
		if pd.state != "knocked":
			obstacles.append([pd.position, 0.4, pd])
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
		var fwd := t.forward()
		var right := Vector3(fwd.z, 0, -fwd.x)
		var gap := 1e9
		var ghost := t.stuck > 9.0
		for o in obstacles:
			if o[2] == t:
				continue
			var rel: Vector3 = (o[0] as Vector3) - pos
			if rel.x * rel.x + rel.z * rel.z > 1600.0:
				continue
			var ahead := rel.dot(fwd)
			if ahead <= 0.0:
				continue
			if absf(rel.dot(right)) > (1.9 if not t.turning else 2.4):
				continue
			if ghost and o[2] is TrafficCar:
				continue
			gap = minf(gap, ahead - t.length * 0.5 - float(o[1]))
		t.gap = gap
		if t.stuck > 12.0:
			t.stuck = 0.0
		var alive := t.tick(dt, light_for(t.axis if not t.turning else t._next[0]))
		if not alive or pos.distance_to(focus) > far:
			cars.remove_at(i)
			_park_car(t)
	us_cars += Time.get_ticks_usec() - t_cars
	var t_peds := Time.get_ticks_usec()
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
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
		var alive := pd.tick(dt, walk_allowed, near_cam)
		# the player's car runs people over
		if player_car and pd.state != "knocked":
			var local := player_car.global_transform.affine_inverse() * pd.position
			if absf(local.x) < player_car.half_width + 0.35 and absf(local.z) < player_car.length * 0.5 + 0.35 \
					and local.y > -1.0 and local.y < 2.0 and player_car.linear_velocity.length() > 3.0:
				pd.knock(player_car.linear_velocity)
				emit_signal("ped_hit", pd.position)
		if not alive or d > 150.0:
			peds.remove_at(i)
			_park_ped(pd)
	us_peds += Time.get_ticks_usec() - t_peds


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
