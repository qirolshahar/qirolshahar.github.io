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
const HELI_SPEED := 34.0        ## m/s: a fast car on a straight road can get away from it
const HELI_HEIGHT := 30.0
const HELI_SEES := 110.0        ## how far across the ground the helicopter keeps you in sight
var blocks: Array = []          ## roadblocks: Dictionary: units (parked cars), cops, pos
var _block_t := 0.0
var heli: Node3D = null
var heli_on := false
var _heli_v := Vector3.ZERO
var _heli_rotor: Node3D
var _heli_tail: Node3D
var _heli_light: SpotLight3D
var _heli_snd: AudioStreamPlayer3D
var _heli_lamps: Array = []
var _heli_fire := 3.0
var _heli_note := false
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
		var sp := AudioStreamPlayer3D.new()
		sp.stream = _siren
		sp.unit_size = 18.0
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


func _park_car(u: Dictionary) -> void:
	var c: Car = u.car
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
	var p := _player_pos()
	for attempt in 20:
		var ax := _rng.randi() % 2
		var ln := clampi(int(round(((p.z if ax == 0 else p.x) - City.ORG) / City.PITCH)) + _rng.randi_range(-1, 1), 0, City.NB)
		var d := 1 if _rng.randf() < 0.5 else -1
		var along := (p.x if ax == 0 else p.z) - d * _rng.randf_range(80.0, 130.0)
		if along < City.ORG + 20.0 or along > City.ORG + City.NB * City.PITCH - 20.0:
			continue
		var pos := TrafficCar.lane_pos(ax, ln, d, along)
		# keep clear of intersections and out of the camera's view
		var u := fposmod(along - City.ORG, City.PITCH)
		if u < City.RH + 6.0 or u > City.PITCH - City.RH - 6.0:
			continue
		var cam: Camera3D = main.cam
		var to := pos - cam.global_position
		if to.length() < 140.0 and to.normalized().dot(-cam.global_transform.basis.z) > 0.3:
			continue
		if _car_pool.is_empty():
			return
		var pu: Dictionary = _car_pool.pop_back()
		var c: Car = pu.car
		var fwd := TrafficCar.fwd_of(ax, d)
		c.global_transform = Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), City.lift(pos) + Vector3(0, 0.4, 0))
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		c.visible = true
		c.freeze = false
		c.sleeping = false
		c.linear_velocity = fwd * 14.0
		c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
		var sp: AudioStreamPlayer3D = pu.siren
		sp.play(_rng.randf() * 2.0)
		units.append({"car": c, "stuck": 0.0, "reverse": 0.0, "bar": pu.bar, "siren": sp, "out": false})
		return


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
	if dist > 28.0:
		wp = _waypoint(pos, target, c.global_transform.basis.z)
	u.pit_t = maxf(float(u.get("pit_t", 0.0)) - dt, 0.0)
	if stars >= 3 and pc and dist < 26.0 and u.reverse <= 0.0 and pc.linear_velocity.length() > 12.0:
		if _pit(u, c, pc, dt):
			return
	var local := c.global_transform.affine_inverse() * wp
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 1.8, -1.0, 1.0)
	var speed := c.linear_velocity.length()
	var th := 1.0
	if absf(ang) > 0.6 and speed > 11.0:
		th = -0.6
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
		if u.stuck > 1.6:
			u.stuck = 0.0
			u.reverse = 1.4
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


## the next point on the road grid that leads towards the target
func _waypoint(pos: Vector3, target: Vector3, fwd: Vector3) -> Vector3:
	var ix := clampi(int(round((pos.x - City.ORG) / City.PITCH)), 0, City.NB)
	var iz := clampi(int(round((pos.z - City.ORG) / City.PITCH)), 0, City.NB)
	var cx := City.gl(ix)
	var cz := City.gl(iz)
	var on_x := absf(pos.z - cz) < City.RH + 1.0      # on a road that runs along x
	var on_z := absf(pos.x - cx) < City.RH + 1.0
	var dx := target.x - pos.x
	var dz := target.z - pos.z
	if on_x and on_z:
		# in a crossing: leave along the axis with more ground to cover
		if absf(dx) > absf(dz):
			return Vector3(cx + signf(dx) * City.PITCH, 0, cz if absf(target.z - cz) > City.RH else target.z)
		return Vector3(cx if absf(target.x - cx) > City.RH else target.x, 0, cz + signf(dz) * City.PITCH)
	if on_x:
		if absf(target.z - cz) < City.RH:
			return target
		var a := floorf((pos.x - City.ORG) / City.PITCH) * City.PITCH + City.ORG
		var end := a if absf(a - target.x) < absf(a + City.PITCH - target.x) else a + City.PITCH
		return Vector3(end, 0, cz)
	if on_z:
		if absf(target.x - cx) < City.RH:
			return target
		var a2 := floorf((pos.z - City.ORG) / City.PITCH) * City.PITCH + City.ORG
		var end2 := a2 if absf(a2 - target.z) < absf(a2 + City.PITCH - target.z) else a2 + City.PITCH
		return Vector3(cx, 0, end2)
	return target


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
		at.y = City.rise(at) + (City.ROAD_Y if not _on_pavement(at) else City.SIDEWALK_H)
		var o := _spawn_cop(at, false)
		if o.is_empty():
			return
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


static func _on_pavement(p: Vector3) -> bool:
	var u := fposmod(p.x - City.ORG, City.PITCH)
	var v := fposmod(p.z - City.ORG, City.PITCH)
	return u > City.RH and u < City.PITCH - City.RH and v > City.RH and v < City.PITCH - City.RH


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
		n.global_position.y = City.rise(n.global_position) + (City.SIDEWALK_H if _on_pavement(n.global_position) else City.ROAD_Y)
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
	n.global_position.y = City.rise(n.global_position) + (City.SIDEWALK_H if _on_pavement(n.global_position) else City.ROAD_Y)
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
	if stars >= 3 and blocks.is_empty() and _block_t <= 0.0 and main.car != null:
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
			if d < float(u.get("best", 1e9)) - 5.0:
				u.best = d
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
		if (stars == 0 and d > 120.0) or d > 380.0 or (stars > 0 and not u.out and float(u.get("prog_t", 0.0)) > 10.0 and d > 110.0):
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
			_unseen += dt * (1.0 if _found else 0.4)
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
	var ax := 0 if absf(v.x) > absf(v.z) else 1
	var d := 1.0 if (v.x if ax == 0 else v.z) > 0.0 else -1.0
	var cross := p.z if ax == 0 else p.x
	var ln := clampi(int(round((cross - City.ORG) / City.PITCH)), 0, City.NB)
	if absf(cross - City.gl(ln)) > City.RH - 1.0:
		return false
	var along0 := p.x if ax == 0 else p.z
	var target := along0 + d * 175.0
	var mid := City.ORG + (floorf((target - City.ORG) / City.PITCH) + 0.5) * City.PITCH
	if mid < City.ORG + 30.0 or mid > City.END - 30.0 or (mid - along0) * d < 110.0:
		return false
	var cl := City.gl(ln)
	var center := Vector3(mid, 0.0, cl) if ax == 0 else Vector3(cl, 0.0, mid)
	var gy := _ground_y(center)
	if is_nan(gy):
		return false
	var fwd := TrafficCar.fwd_of(ax, int(d))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var bk := {"units": [], "cops": [], "pos": Vector3(center.x, gy, center.z)}
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var at := center + side * s * 2.9
		var y := _ground_y(at)
		if is_nan(y):
			y = gy
		var pu: Dictionary = _car_pool.pop_back()
		var c: Car = pu.car
		# side-on across the lane, turned a little, as if pulled up in a hurry
		var heading := side * s
		var yaw := atan2(heading.x, heading.z) + s * 0.35
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y + 0.35, at.z))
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
		var at := center + side * s * 7.0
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
	var est := gy + City.rise(sp) - City.rise(center)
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
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, City.rise(at) + 30.0, at.z), Vector3(at.x, City.rise(at) - 30.0, at.z))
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
## a police helicopter built once while loading: navy and white body, glass nose, skids, two rotors, a searchlight
func _build_heli() -> void:
	heli = Node3D.new()
	heli.name = "PoliceHeli"
	add_child(heli)
	var navy := StandardMaterial3D.new()
	navy.albedo_color = Color(0.07, 0.11, 0.25)
	navy.metallic = 0.4
	navy.roughness = 0.35
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.91, 0.93)
	white.roughness = 0.4
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.12, 0.16)
	glass.metallic = 0.6
	glass.roughness = 0.08
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.07)
	dark.roughness = 0.6
	var body := Node3D.new()
	heli.add_child(body)
	var cab := _mi(CapsuleMesh.new(), navy, body)
	(cab.mesh as CapsuleMesh).radius = 1.15
	(cab.mesh as CapsuleMesh).height = 4.6
	cab.rotation.x = PI / 2.0
	cab.scale = Vector3(1.0, 1.0, 0.9)
	var stripe := _mi(BoxMesh.new(), white, body)
	(stripe.mesh as BoxMesh).size = Vector3(2.34, 0.42, 3.2)
	stripe.position = Vector3(0, -0.15, 0.2)
	var nose := _mi(SphereMesh.new(), glass, body)
	(nose.mesh as SphereMesh).radius = 1.0
	(nose.mesh as SphereMesh).height = 1.8
	nose.position = Vector3(0, 0.15, -1.75)
	nose.scale = Vector3(1.05, 0.95, 1.1)
	var boom := _mi(CylinderMesh.new(), white, body)
	(boom.mesh as CylinderMesh).top_radius = 0.16
	(boom.mesh as CylinderMesh).bottom_radius = 0.42
	(boom.mesh as CylinderMesh).height = 5.0
	boom.rotation.x = -PI / 2.0
	boom.position = Vector3(0, 0.35, 4.3)
	var fin := _mi(BoxMesh.new(), navy, body)
	(fin.mesh as BoxMesh).size = Vector3(0.12, 1.3, 0.8)
	fin.position = Vector3(0, 0.9, 6.6)
	fin.rotation.x = -0.35
	var tailplane := _mi(BoxMesh.new(), white, body)
	(tailplane.mesh as BoxMesh).size = Vector3(1.5, 0.08, 0.45)
	tailplane.position = Vector3(0, 0.4, 5.9)
	for sx in [-1.0, 1.0]:
		var word := Label3D.new()
		word.text = "POLITSIYA"
		word.font_size = 64
		word.pixel_size = 0.006
		word.modulate = Color(0.07, 0.11, 0.25)
		word.outline_size = 0
		word.position = Vector3(sx * 1.18, -0.15, 0.35)
		word.rotation.y = sx * PI / 2.0
		word.shaded = true
		body.add_child(word)
	var mast := _mi(CylinderMesh.new(), dark, body)
	(mast.mesh as CylinderMesh).top_radius = 0.12
	(mast.mesh as CylinderMesh).bottom_radius = 0.22
	(mast.mesh as CylinderMesh).height = 0.6
	mast.position = Vector3(0, 1.3, -0.1)
	for sx in [-1.0, 1.0]:
		var skid := _mi(CylinderMesh.new(), dark, body)
		(skid.mesh as CylinderMesh).top_radius = 0.06
		(skid.mesh as CylinderMesh).bottom_radius = 0.06
		(skid.mesh as CylinderMesh).height = 3.6
		skid.rotation.x = PI / 2.0
		skid.position = Vector3(sx * 0.95, -1.45, -0.2)
		for sz in [-1.0, 0.8]:
			var strut := _mi(CylinderMesh.new(), dark, body)
			(strut.mesh as CylinderMesh).top_radius = 0.05
			(strut.mesh as CylinderMesh).bottom_radius = 0.05
			(strut.mesh as CylinderMesh).height = 0.7
			strut.position = Vector3(sx * 0.8, -1.15, sz)
			strut.rotation.z = sx * 0.35
	_heli_rotor = Node3D.new()
	_heli_rotor.position = Vector3(0, 1.62, -0.1)
	body.add_child(_heli_rotor)
	for k in 4:
		var blade := _mi(BoxMesh.new(), dark, _heli_rotor)
		(blade.mesh as BoxMesh).size = Vector3(0.28, 0.04, 5.2)
		blade.position = Vector3(0, 0, 2.6)
		var arm := Node3D.new()
		arm.rotation.y = k * PI / 2.0
		_heli_rotor.add_child(arm)
		blade.reparent(arm, false)
	_heli_tail = Node3D.new()
	_heli_tail.position = Vector3(0.18, 0.95, 6.75)
	body.add_child(_heli_tail)
	for k in 2:
		var tb := _mi(BoxMesh.new(), dark, _heli_tail)
		(tb.mesh as BoxMesh).size = Vector3(0.03, 1.3, 0.14)
		tb.rotation.x = k * PI / 2.0
	for k in 2:
		var lamp := _mi(SphereMesh.new(), _red if k == 0 else _blue, body)
		(lamp.mesh as SphereMesh).radius = 0.13
		(lamp.mesh as SphereMesh).height = 0.26
		lamp.position = Vector3(-0.6 if k == 0 else 0.6, -1.0, 0.6)
		_heli_lamps.append(lamp)
	_heli_light = SpotLight3D.new()
	_heli_light.spot_range = 80.0
	_heli_light.spot_angle = 13.0
	_heli_light.light_energy = 0.0
	_heli_light.shadow_enabled = false
	_heli_light.light_color = Color(1.0, 0.97, 0.88)
	_heli_light.position = Vector3(0, -1.2, -1.6)
	heli.add_child(_heli_light)
	_heli_snd = AudioStreamPlayer3D.new()
	_heli_snd.stream = _make_rotor()
	_heli_snd.unit_size = 40.0
	_heli_snd.max_db = 2.0
	_heli_snd.max_distance = 400.0
	heli.add_child(_heli_snd)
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


## the beat of the blades: a low thump about 18 times a second over a rush of air
func _make_rotor() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 2
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var seed := 12345
	for i in n:
		var t := float(i) / rate
		seed = (seed * 1103515245 + 12345) & 0x7fffffff
		var noise := float(seed) / 1073741823.5 - 1.0
		lp += (noise - lp) * 0.08
		var beat := fposmod(t * 18.0, 1.0)
		var env := exp(-beat * 9.0)
		var thump := sin(TAU * 62.0 * t) * env
		var s := thump * 0.75 + lp * (0.35 + 0.65 * env) * 1.4
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 24000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w


## from four stars a helicopter flies over the chase and keeps a light on the player; returns true while it sees them
func _heli_tick(dt: float, p: Vector3) -> bool:
	if heli == null:
		return false
	var want := stars >= 4
	if want and not heli_on:
		heli_on = true
		_heli_note = false
		var a := _rng.randf() * TAU
		var from := p + Vector3(cos(a), 0, sin(a)) * 260.0
		heli.global_position = Vector3(from.x, maxf(p.y, City.rise(from)) + HELI_HEIGHT + 12.0, from.z)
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
	if _roof_t <= 0.0:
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
	_heli_rotor.rotation.y += dt * 38.0
	_heli_tail.rotation.x += dt * 60.0
	var on := fmod(_blink, 0.7) < 0.1
	((_heli_lamps[0] as MeshInstance3D)).visible = on
	((_heli_lamps[1] as MeshInstance3D)).visible = fmod(_blink + 0.35, 0.7) < 0.1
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
			main.show_msg("Politsiya vertolyoti sizni kuzatyapti!", 3.0)
	var hidden: bool = main.interiors != null and main.interiors.has_method("inside_any") and main.interiors.inside_any(p)
	var sees := dh < HELI_SEES and not hidden
	# five stars: a marksman leans out of the door
	if sees and stars >= 5:
		_heli_fire -= dt
		if _heli_fire <= 0.0:
			_heli_fire = _rng.randf_range(1.6, 2.6)
			main._play("rifle", heli.global_position)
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
