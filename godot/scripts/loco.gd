class_name Loco
extends RefCounted
## Movement from the people models' own motion-capture clips (CMU motion capture retargeted onto the Rocketbox
## skeleton by Ara 3D Gen, see assets/ASSET-CREDITS.md): standing, walking, running and sprinting blended by speed
## with both feet kept in step, walking backwards and sideways while aiming, and a jump in three parts (crouch and
## push off, the body in the air, the landing). The clips are read once from one person model and baked to 30 fps.

const SRC := "res://assets/people/rb_m07.glb"
const FPS := 30.0
const CLIPS := ["Idle", "Look around", "Talk with gestures", "Walk", "Slouch walk", "Run", "Walk backwards", "Strafe left", "Strafe right",
	"Jump start", "Jump (in air)", "Jump land", "Running jump"]
## the bones that the people in the street use (cheaper); the player uses every bone the clips move
const LITE := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm",
	"LeftHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightShoulder", "RightArm", "RightForeArm",
	"RightHand", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
## a sprint: the run's swing made bigger around its average pose
const SPRINT_GAIN := {"LeftUpLeg": 1.3, "RightUpLeg": 1.3, "LeftLeg": 1.15, "RightLeg": 1.15, "LeftArm": 1.3,
	"RightArm": 1.3, "LeftForeArm": 1.1, "RightForeArm": 1.1}

static var ready := false
static var bones := PackedStringArray()
static var nb := 0
static var clips := {}        ## name -> {n, len, rot: PackedFloat32Array, hp: PackedVector3Array, speed, ph0}
static var lite := PackedInt32Array()
static var run_mean: Array = []
static var gain := PackedFloat32Array()
static var hips_b := -1
## v136: the player's walk and run made looser: each bone's swing around the cycle's own average pose is made
## bigger (the pelvis turns and tips more, the chest counter-turns, the collarbones and arms swing freely, the
## elbows give), the legs and the head stay as captured
const LOOSE := {"Hips": 1.3, "Spine": 1.0, "Spine1": 0.95, "Spine2": 0.85, "Neck": 0.9, "Head": 0.85,
	"LeftShoulder": 1.15, "RightShoulder": 1.15, "LeftArm": 1.0, "RightArm": 1.0, "LeftForeArm": 1.2,
	"RightForeArm": 1.2, "LeftHand": 1.25, "RightHand": 1.25}
## v102: idle, walk, run and sprint come from the Rocketbox library's own capture (mo/rb_moves.res, MIT), made on
## this very skeleton; MOVE_OLD=1 or RB_MOVES=0 keeps the older clips
static var rb := false
const RB_LIB := "res://mo/rb_moves.res"
const RB_CLIPS := ["Idle", "Walk", "Run", "Sprint"]


static func load_data() -> bool:
	if ready:
		return true
	var sc := load(SRC) as PackedScene
	if sc == null:
		return false
	var inst := sc.instantiate() as Node3D
	var ap := _find_ap(inst)
	var sk := Hero._find_skel(inst)
	if ap == null or sk == null or not ap.has_animation("Run"):
		inst.free()
		return false
	# the bones: every bone with a rotation track in the run
	var run := ap.get_animation("Run")
	for t in run.get_track_count():
		if run.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var bn := String(run.track_get_path(t).get_concatenated_subnames())
			if sk.find_bone(bn) >= 0 and not bones.has(bn):
				bones.append(bn)
	nb = bones.size()
	hips_b = bones.find("Hips")
	for n in LITE:
		var k := bones.find(n)
		if k >= 0:
			lite.append(k)
	for b in nb:
		gain.append(float(SPRINT_GAIN.get(bones[b], 1.0)))
	# skeleton space -> model space, and model units -> metres as the game sizes people (1.66 m head to toe)
	var xf := Car._rel_xform(sk, inst)
	var up_s := (xf.basis.inverse() * Vector3.UP).normalized()
	var hy := (xf * sk.get_bone_global_rest(sk.find_bone("Head")).origin).y
	var ty := (xf * sk.get_bone_global_rest(sk.find_bone("LeftToeBase")).origin).y
	var metres := 1.66 / maxf(hy - ty, 0.0001)
	for name in CLIPS:
		if not ap.has_animation(name):
			continue
		clips[name] = _bake(ap.get_animation(name), sk, xf, up_s, metres)
	if not _rb_moves(sk, xf, up_s, metres):
		_real_loops(sk, xf, up_s, metres)
	else:
		_style_walk(sk, xf, up_s, metres)
	_hdm_jumps(sk, xf, up_s, metres)
	_hdm_walk(sk, xf, up_s, metres)
	inst.free()
	_qomat()
	# the run's average pose, for the sprint
	var rc: Dictionary = clips["Run"]
	for b in nb:
		var acc := Vector4.ZERO
		var ref := rot(rc, 0, b)
		for f in int(rc.n):
			var q := rot(rc, f, b)
			if q.dot(ref) < 0.0:
				q = -q
			acc += Vector4(q.x, q.y, q.z, q.w)
		acc = acc.normalized()
		run_mean.append(Quaternion(acc.x, acc.y, acc.z, acc.w))
	for name in ["Walk", "WalkB", "WalkC", "Run"]:
		if clips.has(name):
			clips[name]["mean"] = mean_pose(clips[name])
	ready = clips.has("Idle") and clips.has("Walk")
	return ready


## v161: the stand, the walks and the runs worked over (tools/qahramon/qomat.gd): upright, knees straight when they
## carry, soles on the ground, arms hanging, left and right alike. One set for the library's people, one fitted to
## the hero's own legs (own_clips). QOMAT=0 plays the capture as it was.
static var own_clips := {}
const OWN_PACE := {"Walk": 1.08, "WalkB": 1.08, "WalkC": 1.08, "Run": 1.07, "Sprint": 1.19}

static func _qomat() -> void:
	own_clips = clips
	const FILE := "res://mo/qomat.dat"
	if not rb or OS.get_environment("QOMAT") == "0" or not FileAccess.file_exists(FILE):
		return
	var fa := FileAccess.open_compressed(FILE, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var d = fa.get_var() if fa else null
	if not d is Dictionary or d.get("bones") != bones:
		push_warning("qomat.dat does not fit the clips: make it again")
		return
	own_clips = clips.duplicate()
	own_clips.merge(d.hero, true)
	# measured with the foot lock off: his planted foot runs back quicker than the clip's own speed says, most of all
	# sprinting (3.7 steps a second): longer, calmer steps
	for k: String in OWN_PACE:
		if own_clips.has(k):
			own_clips[k].speed = float(own_clips[k].speed) * float(OWN_PACE[k])
	clips.merge(d.lib, true)


static func mean_pose(c: Dictionary) -> Array:
	var out := []
	for b in nb:
		var acc := Vector4.ZERO
		var ref := rot(c, 0, b)
		for f in int(c.n):
			var q := rot(c, f, b)
			if q.dot(ref) < 0.0:
				q = -q
			acc += Vector4(q.x, q.y, q.z, q.w)
		acc = acc.normalized()
		out.append(Quaternion(acc.x, acc.y, acc.z, acc.w))
	return out


## a pose's swing around the clip's average, made g times bigger
static func amp(c: Dictionary, b: int, q: Quaternion, g: float) -> Quaternion:
	if g == 1.0 or not c.has("mean"):
		return q
	var m: Quaternion = c.mean[b]
	var d := (m.inverse() * q).normalized()
	if d.w < 0.0:
		d = -d
	var a := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	if a < 0.0001:
		return q
	return (m * Quaternion(d.get_axis().normalized(), a * g)).normalized()


static func _rb_moves(sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> bool:
	if OS.get_environment("MOVE_OLD") == "1" or OS.get_environment("RB_MOVES") == "0" or not ResourceLoader.exists(RB_LIB):
		return false
	var lib := load(RB_LIB) as AnimationLibrary
	if lib == null:
		return false
	for name in RB_CLIPS:
		if not lib.has_animation(name):
			return false
	for name in RB_CLIPS:
		clips[name] = _bake(lib.get_animation(name), sk, xf, up_s, metres)
	rb = true
	return true


## v132: a second way of walking for the player, the 100STYLE "Neutral" walk (CC BY 4.0, already in mo/mm2), kept
## beside the Rocketbox walk so the hero's gait drifts between the two people's walks and is never one loop
static func _style_walk(sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> void:
	if OS.get_environment("WALK_STYLE") == "0" or not clips.has("Walk") or not Mocap.load_data():
		return
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://mo/mm2.meta.dat"))
	if meta == null or not (meta as Dictionary).has("loops") or not meta.loops.has("Walk"):
		return
	var r: Array = meta.loops["Walk"]
	var a := int(r[0])
	var n := int(r[1]) - a
	var old: Dictionary = clips["Walk"]
	var rotd := PackedFloat32Array()
	rotd.resize(n * nb * 4)
	var hp := PackedVector3Array()
	hp.resize(n)
	var map := PackedInt32Array()
	for b in nb:
		map.append(Mocap.bones.find(bones[b]))
	for f in n:
		var of := int(float(f) / float(n) * float(old.n)) % int(old.n)
		for b in nb:
			var q: Quaternion = Mocap.pose(a + f, 0.0, map[b]) if map[b] >= 0 else rot(old, of, b)
			var o := (f * nb + b) * 4
			rotd[o] = q.x
			rotd[o + 1] = q.y
			rotd[o + 2] = q.z
			rotd[o + 3] = q.w
		var i3 := (a + f) * 3
		hp[f] = Vector3(Mocap.HP[i3], Mocap.HP[i3 + 1], Mocap.HP[i3 + 2])
	# the same mean place for the hips as the Rocketbox walk, so the blend neither drifts nor bobs
	var mean := Vector3.ZERO
	for f in n:
		mean += hp[f]
	mean /= float(n)
	var omean := Vector3.ZERO
	for v in (old.hp as PackedVector3Array):
		omean += v
	omean /= float(old.n)
	for f in n:
		hp[f] += omean - mean
	var c := {"n": n, "len": float(n) / FPS, "rot": rotd, "hp": hp, "speed": 0.0, "ph0": 0.0}
	_measure(c, sk, xf, metres)
	if c.speed < 0.5:
		return
	clips["WalkB"] = c


## v231: the standing jump captured from a real person (HDM05, CC BY-SA 3.0, mo/hdm_moves.res): the knees bend and
## push off, the legs gather in the air, and the landing is taken in the knees. The fingers keep the old clips' curl.
## HDM_JUMP=0 keeps the old clips.
static var hdm_jump := false
const HDM_LIB := "res://mo/hdm_moves.res"

static func _hdm_jumps(sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> void:
	if OS.get_environment("HDM_JUMP") == "0" or not ResourceLoader.exists(HDM_LIB):
		return
	var lib := load(HDM_LIB) as AnimationLibrary
	if lib == null:
		return
	for name in ["Jump start", "Jump (in air)", "Jump land"]:
		if not lib.has_animation(name) or not clips.has(name):
			return
	for name in ["Jump start", "Jump (in air)", "Jump land"]:
		var a := lib.get_animation(name)
		var moved := {}
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				moved[String(a.track_get_path(t).get_concatenated_subnames())] = true
		var old: Dictionary = clips[name]
		var c := _bake(a, sk, xf, up_s, metres)
		var r: PackedFloat32Array = c.rot
		for f in int(c.n):
			var of := mini(int(float(f) / float(c.n) * float(old.n)), int(old.n) - 1)
			for b in nb:
				if moved.has(bones[b]):
					continue
				var q := rot(old, of, b)
				var o := (f * nb + b) * 4
				r[o] = q.x
				r[o + 1] = q.y
				r[o + 2] = q.z
				r[o + 3] = q.w
		c.rot = r
		clips[name] = c
	hdm_jump = true


## v231: a third person's walk for the player (HDM05, one steady stride closed into a loop), mixed into the second
## walk so the hero's gait drifts between three real people's walks. HDM_WALK=0 leaves it out.
static func _hdm_walk(sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> void:
	if OS.get_environment("HDM_WALK") == "0" or not clips.has("WalkB") or not ResourceLoader.exists(HDM_LIB):
		return
	var lib := load(HDM_LIB) as AnimationLibrary
	if lib == null or not lib.has_animation("WalkC"):
		return
	var a := lib.get_animation("WalkC")
	var moved := {}
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			moved[String(a.track_get_path(t).get_concatenated_subnames())] = true
	var old: Dictionary = clips["Walk"]
	var c := _bake(a, sk, xf, up_s, metres)
	var r: PackedFloat32Array = c.rot
	for f in int(c.n):
		var of := int(float(f) / float(c.n) * float(old.n)) % int(old.n)
		for b in nb:
			if moved.has(bones[b]):
				continue
			var q := rot(old, of, b)
			var o := (f * nb + b) * 4
			r[o] = q.x
			r[o + 1] = q.y
			r[o + 2] = q.z
			r[o + 3] = q.w
	c.rot = r
	# the same mean place for the hips as the first walk, so the blend neither drifts nor bobs
	var hp: PackedVector3Array = c.hp
	var mean := Vector3.ZERO
	for v in hp:
		mean += v
	mean /= float(hp.size())
	var omean := Vector3.ZERO
	for v in (old.hp as PackedVector3Array):
		omean += v
	omean /= float(old.n)
	for f in hp.size():
		hp[f] += omean - mean
	c.hp = hp
	_measure(c, sk, xf, metres)
	if c.speed < 0.5:
		return
	clips["WalkC"] = c


## v232: the hero's hands (the Rocketbox hand fitted onto his wrists, v12) are not the clips' source hands, so the
## clips' finger turns are not laid on them: the fingers keep their own rest, which is modelled relaxed and a little
## bent, and the fists and the gun grip close them. Keyed by this skeleton's bone index; empty for the
## Rocketbox people, whose hands are the source's. FINGER_FIX=0 lays the clips' turns on as before.
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
static var src_rest: Dictionary = {}

static func finger_map(s: Skeleton3D) -> Dictionary:
	var out := {}
	if s == null or OS.get_environment("FINGER_FIX") == "0":
		return out
	if s.find_bone("LeftForeArmTwist2") >= 0:
		return out   # v152: the hero's new hands have the library's own finger axes: every joint moves as recorded
	if src_rest.is_empty():
		var sc := load(SRC) as PackedScene
		if sc == null:
			return out
		var inst := sc.instantiate()
		var sk := Hero._find_skel(inst)
		if sk:
			for i in sk.get_bone_count():
				src_rest[sk.get_bone_name(i)] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
		inst.free()
	var differs := false
	for bi in s.get_bone_count():
		var n := s.get_bone_name(bi)
		var fing := false
		for f in FINGERS:
			if n.contains("Hand" + f):
				fing = true
		if not fing or not src_rest.has(n):
			continue
		var rh := s.get_bone_rest(bi).basis.get_rotation_quaternion()
		if rh.angle_to(src_rest[n]) > 0.05:
			differs = true
		out[bi] = rh
	return out if differs else {}


## a critically damped spring (no overshoot): the weight eases in and out instead of starting at full rate
static func ease_to(x: float, v: float, target: float, halflife: float, dt: float) -> Vector2:
	var y := 1.3863 / maxf(halflife, 0.001)
	var j0 := x - target
	var j1 := v + j0 * y
	var e := exp(-y * dt)
	return Vector2(e * (j0 + j1 * dt) + target, e * (v - j1 * y * dt))


## v76: the walk, the run and the standing idle come from real capture loops (CMU subject 104, 100STYLE idle),
## the same people's movement the player's motion matching uses; bones the capture lacks keep the old clip
static func _real_loops(sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> void:
	if OS.get_environment("MOVE_OLD") == "1" or not Mocap.load_data():
		return
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://mo/mm2.meta.dat"))
	if meta == null or not (meta as Dictionary).has("loops"):
		return
	var shift := Vector3.ZERO      ## the capture keeps the feet under the body's centre; move the other clips to match
	var first := true
	for name in meta.loops:
		# Retain the rig-native run. The alternate loop flips the ankles by up to 172 degrees in one frame.
		if name=="Run" or not clips.has(name):
			continue
		var r: Array = meta.loops[name]
		var a := int(r[0])
		var n := int(r[1]) - a
		var old: Dictionary = clips[name]
		var rotd := PackedFloat32Array()
		rotd.resize(n * nb * 4)
		var hp := PackedVector3Array()
		hp.resize(n)
		var map := PackedInt32Array()
		for b in nb:
			map.append(Mocap.bones.find(bones[b]))
		for f in n:
			var of := int(float(f) / float(n) * float(old.n)) % int(old.n)
			for b in nb:
				var q: Quaternion = Mocap.pose(a + f, 0.0, map[b]) if map[b] >= 0 else rot(old, of, b)
				var o := (f * nb + b) * 4
				rotd[o] = q.x
				rotd[o + 1] = q.y
				rotd[o + 2] = q.z
				rotd[o + 3] = q.w
			var i3 := (a + f) * 3
			hp[f] = Vector3(Mocap.HP[i3], Mocap.HP[i3 + 1], Mocap.HP[i3 + 2])
		var mean := Vector3.ZERO
		for f in n:
			mean += hp[f]
		mean /= float(n)
		if first:
			first = false
			shift = mean - up_s * mean.dot(up_s)
			for k in clips:
				var ch: PackedVector3Array = clips[k].hp
				for f in ch.size():
					ch[f] += shift
				clips[k].hp = ch
		var c := {"n": n, "len": float(n) / FPS, "rot": rotd, "hp": hp, "speed": 0.0, "ph0": 0.0}
		_measure(c, sk, xf, metres)
		clips[name] = c


static func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for ch in n.get_children():
		var r := _find_ap(ch)
		if r:
			return r
	return null


static func _bake(a: Animation, sk: Skeleton3D, xf: Transform3D, up_s: Vector3, metres: float) -> Dictionary:
	var n := maxi(int(round(a.length * FPS)), 2)
	var tr := PackedInt32Array()
	tr.resize(nb)
	tr.fill(-1)
	var ptr := -1
	for t in a.get_track_count():
		var bn := String(a.track_get_path(t).get_concatenated_subnames())
		var k := bones.find(bn)
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and k >= 0:
			tr[k] = t
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and bn == "Hips":
			ptr = t
	var rotd := PackedFloat32Array()
	rotd.resize(n * nb * 4)
	var hp := PackedVector3Array()
	hp.resize(n)
	var hb := sk.find_bone("Hips")
	for f in n:
		var time := minf(f / FPS, a.length)
		for b in nb:
			var q: Quaternion
			if tr[b] >= 0:
				q = a.rotation_track_interpolate(tr[b], time).normalized()
			else:
				q = sk.get_bone_rest(sk.find_bone(bones[b])).basis.get_rotation_quaternion()
			var o := (f * nb + b) * 4
			rotd[o] = q.x
			rotd[o + 1] = q.y
			rotd[o + 2] = q.z
			rotd[o + 3] = q.w
		hp[f] = a.position_track_interpolate(ptr, time) if ptr >= 0 else sk.get_bone_rest(hb).origin
	# keep the hips' sway and bob but not any drift: take the clip's average sideways/forward offset away
	var mean := Vector3.ZERO
	for f in n:
		mean += hp[f]
	mean /= float(n)
	var flat := mean - up_s * mean.dot(up_s)
	for f in n:
		hp[f] -= flat
	var c := {"n": n, "len": a.length, "rot": rotd, "hp": hp, "speed": 0.0, "ph0": 0.0}
	_measure(c, sk, xf, metres)
	return c


## how fast the clip moves over the ground (the planted foot's speed backwards) and where the left foot lands
static func _measure(c: Dictionary, sk: Skeleton3D, xf: Transform3D, metres: float) -> void:
	var n: int = c.n
	var feet := [sk.find_bone("LeftFoot"), sk.find_bone("RightFoot")]
	var fwd := []
	var hgt := []
	for fi in 2:
		var zs := PackedFloat32Array()
		var ys := PackedFloat32Array()
		for f in n:
			var p := xf * _fk(c, f, sk, feet[fi]) * metres
			zs.append(p.z)
			ys.append(p.y)
		fwd.append(zs)
		hgt.append(ys)
	var vs := 0.0
	var cnt := 0
	var land := -1
	for fi in 2:
		var h: PackedFloat32Array = hgt[fi]
		var z: PackedFloat32Array = fwd[fi]
		var lo := 1e9
		for v in h:
			lo = minf(lo, v)
		for f in n:
			var on := h[f] < lo + 0.035
			if on:
				var dz := z[(f + 1) % n] - z[(f - 1 + n) % n]
				vs += -dz * FPS * 0.5
				cnt += 1
				if fi == 0 and land < 0 and not (h[(f - 1 + n) % n] < lo + 0.035):
					land = f
	c.speed = maxf(vs / maxi(cnt, 1), 0.0)
	c.ph0 = float(maxi(land, 0)) / float(n)


## forward kinematics of one bone in skeleton space for frame f
static func _fk(c: Dictionary, f: int, sk: Skeleton3D, bone: int) -> Vector3:
	var chain := []
	var b := bone
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var g := Transform3D()
	for bi in chain:
		var k := bones.find(sk.get_bone_name(bi))
		var q: Quaternion = rot(c, f, k) if k >= 0 else sk.get_bone_rest(bi).basis.get_rotation_quaternion()
		var o: Vector3 = (c.hp as PackedVector3Array)[f] if sk.get_bone_name(bi) == "Hips" else sk.get_bone_rest(bi).origin
		g = g * Transform3D(Basis(q), o)
	return g.origin


static func rot(c: Dictionary, f: int, b: int) -> Quaternion:
	var r: PackedFloat32Array = c.rot
	var o := (f * nb + b) * 4
	return Quaternion(r[o], r[o + 1], r[o + 2], r[o + 3])


## a looping clip at phase ph (0..1)
static func loop_q(c: Dictionary, ph: float, b: int) -> Quaternion:
	var n: int = c.n
	var x := fposmod(ph, 1.0) * n
	var f0 := int(x) % n
	var f1 := (f0 + 1) % n
	var qa := rot(c, f0, b)
	var qb := rot(c, f1, b)
	return qa.slerp(qb, x - floorf(x))


## a clip played once, at time t (seconds), held at its ends
static func once_q(c: Dictionary, t: float, b: int) -> Quaternion:
	var n: int = c.n
	var x := clampf(t * FPS, 0.0, float(n - 1))
	var f0 := int(x)
	var f1 := mini(f0 + 1, n - 1)
	return rot(c, f0, b).slerp(rot(c, f1, b), x - float(f0))


static func loop_hp(c: Dictionary, ph: float) -> Vector3:
	var n: int = c.n
	var x := fposmod(ph, 1.0) * n
	var f0 := int(x) % n
	var hp: PackedVector3Array = c.hp
	return hp[f0].lerp(hp[(f0 + 1) % n], x - floorf(x))


static func once_hp(c: Dictionary, t: float) -> Vector3:
	var n: int = c.n
	var x := clampf(t * FPS, 0.0, float(n - 1))
	var f0 := int(x)
	var hp: PackedVector3Array = c.hp
	return hp[f0].lerp(hp[mini(f0 + 1, n - 1)], x - float(f0))


static func sprint_q(b: int, q: Quaternion, k: float) -> Quaternion:
	var g := 1.0 + (gain[b] - 1.0) * k
	if g == 1.0:
		return q
	var m: Quaternion = run_mean[b]
	var d := (m.inverse() * q).normalized()
	if d.w < 0.0:
		d = -d
	var a := 2.0 * acos(clampf(d.w, -1.0, 1.0))
	if a < 0.0001:
		return q
	return (m * Quaternion(d.get_axis().normalized(), a * g)).normalized()


## Plays the clips on one skeleton.
class Player:
	var skel: Skeleton3D
	var lib: Dictionary = Loco.clips
	var idx := PackedInt32Array()
	var use := PackedInt32Array()
	var hips := -1
	var walk: Dictionary
	var phase := 0.0
	var idle_t := 0.0
	var attention_time := 0.0
	var idle_delay := 3.0
	var speaking := false
	var gesture_weight := 0.0
	var gesture_t := 0.0
	var expression := 1.0
	var w_move := 0.0
	var w_run := 0.0
	var sprint := 0.0
	var side := Vector2.ZERO       ## while aiming: x right, y back, how much of the walk is sideways/backwards
	# the jump: 0 none, 1 crouching to push off, 2 in the air from standing, 3 a running leap; then the landing
	var jump := 0
	var jump_t := 0.0
	var air_w := 0.0
	var air_k := 2
	var land_t := 9.0
	var land_w := 0.0
	var settling := false     ## the knees giving after a run, not a landing: the feet stay planted
	var land_amt := 0.0
	var weight := 1.0
	## v132 (the player only): a second walk to drift towards, and weights that ease in and out
	var walk_b: Dictionary = {}
	var w_style := 0.0
	var walk_c: Dictionary = {}     ## v231: the third walk, mixed into the second
	var w_c := 0.0
	var style_t := 0.0
	var smooth := false
	var _v_move := 0.0
	var _v_run := 0.0
	var _v_spr := 0.0
	var lg := PackedFloat32Array()   ## v136: how much looser each bone swings (the player only)
	var fmap := {}                   ## v232: finger poses carried over onto the hero's own hands

	func _init(s: Skeleton3D, full: bool, walk_name := "Walk") -> void:
		skel = s
		# the hero's skeleton alone has these: his own set, the loose swing already worked in
		var own := s.find_bone("LeftForeArmTwist2") >= 0 and Loco.own_clips != Loco.clips
		if own:
			lib = Loco.own_clips
		for b in Loco.nb:
			idx.append(s.find_bone(Loco.bones[b]))
		var set_: PackedInt32Array = Loco.lite
		if full:
			set_ = PackedInt32Array(range(Loco.nb))
		for b in set_:
			if idx[b] >= 0:
				use.append(b)
		hips = idx[Loco.hips_b] if Loco.hips_b >= 0 else -1
		walk = lib.get(walk_name, lib["Walk"])
		if full:
			fmap = Loco.finger_map(s)
			walk_b = lib.get("WalkB", {})
			walk_c = lib.get("WalkC", {})
			smooth = true
			if OS.get_environment("LOOSE") != "0" and not own:
				for b in Loco.nb:
					lg.append(float(Loco.LOOSE.get(Loco.bones[b], 1.0)))
		phase = randf()
		idle_t = randf() * float(lib["Idle"].len)
		idle_delay=2.8+fmod(s.get_instance_id()%171,7.9)

	## A seated or externally held actor must not inherit a running, jumping,
	## landing or side-step pose. Keep the idle take's phase (breathing) alive.
	func stop_motion() -> void:
		w_move=0.0
		w_run=0.0
		sprint=0.0
		side=Vector2.ZERO
		jump=0
		jump_t=0.0
		air_w=0.0
		land_t=9.0
		land_w=0.0
		land_amt=0.0
		settling=false
		attention_time=0.0
		gesture_weight=0.0
		_pose(0.0,0.0)


	## crouch and push off (the caller lifts the body after `crouch` seconds), or leap straight from a run
	func start_jump(running: bool) -> void:
		jump = 3 if running else 1
		jump_t = 0.0
		land_w = 0.0

	## the body has left the ground without a jump (stepped off an edge)
	func falling() -> void:
		if jump == 0:
			jump = 2
			jump_t = 0.35

	func landed(hard: float) -> void:
		if jump == 0:
			return
		var was := jump
		jump = 0
		settling = false
		land_t = 0.05 if was == 3 else 0.0
		land_amt = clampf(hard, 0.25, 1.0)
		land_w = land_amt

	## pulling up from a run: the knees give a little, as on a landing, without the jump
	func settle(amt: float) -> void:
		if jump != 0 or land_w > amt:
			return
		land_t = 0.18
		land_amt = amt
		land_w = amt
		settling = true

	## speed: metres per second over the ground; up_v: vertical speed in the air
	func tick(dt: float, speed: float, on_floor: bool, up_v := 0.0) -> void:
		if not Loco.ready:
			return
		var run: Dictionary = lib["Run"]
		var vw: float = walk.speed
		var vr: float = run.speed
		# how much is walking, running, sprinting
		var wlen: float = walk.len
		if not walk_b.is_empty():
			# which of the two walks: drifts slowly, a little more of the second one when strolling
			style_t += dt
			var st := 0.33 + 0.2 * sin(style_t * 0.13 + 0.7) + 0.1 * sin(style_t * 0.047 + 2.1) \
				+ 0.12 * (1.0 - smoothstep(0.9, 1.5, speed))
			if OS.get_environment("QSTYLE") != "":
				st = float(OS.get_environment("QSTYLE"))
			w_style = lerpf(w_style, clampf(st, 0.0, 1.0), 1.0 - exp(-0.8 * dt))
			var vb := float(walk_b.speed)
			var lb := float(walk_b.len)
			if not walk_c.is_empty():
				# within the second walk: which of two people, on its own slower drift
				var sc := 0.5 + 0.35 * sin(style_t * 0.071 + 1.3) + 0.15 * sin(style_t * 0.029 + 0.4)
				if OS.get_environment("QSTYLE_C") != "":
					sc = float(OS.get_environment("QSTYLE_C"))
				w_c = lerpf(w_c, clampf(sc, 0.0, 1.0), 1.0 - exp(-0.8 * dt))
				vb = lerpf(vb, float(walk_c.speed), w_c)
				lb = lerpf(lb, float(walk_c.len), w_c)
			vw = lerpf(vw, vb, w_style)
			wlen = lerpf(wlen, lb, w_style)
		var mv := clampf(speed / 0.5, 0.0, 1.0)
		var rk := clampf((speed - vw * 1.15) / (vr * 0.85 - vw * 1.15), 0.0, 1.0)
		rk = rk * rk * (3.0 - 2.0 * rk)
		var sk_ := clampf((speed - vr * 1.05) / (vr * 0.5), 0.0, 1.0)
		if smooth:
			var e := Loco.ease_to(w_move, _v_move, mv, 0.09, dt)
			w_move = clampf(e.x, 0.0, 1.0)
			_v_move = e.y
			e = Loco.ease_to(w_run, _v_run, rk, 0.12, dt)
			w_run = clampf(e.x, 0.0, 1.0)
			_v_run = e.y
			e = Loco.ease_to(sprint, _v_spr, sk_, 0.16, dt)
			sprint = clampf(e.x, 0.0, 1.0)
			_v_spr = e.y
		else:
			w_move = lerpf(w_move, mv, 1.0 - exp(-10.0 * dt))
			w_run = lerpf(w_run, rk, 1.0 - exp(-8.0 * dt))
			sprint = lerpf(sprint, sk_, 1.0 - exp(-6.0 * dt))
		# one phase for every gait: the cycle's natural length at its natural speed, scaled to the real speed
		var spr: Dictionary = lib.get("Sprint", {})
		var cyc := lerpf(wlen, float(run.len), w_run)
		var nat := lerpf(vw, vr * (1.0 + 0.3 * sprint), w_run)
		if not spr.is_empty():
			cyc = lerpf(wlen, lerpf(float(run.len), float(spr.len), sprint), w_run)
			nat = lerpf(vw, lerpf(vr, maxf(float(spr.speed), vr), sprint), w_run)
		var rate := clampf(speed / maxf(nat, 0.1), 0.55, 1.7) if speed > 0.25 else 0.6
		phase = fposmod(phase + dt * rate / cyc, 1.0)
		idle_t = fmod(idle_t + dt, float(lib["Idle"].len))
		# the jump's parts
		var air_target := 0.0
		match jump:
			1:
				jump_t += dt
				air_target = 1.0
				if not on_floor:
					jump = 2
					jump_t = 0.0
				elif jump_t > 0.5:
					jump = 0            # never left the ground (held back): stand up again
			2:
				jump_t += dt
				air_target = 1.0
			3:
				jump_t += dt
				air_target = 1.0
				if on_floor and jump_t > 0.45:
					landed(0.3)
		air_w = lerpf(air_w, air_target, 1.0 - exp(-(22.0 if air_target > 0.0 else 14.0) * dt))
		if jump > 0:
			air_k = jump
		land_t += dt
		var lc: Dictionary = lib.get("Jump land", {})
		if not lc.is_empty():
			var land_len := float(lc.len) * (0.55 if speed > 1.0 else 0.9)
			land_w = land_amt * clampf(1.0 - land_t / land_len, 0.0, 1.0) if land_t < land_len else 0.0
		if speed>0.15 or not on_floor or speaking:
			attention_time=move_toward(attention_time,0.0,dt*7.0)
			idle_delay=maxf(idle_delay,2.6)
		elif idle_delay>0.0:
			idle_delay-=dt
		else:
			attention_time+=dt
			if attention_time>=6.0:
				attention_time=0.0
				idle_delay=6.0+fmod(idle_t*1.71,9.0)
		gesture_weight=move_toward(gesture_weight,1.0 if speaking else 0.0,dt*3.8)
		if gesture_weight>0.0:gesture_t+=dt
		_pose(speed, up_v)

	func _pose(speed: float, up_v: float) -> void:
		var idle: Dictionary = lib["Idle"]
		var run: Dictionary = lib["Run"]
		var ph_w := fposmod(phase + float(walk.ph0), 1.0)
		var wb := w_style if not walk_b.is_empty() else 0.0
		var ph_b := fposmod(phase + float(walk_b.get("ph0", 0.0)), 1.0)
		var wc := w_c if wb > 0.01 and not walk_c.is_empty() else 0.0
		var ph_c := fposmod(phase + float(walk_c.get("ph0", 0.0)), 1.0)
		var ph_r := fposmod(phase + float(run.ph0), 1.0)
		var spr: Dictionary = lib.get("Sprint", {})
		var ph_s := fposmod(phase + float(spr.get("ph0", 0.0)), 1.0)
		var air: Dictionary = {}
		var air_time := 0.0
		if air_w > 0.01:
			match air_k:
				1:
					air = lib["Jump start"]
					air_time = 0.1 + jump_t
				2:
					air = lib["Jump (in air)"]
					air_time = clampf(0.15 + jump_t * 0.6, 0.0, 0.7)
				3:
					air = lib["Running jump"]
					air_time = clampf(0.16 + jump_t * 0.95, 0.16, 0.66)
		var lc: Dictionary = lib["Jump land"]
		var scan:Dictionary=lib.get("Look around",{})
		var hands:Dictionary=lib.get("Talk with gestures",{})
		var scan_w:=expression*0.75*smoothstep(0.0,0.62,attention_time)*(1.0-smoothstep(5.3,6.0,attention_time))
		var sides := side.length() > 0.05 and w_run < 0.5
		for b in use:
			var q := Loco.loop_q(idle, idle_t / float(idle.len), b)
			var bone:=Loco.bones[b]
			if scan_w>0.001 and not scan.is_empty() and bone in ["Head","Neck"]:
				var delta:=Loco.once_q(scan,attention_time,b)*Loco.rot(scan,0,b).inverse()
				q=Quaternion.IDENTITY.slerp(delta,scan_w)*q
			if gesture_weight>0.001 and not hands.is_empty() and (bone.ends_with("Arm") or bone.ends_with("Hand") or bone.ends_with("Shoulder")):
				q=q.slerp(Loco.loop_q(hands,gesture_t/float(hands.len),b),gesture_weight*0.87)
			if w_move > 0.005:
				var g := lg[b] if not lg.is_empty() else 1.0
				var m := Loco.amp(walk, b, Loco.loop_q(walk, ph_w, b), g)
				if wb > 0.01:
					var mb := Loco.amp(walk_b, b, Loco.loop_q(walk_b, ph_b, b), g)
					if wc > 0.01:
						mb = mb.slerp(Loco.amp(walk_c, b, Loco.loop_q(walk_c, ph_c, b), g), wc)
					m = m.slerp(mb, wb)
				if sides:
					m = _side_q(m, b)
				if w_run > 0.005:
					var r := Loco.amp(run, b, Loco.loop_q(run, ph_r, b), lerpf(g, 1.0 + (g - 1.0) * 0.7, sprint))
					if sprint > 0.01:
						r = r.slerp(Loco.loop_q(spr, ph_s, b), sprint) if not spr.is_empty() else Loco.sprint_q(b, r, sprint)
					m = m.slerp(r, w_run)
				q = q.slerp(m, w_move)
			if air_w > 0.01:
				var aq := Loco.once_q(air, air_time, b)
				if air_k == 2 and Loco.bones[b].ends_with("Arm"):
					aq = aq.slerp(q, 0.55)
				q = q.slerp(aq, air_w)
			if land_w > 0.01:
				q = q.slerp(Loco.once_q(lc, land_t, b), land_w)
			var bi := idx[b]
			if fmap.has(bi):
				q = fmap[bi]
			if weight >= 0.999:
				skel.set_bone_pose_rotation(bi, q)
			else:
				skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(q, weight))
		if hips >= 0:
			var h := Loco.loop_hp(idle, idle_t / float(idle.len))
			if w_move > 0.005:
				var hr := Loco.loop_hp(run, ph_r)
				if sprint > 0.01 and not spr.is_empty():
					hr = hr.lerp(Loco.loop_hp(spr, ph_s), sprint)
				var hw := Loco.loop_hp(walk, ph_w)
				if wb > 0.01:
					var hb := Loco.loop_hp(walk_b, ph_b)
					if wc > 0.01:
						hb = hb.lerp(Loco.loop_hp(walk_c, ph_c), wc)
					hw = hw.lerp(hb, wb)
				var hm := hw.lerp(hr, w_run)
				h = h.lerp(hm, w_move)
			if air_w > 0.01:
				h = h.lerp(Loco.once_hp(air, air_time), air_w)
			if land_w > 0.01:
				h = h.lerp(Loco.once_hp(lc, land_t), land_w)
			skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips).lerp(h, weight))

	## while aiming, the walk turns into stepping backwards or sideways
	func _side_q(fwd_q: Quaternion, b: int) -> Quaternion:
		var q := fwd_q
		if side.y > 0.05:
			q = q.slerp(Loco.loop_q(lib["Walk backwards"], phase + float(lib["Walk backwards"].ph0), b), clampf(side.y, 0.0, 1.0))
		if absf(side.x) > 0.05:
			var c: Dictionary = lib["Strafe right" if side.x > 0.0 else "Strafe left"]
			q = q.slerp(Loco.loop_q(c, phase + float(c.ph0), b), clampf(absf(side.x), 0.0, 1.0))
		return q
