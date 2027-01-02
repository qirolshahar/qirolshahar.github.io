class_name Arsenal
extends Node3D
## The hero's guns: a Glock and an AK-47 seated in the right palm, aimed with the right mouse button and fired with
## the left. While aiming the arms are posed by two-bone IK on top of the motion capture, the camera moves over the
## shoulder, and every shot is a ray from the screen centre with a muzzle flash, a tracer, sparks or blood, and a hole.

signal shot_fired(pos: Vector3)
signal ped_hit(p: Ped)

const NAMES := ["Qo'l", "Glock 17", "AK-47"]
const FILES := ["", "glock", "ak47"]
## grip point of each model (the palm sits here), the muzzle, where the left hand holds it
const GRIP := [Vector3.ZERO, Vector3(0, -0.072, -0.016), Vector3(0, -0.092, 0.002)]
const MUZZLE := [Vector3.ZERO, Vector3(0, -0.010, 0.137), Vector3(0, 0.008, 0.64)]
const SUPPORT := [Vector3.ZERO, Vector3(-0.035, -0.075, 0.0), Vector3(0, 0.0, 0.24)]
## the AK's butt (centre of the stock's end) and where the left palm holds it: under the handguard (model space)
const RIFLE_BUTT := Vector3(0, -0.045, -0.24)
const RIFLE_SUPPORT := Vector3(0, -0.045, 0.37)
const CLIP := [0, 17, 30]
const RATE := [0.0, 0.2, 0.1]          ## seconds between shots
const AUTO := [false, false, true]
const SPREAD := [0.0, 0.006, 0.012]
const RELOAD := [0.0, 1.3, 2.1]

var main: Node
var hero: Hero
var cam: Camera3D
var kind := 0
var aiming := false
var loaded := [0, 17, 30]
var spare := [0, 85, 150]
var _cool := 0.0
var _reload := 0.0
var _hold := 0.0                       ## keeps the arms up a moment after the last shot
var _blend := 0.0
var _guns: Array = [null, null, null]
var _socket: Node3D
var _palm := Transform3D()             ## gun frame in the hand bone's space
var _lpalm := Transform3D()            ## the left hand's frame (side, index-over-pinky, along the fingers) and palm point
var _skel: Skeleton3D
var own: QahramonQurol                 ## v152: the rebuilt hero's own way of holding them
var _b := {}
var _flash: MeshInstance3D
var _flash_light: OmniLight3D
var _flash_t := 0.0
var _tracers: Array = []
var _holes: Array = []
var _hole_i := 0
var _sparks: Array = []
var _spark_i := 0
var _blood: Array = []
var _blood_i := 0
var _rng := RandomNumberGenerator.new()
var recoil := 0.0                      ## camera kick, read by main
var _kick := 0.0                       ## v232: the hands' kick from the last shot (1 at the shot, back to 0 in ~0.15 s)
var _kick_side := 0.0                  ## and which way it twists the muzzle this time
var aim_dir := Vector3.FORWARD         ## where the crosshair looks, set by main from the orbit camera
var aim_from := Vector3.ZERO           ## and from where
var force_aim := false                 ## tests: aim / fire without the mouse
var force_fire := false


func setup(m: Node, h: Hero, c: Camera3D) -> void:
	main = m
	hero = h
	cam = c
	process_priority = 50                # after the hero's motion capture has posed the skeleton
	_rng.randomize()
	_skel = h.skel
	if _skel == null:
		return
	for n in ["RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand", "Spine1", "Spine2",
			"RightHandIndex1", "RightHandPinky1", "RightHandMiddle1", "LeftHandIndex1", "LeftHandPinky1",
			"LeftHandMiddle1", "Neck", "Head"]:
		_b[n] = _skel.find_bone(n)
	_seat()
	for k in [1, 2]:
		var sc := load("res://assets/weapons/%s.glb" % FILES[k]) as PackedScene
		if sc == null:
			continue
		var g := sc.instantiate() as Node3D
		g.position = -GRIP[k]
		for mi in Car._meshes(g):
			var gm := mi as MeshInstance3D
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for si in gm.mesh.get_surface_count():
				var sm := gm.mesh.surface_get_material(si)
				gm.set_surface_override_material(si, _gun_mat(String(sm.resource_name) if sm else "steel"))
		g.visible = false
		_socket.add_child(g)
		_guns[k] = g
	own = QahramonQurol.on(_skel)
	if own:
		own.seat(_socket, _guns)
	_effects()


## the player put on another model: seat the guns in the new right hand
func rebind(sk: Skeleton3D) -> void:
	if sk == null or _socket == null:
		return
	var old_socket := _socket
	_skel = sk
	for n in _b.keys():
		_b[n] = _skel.find_bone(n)
	_seat()
	for g in old_socket.get_children():
		old_socket.remove_child(g)
		_socket.add_child(g)
	old_socket.get_parent().queue_free()
	own = QahramonQurol.on(_skel)
	for k in [1, 2]:
		if _guns[k]:
			(_guns[k] as Node3D).transform = Transform3D(Basis(), -GRIP[k])
	if own:
		own.seat(_socket, _guns)


## the gun's frame in the palm, worked out from the finger bones so the barrel runs along the hand
func _seat() -> void:
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	_skel.add_child(att)
	var idx: int = _b.RightHandIndex1
	var pk: int = _b.RightHandPinky1
	var mid: int = _b.RightHandMiddle1
	var along := Vector3(1, 0, 0)
	var top := Vector3(0, 0, 1)
	var palm := Vector3.ZERO
	var u := 1.0 / maxf(_skel.global_transform.basis.get_scale().x, 0.000001)
	if mid >= 0:
		along = _skel.get_bone_rest(mid).origin.normalized()
	if idx >= 0 and pk >= 0:
		var pi_: Vector3 = _skel.get_bone_rest(idx).origin
		var pp: Vector3 = _skel.get_bone_rest(pk).origin
		top = pi_ - pp
		top = (top - along * top.dot(along)).normalized()
		var side0 := top.cross(along).normalized()
		palm = (pi_ + pp) * 0.5 - along * 0.022 * u + side0 * 0.03 * u
	else:
		palm = along * 0.072 * u
	var side := top.cross(along).normalized()
	_palm = Transform3D(Basis(side, top, along), palm)
	_lpalm = _hand_frame("Left")
	_socket = Node3D.new()
	_socket.transform = Transform3D(Basis(side, top, along).scaled(Vector3.ONE * u), palm)
	att.add_child(_socket)


## a hand's frame from its finger bones, in the hand bone's space: X across the palm, Y from the little finger
## towards the index, Z along the fingers; origin at the middle of the palm
func _hand_frame(side_name: String) -> Transform3D:
	var idx := _skel.find_bone(side_name + "HandIndex1")
	var pk := _skel.find_bone(side_name + "HandPinky1")
	var mid := _skel.find_bone(side_name + "HandMiddle1")
	if idx < 0 or pk < 0 or mid < 0:
		return Transform3D()
	var u := 1.0 / maxf(_skel.global_transform.basis.get_scale().x, 0.000001)
	var along := _skel.get_bone_rest(mid).origin.normalized()
	var pi_: Vector3 = _skel.get_bone_rest(idx).origin
	var pp: Vector3 = _skel.get_bone_rest(pk).origin
	var top := pi_ - pp
	top = (top - along * top.dot(along)).normalized()
	var side := top.cross(along).normalized()
	var palm := (pi_ + pp) * 0.5 - along * 0.022 * u
	return Transform3D(Basis(side, top, along), palm)


func _gun_mat(name: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	match name:
		"poly":
			m.albedo_color = Color(0.085, 0.09, 0.1)
			m.roughness = 0.62
			m.metallic = 0.1
		"wood":
			m.albedo_color = Color(0.36, 0.17, 0.07)
			m.roughness = 0.45
		"mag":
			m.albedo_color = Color(0.16, 0.14, 0.12)
			m.metallic = 0.6
			m.roughness = 0.42
		_:
			m.albedo_color = Color(0.11, 0.115, 0.125)
			m.metallic = 0.9
			m.roughness = 0.3
	return m


# ---------------------------------------------------------------- effects
func _unshaded(c: Color, add := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


func _effects() -> void:
	# muzzle flash: a star of three crossed quads with a soft round texture and a short-lived light
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 0.85 + 0.15 * a, 0.5 + 0.5 * a * a, a * a))
	var soft := ImageTexture.create_from_image(img)
	var fm := _unshaded(Color(1.0, 0.75, 0.35))
	fm.albedo_texture = soft
	var st := MeshKit.begin()
	for r in 3:
		var bs := Basis(Vector3.BACK, PI * r / 3.0)
		var a := bs * Vector3(0.12, 0, 0)
		MeshKit.quad(st, -a + Vector3(0, 0, 0.0), a, a + Vector3(0, 0, 0.32), -a + Vector3(0, 0, 0.32), bs * Vector3.UP, Color.WHITE)
	MeshKit.quad(st, Vector3(-0.09, -0.09, 0.02), Vector3(0.09, -0.09, 0.02), Vector3(0.09, 0.09, 0.02), Vector3(-0.09, 0.09, 0.02), Vector3.BACK, Color.WHITE)
	var am := ArrayMesh.new()
	st.generate_normals()
	# uv for the round texture
	var arrays := st.commit_to_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	for p in v:
		uv.append(Vector2(clampf(p.x / 0.24 + 0.5, 0, 1) if absf(p.z) < 0.03 else clampf(p.z / 0.32, 0, 1),
			clampf(p.y / 0.24 + 0.5, 0, 1) if absf(p.z) < 0.03 else 0.5 + (p.x + p.y) * 2.0))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_flash = MeshInstance3D.new()
	_flash.mesh = am
	_flash.material_override = fm
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.visible = false
	add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.7, 0.35)
	_flash_light.omni_range = 5.0
	_flash_light.light_energy = 2.5
	_flash_light.shadow_enabled = false
	_flash_light.visible = false            # off between shots: no extra light pass on everything near the hero
	add_child(_flash_light)
	# tracers
	var tm := _unshaded(Color(1.0, 0.85, 0.5, 0.9))
	for i in 4:
		var t := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.012, 1.0)
		t.mesh = bm
		t.material_override = tm
		t.visible = false
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		_tracers.append([t, 0.0])
	# bullet holes: a dark scorched disc
	var himg := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			var core := 1.0 if d < 0.3 else 0.0
			himg.set_pixel(x, y, Color(0.04 + 0.1 * (1.0 - core), 0.035 + 0.08 * (1.0 - core), 0.03 + 0.07 * (1.0 - core), clampf(core + a * a * 1.6, 0, 1)))
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = ImageTexture.create_from_image(himg)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.roughness = 0.9
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	for i in 48:
		var h := MeshInstance3D.new()
		h.mesh = qm
		h.material_override = hm
		h.visible = false
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(h)
		_holes.append(h)
	# sparks and dust, and blood
	for i in 6:
		_sparks.append(_burst(Color(1.0, 0.75, 0.35), Color(0.55, 0.5, 0.45), 14, 4.0))
		_blood.append(_burst(Color(0.45, 0.02, 0.02), Color(0.3, 0.0, 0.0), 18, 2.2))


## while the game loads: show every shot effect and both guns once in front of the camera, so their shaders are
## built then and not on the first shot
func warm(on: bool, at: Transform3D) -> void:
	var fwd := -at.basis.z
	var right := at.basis.x
	var base := at.origin + fwd * 3.0
	for k in [1, 2]:
		if _guns[k]:
			(_guns[k] as Node3D).visible = on or k == kind
	_flash.visible = on
	_flash_light.visible = on
	if on:
		_flash.global_transform = Transform3D(at.basis, base - right * 0.8)
		_flash_light.global_position = base
	var t: MeshInstance3D = _tracers[0][0]
	t.visible = on
	if on:
		t.global_transform = Transform3D(at.basis, base + right * 0.5)
		t.scale = Vector3(1, 1, 1.5)
	var h: MeshInstance3D = _holes[_holes.size() - 1]
	h.visible = on
	if on:
		h.global_transform = Transform3D(at.basis, base + right * 0.2)
		(_sparks[0] as CPUParticles3D).global_transform = Transform3D(at.basis, base + right * 0.3)
		(_sparks[0] as CPUParticles3D).restart()
		(_blood[0] as CPUParticles3D).global_transform = Transform3D(at.basis, base - right * 0.3)
		(_blood[0] as CPUParticles3D).restart()


func _burst(c1: Color, c2: Color, n: int, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3(0, 0, 1)
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var m := SphereMesh.new()
	m.radius = 0.012
	m.height = 0.024
	m.radial_segments = 4
	m.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, c2)
	p.color_ramp = g
	add_child(p)
	return p


# ---------------------------------------------------------------- input and state
func select(k: int) -> void:
	if k == kind:
		return
	kind = k
	_reload = 0.0
	for i in _guns.size():
		if _guns[i]:
			(_guns[i] as Node3D).visible = i == kind and not stowed


## guns out of sight (getting into or sitting in a car) or back in the hand
var stowed := false

func stow(on: bool) -> void:
	stowed = on
	for i in _guns.size():
		if _guns[i]:
			(_guns[i] as Node3D).visible = i == kind and not on


func cycle(d: int) -> void:
	select(posmod(kind + d, 3))


func reload() -> void:
	if kind == 0 or _reload > 0.0 or loaded[kind] >= CLIP[kind] or spare[kind] <= 0:
		return
	_reload = RELOAD[kind]


func ammo_text() -> String:
	if kind == 0:
		return ""
	if _reload > 0.0:
		return "%s   qayta o'qlanmoqda..." % NAMES[kind]
	return "%s   %d / %d" % [NAMES[kind], loaded[kind], spare[kind]]


## main calls this each frame while the hero is on foot
func tick(dt: float, enabled: bool) -> void:
	_cool -= dt
	_hold -= dt
	_tick_effects(dt)
	_kick = move_toward(_kick, 0.0, dt * (9.0 if kind == 2 else 6.5))
	if _reload > 0.0:
		_reload -= dt
		if _reload <= 0.0:
			var take: int = mini(CLIP[kind] - loaded[kind], spare[kind])
			loaded[kind] += take
			spare[kind] -= take
	if not enabled or kind == 0:
		aiming = false
		_blend = move_toward(_blend, 0.0, dt * 6.0)
		return
	var mouse: bool = main.mouse_plays()          # a phone's touches come as a left button too: there the touch buttons fire
	aiming = (mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)) or _hold > 0.0 or force_aim
	var fire := (mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or force_fire
	if fire:
		_hold = 1.2
		aiming = true
	_blend = move_toward(_blend, 1.0 if aiming else 0.0, dt * 7.0)
	if fire and _cool <= 0.0 and _reload <= 0.0 and _blend > 0.6:
		if loaded[kind] <= 0:
			reload()
		else:
			_shoot()
			_cool = RATE[kind] if AUTO[kind] else maxf(RATE[kind], 0.0)
			if not AUTO[kind]:
				_cool = 9.0           # semi-automatic: wait for the button to come up
	if not fire and not AUTO[kind] and _cool > 1.0:
		_cool = 0.0
	recoil = move_toward(recoil, 0.0, dt * 0.5)


func _muzzle_world() -> Transform3D:
	var g: Node3D = _guns[kind]
	if g == null:
		return hero.global_transform
	return g.global_transform.translated_local(MUZZLE[kind])


func _shoot() -> void:
	loaded[kind] -= 1
	var from := aim_from
	var fwd := aim_dir
	var spread: float = SPREAD[kind] * (1.0 + hero.velocity.length() * 0.6)
	var sx := fwd.cross(Vector3.UP).normalized()
	var sy := sx.cross(fwd)
	fwd = (fwd + sx * _rng.randfn(0.0, spread) + sy * _rng.randfn(0.0, spread)).normalized()
	# start past the hero so the ray does not hit him from the over-the-shoulder camera
	var start := from + fwd * (from.distance_to(hero.global_position + Vector3(0, 1.4, 0)) + 0.3)
	var to := start + fwd * 300.0
	var q := PhysicsRayQueryParameters3D.create(start, to)
	q.exclude = [hero.get_rid()] + (main.online.bodies() if main.online else [])      # (friends are met by their capsules below)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	var nrm := Vector3.UP
	var dist := 300.0
	if hit:
		end = hit.position
		nrm = hit.normal
		dist = start.distance_to(end)
	# people are not physics bodies: test the ray against each one's body as a capsule
	var best: Ped = null
	var best_t := dist
	for p in main.shootable_peds():
		var pd: Ped = p
		if not pd.visible or pd.state == "dead":
			continue
		var t := _ray_capsule(start, fwd, pd.global_position + Vector3(0, 0.25, 0), pd.global_position + Vector3(0, 1.55, 0), 0.3)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = pd
	# officers too
	var off: Dictionary = main.police.shoot_officer(start, fwd, best_t)
	var hit_officer := not off.is_empty()
	if hit_officer:
		best = null
		best_t = off.hit_t
	var inside_hit: Npc = main.interiors.shoot(start, fwd, best_t)
	if inside_hit:
		best = null
		hit_officer = true
		best_t = inside_hit.get_meta("hit_t")
		main.police.crime(2)
	# friends: their own game takes what it costs them
	var fr: Dictionary = main.online.shoot(start, fwd, best_t) if main.online else {}
	if not fr.is_empty():
		best = null
		hit_officer = true
		best_t = fr.t
		main.online.hit(fr.who, kind)
	var mz := _muzzle_world()
	_flash.global_transform = mz
	_flash.rotate_object_local(Vector3.BACK, _rng.randf() * TAU)
	_flash.scale = Vector3.ONE * (1.0 if kind == 2 else 0.7)
	_flash.visible = true
	_flash_light.global_position = mz.origin
	_flash_light.visible = true
	_flash_t = 0.05
	if best or hit_officer:
		end = start + fwd * best_t
		var e: CPUParticles3D = _blood[_blood_i]
		_blood_i = (_blood_i + 1) % _blood.size()
		e.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP).rotated(Vector3.UP, PI), end)
		e.restart()
		if best:
			best.shot(fwd)
			ped_hit.emit(best)
	elif hit:
		var e: CPUParticles3D = _sparks[_spark_i]
		_spark_i = (_spark_i + 1) % _sparks.size()
		var up := Vector3.UP if absf(nrm.y) < 0.95 else Vector3.RIGHT
		e.global_transform = Transform3D(Basis.looking_at(-nrm, up), end + nrm * 0.02)
		e.restart()
		var col: Object = hit.collider
		if col is RigidBody3D:
			(col as RigidBody3D).apply_impulse(fwd * (60.0 if kind == 2 else 35.0), end - (col as RigidBody3D).global_position)
		if col is StaticBody3D or col is CSGShape3D:
			var h: MeshInstance3D = _holes[_hole_i]
			_hole_i = (_hole_i + 1) % _holes.size()
			h.global_transform = Transform3D(Basis.looking_at(-nrm, up), end + nrm * 0.012)
			h.rotate_object_local(Vector3.BACK, _rng.randf() * TAU)
			h.visible = true
	_tracer(mz.origin, end)
	if main.online:
		main.online.shot(kind, end)
	recoil = minf(recoil + (0.035 if kind == 2 else 0.05), 0.12)
	_kick = 1.0
	_kick_side = _rng.randf_range(-1.0, 1.0)
	main._play("rifle" if kind == 2 else "pistol", mz.origin)
	shot_fired.emit(hero.global_position)


## a friend's shot, as it is seen and heard from here
func shot_of(k: int, from: Vector3, to: Vector3) -> void:
	if from.distance_to(to) > 0.5:
		_tracer(from, to)
	main._play("rifle" if k == 2 else "pistol", from)


func _tracer(a: Vector3, b: Vector3) -> void:
	if _rng.randf() > (0.6 if kind == 2 else 0.35):
		return
	for t in _tracers:
		if t[1] <= 0.0:
			var m: MeshInstance3D = t[0]
			var mid := a.lerp(b, 0.5)
			var len := a.distance_to(b)
			m.global_transform = Transform3D(Basis.looking_at(b - a, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT), mid)
			m.scale = Vector3(1, 1, len)
			m.visible = true
			t[1] = 0.05
			return


func _tick_effects(dt: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash_t <= 0.0:
			_flash.visible = false
			_flash_light.visible = false
	for t in _tracers:
		if t[1] > 0.0:
			t[1] -= dt
			if t[1] <= 0.0:
				(t[0] as MeshInstance3D).visible = false


## distance along the ray (o, unit d) to a capsule a-b of radius r, or -1
static func _ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ab := b - a
	var w0 := o - a
	var bb := d.dot(ab)
	var cc := ab.dot(ab)
	var dd := d.dot(w0)
	var ee := ab.dot(w0)
	var denom := cc - bb * bb
	var s := clampf((ee - bb * dd) / denom, 0.0, 1.0) if denom > 0.000001 else 0.0
	var t := maxf(s * bb - dd, 0.0)
	# with t fixed, the nearest point of the segment again
	s = clampf((w0 + d * t).dot(ab) / cc, 0.0, 1.0)
	var pc := a + ab * s
	var oc := o - pc
	var bq := oc.dot(d)
	var c := oc.dot(oc) - r * r
	var disc := bq * bq - c
	if disc < 0.0:
		return -1.0
	var th := -bq - sqrt(disc)
	return th if th >= 0.0 else -1.0


# ---------------------------------------------------------------- aiming pose
func _process(_dt: float) -> void:
	if _skel == null or kind == 0 or not hero.visible or stowed:
		if hero:
			hero.two_hands = false
		return
	var g: Node3D = _guns[kind]
	if g == null:
		return
	if own:
		own.pose(self, _dt)
		hero.two_hands = own.two_hands
		return
	# lowered: the gun hangs in the hand as the capture swings it, the fingers round the grip and the index
	# straight along the frame, off the trigger; raised: aim with both hands
	_curl("Right", 1.0, 1.0 - _blend, false)
	if _blend <= 0.01:
		return
	var sk_inv := _skel.global_transform.affine_inverse()
	# where the crosshair is: a point far ahead, so the gun converges on what the camera looks at
	var focus := aim_from + aim_dir * 40.0
	var F := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var R := F.cross(Vector3.UP)
	var w := _blend
	var up_s := (sk_inv.basis * Vector3.UP).normalized()
	var aim_pitch := asin(clampf(aim_dir.y, -0.99, 0.99))
	if kind == 2:
		# rifle stance: the chest turns so the left shoulder comes forward, and bends with the aim (down or up),
		# so the stock stays in the shoulder whichever way it points
		if _b.Spine2 >= 0:
			var g2 := _skel.get_bone_global_pose(_b.Spine2).basis.orthonormalized()
			_set_global_rot(_b.Spine2, Basis(up_s, -0.45) * g2, w)
		var r_s := (sk_inv.basis * R).normalized()
		for bn in ["Spine1", "Spine2"]:
			if _b[bn] >= 0:
				var gb := _skel.get_bone_global_pose(_b[bn]).basis.orthonormalized()
				_set_global_rot(_b[bn], Basis(r_s, aim_pitch * 0.3) * gb, w)
	var sh_r := _skel.global_transform * _skel.get_bone_global_pose(_b.RightArm).origin
	var sh_l := _skel.global_transform * _skel.get_bone_global_pose(_b.LeftArm).origin
	var chest := (sh_r + sh_l) * 0.5
	var grip: Vector3
	var dir: Vector3
	var gun_basis: Basis
	if kind == 1:
		grip = chest + F * 0.5 - Vector3.UP * 0.05 - R * 0.02
		dir = (focus - grip).normalized()
		gun_basis = Basis.looking_at(-dir, Vector3.UP)    # +Z along the barrel, +Y up
	else:
		# the butt in the pocket of the right shoulder, a little in towards the chest; the gun from there to the target
		var inward := (sh_l - sh_r).normalized()
		var pocket := sh_r + inward * 0.06 + Vector3.UP * 0.03 + F * 0.04
		dir = (focus - pocket).normalized()
		gun_basis = Basis.looking_at(-dir, Vector3.UP)
		grip = pocket - gun_basis * (RIFLE_BUTT - GRIP[2])
	# the shot's kick: the gun jumps back along the barrel and the muzzle flips up (a pistol much more than the
	# rifle in the shoulder), with a little sideways twist; the arms take it and come back
	if _kick > 0.0:
		var k := _kick * _kick * (3.0 - 2.0 * _kick)
		var back: float = (0.035 if kind == 1 else 0.022) * k
		var flip: float = (0.20 if kind == 1 else 0.06) * k
		grip -= dir * back
		gun_basis = Basis(gun_basis.x, -flip) * Basis(Vector3.UP, 0.04 * _kick_side * k) * gun_basis
		if kind == 2 and _b.Spine2 >= 0:
			# the rifle pushes the shoulder back: the chest gives a little
			var g3 := _skel.get_bone_global_pose(_b.Spine2).basis.orthonormalized()
			_set_global_rot(_b.Spine2, Basis((sk_inv.basis * R).normalized(), -0.05 * k) * g3, w)
	# what the hand must be for the gun to sit like that
	var gun_world := Transform3D(gun_basis, grip)
	var hand_world := gun_world * Transform3D(_palm.basis.orthonormalized(), Vector3.ZERO).affine_inverse()
	var palm_off := hand_world.basis * (_palm.origin * _skel.global_transform.basis.get_scale().x)
	hand_world.origin = grip - palm_off
	_two_bone(_b.RightArm, _b.RightForeArm, _b.RightHand, hand_world.origin, sh_r - Vector3.UP * 0.6 + R * 0.4 - F * 0.1, w)
	_set_global_rot(_b.RightHand, (sk_inv.basis * hand_world.basis).orthonormalized(), w)
	_curl("Right", 1.0, w, true)
	_curl("Left", -1.0, w, false)       # mirrored: the same turn would bend the left fingers backwards
	if kind == 1:
		# support hand: the left palm on the left of the grip, its fingers wrapped over the right hand's fingers in
		# front of the grip (pointing across, to the right), the thumb forward along the frame
		var gl := -gun_basis.x                      # the gun's right side
		var along_p := (gl * 0.85 - gun_basis.y * 0.35 + gun_basis.z * 0.1).normalized()
		var top_p := gun_basis.y - along_p * gun_basis.y.dot(along_p)
		top_p = top_p.normalized()
		var lfp := _lpalm.basis.orthonormalized()
		var want_p := Basis(top_p.cross(along_p).normalized(), top_p, along_p)
		var lhb := (want_p * lfp.inverse()).orthonormalized()
		var lpo := lhb * (_lpalm.origin * _skel.global_transform.basis.get_scale().x)
		var sup := grip + gun_basis.x * 0.03 + gun_basis.z * 0.012 - gun_basis.y * 0.035
		_two_bone(_b.LeftArm, _b.LeftForeArm, _b.LeftHand, sup - lpo, sh_l - Vector3.UP * 0.6 - R * 0.45 - F * 0.1, w)
		_set_global_rot(_b.LeftHand, (sk_inv.basis * lhb).orthonormalized(), w)
		return
	# rifle: the left hand under the handguard, fingers wrapped up round its right side, the elbow down
	var palm_t := gun_world * (RIFLE_SUPPORT - GRIP[2]) + gun_basis.y * 0.018
	var along_t := (-gun_basis.x * 0.85 + gun_basis.y * 0.15 + gun_basis.z * 0.1).normalized()
	var top_t := gun_basis.z - along_t * gun_basis.z.dot(along_t)
	top_t = top_t.normalized()
	var lf := _lpalm.basis.orthonormalized()
	var want := Basis(top_t.cross(along_t).normalized(), top_t, along_t)
	var lhand_basis := (want * lf.inverse()).orthonormalized()
	var lpalm_off := lhand_basis * (_lpalm.origin * _skel.global_transform.basis.get_scale().x)
	_two_bone(_b.LeftArm, _b.LeftForeArm, _b.LeftHand, palm_t - lpalm_off, sh_l - Vector3.UP * 0.7 - R * 0.2 + F * 0.1, w)
	_set_global_rot(_b.LeftHand, (sk_inv.basis * lhand_basis).orthonormalized(), w)
	# the head turns back from the chest's twist to look down the gun, cheek on the stock
	var r_s2 := (sk_inv.basis * R).normalized()
	var f_s := (sk_inv.basis * F).normalized()
	for hb in [["Neck", 0.4], ["Head", 0.6]]:
		var bi: int = _b[hb[0]]
		if bi < 0:
			continue
		var keep := _shoulders_now()
		var gh := _skel.get_bone_global_pose(bi).basis.orthonormalized()
		var rot := Basis(up_s, 0.45 * float(hb[1])) * Basis(r_s2, (aim_pitch * 0.4 - 0.3) * float(hb[1])) * Basis(f_s, 0.3 * float(hb[1]))
		_set_global_rot(bi, rot * gh, w)
		_shoulders_back(keep)


## in this skeleton the collarbones hang from the neck: turning the neck would swing the arms (and the gun) with it,
## so their global rotation is noted before and put back after
func _shoulders_now() -> Array:
	var out := []
	for n in ["LeftShoulder", "RightShoulder"]:
		var bi := _skel.find_bone(n)
		if bi >= 0:
			out.append([bi, _skel.get_bone_global_pose(bi).basis.orthonormalized()])
	return out


func _shoulders_back(keep: Array) -> void:
	for e in keep:
		_set_global_rot(e[0], e[1], 1.0)


## close the fingers round the grip: each joint turns about the knuckle line (index to little finger). The right
## index either lies straight along the frame (off the trigger) or rests on the trigger, squeezing it at a shot.
func _curl(side: String, sgn: float, w: float, trigger := false) -> void:
	if w <= 0.001:
		return
	var hand := _skel.find_bone(side + "Hand")
	var idx := _skel.find_bone(side + "HandIndex1")
	var pk := _skel.find_bone(side + "HandPinky1")
	if hand < 0 or idx < 0 or pk < 0:
		return
	var top := (_skel.get_bone_global_pose(idx).origin - _skel.get_bone_global_pose(pk).origin).normalized()
	for f in ["Index", "Middle", "Ring", "Pinky"]:
		for j in 3:
			var b := _skel.find_bone(side + "Hand" + f + str(j + 1))
			if b < 0:
				continue
			var ang: float = [1.05, 1.35, 0.8][j]
			if side == "Right" and f == "Index":
				if trigger:
					ang = [0.55, 1.05 + 0.25 * _kick, 0.45][j]
				else:
					ang = [0.15, 0.1, 0.05][j]
			var gb := _skel.get_bone_global_pose(b).basis.orthonormalized()
			_set_global_rot(b, Basis(top, ang * sgn) * gb, w)
	# the thumb wraps round the other side of the grip
	var th := _skel.find_bone(side + "HandThumb2")
	var th1 := _skel.find_bone(side + "HandThumb1")
	if th >= 0 and th1 >= 0:
		var along := (_skel.get_bone_global_pose(th).origin - _skel.get_bone_global_pose(th1).origin).normalized()
		var ax := along.cross(top).normalized()
		for e in [[th1, 0.2], [th, 0.3]]:
			var gb2 := _skel.get_bone_global_pose(e[0]).basis.orthonormalized()
			_set_global_rot(e[0], Basis(ax, -float(e[1]) * sgn) * gb2, w)


func _set_global_rot(bone: int, gb: Basis, w: float) -> void:
	var parent := _skel.get_bone_parent(bone)
	var pg := _skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := Quaternion((pg.inverse() * gb).orthonormalized())
	var cur := _skel.get_bone_pose_rotation(bone)
	_skel.set_bone_pose_rotation(bone, cur.slerp(local, w))


## two-bone IK in skeleton space; target and pole are world points
func _two_bone(a: int, b: int, c: int, target_w: Vector3, pole_w: Vector3, w: float) -> void:
	var inv := _skel.global_transform.affine_inverse()
	var T := inv * target_w
	var P := inv * pole_w
	var A := _skel.get_bone_global_pose(a).origin
	var B := _skel.get_bone_global_pose(b).origin
	var C := _skel.get_bone_global_pose(c).origin
	var lab := A.distance_to(B)
	var lbc := B.distance_to(C)
	var at := T - A
	var lat := clampf(at.length(), absf(lab - lbc) + 0.01, (lab + lbc) * 0.999)
	var ad := at.normalized()
	var cos_a := clampf((lab * lab + lat * lat - lbc * lbc) / (2.0 * lab * lat), -1.0, 1.0)
	var perp := (P - A) - ad * (P - A).dot(ad)
	if perp.length() < 0.001:
		perp = Vector3.DOWN
	perp = perp.normalized()
	var E := A + (ad * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * lab
	var Tc := A + ad * lat
	# upper bone: turn (B - A) onto (E - A)
	var ga := _skel.get_bone_global_pose(a).basis.orthonormalized()
	var q1 := Quaternion((B - A).normalized(), (E - A).normalized())
	_set_global_rot(a, Basis(q1) * ga, w)
	# lower bone: with the upper one placed, turn (C - B) onto (T - E)
	var B2 := _skel.get_bone_global_pose(b).origin
	var C2 := _skel.get_bone_global_pose(c).origin
	var gb := _skel.get_bone_global_pose(b).basis.orthonormalized()
	var q2 := Quaternion((C2 - B2).normalized(), (Tc - B2).normalized())
	_set_global_rot(b, Basis(q2) * gb, w)
