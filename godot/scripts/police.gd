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
var _roof_y := -1000.0           ## the highest roof under and ahead of the helicopter, so it flies over the towers
var _blink := 0.0
var _hurt_t := 0.0
var _regen_t := 0.0
var cool_down := 0.0           ## after being busted or wasted: no new police for a moment


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	_siren = _make_siren()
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
		var sc := load("res://assets/people_sd/%s.glb" % n) as PackedScene
		if sc:
			_officer_scenes.append(sc)


## build the police cars and officers once while loading, so a chase never stops the game to make them
func prebuild() -> void:
	for i in POOL_CARS:
		var c := Car.create(CAR_ID, -1, Color(0.93, 0.94, 0.95))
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
		_park_cop([n, model, sk, model.transform])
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
	_car_pool.append({"car": c, "bar": u.bar, "siren": u.siren})


func _park_cop(entry: Array) -> void:
	var n: Node3D = entry[0]
	(entry[1] as Node3D).transform = entry[3]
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


# ---------------------------------------------------------------- crimes
func crime(level: int) -> void:
	if cool_down > 0.0:
		return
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


## decals on the doors and bonnet, a light bar on the roof
func _dress(c: Car) -> Array:
	var box := AABB()
	var first := true
	for mi in Car._meshes(c):
		var b: AABB = Car._rel_xform(mi, c) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var top := box.end.y
	var mid_y := box.position.y + box.size.y * 0.42
	for s in [-1.0, 1.0]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(c.length * 0.42, c.length * 0.42 / 2.2)
		q.mesh = qm
		q.material_override = _decal_mat
		q.position = Vector3(s * (c.half_width + 0.012), mid_y, -0.05)
		q.rotation.y = s * PI / 2.0
		c.add_child(q)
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
	var wp := target
	if dist > 28.0:
		wp = _waypoint(pos, target, c.global_transform.basis.z)
	var local := c.global_transform.affine_inverse() * wp
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 1.8, -1.0, 1.0)
	var speed := c.linear_velocity.length()
	var th := 1.0
	if absf(ang) > 0.6 and speed > 11.0:
		th = -0.6
	var close := 9.0 if main.car == null else 0.0
	if dist < close + 4.0:
		th = -1.0 if speed > 1.0 else 0.0
	elif dist < close + 18.0 and main.car == null:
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
	for i in (2 if stars >= 3 else 1):
		var at := c.global_transform * Vector3((c.half_width + 0.6) * (1 if i == 0 else -1), 0, 0.3)
		at.y = City.rise(at) + (City.ROAD_Y if not _on_pavement(at) else City.SIDEWALK_H)
		if _spawn_cop(at, false).is_empty():
			return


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
		"posted": posted, "y": at.y}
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
	var target: Vector3 = main.hero.global_position
	var to := target - n.global_position
	to.y = 0.0
	var dist := to.length()
	var on_foot: bool = main.car == null
	var want_range := 1.2 if stars <= 2 else 9.0
	var moving: bool = on_foot and dist > want_range and (not o.get("posted", false) or dist < 30.0)
	if moving:
		var v := to.normalized() * (4.4 if dist > 6.0 else 2.0)
		n.global_position += v * dt
		n.global_position.y = City.rise(n.global_position) + (City.SIDEWALK_H if _on_pavement(n.global_position) else City.ROAD_Y)
		if o.get("posted", false):
			o.posted = false
	if dist > 0.2:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), 1.0 - exp(-10.0 * dt))
	# body: the motion-capture clips, walking or running at the speed moved, standing still otherwise
	if sk and not o.has("loco") and Loco.load_data():
		o.loco = Loco.Player.new(sk, false)
	if o.has("loco"):
		(o.loco as Loco.Player).tick(dt, ((4.4 if dist > 6.0 else 2.0) if moving else 0.0), true)
	elif sk and Mocap.ready:
		var a := 538.0 if moving else 60.0
		var b := 578.0 if moving else 420.0
		if o.i < a or o.i >= b - 1.0:
			o.i = a
		o.i += dt * 30.0 * (2.4 if moving and dist > 6.0 else 1.0)
		var i0 := int(o.i)
		var fr: float = o.i - i0
		for bi in Mocap.nb:
			var bone := sk.find_bone(Mocap.bones[bi]) if not o.has("idx") else (o.idx as PackedInt32Array)[bi]
			if bone >= 0:
				sk.set_bone_pose_rotation(bone, Mocap.pose(i0, fr, bi))
		if not o.has("idx"):
			var idx := PackedInt32Array()
			for nm in Mocap.bones:
				idx.append(sk.find_bone(nm))
			o.idx = idx
	if not on_foot:
		if stars >= 3:
			_fire_at_car(o, sk, dt)
		return
	if stars <= 2:
		# arrest: hands on a player who is not running away
		if dist < 1.5 and main.hero.velocity.length() < 2.0:
			o.t += dt
			if o.t > 1.2:
				busted.emit()
		else:
			o.t = 0.0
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
	_blink += dt
	_hurt_t = maxf(_hurt_t - dt, 0.0)
	_regen_t -= dt
	if _regen_t <= 0.0 and health < 100.0:
		health = minf(health + dt * 4.0, 100.0)
	var p := _player_pos()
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
			_drive_unit(u, dt)
			if c.linear_velocity.length() < 2.0:
				u.slow = u.get("slow", 0.0) + dt
			else:
				u.slow = 0.0
			if not u.out and main.car == null and ((d < 22.0 and c.linear_velocity.length() < 3.0) or (d < 50.0 and u.slow > 2.0)):
				_officer_out(u)
		else:
			c.drive(dt, 0.0, 0.0, false)
		_lamps(u, d)
		var siren: AudioStreamPlayer3D = u.siren
		if stars == 0 and siren.playing:
			siren.stop()
		if (stars == 0 and d > 120.0) or d > 380.0:
			_park_car(u)
			units.remove_at(i)
	for i in range(officers.size() - 1, -1, -1):
		var o: Dictionary = officers[i]
		_tick_officer(o, dt)
		var od := (o.node as Node3D).global_position.distance_to(p)
		if od < 40.0 and not o.dead:
			seen = true
		if od > 160.0 or (o.dead and o.t > 40.0) or (stars == 0 and od > 50.0):
			o.parked = true
			_park_cop(o.entry)
			officers.remove_at(i)
	if stars > 0:
		if seen:
			_unseen = 0.0
		else:
			_unseen += dt
			if _unseen > 8.0 + stars * 4.0:
				stars -= 1
				_unseen = 0.0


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
		var cop_at := at + fwd * 3.2
		cop_at.y = y
		var o := _spawn_cop(cop_at, true)
		if not o.is_empty():
			bk.cops.append(o)
	blocks.append(bk)
	if main.has_method("show_msg"):
		main.show_msg("Oldinda politsiya yo'l to'sig'i!", 3.0)
	return true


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
		if hit.collider is RigidBody3D or hit.collider is CharacterBody3D:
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
		goal = Vector3(p.x + lead.x + 10.0, ground + HELI_HEIGHT, p.z + lead.z + 10.0)
	_roof_t -= dt
	if _roof_t <= 0.0:
		_roof_t = 0.3
		var ahead := Vector3(_heli_v.x, 0, _heli_v.z) * 0.8
		_roof_y = maxf(maxf(_top_y(hp), _top_y(hp + ahead)), _top_y(goal))
	goal.y = maxf(goal.y, _roof_y + 12.0)
	var to := goal - hp
	var desire := to.limit_length(HELI_SPEED) if to.length() > 8.0 else to * (HELI_SPEED / 8.0) * 0.6
	_heli_v = _heli_v.move_toward(desire, 9.0 * dt)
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
