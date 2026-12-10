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
static var segs: Array = []
static var mu: PackedFloat32Array
static var sc: PackedFloat32Array


static func load_data() -> bool:
	if ready:
		return true
	var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anim/mm_walk.meta.dat"))
	var buf := FileAccess.get_file_as_bytes("res://assets/anim/mm_walk.f32.dat")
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
	for s in segs:
		for i in range(int(s[0]), int(s[1]) - 32):
			ok[i] = 1
	ready = true
	return true


static func seg_of(i: int) -> Array:
	for s in segs:
		if i >= int(s[0]) and i < int(s[1]):
			return s
	return segs[0]


const STRIDE := 4


static func search(q: PackedFloat32Array, cur: int) -> int:
	# coarse pass over every STRIDE-th frame, then a fine pass around the winner: neighbouring frames have
	# nearly the same features, so this finds the same match at a fraction of the cost (no frame hitches)
	var best := -1
	var bd := 1e9
	if cur >= 0 and ok[cur]:
		bd = _dist(cur, q, 1e9) * 0.7
		best = cur
	# keep the three best coarse hits, then refine around each
	var cb := [-1, -1, -1]
	var cd := [1e9, 1e9, 1e9]
	var i := 0
	while i < n:
		if ok[i] != 0:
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
			if ok[j] == 0:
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

	func _init(s: Skeleton3D) -> void:
		skel = s
		_q.resize(27)
		idx = PackedInt32Array()
		for name in Mocap.bones:
			idx.append(s.find_bone(name))
			off.append(Quaternion.IDENTITY)
			last.append(Quaternion.IDENTITY)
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
			var best := Mocap.search(q, cur if i >= 0.0 else -1)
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
		var rate := clampf(speed / ds, 0.75, 1.7 if ds > 1.2 else 1.35) if ds > 0.35 and speed > 0.2 else 1.0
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
				skel.set_bone_pose_rotation(bi, skel.get_bone_pose_rotation(bi).slerp(last[b], w))
		off_h *= 1.0 - decay
		var hp0 := Vector3(Mocap.HP[i0 * 3], Mocap.HP[i0 * 3 + 1], Mocap.HP[i0 * 3 + 2])
		var hp1 := Vector3(Mocap.HP[j0 * 3], Mocap.HP[j0 * 3 + 1], Mocap.HP[j0 * 3 + 2])
		last_h = hp0.lerp(hp1, fr) + off_h
		if hips >= 0:
			skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips).lerp(last_h * k, w))
