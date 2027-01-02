extends SceneTree
## qomat.gd: the captured stand, walks and runs worked over once, so that a man stands and walks upright  ->  mo/qomat.dat
## (the capture stands with its elbows bent and the hands held out, walks with one knee always bent - a limp - and was
## laid on the hero, whose legs are shorter, as it was: he hung three centimetres over the ground)
##  - a gait's left and right halves are made each other's mirror picture
##  - the soles (the shoes' own points) lie on the ground while they carry him; the hips are as high as straight legs put them
##  - standing: feet under the hips, arms hanging, fingers together; running: the hands swing at the ribs, not at the chin
## Two sets: "lib" for the library's people, "hero" on the hero's own skeleton.   QOMAT=0 godot --headless -s tools/qahramon/qomat.gd
const GAITS := {"Walk": [0.5, 19.0], "WalkB": [0.5, 19.0], "WalkC": [0.5, 19.0], "Slouch walk": [0.7, 24.0], "Run": [1.0, 60.0], "Sprint": [1.0, 90.0]}
const FING := ["Index", "Middle", "Ring", "Pinky"]
const FLOOR := 0.115        ## the capture's floor in the clips that are only laid on the hero's legs (jumps, steps aside)
const PAD := 0.045          ## standing: each ankle this far outside its hip

class Rig:
	var sk: Skeleton3D
	var xf: Transform3D
	var xb: Quaternion
	var m: float
	var k: float            ## bone offsets -> metres
	var y0 := 0.0
	var toe := 0.0
	var par := PackedInt32Array()
	var off: Array = []
	var rest: Array = []    ## each bone's turn at rest, model space
	var sole := [[], []]    ## the shoe's points in the foot's and the toe's own axes: [is_toe, point in metres]
	var leg := 0.0
	var ankle0 := 0.0

	func setup(path: String) -> void:
		var inst := (load(path) as PackedScene).instantiate() as Node3D
		sk = Hero._find_skel(inst)
		xf = Car._rel_xform(sk, inst)
		xb = xf.basis.orthonormalized().get_rotation_quaternion()
		var hy := (xf * sk.get_bone_global_rest(sk.find_bone("Head")).origin).y
		var ty := (xf * sk.get_bone_global_rest(sk.find_bone("LeftToeBase")).origin).y
		m = 1.66 / (hy - ty)
		toe = ty * m
		k = xf.basis.get_scale().x * m
		for b in Loco.nb:
			var i := sk.find_bone(Loco.bones[b])
			par.append(Loco.bones.find(sk.get_bone_name(sk.get_bone_parent(i))) if sk.get_bone_parent(i) >= 0 else -1)
			off.append(sk.get_bone_rest(i).origin)
			rest.append(xb * sk.get_bone_global_rest(i).basis.get_rotation_quaternion())
		# the pose the mesh was made in (not always the file's own resting pose): a straight standing man, feet flat
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			if mi.skin:
				var at := {}
				for b in mi.skin.get_bind_count():
					var nm := String(mi.skin.get_bind_name(b))
					at[nm if nm != "" else sk.get_bone_name(mi.skin.get_bind_bone(b))] = mi.skin.get_bind_pose(b).affine_inverse()
				if not at.has("Head") or not at.has("LeftUpLeg") or not at.has("RightUpLeg"):
					continue
				# which way the mesh itself stands in its file
				var up := _axis(at["Head"].origin - at["LeftUpLeg"].origin)
				var lf := _axis(at["LeftUpLeg"].origin - at["RightUpLeg"].origin)
				var turn := Basis(lf, up, lf.cross(up)).transposed().get_rotation_quaternion()
				for nm in at:
					var j := Loco.bones.find(nm)
					if j >= 0:
						rest[j] = (turn * (at[nm] as Transform3D).basis.orthonormalized().get_rotation_quaternion()).normalized()
		_soles(inst)
		var p := fk(rest_q(), sk.get_bone_rest(sk.find_bone("Hips")).origin)
		p[0] = rest
		ankle0 = -low_at(Vector3.ZERO, rest[id("LeftFoot")], rest[id("LeftToeBase")], 0)
		p[1][id("LeftFoot")] = Vector3(0, ankle0, 0)
		leg = (off[id("LeftLeg")] as Vector3).length() * k + (off[id("LeftFoot")] as Vector3).length() * k
		print(path, " metres ", m, " sole at rest ", -y0, " ankle ", ankle0, " leg ", leg, " sole points ", sole[0].size(), " ", sole[1].size(), " lifted heel/toe at rest ", low(p, 0))

	func _axis(v: Vector3) -> Vector3:
		var i := v.abs().max_axis_index()
		var o := Vector3.ZERO
		o[i] = signf(v[i])
		return o

	func id(n: String) -> int:
		return Loco.bones.find(n)

	func rest_q() -> Array:
		var q := []
		for b in Loco.nb:
			q.append(sk.get_bone_rest(sk.find_bone(Loco.bones[b])).basis.get_rotation_quaternion())
		return q

	## turns (model space) and places (metres over the floor) of all bones
	func fk(q: Array, hp: Vector3) -> Array:
		var g := []
		var p := []
		for b in Loco.nb:
			if par[b] < 0:
				g.append((xb * (q[b] as Quaternion)).normalized())
				p.append((xf * hp) * m + Vector3(0, y0, 0))
			else:
				g.append(((g[par[b]] as Quaternion) * (q[b] as Quaternion)).normalized())
				p.append((p[par[b]] as Vector3) + (g[par[b]] as Quaternion) * ((off[b] as Vector3) * k))
		return [g, p]

	## a joint's place, the hips' place given (the thighs hang on the lowest back bone, not on the hips)
	func joint(g: Array, hips: Vector3, b: int) -> Vector3:
		var v := Vector3.ZERO
		while par[b] >= 0:
			v += (g[par[b]] as Quaternion) * ((off[b] as Vector3) * k)
			b = par[b]
		return hips + v

	func local(g: Array) -> Array:
		var q := []
		for b in Loco.nb:
			q.append(((xb.inverse() if par[b] < 0 else (g[par[b]] as Quaternion).inverse()) * (g[b] as Quaternion)).normalized())
		return q

	## Hero.fit_rig puts a model so that its toe joint at rest is 3 cm over the floor: the soles go to the floor itself
	func hp_of(p: Vector3) -> Vector3:
		p.y += toe - 0.034
		return xf.affine_inverse() * ((p - Vector3(0, y0, 0)) / m)

	## lowest points of one shoe: [lowest, heel part, toe part]
	func low_at(ankle: Vector3, gf: Quaternion, gt: Quaternion, side: int) -> float:
		var toe := ankle + gf * ((off[id(["Left", "Right"][side] + "ToeBase")] as Vector3) * k)
		var lo := 9.0
		for s in sole[side]:
			lo = minf(lo, (toe + gt * (s[1] as Vector3)).y if s[0] else (ankle + gf * (s[1] as Vector3)).y)
		return lo

	func low(p: Array, side: int) -> Array:
		var s: String = ["Left", "Right"][side]
		var a: Vector3 = p[1][id(s + "Foot")]
		var gf: Quaternion = p[0][id(s + "Foot")]
		var gt: Quaternion = p[0][id(s + "ToeBase")]
		var t := a + gf * ((off[id(s + "ToeBase")] as Vector3) * k)
		var h := 9.0
		var o := 9.0
		for q in sole[side]:
			if q[0]:
				o = minf(o, (t + gt * (q[1] as Vector3)).y)
			else:
				h = minf(h, (a + gf * (q[1] as Vector3)).y)
		return [minf(h, o), h, o]

	func _soles(inst: Node3D) -> void:
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null:
				continue
			var bind := {}
			for b in mi.skin.get_bind_count():
				var nm := String(mi.skin.get_bind_name(b))
				bind[b] = [nm if nm != "" else sk.get_bone_name(mi.skin.get_bind_bone(b)), mi.skin.get_bind_pose(b)]
			for s in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var w := bo.size() / v.size()
				for i in v.size():
					var top := 0
					for j in w:
						if we[i * w + j] > we[i * w + top]:
							top = j
					var e: Array = bind[bo[i * w + top]]
					for side in 2:
						var nm: String = ["Left", "Right"][side]
						if we[i * w + top] > 0.5 and (e[0] == nm + "Foot" or e[0] == nm + "ToeBase"):
							sole[side].append([e[0] == nm + "ToeBase", ((e[1] as Transform3D) * v[i]) * k])
		# the outermost points only
		for side in 2:
			var keep := {}
			for toe in [false, true]:
				for d in 160:
					var y := 1.0 - 2.0 * (d + 0.5) / 160.0
					var r := sqrt(1.0 - y * y)
					var n := Vector3(r * cos(d * 2.39996), y, r * sin(d * 2.39996))
					var bi := -1
					var bd := -1e9
					for i in sole[side].size():
						if sole[side][i][0] == toe and (sole[side][i][1] as Vector3).dot(n) > bd:
							bd = (sole[side][i][1] as Vector3).dot(n)
							bi = i
					if bi >= 0:
						keep[bi] = true
			var o := []
			for i in keep:
				o.append(sole[side][i])
			sole[side] = o


var L: Rig
var H: Rig


func _initialize() -> void:
	OS.set_environment("QOMAT", "0")
	if not Loco.load_data():
		print("QOMAT no clips")
		quit(1)
		return
	L = Rig.new()
	L.setup("res://assets/people/rb_m07.glb")
	H = Rig.new()
	H.setup("res://assets/people/qahramon.glb")
	var out := {"bones": Loco.bones, "lib": {}, "hero": {}}
	if OS.get_environment("DBG") != "":
		for b in Loco.nb:
			var dq := (H.rest[b] as Quaternion) * (L.rest[b] as Quaternion).inverse()
			if dq.get_angle() > 0.02 and not "Hand" in Loco.bones[b].substr(5):
				print("REST ", Loco.bones[b], " ", (dq.get_euler() * 57.3).snappedf(0.1))
	for name in Loco.clips:
		var c: Dictionary = Loco.clips[name]
		var src := []
		for f in int(c.n):
			var q := []
			for b in Loco.nb:
				q.append(Loco.rot(c, f, b))
			src.append(L.fk(q, (c.hp as PackedVector3Array)[f]) + [q])
		if OS.get_environment("DBG") != "" and name in ["Idle", "Walk", "WalkB"]:
			for f in [0, int(c.n) / 3]:
				for bn in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftHand"]:
					print(name, " ", f, " ", bn, " mine ", (src[f][1][L.id(bn)] as Vector3).snappedf(0.001), " game's ", (L.xf * Loco._fk(c, f, L.sk, L.sk.find_bone(bn)) * L.m + Vector3(0, L.y0, 0)).snappedf(0.001), " turned ", ((src[f][0][L.id(bn)] as Quaternion) * (L.rest[L.id(bn)] as Quaternion).inverse()).get_euler() * 57.3)
		if name == "Idle":
			out.lib[name] = stand(c, src, L)
			out.hero[name] = stand(c, src, H)
		elif GAITS.has(name):
			out.lib[name] = gait(name, c, src, L)
			out.hero[name] = gait(name, c, src, H)
		else:
			print(name)
			out.hero[name] = plain(c, src, H)
	var f := FileAccess.open_compressed("res://mo/qomat.dat", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_var(out)
	f.close()
	print("QOMAT written ", FileAccess.get_file_as_bytes("res://mo/qomat.dat").size())
	quit()


func pack(c: Dictionary, q: Array, hp: PackedVector3Array, r: Rig) -> Dictionary:
	var n: int = q.size()
	var a := PackedFloat32Array()
	a.resize(n * Loco.nb * 4)
	for f in n:
		for b in Loco.nb:
			var t: Quaternion = q[f][b]
			var o := (f * Loco.nb + b) * 4
			a[o] = t.x
			a[o + 1] = t.y
			a[o + 2] = t.z
			a[o + 3] = t.w
	var d := {"n": n, "len": c.len, "rot": a, "hp": hp, "speed": 0.0, "ph0": 0.0}
	Loco._measure(d, r.sk, r.xf, r.m)
	return d


## the hips as high over his own ankles as the capture's were over its own
func hip_y(y: float, r: Rig) -> float:
	return r.ankle0 + (y - L.ankle0) * r.leg / L.leg


func plain(c: Dictionary, src: Array, r: Rig) -> Dictionary:
	if OS.get_environment("DBG") != "":
		var t := "PLAIN n=%d len %.2f speed %.2f: " % [c.n, c.len, c.speed]
		for f in range(0, src.size(), maxi(1, src.size() / 12)):
			t += "%.1f/%.1f(h%.1f) " % [L.low(src[f], 0)[0] * 100, L.low(src[f], 1)[0] * 100, (src[f][1][0] as Vector3).y * 100]
		print(t)
	var q := []
	var hp := PackedVector3Array()
	for s in src:
		q.append(s[2])
		var p: Vector3 = s[1][0]
		hp.append(r.hp_of(Vector3(p.x, hip_y(p.y - FLOOR, r), p.z)))
	return pack(c, q, hp, r)


func mir(q: Quaternion) -> Quaternion:
	return Quaternion(q.x, -q.y, -q.z, q.w)


func twin(b: int) -> int:
	var n: String = Loco.bones[b]
	if n.begins_with("Left"):
		return Loco.bones.find("Right" + n.substr(4))
	if n.begins_with("Right"):
		return Loco.bones.find("Left" + n.substr(5))
	return b


func at_q(a: Array, x: float, b: int) -> Quaternion:
	var n := a.size()
	x = fposmod(x, float(n))
	return (a[int(x) % n][b] as Quaternion).slerp(a[(int(x) + 1) % n][b], x - floorf(x))


func at_v(a: Array, x: float) -> Vector3:
	var n := a.size()
	x = fposmod(x, float(n))
	return (a[int(x) % n] as Vector3).lerp(a[(int(x) + 1) % n], x - floorf(x))


func knee(h: Vector3, k_: Vector3, a: Vector3) -> float:
	return rad_to_deg((k_ - h).angle_to(a - k_))


func chord(r: Rig, deg: float) -> float:
	var a: float = (r.off[r.id("LeftLeg")] as Vector3).length() * r.k
	var b: float = (r.off[r.id("LeftFoot")] as Vector3).length() * r.k
	return sqrt(a * a + b * b + 2.0 * a * b * cos(deg_to_rad(deg)))


func ring(v: PackedFloat32Array, s: float) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	var n := v.size()
	for i in n:
		var t := 0.0
		var w := 0.0
		for d in range(-int(s * 3) - 1, int(s * 3) + 2):
			var g := exp(-0.5 * d * d / (s * s))
			t += g * v[posmod(i + d, n)]
			w += g
		o.append(t / w)
	return o


## legs: from the hips (place and turn) to the two ankles; the knee keeps looking where it looked
func legs(r: Rig, g: Array, hips: Vector3, ank: Array) -> Array:
	var res := []
	for side in 2:
		var s: String = ["Left", "Right"][side]
		var ul := r.id(s + "UpLeg")
		var ll := r.id(s + "Leg")
		var ft := r.id(s + "Foot")
		var h := r.joint(g, hips, ul)
		var a: Vector3 = ank[side]
		var l1: float = (r.off[ll] as Vector3).length() * r.k
		var l2: float = (r.off[ft] as Vector3).length() * r.k
		var d := clampf(h.distance_to(a), 0.1, (l1 + l2) * 0.9998)
		var u := (a - h).normalized()
		# where the knee looks: the thigh's own front
		var pole: Vector3 = (g[ul] as Quaternion) * ((H.rest[ul] as Quaternion).inverse() * Vector3(0, 0, 1))
		pole = pole.slide(u).normalized()
		var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
		var kn := h + u * x + pole * sqrt(maxf(l1 * l1 - x * x, 0.0))
		var d0 := ((g[ul] as Quaternion) * (r.off[ll] as Vector3)).normalized()
		g[ul] = (Quaternion(d0, (kn - h).normalized()) * (g[ul] as Quaternion)).normalized()
		d0 = ((g[ll] as Quaternion) * (r.off[ft] as Vector3)).normalized()
		g[ll] = (Quaternion(d0, (h + u * d - kn).normalized()) * (g[ll] as Quaternion)).normalized()
		res.append(knee(h, kn, h + u * d))
	return res


func bend_elbow(r: Rig, g: Array, side: int, add: float) -> void:
	var s: String = ["Left", "Right"][side]
	var ar := r.id(s + "Arm")
	var fo := r.id(s + "ForeArm")
	var u := (g[ar] as Quaternion) * (r.off[fo] as Vector3)
	var f := (g[fo] as Quaternion) * (r.off[r.id(s + "Hand")] as Vector3)
	var ax := u.cross(f)
	if ax.length() > 1e-5:
		under(r, g, fo, Quaternion(ax.normalized(), deg_to_rad(add)))


## turn a bone and all that hangs on it
func under(r: Rig, g: Array, b: int, q: Quaternion) -> void:
	var on := {b: true}
	g[b] = (q * (g[b] as Quaternion)).normalized()
	for i in range(b + 1, Loco.nb):
		if on.has(r.par[i]):
			on[i] = true
			g[i] = (q * (g[i] as Quaternion)).normalized()


func elbow(r: Rig, g: Array, side: int) -> float:
	var s: String = ["Left", "Right"][side]
	return rad_to_deg(((g[r.id(s + "Arm")] as Quaternion) * (r.off[r.id(s + "ForeArm")] as Vector3)).angle_to((g[r.id(s + "ForeArm")] as Quaternion) * (r.off[r.id(s + "Hand")] as Vector3)))


## the hand of a man at ease (k 0) or running with his fists loosely closed (k 1): every joint laid by its own angle
const EASY := [[14.0, 20.0, 10.0], [19.0, 25.0, 12.0], [23.0, 28.0, 13.0], [27.0, 29.0, 13.0]]
const FIST := [[52.0, 62.0, 34.0], [58.0, 66.0, 36.0], [62.0, 68.0, 36.0], [64.0, 66.0, 36.0]]
const FAN := [2.5, 0.0, -2.0, -4.5]
const THUMB_EASY := [Vector3(0.74, 0.50, 0.45), Vector3(0.90, 0.17, 0.40), Vector3(0.94, 0.03, 0.34)]      # along the hand, towards the first finger, to the palm
const THUMB_FIST := [Vector3(0.70, 0.42, 0.58), Vector3(0.74, -0.08, 0.67), Vector3(0.52, -0.52, 0.68)]

func fingers(r: Rig, q: Array, k: float) -> void:
	for side in 2:
		var s: String = ["Left", "Right"][side]
		var b1 := []
		for n in FING:
			b1.append(r.id(s + "Hand" + n + "1"))
		var along := (r.off[b1[1]] as Vector3).normalized()
		var across := ((r.off[b1[0]] as Vector3) - (r.off[b1[3]] as Vector3)).slide(along).normalized()
		var palm := across.cross(along).normalized()
		# which way is the palm: the capture's bent fingers lean to it
		var bent := 0.0
		for i in 4:
			bent += ((q[b1[i]] as Quaternion) * (r.off[r.id(s + "Hand" + FING[i] + "2")] as Vector3)).dot(palm)
		if bent < 0.0:
			palm = -palm
		for i in 5:
			var up := Quaternion.IDENTITY
			var ax := Vector3.RIGHT
			var f := 0.0
			for j in 3:
				var nm: String = s + "Hand" + ("Thumb" if i == 4 else FING[i])
				var b := r.id(nm + str(j + 1))
				if j < 2:
					ax = (r.off[r.id(nm + str(j + 2))] as Vector3).normalized()
				var to: Vector3
				if i == 4:
					var v := (THUMB_EASY[j] as Vector3).lerp(THUMB_FIST[j], k)
					to = (along * v.x + across * v.y + palm * v.z).normalized()
				else:
					f += deg_to_rad(lerpf(EASY[i][j], FIST[i][j], k))
					var fan := deg_to_rad(float(FAN[i]) * (1.0 - 0.6 * k))
					to = ((along * cos(f) + palm * sin(f)) * cos(fan) + across * sin(fan)).normalized()
				var g := up * r.sk.get_bone_rest(r.sk.find_bone(nm + str(j + 1))).basis.get_rotation_quaternion()
				if i == 4 and j == 0 and OS.get_environment("DBG") != "":
					var d := g * ax
					var c := (q[b] as Quaternion) * ax
					print("THUMB ", s, " at rest ", Vector3(d.dot(along), d.dot(across), d.dot(palm)).snappedf(0.01), " captured ", Vector3(c.dot(along), c.dot(across), c.dot(palm)).snappedf(0.01))
				g = (Quaternion((g * ax).normalized(), to) * g).normalized()
				q[b] = (up.inverse() * g).normalized()
				up = g


func yaw_of(q: Quaternion) -> float:
	return 2.0 * atan2(q.y, q.w) if q.w >= 0.0 else 2.0 * atan2(-q.y, -q.w)


func stand(c: Dictionary, src: Array, r: Rig) -> Dictionary:
	var n: int = src.size()
	var lb := [r.id("LeftFoot"), r.id("RightFoot")]
	var tb := [r.id("LeftToeBase"), r.id("RightToeBase")]
	# where the feet stand: once and for all frames
	var ank := []
	var gf := []
	var gt := []
	var hx: float = absf(r.joint(r.rest, Vector3.ZERO, r.id("LeftUpLeg")).x)
	for side in 2:
		var z := 0.0
		var yw := 0.0
		for s in src:
			z += ((s[1][lb[side]] as Vector3).z - (s[1][0] as Vector3).z) / n
			yw += yaw_of((s[0][lb[side]] as Quaternion) * (H.rest[lb[side]] as Quaternion).inverse()) / n
		var sg := 1.0 if side == 0 else -1.0
		var turn := Quaternion(Vector3.UP, clampf(yw * sg, deg_to_rad(5.0), deg_to_rad(11.0)) * sg)
		gf.append((turn * (H.rest[lb[side]] as Quaternion)).normalized())
		gt.append((turn * (H.rest[tb[side]] as Quaternion)).normalized())
		var a := Vector3(sg * (hx + PAD), r.ankle0, 0.0)
		a.y -= r.low_at(a, gf[side], gt[side], side)
		ank.append(a)
		ank[side].z = z
	var zm: float = (ank[0].z + ank[1].z) / 2.0
	for side in 2:
		ank[side].z = zm * 0.0 + (ank[side].z - zm) * 0.6
	# the whole man over his feet: the ankles a little behind the hips' middle line
	var q := []
	var ys := PackedFloat32Array()
	var gs := []
	var ps := []
	var mean := Vector3.ZERO
	for s in src:
		mean += (s[1][0] as Vector3) / n
	for s in src:
		var g: Array = (s[0] as Array).duplicate()
		# one hip lower than the other bends one knee: half of it
		g[0] = (Quaternion.IDENTITY.slerp(_roll((g[0] as Quaternion) * (L.rest[0] as Quaternion).inverse()), 0.6).inverse() * (g[0] as Quaternion)).normalized()
		var p := (s[1][0] as Vector3) - mean
		p = Vector3(p.x, 0.0, p.z + (0.045 if r == H else 0.08))
		var top := 9.0
		for side in 2:
			var h := r.joint(g, p, r.id(["Left", "Right"][side] + "UpLeg"))
			var a: Vector3 = ank[side]
			top = minf(top, a.y + sqrt(pow(chord(r, 2.0), 2) - pow(h.x - a.x, 2) - pow(h.z - a.z, 2)) - h.y)
		ys.append(top)
		gs.append(g)
		ps.append(p)
	ys = ring(ys, 5.0)
	var hp := PackedVector3Array()
	var kn := [0.0, 0.0]
	var el := [0.0, 0.0]
	for side in 2:
		for g in gs:
			el[side] += elbow(r, g, side) / n
	var twist := [0.0, 0.0]
	for f in n:
		var g: Array = gs[f]
		ps[f].y = ys[f] - 0.002
		for side in 2:
			g[lb[side]] = gf[side]
			g[tb[side]] = gt[side]
		var k := legs(r, g, ps[f], ank)
		kn[0] += k[0] / n
		kn[1] += k[1] / n
		for side in 2:
			arm_down(r, g, side, el[side])
			twist[side] += palm(r, g, side) / n
	for f in n:
		var g: Array = gs[f]
		for side in 2:
			var fo: Vector3 = (g[r.id(["Left", "Right"][side] + "ForeArm")] as Quaternion) * (r.off[r.id(["Left", "Right"][side] + "Hand")] as Vector3)
			var t: float = deg_to_rad(twist[side] - 14.0)
			under(r, g, r.id(["Left", "Right"][side] + "Hand"), Quaternion(fo.normalized(), t * (-1.0 if side == 0 else 1.0)))
		var l := r.local(g)
		fingers(r, l, 0.0)
		q.append(l)
		hp.append(r.hp_of(ps[f]))
	print("Idle  knees %.1f %.1f  elbows were %.0f %.0f  palm was %.0f %.0f  hips %.3f  ankles %s %s" % [kn[0], kn[1], el[0], el[1], twist[0], twist[1], ys[0], ank[0], ank[1]])
	return pack(c, q, hp, r)


## a hanging arm: nearly straight, a hand's breadth from the thigh
func arm_down(r: Rig, g: Array, side: int, mean_e: float) -> void:
	var s: String = ["Left", "Right"][side]
	var sg := 1.0 if side == 0 else -1.0
	var ar := r.id(s + "Arm")
	var u := ((g[ar] as Quaternion) * (r.off[r.id(s + "ForeArm")] as Vector3)).normalized()
	var to := Vector3(sg * sin(deg_to_rad(6.0)), -1.0, sin(deg_to_rad(-1.0))).normalized()
	# most of the way: the small movements of the breathing man stay
	under(r, g, ar, Quaternion.IDENTITY.slerp(Quaternion(u, to), 0.75))
	var e := elbow(r, g, side)
	bend_elbow(r, g, side, 17.0 + 0.4 * (e - mean_e) - e)
	# the forearm swings forward and a little in, not across the belly
	var fo := ((g[r.id(s + "ForeArm")] as Quaternion) * (r.off[r.id(s + "Hand")] as Vector3)).normalized()
	u = ((g[ar] as Quaternion) * (r.off[r.id(s + "ForeArm")] as Vector3)).normalized()
	var e2 := deg_to_rad(elbow(r, g, side))
	var fw := (Vector3(-sg * 0.30, 0.0, 1.0)).slide(u).normalized()
	under(r, g, r.id(s + "ForeArm"), Quaternion.IDENTITY.slerp(Quaternion(fo, (u * cos(e2) + fw * sin(e2)).normalized()), 0.85))


## how far the palm is turned back from facing the thigh, degrees
func palm(r: Rig, g: Array, side: int) -> float:
	var s: String = ["Left", "Right"][side]
	var sg := 1.0 if side == 0 else -1.0
	var gh: Quaternion = g[r.id(s + "Hand")]
	var d := (gh * ((r.off[r.id(s + "HandIndex1")] as Vector3) - (r.off[r.id(s + "HandPinky1")] as Vector3))).normalized()
	return rad_to_deg(atan2(-d.x * sg, d.z))


func gait(name: String, c: Dictionary, src: Array, r: Rig) -> Dictionary:
	var n: int = src.size()
	var hero := r == H
	var foot := [r.id("LeftFoot"), r.id("RightFoot")]
	var toe := [r.id("LeftToeBase"), r.id("RightToeBase")]
	# how far apart in the cycle the two legs are
	var rel := [[], []]
	var D := []
	for s in src:
		for side in 2:
			rel[side].append(Vector3((s[1][foot[side]] as Vector3).x - (s[1][0] as Vector3).x, (s[1][foot[side]] as Vector3).y, (s[1][foot[side]] as Vector3).z - (s[1][0] as Vector3).z))
		var d := []
		for b in Loco.nb:
			d.append(((s[0][b] as Quaternion) * (L.rest[b] as Quaternion).inverse()).normalized())
		D.append(d)
	var best := 1e9
	var sh := n * 0.5
	for i in range(int(n * 0.38 * 4), int(n * 0.62 * 4)):
		var e := 0.0
		for f in n:
			var a: Vector3 = rel[0][f]
			var b := at_v(rel[1], f + i / 4.0)
			e += pow(a.z - b.z, 2) + pow(a.y - b.y, 2)
		if e < best:
			best = e
			sh = i / 4.0
	var g_all := []
	var hips := []
	var ank := [[], []]
	var kn := [PackedFloat32Array(), PackedFloat32Array()]
	for f in n:
		var g := []
		for b in Loco.nb:
			var t := twin(b)
			var x := f + n * 0.5
			if t != b:
				x = f + sh if Loco.bones[b].begins_with("Left") else f - sh
			g.append(((D[f][b] as Quaternion).slerp(mir(at_q(D, x, t)), 0.5) * (L.rest[b] as Quaternion)).normalized())
		g_all.append(g)
		var p: Vector3 = src[f][1][0]
		var ph := []
		for s in src:
			ph.append(s[1][0])
		var p2 := at_v(ph, f + n * 0.5)
		hips.append(Vector3((p.x - p2.x) / 2.0, (p.y + p2.y) / 2.0, (p.z + p2.z) / 2.0))
		for side in 2:
			var o := at_v(rel[1 - side], f + (sh if side == 0 else -sh))
			var a: Vector3 = rel[side][f]
			ank[side].append(Vector3((a.x - o.x) / 2.0, (a.y + o.y) / 2.0, (a.z + o.z) / 2.0))
	var ratio := r.leg / L.leg
	var before := [0.0, 0.0]
	var was := ""
	for side in 2:
		var s_: String = ["Left", "Right"][side]
		var lo := 99.0
		var v := []
		for f in n:
			var s: Array = src[f]
			v.append(knee(s[1][r.id(s_ + "UpLeg")], s[1][r.id(s_ + "Leg")], s[1][foot[side]]))
			lo = minf(lo, v[-1])
		kn[side] = PackedFloat32Array(v)
		was += " %s least %.0f" % [s_, lo]
	# the feet keep their place under the hip joints, not under the hips' own point (the two bodies differ there)
	if hero:
		var dz := 0.0
		for f in n:
			for sn in ["LeftUpLeg", "RightUpLeg"]:
				dz += (H.joint(g_all[f], Vector3.ZERO, H.id(sn)).z - L.joint(g_all[f], Vector3.ZERO, L.id(sn)).z * ratio) / (2.0 * n)
		for side in 2:
			for f in n:
				ank[side][f].z += dz / ratio
		print(name, "  feet moved ", dz)
	# the soles level while they carry him (the capture holds the toes up all the way through the step)
	var say := ""
	for side in 2:
		var ys := PackedFloat32Array()
		for f in n:
			ys.append(ank[side][f].y)
		var so := ys.duplicate()
		so.sort()
		var tilt := PackedFloat32Array()
		for f in n:
			if ys[f] < so[0] + 0.012:
				tilt.append(asin(((g_all[f][foot[side]] as Quaternion) * ((H.rest[foot[side]] as Quaternion).inverse() * Vector3(0, 0, 1))).y))
		tilt.sort()
		var t: float = tilt[tilt.size() / 2]
		say += " %.0f" % rad_to_deg(t)
		for f in n:
			var fw := (g_all[f][foot[side]] as Quaternion) * ((H.rest[foot[side]] as Quaternion).inverse() * Vector3(1, 0, 0))
			var q := Quaternion(Vector3(fw.x, 0, fw.z).normalized(), t)
			for b in [foot[side], toe[side]]:
				g_all[f][b] = (q * (g_all[f][b] as Quaternion)).normalized()
	# the capture's floor: what its own man's soles stand on
	var floor_y := 0.0
	for side in 2:
		var lows := []
		for f in n:
			lows.append(L.low_at(ank[side][f], g_all[f][foot[side]], g_all[f][toe[side]], side))
		lows.sort()
		floor_y += float(lows[int(n * 0.12)]) / 2.0
	# his own feet on the ground
	var on := [PackedFloat32Array(), PackedFloat32Array()]
	for side in 2:
		var lows := PackedFloat32Array()
		for f in n:
			var a: Vector3 = ank[side][f]
			a = Vector3(a.x * ratio, r.ankle0 + (a.y - floor_y - L.ankle0) * ratio, a.z * ratio)
			ank[side][f] = a
			lows.append(r.low_at(a, g_all[f][foot[side]], g_all[f][toe[side]], side))
		var t := name + " sole: "
		# a walking foot carries him from its foremost place to its hindmost
		var f0 := 0
		var f1 := 0
		for f in n:
			if ank[side][f].z > ank[side][f0].z:
				f0 = f
			if ank[side][f].z < ank[side][f1].z:
				f1 = f
		var span := posmod(f1 - f0, n)
		for f in n:
			var w := 1.0 - smoothstep(0.008, 0.035, lows[f])
			if GAITS[name][0] < 1.0:
				var q := float(posmod(f - f0 + n / 4, n)) - n / 4
				w = smoothstep(-3.0, 1.0, q) * (1.0 - smoothstep(span - 2.0, span + 1.0, q))
			on[side].append(w)
			if f % maxi(1, n / 16) == 0:
				t += "%.1f(%.1f) " % [lows[f] * 100, w]
		if OS.get_environment("DBG") != "" and side == 0:
			print(t)
		var cor := PackedFloat32Array()
		for f in n:
			cor.append(maxf(-lows[f] * on[side][f], 0.004 - lows[f]) if lows[f] < 0.004 else -lows[f] * on[side][f])
		for f in n:
			ank[side][f].y += cor[f]
	# the hips: as high as the leg that carries him wants it
	var half: float = GAITS[name][0]
	var most: float = GAITS[name][1]
	var add := PackedFloat32Array()
	var wt := PackedFloat32Array()
	var topmost := PackedFloat32Array()
	for f in n:
		var p := Vector3(hips[f].x * ratio, hip_y(hips[f].y - floor_y, r), hips[f].z * ratio)
		hips[f] = p
		var sum := 0.0
		var ws := 1e-4
		var top := 9.0
		for side in 2:
			var s_: String = ["Left", "Right"][side]
			var h := r.joint(g_all[f], p, r.id(s_ + "UpLeg"))
			var a: Vector3 = ank[side][f] + Vector3(p.x, 0, p.z)
			var flat := pow(h.x - a.x, 2) + pow(h.z - a.z, 2)
			var k0 := (at_f(kn[side], f) + at_f(kn[1 - side], f + (sh if side == 0 else -sh))) / 2.0
			var k1 := minf(5.0 + maxf(k0 - 5.0, 0.0) * half, most) if half < 1.0 else k0
			var y := a.y + sqrt(maxf(pow(chord(r, k1), 2) - flat, 0.01)) - h.y
			top = minf(top, a.y + sqrt(maxf(pow(chord(r, 3.0), 2) - flat, 0.01)) - h.y)
			sum += y * on[side][f]
			ws += on[side][f]
		add.append(sum / ws)
		wt.append(minf(ws, 1.0))
		topmost.append(top)
	# in the air between steps the hips follow on from the steps beside
	for it in 200:
		var nx := add.duplicate()
		for f in n:
			if wt[f] < 0.5:
				nx[f] = (add[posmod(f - 1, n)] + add[(f + 1) % n]) / 2.0
		add = nx
	for it in 3:
		add = ring(add, 1.1)
		for f in n:
			add[f] = minf(add[f], topmost[f])
	# the upper body's loose swing (Loco.LOOSE) is worked in for the hero: his legs are fitted to it here
	var q_all := []
	for f in n:
		q_all.append(r.local(g_all[f]))
	if hero and name != "Slouch walk" and name != "Sprint":
		var mean := []
		for b in Loco.nb:
			var acc := Vector4.ZERO
			for f in n:
				var q: Quaternion = q_all[f][b]
				if q.dot(q_all[0][b]) < 0.0:
					q = -q
				acc += Vector4(q.x, q.y, q.z, q.w)
			acc = acc.normalized()
			mean.append(Quaternion(acc.x, acc.y, acc.z, acc.w))
		for f in n:
			for b in Loco.nb:
				q_all[f][b] = Loco.amp({"mean": mean}, b, q_all[f][b], float(Loco.LOOSE.get(Loco.bones[b], 1.0)))
	var hp := PackedVector3Array()
	var out := []
	var t0 := ""
	var el := PackedFloat32Array()
	for f in n:
		var g: Array = r.fk(q_all[f], Vector3.ZERO)[0]
		for side in 2:
			g[foot[side]] = g_all[f][foot[side]]
			g[toe[side]] = g_all[f][toe[side]]
			if name == "Run" or name == "Sprint":
				var e := elbow(r, g, side)
				bend_elbow(r, g, side, 92.0 + 0.5 * (e - 92.0) - e)
			el.append(elbow(r, g, side))
		var p: Vector3 = hips[f] + Vector3(0, add[f], 0)
		var k := legs(r, g, p, [ank[0][f] + Vector3(p.x, 0, p.z), ank[1][f] + Vector3(p.x, 0, p.z)])
		if OS.get_environment("DBG") != "" and name == "Walk" and f in [0, 4, 8, 16] and not hero:
			print("LEG ", f, " k ", k, " l1 ", (r.off[r.id("LeftLeg")] as Vector3).length() * r.k, " l2 ", (r.off[r.id("LeftFoot")] as Vector3).length() * r.k, " hips ", p.snappedf(0.001), " was ", (src[f][1][0] as Vector3).snappedf(0.001), " joint ", (r.fk(r.local(g), r.hp_of(p))[1][r.id("LeftUpLeg")] as Vector3).snappedf(0.001), " was ", (src[f][1][r.id("LeftUpLeg")] as Vector3).snappedf(0.001), " ankle ", (ank[0][f] + Vector3(p.x, 0, p.z)).snappedf(0.001), " was ", (src[f][1][foot[0]] as Vector3).snappedf(0.001), " add ", add[f], " wt ", wt[f], " top ", topmost[f], " floor ", floor_y, " on ", on[0][f], " ", on[1][f])
		if f % maxi(1, n / 14) == 0:
			t0 += "%d/%d " % [k[0], k[1]]
		var l := r.local(g)
		fingers(r, l, 0.72 if name == "Run" else (0.9 if name == "Sprint" else 0.12))
		out.append(l)
		hp.append(r.hp_of(p))
	el.sort()
	var d := pack(c, out, hp, r)
	if half < 1.0:
		# a walk's speed as it was measured, for his legs; the left foot comes down where it is foremost
		d.speed = float(c.speed) * ratio
		var f0 := 0
		for f in n:
			if ank[0][f].z > ank[0][f0].z:
				f0 = f
		d.ph0 = float((f0 + 1) % n) / n
	print("%-12s %s  legs apart %.2f of the cycle; feet tilted%s; knees were%s; now L/R %s; elbows %.0f..%.0f; hips raised %.3f..%.3f; speed %.2f (was %.2f) ph0 %.2f (was %.2f)" % [name, "hero" if hero else "lib", sh / n, say, was, t0, el[0], el[-1], arr_min(add), arr_max(add), d.speed, c.speed, d.ph0, c.ph0])
	return d


func _roll(d: Quaternion) -> Quaternion:
	var x := d * Vector3.RIGHT
	return Quaternion(Vector3(x.x, 0, x.z).normalized(), x)


func _at(i: int, v: Vector3) -> Dictionary:
	return {i: v}


func at_f(a: PackedFloat32Array, x: float) -> float:
	var n := a.size()
	x = fposmod(x, float(n))
	return lerpf(a[int(x) % n], a[(int(x) + 1) % n], x - floorf(x))


func arr_min(a: PackedFloat32Array) -> float:
	var v := 9.0
	for x in a:
		v = minf(v, x)
	return v


func arr_max(a: PackedFloat32Array) -> float:
	var v := -9.0
	for x in a:
		v = maxf(v, x)
	return v
