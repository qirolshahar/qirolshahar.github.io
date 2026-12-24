class_name Ped
extends Node3D
## A pedestrian: walks round a block on the pavement and now and then crosses at a corner on the zebra when the
## cars on that road have red. The walk is a seamless 1.3 s stretch of the real motion capture (frames 538-578,
## a steady straight walk at 0.92 m/s); standing uses the idle capture. Loops are joined by inertialization.

const INSET := 3.4
const WALK_A := 538
const WALK_B := 578
const IDLE_A := 60
const IDLE_B := 420
const WALK_SPEED := 0.92
## seamless straight stretches of the capture: [first frame, last frame, metres per second as captured]
const WALKS := [[538, 578, 0.935], [2508, 2549, 0.87], [2966, 3007, 0.841], [2840, 2880, 0.888],
	[3054, 3095, 0.879], [588, 628, 0.879], [3912, 3953, 0.748], [2128, 2171, 0.714]]
const RUN_LOOP := [5139, 5163, 1.536]   ## the capture's jog, for running away

var model: Node3D
var skel: Skeleton3D
var bx := 0
var bz := 0
var p := 0.0
var dir := 1
var speed := 1.1
var state := "walk"      ## walk, wait, cross, knocked, flee, dead
var yaw := 0.0
var vel := Vector3.ZERO
var _cross_from := Vector3.ZERO
var _cross_to := Vector3.ZERO
var _cross_points := PackedVector3Array()
var _cross_point := 0
var _flee_after_cross := false
var _flee_from := Vector3.ZERO
var _cross_axis := 0
var _next := [0, 0, 0]   ## bx, bz, corner after crossing
var _wait := 0.0
var _knock_t := 0.0
var _fall_dir:=Vector3.FORWARD
var _fall_pose:Dictionary={}
var _fall_scale:=Vector3.ONE
var _fall_hip:=0.92
var _fall_offscreen:=0.0
var _fall_grounded:=false
var _fall_settled:=false
var _fall_side:=1.0
var _fall_shadow:=false
var _idx := PackedInt32Array()
var _hips := -1
var _shaper: Mocap.Shaper = null     ## made the first time this person runs
var _feet: FootLock
var _posture: Hero.GestureLayer
var _turn_intent := 0.0
var _anim_time := 0.0
var _loco: Loco.Player = null       ## real motion-capture clips (walk / run / stand), when they loaded
var _k := 1.0
var _i := 538.0
var _range := Vector2i(WALK_A, WALK_B)
var _off: Array = []
var _last: Array = []
var _anim_skip := 0
## set by the traffic each step: 0 out of the camera's view (the skeleton sleeps, walking goes on), else animate
## every n-th step (1 close by, more further away). Back in view the pose catches up on the first frame.
var anim_every := 1
var _model_y := 0.0
var _flee_t := 0.0
var _walk := 0           ## which of WALKS this person walks with
var _lane := 0.0         ## lateral pavement lane, positive toward the block
var _lane_bias := 0.0
var follow_pace := 1.0   ## traffic's pedestrian queue spacing (not for a panic run or road crossing)
var _follow_smoothed := 1.0
var _idle_t := 0.0       ## standing a moment (looking at a phone, waiting for someone)
var _pause_in := 20.0
var _run_speed := 2.8
var _head := -1
var _neck := -1
var _look := 0.0
var female := false
var mate: Ped = null      ## a friend this person stands talking with
var leads := false        ## the one of the two who keeps the conversation (Voices reads dlg* on it)
var talk_t := 0.0
var dlg := ""
var dlg_i := 0
var dlg_next := 0.0
var speaking := 0.0       ## seconds of the line this person is saying now (the head moves as they talk)


static func side_len() -> float:
	return City.PITCH - 2.0 * City.RH - 2.0 * INSET


static func ring_pos(bx_: int, bz_: int, pp: float, lane := 0.0) -> Vector3:
	var L := side_len()
	var x0 := City.gl(bx_) + City.RH + INSET + lane
	var z0 := City.gl(bz_) + City.RH + INSET + lane
	var q := fposmod(pp, 4.0 * L)
	var side := int(q / L)
	var f := (q - side * L) * (L - 2.0 * lane) / L
	L -= 2.0 * lane
	var x1 := x0 + L
	var z1 := z0 + L
	var v: Vector3
	match side:
		0: v = Vector3(x0 + f, City.SIDEWALK_H, z0)
		1: v = Vector3(x1, City.SIDEWALK_H, z0 + f)
		2: v = Vector3(x1 - f, City.SIDEWALK_H, z1)
		_: v = Vector3(x0, City.SIDEWALK_H, z1 - f)
	return City.lift(v)


func setup(scene: PackedScene) -> void:
	female = scene.resource_path.get_file().begins_with("rb_f")
	model = scene.instantiate() as Node3D
	add_child(model)
	skel = Hero._find_skel(model)
	if skel:
		Hero.fit_rig(model, skel, self)
		for name in Mocap.bones:
			_idx.append(skel.find_bone(name))
			_off.append(Quaternion.IDENTITY)
			_last.append(Quaternion.IDENTITY)
		_hips = skel.find_bone("Hips")
		if _hips >= 0:
			var hp := skel.get_bone_parent(_hips)
			if hp >= 0 and skel.get_bone_name(hp) == "Bip01" and skel.get_bone_rest(hp).origin.y > 10.0:
				_k = skel.get_bone_rest(hp).origin.y / 89.518
	_model_y = model.position.y
	for mi in Car._meshes(model):
		(mi as GeometryInstance3D).visibility_range_end = 120.0
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_walk = randi() % WALKS.size()
	speed = float(WALKS[_walk][2]) * randf_range(1.05, 1.3)
	_run_speed = randf_range(3.4, 4.4)
	if skel and Loco.load_data():
		_feet=FootLock.new(skel)
		_posture=Hero.GestureLayer.new(skel)
		_loco = Loco.Player.new(skel, false, "Slouch walk" if randf() < 0.22 else "Walk")
	_lane_bias = randf_range(-0.22, 0.22)
	_pause_in = randf_range(15.0, 60.0)
	_range = Vector2i(WALKS[_walk][0], WALKS[_walk][1])
	_i = _range.x + randf() * (_range.y - _range.x)
	if skel:
		_head = skel.find_bone("Head")
		_neck = skel.find_bone("Neck")


func place(bx_: int, bz_: int, pp: float, d: int) -> void:
	bx = bx_
	bz = bz_
	p = pp
	dir = d
	state = "walk"
	_lane = _lane_target()
	follow_pace = 1.0
	_follow_smoothed = 1.0
	_cross_points.clear()
	_cross_point = 0
	_flee_after_cross = false
	mate = null
	leads = false
	dlg = ""
	dlg_i = 0
	dlg_next = 0.0
	speaking = 0.0
	vel = Vector3.ZERO
	_knock_t = 0.0
	var was_fallen:=not _fall_pose.is_empty()
	_set_fall_shadow(false)
	_fall_pose.clear()
	_fall_settled=false
	_fall_offscreen=0.0
	if skel and was_fallen:skel.reset_bone_poses()
	_idle_t = 0.0
	position = ring_pos(bx, bz, p, _lane)
	var ahead:=ring_pos(bx,bz,p+dir*0.18,_lane)-position
	yaw=atan2(ahead.x,ahead.z)
	_look=0.0
	_anim_time=0.0
	_turn_intent=0.0
	if _feet:_feet.reset()
	if _loco:
		_loco.speaking=false
		_loco.gesture_weight=0.0
	model.rotation = Vector3(0,yaw,0)
	model.position.y = _model_y
	if was_fallen:_animate(0.016,false)
	visible = true
	reset_physics_interpolation()


## Keep right on each side of the block; a small bias keeps the crowd
## natural while opposing walkers can pass without sharing one line.
func _lane_target() -> float:
	return (0.82 if dir > 0 else -0.7) + _lane_bias


## allowed(axis): may a walker cross along that axis now (0 = along x, 1 = along z)
func tick(dt: float, allowed: Callable, near_cam: bool, in_view:=true) -> bool:
	_anim_time=minf(0.18,_anim_time+dt)
	_turn_intent=0.0
	match state:
		"knocked", "dead":
			return _tick_fall(dt,in_view,near_cam)
		"flee":
			_flee_t -= dt
			p += dir * _run_speed * dt
			var pos2 := ring_pos(bx, bz, p, _lane)
			vel = (pos2 - position) / maxf(dt, 0.0001)
			position = pos2
			if _flee_t <= 0.0:
				state = "walk"
		"walk":
			if _idle_t <= 0.0:
				_lane = move_toward(_lane, _lane_target(), dt * 0.85)
			_follow_smoothed = move_toward(_follow_smoothed, follow_pace, dt * 2.5)
			if _idle_t > 0.0:
				# standing a moment, then on again, sometimes back the way they came
				_idle_t -= dt
				vel = Vector3.ZERO
				if _idle_t <= 0.0:
					_pause_in = randf_range(20.0, 70.0)
					if randf() < 0.3:
						dir = -dir
			else:
				var L := side_len()
				var before: float = floorf(p / L)
				# facing well away from the way on (turned back after a stop): turn on the spot first, stepping
				var ahead := ring_pos(bx, bz, p + dir * 0.3, _lane) - position
				ahead.y = 0.0
				var head := atan2(ahead.x, ahead.z)
				var look_ahead:=ring_pos(bx,bz,p+dir*0.87,_lane)-position
				_turn_intent=wrapf(atan2(look_ahead.x,look_ahead.z)-yaw,-PI,PI)
				if ahead.length() > 0.05 and absf(wrapf(head - yaw, -PI, PI)) > 2.2:
					yaw = rotate_toward(yaw,head,4.2*dt)
					vel = ahead.normalized() * 0.3
					model.rotation.y = yaw
					if anim_every > 0 and (near_cam or _anim_skip <= 0):
						_animate(_anim_time,true)
						_anim_time=0.0
						_anim_skip = anim_every - 1
					else:
						_anim_skip -= 1
					return true
				# ease in from a stop and out before one, instead of starting at full speed or stopping dead
				var sp := speed * clampf(vel.length() / maxf(speed, 0.1) + dt * 2.5, 0.25, 1.0)
				# Settle into a corner without multiplying the previous frame's slowdown.
				var bend := absf(wrapf(head - yaw, -PI, PI))
				var pace := 1.0 - 0.42 * smoothstep(0.25, 1.65, bend)
				sp = minf(sp, speed * minf(pace, clampf(_pause_in / 0.65, 0.18, 1.0))) * minf(_follow_smoothed, follow_pace)
				p += dir * sp * dt
				var after: float = floorf(p / L)
				if before != after and randf() < 0.4:
					var corner := posmod(int(after if dir > 0 else before), 4)
					_choose_crossing(corner)
				var pos := ring_pos(bx, bz, p, _lane)
				vel = (pos - position) / maxf(dt, 0.0001)
				position = pos
				_pause_in -= dt
				if _pause_in <= 0.0 and state == "walk":
					_idle_t = randf_range(2.5, 9.0)
		"talk":
			# standing with a friend, face to face; after a while (or if the friend is gone) walk on
			vel = Vector3.ZERO
			talk_t -= dt
			speaking = maxf(speaking - dt, 0.0)
			if mate == null or not is_instance_valid(mate) or mate.state != "talk" or talk_t <= 0.0:
				state = "walk"
				mate = null
				_idle_t = 0.0
			else:
				var tm := mate.position - position
				yaw = lerp_angle(yaw, atan2(tm.x, tm.z), 1.0 - exp(-5.0 * dt))
		"wait":
			vel = Vector3.ZERO
			_wait += dt
			if not _cross_points.is_empty():
				var facing := _cross_points[0] - position
				if facing.length_squared() > 0.01:
					yaw = rotate_toward(yaw, atan2(facing.x, facing.z), 2.8 * dt)
			if allowed.call(_cross_axis):
				state = "cross"
			elif _wait > 40.0:
				state = "walk"
		"cross":
			if _cross_points.is_empty():
				_cross_points.append(_cross_to)
			var to := _cross_points[_cross_point] - position
			to.y = 0.0
			var goal_speed := _run_speed if _flee_after_cross else speed * 1.3
			var pace := move_toward(vel.length(), goal_speed, dt * 2.5)
			var step := minf(to.length(), pace * dt)
			if to.length_squared() > 0.000001:
				vel = to.normalized() * pace
				position += to.normalized() * step
			if to.length() <= step + 0.001:
				_cross_point += 1
				if _cross_point >= _cross_points.size():
					bx = _next[0]
					bz = _next[1]
					p = _next[2] * side_len()
					dir = 1 if randf() < 0.5 else -1
					position = ring_pos(bx, bz, p, _lane)
					vel = Vector3.ZERO
					state = "walk"
					_cross_points.clear()
					_cross_point = 0
					if _flee_after_cross:
						_flee_after_cross = false
						flee(_flee_from)
			if state == "cross":
				position.y = City.rise(position) + (City.SIDEWALK_H if _on_pavement() else City.ROAD_Y)

	if vel.length() > 0.2:
		var delta:=wrapf(atan2(vel.x,vel.z)-yaw,-PI,PI)
		yaw+=clampf(delta*(1.0-exp(-7.5*dt)),-5.2*dt,5.2*dt)
	model.rotation.y = yaw
	if anim_every > 0 and (near_cam or _anim_skip <= 0):
		var walking := vel.length() > 0.2
		if _loco:_loco.speaking=state=="talk" and speaking>0.0
		_animate(_anim_time,walking)
		if _feet:
			if near_cam:
				_feet.tick(_anim_time,global_position.y,vel.length())
				_posture.tick(_anim_time,vel.length(),yaw,_turn_intent*0.42)
			else:_feet.reset()
		_anim_time=0.0
		if near_cam:
			_look_at_player(dt)
			if speaking > 0.0 and _head >= 0:
				_nod()
		_anim_skip = anim_every - 1
	else:
		_anim_skip -= 1
	return true


static var player_pos := Vector3(1e9, 0, 0)   ## set by the game each frame: people near you turn their head to you


## close by and in front: the head turns to look at the player, the way people glance at someone passing
func _look_at_player(dt: float) -> void:
	if _head < 0 or state == "flee":
		return
	var to := player_pos - position
	to.y = 0.0
	var d := to.length()
	var want := 0.0
	if d < 6.0 and d > 0.3:
		var rel := wrapf(atan2(to.x, to.z) - yaw, -PI, PI)
		if absf(rel) < 1.7:
			want = clampf(rel, -0.76, 0.76)*(1.0-smoothstep(0.12,0.66,absf(_turn_intent)))
	_look = lerpf(_look, want, 1.0 - exp(-4.0 * dt))
	if absf(_look) < 0.01:
		return
	var up := (skel.global_transform.basis.inverse() * Vector3.UP).normalized()
	for b in [[_head, 0.9]]:
		var bi: int = b[0]
		if bi < 0:
			continue
		var par := skel.get_bone_parent(bi)
		var pg := skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
		var g := skel.get_bone_global_pose(bi).basis.orthonormalized()
		var ng := Basis(up, _look * float(b[1])) * g
		skel.set_bone_pose_rotation(bi, Quaternion((pg.inverse() * ng).orthonormalized()))


func _on_pavement() -> bool:
	var u := fposmod(position.x - City.ORG, City.PITCH)
	var v := fposmod(position.z - City.ORG, City.PITCH)
	return u > City.RH and u < City.PITCH - City.RH and v > City.RH and v < City.PITCH - City.RH


## corner: 0 = (x0,z0), 1 = (x1,z0), 2 = (x1,z1), 3 = (x0,z1)
func _choose_crossing(corner: int) -> void:
	var table := {0: [[0, -1, 3], [-1, 0, 1]], 1: [[0, -1, 2], [1, 0, 0]], 2: [[0, 1, 1], [1, 0, 3]], 3: [[0, 1, 0], [-1, 0, 2]]}
	var opts: Array = []
	for o in table[corner]:
		if bx + o[0] >= 0 and bx + o[0] < City.NB and bz + o[1] >= 0 and bz + o[1] < City.NB:
			opts.append(o)
	if opts.is_empty():
		return
	var o: Array = opts[randi() % opts.size()]
	p = corner * side_len()
	position = ring_pos(bx, bz, p, _lane)
	prepare_crossing(bx + o[0], bz + o[1], o[2])


## Build a route across the actual painted stripes rather than diagonally
## across the corner or outside the zebra. Each walk direction has a small
## right-hand lateral offset, letting opposite directions pass.
func prepare_crossing(nbx: int, nbz: int, corner: int) -> void:
	_cross_from = position
	_cross_to = ring_pos(nbx, nbz, float(corner) * side_len(), _lane)
	_cross_axis = 1 if nbz != bz else 0
	_next = [nbx, nbz, corner]
	var key := crossing_key()
	var cx := City.gl(key.x)
	var cz := City.gl(key.y)
	var a := _cross_from
	var b := _cross_to
	if _cross_axis == 0:
		var z := cz + signf(_cross_from.z - cz) * (City.RH + 2.2) + signf(_cross_to.x - _cross_from.x) * 0.48
		a = Vector3(cx + signf(_cross_from.x - cx) * (City.RH + 0.45), 0, z)
		b = Vector3(cx + signf(_cross_to.x - cx) * (City.RH + 0.45), 0, z)
	else:
		var x := cx + signf(_cross_from.x - cx) * (City.RH + 2.2) - signf(_cross_to.z - _cross_from.z) * 0.48
		a = Vector3(x, 0, cz + signf(_cross_from.z - cz) * (City.RH + 0.45))
		b = Vector3(x, 0, cz + signf(_cross_to.z - cz) * (City.RH + 0.45))
	_cross_points = PackedVector3Array([a, b, _cross_to])
	_cross_point = 0
	_wait = 0.0
	_flee_after_cross = false
	state = "wait"


func crossing_key() -> Vector2i:
	var middle := (_cross_from + _cross_to) * 0.5
	return Vector2i(roundi((middle.x - City.ORG) / City.PITCH), roundi((middle.z - City.ORG) / City.PITCH))


## shot: falls where it stands and stays down
func shot(from_dir: Vector3) -> void:
	if state == "dead":
		return
	if state=="knocked":
		state="dead"
		return # preserve the existing fall rather than restarting upright
	state = "dead"
	_begin_fall(from_dir*1.5,1.0)


## run away from a danger at pos, the way round the block that leads away from it
func flee(pos: Vector3) -> void:
	if state == "dead" or state == "knocked":
		return
	if state == "cross":
		# Keep moving across the protected zebra instead of teleporting
		# from the middle of the traffic lane back to an old pavement.
		_flee_after_cross = true
		_flee_from = pos
		return
	if state != "flee":
		var ahead := ring_pos(bx, bz, p + dir * 2.0, _lane) - position
		if ahead.dot(position - pos) < 0.0:
			dir = -dir
	state = "flee"
	_flee_t = randf_range(7.0, 11.0)


func knock(v: Vector3) -> void:
	if state == "knocked" or state == "dead":
		return
	state = "knocked"
	var speed:=Vector2(v.x,v.z).length()
	_begin_fall(v*0.52,clampf(speed*0.26,0.7,2.35))


## Absorb the impact with a direction-aware articulated tumble rather than
## freezing the gait and tipping a rigid mannequin. The body uses the actual
## outfit's bone lengths, captured current pose and a ground-contact solve.
## This bounded procedural fall needs no expensive physical bodies per pooled
## NPC; intentional body cleanup never occurs right in the camera.
func _begin_fall(impulse:Vector3,lift:float) -> void:
	_knock_t=0.0
	_fall_offscreen=0.0
	_fall_grounded=false
	_fall_settled=false
	_fall_pose.clear()
	_fall_scale=model.scale
	var horiz:=impulse.slide(Vector3.UP)
	var fwd:=Vector3(sin(yaw),0,cos(yaw))
	_fall_dir=horiz.normalized() if horiz.length()>0.15 else -fwd
	var lateral:=Vector3(cos(yaw),0,-sin(yaw))
	_fall_side=1.0 if _fall_dir.dot(lateral)>=0.0 else -1.0
	vel=_fall_dir*clampf(horiz.length(),0.8,7.0)+Vector3.UP*lift
	position.y+=0.025
	if _feet:_feet.reset()
	if skel:
		for side in ["Left","Right"]:
			for part in ["Arm","ForeArm","UpLeg","Leg"]:
				var i:=skel.find_bone(side+part)
				if i>=0:_fall_pose[i]=skel.get_bone_pose_rotation(i)
		if _hips>=0:_fall_hip=maxf(0.45,(skel.global_transform*skel.get_bone_global_pose(_hips).origin).y-global_position.y)
	# Conversation/reaction state is cleared immediately.
	mate=null
	speaking=0.0


func _tick_fall(dt:float,in_view:bool,near_cam:bool) -> bool:
	_knock_t+=dt
	_set_fall_shadow(near_cam and in_view)
	# One short ballistic part; then the pelvis catches the ground, the
	# remaining horizontal speed is absorbed by sliding friction.
	if not _fall_settled:
		if not _fall_grounded:vel.y-=16.0*dt
		else:
			var h:=vel.slide(Vector3.UP).move_toward(Vector3.ZERO,8.0*dt)
			vel=Vector3(h.x,0,h.z)
		position+=vel*dt
		var ground:=City.rise(position)+(City.SIDEWALK_H if _on_pavement() else City.ROAD_Y)
		if position.y<=ground and vel.y<=0.0:
			position.y=ground
			vel.y=0.0
			_fall_grounded=true
		_pose_fall(ground)
		if _fall_grounded and _knock_t>1.6 and vel.length()<0.06:
			vel=Vector3.ZERO
			_fall_settled=true
	# Give the animation time to finish, and allow the player to look at the
	# settled body. Reuse the NPC only after it has actually left the view.
	_fall_offscreen=0.0 if in_view else _fall_offscreen+dt
	var keep:=35.0 if state=="dead" else 9.0
	return not (_fall_settled and _knock_t>=keep and _fall_offscreen>=1.5)


# The ordinary far-away pedestrian pool deliberately avoids shadow casting.
# A nearby downed body needs its real contact shadow to read as touching the
# ground. Only these rare, visible characters cast it, and pooling resets it.
func _set_fall_shadow(on:bool)->void:
	if on==_fall_shadow:return
	_fall_shadow=on
	for mi in Car._meshes(model):
		(mi as GeometryInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pose_fall(ground:float) -> void:
	var t:=_knock_t
	var fall:=smoothstep(0.03,0.62,t)
	var rebound:=0.10*sin(clampf((t-0.62)*8.0,0.0,PI))*exp(-maxf(t-0.62,0.0)*2.5) if t>0.62 else 0.0
	var tilt:=PI*0.5*fall-rebound
	var axis:=Vector3.UP.cross(_fall_dir).normalized()
	var turn:=Basis(Quaternion(axis,tilt))
	var heading:=Basis(Vector3.UP,yaw)
	model.basis=(turn*heading).scaled(_fall_scale)
	model.position.y=_model_y
	if not skel:return
	for i in _fall_pose:
		skel.set_bone_pose_rotation(i,_fall_pose[i])
	var brace:=smoothstep(0.0,0.16,t)
	var relax:=smoothstep(0.43,1.22,t)
	var front:=Vector3(sin(yaw),0,cos(yaw))
	var side_axis:=Vector3(cos(yaw),0,-sin(yaw))
	# Arms brace in opposite directions then settle toward the actual ground
	# plane. In a sideways fall simply rotating a "standing" target can leave
	# one forearm pointing up and other supporting the whole body; use world
	# space lying targets after the impact so the body comes to rest low.
	var flat_side:=Vector3.UP.cross(_fall_dir).normalized()
	for side in ["Left","Right"]:
		var sg:=1.0 if side=="Left" else -1.0
		var lower:=sg==_fall_side
		var upper_arm:=turn*(Vector3.DOWN*0.46+side_axis*sg*0.73+front*0.25)
		var forearm:=turn*(Vector3.UP*0.34+side_axis*sg*0.25+front*0.83)
		var thigh:=turn*(Vector3.DOWN*0.80+front*(0.41 if lower else 0.16)+side_axis*sg*0.16)
		var shin:=turn*(Vector3.DOWN*0.74-front*(0.55 if lower else 0.30)+side_axis*sg*0.08)
		upper_arm=upper_arm.lerp(-_fall_dir*0.70+flat_side*sg*(0.55 if lower else 0.75)+Vector3.UP*(0.06 if lower else -0.10),relax)
		forearm=forearm.lerp(-_fall_dir*(0.20 if lower else -0.21)+flat_side*sg*0.65+Vector3.UP*(0.05 if lower else -0.08),relax)
		thigh=thigh.lerp(-_fall_dir*0.93+flat_side*sg*0.13+Vector3.UP*(0.18 if lower else 0.06),relax)
		shin=shin.lerp(-_fall_dir*0.93+flat_side*sg*0.09+Vector3.UP*(-0.18 if lower else -0.09),relax)
		_fall_aim(side+"Arm",side+"ForeArm",upper_arm,brace)
		_fall_aim(side+"ForeArm",side+"Hand",forearm,brace)
		_fall_aim(side+"UpLeg",side+"Leg",thigh,brace)
		_fall_aim(side+"Leg",side+"Foot",shin,brace)
	# Pivot around the actual pelvis, not a foot pinned at the point of impact.
	# Lower the centre smoothly as the body rotates, preserving its airborne arc.
	if _hips>=0:
		var hip_y:float=(skel.global_transform*skel.get_bone_global_pose(_hips).origin).y
		model.position.y+=global_position.y+lerpf(_fall_hip,0.14,fall)-hip_y
	# Contacts against the local road and curb. Joint samples approximate the
	# body's thickness instead of letting a head, knee or foot sink through.
	var support:=0.0
	for sample in [["Hips",0.15],["Head",0.12],["Spine2",0.11],["LeftArm",0.09],["RightArm",0.09],
			["LeftForeArm",0.065],["RightForeArm",0.065],["LeftHand",0.04],["RightHand",0.04],
			["LeftLeg",0.085],["RightLeg",0.085],["LeftFoot",0.065],["RightFoot",0.065],
			["LeftToeBase",0.025],["RightToeBase",0.025]]:
		var i:=skel.find_bone(sample[0])
		if i<0:continue
		var pt:=skel.global_transform*skel.get_bone_global_pose(i).origin
		var gy:=City.rise(pt)+(City.SIDEWALK_H if City.on_pavement(pt.x,pt.z) else City.ROAD_Y)
		support=maxf(support,gy+float(sample[1])-pt.y)
	model.position.y+=support


func _fall_aim(bname:String,cname:String,world_dir:Vector3,w:float) -> void:
	var b:=skel.find_bone(bname)
	var c:=skel.find_bone(cname)
	if b<0 or c<0 or w<0.001:return
	var g:=skel.get_bone_global_pose(b)
	var from:=skel.get_bone_global_pose(c).origin-g.origin
	if from.length_squared()<0.000001:return
	var target:Vector3=(skel.global_basis.orthonormalized().inverse()*world_dir).normalized()
	var cur:=from.normalized()
	if cur.dot(target)<-0.999:target=(target+g.basis.x.normalized()*0.03).normalized()
	var desired:=Basis(Quaternion(cur,target))*g.basis.orthonormalized()
	var par:=skel.get_bone_parent(b)
	var pg:=skel.get_bone_global_pose(par).basis.orthonormalized() if par>=0 else Basis.IDENTITY
	var q:Quaternion=(pg.inverse()*desired).orthonormalized().get_rotation_quaternion()
	skel.set_bone_pose_rotation(b,skel.get_bone_pose_rotation(b).slerp(q,w))


func _animate(dt: float, walking: bool) -> void:
	if skel == null or state == "knocked" or state == "dead":
		return
	if _loco:
		_loco.tick(dt, Vector2(vel.x, vel.z).length() if walking else 0.0, true)
		return
	if not Mocap.ready:
		return
	# the gait that fits how fast they really move, played at the rate that keeps the feet from sliding
	var v := Vector2(vel.x, vel.z).length()
	var run := walking and v > 1.9
	var loop: Array = RUN_LOOP if run else WALKS[_walk]
	var want := Vector2i(loop[0], loop[1]) if walking else Vector2i(IDLE_A, IDLE_B)
	var rate := clampf(v / (float(loop[2]) * (1.0 + 0.5 * clampf((v - 2.2) / 1.4, 0.0, 1.0) if run else 1.0)), 0.6, 2.4) if walking else 1.0
	if want != _range:
		_range = want
		_jump(float(want.x) + randf() * 10.0)
	_i += dt * 30.0 * rate
	if _i >= float(_range.y) - 1.0:
		_jump(_i - float(_range.y - _range.x))
	var i0 := int(_i)
	var fr := _i - float(i0)
	var decay := 1.0 - exp(-dt * 6.9)
	var rk := clampf((v - 2.2) / 1.4, 0.0, 1.0) if run else 0.0
	if rk > 0.0 and _shaper == null:
		_shaper = Mocap.Shaper.new(skel, _idx)
	for b in Mocap.nb:
		_off[b] = (_off[b] as Quaternion).slerp(Quaternion.IDENTITY, decay)
		_last[b] = ((_off[b] as Quaternion) * Mocap.pose(i0, fr, b)).normalized()
		var bi := _idx[b]
		if bi >= 0:
			skel.set_bone_pose_rotation(bi, _last[b] if rk <= 0.0 else _shaper.shape(b, _last[b], rk))
	if _hips >= 0:
		var j0 := mini(i0 + 1, Mocap.n - 1)
		var hp := Vector3(Mocap.HP[i0 * 3], Mocap.HP[i0 * 3 + 1], Mocap.HP[i0 * 3 + 2]).lerp(
			Vector3(Mocap.HP[j0 * 3], Mocap.HP[j0 * 3 + 1], Mocap.HP[j0 * 3 + 2]), fr)
		skel.set_bone_pose_position(_hips, hp * _k)


## move to another frame; the pose difference fades out instead of popping
func _jump(to: float) -> void:
	var i0 := int(to)
	for b in Mocap.nb:
		_off[b] = (_last[b] as Quaternion) * Mocap.pose(i0, 0.0, b).inverse()
	_i = to


## a speaker's head moves a little with the words
func _nod() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var par := skel.get_bone_parent(_head)
	var pg := skel.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
	var g := skel.get_bone_global_pose(_head).basis.orthonormalized()
	var side := (skel.global_transform.basis.inverse() * Vector3(cos(yaw), 0, -sin(yaw))).normalized()
	var up := (skel.global_transform.basis.inverse() * Vector3.UP).normalized()
	var ng := Basis(side, sin(t * 7.3) * 0.06 + sin(t * 3.1) * 0.04) * Basis(up, sin(t * 2.3) * 0.08) * g
	skel.set_bone_pose_rotation(_head, Quaternion((pg.inverse() * ng).orthonormalized()))
