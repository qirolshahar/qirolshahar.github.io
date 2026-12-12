class_name Posture
extends Node
## Small touches laid over the hero's motion capture, every frame:
##  - feet on the ground: on a slope, a kerb or a step each foot is put on what is under it and the hips drop to suit
##  - jumping tucks the legs up, landing bends the knees by how hard the fall was
##  - running into a turn leans the body into it; speeding up tips it forward
##  - the head turns towards where the camera looks (within what a neck can do)

var hero: Hero
var main: Node
var _sk: Skeleton3D
var _b := {}
var _model: Node3D
var _model_y := 0.0
var _drop := 0.0          ## hips lowered for the feet on uneven ground (m, <= 0)
var _land := 0.0          ## knee bend after a landing (m)
var _air := 0.0           ## 0 on the ground .. 1 well up in a jump
var _fall_v := 0.0
var _was_floor := true
var _lean := 0.0
var _pitch := 0.0
var _last_yaw := 0.0
var _last_speed := 0.0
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
		_model.rotation.x = 0.0
		_model.rotation.z = 0.0
		_drop = 0.0
		_land = 0.0
		return
	var hv := Vector3(hero.velocity.x, 0, hero.velocity.z)
	var speed := hv.length()
	var on_floor := hero.is_on_floor()
	var F := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var R := F.cross(Vector3.UP)
	# ---- jump and landing
	if not on_floor:
		_fall_v = minf(_fall_v, hero.velocity.y)
		_air = move_toward(_air, 1.0, dt * 4.0)
	else:
		if not _was_floor and _fall_v < -2.5:
			_land = clampf(-_fall_v * 0.035, 0.06, 0.28)
		_fall_v = 0.0
		_air = move_toward(_air, 0.0, dt * 8.0)
	_was_floor = on_floor
	_land = move_toward(_land, 0.0, dt * 0.9)
	# ---- lean into turns, tip forward when speeding up
	var yaw_rate := wrapf(hero.yaw - _last_yaw, -PI, PI) / maxf(dt, 0.001)
	_last_yaw = hero.yaw
	var accel := (speed - _last_speed) / maxf(dt, 0.001)
	_last_speed = speed
	var aiming: bool = main.arsenal.aiming
	var want_lean := clampf(-yaw_rate * speed * 0.03, -0.22, 0.22) if on_floor and not aiming else 0.0
	_lean = lerpf(_lean, want_lean, 1.0 - exp(-6.0 * dt))
	var want_pitch := clampf(accel * 0.018, -0.08, 0.12) if on_floor and speed > 0.5 else 0.0
	_pitch = lerpf(_pitch, want_pitch, 1.0 - exp(-5.0 * dt))
	_turn(_b.Spine, F, _lean * 0.6 * _w)
	_turn(_b.Spine1, F, _lean * 0.4 * _w)
	_turn(_b.Spine, R, -_pitch * _w)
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
	var tuck := _air * 0.22 * _w
	_model.position.y = _model_y + _drop - _land * _w
	# legs: each ankle where it should be over the ground; tucked up in a jump; knees bent after a landing
	var need: bool = tuck > 0.001 or _land > 0.001 or absf(_drop) > 0.004 or absf(float(deltas[0])) > 0.01 or absf(float(deltas[1])) > 0.01
	if need:
		for i in 2:
			var s: String = sides[i]
			var hip_b: int = _b[s + "UpLeg"]
			var a: Vector3 = _sk.global_transform * _sk.get_bone_global_pose(_b[s + "Foot"]).origin
			# a was moved down with the hips (drop and landing): put it back, then onto its own ground
			var target := a + Vector3.UP * (-_drop + _land * _w + float(deltas[i]) * ik_w + tuck)
			if tuck > 0.001:
				target += F * tuck * 0.35
			# the knee keeps the way the capture points it (just a little forward, so a straight leg bends forwards)
			var knee := _sk.global_transform * _sk.get_bone_global_pose(_b[s + "Leg"]).origin
			_two_bone(hip_b, _b[s + "Leg"], _b[s + "Foot"], target, knee + F * 0.25, 1.0)
	# ---- the head follows the camera
	var cy: float = main.cam_yaw + PI
	var rel := wrapf(cy - hero.yaw, -PI, PI)
	var want_look := Vector2(clampf(rel, -1.1, 1.1), clampf(-main.cam_pitch * 0.6, -0.4, 0.35))
	if absf(rel) > 2.2 or aiming or speed > 3.5:
		want_look = Vector2.ZERO
	_look = _look.lerp(want_look, 1.0 - exp(-4.0 * dt))
	_turn(_b.Neck, Vector3.UP, _look.x * 0.4 * _w)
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
