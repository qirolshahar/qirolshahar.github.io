class_name Mocap
extends RefCounted
## Motion matching on real captured walking (100STYLE "Neutral", CC BY 4.0 - I. Mason, S. Starke, T. Komura),
## retargeted onto the Rocketbox skeleton. Same database and search as the web game: every ~0.1 s the frame whose
## feet, hip velocity and next second of path best match where the character is going is found, and the jump to
## it is hidden by inertialization (the old pose's offset decays away).

static var ready := false
static var n := 0
static var nb := 0
static var bones: PackedStringArray
static var Q: PackedFloat32Array
static var HP: PackedFloat32Array
static var F: PackedFloat32Array
static var SPD: PackedFloat32Array
static var ok: PackedByteArray
static var ok_walk: PackedByteArray   ## v76: walking only (no jog or run starts and stops), searched at walking pace
static var segs: Array = []
static var mu: PackedFloat32Array
static var sc: PackedFloat32Array
static var real_from := 1 << 30   ## frames from here on are the real runs (no jog exaggeration needed)


static func load_data() -> bool:
	if ready:
		return true
	# v76: the walk capture plus real runs, starts, stops and turns (CMU subjects 104, 9 and 16), mirrored for
	# both sides; the first frames are the old walk database unchanged, so frame numbers used elsewhere still hold
	var base := "res://mo/mm2" if FileAccess.file_exists("res://mo/mm2.meta.dat") else "res://assets/anim/mm_walk"
	var meta = JSON.parse_string(FileAccess.get_file_as_string(base + ".meta.dat"))
	var buf := FileAccess.get_file_as_bytes(base + ".f32.dat")
	if meta == null or buf.is_empty():
		push_warning("motion capture data missing")
		return false
	n = int(meta.n)
	bones = PackedStringArray(meta.bones)
	nb = bones.size()
	var o := 0
	Q = buf.slice(o, o + n * nb * 16).to_float32_array()
	o += n * nb * 16
	HP = buf.slice(o, o + n * 12).to_float32_array()
	o += n * 12
	F = buf.slice(o, o + n * 108).to_float32_array()
	o += n * 108
	SPD = buf.slice(o, o + n * 4).to_float32_array()
	segs = meta.segs
	mu = PackedFloat32Array(meta.mu)
	sc = PackedFloat32Array(meta.sc)
	ok = PackedByteArray()
	ok.resize(n)
	var skip: Array = meta.get("nosearch", [])
	var tags: Array = meta.get("tags", [])
	ok_walk = PackedByteArray()
	ok_walk.resize(n)
	real_from = int(segs[3][1]) if segs.size() > 4 else n
	for si in segs.size():
		if skip.has(si):
			continue
		var s: Array = segs[si]
		# the new clips' path ahead is carried on past their end, so they can be searched closer to it
		var tail := 32 if int(s[0]) < real_from else 12
		var tg := str(tags[si]) if si < tags.size() else ""
		var walky := not (tg.begins_with("start") or tg.begins_with("run") or tg.begins_with("jog"))
		for i in range(int(s[0]), int(s[1]) - tail):
			ok[i] = 1
			if walky:
				ok_walk[i] = 1
	ready = true
	return true


static func seg_of(i: int) -> Array:
	for s in segs:
		if i >= int(s[0]) and i < int(s[1]):
			return s
	return segs[0]


const STRIDE := 4


static func search(q: PackedFloat32Array, cur: int, walk := false) -> int:
	var okm: PackedByteArray = ok_walk if walk else ok
	# coarse pass over every STRIDE-th frame, then a fine pass around the winner: neighbouring frames have
	# nearly the same features, so this finds the same match at a fraction of the cost (no frame hitches)
	var best := -1
	var bd := 1e9
	if cur >= 0 and okm[cur]:
		bd = _dist(cur, q, 1e9) * 0.7
		best = cur
	# keep the three best coarse hits, then refine around each
	var cb := [-1, -1, -1]
	var cd := [1e9, 1e9, 1e9]
	var i := 0
	while i < n:
		if okm[i] != 0:
			var d := _dist(i, q, cd[2])
			if d < cd[2]:
				if d < cd[0]:
					cb = [i, cb[0], cb[1]]
					cd = [d, cd[0], cd[1]]
				elif d < cd[1]:
					cb = [cb[0], i, cb[1]]
					cd = [cd[0], d, cd[1]]
				else:
					cb[2] = i
					cd[2] = d
		i += STRIDE
	for c in cb:
		if c < 0:
			continue
		for j in range(maxi(c - STRIDE + 1, 0), mini(c + STRIDE, n)):
			if okm[j] == 0:
				continue
			var d := _dist(j, q, bd)
			if d < bd:
				bd = d
				best = j
	return best


static func _dist(i: int, q: PackedFloat32Array, bound: float) -> float:
	var o := i * 27
	var d := 0.0
	for k in 27:
		var e := F[o + k] - q[k]
		d += e * e
		if d >= bound:
			return d
	return d


static func pose(i: int, f: float, b: int) -> Quaternion:
	var j := mini(i + 1, n - 1)
	var a := (i * nb + b) * 4
	var c := (j * nb + b) * 4
	var qa := Quaternion(Q[a], Q[a + 1], Q[a + 2], Q[a + 3]).normalized()
	var qb := Quaternion(Q[c], Q[c + 1], Q[c + 2], Q[c + 3]).normalized()
	return qa.slerp(qb, f)


## The capture's running is a light jog: short strides, upright, feet barely off the ground. Running fast, the
## pose is pushed towards a real run around the jog's own average pose: longer leg swing and knee drive, bigger arm
## swing with the elbows bent, the body leaning into the run. RUN_A..RUN_B is one cycle of the jog.
const RUN_A := 5139
const RUN_B := 5163
## how much each bone's swing is enlarged at a full run (bones not listed keep the capture's motion)
const RUN_GAIN := {"LeftUpLeg": 1.6, "RightUpLeg": 1.6, "LeftLeg": 1.45, "RightLeg": 1.45, "LeftFoot": 1.2,
	"RightFoot": 1.2, "LeftArm": 1.55, "RightArm": 1.55, "LeftForeArm": 1.3, "RightForeArm": 1.3, "Hips": 1.25}
static var run_mean: Array = []          ## per database bone: the jog's average rotation


static func _run_means() -> void:
	run_mean = []
	for b in nb:
		var acc := Vector4.ZERO
		var ref := pose(RUN_A, 0.0, b)
		for i in range(RUN_A, RUN_B):
			var q := pose(i, 0.0, b)
			if q.dot(ref) < 0.0:
				q = -q
			acc += Vector4(q.x, q.y, q.z, q.w)
		acc = acc.normalized()
		run_mean.append(Quaternion(acc.x, acc.y, acc.z, acc.w))


## Turns the jog into a run on one skeleton (made once per character).
class Shaper:
	var gain := PackedFloat32Array()
	var knee_min := PackedFloat32Array()      ## the smallest knee bend in the jog, so a knee is never pushed straighter
	var rest := []
	var lean := {}                            ## database bone -> extra local rotation leaning into the run

	func _init(skel: Skeleton3D, idx: PackedInt32Array) -> void:
		if Mocap.run_mean.is_empty():
			Mocap._run_means()
		var up := Vector3.UP
		var fwd := Vector3.BACK
		var hips := skel.find_bone("Hips")
		var head := skel.find_bone("Head")
		var foot := skel.find_bone("LeftFoot")
		var toe := skel.find_bone("LeftToeBase")
		if hips >= 0 and head >= 0 and foot >= 0 and toe >= 0:
			up = (skel.get_bone_global_rest(head).origin - skel.get_bone_global_rest(hips).origin).normalized()
			fwd = skel.get_bone_global_rest(toe).origin - skel.get_bone_global_rest(foot).origin
			fwd = (fwd - up * fwd.dot(up)).normalized()
		var axis := up.cross(fwd).normalized()
		for b in Mocap.nb:
			var bname: String = Mocap.bones[b]
			gain.append(float(RUN_GAIN.get(bname, 1.0)))
			var bi := idx[b]
			var r := skel.get_bone_rest(bi).basis.get_rotation_quaternion() if bi >= 0 else Quaternion.IDENTITY
			rest.append(r)
			var mn := 0.0
			if bname.ends_with("Leg") and not bname.ends_with("UpLeg"):
				mn = 10.0
				for i in range(RUN_A, RUN_B):
					mn = minf(mn, Shaper._angle(r.inverse() * Mocap.pose(i, 0.0, b)))
			knee_min.append(mn)
			var tilt: float = {"Spine": 0.13, "Spine1": 0.08, "Neck": -0.1, "Head": -0.06}.get(bname, 0.0)
			if tilt != 0.0 and bi >= 0:
				var par := skel.get_bone_parent(bi)
				var pq := skel.get_bone_global_rest(par).basis.get_rotation_quaternion() if par >= 0 else Quaternion.IDENTITY
				lean[b] = pq.inverse() * Quaternion(axis.normalized(), tilt) * pq

	static func _angle(q: Quaternion) -> float:
		return 2.0 * acos(clampf(absf(q.normalized().w), 0.0, 1.0))

	## q: the bone's local rotation from the capture; k: 0 walking/jogging .. 1 running fast
	func shape(b: int, q: Quaternion, k: float) -> Quaternion:
		var g := 1.0 + (gain[b] - 1.0) * k
		var out := q
		if g != 1.0:
			var m: Quaternion = Mocap.run_mean[b]
			var d := (m.inverse() * q).normalized()
			if d.w < 0.0:
				d = -d
			var a := 2.0 * acos(clampf(d.w, -1.0, 1.0))
			if a > 0.0001:
				out = (m * Quaternion(d.get_axis().normalized(), a * g)).normalized()
			if knee_min[b] > 0.0 and Shaper._angle((rest[b] as Quaternion).inverse() * out) < knee_min[b] * 0.85:
				out = q
		if lean.has(b):
			out = Quaternion.IDENTITY.slerp(lean[b], k) * out
		return out


## Per-character player of the database.
class Player:
	var skel: Skeleton3D
	var idx: PackedInt32Array
	var hips := -1
	var k := 1.0
	var i := -1.0
	var t := 0.0
	var w := 0.0
	var off: Array = []
	var last: Array = []
	var off_h := Vector3.ZERO
	var last_h := Vector3.ZERO
	var interval := 0.1
	var _q := PackedFloat32Array()
	var shaper: Shaper = null
	var run_k := 0.0           ## 0 .. 1: how much of a real run is laid over the captured jog

	func _init(s: Skeleton3D) -> void:
		skel = s
		_q.resize(27)
		idx = PackedInt32Array()
		for name in Mocap.bones:
			idx.append(s.find_bone(name))
			off.append(Quaternion.IDENTITY)
			last.append(Quaternion.IDENTITY)
		shaper = Shaper.new(s, idx)
		hips = s.find_bone("Hips")
		if hips >= 0:
			var p := s.get_bone_parent(hips)
			if p >= 0 and s.get_bone_name(p) == "Bip01" and s.get_bone_rest(p).origin.y > 10.0:
				k = s.get_bone_rest(p).origin.y / 89.518
		t = randf() * 0.1

	## yaw: facing; vel: current world velocity; want_vel: where it wants to go; speed: m/s
	func tick(dt: float, yaw: float, vel: Vector3, want_vel: Vector3, speed: float, active := true) -> void:
		if not Mocap.ready:
			return
		w = lerpf(w, 1.0 if active else 0.0, 1.0 - exp(-(9.0 if active else 12.0) * dt))
		if w < 0.01 and not active:
			i = -1.0
			return
		var cy := cos(yaw)
		var sy := sin(yaw)
		t -= dt
		var cur := int(i)
		var seg: Array = Mocap.seg_of(cur) if i >= 0.0 else []
		if i < 0.0 or t <= 0.0 or (not seg.is_empty() and i >= float(seg[1]) - 2.0):
			t = interval
			var q := _q
			if i >= 0.0:
				var o := cur * 27
				for kk in 12:
					q[kk] = Mocap.F[o + kk] / Mocap.sc[kk] + Mocap.mu[kk]
			else:
				var init := [0.1, 0.1, 0.0, -0.1, 0.1, 0.0]
				for kk in 6:
					q[kk] = init[kk]
				for kk in range(6, 12):
					q[kk] = 0.0
			q[12] = vel.x * cy - vel.z * sy
			q[13] = 0.0
			q[14] = vel.x * sy + vel.z * cy
			var dang := 0.0
			if Vector2(want_vel.x, want_vel.z).length() > 0.3:
				dang = wrapf(atan2(want_vel.x, want_vel.z) - yaw, -PI, PI)
			var K := 4.0
			var ts := [1.0 / 3.0, 2.0 / 3.0, 1.0]
			for j in 3:
				var tt: float = ts[j]
				var e := (1.0 - exp(-K * tt)) / K
				var px := want_vel.x * tt + (vel.x - want_vel.x) * e
				var pz := want_vel.z * tt + (vel.z - want_vel.z) * e
				q[15 + j * 2] = px * cy - pz * sy
				q[16 + j * 2] = px * sy + pz * cy
				var a := dang * (1.0 - exp(-5.0 * tt))
				q[21 + j * 2] = sin(a)
				q[22 + j * 2] = cos(a)
			for kk in 27:
				q[kk] = (q[kk] - Mocap.mu[kk]) * Mocap.sc[kk]
			if i < 0.0:
				for kk in 12:
					q[kk] *= 0.3
			# walking pace: only the walking capture, so a walk never starts with a sprinter's lunge
			var walky := Vector2(want_vel.x, want_vel.z).length() < 2.3 and speed < 2.6
			var best := Mocap.search(q, cur if i >= 0.0 else -1, walky)
			if best >= 0 and (i < 0.0 or absi(best - cur) > 3 or Mocap.seg_of(best) != seg):
				if i >= 0.0 and w > 0.05:
					for b in Mocap.nb:
						off[b] = (last[b] as Quaternion) * Mocap.pose(best, 0.0, b).inverse()
					off_h = last_h - Vector3(Mocap.HP[best * 3], Mocap.HP[best * 3 + 1], Mocap.HP[best * 3 + 2])
				else:
					for b in Mocap.nb:
						off[b] = Quaternion.IDENTITY
					off_h = Vector3.ZERO
				i = float(best)
		# play on at a rate that keeps the feet planted for the speed actually moved
		var ds: float = Mocap.SPD[int(i)]
		var real := int(i) >= Mocap.real_from
		# real captured runs need no exaggeration
		var kk := 0.0 if real else clampf((speed - 2.0) / 1.6, 0.0, 1.0)
		run_k = lerpf(run_k, kk * kk * (3.0 - 2.0 * kk), 1.0 - exp(-6.0 * dt))
		# the longer strides of the run cover more ground per step, so the steps come less often than a sped-up jog
		var stride := 1.0 + 0.5 * run_k
		var rate := clampf(speed / (ds * stride), 0.75, lerpf(1.7, 2.1, run_k) if ds > 1.2 else 1.35) if ds > 0.35 and speed > 0.2 else 1.0
		if real:
			# the clips' own pace; a sprint quickens the steps, as it does in life
			rate = clampf(speed / ds, 0.8, 1.6) if ds > 0.35 and speed > 0.2 else 1.0
		i += dt * 30.0 * rate
		var i0 := mini(int(i), Mocap.n - 1)
		var fr := i - float(i0)
		var decay := 1.0 - exp(-dt * 6.9)
		var j0 := mini(i0 + 1, Mocap.n - 1)
		for b in Mocap.nb:
			off[b] = (off[b] as Quaternion).slerp(Quaternion.IDENTITY, decay)
			var qc := Mocap.pose(i0, fr, b)
			last[b] = ((off[b] as Quaternion) * qc).normalized()
			var bi := idx[b]
			if bi >= 0:
				var lq: Quaternion = last[b] if run_k < 0.01 else shaper.shape(b, last[b], run_k)
				skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(lq, w))
		off_h *= 1.0 - decay
		var hp0 := Vector3(Mocap.HP[i0 * 3], Mocap.HP[i0 * 3 + 1], Mocap.HP[i0 * 3 + 2])
		var hp1 := Vector3(Mocap.HP[j0 * 3], Mocap.HP[j0 * 3 + 1], Mocap.HP[j0 * 3 + 2])
		last_h = hp0.lerp(hp1, fr) + off_h
		if hips >= 0:
			skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips).lerp(last_h * k, w))
