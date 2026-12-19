class_name FootLock
extends RefCounted
## Keeps a planted foot still on the ground (v76). While a foot carries the weight in the animation it is pinned
## where it came down, and the leg is bent to reach it (two-bone IK), so the feet no longer skate when the body's
## speed and the clip's step don't match exactly. The pin lets go, eased, as the foot lifts.

const UP_H := 0.075       ## toes higher than this above the sole line: the foot is in the air
const SLOW := 1.1         ## m/s: a foot moving slower than this while low is standing
const MAX_PULL := 0.22    ## a pin further than this from the animated foot is dropped (turning on the spot, teleport)

var skel: Skeleton3D
var legs := []            ## per side: {up, knee, foot, toe, lock, w, pin: Vector3, last: Vector3, on}
var weight := 1.0         ## the caller fades the whole thing (in the air, sitting, in a car)


func _init(s: Skeleton3D) -> void:
	skel = s
	for side in ["Left", "Right"]:
		var l := {"up": s.find_bone(side + "UpLeg"), "knee": s.find_bone(side + "Leg"),
			"foot": s.find_bone(side + "Foot"), "toe": s.find_bone(side + "ToeBase"),
			"w": 0.0, "pin": Vector3.ZERO, "last": Vector3.INF, "on": false}
		if l.up >= 0 and l.knee >= 0 and l.foot >= 0 and l.toe >= 0:
			legs.append(l)


func reset() -> void:
	for l in legs:
		l.w = 0.0
		l.on = false
		l.last = Vector3.INF


## ground_y: the floor's height under the character (world); call after the animation has posed the skeleton
func tick(dt: float, ground_y: float, speed := 0.0) -> void:
	if weight < 0.01 or dt <= 0.0:
		reset()
		return
	var xf := skel.global_transform
	for l in legs:
		var foot_g := xf * skel.get_bone_global_pose(l.foot).origin
		var toe_g := xf * skel.get_bone_global_pose(l.toe).origin
		var v := Vector3.ZERO
		if l.last != Vector3.INF:
			v = (foot_g - (l.last as Vector3)) / dt
		l.last = foot_g
		var low := toe_g.y - ground_y < UP_H
		var still := Vector2(v.x, v.z).length() < SLOW
		if not l.on and low and still:
			l.on = true
			l.pin = foot_g
			l.toe_pin = toe_g
		elif l.on and (not low or Vector2(foot_g.x - l.pin.x, foot_g.z - l.pin.z).length() > MAX_PULL):
			l.on = false
		l.w = move_toward(l.w, 1.0 if l.on else 0.0, dt / (0.06 if l.on else 0.14))
		if l.w <= 0.001:
			continue
		# reach for the pin sideways and forwards; the height stays the animation's (heel and toe roll)
		# Transition the load from the heel onto the ball of the foot.
		# Ease off before the swing so a stale pin cannot pull a knee straight.
		var running:=smoothstep(1.7,2.8,speed)
		var roll:=running*smoothstep(0.09,0.155,foot_g.y-ground_y)
		var anchor:Vector3=l.pin
		if l.has("toe_pin"):
			anchor=anchor.lerp(l.toe_pin+foot_g-toe_g,roll)
		var target := Vector3(anchor.x, foot_g.y, anchor.z)
		var contact:=1.0-smoothstep(0.064,0.13,toe_g.y-ground_y)
		contact*=1.0-running*smoothstep(0.055,0.169,foot_g.distance_to(target))
		target = foot_g.lerp(target, l.w * weight * contact)
		if target.distance_to(foot_g) > 0.002:
			_reach(l, xf.affine_inverse() * target)


## two-bone IK in skeleton space: bend the thigh and knee so the ankle lands on t, the foot keeps its turn
func _reach(l: Dictionary, t: Vector3) -> void:
	var up_g := skel.get_bone_global_pose(l.up)
	var kn_g := skel.get_bone_global_pose(l.knee)
	var ft_g := skel.get_bone_global_pose(l.foot)
	var a := up_g.origin
	var b := kn_g.origin
	var c := ft_g.origin
	var lab := a.distance_to(b)
	var lcb := b.distance_to(c)
	var lat := clampf(a.distance_to(t), 0.01, (lab + lcb) * 0.999)
	# the knee's angle for the new reach, from the cosine rule, and the change from now
	var ac0 := clampf(a.distance_to(c), 0.01, (lab + lcb) * 0.999)
	var cos0 := clampf((lab * lab + lcb * lcb - ac0 * ac0) / (2.0 * lab * lcb), -1.0, 1.0)
	var cos1 := clampf((lab * lab + lcb * lcb - lat * lat) / (2.0 * lab * lcb), -1.0, 1.0)
	var axis := (b - a).cross(c - b)
	if axis.length() < 1e-5:
		axis = up_g.basis.z
	axis = axis.normalized()
	var knee_turn := acos(cos0) - acos(cos1)      # opening the knee widens the reach
	var r_knee := Quaternion(axis, knee_turn)
	# the thigh: after the knee change, swing the whole leg so the ankle points at the target
	var c1 := b + r_knee * (c - b)
	var r_hip := Quaternion((c1 - a).normalized(), (t - a).normalized()) if (c1 - a).length() > 1e-4 else Quaternion.IDENTITY
	var foot_rot := ft_g.basis.get_rotation_quaternion()
	_set_global_rot(l.up, r_hip * up_g.basis.get_rotation_quaternion())
	var kn_new := r_hip * r_knee * kn_g.basis.get_rotation_quaternion()
	_set_global_rot(l.knee, kn_new)
	_set_global_rot(l.foot, foot_rot)


func _set_global_rot(bone: int, g: Quaternion) -> void:
	var p := skel.get_bone_parent(bone)
	var pg := skel.get_bone_global_pose(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	skel.set_bone_pose_rotation(bone, (pg.inverse() * g).normalized())
