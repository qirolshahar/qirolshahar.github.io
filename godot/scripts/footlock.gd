class_name FootLock
extends RefCounted
## Keeps a planted foot still on the ground (v76). While a foot carries the weight in the animation it is pinned
## where it came down, and the leg is bent to reach it (two-bone IK), so the feet no longer skate when the body's
## speed and the clip's step don't match exactly. The pin lets go, eased, as the foot lifts.

const UP_H := 0.075       ## toes higher than this above the sole line: the foot is in the air
const SLOW := 1.1         ## m/s: a foot moving slower than this while low is standing
const STEP_T := 0.3        ## a settling step's length (s)
const STEP_LIFT := 0.06    ## and how high the foot comes up in it (m)
const MAX_PULL := 0.22    ## a pin further than this from the animated foot is dropped (turning on the spot, teleport)

var skel: Skeleton3D
var legs := []            ## per side: {up, knee, foot, toe, lock, w, pin: Vector3, last: Vector3, on}
var toe_min := -INF       ## how low over the floor the ball of the foot may come (-INF: as the clip has it)
var solid := false        ## on the ground though the lock is off (landing, aiming)
var weight := 1.0         ## the caller fades the whole thing (in the air, sitting, in a car)


func _init(s: Skeleton3D, actorcore := false) -> void:
	skel = s
	for side in ["Left", "Right"]:
		var l := {"up": s.find_bone(side + "UpLeg"), "knee": s.find_bone(side + "Leg"),
			"foot": s.find_bone(side + "Foot"), "toe": s.find_bone(side + "ToeBase"),
			"w": 0.0, "pin": Vector3.ZERO, "last": Vector3.INF, "on": false}
		if actorcore:
			var prefix: String = "CC_Base_" + String(side).left(1) + "_"
			l.up = s.find_bone(prefix + "Thigh")
			l.knee = s.find_bone(prefix + "Calf")
			l.foot = s.find_bone(prefix + "Foot")
			l.toe = s.find_bone(prefix + "ToeBase")
		if l.up >= 0 and l.knee >= 0 and l.foot >= 0 and l.toe >= 0:
			legs.append(l)


## v130 stairs and slopes: each foot finds the floor under its own heel and toe (probe, from the physics step), the
## body sinks to the lower foot and the higher foot is lifted onto its step (terrain, after tick), so on a flight or
## a slope neither foot floats nor sinks into the ground. On flat ground both offsets are nil and nothing changes.
## v131: smooth on a flight. A planted foot keeps the floor it came down on (no flicker as a toe crosses a step's
## edge), the floor is kept in world height so the body's jump onto the next step cannot move a standing foot, and
## the body's height eases rather than following every step.
const TERRAIN_MAX := 0.34
var hip_drop := 0.0       ## how far the body is lowered now (m, <= 0); the caller moves the model by it
var applied_drop := 0.0   ## what the caller actually applied this frame


func probe(space: PhysicsDirectSpaceState3D, exclude: Array[RID], mask: int, ground_y: float) -> void:
	if space == null:
		return
	var xf := skel.global_transform
	for l in legs:
		if l.on and l.has("floor_y"):
			continue      # standing on it: the step it came down on stays its floor
		var best := -INF
		for b in [l.foot, l.toe]:
			var p: Vector3 = xf * skel.get_bone_global_pose(b).origin
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, ground_y + 0.5, p.z), Vector3(p.x, ground_y - 0.5, p.z), mask, exclude)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
				best = maxf(best, (hit.position as Vector3).y)
		var fy := clampf(best if best > -INF else ground_y, ground_y - TERRAIN_MAX, ground_y + TERRAIN_MAX)
		l.floor_y = lerpf(float(l.floor_y), fy, 0.45) if l.has("floor_y") else fy


## base_y: the height the model stands at this frame (the body's floor plus the caller's eased step), world
func terrain(dt: float, base_y: float) -> void:
	if legs.size() != 2:
		return
	var offs := []
	for l in legs:
		var o := clampf(float(l.get("floor_y", base_y)) - base_y, -TERRAIN_MAX, TERRAIN_MAX) * weight
		l.goff = lerpf(float(l.get("goff", 0.0)), o, 1.0 - exp(-22.0 * dt))
		offs.append(l.goff)
	# the body goes down only part of the way (a person bends the knees of the higher leg), at most 16 cm, eased
	hip_drop = lerpf(hip_drop, clampf(minf(minf(offs[0], offs[1]), 0.0) * 0.7, -0.16, 0.0), 1.0 - exp(-6.0 * dt))
	var xf := skel.global_transform
	for l in legs:
		var raise: float = float(l.goff) - applied_drop
		if absf(raise) < 0.004:
			continue
		var foot_g := xf * skel.get_bone_global_pose(l.foot).origin
		_reach(l, xf.affine_inverse() * (foot_g + Vector3.UP * raise))


func reset() -> void:
	for l in legs:
		l.w = 0.0
		l.on = false
		l.step = -1.0
		l.last = Vector3.INF


## ground_y: the floor's height under the character (world); call after the animation has posed the skeleton
func tick(dt: float, ground_y: float, speed := 0.0) -> void:
	var xf := skel.global_transform
	if weight < 0.01 or dt <= 0.0:
		reset()
		if solid and toe_min > -1.0:
			for l in legs:      # landing from a jump: bent deep, but on the ground, not in it
				var low_ := clampf(toe_min - ((xf * skel.get_bone_global_pose(l.toe).origin).y - ground_y), 0.0, 0.08)
				if low_ > 0.002:
					_reach(l, xf.affine_inverse() * (xf * skel.get_bone_global_pose(l.foot).origin + Vector3.UP * low_))
		return
	for l in legs:
		var foot_g := xf * skel.get_bone_global_pose(l.foot).origin
		var toe_g := xf * skel.get_bone_global_pose(l.toe).origin
		var v := Vector3.ZERO
		if l.last != Vector3.INF:
			v = (foot_g - (l.last as Vector3)) / dt
		l.last = foot_g
		var low := toe_g.y - ground_y < UP_H
		# pulling up from a run the clip's step can lag the body's braking: a foot that touches down still drifting
		# forwards is caught too, or it skates as the body stops over it
		var still := Vector2(v.x, v.z).length() < (SLOW if speed > 3.0 else SLOW * 1.8)
		if not l.on and low and still:
			l.on = true
			l.pin = foot_g
			l.toe_pin = toe_g
		elif l.on and low and speed < 0.35 and float(l.get("step", -1.0)) < 0.0 \
				and Vector2(foot_g.x - l.pin.x, foot_g.z - l.pin.z).length() > MAX_PULL:
			# standing (or all but): a pinned foot left too far from where the body wants it takes a small step
			# across to it, lifted, instead of snapping there in a frame
			l.step = 0.0
			l.step_from = l.pin
		elif l.on and float(l.get("step", -1.0)) < 0.0 \
				and (not low or Vector2(foot_g.x - l.pin.x, foot_g.z - l.pin.z).length() > MAX_PULL):
			l.on = false
		var lift := 0.0
		if float(l.get("step", -1.0)) >= 0.0:
			l.step = float(l.step) + dt / STEP_T
			var k := smoothstep(0.0, 1.0, minf(float(l.step), 1.0))
			l.pin = (l.step_from as Vector3).lerp(foot_g, k)
			l.toe_pin = toe_g
			lift = sin(k * PI) * STEP_LIFT
			if float(l.step) >= 1.0:
				l.step = -1.0
		l.w = move_toward(l.w, 1.0 if l.on else 0.0, dt / (0.06 if l.on else 0.14))
		# the ball of the foot never goes into the ground (pushing off in a run it did, by a shoe's sole)
		var dip := clampf(toe_min - (toe_g.y - ground_y), 0.0, 0.06) * weight
		if l.w <= 0.001:
			if dip > 0.002:
				_reach(l, xf.affine_inverse() * (foot_g + Vector3.UP * dip))
			continue
		# reach for the pin sideways and forwards; the height stays the animation's (heel and toe roll)
		# Transition the load from the heel onto the ball of the foot.
		# Ease off before the swing so a stale pin cannot pull a knee straight.
		var running:=smoothstep(1.7,2.8,speed)
		var roll:=running*smoothstep(0.09,0.155,foot_g.y-ground_y)
		var anchor:Vector3=l.pin
		if l.has("toe_pin"):
			anchor=anchor.lerp(l.toe_pin+foot_g-toe_g,roll)
		var target := Vector3(anchor.x, foot_g.y + lift, anchor.z)
		var contact:=1.0-smoothstep(0.064,0.13,toe_g.y-ground_y)
		contact*=1.0-running*smoothstep(0.055,0.169,foot_g.distance_to(target))
		target = foot_g.lerp(target, l.w * weight * contact)
		target.y += dip
		if target.distance_to(foot_g) > 0.002:
			_reach(l, xf.affine_inverse() * target)


## Prevent a narrow retarget or stale planted pin from pulling an ankle to
## the opposite side of a forward-moving pelvis. Never alter forward stride
## phase, sole orientation or foot height. Releasing an incompatible pin lets
## the next planted step reacquire a natural track rather than sliding it.
func separate_tracks(centre:Vector3, lateral:Vector3, half_track:float, strength:float, after_lock:=false) -> void:
	if legs.size()!=2 or strength<0.01:return
	var xf:=skel.global_transform
	for i in legs.size():
		var l:Dictionary=legs[i]
		var sign_:=1.0 if i==0 else -1.0
		var ankle:=xf*skel.get_bone_global_pose(l.foot).origin
		var offset:float=(ankle-centre).dot(lateral)*sign_
		var widen:=clampf(half_track-offset,0.0,0.20)*strength
		if widen<0.001:continue
		if after_lock and l.on and (l.pin-centre).dot(lateral)*sign_<half_track*0.60:
			l.on=false
			l.w=0.0
			l.step=-1.0
		_reach(l,xf.affine_inverse()*(ankle+lateral*sign_*widen))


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
