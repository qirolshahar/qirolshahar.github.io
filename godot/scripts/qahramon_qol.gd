class_name QahramonQol
extends SkeletonModifier3D
## Arms and hands for the hero's muscular build: the upper arms sit a little wider so they clear the chest and
## lats, the hands hang straight in line with the forearm instead of turning out, and the fingers rest gently curled.
var abduct_deg := 7.0     ## the player lowers it while aiming or driving
var curl := 1.0
var _ax := {}
var _arm := {}
var _fingers: Array = []  # [bone, local axis, angle]
const CURL := {"Index": [10.0, 16.0, 12.0], "Middle": [13.0, 18.0, 13.0], "Ring": [16.0, 20.0, 14.0], "Pinky": [18.0, 22.0, 15.0]}
func setup(sk: Skeleton3D) -> bool:
	_ax = QahramonAxes.of(sk)
	if _ax.is_empty():
		return false
	for side in ["Left", "Right"]:
		_arm[side] = [sk.find_bone(side + "Shoulder"), sk.find_bone(side + "Arm"), sk.find_bone(side + "Hand")]
		var i1 := sk.find_bone(side + "HandIndex1")
		var p1 := sk.find_bone(side + "HandPinky1")
		var th := sk.find_bone(side + "HandThumb1")
		if i1 < 0 or p1 < 0 or th < 0:
			continue
		# v232: the hero's new hands (the Rocketbox hand fitted on, v12) already rest relaxed and a little bent:
		# curling them again would close them halfway to a fist
		if Loco.load_data() and not Loco.finger_map(sk).is_empty():
			continue
		# fingers bend about the knuckle line; the sign is the one that brings a fingertip towards the thumb's root
		var s := (sk.get_bone_global_rest(i1).origin - sk.get_bone_global_rest(p1).origin).normalized()
		var thumb := sk.get_bone_global_rest(th).origin
		for f in CURL:
			var b1 := sk.find_bone(side + "Hand" + f + "1")
			var b2 := sk.find_bone(side + "Hand" + f + "2")
			if b1 < 0 or b2 < 0:
				continue
			var j := sk.get_bone_global_rest(b1).origin
			var tip := sk.get_bone_global_rest(b2).origin
			var sign_ := 1.0 if (j + Quaternion(s, 0.3) * (tip - j)).distance_to(thumb) < (j + Quaternion(s, -0.3) * (tip - j)).distance_to(thumb) else -1.0
			for k in 3:
				var b := sk.find_bone(side + "Hand" + f + str(k + 1))
				if b < 0:
					continue
				var local_axis := sk.get_bone_global_rest(b).basis.get_rotation_quaternion().inverse() * s
				_fingers.append([b, local_axis.normalized(), deg_to_rad(CURL[f][k]) * sign_])
	return not _arm.is_empty()
func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _ax.is_empty():
		return
	var fwd: Vector3 = _ax.fwd
	for side in _arm:
		var sg := 1.0 if side == "Left" else -1.0
		var b: Array = _arm[side]
		if b[0] >= 0:
			QahramonAxes.turn(sk, b[0], Quaternion(fwd, sg * deg_to_rad(abduct_deg * 0.2)))
		if b[1] >= 0:
			QahramonAxes.turn(sk, b[1], Quaternion(fwd, sg * deg_to_rad(abduct_deg)))
		if b[2] >= 0:
			QahramonAxes.turn(sk, b[2], Quaternion(fwd, -sg * deg_to_rad(abduct_deg * 0.6)))
	if curl > 0.01:
		for f in _fingers:
			sk.set_bone_pose_rotation(f[0], (sk.get_bone_pose_rotation(f[0]) * Quaternion(f[1], f[2] * curl)).normalized())
