class_name QahramonAxes
extends RefCounted
## The character's own up, left and forward directions in skeleton space, read from the rest pose
## (head above the hips, left hip beside the right), so the small layers below do not depend on how the rig was exported.
static func of(sk: Skeleton3D) -> Dictionary:
	var hip := sk.find_bone("Hips")
	var head := sk.find_bone("Head")
	var lu := sk.find_bone("LeftUpLeg")
	var ru := sk.find_bone("RightUpLeg")
	if hip < 0 or head < 0 or lu < 0 or ru < 0:
		return {}
	var up := (sk.get_bone_global_rest(head).origin - sk.get_bone_global_rest(hip).origin).normalized()
	var left := (sk.get_bone_global_rest(lu).origin - sk.get_bone_global_rest(ru).origin).slide(up).normalized()
	return {"up": up, "left": left, "fwd": left.cross(up).normalized()}


## turn a bone by q given in skeleton space, about its own joint; its children follow
static func turn(sk: Skeleton3D, i: int, q: Quaternion) -> void:
	var g := sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var p := sk.get_bone_parent(i)
	var pg := sk.get_bone_global_pose(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(i, (pg.inverse() * q * g).normalized())
