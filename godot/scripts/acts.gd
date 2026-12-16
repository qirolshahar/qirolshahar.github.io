class_name Acts
extends RefCounted
## Short real captured actions for the hero, retargeted onto the Rocketbox skeleton from the CMU Graphics Lab
## Motion Capture Database (mocap.cs.cmu.edu): a boxing guard and eight straight punches, left and right
## (subject 143, "Punching"), and sitting down on a chair, sitting, and getting up again (subject 113).

static var ready := false
static var n := 0
static var nb := 0
static var bones: PackedStringArray
static var Q: PackedFloat32Array
static var HP: PackedFloat32Array
static var clips := {}
static var punches: Array = []     ## the punch clips in capture order (they alternate left and right)


static func load_data() -> bool:
	if ready:
		return true
	if not FileAccess.file_exists("res://mo/act.meta.dat"):
		return false
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://mo/act.meta.dat"))
	var buf := FileAccess.get_file_as_bytes("res://mo/act.f32.dat")
	if meta == null or buf.is_empty():
		push_warning("action capture data missing")
		return false
	n = int(meta.n)
	bones = PackedStringArray(meta.bones)
	nb = bones.size()
	Q = buf.slice(0, n * nb * 16).to_float32_array()
	HP = buf.slice(n * nb * 16, n * nb * 16 + n * 12).to_float32_array()
	clips = meta.clips
	punches = []
	var k := 0
	while clips.has("punch%d" % k):
		punches.append(clips["punch%d" % k])
		k += 1
	ready = Q.size() == n * nb * 4 and HP.size() == n * 3
	return ready


static func sit_ready() -> bool:
	return load_data() and clips.has("sit")


## how long getting up takes, and where the feet stand then from the seat's floor spot (seat frame: +z ahead)
static func sit_out_time(rate: float) -> float:
	var c: Dictionary = clips.sit
	return (float(int(c.b) - int(c.a)) - 1.0 - float(c.seat_to) + 3.0) / 30.0 / rate


static func sit_end_off() -> Vector3:
	var o: Array = (clips.sit.off as Array).back()
	return Vector3(float(o[0]), 0.0, float(o[1]))


## a bone's local rotation at a (fractional) frame
static func rot(f: float, b: int) -> Quaternion:
	var i := clampi(int(f), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var fr := clampf(f - float(i), 0.0, 1.0)
	var a := (i * nb + b) * 4
	var c := (j * nb + b) * 4
	var qa := Quaternion(Q[a], Q[a + 1], Q[a + 2], Q[a + 3]).normalized()
	var qb := Quaternion(Q[c], Q[c + 1], Q[c + 2], Q[c + 3]).normalized()
	return qa.slerp(qb, fr)


## the hips' position (skeleton units, in the Bip01 frame) at a (fractional) frame
static func hips(f: float) -> Vector3:
	var i := clampi(int(f), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var fr := clampf(f - float(i), 0.0, 1.0)
	return Vector3(HP[i * 3], HP[i * 3 + 1], HP[i * 3 + 2]).lerp(Vector3(HP[j * 3], HP[j * 3 + 1], HP[j * 3 + 2]), fr)


## Lays the clips over a skeleton, bone by bone, with a weight
class Layer:
	var skel: Skeleton3D
	var idx := PackedInt32Array()
	var hip := -1
	var k := 1.0

	func _init(s: Skeleton3D) -> void:
		skel = s
		for name in Acts.bones:
			idx.append(s.find_bone(name) if s else -1)
		if s:
			hip = s.find_bone("Hips")
			if hip >= 0:
				var p := s.get_bone_parent(hip)
				if p >= 0 and s.get_bone_name(p) == "Bip01" and s.get_bone_rest(p).origin.y > 10.0:
					k = s.get_bone_rest(p).origin.y / 89.518

	## set the listed database bones (all when empty) to frame f, blended by w (and per-bone scale ws)
	func apply(f: float, w: float, only: Array = [], ws: Dictionary = {}) -> void:
		if skel == null or w <= 0.0:
			return
		for b in Acts.nb:
			if not only.is_empty() and not only.has(b):
				continue
			var bi := idx[b]
			if bi < 0:
				continue
			var bw: float = w * float(ws.get(b, 1.0))
			var q := Acts.rot(f, b)
			if b == 2 and not only.is_empty() and not only.has(1):
				q = _chest_over_legs(f)
			skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(q, bw))

	## upper body only: on this rig the legs hang from the Spine bone, so the layer starts at Spine1, and the chest
	## is set so it keeps the capture's posture over the legs' hips: the capture's hips and Spine lean (not their
	## heading) carried up into Spine1. Without it a punch leans the whole body back off balance.
	func _chest_over_legs(f: float) -> Quaternion:
		var q1 := Acts.rot(f, 2)
		var sp := skel.find_bone("Spine") if hip >= 0 else -1
		if sp < 0:
			return q1
		var par := skel.get_bone_parent(hip)
		var pg := skel.get_bone_global_pose(par).basis.get_rotation_quaternion() if par >= 0 else Quaternion.IDENTITY
		var cur_h := (pg * skel.get_bone_pose_rotation(hip)).normalized()
		var cur_s := (cur_h * skel.get_bone_pose_rotation(sp)).normalized()
		var cap_h := (pg * Acts.rot(f, 0)).normalized()
		var d := (cap_h * cur_h.inverse()).normalized()
		var up := (skel.global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
		var pr := up * Vector3(d.x, d.y, d.z).dot(up)
		var tw := Quaternion(pr.x, pr.y, pr.z, d.w)
		var sw := d * tw.normalized().inverse() if tw.length_squared() > 1e-8 else Quaternion.IDENTITY
		var want := (sw * cur_h * Acts.rot(f, 1) * q1).normalized()
		return (cur_s.inverse() * want).normalized()

	func apply_hips(f: float, w: float) -> void:
		if skel == null or hip < 0 or w <= 0.0:
			return
		skel.set_bone_pose_position(hip, skel.get_bone_pose_position(hip).lerp(Acts.hips(f) * k, w))
