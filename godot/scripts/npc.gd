class_name Npc
extends Node3D
## A person inside a building: stands at a post (a teller, a cashier, a guard) or walks a loop of points and pauses
## at each (a customer). Animated from the same motion capture as the street walkers. Hands go up when a gun is
## pointed at them.

const WALK_A := 538
const WALK_B := 578
const IDLE_A := 60
const IDLE_B := 420

var model: Node3D
var skel: Skeleton3D
var points: Array = []        ## world points of the loop (empty: stays at its post)
var post_yaw := 0.0
var _pace := 0.0
var speed := 1.0
var scared := 0.0             ## > 0: hands up
var dead := false
var _target := 0
var _pause := 0.0
var _i := 60.0
var _idx := PackedInt32Array()
var _arms := PackedInt32Array()
var _yaw := 0.0
var _model_y := 0.0
var _fall := 0.0
var _loco: Loco.Player = null


func setup(scene: PackedScene, yaw: float) -> void:
	model = scene.instantiate() as Node3D
	add_child(model)
	skel = Hero._find_skel(model)
	if skel:
		Hero.fit_rig(model, skel, self)
		for n in Mocap.bones:
			_idx.append(skel.find_bone(n))
		for n in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			_arms.append(skel.find_bone(n))
	_model_y = model.position.y
	for mi in Car._meshes(model):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as GeometryInstance3D).visibility_range_end = 70.0
	post_yaw = yaw
	_yaw = yaw
	_i = IDLE_A + randf() * (IDLE_B - IDLE_A - 10)
	speed = randf_range(0.85, 1.1)


func shot(dir: Vector3) -> void:
	dead = true
	_fall = 0.0
	position += dir * 0.2


func tick(dt: float) -> void:
	if dead:
		_fall += dt
		model.rotation.x = lerpf(model.rotation.x, -PI / 2.0, 1.0 - exp(-7.0 * dt))
		model.position.y = lerpf(model.position.y, 0.15, 1.0 - exp(-7.0 * dt))
		return
	var walking := false
	scared = maxf(scared - dt, 0.0)
	if not points.is_empty() and scared <= 0.0:
		if _pause > 0.0:
			_pause -= dt
		else:
			var to: Vector3 = (points[_target] as Vector3) - global_position
			to.y = 0.0
			if to.length() < 0.15:
				_target = (_target + 1) % points.size()
				_pause = randf_range(1.5, 6.0)
			else:
				var heading := atan2(to.x, to.z)
				_yaw = lerp_angle(_yaw, heading, 1.0 - exp(-6.0 * dt))
				var facing := maxf(0.0, cos(heading - _yaw))
				var approach := sqrt(3.6 * maxf(to.length() - 0.12, 0.0))
				_pace = move_toward(_pace, minf(speed * facing, approach), 2.2 * dt)
				walking = _pace > 0.001
				global_position += to.normalized() * minf(_pace * dt, to.length())
	elif points.is_empty():
		_yaw = lerp_angle(_yaw, post_yaw, 1.0 - exp(-4.0 * dt))
	if not walking:
		_pace = 0.0
	rotation.y = _yaw
	_animate(dt, walking)


func _animate(dt: float, walking: bool) -> void:
	if skel == null:
		return
	if _loco == null and Loco.load_data():
		_loco = Loco.Player.new(skel, false)
	if _loco:
		_loco.tick(dt, _pace if walking else 0.0, true)
		if scared > 0.0:
			_hands_up()
		return
	if not Mocap.ready:
		return
	var a := float(WALK_A if walking else IDLE_A)
	var b := float(WALK_B if walking else IDLE_B)
	if _i < a or _i >= b - 1.0:
		_i = a + (randf() * 10.0 if not walking else 0.0)
	_i += dt * 30.0 * (_pace / 0.92 if walking else 1.0)
	var i0 := int(_i)
	var fr := _i - float(i0)
	for bi in Mocap.nb:
		var bone := _idx[bi]
		if bone >= 0:
			skel.set_bone_pose_rotation(bone, Mocap.pose(i0, fr, bi))
	if scared > 0.0:
		_hands_up()


## both upper arms up beside the head, forearms up
func _hands_up() -> void:
	var up := (skel.global_transform.affine_inverse().basis * Vector3.UP).normalized()
	var side := (skel.global_transform.affine_inverse().basis * global_transform.basis.x).normalized()
	for k in 2:
		var arm := _arms[k * 2]
		var fore := _arms[k * 2 + 1]
		if arm < 0 or fore < 0:
			continue
		var s := 1.0 if k == 0 else -1.0
		_point(arm, fore, (up * 0.75 + side * s * 0.65).normalized())
		var hand := skel.get_bone_children(fore)
		if hand.size() > 0:
			_point(fore, hand[0], up)


func _point(bone: int, child: int, d: Vector3) -> void:
	var g := skel.get_bone_global_pose(bone)
	var cur := (skel.get_bone_global_pose(child).origin - g.origin).normalized()
	var ng := Basis(Quaternion(cur, d.normalized())) * g.basis.orthonormalized()
	var parent := skel.get_bone_parent(bone)
	var pg := skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	skel.set_bone_pose_rotation(bone, Quaternion((pg.inverse() * ng).orthonormalized()))
