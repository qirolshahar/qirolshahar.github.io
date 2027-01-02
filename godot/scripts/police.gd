class_name Police
extends Node3D
## Wanted level and the police who come with it. Gunfire where people can see it, shooting people and running them
## over raise the stars; police cars with flashing light bars and sirens drive in along the road grid and chase the
## player; next to a player on foot the officers get out, arrest him (one or two stars) or shoot (three and up).
## Out of their sight long enough, the stars drop one at a time.

signal busted
signal wasted

const CAR_ID := "toyota_corolla_2014"
const OFFICERS := ["rb_p02", "rb_p03"]

var main: Node
var stars := 0
var health := 100.0
var _unseen := 0.0
var _found := false             ## the police have had the player in sight since the stars went up
var _seen_flash := 0.0
var units: Array = []          ## Dictionary: car, stuck, reverse, officers, bar, siren
var officers: Array = []       ## Dictionary: node, skel, ped-like animation state, hp, car, fire
var _spawn_t := 0.0
var _rng := RandomNumberGenerator.new()
var _siren: AudioStreamWAV
var _decal_mat: StandardMaterial3D
var _hood_mat: StandardMaterial3D
var _red: StandardMaterial3D
var _blue: StandardMaterial3D
var _officer_scenes: Array = []
var _car_pool: Array = []      ## ready police cars (dressed, siren attached), parked out of the world
var _cop_pool: Array = []      ## ready officers: [holder node, model, skeleton]
const Chase := preload("res://scripts/chase.gd")
const POOL_CARS := 7            ## up to five chasing, two more for a roadblock
const POOL_COPS := 8
const HELI_STARS := 5           ## the Apache comes for five stars and nothing less
const HELI_SPEED := 34.0        ## m/s: a fast car on a straight road can get away from it
const HELI_HEIGHT := 30.0
const HELI_SEES := 110.0        ## how far across the ground the helicopter keeps you in sight
var blocks: Array = []          ## roadblocks: Dictionary: units (parked cars), cops, pos
var _block_t := 0.0
var heli: Node3D = null
var heli_on := false
var _heli_v := Vector3.ZERO
var _heli_light: SpotLight3D
var _heli_snd: AudioStreamPlayer3D
var _heli_fire := 3.0
var _heli_note := false
var _heli_burst := 0             ## shots left in this burst of the nose gun
var _heli_shot_t := 0.0
var _roof_t := 0.0
var _heli_off := Vector2(10.0, 10.0)   ## where it hovers beside the player: over the lowest roof nearby, not on top of a tower
var _roof_y := -1000.0           ## the highest roof under and ahead of the helicopter, so it flies over the towers
var _blink := 0.0
var _hurt_t := 0.0
var _regen_t := 0.0
var cool_down := 0.0           ## after being busted or wasted: no new police for a moment
var arrest := {}               ## the officer putting the cuffs on: o, phase, t, f0 (the way the hero is turned), m0
var _cuff_snd: AudioStreamPlayer3D
var hero_sit := {}              ## sitting on a seat (set by the interiors): h (the seat's height), instant
var _sit_w := 0.0
var _sit_on := false
var _sit_y0 := 0.0
var _sit_hip := 0.95
var _sit_h := 0.45
var _sit_layer: Acts.Layer = null   ## the captured sit-down / get-up (CMU 113_15), when its data is there
var _sit_f := 0.0                   ## frame into that clip
var _sit_idle := 0.0
var _sit_m0 := Vector3.ZERO
var _sit_fade := 0.0
var _sit_last := 0.0
var hero_work := {}             ## hands-on work at the bank vault: at (world point), w, turn (dial angle) / wiggle (drill)
var _work_w := 0.0
var _work_at := Vector3.ZERO
var _work_turn := 0.0
var _work_t := 0.0
var pit_count := 0               ## PIT manoeuvres the police have put on the player's car (for the chase test)
var _pit_msg := 0.0
var _pop_snd: AudioStreamPlayer3D
var _still_t := 0.0             ## how long the player's car has stood still (officers walk up to it)


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	_siren = _make_siren()
	process_priority = 60          # after the hero's motion capture, posture and gun: the arrest poses go on top
	_cuff_snd = AudioStreamPlayer3D.new()
	_cuff_snd.stream = _make_cuff()
	_cuff_snd.unit_size = 4.0
	add_child(_cuff_snd)
	_decal_mat = StandardMaterial3D.new()
	_decal_mat.albedo_texture = load("res://assets/decals/police_side.webp")
	_decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_decal_mat.alpha_scissor_threshold = 0.3
	_decal_mat.roughness = 0.35
	_decal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hood_mat = _decal_mat.duplicate()
	_hood_mat.albedo_texture = load("res://assets/decals/police_hood.webp")
	_red = _glow(Color(1.0, 0.06, 0.04))
	_blue = _glow(Color(0.1, 0.3, 1.0))
	for n in OFFICERS:
		var sc := load("res://assets/%s/%s.glb" % ["people_sd" if main._light() else "people", n]) as PackedScene
		if sc:
			_officer_scenes.append(sc)


## build the police cars and officers once while loading, so a chase never stops the game to make them
func prebuild() -> void:
	for i in POOL_CARS:
		var c := Car.create(CAR_ID, -1, Color(0.93, 0.94, 0.95), "police")
		if c == null:
			break
		c.top_speed = 46.0
		c.max_engine = 6200.0
		add_child(c)
		var bar := _dress(c)
		for k in mini(2, _officer_scenes.size()):
			Sitter.put(c, c.model_id, c.floor_y, _officer_scenes[(i + k) % _officer_scenes.size()], "drive" if k == 0 else "ride")
		var sp := AudioStreamPlayer3D.new()
		sp.stream = _siren
		sp.unit_size = 16.0
		sp.max_distance = 380.0                           # (v164: far away only the dull low part of it is heard, then nothing)
		sp.attenuation_filter_cutoff_hz = 2600.0
		sp.attenuation_filter_db = -20.0
		sp.max_db = -4.0
		c.add_child(sp)
		_park_car({"car": c, "bar": bar, "siren": sp})
	for i in POOL_COPS:
		if _officer_scenes.is_empty():
			break
		var n := Node3D.new()
		add_child(n)
		var model := (_officer_scenes[i % _officer_scenes.size()] as PackedScene).instantiate() as Node3D
		n.add_child(model)
		var sk := Hero._find_skel(model)
		if sk:
			Hero.fit_rig(model, sk, n)
		_park_cop([n, model, sk, model.transform, _arm_cop(sk)])
	_build_heli()


## the two in the car are seen through its windows until they get out
static func _crew_in(c: Car, here: bool, seat := "") -> void:
	for s in Sitter.all(c):
		if seat == "" or s.at == seat:
			s.visible = here


func _park_car(u: Dictionary) -> void:
	var c: Car = u.car
	_crew_in(c, true)
	(u.siren as AudioStreamPlayer3D).stop()
	((u.bar as Array)[2] as OmniLight3D).light_energy = 0.0
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.visible = false
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c.global_position = Vector3(0, -500.0 - _car_pool.size() * 10.0, 0)
	# a cruiser wrecked in one chase comes to the next one repaired, not with a dead engine
	if c.damage > 0.0 or c.engine_wear > 0.0:
		c.repair()
	if Chase.is_spiked(c):
		Chase.unspike(c)
	_car_pool.append({"car": c, "bar": u.bar, "siren": u.siren})


func _park_cop(entry: Array) -> void:
	var n: Node3D = entry[0]
	(entry[1] as Node3D).transform = entry[3]
	if entry.size() > 4 and entry[4]:
		(entry[4] as Node3D).visible = true
	n.visible = false
	n.process_mode = Node.PROCESS_MODE_DISABLED
	n.global_position = Vector3(0, -500.0, 0)
	_cop_pool.append(entry)


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c * 0.3
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.2
	return m


## a two-tone wail, made once: 2.4 s rising and falling, looped
func _make_siren() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 2.4)
	var data := PackedByteArray()
	data.resize(n * 2)
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var f := 700.0 + 650.0 * (0.5 - 0.5 * cos(t / 2.4 * TAU))
		ph += f / rate * TAU
		var s := sin(ph) * 0.55 + sin(ph * 2.0) * 0.18 + sin(ph * 3.0) * 0.08
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 26000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w


## handcuffs closing: the ratchet's quick clicks, then the lock
func _make_cuff() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.55)
	var data := PackedByteArray()
	data.resize(n * 2)
	var clicks := [0.0, 0.05, 0.1, 0.15, 0.2, 0.38]
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for ci in clicks.size():
			var dt: float = t - float(clicks[ci])
			if dt >= 0.0 and dt < 0.08:
				var g := 1.0 if ci == clicks.size() - 1 else 0.55
				s += (r.randf_range(-1.0, 1.0) * exp(-dt * 900.0) + sin(dt * TAU * 3400.0) * exp(-dt * 260.0) * 0.6 \
					+ sin(dt * TAU * 5100.0) * exp(-dt * 380.0) * 0.3) * g
		data.encode_s16(i * 2, int(clampf(s * 0.7, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


## a pistol in an officer's right hand: the player's Glock, seated in the palm the same way (from the finger bones)
func _arm_cop(sk: Skeleton3D) -> Node3D:
	if sk == null:
		return null
	var sc := load("res://assets/weapons/glock.glb") as PackedScene
	var mid := sk.find_bone("RightHandMiddle1")
	var idx := sk.find_bone("RightHandIndex1")
	var pk := sk.find_bone("RightHandPinky1")
	if sc == null or mid < 0 or idx < 0 or pk < 0:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	sk.add_child(att)
	var u := 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.000001)
	var along := sk.get_bone_rest(mid).origin.normalized()
	var pi_: Vector3 = sk.get_bone_rest(idx).origin
	var pp: Vector3 = sk.get_bone_rest(pk).origin
	var top := pi_ - pp
	top = (top - along * top.dot(along)).normalized()
	var side := top.cross(along).normalized()
	var palm := (pi_ + pp) * 0.5 - along * 0.022 * u + side * 0.03 * u
	var socket := Node3D.new()
	socket.transform = Transform3D(Basis(side, top, along).scaled(Vector3.ONE * u), palm)
	att.add_child(socket)
	var g := sc.instantiate() as Node3D
	g.position = -Arsenal.GRIP[1]
	for mi in Car._meshes(g):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	socket.add_child(g)
	return socket


# ---------------------------------------------------------------- crimes
func crime(level: int) -> void:
	if cool_down > 0.0:
		return
	if stars == 0:
		_found = false
	if level > stars:
		stars = clampi(level, 0, 5)
	_unseen = 0.0


func add_star() -> void:
	crime(mini(stars + 1, 5))


## a gun went off at pos: a crime if anyone is around to see it
func gunfire(pos: Vector3) -> void:
	for pd in main.traffic.peds:
		if (pd as Ped).position.distance_to(pos) < 35.0:
			crime(1)
			return
	if not units.is_empty():
		crime(1)


# ---------------------------------------------------------------- units
func _player_pos() -> Vector3:
	return main.car.global_position if main.car else main.hero.global_position


func _spawn_unit() -> void:
	if main.mountain:
		main.mountain.police_spawn(self)
		return
	var p := _player_pos()
	if _car_pool.is_empty():
		return
	# of a few places on the streets around, out of sight, the one with the shortest way to the player
	var net := City.roads
	var near := net.edges_near(p, 130.0)
	var best := 1e9
	var spot: Array = []
	var tried := 0
	for attempt in 60:
		if near.is_empty() or tried >= 5:
			break
		var i: int = near[_rng.randi() % near.size()]
		var e := net.edges[i]
		if e.yard or e.dead or e.length < 26.0 or e.width < 5.0:
			continue
		var s := _rng.randf_range(10.0, e.length - 10.0)
		var at := net.at3(i, s, _lane_of(e))
		var way := net.way(i, s)
		var fwd := Vector3(way.x, 0, way.y)
		var far := Vector2(at.x - p.x, at.z - p.z).length()
		# on its way to the player, neither on top of them nor blocks away
		if far < 75.0 or far > 150.0 or fwd.dot(p - at) < 0.0:
			continue
		var pos := net.place(i, s, _lane_of(e))
		if _in_view(pos):
			continue
		var free := true
		for t: TrafficCar in main.traffic.cars:
			if t.where.distance_squared_to(pos) < 100.0:
				free = false
				break
		if not free:
			continue
		tried += 1
		var long := 0.0
		var ways := net.route(at, p, fwd, false)
		if ways.is_empty():
			continue
		for k in ways.size():
			var w := ways[k]
			long += net.edges[w].length * (1.0 if net.edges[w].width > 5.0 else 1.6) + 8.0
			if k > 0 and net.bend(ways[k - 1], w) > 2.1:
				long += 90.0                  # a turn back on itself: no car gets round there in one go
		if long - s < best:
			best = long - s
			spot = [pos, fwd]
	if spot.is_empty():
		return
	spawn_unit_at(spot[0] + Vector3(0, 0.4, 0), spot[1], 14.0)


## a place the player could see a car appear at, or vanish from
func _in_view(pos: Vector3) -> bool:
	var cam: Camera3D = main.cam
	var to := pos - cam.global_position
	if to.length() > 140.0 or to.normalized().dot(-cam.global_transform.basis.z) < 0.3:
		return false
	# (nor behind houses)
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, pos + Vector3(0, 1.3, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or (hit.position as Vector3).distance_to(pos) < 4.0


## a chasing car put at a given place and speed (the chase test)
func spawn_unit_at(pos: Vector3, fwd: Vector3, speed: float) -> bool:
	if _car_pool.is_empty():
		return false
	var pu: Dictionary = _car_pool.pop_back()
	var c: Car = pu.car
	c.global_transform = Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), pos)
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	c.visible = true
	c.freeze = false
	c.sleeping = false
	c.linear_velocity = fwd * speed
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	var sp: AudioStreamPlayer3D = pu.siren
	sp.play()
	units.append({"car": c, "stuck": 0.0, "reverse": 0.0, "bar": pu.bar, "siren": sp, "out": false})
	return true


## a light bar on the roof (the door and bonnet pictures are projected onto the body by Livery)
func _dress(c: Car) -> Array:
	var box := AABB()
	var first := true
	for mi in Car._meshes(c):
		var b: AABB = Car._rel_xform(mi, c) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var top := box.end.y
	var bar := Node3D.new()
	bar.position = Vector3(0, top - 0.02, -0.15)
	c.add_child(bar)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.15, 0.07, 0.26)
	base.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	dark.roughness = 0.4
	base.material_override = dark
	base.position.y = 0.04
	bar.add_child(base)
	var lamps: Array = []
	for i in 2:
		var l := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.5, 0.09, 0.22)
		l.mesh = lm
		l.material_override = _red if i == 0 else _blue
		l.position = Vector3(-0.28 if i == 0 else 0.28, 0.11, 0)
		bar.add_child(l)
		lamps.append(l)
	var light := OmniLight3D.new()
	light.omni_range = 9.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position.y = 0.4
	bar.add_child(light)
	lamps.append(light)
	return lamps


func _drive_unit(u: Dictionary, dt: float) -> void:
	var c: Car = u.car
	var target := _player_pos()
	var pos := c.global_position
	var dist := pos.distance_to(target)
	var pc: Car = main.car
	# a car on the run is headed off: aim where it will be, not where it is
	if pc and dist > 12.0:
		var pv := pc.linear_velocity
		pv.y = 0.0
		target += pv * clampf(dist / 30.0, 0.0, 1.5)
	var wp := target
	u.want = 40.0
	if dist > (28.0 if pc else 16.0):
		u.v = c.linear_velocity.length()
		u.look_t = float(u.get("look_t", 0.0)) - dt
		if u.look_t <= 0.0 and City.streets(pos.x, pos.z):
			u.look_t = 0.3
			_pick_lane(u, c)
		wp = _waypoint(pos, target, c.global_transform.basis.z, u)
	u.pit_t = maxf(float(u.get("pit_t", 0.0)) - dt, 0.0)
	if main.mountain:
		if main.mountain.police_drive(self, u, dt):
			return
		wp = target
	if stars >= 3 and pc and dist < 26.0 and u.reverse <= 0.0 and pc.linear_velocity.length() > 12.0:
		if _pit(u, c, pc, dt):
			return
	# (run up onto another car it must not be flung into the air)
	if c.linear_velocity.y > 5.0:
		c.linear_velocity.y = 5.0
	var local := c.global_transform.affine_inverse() * wp
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 1.8, -1.0, 1.0)
	var speed := c.linear_velocity.length()
	var th := 1.0
	if absf(ang) > 0.6 and speed > 11.0:
		th = -0.6
	else:
		th = clampf((float(u.want) - speed) * 0.6, -1.0, 1.0)
	# pull up short of a player on foot (or of a stopped car at one or two stars: they walk the rest); ram otherwise
	var calm_stop: bool = main.car == null or (stars <= 2 and (main.car as Car).linear_velocity.length() < 8.0)
	var close := 9.0 if calm_stop else 0.0
	if dist < close + 4.0:
		th = -1.0 if speed > 1.0 else 0.0
	elif calm_stop and dist < close + 4.0 + speed * speed / 14.0:
		th = -1.0                                  # braking in time to stop short, not into the back of them
	elif dist < close + 18.0 and calm_stop:
		th = 0.7 if speed < 5.0 else -0.4
	# stuck against something: back off and try again
	if u.reverse > 0.0:
		u.reverse -= dt
		c.drive(dt, -1.0, -steer, false)
		return
	if th > 0.3 and speed < 1.0:
		u.stuck += dt
		if u.stuck > 1.0:
			u.stuck = 0.0
			# caught again within a few seconds: further back this time
			var again: bool = Time.get_ticks_msec() < int(u.get("caught", 0)) + 9000
			u.caught = Time.get_ticks_msec()
			u.reverse = 2.4 if again else 1.3
	else:
		u.stuck = maxf(u.stuck - dt, 0.0)
	c.drive(dt, th, steer, false)


## the PIT manoeuvre: come up beside the fleeing car's rear wheel, match its speed, then turn into it so it spins.
## Returns true when the cruiser is lined up for it this frame (it has been driven).
func _pit(u: Dictionary, c: Car, pc: Car, dt: float) -> bool:
	var a := Chase.pit_aim(c, pc, Chase.pit_side(pc))
	if a.along > 2.0 or a.along < -16.0 or absf(a.across) > 7.0:
		return false
	# held up against something: the usual driving backs it off
	if c.linear_velocity.length() < 2.0 and (c.global_position.distance_to(pc.global_position) > 6.0 or u.stuck > 0.8):
		u.stuck += dt
		return false
	var local := c.global_transform.affine_inverse() * (a.aim as Vector3)
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 2.2, -1.0, 1.0)
	var speed := c.linear_velocity.length()
	var want := pc.linear_velocity.length() + (4.0 if a.along < -3.0 else 1.5)
	var th := clampf((want - speed) * 0.35, -1.0, 1.0)
	c.drive(dt, th, steer, false)
	# alongside the rear wheel, close enough to touch: the nudge
	if u.pit_t <= 0.0 and a.along > -3.4 and a.along < 0.6 and absf(a.across) < float(a.gap) + 0.6 and a.across * a.side > 0.8:
		Chase.pit_push(c, pc, a.side, a.fwd, a.left)
		u.pit_t = Chase.PIT_COOL
		pit_count += 1
		main._play("crash", pc.global_position)
		if _pit_msg <= 0.0 and main.has_method("show_msg"):
			main.show_msg("Politsiya mashinangizni urib aylantirdi!", 2.5)
			_pit_msg = 12.0
	return true


## the next point to steer for on the streets that lead to the target. memo keeps the way found from one step to the next
## (a new one is looked for about once a second, or when the car has left it)
static func _waypoint(pos: Vector3, target: Vector3, fwd: Vector3, memo: Dictionary) -> Vector3:
	var net := City.roads
	if net == null or not City.streets(pos.x, pos.z):
		return target
	var now := Time.get_ticks_msec()
	var way: PackedInt32Array = memo.get("way", PackedInt32Array())
	var ln: int = memo.get("ln", -9)
	# as long as it is on its way it keeps to it, whichever other street may run closer by
	var past := -1.0
	var here := _on_way(net, way, pos, ln, memo)
	if here.is_empty():
		here = net.nearest_edge(pos, 60.0, fwd, true)
		if here.is_empty():
			return target
		here.append(-1)
	elif here.size() > 4:
		past = here[4]
	var k: int = here[3]
	if past < 0.0 and (now > int(memo.get("soon" if k < 0 else "next", 0))):
		way = net.route(pos, target, fwd, false, here)
		memo.way = way
		memo.k = 0
		memo.next = now + 900 + (int(pos.x * 13.0) & 255)
		memo.soon = now + 300
		k = way.find(int(here[0]))
		if k < 0 and not way.is_empty() and net.edges[way[0]].rev == int(here[0]):
			k = 0
	if way.is_empty():
		return target
	if k < 0:
		# beside its way: back onto the street it is by
		var b := net.nearest_edge(pos, 60.0, fwd, true)
		return net.at3(int(b[0]), minf(float(b[1]) + 12.0, net.edges[b[0]].length))
	var i := way[k]
	var e := net.edges[i]
	var s: float = e.length + past if past >= 0.0 else here[1] if int(here[0]) == i else e.length - float(here[1])
	var last := net.nearest_edge(target, 90.0, Vector3.ZERO, true)
	var goal_s := INF
	if not last.is_empty() and (int(last[0]) == way[way.size() - 1] or e.rev == int(last[0]) or net.edges[last[0]].rev == way[way.size() - 1]):
		goal_s = last[1] if int(last[0]) == way[way.size() - 1] else net.edges[last[0]].length - float(last[1])
	# what is left of the way, along the streets
	var left := -s
	for q in range(k, way.size()):
		left += net.edges[way[q]].length
	if goal_s != INF:
		left -= net.edges[way[way.size() - 1]].length - goal_s
	memo.left = maxf(left, 0.0)
	# how far ahead to look: further the faster it goes; short when it has left the street, to come back onto it
	var speed: float = memo.get("v", 0.0)
	var off := past < 0.0 and absf(here[2]) > e.width * 0.5 + 2.0
	var reach := 6.5 if off else 6.0 + speed * 0.42
	# the bends ahead set how fast it may still go: every one within braking distance
	var want := 30.0
	var from := Vector2(pos.x, pos.z)
	var last_way := Vector2.ZERO
	for q in range(1, 11):
		var on := _ahead(net, way, k, s, q * 6.0, ln, goal_s)
		if from.distance_to(on) < 1.5:
			break
		var to := (on - from).normalized()
		var turn := absf(last_way.angle_to(to)) if q > 1 else absf(Vector2(fwd.x, fwd.z).angle_to(to)) * 0.7
		if turn > 0.03:
			want = minf(want, sqrt(7.5 * 6.0 / turn + 2.0 * 6.5 * (q - 1) * 6.0))
		last_way = to
		from = on
	memo.want = maxf(want, 5.0) if not off else 6.0
	if k == way.size() - 1 and goal_s < s + reach:
		return target
	var a := _ahead(net, way, k, s, reach, ln, goal_s)
	return Vector3(a.x, 0, a.y)


## the place d metres on along the way from the k-th street's metre s, in the lane; straight across the crossings
static func _ahead(net: RoadNet, way: PackedInt32Array, k: int, s: float, d: float, ln: int, goal_s := INF) -> Vector2:
	var e := net.edges[way[k]]
	while true:
		var end := minf(e.length, goal_s) if k == way.size() - 1 else e.length
		if s + d <= end or k == way.size() - 1:
			return net.at(way[k], minf(s + d, end), _lane_of(e, ln))
		d -= e.length - s
		k += 1
		e = net.edges[way[k]]
		var j: Array = _join(net, way[k - 1], way[k], ln)
		var gap: float = j[1][j[1].size() - 1]
		if d < gap:
			return RoadNet._along(j[0], j[1], d)
		d -= gap
		s = 0.0
	return Vector2.ZERO


## the curve across a crossing from the end of street a into street b: [points, metres along]. It leaves along the one and
## arrives along the other, round the corner's kerb; a turn back on itself swings out wide
static var _joins := {}


static func _join(net: RoadNet, a: int, b: int, ln: int) -> Array:
	var key := Vector3i(a, b, ln)
	if _joins.has(key):
		return _joins[key]
	var ea := net.edges[a]
	var p0 := net.at(a, ea.length, _lane_of(ea, ln))
	var p1 := net.at(b, 0.0, _lane_of(net.edges[b], ln))
	var far := p0.distance_to(p1)
	var k := far * 0.42 if net.bend(a, b) < 2.1 else maxf(far * 0.42, 11.0)
	var c0 := p0 + net.way(a, ea.length) * k
	var c1 := p1 - net.way(b, 0.0) * k
	var pts := PackedVector2Array([p0])
	var cum := PackedFloat32Array([0.0])
	for i in range(1, 9):
		var p := p0.bezier_interpolate(c0, c1, p1, i / 8.0)
		cum.append(cum[i - 1] + maxf(p.distance_to(pts[i - 1]), 0.001))
		pts.append(p)
	_joins[key] = [pts, cum]
	return _joins[key]


## the lane a car in a hurry keeps to: ln is the one it picked (-1: the oncoming side), otherwise the one by the middle
static func _lane_of(e: RoadNet.Edge, ln := -9) -> float:
	if ln == -1 and not e.one:
		return -e.lanes[0]
	if ln < 0:
		return e.lanes[e.lanes.size() / 2] if e.one else e.lanes[0]
	return e.lanes[mini(ln, e.lanes.size() - 1)]


## a police car on its way looks for the lane with nothing standing in it; whoever is right ahead hears the siren and
## moves on, whatever the light shows
func _pick_lane(u: Dictionary, c: Car) -> void:
	var net := City.roads
	var pos := c.global_position
	var here := net.nearest_edge(pos, 25.0, c.global_transform.basis.z, true)
	if here.is_empty():
		u.ln = -9
		return
	var e: RoadNet.Edge = net.edges[here[0]]
	var w := net.way(here[0], here[1])
	var at := Vector2(pos.x, pos.z)
	var lat: float = here[2]
	var stand: Array = []                      # [metres ahead, metres right of the middle, the way it goes, car]
	for t: TrafficCar in main.traffic.cars:
		var q := Vector2(t.where.x, t.where.z) - at
		var ahead := q.dot(w)
		if ahead > 1.0 and ahead < 60.0:
			stand.append([ahead, lat + q.dot(Vector2(-w.y, w.x)), Vector2(t.forward().x, t.forward().z).dot(w), t])
	for o: Car in main.cars:
		if o == main.car or o == c:
			continue
		var q := Vector2(o.global_position.x, o.global_position.z) - at
		var ahead := q.dot(w)
		if ahead > 1.0 and ahead < 40.0:
			stand.append([ahead, lat + q.dot(Vector2(-w.y, w.x)), 0.0, null])
	var best := -9
	var most := -1e9
	for ln in range(-1 if not e.one and e.lanes[0] < 2.6 else 0, e.lanes.size()):
		var off := _lane_of(e, ln)
		var clear := 36.0 if ln >= 0 else 60.0
		for k: Array in stand:
			if absf(k[1] - off) < 2.0:
				clear = minf(clear, k[0])
		var score := (clear if ln >= 0 else (22.0 if clear >= 60.0 else 0.0)) - absf(off - lat) * 1.2 - (0.0 if ln == int(u.get("ln", -9)) else 2.0)
		if score > most:
			most = score
			best = ln
	u.ln = best
	for k: Array in stand:
		if k[3] and k[0] < 22.0 and absf(k[1] - lat) < 2.4 and k[2] > 0.5:
			(k[3] as TrafficCar).siren = 1.2


## where a car is on the way it follows: [street, metres along, metres right of its middle, which one of the way], in the
## middle of a crossing also how far across it is; nothing when it has left its way
static func _on_way(net: RoadNet, way: PackedInt32Array, pos: Vector3, ln: int, memo: Dictionary) -> Array:
	var p := Vector2(pos.x, pos.z)
	var from: int = memo.get("k", 0)
	for k in range(from, mini(from + 3, way.size())):
		var e := net.edges[way[k]]
		var c := RoadNet._closest(e.pts, e.cum, p)
		var ends := c.x > e.length - 0.3 and k < way.size() - 1
		if not ends and c.y < e.width * 0.5 + 3.5 and (c.x > 0.3 or k == 0):
			memo.k = k
			var w := net.way(way[k], c.x)
			return [way[k], c.x, (p - net.at(way[k], c.x)).dot(Vector2(-w.y, w.x)), k]
		if k < way.size() - 1:
			var j: Array = _join(net, way[k], way[k + 1], ln)
			var on := RoadNet._closest(j[0], j[1], p)
			if on.y < 6.0 and on.x < j[1][j[1].size() - 1] - 0.3:
				memo.k = k
				return [way[k], e.length, 0.0, k, on.x]
	return []


# ---------------------------------------------------------------- officers
func _officer_out(u: Dictionary) -> void:
	if _officer_scenes.is_empty():
		return
	u.out = true
	var c: Car = u.car
	if stars <= 2:
		# the driver's door swings open and the officer steps out behind it, pistol up over the door
		c.set_door(true)
		main._play("door_open", c.global_position)
	for i in (2 if stars >= 2 else 1):
		var from_l := Vector3((c.half_width + 0.6) * (1 if i == 0 else -1), 0, 0.3)
		var cover_l := from_l
		if stars <= 2:
			if i == 0:
				from_l = main._gap_local(c)
				cover_l = main._stand_local(c, 1.0)
			else:
				# the partner covers from behind the far rear corner
				from_l = Vector3(-(c.half_width + 0.45), 0, 0.2)
				cover_l = Vector3(-(c.half_width + 0.55), 0, -c.length * 0.32)
		var at := c.global_transform * from_l
		at.y = City.walk_y(at.x, at.z, at.y)
		var o := _spawn_cop(at, false)
		if o.is_empty():
			return
		_crew_in(c, false, "drive" if i == 0 else "ride")
		o.unit = u
		o.st = "door"
		o.from_l = from_l
		o.cover_l = cover_l


## an officer from the pool standing at a point; posted ones hold their ground behind a roadblock
func _spawn_cop(at: Vector3, posted: bool) -> Dictionary:
	if _cop_pool.is_empty():
		return {}
	var entry: Array = _cop_pool.pop_back()
	var n: Node3D = entry[0]
	var model: Node3D = entry[1]
	var sk: Skeleton3D = entry[2]
	n.visible = true
	n.process_mode = Node.PROCESS_MODE_INHERIT
	n.rotation = Vector3.ZERO
	n.global_position = at
	n.reset_physics_interpolation()
	var o := {"node": n, "model": model, "skel": sk, "entry": entry, "hp": 60.0, "fire": 1.0 + _rng.randf(), "i": 538.0,
		"dead": false, "t": 0.0, "arm": sk.find_bone("RightArm") if sk else -1, "fore": sk.find_bone("RightForeArm") if sk else -1,
		"posted": posted, "y": at.y, "st": "walk", "kneel": 0.0, "gun": entry[4] if entry.size() > 4 else null}
	if o.gun:
		(o.gun as Node3D).visible = true
	officers.append(o)
	return o


func _tick_officer(o: Dictionary, dt: float) -> void:
	var n: Node3D = o.node
	var sk: Skeleton3D = o.skel
	if o.dead:
		o.t += dt
		(o.model as Node3D).rotation.x = lerpf((o.model as Node3D).rotation.x, -PI / 2.0, 1.0 - exp(-7.0 * dt))
		(o.model as Node3D).position.y = lerpf((o.model as Node3D).position.y, 0.15, 1.0 - exp(-7.0 * dt))
		return
	if stars <= 2:
		_tick_calm(o, dt)
		return
	o.kneel = 0.0
	if o.gun:(o.gun as Node3D).visible=true
	var target: Vector3 = main.hero.global_position
	var to := target - n.global_position
	to.y = 0.0
	var dist := to.length()
	var on_foot: bool = main.car == null
	var want_range := 9.0
	var moving: bool = on_foot and dist > want_range and (not o.get("posted", false) or dist < 30.0)
	if moving:
		var v := to.normalized() * (4.4 if dist > 6.0 else 2.0)
		n.global_position += v * dt
		n.global_position.y = City.walk_y(n.global_position.x, n.global_position.z, n.global_position.y + 0.5)
		if o.get("posted", false):
			o.posted = false
	if dist > 0.2:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * dt))
	_animate(o, dt, ((4.4 if dist > 6.0 else 2.0) if moving else 0.0))
	if not on_foot:
		if stars >= 3:
			_fire_at_car(o, sk, dt)
		return
	# armed response: aim the right arm at the player and fire every so often
	if sk and o.arm >= 0 and dist < 40.0:
		var sh: Vector3 = sk.global_transform * sk.get_bone_global_pose(o.arm).origin
		var aim_dir: Vector3 = ((target + Vector3(0, 1.2, 0)) - sh).normalized()
		_point_bone(sk, o.arm, o.fore, aim_dir)
	o.fire -= dt
	if o.fire <= 0.0 and dist < 40.0:
		o.fire = _rng.randf_range(0.7, 1.4)
		var at: Vector3 = n.global_position + Vector3(0, 1.4, 0)
		main._play("pistol", at)
		var chance := clampf(0.55 - dist * 0.012 - main.hero.velocity.length() * 0.05, 0.08, 0.55)
		if _rng.randf() < chance:
			hurt(_rng.randf_range(7.0, 12.0))


## the officer's body: the motion-capture clips, walking or running at the speed moved, standing still otherwise
func _animate(o: Dictionary, dt: float, speed: float) -> void:
	var sk: Skeleton3D = o.skel
	if sk and not o.has("loco") and Loco.load_data():
		o.loco = Loco.Player.new(sk, false)
	if o.has("loco"):
		(o.loco as Loco.Player).tick(dt, speed, true)
	elif sk and Mocap.ready:
		var moving := speed > 0.1
		var a := 538.0 if moving else 60.0
		var b := 578.0 if moving else 420.0
		if o.i < a or o.i >= b - 1.0:
			o.i = a
		o.i += dt * 30.0 * (2.4 if speed > 3.0 else 1.0)
		var i0 := int(o.i)
		var fr: float = o.i - i0
		if not o.has("idx"):
			var idx := PackedInt32Array()
			for nm in Mocap.bones:
				idx.append(sk.find_bone(nm))
			o.idx = idx
		for bi in Mocap.nb:
			var bone := (o.idx as PackedInt32Array)[bi]
			if bone >= 0:
				sk.set_bone_pose_rotation(bone, Mocap.pose(i0, fr, bi))
	# down on one knee (beside a cuffed player): the model lowered and the legs bent to suit
	var m: Node3D = o.model
	var base: Transform3D = (o.entry as Array)[3]
	var kw: float = o.get("kneel", 0.0)
	m.position.y = base.origin.y - 0.43 * kw
	if sk and kw > 0.01:
		var f := (o.node as Node3D).global_transform.basis.z
		f.y = 0.0
		f = f.normalized()
		_aim(sk, _bone(o, "RightUpLeg"), _bone(o, "RightLeg"), Vector3.DOWN, kw)
		_aim(sk, _bone(o, "RightLeg"), _bone(o, "RightFoot"), -f, kw)
		_aim(sk, _bone(o, "LeftUpLeg"), _bone(o, "LeftLeg"), (f + Vector3.DOWN * 0.1).normalized(), kw)
		_aim(sk, _bone(o, "LeftLeg"), _bone(o, "LeftFoot"), Vector3.DOWN, kw)


## The officer capture can put both wrists high and across the chest when
## retargeted to a narrow uniform. Preserve its alternating phase but gently
## lower and separate the upper/lower arms when there is no deliberate action.
func _relaxed_arms(o:Dictionary,speed:float,weight:float) -> void:
	var sk:Skeleton3D=o.skel
	if not sk or weight<0.01:return
	var n:Node3D=o.node
	var fwd:=n.global_basis.z.slide(Vector3.UP).normalized()
	var lateral:=n.global_basis.x.slide(Vector3.UP).normalized()
	var run:=smoothstep(1.6,3.9,speed)
	var moving:=smoothstep(0.15,0.7,speed)
	for side in ["Left","Right"]:
		var a:=_bone(o,side+"Arm")
		var e:=_bone(o,side+"ForeArm")
		var h:=_bone(o,side+"Hand")
		if mini(a,mini(e,h))<0:continue
		var sign_:=1.0 if side=="Left" else -1.0
		var shoulder:=sk.global_transform*sk.get_bone_global_pose(a).origin
		var elbow:=sk.global_transform*sk.get_bone_global_pose(e).origin
		var direction:=shoulder.direction_to(elbow)
		var swing:=clampf(atan2(direction.dot(fwd),-direction.y)*0.85,-0.56,0.56)
		swing*=lerpf(0.45,1.0,moving)
		var upper:=(-Vector3.UP*cos(swing)+fwd*sin(swing)+lateral*sign_*0.10).normalized()
		_aim(sk,a,e,upper,weight*0.9)
		var flex:=lerpf(0.15,1.04,run)*moving+0.06
		var fore:=(-Vector3.UP*cos(swing+flex)+fwd*sin(swing+flex)+lateral*sign_*0.045).normalized()
		_aim(sk,e,h,fore,weight*0.95)


# ---------------------------------------------------------------- arrests (one or two stars)
## Out of the car, approach with a normal alternating arm swing. Only
## officers actually covering a doorway or another arrest raise both hands.
func _tick_calm(o: Dictionary, dt: float) -> void:
	var n: Node3D = o.node
	var hero: Hero = main.hero
	var pc: Car = main.car
	o.t += dt
	if o.get("posted", false):
		o.posted = false
		o.st = "walk"
	if is_same(arrest.get("o"), o):
		return                                  # posed by _tick_arrest
	var hp := hero.global_position
	var u: Dictionary = o.get("unit", {})
	var uc: Car = u.get("car") if not u.is_empty() else null
	if uc != null and not is_instance_valid(uc):
		uc = null
	var goal := hp
	var face := hp
	var spd := 0.0
	var aim := true
	var reach := Vector3.INF
	var stop_at := 1.1
	var st: String = o.st
	if st == "door":
		if uc == null:
			o.st = "walk"
		else:
			var k := _smooth(0.0, 0.7, o.t)
			var at: Vector3 = uc.global_transform * (o.from_l as Vector3).lerp(o.cover_l, k)
			goal = at
			spd = 1.4 if k < 1.0 else 0.0
			stop_at = 0.02
			aim = k > 0.9
			# hold behind the door a moment, longer if the player is far off; out after a runner straight away
			var far := hp.distance_to(n.global_position) > 30.0
			if (o.t > 1.7 and not far) or o.t > 4.0 or (pc == null and hero.velocity.length() > 3.0 and o.t > 0.6):
				o.st = "walk"
				o.t = 0.0
	elif st == "walk":
		var hv := hero.velocity.length()
		if pc:
			goal = pc.global_transform * main._stand_local(pc, 0.0)
			face = pc.global_position
			stop_at = 0.25
		var dist := Vector2(goal.x - n.global_position.x, goal.z - n.global_position.z).length()
		var run := dist > 9.0 or (pc == null and hv > 3.0)
		spd = 4.4 if run else 1.5
		aim = false # one- and two-star approach uses the ordinary walk/run capture
		if not arrest.is_empty():
			# someone else has the cuffs on: cover from a few metres off
			var away := n.global_position - hp
			away.y = 0.0
			goal = hp + away.normalized() * 3.0 if away.length() > 0.1 else n.global_position
			stop_at = 0.3
			spd = 1.5
			aim = stars >= 2 and (goal-n.global_position).length()<0.75
		elif stars == 0 or (pc and pc.linear_velocity.length() > 5.0 and dist > 18.0):
			o.st = "back"
		elif pc and dist < 0.45 and pc.linear_velocity.length() < 2.0 and main._exit.is_empty():
			o.st = "open"
			o.t = 0.0
		elif pc == null and dist < 1.3 and hv < 2.0 and hero.is_on_floor() and main._exit.is_empty() and not hero.hold:
			_start_arrest(o, null)
			return
	elif st == "open":
		# the player's door: hand on the handle, pulled wide, then reach in for the driver
		if pc == null or pc.linear_velocity.length() > 3.0:
			o.st = "walk"
		else:
			if o.t > 0.15 and pc.door_want < 0.5:
				pc.set_door(true)
				main._play("door_open", pc.global_position)
			var k := _smooth(0.1, 0.6, o.t)
			var hl: Vector3 = main._stand_local(pc, 0.0)
			goal = pc.global_transform * hl.lerp(hl + Vector3(0.55, 0, -0.35), k)
			stop_at = 0.02
			spd = 1.5
			face = pc.global_position
			aim = false
			reach = pc.global_transform * Vector3(pc.half_width - 0.1, pc.floor_y + 1.0, hl.z + 0.3) if pc.door_open > 0.4 \
				else pc.global_transform * (hl + Vector3(-0.2, 1.0, 0.0))
			if pc.door_open > 0.6 and o.t > 0.5 and arrest.is_empty():
				_start_arrest(o, pc)
				return
	elif st == "back":
		# the player got away in a car (or the stars are gone): back to the police car and in
		if uc == null:
			_retire(o)
			return
		goal = uc.global_transform * main._gap_local(uc)
		face = goal
		spd = 4.4 if goal.distance_to(n.global_position) > 6.0 else 1.5
		stop_at = 0.35
		aim = false
		if stars > 0 and pc == null and hp.distance_to(n.global_position) < 25.0:
			o.st = "walk"
		elif Vector2(goal.x - n.global_position.x, goal.z - n.global_position.z).length() < 0.45:
			_retire(o)
			return
	var moved := _walk_to(n, goal, spd, stop_at, dt)
	var to := face - n.global_position
	to.y = 0.0
	if to.length() > 0.2:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * dt))
	o.kneel = 0.0
	_animate(o, dt, moved)
	var sk: Skeleton3D = o.skel
	# Carry a natural gait until a deliberate stationary covering pose.
	# Fade the pose both ways; the normal mocap is re-evaluated every frame.
	var aim_w:=move_toward(float(o.get("aim_w",0.0)),1.0 if aim and reach==Vector3.INF else 0.0,dt*4.5)
	o.aim_w=aim_w
	if o.gun:
		(o.gun as Node3D).visible = reach==Vector3.INF and aim_w>0.55
	if sk == null:
		return
	if reach != Vector3.INF:
		_reach(o, reach, 1.0)
	else:
		_relaxed_arms(o,moved,1.0-aim_w)
		if aim_w>0.001:
			_aim_two(o, hp + Vector3(0, 1.1 if pc == null else 1.0, 0),aim_w)


## step towards a point at a walking pace on the ground; returns the speed actually moved
func _walk_to(n: Node3D, goal: Vector3, spd: float, stop_at: float, dt: float) -> float:
	var d := goal - n.global_position
	d.y = 0.0
	var dl := d.length()
	if dl <= stop_at or spd <= 0.0:
		return 0.0
	var step := minf(spd * dt, dl - stop_at)
	n.global_position += d / dl * step
	n.global_position.y = City.walk_y(n.global_position.x, n.global_position.z, n.global_position.y + 0.5)
	return step / maxf(dt, 0.0001)


## an officer gets back into the police car: gone from the street, the car free to drive again
func _retire(o: Dictionary) -> void:
	var u: Dictionary = o.get("unit", {})
	for i in range(officers.size() - 1, -1, -1):
		if is_same(officers[i], o):
			officers.remove_at(i)
			break
	o.parked = true
	_park_cop(o.entry)
	if u.is_empty():
		return
	for other in officers:
		if is_same(other.get("unit"), u):
			return
	u.out = false
	var c: Car = u.car
	if is_instance_valid(c):
		_crew_in(c, true)
	if is_instance_valid(c) and c.door_want > 0.5:
		c.set_door(false)
		main._play("door_shut", c.global_position)


func _start_arrest(o: Dictionary, from_car: Car) -> void:
	arrest = {"o": o, "phase": "pull", "t": 0.0, "car": from_car}
	o.st = "arrest"
	main.arrested = true
	if from_car == null:
		_hold_hero()
	else:
		main._begin_exit()


## the player stops being theirs to move: turned away from the officer, hands up
func _hold_hero() -> void:
	var hero: Hero = main.hero
	main._cancel_entry()
	hero.velocity = Vector3.ZERO
	hero.auto = false
	hero.face_lock = false
	hero.hold = true
	main.arsenal.select(0)
	var on: Node3D = (arrest.o as Dictionary).node
	var f := hero.global_position - on.global_position
	f.y = 0.0
	if f.length() < 0.1:
		f = Basis(Vector3.UP, hero.yaw) * Vector3(0, 0, 1)
	arrest.f0 = f.normalized()
	arrest.yaw0 = hero.yaw
	arrest.m0 = hero.model.transform
	arrest.phase = "turn"
	arrest.t = 0.0


const ARREST_T := {"turn": 0.9, "cuff": 1.5, "down": 1.8}

func _tick_arrest(dt: float) -> void:
	if arrest.is_empty():
		return
	var o: Dictionary = arrest.o
	if o.get("dead", false) or o.get("parked", false):
		_end_arrest()
		return
	arrest.t += dt
	var t: float = arrest.t
	var hero: Hero = main.hero
	var n: Node3D = o.node
	var hp := hero.global_position
	var goal := n.global_position
	var face := hp
	var reach := Vector3.INF
	var aim_at := Vector3.INF
	var kneel := 0.0
	match arrest.phase:
		"pull":
			# hand on the driver, out they come (hurried along)
			var c: Car = arrest.car
			if is_instance_valid(c):
				goal = c.global_transform * (main._stand_local(c, 0.0) + Vector3(0.75, 0, -0.45))
				face = hp
			reach = hp + Vector3(0, 1.05, 0)
			if not main._exit.is_empty():
				main._tick_exit(dt * 0.6)
			if main.car == null and main._exit.is_empty():
				_hold_hero()
			elif t > 6.0:
				_end_arrest()
				busted.emit()
				return
		"turn":
			var f0: Vector3 = arrest.f0
			hero.yaw = lerp_angle(arrest.yaw0, atan2(f0.x, f0.z), _smooth(0.0, 0.7, t))
			goal = hp - f0 * 0.8
			face = hp + f0
			aim_at = hp + Vector3(0, 1.0, 0)
		"cuff":
			var f0: Vector3 = arrest.f0
			goal = hp - f0 * 0.55
			face = hp + f0
			reach = hp + Vector3(0, 0.98, 0) - f0 * 0.12
			if t - dt < 0.75 and t >= 0.75:
				_cuff_snd.global_position = hp + Vector3(0, 1.0, 0)
				_cuff_snd.play()
		"down", "held":
			var f0: Vector3 = arrest.f0
			var s := f0.cross(Vector3.UP).normalized()
			var k := 1.0 if arrest.phase == "held" else _smooth(0.1, 1.1, t)
			goal = (hp - f0 * 0.55).lerp(hp + f0 * 0.65 + s * 0.62, k)
			face = n.global_position - s
			kneel = 1.0 if arrest.phase == "held" else _smooth(0.5, 1.2, t)
			reach = hp + f0 * 0.75 + Vector3(0, 0.3, 0)
	t = arrest.t
	if ARREST_T.has(arrest.phase) and t >= float(ARREST_T[arrest.phase]):
		arrest.phase = {"turn": "cuff", "cuff": "down", "down": "held"}[arrest.phase]
		arrest.t = 0.0
		if arrest.phase == "held":
			busted.emit()
	var moved := _walk_to(n, goal, 1.6, 0.02, dt)
	var to := face - n.global_position
	to.y = 0.0
	if to.length() > 0.05:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * dt))
	o.kneel = kneel
	_animate(o, dt, moved)
	if o.gun:
		(o.gun as Node3D).visible = aim_at != Vector3.INF
	if o.skel:
		if reach != Vector3.INF:
			_reach(o, reach, 1.0)
		elif aim_at != Vector3.INF:
			_aim_two(o, aim_at)


## the player's body during an arrest, laid over the motion capture every frame: hands up, then behind the back,
## then down on the knees and flat on the front
func _process(_dt: float) -> void:
	if arrest.is_empty():
		_work_pose(_dt)
		_sit_pose(_dt)
	if arrest.is_empty() or not arrest.has("m0"):
		return
	var hero: Hero = main.hero
	var sk: Skeleton3D = hero.skel
	var m: Node3D = hero.model
	var ph: String = arrest.phase
	var t: float = arrest.t
	var up_k := 0.0
	var cuff_k := 0.0
	var kneel := 0.0
	var fall := 0.0
	match ph:
		"turn":
			up_k = _smooth(0.0, 0.6, t)
		"cuff":
			up_k = 1.0 - _smooth(0.0, 0.7, t)
			cuff_k = _smooth(0.25, 0.9, t)
		"down":
			cuff_k = 1.0
			kneel = _smooth(0.0, 0.6, t)
			fall = _smooth(0.55, 1.5, t)
		"held":
			cuff_k = 1.0
			kneel = 1.0
			fall = 1.0
	# the body: knees to the ground, then tipped forward about them onto the chest
	var m0: Transform3D = arrest.m0
	var sc := m0.basis.get_scale()
	var b := Basis(Vector3.UP, hero.yaw) * Basis(Vector3.RIGHT, fall * PI * 0.5)
	var knee := Vector3(0, 0.5, 0)
	var pos := Vector3(0, 0.5 * (1.0 - kneel), 0) - b * knee + Vector3(0, 0.14 * fall, 0)
	m.transform = Transform3D(b.scaled(sc), m0.origin + pos)
	if sk == null:
		return
	var f0 := Basis(Vector3.UP, hero.yaw) * Vector3(0, 0, 1)
	if kneel > 0.0:
		var thigh := Vector3.DOWN.slerp(-f0, fall)
		for side in ["Left", "Right"]:
			_aim(sk, _hbone(side + "UpLeg"), _hbone(side + "Leg"), thigh, kneel)
			_aim(sk, _hbone(side + "Leg"), _hbone(side + "Foot"), (-f0 + Vector3.DOWN * 0.08 * (1.0 - fall)).normalized(), kneel)
	var bu := m.global_transform.basis.y.normalized()
	var bf := m.global_transform.basis.z.normalized()
	var chest := sk.global_transform * sk.get_bone_global_pose(maxi(_hbone("Spine2"), 0)).origin
	for side in ["Left", "Right"]:
		var sh_b := _hbone(side + "Arm")
		var fa_b := _hbone(side + "ForeArm")
		var h_b := _hbone(side + "Hand")
		if sh_b < 0 or fa_b < 0 or h_b < 0:
			continue
		var sh := sk.global_transform * sk.get_bone_global_pose(sh_b).origin
		var out := sh - chest
		out -= bu * out.dot(bu) + bf * out.dot(bf)
		out = out.normalized()
		if up_k > 0.0:
			_aim(sk, sh_b, fa_b, (out + bu * 0.2).normalized(), up_k)
			_aim(sk, fa_b, h_b, (bu - bf * 0.1 + out * 0.1).normalized(), up_k)
		if cuff_k > 0.0:
			_aim(sk, sh_b, fa_b, (-bu - bf * 0.45 + out * 0.12).normalized(), cuff_k)
			_aim(sk, fa_b, h_b, (-out - bf * 0.55 + bu * 0.15).normalized(), cuff_k)


## sitting down: the body lowered onto the seat, thighs along it, shins to the floor, hands resting on the knees.
## Blended in and out over about 0.4 s; the hero itself is held still on the seat by the interiors.
func _sit_pose(dt: float) -> void:
	var hero: Hero = main.hero
	var m: Node3D = hero.model
	var sk: Skeleton3D = hero.skel
	if m == null:
		return
	if sk and RbSit.ready():
		_sit_rb(dt, hero, sk)
		return
	if Acts.sit_ready() and sk and OS.get_environment("MOVE_OLD") != "1":
		_sit_capture(dt, hero, m, sk)
		return
	if not hero_sit.is_empty() and hero_sit.get("instant", false):
		hero_sit.erase("instant")
		_sit_w = 1.0
	_sit_w = move_toward(_sit_w, 1.0 if not hero_sit.is_empty() else 0.0, dt * 2.6)
	if _sit_w <= 0.0:
		if _sit_on:
			m.position.y = _sit_y0
			_sit_on = false
		return
	if not _sit_on:
		_sit_on = true
		_sit_y0 = m.position.y
		_sit_hip = 0.95
		var hb := _hbone("Hips")
		if sk and hb >= 0:
			_sit_hip = (sk.global_transform * sk.get_bone_global_rest(hb).origin).y - hero.global_position.y
	if not hero_sit.is_empty():
		_sit_h = float(hero_sit.h)
	var w := _smooth(0.0, 1.0, _sit_w)
	var drop := maxf(_sit_hip - (_sit_h + 0.1), 0.0)
	m.position.y = _sit_y0 - drop * w
	if sk == null:
		return
	var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var r := f.cross(Vector3.UP)
	for side in ["Left", "Right"]:
		var sgn := 1.0 if side == "Left" else -1.0
		_aim(sk, _hbone(side + "UpLeg"), _hbone(side + "Leg"), (f + Vector3.DOWN * 0.06 - r * sgn * 0.05).normalized(), w)
		_aim(sk, _hbone(side + "Leg"), _hbone(side + "Foot"), (Vector3.DOWN + f * 0.12).normalized(), w)
		_aim(sk, _hbone(side + "Foot"), _hbone(side + "ToeBase"), (f + Vector3.DOWN * 0.25).normalized(), w)
	# lean back a touch into the seat
	_aim(sk, _hbone("Spine"), _hbone("Spine1"), (Vector3.UP - f * 0.12).normalized(), w * 0.8)
	var hips := sk.global_transform * sk.get_bone_global_pose(maxi(_hbone("Hips"), 0)).origin
	for side in ["Left", "Right"]:
		var sgn := 1.0 if side == "Left" else -1.0
		var a := _hbone(side + "Arm")
		var fa := _hbone(side + "ForeArm")
		var hd := _hbone(side + "Hand")
		if a < 0 or fa < 0 or hd < 0:
			continue
		var sh := sk.global_transform * sk.get_bone_global_pose(a).origin
		var knee := hips + f * 0.36 - r * sgn * 0.14 + Vector3.UP * 0.1
		var el := sh + Vector3.DOWN * 0.27 + f * 0.04 - r * sgn * 0.05
		_aim(sk, a, fa, el - sh, w)
		var el2 := sk.global_transform * sk.get_bone_global_pose(fa).origin
		_aim(sk, fa, hd, knee - el2, w)


## sitting down, sitting and getting up as captured for Rocketbox, on the hero's own skeleton (see RbSit)
var _rb: RbSit = null

func rb_sit(sk: Skeleton3D) -> RbSit:
	if not RbSit.ready() or sk == null:
		return null
	if _rb == null or _rb.sk != sk:
		_rb = RbSit.new(sk)
	return _rb


func _sit_rb(dt: float, hero: Hero, sk: Skeleton3D) -> void:
	var rb := rb_sit(sk)
	var st: Dictionary = main.interiors.sitting
	var floor_y := hero.global_position.y
	if st.is_empty() or (st.get("phase", "") == "out" and not st.has("cap")):
		if _sit_on:
			# up again: the interiors stood the hero where the clip's feet are; ease the rest of the body back
			_sit_on = false
			_sit_fade = 1.0
		if _sit_fade > 0.0:
			_sit_fade = maxf(_sit_fade - dt * 4.0, 0.0)
			rb.apply(_sit_fade * _sit_fade, floor_y, _sit_h, true)
		_sit_w = 0.0
		return
	if not hero_sit.is_empty():
		_sit_h = float(hero_sit.h)
	if not _sit_on:
		_sit_on = true
		_sit_fade = 0.0
		rb.cur = ""
		if st.get("phase", "") == "on":
			rb.play(RbSit.IDLE, 0.0)
			_sit_w = 1.0
		else:
			rb.play(RbSit.DOWN, 0.0)
			_sit_w = 0.0
	if st.get("phase", "") == "out":
		rb.play(RbSit.UP, 0.3)
	elif rb.cur == RbSit.DOWN and rb.done():
		rb.play(RbSit.IDLE, RbSit.IDLE_FADE)
	rb.step(dt)
	_sit_w = move_toward(_sit_w, 1.0, dt * 4.0)
	rb.apply(_smooth(0.0, 1.0, _sit_w), floor_y, _sit_h)


## sitting down and getting up as captured from a real person (CMU 113_15): the whole body follows the clip, the
## hips' travel over the floor moves the model, and the seated hips are lifted or lowered onto this seat's height.
## The interiors hold the hero on the seat's floor spot meanwhile, and let go when the get-up has played.
const SIT_RATE := 1.2

func _sit_capture(dt: float, hero: Hero, m: Node3D, sk: Skeleton3D) -> void:
	var c: Dictionary = Acts.clips.sit
	var st: Dictionary = main.interiors.sitting
	if _sit_layer == null or _sit_layer.skel != sk:
		_sit_layer = Acts.Layer.new(sk)
	var sf := float(c.seat_from)
	var so := float(c.seat_to)
	var last := float(int(c.b) - int(c.a)) - 1.001
	if st.is_empty() or (st.get("phase", "") == "out" and not st.has("cap")):
		if _sit_on:
			# up again: the interiors moved the hero to where the clip's feet stand; the model goes back on him
			_sit_on = false
			m.position = _sit_m0
			_sit_fade = 1.0
		if _sit_fade > 0.0:
			_sit_fade = maxf(_sit_fade - dt * 5.0, 0.0)
			var k := _sit_fade * _sit_fade
			_sit_layer.apply(float(c.a) + _sit_last, k)
		_sit_w = 0.0
		return
	if not _sit_on:
		_sit_on = true
		_sit_fade = 0.0
		_sit_m0 = m.position
		_sit_f = 0.0
		_sit_idle = 0.0
		_sit_w = 0.0
		if st.get("phase", "") == "on":
			_sit_f = sf + 4.0
			_sit_w = 1.0
	if not hero_sit.is_empty():
		_sit_h = float(hero_sit.h)
	if st.get("phase", "") == "out":
		if _sit_f < so:
			_sit_f = so - 3.0
		_sit_f = minf(_sit_f + dt * 30.0 * SIT_RATE, last)
	elif _sit_f < sf + 4.0:
		_sit_f = minf(_sit_f + dt * 30.0 * SIT_RATE, sf + 4.0)
	else:
		# seated: the captured sitting frames to and fro, slowly (small shifts of weight, never a frozen pose)
		_sit_idle += dt * 30.0 * 0.45
		var span := maxf(so - 3.0 - (sf + 4.0), 1.0)
		var ph := fmod(_sit_idle, span * 2.0)
		_sit_f = sf + 4.0 + (ph if ph < span else span * 2.0 - ph)
	_sit_last = _sit_f
	_sit_w = move_toward(_sit_w, 1.0, dt * 3.0)
	var w := _smooth(0.0, 1.0, _sit_w)
	var f := float(c.a) + _sit_f
	_sit_layer.apply(f, w)
	_sit_layer.apply_hips(f, w)
	var i := clampi(int(_sit_f), 0, (c.k as Array).size() - 1)
	var o: Array = c.off[i]
	var down := float(c.k[i])
	var lift := (_sit_h + 0.1 - float(c.low)) * down
	m.position = _sit_m0 + (Basis(Vector3.UP, hero.yaw) * Vector3(float(o[0]), 0.0, float(o[1]))) * w + Vector3(0, lift * w, 0)


## both hands on the vault's lock: turning the dial (the hands follow it round a little) or holding the drill steady
func _work_pose(dt: float) -> void:
	var goal := 1.0 if not hero_work.is_empty() else 0.0
	_work_w = move_toward(_work_w, goal, dt * 4.0)
	if _work_w <= 0.001:
		return
	if not hero_work.is_empty():
		_work_at = hero_work.at
		_work_turn = float(hero_work.get("turn", 0.0))
	_work_t += dt
	var hero: Hero = main.hero
	var sk: Skeleton3D = hero.skel
	if sk == null or hero.model == null:
		return
	var w := _smooth(0.0, 1.0, _work_w)
	var right := hero.model.global_transform.basis.x.normalized()
	var up := Vector3.UP
	for side in ["Right", "Left"]:
		var a := _hbone(side + "Arm")
		var fa := _hbone(side + "ForeArm")
		var h := _hbone(side + "Hand")
		if a < 0 or fa < 0 or h < 0:
			continue
		var sgn := -1.0 if side == "Right" else 1.0
		# the two hands either side of the dial, a quarter turn apart, going round with it
		var ang := _work_turn * 0.35 + (0.0 if side == "Right" else PI)
		var off := (right * cos(ang) + up * sin(ang)) * 0.085 * sgn
		if hero_work.get("wiggle", 0.0) > 0.0:
			off = right * sgn * 0.12 + up * (sin(_work_t * 38.0) * 0.008)
		var tgt := _work_at + off
		var sh := sk.global_transform * sk.get_bone_global_pose(a).origin
		var el := sk.global_transform * sk.get_bone_global_pose(fa).origin
		var d := tgt - sh
		# a bent elbow: the upper arm a little down and out, the forearm straight onto the hand's spot
		var mid := sh + d * 0.5 + Vector3.DOWN * 0.12 + right * sgn * 0.06
		_aim(sk, a, fa, mid - sh, w)
		el = sk.global_transform * sk.get_bone_global_pose(fa).origin
		_aim(sk, fa, h, tgt - el, w)


func _end_arrest() -> void:
	if arrest.is_empty():
		return
	var hero: Hero = main.hero
	if arrest.has("m0"):
		hero.model.transform = arrest.m0
	hero.hold = false
	var o: Dictionary = arrest.o
	if o.get("st", "") == "arrest":
		o.st = "walk"
		o.kneel = 0.0
	arrest = {}
	main.arrested = false


# ---------------------------------------------------------------- posing bones
var _hb := {}

func _hbone(nm: String) -> int:
	var sk: Skeleton3D = main.hero.skel
	if _hb.get("_sk") != sk:
		_hb = {"_sk": sk}
	if not _hb.has(nm):
		_hb[nm] = sk.find_bone(nm) if sk else -1
	return _hb[nm]


func _bone(o: Dictionary, nm: String) -> int:
	if not o.has("b"):
		o.b = {}
	var b: Dictionary = o.b
	if not b.has(nm):
		b[nm] = (o.skel as Skeleton3D).find_bone(nm) if o.skel else -1
	return b[nm]


## turn a bone so the line to its child points along a world direction, by weight w over its current pose
static func _aim(sk: Skeleton3D, bone: int, child: int, dir_w: Vector3, w: float) -> void:
	if bone < 0 or child < 0 or w <= 0.001 or dir_w.length_squared() < 0.0001:
		return
	var d := (sk.global_transform.basis.orthonormalized().inverse() * dir_w).normalized()
	var g := sk.get_bone_global_pose(bone)
	var cur := sk.get_bone_global_pose(child).origin - g.origin
	if cur.length_squared() < 0.000001:
		return
	cur = cur.normalized()
	if cur.dot(d) < -0.999:
		d = (d + g.basis.x.normalized() * 0.02).normalized()
	var ng := Basis(Quaternion(cur, d)) * g.basis.orthonormalized()
	var parent := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var q := Quaternion((pg.inverse() * ng).orthonormalized())
	sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone).slerp(q, clampf(w, 0.0, 1.0)))


## both hands on the pistol, arms out towards a point (the stance American police aim in)
func _aim_two(o: Dictionary, target: Vector3, weight:=1.0) -> void:
	var sk: Skeleton3D = o.skel
	var ra := _bone(o, "RightArm")
	var la := _bone(o, "LeftArm")
	if ra < 0 or la < 0:
		return
	var sr := sk.global_transform * sk.get_bone_global_pose(ra).origin
	var sl := sk.global_transform * sk.get_bone_global_pose(la).origin
	var mid := (sr + sl) * 0.5
	var dir := (target - mid).normalized()
	var grip := mid + dir * 0.5 + Vector3(0, -0.05, 0)
	_aim(sk, ra, _bone(o, "RightForeArm"), grip - sr, weight)
	_aim(sk, _bone(o, "RightForeArm"), _bone(o, "RightHand"), grip - sr, weight)
	_aim(sk, la, _bone(o, "LeftForeArm"), grip - sl, weight)
	_aim(sk, _bone(o, "LeftForeArm"), _bone(o, "LeftHand"), grip - sl, weight)


## both hands out to take hold of something (a door, a driver, a cuffed pair of wrists)
func _reach(o: Dictionary, at: Vector3, w: float) -> void:
	var sk: Skeleton3D = o.skel
	for side in ["Right", "Left"]:
		var a := _bone(o, side + "Arm")
		if a < 0:
			continue
		var sh := sk.global_transform * sk.get_bone_global_pose(a).origin
		var d := at - sh
		_aim(sk, a, _bone(o, side + "ForeArm"), d, w)
		_aim(sk, _bone(o, side + "ForeArm"), _bone(o, side + "Hand"), d, w * 0.8)


static func _smooth(a: float, b: float, x: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## armed officers shoot at the player's car: the body takes dents, a few shots get through to the driver
func _fire_at_car(o: Dictionary, sk: Skeleton3D, dt: float) -> void:
	var c: Car = main.car
	var n: Node3D = o.node
	var tp := c.global_position + Vector3(0, 0.9, 0)
	var dist := n.global_position.distance_to(tp)
	if dist > 45.0:
		return
	if sk and o.arm >= 0:
		var sh: Vector3 = sk.global_transform * sk.get_bone_global_pose(o.arm).origin
		_point_bone(sk, o.arm, o.fore, (tp - sh).normalized())
	o.fire -= dt
	if o.fire > 0.0:
		return
	o.fire = _rng.randf_range(0.5, 1.1)
	main._play("pistol", n.global_position + Vector3(0, 1.4, 0))
	var chance := clampf(0.6 - dist * 0.01 - c.linear_velocity.length() * 0.012, 0.1, 0.6)
	if _rng.randf() < chance:
		c.hit(4.6)
		if _rng.randf() < 0.3:
			hurt(_rng.randf_range(3.0, 6.0))


## point a bone's child along a world direction (the arm straight at the target)
func _point_bone(sk: Skeleton3D, bone: int, child: int, dir_w: Vector3) -> void:
	var inv := sk.global_transform.affine_inverse()
	var d := (inv.basis * dir_w).normalized()
	var g := sk.get_bone_global_pose(bone)
	var cpos := sk.get_bone_global_pose(child).origin
	var cur := (cpos - g.origin).normalized()
	var q := Quaternion(cur, d)
	var ng := Basis(q) * g.basis.orthonormalized()
	var parent := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	sk.set_bone_pose_rotation(bone, Quaternion((pg.inverse() * ng).orthonormalized()))
	# straight elbow
	var parent2 := sk.get_bone_parent(child)
	if parent2 == bone:
		sk.set_bone_pose_rotation(child, sk.get_bone_rest(child).basis.get_rotation_quaternion())


func hurt(amount: float) -> void:
	if OS.has_environment("HURTLOG"):
		print("HURT ", snappedf(amount, 0.1), " health=", snappedf(health, 0.1), " by ", get_stack().slice(1, 4).map(func(k): return "%s:%d" % [k.function, k.line]))
	health -= amount
	_hurt_t = 0.35
	_regen_t = 6.0
	if health <= 0.0:
		health = 0.0
		wasted.emit()


## a ray against the officers (as capsules); returns the officer hit or null
func shoot_officer(from: Vector3, dir: Vector3, max_t: float) -> Dictionary:
	var best := {}
	var bt := max_t
	for o in officers:
		if o.dead:
			continue
		var p: Vector3 = (o.node as Node3D).global_position
		var t := Arsenal._ray_capsule(from, dir, p + Vector3(0, 0.25, 0), p + Vector3(0, 1.55, 0), 0.3)
		if t >= 0.0 and t < bt:
			bt = t
			best = o
	if not best.is_empty():
		best.hp -= 40.0
		if best.hp <= 0.0:
			best.dead = true
			best.t = 0.0
			add_star()
		best["hit_t"] = bt
	return best


# ---------------------------------------------------------------- update
func step(dt: float) -> void:
	cool_down = maxf(cool_down - dt, 0.0)
	if main.car == null or (main.car as Car).linear_velocity.length() > 1.5:
		_still_t = 0.0
	_tick_arrest(dt)
	_blink += dt
	_hurt_t = maxf(_hurt_t - dt, 0.0)
	_regen_t -= dt
	if _regen_t <= 0.0 and health < 100.0:
		health = minf(health + dt * 4.0, 100.0)
	var p := _player_pos()
	_pit_msg = maxf(_pit_msg - dt, 0.0)
	_tick_spikes(dt)
	# how many cars come for each level
	var want: int = [0, 1, 2, 3, 4, 5][stars]
	_spawn_t -= dt
	if units.size() < want and _spawn_t <= 0.0:
		_spawn_t = 2.5
		_spawn_unit()
	var seen := false
	_block_t -= dt
	if stars >= 3 and blocks.is_empty() and _block_t <= 0.0 and main.car != null and main.mountain == null:
		_block_t = 6.0
		if try_roadblock(main.car.global_position, main.car.linear_velocity):
			_block_t = 40.0
	for i in range(blocks.size() - 1, -1, -1):
		var bk: Dictionary = blocks[i]
		var bd := (bk.pos as Vector3).distance_to(p)
		for u in bk.units:
			_lamps(u, bd)
		if bd < 60.0:
			seen = true
		if bd > 280.0 or (stars == 0 and bd > 90.0):
			_clear_block(bk)
			blocks.remove_at(i)
	if _heli_tick(dt, p):
		seen = true
	for i in range(units.size() - 1, -1, -1):
		var u: Dictionary = units[i]
		var c: Car = u.car
		var d := c.global_position.distance_to(p)
		if d < 70.0:
			seen = true
		if stars > 0:
			if u.out:
				# nobody at the wheel: it stays where they left it
				c.drive(dt, 0.0, 0.0, true)
			else:
				_drive_unit(u, dt)
			if c.linear_velocity.length() < 2.0:
				u.slow = u.get("slow", 0.0) + dt
			else:
				u.slow = 0.0
			# getting no nearer (going round a block, backing off a wall again and again)
			# (measured along the streets while it follows them: the way there may well lead round a bend or a block)
			var left: float = maxf(d, float(u.get("left", d))) if d > 30.0 else d
			if left < float(u.get("best", 1e9)) - 5.0:
				u.best = left
				u.prog_t = 0.0
			elif not u.out:
				u.prog_t = float(u.get("prog_t", 0.0)) + dt
			var pc: Car = main.car
			if pc and pc.linear_velocity.length() < 1.5:
				_still_t += dt / maxf(units.size(), 1)
			# (a car held up further off, by a jam or a wreck in the road: they leave it and come on foot)
			if not u.out and main.car == null and ((d < 22.0 and c.linear_velocity.length() < 3.0) or (d < 50.0 and u.slow > 2.0) \
					or (d < 110.0 and u.slow > 3.5) \
					or (d < 110.0 and float(u.get("prog_t", 0.0)) > 8.0)):
				_officer_out(u)
			elif not u.out and stars <= 2 and pc and _still_t > 1.2 and d < 24.0 and c.linear_velocity.length() < 2.5:
				# the player's car has stopped with them close by: out they get to pull the driver out
				_officer_out(u)
			elif not u.out and stars <= 2 and pc and _still_t > 1.2 and d < 110.0 and float(u.get("prog_t", 0.0)) > 8.0:
				# the player sits in a stopped car the police car can't get nearer to: the officer walks over
				_officer_out(u)
		else:
			c.drive(dt, 0.0, 0.0, false)
		_lamps(u, d)
		var siren: AudioStreamPlayer3D = u.siren
		if stars == 0 and siren.playing:
			siren.stop()
		# a car held up far off (a dead end, a jam) is sent away, and another comes from somewhere else
		if (stars == 0 and d > 120.0) or d > 380.0 or (stars > 0 and not u.out and float(u.get("prog_t", 0.0)) > 10.0 and d > 110.0) \
				or (stars > 0 and not u.out and float(u.get("prog_t", 0.0)) > 4.5 and d > 45.0 and not _in_view(c.global_position)):
			_spawn_t = minf(_spawn_t, 0.4)
			_park_car(u)
			units.remove_at(i)
	for i in range(officers.size() - 1, -1, -1):
		var o: Dictionary = officers[i]
		_tick_officer(o, dt)
		if o.get("parked", false):
			continue                      # back in the police car
		var od := (o.node as Node3D).global_position.distance_to(p)
		if od < (85.0 if o.get("st", "") in ["door", "walk"] else 40.0) and not o.dead:
			seen = true                   # an officer coming on foot still has them in sight
		if od > 160.0 or (o.dead and o.t > 40.0) or (stars == 0 and od > 50.0):
			o.parked = true
			_park_cop(o.entry)
			officers.remove_at(i)
	if stars > 0:
		if seen:
			_unseen = 0.0
			_found = true
		else:
			# still on their way and not there yet: the search lasts longer than once they have lost the player
			_unseen += dt * (1.0 if _found else 0.22 if not units.is_empty() else 0.4)
			if _unseen > 8.0 + stars * 4.0:
				stars -= 1
				_unseen = 0.0


## the police cars out on the streets (chasing, or parked across a road)
## police cars left standing in the road (officers out on foot): traffic waits behind them instead of pushing them
## away; moving cars and roadblocks stay as before, so a cruiser never ends up boxed in by cars waiting on it
func street_cars() -> Array:
	var out: Array = []
	for u in units:
		if u.get("out", false):
			out.append(u.car)
	return out


## a car's light bar: alternate red and blue, the light only when it is near enough to matter
func _lamps(u: Dictionary, d: float) -> void:
	var on := fmod(_blink, 0.5) < 0.25
	var lamps: Array = u.bar
	((lamps[0] as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.3
	((lamps[1] as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 0.3 if on else 6.0
	var l: OmniLight3D = lamps[2]
	l.light_color = Color(1, 0.1, 0.05) if on else Color(0.15, 0.3, 1)
	l.light_energy = 2.0 if d < 80.0 else 0.0


# ---------------------------------------------------------------- roadblocks
## two police cars parked across the road a couple of blocks ahead of a car going at speed, officers behind them.
## Returns false when the player is not on a city street or there is no room ahead.
func try_roadblock(p: Vector3, v: Vector3) -> bool:
	v.y = 0.0
	if v.length() < 6.0 or _car_pool.size() < 2:
		return false
	var net := City.roads
	var on := net.nearest_edge(p, 12.0, v)
	if on.is_empty():
		return false
	# straight on along the street, a crossing or two if need be, to a piece of road with room for a block
	var i := int(on[0])
	var e := net.edges[i]
	var left: float = e.length - float(on[1])
	var gone := 0.0
	var at_s := -1.0
	for hop in 7:
		var from: float = maxf(135.0 - gone, float(on[1]) + 135.0 if hop == 0 else 22.0)
		if from < e.length - 24.0:
			at_s = from
			break
		gone += left if hop == 0 else e.length
		var best: Array = []
		for n: Array in e.next:
			if absf(n[1]) < 0.9 and (best.is_empty() or absf(n[1]) < absf(best[1])):
				best = n
		if best.is_empty() or gone > 330.0:
			return false
		i = best[0]
		e = net.edges[i]
	if at_s < 0.0 or e.yard:
		return false
	var center := net.at3(i, at_s)
	var gy := _ground_y(center)
	if is_nan(gy):
		return false
	var way := net.way(i, at_s)
	var fwd := Vector3(way.x, 0, way.y)
	var side := Vector3(-fwd.z, 0, fwd.x)
	var bk := {"units": [], "cops": [], "pos": Vector3(center.x, gy, center.z), "half": e.width * 0.5}
	var apart := clampf(e.width * 0.23, 2.7, 4.2)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var at := center + side * s * apart
		var y := _ground_y(at)
		if is_nan(y):
			y = gy
		var pu: Dictionary = _car_pool.pop_back()
		var c: Car = pu.car
		# side-on across the lane, turned a little, as if pulled up in a hurry
		var heading := side * s
		var yaw := atan2(heading.x, heading.z) + s * 0.35
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y - c.floor_y + 0.01, at.z))       # (on its tyres: it does not move)
		_crew_in(c, false)
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		c.visible = true
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		c.freeze = true
		c.reset_physics_interpolation()
		var sp: AudioStreamPlayer3D = pu.siren
		sp.play(_rng.randf() * 2.0)
		bk.units.append({"car": c, "bar": pu.bar, "siren": sp})
		# a city car standing where the police car goes is sent away (it would end up under it)
		for t in main.traffic.cars.duplicate():
			if (t as TrafficCar).where.distance_to(at) < 7.5:
				main.traffic.cars.erase(t)
				main.traffic._park_car(t)
		var cop_at := at + fwd * 3.2
		cop_at.y = y
		var o := _spawn_cop(cop_at, true)
		if not o.is_empty():
			bk.cops.append(o)
	_dress_block(bk, center, gy, fwd, side, stars >= 3)
	blocks.append(bk)
	if main.has_method("show_msg"):
		main.show_msg("Oldinda politsiya yo'l to'sig'i!" + ("  Ehtiyot bo'ling: tikanli lenta!" if bk.has("strip") else ""), 3.0)
	return true


## striped barriers in the gaps beside the two cars, and at three stars and up a spike strip laid across the road
## on the near side of the block
func _dress_block(bk: Dictionary, center: Vector3, gy: float, fwd: Vector3, side: Vector3, spikes: bool) -> void:
	var b := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	bk.props = []
	for s: float in [-1.0, 1.0]:
		var at := center + side * s * clampf(float(bk.half) + 0.3, 5.6, 8.5)
		var y := _ground_y(at)
		if is_nan(y):
			y = gy
		var rb := RigidBody3D.new()
		rb.mass = 20.0
		rb.collision_layer = 1
		rb.collision_mask = 1
		var mi := MeshInstance3D.new()
		mi.mesh = Chase.barrier_mesh()
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.0, 1.2, 0.7)
		cs.shape = bs
		cs.position = Vector3(0, 0.6, 0)
		rb.add_child(cs)
		add_child(rb)
		rb.global_transform = Transform3D(b, Vector3(at.x, y + 0.02, at.z))
		rb.sleeping = true
		rb.reset_physics_interpolation()
		bk.props.append(rb)
	if not spikes:
		return
	var sp := center - fwd * 16.0
	# nothing of the traffic left standing on it
	for t in main.traffic.cars.duplicate():
		if (t as TrafficCar).where.distance_to(sp) < 9.0:
			main.traffic.cars.erase(t)
			main.traffic._park_car(t)
	var sy := _ground_y(sp)
	var est := gy + City.hy(sp.x, sp.z, gy + 1.0) - City.hy(center.x, center.z, gy + 1.0)
	if is_nan(sy) or absf(sy - est) > 0.8:
		sy = est
	for s: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = Chase.strip_mesh()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var at2 := sp + side * s * (Chase.STRIP_LEN / 2.0 + 0.15)
		mi.global_transform = Transform3D(b if s > 0.0 else b.rotated(Vector3.UP, PI), Vector3(at2.x, sy + 0.01, at2.z))
		bk.props.append(mi)
	bk.strip = {"pos": Vector3(sp.x, sy, sp.z), "fwd": fwd, "side": side}


## a car driven over a block's spike strip gets flat tyres; a car on flat tyres shimmies and slides at speed
func _tick_spikes(_dt: float) -> void:
	var c: Car = main.car
	if c == null:
		return
	if Chase.is_spiked(c):
		Chase.wobble(c, _blink)
		return
	for bk in blocks:
		if not bk.has("strip"):
			continue
		var st: Dictionary = bk.strip
		var rel: Vector3 = c.global_position - (st.pos as Vector3)
		if absf(rel.dot(st.fwd)) < 1.9 and absf(rel.dot(st.side)) < Chase.STRIP_LEN + 0.4 and absf(rel.y) < 2.5:
			spike_car(c)
			return


func spike_car(c: Car) -> void:
	Chase.spike(c)
	c.hit(6.0)
	if _pop_snd == null:
		_pop_snd = AudioStreamPlayer3D.new()
		_pop_snd.stream = Chase.pop_sound()
		_pop_snd.unit_size = 14.0
		_pop_snd.volume_db = 4.0
		add_child(_pop_snd)
	_pop_snd.global_position = c.global_position
	_pop_snd.play()
	if main.has_method("show_msg"):
		main.show_msg("Shinalar teshildi! Ustaxonada yangi shina qo'yiladi", 4.0)


## the height of whatever is under a point (street, bridge deck or hill); NAN if nothing is there
func _ground_y(at: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, City.rise(at) + 30.0 if at.y == 0.0 or not City.roofed(at) else at.y + 1.5, at.z), Vector3(at.x, City.rise(at) - 30.0, at.z))
	q.collision_mask = 1
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return NAN
		# cars and people standing on the road are not the road
		if hit.collider is RigidBody3D or hit.collider is CharacterBody3D or hit.collider is TrafficCar:
			skip.append(hit.rid)
			continue
		return (hit.position as Vector3).y
	return NAN


func _clear_block(bk: Dictionary) -> void:
	for u in bk.units:
		var c: Car = u.car
		c.freeze = false
		_park_car(u)
	for o in bk.cops:
		if o.get("parked", false):
			continue
		for i in range(officers.size() - 1, -1, -1):
			if is_same(officers[i], o):
				o.parked = true
				_park_cop(o.entry)
				officers.remove_at(i)
				break
	bk.units.clear()
	bk.cops.clear()
	for n in bk.get("props", []):
		if is_instance_valid(n):
			(n as Node).queue_free()
	bk.props = []
	bk.erase("strip")


# ---------------------------------------------------------------- helicopter
## the black Apache, built once while loading (scripts/apache.gd)
func _build_heli() -> void:
	heli = Apache.new()
	heli.name = "PoliceHeli"
	add_child(heli)
	(heli as Apache).build(_red, _blue)
	_heli_light = heli.light
	_heli_snd = heli.snd
	heli.visible = false
	heli.process_mode = Node.PROCESS_MODE_DISABLED
	heli.global_position = Vector3(0, -600.0, 0)


func _mi(m: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## at five stars, and only then, the Apache flies over the chase and keeps a light on the player; returns true while it
## sees them
func _heli_tick(dt: float, p: Vector3) -> bool:
	if heli == null:
		return false
	var want := stars >= HELI_STARS
	if want and not heli_on:
		heli_on = true
		_heli_note = false
		var a := _rng.randf() * TAU
		var from := p + Vector3(cos(a), 0, sin(a)) * 260.0
		heli.global_position = Vector3(from.x, maxf(p.y, City.rise(from)) + HELI_HEIGHT + 12.0, from.z)
		if main.mountain:
			heli.global_position = main.mountain.heli_from(p)      # up out of the depth, as in the film
		heli.reset_physics_interpolation()
		_heli_v = Vector3.ZERO
		heli.visible = true
		heli.process_mode = Node.PROCESS_MODE_INHERIT
		_heli_snd.play()
	if not heli_on:
		return false
	var hp := heli.global_position
	var goal: Vector3
	var leaving := not want
	if leaving:
		var away := hp - p
		away.y = 0.0
		goal = hp + (away.normalized() if away.length() > 1.0 else Vector3.FORWARD) * 80.0 + Vector3(0, 14.0, 0)
	elif main.mountain:
		goal = main.mountain.heli_goal(p)
	else:
		var lead: Vector3 = (main.car.linear_velocity if main.car else Vector3.ZERO) * 1.2
		lead.y = 0.0
		var ground := maxf(p.y, City.rise(p + lead))
		if _roof_t - dt <= 0.0:
			# hover beside the player over the lowest roof round them, so it doesn't sit up at a tower's height
			var c := p + lead
			var best := _top_y(Vector3(c.x + _heli_off.x, 0, c.z + _heli_off.y)) - 3.0
			for k in 8:
				var o := Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * 13.0
				var r := _top_y(Vector3(c.x + o.x, 0, c.z + o.y))
				if r < best:
					best = r
					_heli_off = o
		goal = Vector3(p.x + lead.x + _heli_off.x, ground + HELI_HEIGHT, p.z + lead.z + _heli_off.y)
	_roof_t -= dt
	if main.mountain:
		_roof_y = -1000.0
	elif _roof_t <= 0.0:
		_roof_t = 0.3
		var ahead := Vector3(_heli_v.x, 0, _heli_v.z)
		_roof_y = maxf(maxf(_top_y(hp), _top_y(hp + ahead * 0.8)), _top_y(goal))
		if ahead.length() > 12.0:
			# far ahead only at speed: hovering slowly beside a tower it shouldn't keep bobbing up over it
			_roof_y = maxf(_roof_y, maxf(_top_y(hp + ahead * 1.6), _top_y(hp + ahead * 2.6)))
	goal.y = maxf(goal.y, _roof_y + 12.0)
	var to := goal - hp
	# slow down in time to stop over the goal instead of overshooting it into the towers beyond
	var flat_to := Vector3(to.x, 0, to.z)
	var spd := minf(HELI_SPEED, sqrt(2.0 * 7.0 * maxf(flat_to.length() - 2.0, 0.0)))
	var desire := flat_to.normalized() * spd if flat_to.length() > 0.5 else Vector3.ZERO
	# height held on its own, braking in time so it never dives down to the street
	var dy := goal.y - hp.y
	desire.y = clampf(signf(dy) * sqrt(2.0 * 5.0 * absf(dy)), -20.0, 16.0)
	_heli_v = _heli_v.move_toward(desire, 9.0 * dt)
	if hp.y < _roof_y + 9.0:
		# a roof is coming up under it: climb first, so it never clips into a tower
		_heli_v.y = maxf(_heli_v.y, 14.0)
	heli.global_position = hp + _heli_v * dt
	# lean into the way it flies, nose round to the player
	var flat := Vector3(_heli_v.x, 0, _heli_v.z)
	var face := p - heli.global_position
	face.y = 0.0
	var yaw := atan2(-face.x, -face.z) if face.length() > 2.0 else heli.rotation.y
	heli.rotation.y = lerp_angle(heli.rotation.y, yaw, 1.0 - exp(-1.5 * dt))
	var local := heli.global_transform.basis.inverse() * flat
	heli.rotation.x = lerpf(heli.rotation.x, clampf(-local.z * 0.012, -0.3, 0.3), 1.0 - exp(-3.0 * dt))
	heli.rotation.z = lerpf(heli.rotation.z, clampf(local.x * 0.01, -0.3, 0.3), 1.0 - exp(-3.0 * dt))
	(heli as Apache).turn(dt, _blink)
	var night: float = main.daynight.night if main.get("daynight") else 0.0
	_heli_light.light_energy = (12.0 * night) if not leaving else 0.0
	if not leaving:
		_heli_light.look_at(p + Vector3(0, 0.5, 0), Vector3.UP)
	var dh := Vector2(hp.x - p.x, hp.z - p.z).length()
	if leaving:
		if dh > 300.0:
			heli_on = false
			_heli_snd.stop()
			heli.visible = false
			heli.process_mode = Node.PROCESS_MODE_DISABLED
			heli.global_position = Vector3(0, -600.0, 0)
		return false
	if not _heli_note and dh < 120.0:
		_heli_note = true
		if main.has_method("show_msg"):
			main.show_msg("★★★★★  Politsiya Apache’si tepangizda!", 3.5)
	var hidden: bool = main.interiors != null and main.interiors.has_method("inside_any") and main.interiors.inside_any(p)
	var sees := dh < HELI_SEES and not hidden
	# the nose gun: three quick shots, then it looks for its aim again
	if sees and _heli_burst > 0:
		_heli_shot_t -= dt
		if _heli_shot_t <= 0.0:
			_heli_burst -= 1
			_heli_shot_t = 0.11
			(heli as Apache).shot()
			main._play("rifle", heli.global_position)
	if sees and stars >= HELI_STARS:
		_heli_fire -= dt
		if _heli_fire <= 0.0:
			_heli_fire = _rng.randf_range(1.9, 3.0)
			_heli_burst = 3
			_heli_shot_t = 0.0
			var speed: float = main.car.linear_velocity.length() if main.car else main.hero.velocity.length()
			if _rng.randf() < clampf(0.35 - speed * 0.008, 0.08, 0.35):
				if main.car:
					main.car.hit(5.0)
				else:
					hurt(_rng.randf_range(6.0, 10.0))
	return sees


## the top of whatever stands at a point (a roof, or the ground)
func _top_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 260.0, at.z), Vector3(at.x, -60.0, at.z))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -1000.0 if hit.is_empty() else (hit.position as Vector3).y


## after an arrest or death: everyone stands down
func reset() -> void:
	_end_arrest()
	stars = 0
	health = 100.0
	_unseen = 0.0
	cool_down = 6.0
	for bk in blocks:
		_clear_block(bk)
	blocks.clear()
	_block_t = 0.0
	if heli and heli_on:
		heli_on = false
		_heli_snd.stop()
		heli.visible = false
		heli.process_mode = Node.PROCESS_MODE_DISABLED
		heli.global_position = Vector3(0, -600.0, 0)
	for u in units:
		_park_car(u)
	units.clear()
	for o in officers:
		o.parked = true
		_park_cop(o.entry)
	officers.clear()


func hud_text() -> String:
	if stars == 0:
		return ""
	var s := ""
	for i in 5:
		s += "★" if i < stars else "☆"
	return s


func stars_visible() -> bool:
	# flash while out of their sight
	return _unseen < 1.0 or fmod(_blink, 0.6) < 0.4


func hurt_flash() -> float:
	return _hurt_t / 0.35
