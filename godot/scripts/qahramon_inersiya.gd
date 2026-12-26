class_name QahramonInersiya
extends SkeletonModifier3D
## Overlapping action (v132): the parts of the hero's body do not move in lockstep with his feet. When he sets off,
## pulls up, swerves or turns, the chest, the head, the arms and the forearms each follow with their own weight and
## settle a moment later (small springs that swing past and come back), as a real body does. The player feeds it
## the body's speed changes and turn rate each frame. Eight springs and nine bones turned: next to nothing.
var amount := 1.0          ## the player lowers it while aiming, driving or in the air
var amount_steady := 1.0
var run_k := 0.0           ## v136: how much of the gait is running; the elbows open up so the arms swing free
var walk_k := 0.0          ## v136: how much is walking; the forearms hang lower, not held in front
var shift := 0.0           ## v135: standing, which foot carries the weight (-1 right .. 1 left); the chest leans back over it   ## the steady head and trailing hands; the player lowers it while seated or held
## each spring: [value, velocity, frequency Hz, damping ratio]
var _s := {
	"pitch": [0.0, 0.0, 1.5, 0.42],   # chest: forward on a stop, back on a start
	"head": [0.0, 0.0, 1.05, 0.33],   # the head nods after the chest, later and looser
	"arm": [0.0, 0.0, 1.25, 0.38],    # both arms swing on after a stop, hang back on a start
	"fore": [0.0, 0.0, 1.8, 0.28],    # the forearms after the arms
	"roll": [0.0, 0.0, 1.4, 0.45],    # the chest tips out of a swerve
	"sway": [0.0, 0.0, 1.15, 0.3],    # the arms swing out of a swerve
	"twist": [0.0, 0.0, 1.7, 0.5],    # the chest follows the hips round a turn a moment late
	"nod": [0.0, 0.0, 2.2, 0.35],     # the head steadies against the chest
}
var _ax := {}
var _b := {}
var _yr_s := 0.0
## v134: the head keeps the eyes steady and the hands trail the forearms. Each keeps a slowly following copy of
## its own turn (in the body's frame) and is turned part of the way back to it, so the quick shakes of the step
## are taken out while every real move still comes through, a moment late.
const STEADY := [["Head", 0.3, 7.0], ["Neck", 0.1, 9.0], ["LeftHand", 0.65, 7.5], ["RightHand", 0.65, 7.5]]
var _st: Array = []      # [bone, amount, rate, smoothed rotation, has]

func setup(sk: Skeleton3D) -> bool:
	_ax = QahramonAxes.of(sk)
	if _ax.is_empty():
		return false
	for n in ["Spine1", "Spine2", "Neck", "Head", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftShoulder", "RightShoulder"]:
		_b[n] = sk.find_bone(n)
	for d in STEADY:
		var i := sk.find_bone(d[0])
		if i >= 0:
			_st.append([i, d[1], d[2], Quaternion.IDENTITY, false])
	return _b.Spine2 >= 0 and _b.Head >= 0


func _spring(k: String, target: float, dt: float) -> void:
	var s: Array = _s[k]
	var w := TAU * float(s[2])
	var z: float = s[3]
	# two half steps keep it steady at a low frame rate
	var h := dt * 0.5
	for i in 2:
		s[1] += (w * w * (target - s[0]) - 2.0 * z * w * s[1]) * h
		s[0] += s[1] * h


## a_fwd, a_side: the body's change of speed along and across its facing (m/s each second, left positive);
## yaw_rate: how fast he turns (rad/s, left positive)
func feed(dt: float, a_fwd: float, a_side: float, yaw_rate: float, speed: float) -> void:
	dt = minf(dt, 0.05)
	var k := amount
	a_fwd = clampf(a_fwd, -9.0, 9.0) * k
	a_side = clampf(a_side, -9.0, 9.0) * k
	# a stop throws the chest on more than a start holds it back: setting off, he leans into the step (anticipation)
	_spring("pitch", clampf(-a_fwd * (0.019 if a_fwd < 0.0 else 0.006), -0.07, 0.17), dt)
	_spring("arm", clampf(-a_fwd * 0.036, -0.26, 0.32), dt)
	_spring("fore", float(_s.arm[0]) * 0.7, dt)
	_spring("head", clampf(-a_fwd * (0.008 if a_fwd < 0.0 else 0.003), -0.04, 0.09) - float(_s.pitch[0]) * 0.3, dt)
	_spring("roll", clampf(a_side * 0.006, -0.08, 0.08), dt)
	_spring("sway", clampf(-a_side * 0.02, -0.16, 0.16), dt)
	# the chest's lag on a turn is how far the turn's rate is ahead of where the chest has got to
	var e := Loco.ease_to(_yr_s, 0.0, clampf(yaw_rate, -8.0, 8.0), 0.11, dt)
	_yr_s = e.x
	_spring("twist", clampf((_yr_s - yaw_rate) * 0.055, -0.2, 0.2) * k, dt)
	_spring("nod", -float(_s.twist[0]) * 0.6, dt)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _ax.is_empty():
		return
	var up: Vector3 = _ax.up
	var left: Vector3 = _ax.left
	var fwd: Vector3 = _ax.fwd
	var p: float = _s.pitch[0]
	var r: float = _s.roll[0]
	var t: float = _s.twist[0]
	r += shift * 0.035
	if run_k + walk_k <= 0.01 and absf(p) + absf(r) + absf(t) + absf(float(_s.arm[0])) + absf(float(_s.sway[0])) + absf(float(_s.head[0])) < 0.0005:
		_steady(sk)
		return
	# chest: forward and back about the hips' left axis, tipped sideways, twisted round
	for pair in [["Spine1", 0.4], ["Spine2", 0.6]]:
		var i: int = _b[pair[0]]
		if i >= 0:
			var w: float = pair[1]
			QahramonAxes.turn(sk, i, Quaternion(left, p * w) * Quaternion(fwd, r * w) * Quaternion(up, t * w))
	# head: its own nod and the steadying against the chest's twist
	var hd: float = _s.head[0]
	var nd: float = _s.nod[0]
	if _b.Neck >= 0:
		QahramonAxes.turn(sk, _b.Neck, Quaternion(left, hd * 0.4) * Quaternion(up, nd * 0.4))
	QahramonAxes.turn(sk, _b.Head, Quaternion(left, hd * 0.6) * Quaternion(up, nd * 0.6) * Quaternion(fwd, -r * 0.5))
	# posture (v137): walking and running, the collarbones stay back and down and the chest stays open, as an
	# upright person carries them; the capture rolls the shoulders forward as the arms swing
	var mv := walk_k + run_k
	if mv > 0.01:
		if _b.Spine2 >= 0:
			QahramonAxes.turn(sk, _b.Spine2, Quaternion(left, -deg_to_rad(2.5) * mv))
		if _b.Neck >= 0:
			# running, the head stays over the shoulders instead of jutting forward
			QahramonAxes.turn(sk, _b.Neck, Quaternion(left, -deg_to_rad(7.0) * run_k))
		for pr in [["LeftShoulder", 1.0], ["RightShoulder", -1.0]]:
			var ic: int = _b.get(pr[0], -1)
			if ic >= 0:
				QahramonAxes.turn(sk, ic, Quaternion(up, deg_to_rad(10.0) * mv * float(pr[1])) * Quaternion(fwd, -deg_to_rad(2.5) * mv * float(pr[1])))
	# arms: forward on a stop (a turn about left with a negative angle brings a hanging arm forward), out of a swerve
	var a: float = _s.arm[0]
	var sw: float = _s.sway[0]
	var fo: float = _s.fore[0]
	for side in ["Left", "Right"]:
		var ia: int = _b[side + "Arm"]
		if ia >= 0:
			# running, the swing is centred a little further forward (the capture's arms reach far back)
			QahramonAxes.turn(sk, ia, Quaternion(left, -a - deg_to_rad(10.0) * run_k) * Quaternion(fwd, sw))
		var iff: int = _b[side + "ForeArm"]
		if iff >= 0:
			QahramonAxes.turn(sk, iff, Quaternion(left, -fo * 0.6 + deg_to_rad(24.0) * run_k + deg_to_rad(22.0) * walk_k))
	_steady(sk)


## v136: a head turned far round on the neck alone folds the skin under the jaw. Share the turn the way a
## person does: the head about half of it on the neck, the neck the rest on the chest, the chest whatever is left
## beyond that, and never more than about 80 degrees from the chest in all.
const HEAD_MAX := 0.5      # rad, the head on the neck
const NECK_MAX := 0.5      # rad, the neck on the chest
const ALL_MAX := 1.4       # rad, the head from the chest
static func guard_neck(sk: Skeleton3D, ax: Dictionary) -> void:
	var hb := sk.find_bone("Head")
	var nb := sk.find_bone("Neck")
	var cb := sk.find_bone("Spine2")
	if hb < 0 or nb < 0 or cb < 0:
		return
	var up: Vector3 = ax.up
	var yh := _yaw(sk, hb, nb, ax)
	if absf(yh) > HEAD_MAX:
		var e := yh - signf(yh) * HEAD_MAX
		QahramonAxes.turn(sk, nb, Quaternion(up, e))
		QahramonAxes.turn(sk, hb, Quaternion(up, -e))
	var yn := _yaw(sk, nb, cb, ax)
	if absf(yn) > NECK_MAX:
		var e2 := yn - signf(yn) * NECK_MAX
		QahramonAxes.turn(sk, cb, Quaternion(up, e2 * 0.6))
		QahramonAxes.turn(sk, nb, Quaternion(up, -e2 * 0.6))
		yn = _yaw(sk, nb, cb, ax)
	var ya := _yaw(sk, hb, cb, ax)
	if absf(ya) > ALL_MAX:
		QahramonAxes.turn(sk, hb, Quaternion(up, -(ya - signf(ya) * ALL_MAX)))


## how far bone a is turned round from bone b about the body's up direction, from their rest poses
static func _yaw(sk: Skeleton3D, a: int, b: int, ax: Dictionary) -> float:
	var up: Vector3 = ax.up
	var fw: Vector3 = ax.fwd
	var fa := (sk.get_bone_global_pose(a).basis * sk.get_bone_global_rest(a).basis.inverse() * fw).slide(up)
	var fb := (sk.get_bone_global_pose(b).basis * sk.get_bone_global_rest(b).basis.inverse() * fw).slide(up)
	if fa.length_squared() < 1e-6 or fb.length_squared() < 1e-6:
		return 0.0
	return fb.normalized().signed_angle_to(fa.normalized(), up)


func _steady(sk: Skeleton3D) -> void:
	var dt := minf(get_process_delta_time(), 0.05)
	for d in _st:
		var i: int = d[0]
		var g := sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
		if not d[4] or g.angle_to(d[3]) > 1.0:
			d[3] = g
			d[4] = true
			continue
		var sm: Quaternion = (d[3] as Quaternion).slerp(g, 1.0 - exp(-float(d[2]) * dt)).normalized()
		d[3] = sm
		var k: float = d[1] * amount_steady
		if k > 0.001:
			QahramonAxes.turn(sk, i, (g.slerp(sm, k) * g.inverse()).normalized())
	guard_neck(sk, _ax)
