class_name Fists
extends Node
## Fighting with bare hands: with no gun in hand (key 1), the left mouse button throws a real captured punch,
## left and right in turn (CMU subject 143), from a boxing guard that stays up a moment after the last one. The
## upper body plays the punch over whatever the legs are doing; the hero turns to the person in front, or to
## where the camera looks. A punch that lands knocks the person down and scares the people around.

const SPEED := 1.3          ## the capture's punches played a little quicker: snappier on screen
const LOWER := ["Spine", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot",
	"RightToeBase"]
const UPPER := ["Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand"]

var main: Node
var hero: Hero
var layer: Acts.Layer = null
var upper: Array = []
var lower: Array = []       ## the pelvis (Spine on this rig) and both legs: the boxer's stance, standing still
var spine_w := {}
var _still := 0.0           ## 1 when the hero stands still: the legs take the capture's stance
var _foot_basis: Array = []
const STANCE_DROP := 0.07   ## knees bent: the hips this much lower than standing (m)
var _floor_off := 0.0       ## how far the hips are lowered so the stance's feet stand on the floor (smoothed)
var t := -1.0               ## time into the punch being thrown, < 0 when none
var clip := {}
var guard_t := 0.0          ## the guard stays up this much longer
var w := 0.0
var _next := 0
var _hit_done := false
var _was_down := false
var _gt := 0.0
var _face := 0.0
var _tgt = null             ## the person the punch is aimed at (locked when it starts)
var force_punch := false    ## tests: throw punches without the mouse
var landed := 0             ## tests: punches that hit someone
var thrown := 0


func setup(m: Node, h: Hero) -> void:
	main = m
	hero = h
	process_priority = 60
	Acts.load_data()
	rebind(h.skel)


func rebind(sk: Skeleton3D) -> void:
	layer = Acts.Layer.new(sk) if sk and Acts.ready else null
	upper = []
	lower = []
	spine_w = {}
	if not Acts.ready:
		return
	for name in LOWER:
		var b := Acts.bones.find(name)
		if b >= 0:
			lower.append(b)
	for name in UPPER:
		var b := Acts.bones.find(name)
		if b >= 0:
			upper.append(b)
			if name.begins_with("Spine"):
				spine_w[b] = 0.85


func busy() -> bool:
	return t >= 0.0


func _can() -> bool:
	return layer != null and is_instance_valid(hero) and main.car == null and main.arsenal.kind == 0 \
			and not hero.hold and main.interiors.sitting.is_empty() and not main.arrested


func _process(dt: float) -> void:
	if layer == null or not is_instance_valid(layer.skel):
		return
	if not _can():
		t = -1.0
		guard_t = 0.0
		_was_down = false
		w = 0.0
		return
	var down: bool = force_punch or (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and main.mouse_plays())
	if down and not _was_down and (t < 0.0 or t > float(clip.peak) / 30.0 / SPEED + 0.05):
		_start()
	_was_down = down
	if t >= 0.0:
		t += dt
		var frames := float(int(clip.b) - int(clip.a))
		# keep on the person: turn after them and close in with a short step, as a fighter does (people walk on)
		if _tgt != null and is_instance_valid(_tgt) and _tgt.state != "knocked" and _tgt.state != "dead" \
				and t * 30.0 * SPEED < float(clip.peak):
			var d: Vector3 = _tgt.global_position - hero.global_position
			d.y = 0.0
			if d.length() < 3.2:
				_face = atan2(d.x, d.z)
				var gap := d.length() - 0.75
				if gap > 0.0:
					hero.move_and_collide(d.normalized() * minf(gap, 3.5 * dt))
		# face the target: the clip's punch goes a little to the side of the hips' facing
		hero.yaw = lerp_angle(hero.yaw, _face - float(clip.dir) * 0.8, 1.0 - exp(-20.0 * dt))
		if not _hit_done and t * 30.0 * SPEED >= float(clip.peak):
			_hit_done = true
			_hit()
		if t * 30.0 * SPEED >= frames - 1.0:
			t = -1.0
	guard_t -= dt
	var goal := 1.0 if t >= 0.0 or guard_t > 0.0 else 0.0
	w = move_toward(w, goal, dt * (12.0 if goal > 0.0 else 3.0))
	if w <= 0.0:
		return
	var f: float
	if t >= 0.0:
		f = float(clip.a) + minf(t * 30.0 * SPEED, float(int(clip.b) - int(clip.a)) - 1.001)
	else:
		# the guard: its few captured frames to and fro, so the fists never quite stand still
		var g: Dictionary = Acts.clips.guard
		var gl := float(int(g.b) - int(g.a)) - 1.001
		_gt += dt * 30.0 * 0.6
		var ph := fmod(_gt, gl * 2.0)
		f = float(g.a) + (ph if ph < gl else gl * 2.0 - ph)
	var k := w * w * (3.0 - 2.0 * w)
	# standing still the whole body fights: the capture's own stance (lead foot forward, knees bent, pelvis
	# turned side-on) and its weight going into each punch; on the move the legs keep walking
	var hv := Vector3(hero.velocity.x, 0, hero.velocity.z).length()
	_still = move_toward(_still, 1.0 if hv < 0.6 and hero.is_on_floor() else 0.0, dt * 5.0)
	var ks := k * _still * _still * (3.0 - 2.0 * _still)
	var feet_before := []
	if ks > 0.0:
		feet_before = _feet()
		_foot_basis = []
		for n in ["LeftFoot", "RightFoot"]:
			var fb := layer.skel.find_bone(n)
			_foot_basis.append(layer.skel.get_bone_global_pose(fb).basis.orthonormalized() if fb >= 0 else Basis())
		layer.apply(f, ks, lower)
	layer.apply(f, k, upper, spine_w)
	if ks > 0.0:
		_ground(ks, feet_before, dt)
	_fist(k)


func _start() -> void:
	clip = Acts.punches[_next % Acts.punches.size()]
	_next += 1
	t = 0.0
	_hit_done = false
	guard_t = 2.2
	thrown += 1
	if main.online and hero == main.hero:
		main.online.swing()
	# lock on to the nearest person ahead (as players expect), otherwise punch where the camera looks
	var fwd := Vector3(sin(hero.cam_yaw + PI), 0, cos(hero.cam_yaw + PI))
	_face = atan2(fwd.x, fwd.z)
	var tgt = _target(2.6, 0.2, fwd)
	_tgt = tgt
	if tgt:
		var d: Vector3 = tgt.global_position - hero.global_position
		_face = atan2(d.x, d.z)


func _target(reach: float, min_dot: float, fwd: Vector3):
	var best = null
	var bd := reach
	for p in main.shootable_peds():
		if not is_instance_valid(p) or not p.visible or p.state == "dead" or p.state == "knocked":
			continue
		var d: Vector3 = p.global_position - hero.global_position
		if absf(d.y) > 1.2:
			continue
		d.y = 0.0
		var l := d.length()
		if l < bd and l > 0.05 and d.dot(fwd) / l > min_dot:
			bd = l
			best = p
	return best


func _hit() -> void:
	var fwd := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var p = null
	if _tgt != null and is_instance_valid(_tgt) and _tgt.visible and _tgt.state != "knocked" and _tgt.state != "dead":
		var d: Vector3 = _tgt.global_position - hero.global_position
		if absf(d.y) < 1.2:
			d.y = 0.0
			# the locked person is hit when within arm's reach, even if they walked half past the fist
			if d.length() < 1.45 and d.dot(fwd) > -0.2 * d.length():
				p = _tgt
	if p == null:
		p = _target(1.25, 0.35, fwd)
	if p == null:
		if main.online and main.online.punch(hero.global_position, fwd):
			landed += 1
		return
	landed += 1
	p.knock(fwd * 2.5)
	# knocked back off their feet rather than thrown into the air like a car hit
	p.vel = fwd * 2.4 + Vector3(0, 1.6, 0)
	main._play("punch", hero.global_position + fwd * 0.8 + Vector3(0, 1.4, 0))
	main.police.crime(1)
	for q in main.shootable_peds():
		if q != p and is_instance_valid(q) and q.has_method("flee") \
				and q.global_position.distance_to(hero.global_position) < 14.0:
			q.flee(hero.global_position)


func _feet() -> Array:
	var sk := layer.skel
	var out := []
	for n in ["LeftFoot", "RightFoot"]:
		var b := sk.find_bone(n)
		out.append(sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else Vector3.ZERO)
	return out


## the stance's feet onto the floor: lower the hips so the lower foot stands where the standing foot did, and
## bend the other leg so it does not dip under the floor
func _ground(ks: float, before: Array, dt: float) -> void:
	var sk := layer.skel
	var hip := sk.find_bone("Hips")
	if hip < 0 or before.size() < 2:
		return
	sk.force_update_all_bone_transforms()
	var now := _feet()
	var ankle := minf((before[0] as Vector3).y, (before[1] as Vector3).y)
	var low := minf((now[0] as Vector3).y, (now[1] as Vector3).y)
	var want := clampf(low - ankle, -0.25, 0.25)
	_floor_off = lerpf(_floor_off, want, 1.0 - exp(-14.0 * dt)) if _floor_off != 0.0 else want
	var u := (sk.global_transform.basis * Vector3(0, 0, 1)).length()
	var up := (sk.global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
	sk.set_bone_pose_position(hip, sk.get_bone_pose_position(hip) - up * ((_floor_off + STANCE_DROP) * ks / maxf(u, 1e-5)))
	sk.force_update_all_bone_transforms()
	# a fighter's stance: lead (left) foot forwards, rear foot back and out, the weight going forwards into the punch
	var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var r := f.cross(Vector3.UP)
	var push := 0.0
	if t >= 0.0:
		var frames := float(int(clip.b) - int(clip.a))
		var p := clampf(t * 30.0 * SPEED / maxf(float(clip.peak) * 1.6, 1.0), 0.0, 1.0)
		push = sin(p * PI) * (1.0 if t * 30.0 * SPEED < frames else 0.0)
	var base := hero.global_position + f * push * 0.06
	var targets := [base + f * 0.2 - r * 0.13, base - f * 0.2 + r * 0.13]
	var sides := ["Left", "Right"]
	for i in 2:
		var tg: Vector3 = targets[i]
		tg.y = (before[i] as Vector3).y
		var a := sk.find_bone(sides[i] + "UpLeg")
		var b := sk.find_bone(sides[i] + "Leg")
		var c := sk.find_bone(sides[i] + "Foot")
		if a < 0 or b < 0 or c < 0:
			continue
		var knee := sk.global_transform * sk.get_bone_global_pose(b).origin
		var out := -r if i == 0 else r
		RbSit.two_bone(sk, a, b, c, tg, knee + (f + out * 0.35).normalized() * 0.6, ks)
		# the soles flat on the floor as they stood, the rear foot turned out, as a fighter stands
		if i < _foot_basis.size():
			var gb: Basis = _foot_basis[i]
			RbSit.set_global_rot(sk, c, (Basis(up, -0.55) * gb) if i == 1 else (Basis(up, 0.15) * gb), ks)


## close both hands into fists while fighting
func _fist(k: float) -> void:
	var sk := layer.skel
	for side in ["Left", "Right"]:
		var idx := sk.find_bone(side + "HandIndex1")
		var pk := sk.find_bone(side + "HandPinky1")
		if idx < 0 or pk < 0:
			continue
		for fn in ["Index", "Middle", "Ring", "Pinky"]:
			for j in 3:
				var b := sk.find_bone(side + "Hand" + fn + str(j + 1))
				if b < 0:
					continue
				var top := (sk.get_bone_global_pose(idx).origin - sk.get_bone_global_pose(pk).origin).normalized()
				var gb := sk.get_bone_global_pose(b).basis.orthonormalized()
				# v232: mirrored on the left hand, where the same turn bent the fingers back instead of into the palm
				var want := Basis(top, [1.25, 1.5, 1.0][j] * (-1.0 if side == "Left" else 1.0)) * gb
				var parent := sk.get_bone_parent(b)
				var pg := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
				var local := Quaternion((pg.inverse() * want).orthonormalized())
				sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(local, k))
