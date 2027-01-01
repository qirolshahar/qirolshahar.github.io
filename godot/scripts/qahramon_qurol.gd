class_name QahramonQurol
extends RefCounted
## v152: how the rebuilt hero holds his guns. His own hand was closed on the very gun by calculation (tools/qahramon/grips.py:
## palm in the web of the thumb, every finger pad resting on the grip); this keeps the hands on the gun while the body
## stands, walks, runs and aims: the gun has its place before the chest or the eye, the arms reach for it, the head looks
## over the sights, the feet stand apart. The rifle is carried in both hands; the pistol hangs in the right one.
const FILE := "res://models/qahramon/ushlash.json"
const KEYS := ["", "glock", "ak47"]
const SIGHT := [Vector3.ZERO, Vector3(0, 0.006, -0.03), Vector3(0, 0.062, 0.18)]   ## the sights, in the gun's own frame
const BUTT := Vector3(0, -0.045, -0.24)
const BODY := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm",
	"LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot",
	"LeftEye", "RightEye"]
var sk: Skeleton3D
var grip := {}            ## name: {"t": the hand's frame in the gun's, "q": 15 finger turns}
var fingers := {"Left": PackedInt32Array(), "Right": PackedInt32Array()}
var b := {}
var ax := {}
var _kept := []           ## [bone, position, rotation] of this physics frame, so that a second picture of it starts afresh
var _frame := -1
var _run := 0.0
var _carry := 0.0
var _stand := 0.0
var _gun := Transform3D()
var two_hands := false    ## both hands hold it now (the arms' small layers must rest)


static func on(s: Skeleton3D) -> QahramonQurol:
	if s == null or s.find_bone("LeftForeArmTwist2") < 0 or not FileAccess.file_exists(FILE):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if not (d is Dictionary):
		return null
	var o := QahramonQurol.new()
	o.sk = s
	o.ax = QahramonAxes.of(s)
	for n in BODY:
		o.b[n] = s.find_bone(n)
	for side in ["Left", "Right"]:
		for n in d.names:
			o.fingers[side].append(s.find_bone(side + "Hand" + String(n)))
	for k in d:
		if k == "names":
			continue
		var g: Dictionary = d[k]
		var q := []
		for v in g.q:
			q.append(Quaternion(v[0], v[1], v[2], v[3]).normalized())
		o.grip[k] = {"t": Transform3D(Basis(Quaternion(g.r[0], g.r[1], g.r[2], g.r[3]).normalized()), Vector3(g.o[0], g.o[1], g.o[2])), "q": q}
	for n in o.b:
		if o.b[n] < 0:
			return null
	return o


## the guns in the right hand (a socket under the hand's attachment)
func seat(socket: Node3D, guns: Array) -> void:
	socket.transform = Transform3D(Basis().scaled(Vector3.ONE * 100.0), Vector3.ZERO)
	for k in [1, 2]:
		if guns[k]:
			(guns[k] as Node3D).transform = (grip[KEYS[k] + "_R"].t as Transform3D).affine_inverse()


func _keep() -> void:
	var f := Engine.get_physics_frames()
	if f == _frame:
		for e in _kept:
			sk.set_bone_pose_position(e[0], e[1])
			sk.set_bone_pose_rotation(e[0], e[2])
		return
	_frame = f
	_kept.clear()
	for n in b:
		_kept.append([b[n], sk.get_bone_pose_position(b[n]), sk.get_bone_pose_rotation(b[n])])
	for side in fingers:
		for i in fingers[side]:
			_kept.append([i, sk.get_bone_pose_position(i), sk.get_bone_pose_rotation(i)])


func _g(n: String) -> Transform3D:
	return sk.get_bone_global_pose(b[n])


## a bone's turn in skeleton space, `w` of the way
func _put(n: String, g: Basis, w := 1.0) -> void:
	var i: int = b[n]
	var pg := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
	var q := Quaternion((pg.inverse() * g).orthonormalized())
	sk.set_bone_pose_rotation(i, q if w >= 0.999 else sk.get_bone_pose_rotation(i).slerp(q, w))


func _turn(n: String, q: Quaternion) -> void:
	_put(n, Basis(q) * _g(n).basis.orthonormalized())


func _close(side: String, key: String, w: float, other := "", k := 0.0) -> void:
	var q: Array = grip[key].q
	var f: PackedInt32Array = fingers[side]
	for i in f.size():
		var to: Quaternion = q[i]
		if other != "" and k > 0.0:
			to = to.slerp(grip[other].q[i], k)
		sk.set_bone_pose_rotation(f[i], sk.get_bone_pose_rotation(f[i]).slerp(to, w))


## one limb: the joint bends in its own hinge (the library's: about -Z), towards `pole`
func _limb(a: String, m: String, e: String, to: Vector3, pole: Vector3, w: float) -> void:
	var A := _g(a).origin
	var l1 := A.distance_to(_g(m).origin)
	var l2 := _g(m).origin.distance_to(_g(e).origin)
	var at := to - A
	var d := clampf(at.length(), absf(l1 - l2) + 0.5, (l1 + l2) * 0.9985)
	var x := at.normalized()
	var p := (pole - A).slide(x)
	p = p.normalized() if p.length() > 0.01 else ax.up
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var u1 := x * c + p * sqrt(1.0 - c * c)
	var u2 := (x * d - u1 * l1).normalized()
	var z := x.cross(p).normalized()
	_put(a, Basis(u1, z.cross(u1), z), w)
	_put(m, Basis(u2, z.cross(u2), z), w)


## once a picture; `g` is the arsenal, `hero` the player
func pose(g: Arsenal, dt: float) -> void:
	var kind := g.kind
	var hero := g.hero
	_keep()
	var e := smoothstep(0.0, 1.0, g._blend)
	var free: bool = not hero.hold and not g.stowed
	_carry = move_toward(_carry, 1.0 if kind == 2 and free else 0.0, dt * 4.5)
	two_hands = kind == 2 or e > 0.0
	var key: String = KEYS[kind]
	var trig := e * (1.0 if g._cool < 0.5 or kind == 2 else 0.6)
	_close("Right", key + "_R_off", 1.0, key + "_R", trig)
	if kind == 1 and e <= 0.001:
		_stand = 0.0
		return
	var w := e if kind == 1 else maxf(e, _carry)
	if w <= 0.001:
		return
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var f := xf.basis.get_scale().x * 100.0        # how much the whole man is scaled
	var F := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var R := F.cross(Vector3.UP)
	var U := Vector3.UP
	var sF := (inv.basis * F).normalized()
	var sR := (inv.basis * R).normalized()
	var sU := (inv.basis * U).normalized()
	var v := Vector2(hero.velocity.x, hero.velocity.z).length()
	var focus := g.aim_from + g.aim_dir * 40.0
	var pitch := asin(clampf(g.aim_dir.y, -0.99, 0.99))
	# ---- the feet: apart, the left one ahead, knees soft
	_stand = lerpf(_stand, e * (1.0 - smoothstep(0.08, 0.5, v)) * (1.0 if hero.is_on_floor() else 0.0), 1.0 - exp(-dt * 9.0))
	if _stand > 0.004:
		_feet(hero, inv, F, R, U, kind)
	# ---- the chest: with a rifle the left shoulder comes forward, and it bends with the aim
	if e > 0.0:
		var yaw_c := -0.42 if kind == 2 else -0.08
		_turn("Spine1", Quaternion(sU, yaw_c * 0.45 * e) * Quaternion(sR, (pitch * 0.25 - 0.05) * e))
		_turn("Spine2", Quaternion(sU, yaw_c * 0.55 * e) * Quaternion(sR, (pitch * 0.30 - 0.05) * e))
		if g._kick > 0.0:
			_turn("Spine2", Quaternion(sR, 0.045 * g._kick * g._kick))
	# ---- the head looks where the gun points, the cheek comes down to the stock
	if e > 0.0:
		var eye0 := xf * ((_g("LeftEye").origin + _g("RightEye").origin) * 0.5)
		var to := (inv.basis * (focus - eye0)).normalized()
		var keep := [_g("LeftShoulder").basis.orthonormalized(), _g("RightShoulder").basis.orthonormalized()]
		var B0 := Basis(ax.left, ax.up, ax.fwd)
		var l := sU.cross(to).normalized()
		var look := Basis(l, to.cross(l), to)
		var roll := 0.20 if kind == 2 else 0.03
		look = Basis(Quaternion(to, roll)) * Basis(Quaternion(l, 0.10)) * look
		var nk := Basis(Quaternion(l, 0.26 if kind == 2 else 0.12)) * Basis(Quaternion(to, roll * 0.6))
		_put("Neck", nk * _g("Neck").basis.orthonormalized(), e)
		_put("Head", look * B0.inverse() * sk.get_bone_global_rest(b.Head).basis.orthonormalized(), e * 0.94)
		_put("LeftShoulder", keep[0])
		_put("RightShoulder", keep[1])
	# ---- where the gun is
	var sr := xf * _g("RightArm").origin
	var sl := xf * _g("LeftArm").origin
	var hr: Transform3D = grip[key + "_R"].t
	var hl: Transform3D = grip[key + "_L"].t
	var aim := Transform3D()
	if e > 0.0:
		if kind == 1:
			var eye := xf * ((_g("LeftEye").origin + _g("RightEye").origin) * 0.5) + R * 0.012
			var dir := (focus - eye).normalized()
			aim.basis = Basis.looking_at(-dir, U)
			var at := eye - aim.basis * SIGHT[1] * f - U * 0.012
			# as far out as the right arm goes with the elbow a little bent
			var arm := (_g("RightArm").origin.distance_to(_g("RightForeArm").origin) + _g("RightForeArm").origin.distance_to(_g("RightHand").origin)) * xf.basis.get_scale().x * 0.93
			var q := at + aim.basis * hr.origin * f - sr
			var h := q.dot(dir)
			var disc := h * h - q.length_squared() + arm * arm
			aim.origin = at + dir * (-h + sqrt(maxf(disc, 0.0)))
		else:
			var pocket := sr + (sl - sr).normalized() * 0.045 + U * 0.055 + F * 0.035
			var dir := (focus - pocket - U * 0.10).normalized()
			aim.basis = Basis(Quaternion(dir, 0.05)) * Basis.looking_at(-dir, U)
			aim.origin = pocket - aim.basis * BUTT * f
		if g._kick > 0.0:
			var k := g._kick * g._kick * (3.0 - 2.0 * g._kick)
			aim.origin -= aim.basis.z * (0.035 if kind == 1 else 0.020) * k
			var up := Basis(aim.basis.x, -(0.20 if kind == 1 else 0.05) * k) * Basis(U, 0.04 * g._kick_side * k)
			aim = Transform3D(up * aim.basis, aim.origin)
	_gun = aim
	if kind == 2 and e < 1.0:
		_run = lerpf(_run, smoothstep(1.9, 3.4, v), 1.0 - exp(-dt * 6.0))
		var C := (sr + sl) * 0.5
		var L := (sl - sr).slide(U).normalized()
		var Fc := (L.cross(U) + F).normalized()
		L = U.cross(Fc)
		# standing and walking: the muzzle low and to the left; running: across the chest, muzzle up
		var low := _frame3((Fc * 0.60 + L * 0.46 - U * 0.62).normalized(), (U + L * 0.10).normalized(), C + Fc * 0.215 - U * 0.215 - L * 0.115, f)
		var port := _frame3((Fc * 0.36 + L * 0.66 + U * 0.44).normalized(), (U * 0.85 - L * 0.1 + Fc * 0.35).normalized(), C + Fc * 0.225 - U * 0.235 - L * 0.135, f)
		var rest := Transform3D(Basis(Quaternion(low.basis).slerp(Quaternion(port.basis), _run)), low.origin.lerp(port.origin, _run))
		_gun = rest if e <= 0.0 else Transform3D(Basis(Quaternion(rest.basis).slerp(Quaternion(aim.basis), e)), rest.origin.lerp(aim.origin, e))
	# ---- the arms
	var re := smoothstep(0.0, 1.0, g._reload / Arsenal.RELOAD[kind]) if g._reload > 0.0 else 0.0
	if g._reload > 0.0:      # reloading: the gun tips inwards, the left hand goes for a full magazine and back
		var t: float = 1.0 - g._reload / Arsenal.RELOAD[kind]
		re = smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.86, 1.0, t))
		_gun.basis = Basis(Quaternion(_gun.basis.z, -0.45 * re)) * Basis(Quaternion(_gun.basis.x, -0.22 * re)) * _gun.basis
	var rh := Transform3D(_gun.basis * hr.basis, _gun.origin + _gun.basis * hr.origin * f)
	var lh := Transform3D(_gun.basis * hl.basis, _gun.origin + _gun.basis * hl.origin * f)
	if re > 0.0:
		var t: float = 1.0 - g._reload / Arsenal.RELOAD[kind]
		var mag := _gun.origin + _gun.basis * (Vector3(0.0, -0.17, 0.20) if kind == 2 else Vector3(0.0, -0.125, -0.02)) * f + _gun.basis.x * 0.05 - _gun.basis.z * 0.07
		var belt := xf * _g("Hips").origin - R * 0.20 + F * 0.10 + U * 0.02
		var k := smoothstep(0.24, 0.42, t) * (1.0 - smoothstep(0.50, 0.68, t))
		lh.origin = lh.origin.lerp(mag.lerp(belt, k), re)
	var down := e if kind == 2 else 1.0
	_limb("RightArm", "RightForeArm", "RightHand", inv * rh.origin, inv * (sr - U * 0.60 + R * lerpf(0.42, 0.34, down) - F * lerpf(0.30, 0.05, down)), w)
	_put("RightHand", (inv.basis * rh.basis).orthonormalized(), w)
	_limb("LeftArm", "LeftForeArm", "LeftHand", inv * lh.origin, inv * (sl - U * 0.62 - R * (0.18 if kind == 2 and e > 0.5 else 0.36) + F * 0.02), w)
	_put("LeftHand", (inv.basis * lh.basis).orthonormalized(), w)
	_close("Left", key + "_L", w * (1.0 - 0.45 * re))


## the rifle by its direction, its upright and where its pistol grip is
func _frame3(z: Vector3, up: Vector3, at: Vector3, f: float) -> Transform3D:
	var x := up.cross(z).normalized()
	var o := Basis(x, z.cross(x), z)
	return Transform3D(o, at - o * Arsenal.GRIP[2] * f)


func _feet(hero: Hero, inv: Transform3D, F: Vector3, R: Vector3, U: Vector3, kind: int) -> void:
	var s := _stand
	var xf := sk.global_transform
	var o := hero.global_position
	var was := {}
	for n in ["Left", "Right"]:
		var t := xf * _g(n + "Foot")
		was[n] = [t.origin, _g(n + "Foot").basis.orthonormalized()]
	var hip: int = b.Hips
	var h := xf * _g("Hips").origin
	var to := Vector3(o.x, h.y - 0.032, o.z) + F * 0.015
	var pin := sk.get_bone_global_pose(sk.get_bone_parent(hip)).affine_inverse() if sk.get_bone_parent(hip) >= 0 else Transform3D()
	sk.set_bone_pose_position(hip, pin * (inv * h.lerp(to, s)))
	for n in ["Left", "Right"]:
		var sd := -1.0 if n == "Left" else 1.0
		var ahead := (0.17 if n == "Left" else -0.15) * (1.0 if kind == 2 else 0.8)
		var p: Vector3 = was[n][0]
		var aim_p := Vector3(o.x, p.y, o.z) + F * ahead + R * sd * 0.135
		p = p.lerp(aim_p, s)
		_limb(n + "UpLeg", n + "Leg", n + "Foot", inv * p, inv * (p + U * 0.45 + F * 1.2 + R * sd * 0.22), s)
		var sU := (inv.basis * U).normalized()
		_put(n + "Foot", Basis(Quaternion(sU, (0.10 if n == "Left" else -0.42) * s)) * (was[n][1] as Basis))
