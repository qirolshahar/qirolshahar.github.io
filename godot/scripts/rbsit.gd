class_name RbSit
extends RefCounted
## Sitting down on a chair, sitting, and getting up again as captured for Microsoft Rocketbox (MIT), on the hero's own
## skeleton (res://mo/rb_moves.res, made by tools/rb_moves.gd). The person stands with their back to the seat, sits
## straight down onto it, rests with small shifts of weight, and stands up again a step in front of it.
##
## The interiors hold the hero (the character body) on the seat's floor spot; here the hips bone carries the clip's
## travel to and from the seat, measured from the seated hips, so the seated body is always right over that spot.
## The hips are raised or lowered onto this seat's height, and the legs are bent with two-bone IK so the feet stay
## where the capture puts them on the floor (a lower sofa does not push the feet through the floor).

const LIB := "res://mo/rb_moves.res"
const DOWN := "Sit down"
const IDLE := "Sit idle"
const UP := "Stand up"
const RATE := 1.0             ## the captured speed
const SEAT_GAP := 0.09        ## the hip joints over the seat's top when sitting on it (m)
const IDLE_FADE := 0.45       ## from the end of the sit-down into the sitting loop (s)

static var _lib: AnimationLibrary = null
static var _tried := false
## v231: sitting down and getting up captured from a real person in HDM05 (mo/hdm_moves.res, CC BY-SA 3.0, made by
## tools/hdm_moves.gd); the seated rest stays Rocketbox's. HDM_SIT=0 keeps the Rocketbox clips.
const HDM_LIB := "res://mo/hdm_moves.res"
static var _hdm: AnimationLibrary = null


static func ready() -> bool:
	if not _tried:
		_tried = true
		if OS.get_environment("MOVE_OLD") == "1" or OS.get_environment("RB_MOVES") == "0" \
				or OS.get_environment("RB_SIT") == "0":
			return false
		if ResourceLoader.exists(LIB):
			var lib := load(LIB) as AnimationLibrary
			if lib and lib.has_animation(DOWN) and lib.has_animation(IDLE) and lib.has_animation(UP):
				_lib = lib
				if OS.get_environment("HDM_SIT") != "0" and ResourceLoader.exists(HDM_LIB):
					_hdm = load(HDM_LIB) as AnimationLibrary
	return _lib != null


static func anim(n: String) -> Animation:
	if not ready():
		return null
	if _hdm and _hdm.has_animation(n):
		return _hdm.get_animation(n)
	return _lib.get_animation(n)


## how long getting up takes
static func out_time() -> float:
	return anim(UP).length / RATE if ready() else 0.0


## seated hips position (skeleton units, the clip's own frame) that a clip is measured from
static func _ref(n: String) -> Vector3:
	var a := anim(n)
	var tr := _hips_track(a)
	if tr < 0:
		return Vector3.ZERO
	match n:
		DOWN:
			return a.position_track_interpolate(tr, a.length)
		_:
			return a.position_track_interpolate(tr, 0.0)


static func _hips_track(a: Animation) -> int:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			return t
	return -1


var sk: Skeleton3D
var hips := -1
var legs := []                ## per side [up, knee, foot]
var _bones := {}              ## clip name -> Array of [track, bone, is_position]
var _refs := {}
var cur := ""                 ## the clip playing
var t := 0.0
var prev := ""                ## the clip being faded out of, and where it stood
var prev_t := 0.0
var fade := 0.0
var _fade_len := 0.3
var _fmap := {}               ## v232: the clips' finger poses carried over onto the hero's own hands


func _init(s: Skeleton3D) -> void:
	sk = s
	hips = s.find_bone("Hips")
	for side in ["Left", "Right"]:
		legs.append([s.find_bone(side + "UpLeg"), s.find_bone(side + "Leg"), s.find_bone(side + "Foot")])
	for n in [DOWN, IDLE, UP]:
		var a := anim(n)
		var list := []
		for tr in a.get_track_count():
			var bn := String(a.track_get_path(tr)).get_slice(":", 1)
			var bi := s.find_bone(bn)
			if bi < 0:
				continue
			list.append([tr, bi, a.track_get_type(tr) == Animation.TYPE_POSITION_3D])
		_bones[n] = list
		_refs[n] = _ref(n)
	if Loco.load_data():
		_fmap = Loco.finger_map(s)


## metres in the world per skeleton unit
func unit() -> float:
	return (sk.global_transform.basis * Vector3(0, 0, 1)).length()


## where the feet stand once the get-up has played, from the seat's floor spot (hero frame: +z ahead)
func end_off() -> Vector3:
	var a := anim(UP)
	var tr := _hips_track(a)
	var d: Vector3 = a.position_track_interpolate(tr, a.length) - (_refs[UP] as Vector3)
	# skeleton x: forwards (model +z), y: sideways (model +x), z: up
	return Vector3(d.y, 0.0, d.x) * unit()


## start a clip, fading from the one playing
func play(n: String, fade_len := 0.3) -> void:
	if n == cur:
		return
	prev = cur
	prev_t = t
	cur = n
	t = 0.0
	fade = 1.0 if prev != "" else 0.0
	_fade_len = fade_len


func step(dt: float) -> void:
	t += dt * RATE
	var a := anim(cur)
	if cur == IDLE:
		t = fmod(t, a.length)
	else:
		t = minf(t, a.length)
	if fade > 0.0:
		fade = maxf(fade - dt / _fade_len, 0.0)


func done() -> bool:
	return cur != IDLE and t >= anim(cur).length - 0.001


## lay the clip over the skeleton with weight w; floor_y: the floor under the hero; seat_h: the seat's top over it
## rot_only: the bones' turns alone (easing back into standing once the hero has been moved to the feet)
func apply(w: float, floor_y: float, seat_h: float, rot_only := false) -> void:
	if w <= 0.0 or cur == "":
		return
	var rots := {}
	var hp := _sample(cur, t, rots)
	if fade > 0.0 and prev != "":
		var rots2 := {}
		var hp2 := _sample(prev, prev_t, rots2)
		var k := fade * fade * (3.0 - 2.0 * fade)
		for b in rots:
			if rots2.has(b):
				rots[b] = (rots[b] as Quaternion).slerp(rots2[b], k)
		hp = hp.lerp(hp2, k)
	for b in rots:
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(rots[b], w))
	if hips < 0 or rot_only:
		return
	# how far down the clip is (0 standing .. 1 seated), and the lift that puts these hips on this seat
	var u := unit()
	var z_seat: float = (_refs[IDLE] as Vector3).z
	var down := clampf(hp.z / minf(z_seat, -1.0), 0.0, 1.0)
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips).lerp(hp, w))
	sk.force_update_all_bone_transforms()
	var xf := sk.global_transform
	var feet := []
	for l in legs:
		feet.append(xf * sk.get_bone_global_pose(l[2]).origin if l[2] >= 0 else Vector3.ZERO)
	var hips_y := (xf * sk.get_bone_global_pose(hips).origin).y
	# the seated hips' height as captured, against this seat's
	var seated_y := hips_y + (z_seat - hp.z) * u
	var lift := ((floor_y + seat_h + SEAT_GAP) - seated_y) * down * w
	if absf(lift) < 0.002:
		return
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + Vector3(0, 0, lift / u))
	sk.force_update_all_bone_transforms()
	# the feet back where they were: bend (or stretch) the legs to them, knees forwards
	var fwd := (xf.basis * Vector3(1, 0, 0)).normalized()
	for i in legs.size():
		var l: Array = legs[i]
		if l[0] < 0 or l[1] < 0 or l[2] < 0:
			continue
		var knee := xf * sk.get_bone_global_pose(l[1]).origin
		_two_bone(l[0], l[1], l[2], feet[i], knee + fwd * 0.5, 1.0)


func _sample(n: String, at: float, rots: Dictionary) -> Vector3:
	var a := anim(n)
	var hp := Vector3.ZERO
	var ref: Vector3 = _refs[n]
	for e in _bones[n]:
		if e[2]:
			if e[1] == hips:
				var p: Vector3 = a.position_track_interpolate(e[0], at)
				# travel measured from the seated hips (sideways and forwards), height as captured
				hp = Vector3(p.x - ref.x, p.y - ref.y, p.z)
		else:
			var q := a.rotation_track_interpolate(e[0], at)
			rots[e[1]] = _fmap[e[1]] if _fmap.has(e[1]) else q
	return hp


## two-bone IK on any skeleton: bones a (thigh / upper arm), b (shin / forearm) reaching c's origin to target_w, the
## middle joint bent towards pole_w (world)
static func two_bone(sk: Skeleton3D, a: int, b: int, c: int, target_w: Vector3, pole_w: Vector3, w: float) -> void:
	if a < 0 or b < 0 or c < 0 or w <= 0.0:
		return
	var inv := sk.global_transform.affine_inverse()
	var T := inv * target_w
	var P := inv * pole_w
	var A := sk.get_bone_global_pose(a).origin
	var B := sk.get_bone_global_pose(b).origin
	var C := sk.get_bone_global_pose(c).origin
	var lab := A.distance_to(B)
	var lbc := B.distance_to(C)
	var at := T - A
	var lat := clampf(at.length(), absf(lab - lbc) + 0.01, (lab + lbc) * 0.999)
	var ad := at.normalized()
	var cos_a := clampf((lab * lab + lat * lat - lbc * lbc) / (2.0 * lab * lat), -1.0, 1.0)
	var perp := (P - A) - ad * (P - A).dot(ad)
	if perp.length() < 0.001:
		return
	perp = perp.normalized()
	var E := A + (ad * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * lab
	var Tc := A + ad * lat
	var ga := sk.get_bone_global_pose(a).basis.orthonormalized()
	set_global_rot(sk, a, Basis(Quaternion((B - A).normalized(), (E - A).normalized())) * ga, w)
	sk.force_update_all_bone_transforms()
	var B2 := sk.get_bone_global_pose(b).origin
	var C2 := sk.get_bone_global_pose(c).origin
	var gb := sk.get_bone_global_pose(b).basis.orthonormalized()
	set_global_rot(sk, b, Basis(Quaternion((C2 - B2).normalized(), (Tc - B2).normalized())) * gb, w)
	sk.force_update_all_bone_transforms()


static func set_global_rot(sk: Skeleton3D, bone: int, gb: Basis, w: float) -> void:
	var parent := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := Quaternion((pg.inverse() * gb).orthonormalized())
	sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone).slerp(local, w))


func _two_bone(a: int, b: int, c: int, target_w: Vector3, pole_w: Vector3, w: float) -> void:
	RbSit.two_bone(sk, a, b, c, target_w, pole_w, w)
