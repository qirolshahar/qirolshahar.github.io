class_name Ped
extends Node3D
## A pedestrian: walks round a block on the pavement and now and then crosses at a corner on the zebra when the
## cars on that road have red. The walk is a seamless 1.3 s stretch of the real motion capture (frames 538-578,
## a steady straight walk at 0.92 m/s); standing uses the idle capture. Loops are joined by inertialization.

const INSET := 3.4
const WALK_A := 538
const WALK_B := 578
const IDLE_A := 60
const IDLE_B := 420
const WALK_SPEED := 0.92

var model: Node3D
var skel: Skeleton3D
var bx := 0
var bz := 0
var p := 0.0
var dir := 1
var speed := 1.1
var state := "walk"      ## walk, wait, cross, knocked, flee, dead
var yaw := 0.0
var vel := Vector3.ZERO
var _cross_to := Vector3.ZERO
var _cross_axis := 0
var _next := [0, 0, 0]   ## bx, bz, corner after crossing
var _wait := 0.0
var _knock_t := 0.0
var _idx := PackedInt32Array()
var _hips := -1
var _k := 1.0
var _i := 538.0
var _range := Vector2i(WALK_A, WALK_B)
var _off: Array = []
var _last: Array = []
var _anim_skip := 0
var _model_y := 0.0
var _flee_t := 0.0


static func side_len() -> float:
	return City.PITCH - 2.0 * City.RH - 2.0 * INSET


static func ring_pos(bx_: int, bz_: int, pp: float) -> Vector3:
	var L := side_len()
	var x0 := City.gl(bx_) + City.RH + INSET
	var z0 := City.gl(bz_) + City.RH + INSET
	var x1 := x0 + L
	var z1 := z0 + L
	var q := fposmod(pp, 4.0 * L)
	var side := int(q / L)
	var f := q - side * L
	match side:
		0: return Vector3(x0 + f, City.SIDEWALK_H, z0)
		1: return Vector3(x1, City.SIDEWALK_H, z0 + f)
		2: return Vector3(x1 - f, City.SIDEWALK_H, z1)
		_: return Vector3(x0, City.SIDEWALK_H, z1 - f)


func setup(scene: PackedScene) -> void:
	model = scene.instantiate() as Node3D
	add_child(model)
	skel = Hero._find_skel(model)
	if skel:
		Hero.fit_rig(model, skel, self)
		for name in Mocap.bones:
			_idx.append(skel.find_bone(name))
			_off.append(Quaternion.IDENTITY)
			_last.append(Quaternion.IDENTITY)
		_hips = skel.find_bone("Hips")
		if _hips >= 0:
			var hp := skel.get_bone_parent(_hips)
			if hp >= 0 and skel.get_bone_name(hp) == "Bip01" and skel.get_bone_rest(hp).origin.y > 10.0:
				_k = skel.get_bone_rest(hp).origin.y / 89.518
	_model_y = model.position.y
	for mi in Car._meshes(model):
		(mi as GeometryInstance3D).visibility_range_end = 120.0
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	speed = randf_range(1.0, 1.25)
	_i = WALK_A + randf() * (WALK_B - WALK_A)


func place(bx_: int, bz_: int, pp: float, d: int) -> void:
	bx = bx_
	bz = bz_
	p = pp
	dir = d
	state = "walk"
	vel = Vector3.ZERO
	_knock_t = 0.0
	position = ring_pos(bx, bz, p)
	model.rotation = Vector3.ZERO
	model.position.y = _model_y
	visible = true
	reset_physics_interpolation()


## allowed(axis): may a walker cross along that axis now (0 = along x, 1 = along z)
func tick(dt: float, allowed: Callable, near_cam: bool) -> bool:
	match state:
		"knocked", "dead":
			_knock_t += dt
			if vel != Vector3.ZERO:
				vel.y -= 18.0 * dt
				position += vel * dt
				var ground := City.SIDEWALK_H if _on_pavement() else City.ROAD_Y
				if position.y <= ground and vel.y < 0.0:
					position.y = ground
					vel = Vector3.ZERO
			model.rotation.x = lerpf(model.rotation.x, -PI / 2.0, 1.0 - exp(-7.0 * dt))
			model.position.y = lerpf(model.position.y, 0.15, 1.0 - exp(-7.0 * dt))
			return _knock_t < (45.0 if state == "dead" else 12.0)
		"flee":
			_flee_t -= dt
			p += dir * speed * 3.2 * dt
			var pos2 := ring_pos(bx, bz, p)
			vel = (pos2 - position) / maxf(dt, 0.0001)
			position = pos2
			if _flee_t <= 0.0:
				state = "walk"
		"walk":
			var L := side_len()
			var before: float = floorf(p / L)
			p += dir * speed * dt
			var after: float = floorf(p / L)
			if before != after and randf() < 0.4:
				var corner := posmod(int(after if dir > 0 else before), 4)
				_choose_crossing(corner)
			var pos := ring_pos(bx, bz, p)
			vel = (pos - position) / maxf(dt, 0.0001)
			position = pos
		"wait":
			vel = Vector3.ZERO
			_wait += dt
			if allowed.call(_cross_axis):
				state = "cross"
			elif _wait > 40.0:
				state = "walk"
		"cross":
			var to := _cross_to - position
			to.y = 0.0
			var step := speed * 1.3 * dt
			if to.length() <= step:
				bx = _next[0]
				bz = _next[1]
				p = _next[2] * side_len()
				dir = 1 if randf() < 0.5 else -1
				position = ring_pos(bx, bz, p)
				reset_physics_interpolation()
				state = "walk"
			else:
				vel = to.normalized() * speed * 1.3
				position += vel * dt
				position.y = City.SIDEWALK_H if _on_pavement() else City.ROAD_Y
	if vel.length() > 0.2:
		yaw = lerp_angle(yaw, atan2(vel.x, vel.z), 1.0 - exp(-8.0 * dt))
	model.rotation.y = yaw
	if near_cam or _anim_skip <= 0:
		var walking := vel.length() > 0.2
		_animate(dt if near_cam else dt * 3.0, walking)
		_anim_skip = 2
	else:
		_anim_skip -= 1
	return true


func _on_pavement() -> bool:
	var u := fposmod(position.x - City.ORG, City.PITCH)
	var v := fposmod(position.z - City.ORG, City.PITCH)
	return u > City.RH and u < City.PITCH - City.RH and v > City.RH and v < City.PITCH - City.RH


## corner: 0 = (x0,z0), 1 = (x1,z0), 2 = (x1,z1), 3 = (x0,z1); each has two roads to cross
func _choose_crossing(corner: int) -> void:
	var table := {0: [[0, -1, 3], [-1, 0, 1]], 1: [[0, -1, 2], [1, 0, 0]], 2: [[0, 1, 1], [1, 0, 3]], 3: [[0, 1, 0], [-1, 0, 2]]}
	var opts: Array = table[corner]
	var o: Array = opts[randi() % 2]
	var nbx: int = bx + o[0]
	var nbz: int = bz + o[1]
	if nbx < 0 or nbz < 0 or nbx >= City.NB or nbz >= City.NB:
		return
	p = corner * side_len()
	position = ring_pos(bx, bz, p)
	reset_physics_interpolation()
	_cross_to = ring_pos(nbx, nbz, float(o[2]) * side_len())
	_cross_axis = 1 if o[1] != 0 else 0
	_next = [nbx, nbz, o[2]]
	_wait = 0.0
	state = "wait"


## shot: falls where it stands and stays down
func shot(from_dir: Vector3) -> void:
	if state == "dead":
		return
	state = "dead"
	_knock_t = 0.0
	vel = from_dir * 1.5 + Vector3(0, 1.5, 0)
	position.y += 0.02


## run away from a danger at pos, the way round the block that leads away from it
func flee(pos: Vector3) -> void:
	if state == "dead" or state == "knocked":
		return
	if state != "flee":
		var ahead := ring_pos(bx, bz, p + dir * 2.0) - position
		if ahead.dot(position - pos) < 0.0:
			dir = -dir
		if state == "cross" or state == "wait":
			# just get off the road the quickest way: back to the walk round the block
			position = ring_pos(bx, bz, p)
			reset_physics_interpolation()
	state = "flee"
	_flee_t = randf_range(7.0, 11.0)


func knock(v: Vector3) -> void:
	if state == "knocked" or state == "dead":
		return
	state = "knocked"
	_knock_t = 0.0
	vel = v * 0.8 + Vector3(0, 4.0, 0)
	position.y += 0.05


func _animate(dt: float, walking: bool) -> void:
	if skel == null or not Mocap.ready or state == "knocked" or state == "dead":
		return
	var want := Vector2i(WALK_A, WALK_B) if walking else Vector2i(IDLE_A, IDLE_B)
	var rate := (speed / WALK_SPEED if walking else 1.0) * (2.1 if state == "flee" else 1.0)
	if want != _range:
		_range = want
		_jump(float(want.x) + randf() * 10.0)
	_i += dt * 30.0 * rate
	if _i >= float(_range.y) - 1.0:
		_jump(_i - float(_range.y - _range.x))
	var i0 := int(_i)
	var fr := _i - float(i0)
	var decay := 1.0 - exp(-dt * 6.9)
	for b in Mocap.nb:
		_off[b] = (_off[b] as Quaternion).slerp(Quaternion.IDENTITY, decay)
		_last[b] = ((_off[b] as Quaternion) * Mocap.pose(i0, fr, b)).normalized()
		var bi := _idx[b]
		if bi >= 0:
			skel.set_bone_pose_rotation(bi, _last[b])
	if _hips >= 0:
		var j0 := mini(i0 + 1, Mocap.n - 1)
		var hp := Vector3(Mocap.HP[i0 * 3], Mocap.HP[i0 * 3 + 1], Mocap.HP[i0 * 3 + 2]).lerp(
			Vector3(Mocap.HP[j0 * 3], Mocap.HP[j0 * 3 + 1], Mocap.HP[j0 * 3 + 2]), fr)
		skel.set_bone_pose_position(_hips, hp * _k)


## move to another frame; the pose difference fades out instead of popping
func _jump(to: float) -> void:
	var i0 := int(to)
	for b in Mocap.nb:
		_off[b] = (_last[b] as Quaternion) * Mocap.pose(i0, 0.0, b).inverse()
	_i = to
