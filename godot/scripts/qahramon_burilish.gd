class_name QahramonBurilish
extends SkeletonModifier3D
## Forearm twist: when the hand turns, the forearm's skin turns half as far (no candy-wrapper wrist).
## Half of the hand's twist about the forearm goes to LeftForeArmTwist / RightForeArmTwist.
var _pairs := []
var _arms := []      # v152: [arm, its twist bone, rest of the arm]: the shoulder's cap stays while the arm turns about itself

func setup(sk: Skeleton3D) -> bool:
	_pairs.clear()
	_arms.clear()
	for s in ["Left", "Right"]:
		var f := sk.find_bone(s + "ForeArm")
		var h := sk.find_bone(s + "Hand")
		var t := sk.find_bone(s + "ForeArmTwist")
		if f < 0 or h < 0 or t < 0 or sk.get_bone_parent(h) != f:
			return false
		var axis := sk.get_bone_rest(h).origin.normalized()
		_pairs.append([h, t, axis, sk.get_bone_rest(h).basis.get_rotation_quaternion(), sk.get_bone_rest(t).basis.get_rotation_quaternion(), 0.5])
		var t2 := sk.find_bone(s + "ForeArmTwist2")
		if t2 >= 0:
			_pairs.append([h, t2, axis, sk.get_bone_rest(h).basis.get_rotation_quaternion(), sk.get_bone_rest(t2).basis.get_rotation_quaternion(), 0.92])
		var a := sk.find_bone(s + "Arm")
		var at := sk.find_bone(s + "ArmTwist")
		if a >= 0 and at >= 0:
			_arms.append([a, at, sk.get_bone_rest(a).basis.get_rotation_quaternion(), sk.get_bone_rest(f).origin.normalized(), sk.get_bone_rest(at).basis.get_rotation_quaternion()])
	return true

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for p in _pairs:
		var d: Quaternion = sk.get_bone_pose_rotation(p[0]) * (p[3] as Quaternion).inverse()
		var ax: Vector3 = p[2]
		var v := Vector3(d.x, d.y, d.z).dot(ax) * ax
		var tw := Quaternion(v.x, v.y, v.z, d.w)
		if tw.length_squared() < 1e-10:
			tw = Quaternion.IDENTITY
		tw = tw.normalized()
		var half := Quaternion.IDENTITY.slerp(tw, p[5])
		sk.set_bone_pose_rotation(p[1], half * (p[4] as Quaternion))
	for p in _arms:
		var d: Quaternion = (p[2] as Quaternion).inverse() * sk.get_bone_pose_rotation(p[0])
		var ax: Vector3 = p[3]
		var v := Vector3(d.x, d.y, d.z).dot(ax) * ax
		var tw := Quaternion(v.x, v.y, v.z, d.w)
		if tw.length_squared() < 1e-10:
			continue
		tw = tw.normalized()
		if tw.w < 0.0:
			tw = -tw
		sk.set_bone_pose_rotation(p[1], Quaternion.IDENTITY.slerp(tw.inverse(), 0.8) * (p[4] as Quaternion))
