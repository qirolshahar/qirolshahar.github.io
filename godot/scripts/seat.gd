class_name Seat
extends Node
## The hero's body against a car: reaching for the door handle, ducking in, sitting with the feet on the pedals and
## the hands on the wheel (turning it with the steering), and the reverse on the way out. Laid over the motion
## capture every frame with two-bone IK; main drives the blends (sit, duck, hand targets) through the steps.

const PLACES := preload("res://scripts/seat_places.gd").PLACES

var hero: Hero
var car: Car = null            ## the car the body is posed against; null: nothing to do
var sit := 0.0                 ## 0 standing .. 1 seated
var duck := 0.0                ## head and back bowed under the door frame
var exterior_reach:=0.0       ## bending down toward the outside handle with both feet on the pavement
var place := 0.0               ## 0: the hero stays where main put it .. 1: hips on the seat, tilted with the car
var yaw_k := 0.0               ## 0: the hero's own yaw .. 1: facing the car's way
var wheel := 0.0               ## hands on the steering wheel
var base := Vector3.ZERO       ## where main stands the hero in a transition (place blends from here to the seat)
var hand_r := Vector3.ZERO     ## world target for the right hand (door handle) and its weight
var hand_r_w := 0.0
var hand_l := Vector3.ZERO     ## world target for the left hand (pulling the door shut, pushing it open)
var hand_l_w := 0.0
var leg_in := [0.0, 0.0]       ## left, right leg: 0 foot outside on the ground .. 1 in the footwell (lifted over the sill between)
var legs_out := false          ## in a transition: the feet still outside stand on foot_out, not where the capture puts them
var foot_out := Vector3.ZERO   ## world point on the ground beside the open door where the outside feet stand
var outside_targets: Array[Vector3] = [] ## independent planted ankle goals during each step through the opening
var outside_w:=1.0            ## blend off the outside goals as the actor returns to ordinary walking
var roll := 0.0                ## sideways lean of the body (positive: the top towards the hero's right, into the car)
var _recline := 0.0            ## extra lean back so the head stays under the roof (worked out while seated)
var _hdrop := 0.0              ## and how much lower the hips sit, if leaning back is not enough
var _fit_car := 0              ## the car those two were worked out for
var _steer := 0.0
var _sk: Skeleton3D
var _b := {}


func setup(h: Hero) -> void:
	hero = h
	process_priority = 60
	rebind()


func rebind() -> void:
	_sk = hero.skel
	_b.clear()
	if _sk == null:
		return
	for n in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm",
			"RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
		_b[n] = _sk.find_bone(n)
	for side in ["Left", "Right"]:
		var fingers := PackedInt32Array()
		for f in ["Index", "Middle", "Ring", "Pinky"]:
			for j in 3:
				fingers.append(_sk.find_bone(side + "Hand" + f + str(j + 1)))
		_b[side + "Fingers"] = fingers
		_b[side + "Idx"] = _sk.find_bone(side + "HandIndex1")
		_b[side + "Pk"] = _sk.find_bone(side + "HandPinky1")


func active() -> bool:
	return car != null and is_instance_valid(car)


# ---------------------------------------------------------------- the car's driving position, in the car's frame
## hip point on the driver's seat (the door side is +X)
static func hip_local(c: Car) -> Vector3:
	var p: Array = PLACES.get(c.model_id, [])
	if not p.is_empty():
		return Vector3(p[2], c.floor_y + p[3], p[0] - 0.44)
	var h := c.roof - c.floor_y
	var y := c.floor_y + clampf(h * 0.36, 0.44, 0.95)
	var z := (c._hinge.z - c._door_len * 0.74) if c._door else -0.03 * c.length
	return Vector3(minf(c.half_width * 0.4, 0.4), y, z)


static func wheel_local(c: Car) -> Vector3:
	var p: Array = PLACES.get(c.model_id, [])
	if not p.is_empty():
		return Vector3(p[2], c.floor_y + p[1], p[0])
	return hip_local(c) + Vector3(0.0, 0.36, 0.44)


## 1 when the driver sits on the left, -1 on the right
static func side_of(id: String) -> float:
	return -1.0 if PLACES.has(id) and PLACES[id][2] < 0.0 else 1.0


## how far out the skin of the driver's door is
static func door_out(c: Car) -> float:
	return PLACES[c.model_id][5] if PLACES.has(c.model_id) else c.half_width - 0.06


## the underside of the roof over the driver's head
static func ceiling(c: Car) -> float:
	return c.floor_y + PLACES[c.model_id][4] if PLACES.has(c.model_id) else c.roof - 0.05


static func pedal_local(c: Car) -> Vector3:
	var hp := hip_local(c)
	return Vector3(hp.x, minf(c.floor_y + 0.2, hp.y - 0.12) if hp.y - c.floor_y < 0.8 else hp.y - 0.42, hp.z + 0.72)


## Match Car._process exactly; opening and closing have different easing.
static func door_fraction(c:Car)->float:
	var k:=clampf(c.door_open,0.0,1.0)
	return k*k*(3.0-2.0*k) if c.door_want>0.5 else k*(2.0-k)


## where the driver's door handle is now (follows the door as it swings), in world space
static func handle_world(c: Car) -> Vector3:
	var hp := hip_local(c)
	if c._door:
		var e := door_fraction(c)
		var rest := Vector3(c.side * door_out(c), minf(hp.y + 0.38, c.floor_y + 1.35), c._hinge.z - c._door_len * 0.88)
		var arm := rest - c._hinge
		var rot := Basis(Vector3.UP, -c.side * Car.DOOR_ANGLE * e) * arm
		return c.global_transform * (c._hinge + rot)
	return c.global_transform * Vector3(c.side * c.half_width, hp.y + 0.38, hp.z - 0.3)


## the inside of the door, where the hand pulls it shut from the seat
static func inner_handle_world(c: Car) -> Vector3:
	var hp := hip_local(c)
	if c._door:
		var e := door_fraction(c)
		var rest := Vector3(c.side * (door_out(c) - 0.12), hp.y + 0.3, c._hinge.z - c._door_len * 0.45)
		var rot := Basis(Vector3.UP, -c.side * Car.DOOR_ANGLE * e) * (rest - c._hinge)
		return c.global_transform * (c._hinge + rot)
	return c.global_transform * Vector3(c.side * (c.half_width - 0.15), hp.y + 0.3, hp.z + 0.25)


## the car's tilt (pitch and roll) without its heading
static func tilt(c: Car, xf: Transform3D) -> Basis:
	var z := xf.basis.z
	var cy := atan2(z.x, z.z)
	return (xf.basis.orthonormalized() * Basis(Vector3.UP, -cy)).orthonormalized()


# ---------------------------------------------------------------- every frame, after the motion capture
func _process(dt: float) -> void:
	if not active() or _sk == null or not hero.visible:
		return
	var c := car
	var xf := c.get_global_transform_interpolated()
	var cy := atan2(xf.basis.z.x, xf.basis.z.z)
	# heading: the hero's own yaw blended onto the car's
	var yaw := lerp_angle(hero.yaw, cy, yaw_k)
	hero.model.rotation = Vector3(0.0, yaw, 0.0)
	# placement: the hips go onto the seat; the body tilts with the car on a hill
	if place > 0.001 or sit > 0.001:
		var tb := tilt(c, xf)
		hero.global_basis = Basis().slerp(tb, place)
		var hips_w := _sk.global_transform * _sk.get_bone_global_pose(_b.Hips).origin
		var off := hips_w - hero.global_position
		var hl := hip_local(c)
		if _fit_car != c.get_instance_id():
			_fit_car = c.get_instance_id()
			_recline = 0.0
			_hdrop = 0.0
		var target := xf * (hl - Vector3(0, _hdrop, 0)) - off
		# sitting down outside the seat still lowers the hips: by how much lower the seat is than standing hips
		var drop := maxf(off.y - (hl.y - c.floor_y) + 0.05, 0.0) * sit
		var from := base - Vector3.UP * drop
		hero.global_position = from.lerp(target, place)
		hero.reset_physics_interpolation()
	var F := (hero.global_basis * Basis(Vector3.UP, yaw)) * Vector3.BACK
	F = Vector3(F.x, F.y, F.z).normalized()
	var UP := hero.global_basis.y.normalized()
	var R := F.cross(UP).normalized()
	# A low handle is below the shoulder; reach it by bending at the knees
	# and waist. Extending a short rig arm alone left the palm floating far
	# from the door. Keep both ankles where the ordinary capture planted them.
	if exterior_reach>0.001 and not hero.hold:
		var k:=exterior_reach
		var anchors:Array[Vector3]=[]
		for name in ["LeftFoot","RightFoot"]:
			anchors.append(_sk.global_transform*_sk.get_bone_global_pose(_b[name]).origin)
		var parent:=_sk.get_bone_parent(_b.Hips)
		var frame:=_sk.global_transform
		if parent>=0:frame=frame*_sk.get_bone_global_pose(parent)
		_sk.set_bone_pose_position(_b.Hips,_sk.get_bone_pose_position(_b.Hips)+frame.basis.inverse()*(-UP*0.22*k))
		_turn(_b.Spine,R,-0.29*k)
		_turn(_b.Spine1,R,-0.24*k)
		_turn_neck(R,0.14*k)
		for i in 2:
			var name:="Left" if i==0 else "Right"
			var hp_w:=_sk.global_transform*_sk.get_bone_global_pose(_b[name+"UpLeg"]).origin
			_two_bone(_b[name+"UpLeg"],_b[name+"Leg"],_b[name+"Foot"],anchors[i],hp_w+F*0.6+R*(-0.1 if i==0 else 0.1),k)
	# a bow of the back and the head (under the door frame), and the seated lean back against the seat
	# (a positive turn about R tips the body back)
	# seated, the back rests against a reclined seat back (more if the roof is low); the neck keeps the eyes level
	var back := sit * 0.22 + _recline * place
	var lean := -duck * 0.55 + back
	if absf(lean) > 0.001:
		_turn(_b.Spine, R, lean * 0.45)
		_turn(_b.Spine1, R, lean * 0.35)
		_turn_neck(R, -duck * 0.35 - back * 0.45)
	# sliding in sideways: the body leans into the car (or out to the door to pull it shut)
	if absf(roll) > 0.001:
		_turn(_b.Spine, F, roll * 0.5)
		_turn(_b.Spine1, F, roll * 0.3)
		_turn_neck(F, -roll * 0.4)
	# legs: one at a time over the sill into the footwell (the other still standing outside), then onto the pedals
	if sit > 0.001 or legs_out or leg_in[0] > 0.0 or leg_in[1] > 0.0:
		var hp := hip_local(c)
		for s in [-1.0, 1.0]:
			var side := "Left" if s < 0.0 else "Right"
			var k: float = leg_in[0 if s < 0.0 else 1]
			var hip_b: int = _b[side + "UpLeg"]
			var hip_w := _sk.global_transform * _sk.get_bone_global_pose(hip_b).origin
			var outside := _sk.global_transform * _sk.get_bone_global_pose(_b[side + "Foot"]).origin
			if legs_out:
				var i:=0 if s<0.0 else 1
				outside = outside_targets[i] if outside_targets.size()==2 else foot_out + R * s * 0.11
			elif k <= 0.0:
				# no leg moved in (sitting down outside the car): feet forward in front of the lowered hips
				outside = outside.lerp(hip_w + F * 0.62 - UP * 0.38, sit)
			# inside: first just over the sill in front of the seat, then out to the pedals as the hips arrive
			var lat := Vector3(-0.13 if s > 0.0 else 0.13, 0.0, 0.0) + Vector3(0.06 * c.side, 0.0, 0.0)
			var sill := Vector3(hp.x + 0.12 * c.side, minf(c.floor_y + 0.3, hp.y), hp.z + 0.42) + lat
			var inside := xf * sill.lerp(pedal_local(c) + lat, place)
			var foot := outside.lerp(inside, k) + UP * sin(clampf(k, 0.0, 1.0) * PI) * 0.3
			var weight:=maxf(sit,maxf(k,outside_w if legs_out else 0.0))
			_two_bone(hip_b, _b[side + "Leg"], _b[side + "Foot"], foot, hip_w + F * 1.0 + UP * 0.6 + R * s * 0.15, weight)
	# the head must stay under the roof: lean back further (and sink the hips a little) until it does
	if place > 0.9 and duck < 0.15 and _b.Head >= 0:
		var head_w := _sk.global_transform * _sk.get_bone_global_pose(_b.Head).origin + UP * 0.2
		var over := (xf.affine_inverse() * head_w).y - (ceiling(c) - 0.05)
		if over > 0.0:
			if _recline < 0.42:
				_recline = minf(_recline + minf(over * 2.0, 2.4*dt), 0.42)
			else:
				_hdrop = minf(_hdrop + minf(over, 0.6*dt), 0.12)
		elif over < -0.06:
			_hdrop = maxf(_hdrop - 0.18*dt, 0.0)
			if _hdrop <= 0.0:
				_recline = maxf(_recline - 0.24*dt, 0.0)
	# hands on the wheel: grips at ten to two, turned with the steering
	if wheel > 0.001:
		_steer = lerpf(_steer, clampf(c._steer / maxf(c.max_steer, 0.01), -1.0, 1.0), 1.0 - exp(-12.0 * dt))
		var wc := xf * wheel_local(c)
		var axis := (F * 0.35 + UP * 0.94).normalized()      # the wheel leans back towards the driver
		var wr := R
		var wu := axis.cross(wr).normalized()
		var ang := -_steer * 1.6
		for s in [-1.0, 1.0]:
			var a := ang + (0.95 if s > 0.0 else PI - 0.95)
			var grip := wc + (wr * cos(a) + wu * sin(a)) * 0.18
			var side := "Right" if s > 0.0 else "Left"
			var sh := _sk.global_transform * _sk.get_bone_global_pose(_b[side + "Arm"]).origin
			_two_bone(_b[side + "Arm"], _b[side + "ForeArm"], _b[side + "Hand"], grip, sh - UP * 0.5 + R * s * 0.45 - F * 0.1, wheel)
			_curl(side, wheel)
		# a glance into the turn
		_turn(_b.Head, UP, _steer * 0.25 * wheel)
	if hand_r_w > 0.001:
		var sh_r := _sk.global_transform * _sk.get_bone_global_pose(_b.RightArm).origin
		_two_bone(_b.RightArm, _b.RightForeArm, _b.RightHand, hand_r, sh_r - UP * 0.6 + R * 0.35, hand_r_w)
		_curl("Right", hand_r_w * 0.8)
	if hand_l_w > 0.001:
		var sh_l := _sk.global_transform * _sk.get_bone_global_pose(_b.LeftArm).origin
		_two_bone(_b.LeftArm, _b.LeftForeArm, _b.LeftHand, hand_l, sh_l - UP * 0.6 - R * 0.35, hand_l_w)
		_curl("Left", hand_l_w * 0.8)


## back to plain standing, nothing posed
func clear() -> void:
	car = null
	sit = 0.0
	duck = 0.0
	exterior_reach=0.0
	place = 0.0
	yaw_k = 0.0
	wheel = 0.0
	hand_r_w = 0.0
	hand_l_w = 0.0
	leg_in = [0.0, 0.0]
	legs_out = false
	outside_targets.clear()
	outside_w=1.0
	roll = 0.0
	_fit_car=0
	_recline=0.0
	_hdrop=0.0
	if hero:
		hero.global_basis = Basis()
		hero.reset_physics_interpolation()


# ---------------------------------------------------------------- bone helpers (skeleton space, world inputs)
func _turn(bone: int, axis_w: Vector3, ang: float) -> void:
	if bone < 0:
		return
	var ax := (_sk.global_transform.affine_inverse().basis * axis_w).normalized()
	var g := _sk.get_bone_global_pose(bone).basis.orthonormalized()
	_set_global_rot(bone, Basis(ax, ang) * g, 1.0)


func _curl(side: String, w: float) -> void:
	var idx: int = _b.get(side + "Idx", -1)
	var pk: int = _b.get(side + "Pk", -1)
	if idx < 0 or pk < 0:
		return
	var fingers: PackedInt32Array = _b[side + "Fingers"]
	for i in fingers.size():
		var b := fingers[i]
		if b < 0:
			continue
		var top := (_sk.get_bone_global_pose(idx).origin - _sk.get_bone_global_pose(pk).origin).normalized()
		var ang: float = [1.0, 1.3, 0.8][i % 3]
		var gb := _sk.get_bone_global_pose(b).basis.orthonormalized()
		_set_global_rot(b, Basis(top, ang) * gb, w)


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
	if at.length_squared()<0.0000001:at=C-A
	if at.length_squared()<0.0000001:return
	var ad := at.normalized()
	var cos_a := clampf((lab * lab + lat * lat - lbc * lbc) / (2.0 * lab * lat), -1.0, 1.0)
	var perp := (P - A) - ad * (P - A).dot(ad)
	if perp.length() < 0.001:
		perp=(B-A).slide(ad)
	if perp.length()<0.001:
		perp=(Vector3.UP if absf(ad.y)<0.9 else Vector3.RIGHT).slide(ad)
	perp = perp.normalized()
	var E := A + (ad * cos_a + perp * sqrt(1.0 - cos_a * cos_a)) * lab
	var Tc := A + ad * lat
	var ga := _sk.get_bone_global_pose(a).basis.orthonormalized()
	_set_global_rot(a, Basis(Quaternion((B - A).normalized(), (E - A).normalized())) * ga, w)
	var B2 := _sk.get_bone_global_pose(b).origin
	var C2 := _sk.get_bone_global_pose(c).origin
	var gb := _sk.get_bone_global_pose(b).basis.orthonormalized()
	_set_global_rot(b, Basis(Quaternion((C2 - B2).normalized(), (Tc - B2).normalized())) * gb, w)


## the collarbones hang from the neck in this skeleton: turn the neck but leave the shoulders (and arms) as they were
func _turn_neck(axis_w: Vector3, ang: float) -> void:
	var keep := []
	for n in ["LeftShoulder", "RightShoulder"]:
		var bi := _sk.find_bone(n)
		if bi >= 0:
			keep.append([bi, _sk.get_bone_global_pose(bi).basis.orthonormalized()])
	_turn(_b.Neck, axis_w, ang)
	for e in keep:
		_set_global_rot(e[0], e[1], 1.0)
