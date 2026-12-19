class_name Posture
extends Node
## Small touches laid over the hero's motion capture, every frame:
##  - feet on the ground: on a slope, a kerb or a step each foot is put on what is under it and the hips drop to suit
##  - the head turns towards where the camera looks (within what a neck can do)

var hero: Hero
var main: Node
var _sk: Skeleton3D
var _b := {}
var _model: Node3D
var _model_y := 0.0
var _drop := 0.0          ## hips lowered for the feet on uneven ground (m, <= 0)
var _air := 0.0           ## 0 on the ground .. 1 well up in a jump
var _look := Vector2.ZERO
var _w := 0.0             ## overall weight (0 while seated / held)
var _ray := PhysicsRayQueryParameters3D.new()


func setup(h: Hero, m: Node) -> void:
	hero = h
	main = m
	process_priority = 30       # after the motion capture, before the gun aiming and the seat
	_ray.exclude = [hero.get_rid()]
	_ray.collide_with_areas = false
	rebind()


func rebind() -> void:
	_sk = hero.skel
	_model = hero.model
	_model_y = _model.position.y if _model else 0.0
	_b.clear()
	if _sk == null:
		return
	for n in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg",
			"RightLeg", "RightFoot"]:
		_b[n] = _sk.find_bone(n)


func _process(dt: float) -> void:
	if hero == null or not hero.visible:
		return
	if hero.model != _model:
		rebind()
	if _sk == null or _b.Hips < 0:
		return
	dt = minf(dt, 0.1)
	var seated: bool = hero.hold or main.seat.active()
	_w = move_toward(_w, 0.0 if seated else 1.0, dt * 6.0)
	if _w <= 0.001:
		_model.position.y = _model_y
		_drop = 0.0
		return
	var hv := Vector3(hero.velocity.x, 0, hero.velocity.z)
	var speed := hv.length()
	var on_floor := hero.is_on_floor()
	var F := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var R := F.cross(Vector3.UP)
	# jumps, landings and the lean into turns come from the captured clips (Loco) and the hero itself;
	# here only: keep the feet off the ground while airborne or in a jump clip
	var aiming: bool = main.arsenal.aiming
	if not on_floor:
		_air = move_toward(_air, 1.0, dt * 6.0)
	else:
		_air = move_toward(_air, 0.0, dt * 6.0)
	if hero.loco and (hero.loco.jump != 0 or hero.loco.land_w > 0.05):
		_air = 1.0
	# ---- feet on the ground
	var space := hero.get_world_3d().direct_space_state
	var base_y := hero.global_position.y
	var deltas := [0.0, 0.0]
	var ankles := [Vector3.ZERO, Vector3.ZERO]
	var sides := ["Left", "Right"]
	var ik_w := _w * (1.0 - _air) * (1.0 - clampf((speed - 3.2) / 1.5, 0.0, 0.7))
	for i in 2:
		var foot: int = _b[sides[i] + "Foot"]
		var a := _sk.global_transform * _sk.get_bone_global_pose(foot).origin
		ankles[i] = a
		if ik_w <= 0.001:
			continue
		_ray.from = Vector3(a.x, base_y + 0.55, a.z)
		_ray.to = Vector3(a.x, base_y - 0.6, a.z)
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty():
			deltas[i] = clampf((hit.position as Vector3).y - base_y, -0.4, 0.4)
	var want_drop := minf(minf(deltas[0], deltas[1]), 0.0) * ik_w
	_drop = lerpf(_drop, want_drop, 1.0 - exp(-14.0 * dt))
	_model.position.y = _model_y + _drop
	# legs: each ankle where it should be over the ground; tucked up in a jump; knees bent after a landing
	var need: bool = absf(_drop) > 0.004 or absf(float(deltas[0])) > 0.01 or absf(float(deltas[1])) > 0.01
	if need:
		for i in 2:
			var s: String = sides[i]
			var hip_b: int = _b[s + "UpLeg"]
			var a: Vector3 = _sk.global_transform * _sk.get_bone_global_pose(_b[s + "Foot"]).origin
			# a was moved down with the hips (drop and landing): put it back, then onto its own ground
			var target := a + Vector3.UP * (-_drop + float(deltas[i]) * ik_w)
			# the knee keeps the way the capture points it (just a little forward, so a straight leg bends forwards)
			var knee := _sk.global_transform * _sk.get_bone_global_pose(_b[s + "Leg"]).origin
			_two_bone(hip_b, _b[s + "Leg"], _b[s + "Foot"], target, knee + F * 0.25, 1.0)
	# ---- the head follows the camera
	var cy: float = main.cam_yaw + PI
	var rel := wrapf(cy - hero.yaw, -PI, PI)
	# Reserve part of the neck travel for the turn anticipated by the spine.
	var available:=maxf(0.0,1.02-absf(hero._gaze))
	var want_look := Vector2(clampf(rel, -available, available), clampf(-main.cam_pitch * 0.6, -0.4, 0.35))
	if absf(rel) > 2.2 or aiming or speed > 3.5:
		want_look = Vector2.ZERO
	_look = _look.lerp(want_look, 1.0 - exp(-4.0 * dt))
	_turn_neck(Vector3.UP, _look.x * 0.4 * _w)
	_turn(_b.Head, Vector3.UP, _look.x * 0.6 * _w)
	_turn(_b.Head, R, _look.y * _w)


# ---------------------------------------------------------------- bone helpers (skeleton space, world inputs)
func _turn(bone: int, axis_w: Vector3, ang: float) -> void:
	if bone < 0 or absf(ang) < 0.0005:
		return
	var ax := (_sk.global_transform.affine_inverse().basis * axis_w).normalized()
	var g := _sk.get_bone_global_pose(bone).basis.orthonormalized()
	var parent := _sk.get_bone_parent(bone)
	var pg := _sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	_sk.set_bone_pose_rotation(bone, Quaternion((pg.inverse() * (Basis(ax, ang) * g)).orthonormalized()))


func _set_global_rot(bone: int, gb: Basis, w: float) -> void:
	var parent := _sk.get_bone_parent(bone)
	var pg := _sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := Quaternion((pg.inverse() * gb).orthonormalized())
	var cur := _sk.get_bone_pose_rotation(bone)
	_sk.set_bone_pose_rotation(bone, cur.slerp(local, w))


func _two_bone(a: int, b: int, c: int, target_w: Vector3, pole_w: Vector3, w: float) -> void:
	if a < 0 or b < 0 or c < 0:
		return
	var inv := _sk.global_transform.affine_inverse()
	var T := inv * target_w
	var P := inv * pole_w
	var A := _sk.get_bone_global_pose(a).origin
	var B := _sk.get_bone_global_pose(b).origin
	var C := _sk.get_bone_global_pose(c).origin
	var lab := A.distance_to(B)
	var lbc := B.distance_to(C)
	var at := T - A
	var lat := clampf(at.length(), absf(lab - lbc) + 0.01, (lab + lbc) * 0.999)
	var ad := at.normalized()
	var cos_a := clampf((lab * lab + lat * lat - lbc * lbc) / (2.0 * lab * lat), -1.0, 1.0)
	var perp := (P - A) - ad * (P - A).dot(ad)
	if perp.length() < 0.001:
		perp = Vector3.FORWARD
	perp = perp.normalized()
	var E := A + (ad * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * lab
	var Tc := A + ad * lat
	var ga := _sk.get_bone_global_pose(a).basis.orthonormalized()
	_set_global_rot(a, Basis(Quaternion((B - A).normalized(), (E - A).normalized())) * ga, w)
	var B2 := _sk.get_bone_global_pose(b).origin
	var C2 := _sk.get_bone_global_pose(c).origin
	var gb := _sk.get_bone_global_pose(b).basis.orthonormalized()
	_set_global_rot(b, Basis(Quaternion((C2 - B2).normalized(), (Tc - B2).normalized())) * gb, w)


## the collarbones hang from the neck in this skeleton: turn the neck but leave the shoulders (and arms) as they were
func _turn_neck(axis_w: Vector3, ang: float) -> void:
	var keep := []
	for n in ["LeftShoulder", "RightShoulder"]:
		var bi := _sk.find_bone(n)
		if bi >= 0:
			keep.append([bi, _sk.get_bone_global_pose(bi).basis.orthonormalized()])
	_turn(_b.Neck, axis_w, ang)
	for e in keep:
		_set_global_rot(e[0], e[1], 1.0)
