class_name QahramonKoz
extends SkeletonModifier3D
## The hero's eyes (v152): he blinks (now and then twice), his gaze makes small quick jumps and rests, and the lids
## follow the gaze up and down. Six bones; the lids turn about the eye's own centre.
var _lid := []      # [bone, axis in its own frame, sign, degrees when shut]
var _eye := []      # [bone, rest]
var _ax := {}
var _next := 1.8
var _shut := 9.0    ## seconds since the blink began
var _twice := false
var _look := Vector2.ZERO
var _to := Vector2.ZERO
var _hold := 0.6
var _r := RandomNumberGenerator.new()

func setup(sk: Skeleton3D) -> bool:
	_r.seed = 152
	_ax = QahramonAxes.of(sk)
	if _ax.is_empty():
		return false
	for e in [["Bip01_LEyeBlinkTop", 1.0, 27.0], ["Bip01_REyeBlinkTop", 1.0, 27.0], ["Bip01_LEyeBlinkBottom", -1.0, 4.0], ["Bip01_REyeBlinkBottom", -1.0, 4.0]]:
		var b := sk.find_bone(e[0])
		if b >= 0:
			_lid.append([b, e[1], e[2]])
	for n in ["LeftEye", "RightEye"]:
		var b := sk.find_bone(n)
		if b >= 0:
			_eye.append(b)
	return _lid.size() == 4 and sk.find_bone("LeftForeArmTwist2") >= 0

func _turned(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	# q is given in the head's upright frame of the rest pose; the bone keeps its rest place
	var pg := sk.get_bone_global_rest(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, (pg.inverse() * q * pg * sk.get_bone_rest(b).basis.get_rotation_quaternion()).normalized())

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var dt := get_process_delta_time()
	_next -= dt
	_shut += dt
	if _next <= 0.0:
		_shut = 0.0
		_twice = _r.randf() < 0.16
		_next = _r.randf_range(1.9, 5.2) if not _twice else 0.24
	_hold -= dt
	if _hold <= 0.0:
		_to = Vector2(_r.randf_range(-9.0, 9.0), _r.randf_range(-3.5, 3.0)) * (0.35 if _r.randf() < 0.6 else 1.0)
		_hold = _r.randf_range(0.35, 1.9)
	_look = _look.lerp(_to, 1.0 - exp(-dt * 38.0))
	# closing takes a twelfth of a second, opening twice that
	var k := smoothstep(0.0, 0.075, _shut) * (1.0 - smoothstep(0.10, 0.26, _shut))
	for e in _lid:
		var a: float = lerpf(float(-_look.y) * 0.55 if e[1] > 0.0 else 0.0, float(e[2]) * float(e[1]), k)
		_turned(sk, e[0], Quaternion(_ax.left, deg_to_rad(a)))
	for b in _eye:
		_turned(sk, b, Quaternion(_ax.up, deg_to_rad(_look.x)) * Quaternion(_ax.left, deg_to_rad(-_look.y)))
