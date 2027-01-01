class_name Ped
extends Node3D
## A pedestrian: walks along the pavements, takes a turning now and then and crosses the street on the zebra when the
## cars have red, or have stopped. The walk is a seamless 1.3 s stretch of the real motion capture (frames 538-578,
## a steady straight walk at 0.92 m/s); standing uses the idle capture. Loops are joined by inertialization.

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
var net: RoadNet
var path := 0            ## the pavement it walks on
var zebra := -1          ## the zebra it waits at or crosses on
var p := 0.0             ## metres along the pavement
var dir := 1
var speed := 1.1
var state := "walk"      ## walk, wait, cross, knocked, flee, dead
var yaw := 0.0
var vel := Vector3.ZERO
var _cross_points := PackedVector3Array()
var _cross_point := 0
var _flee_after_cross := false
var _flee_from := Vector3.ZERO
var _next := [0, 0.0]    ## the pavement on the other side and the place on it
var waited := 0.0
var _link := 1e9         ## where along this pavement the next turning is
var _link_n := -1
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
var _hurt_v := 99.0           ## how fast what threw it down was going
var _rise := 0.0              ## getting up again: 0..1
var _aside := Vector3.ZERO   ## how far somebody or something has pushed it off its line
var _lean := Vector3.ZERO    ## the sway of a push: which way and how hard
var _lean_t := 9.0
var _dodge := 0.0             ## the lane it takes round something in its way
var _dodge_t := 0.0
var _look_out := 0.0
var speaking := 0.0       ## seconds of the line this person is saying now (the head moves as they talk)


## a place on the pavement it walks, metres along it
func spot(pp: float) -> Vector3:
	var q := net.path_at(path, clampf(pp, 0.0, net.paths[path].length), _lane)
	if not net.paths[path].high.is_empty():
		return Vector3(q.x, net.path_y(path, clampf(pp, 0.0, net.paths[path].length)), q.y)
	return Vector3(q.x, City.walk_y(q.x, q.y), q.y)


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
	_fall_scale = model.scale            # (somebody set back on their feet keeps their size, fallen or not)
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


func place(k: int, pp: float, d_: int) -> void:
	path = k
	p = pp
	dir = d_
	zebra = -1
	state = "walk"
	_lane = _lane_target()
	follow_pace = 1.0
	_aside = Vector3.ZERO
	_lean_t = 9.0
	_dodge_t = 0.0
	_hurt_v = 99.0
	_rise = 0.0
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
	_seek_link()
	position = spot(p)
	var ahead:=spot(p+dir*0.3)-position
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


## Keep right; a small bias keeps the crowd
## natural while opposing walkers can pass without sharing one line.
func _lane_target() -> float:
	return _dodge if _dodge_t > 0.0 else (0.45 * dir) + _lane_bias


## A post, a bench, somebody standing or the player on its way: it walks round them, on the nearer side.
func look_out(others: PackedVector3Array) -> void:
	var here := net.path_at(path, p, _lane)
	var on := net.path_at(path, clampf(p + dir * 0.6, 0.0, net.paths[path].length), _lane) - here
	if on.length_squared() < 0.01:
		return
	on = on.normalized()
	var lat := net.path_at(path, p, _lane + 1.0) - here
	var best := 2.6
	var c := here + on * 1.3
	var i0 := floori((c.x - 1.5) / 3.0)
	var j0 := floori((c.y - 1.5) / 3.0)
	for i in range(i0, floori((c.x + 1.5) / 3.0) + 1):
		for j in range(j0, floori((c.y + 1.5) / 3.0) + 1):
			best = _round(City.posts.get(Vector2i(i, j), NOBODY), here, on, lat, best)
	_round(others, here, on, lat, best)


const NOBODY: PackedVector3Array = []

func _round(a: PackedVector3Array, here: Vector2, on: Vector2, lat: Vector2, best: float) -> float:
	for o in a:
		var to := Vector2(o.x, o.y) - here
		var far := to.dot(on)
		if far < -0.1 or far > best or to.length_squared() < 0.0004:
			continue
		var off := to.dot(lat)
		var room := o.z + 0.36
		if absf(off) >= room:
			continue
		best = far
		var a_ := _lane + off - room - 0.06
		var b_ := _lane + off + room + 0.06
		var go := a_ if absf(a_ - _lane) <= absf(b_ - _lane) else b_
		if absf(go) > 1.7:
			go = b_ if go == a_ else a_
		_dodge = clampf(go, -1.9, 1.9)
		_dodge_t = (far + 0.7) / maxf(speed, 0.5)
	return best


## pushed off its line by v metres; it finds back by itself
func shove(v: Vector3) -> void:
	v.y = 0.0
	position += v
	if state != "cross" and state != "wait" and state != "back":
		_aside = (_aside + v).limit_length(1.6)


## Somebody walks or drives into it, from behind its back or not: the body sways away and catches itself.
func bump(way: Vector3, hard: float) -> bool:
	if state == "knocked" or state == "dead" or _lean_t < 0.35:
		return false
	_lean = way.slide(Vector3.UP).normalized() * clampf(0.06 + hard * 0.055, 0.08, 0.34)
	_lean_t = 0.0
	if state == "walk" and hard < 3.4:
		_idle_t = maxf(_idle_t, 0.7)
	elif state == "walk" and randf() < 0.4:
		flee(position - way * 2.0)
	return true


## the next turning of this pavement in the way it walks
func _seek_link() -> void:
	_link = 1e9 * dir
	_link_n = -1
	var q := net.paths[path]
	for i in q.links.size():
		var at: float = q.links[i][0]
		if (at - p) * dir > 0.6 and (at - _link) * dir < 0.0:
			_link = at
			_link_n = i


## allowed(this): may it step out on its zebra now
func tick(dt: float, allowed: Callable, near_cam: bool, in_view:=true) -> bool:
	_anim_time=minf(0.18,_anim_time+dt)
	_turn_intent=0.0
	_dodge_t -= dt
	if _lean_t < 1.0:
		_lean_t += dt
		if state != "knocked" and state != "dead":
			# half a step with the push while it finds its feet
			shove(_lean * (maxf(0.45 - _lean_t, 0.0) * 5.0 * dt))
	elif _aside != Vector3.ZERO and vel.length_squared() > 0.04:
		_aside = _aside.move_toward(Vector3.ZERO, dt * 0.45)
	match state:
		"knocked", "dead":
			return _tick_fall(dt,in_view,near_cam)
		"back":
			# straight back to where it was walking
			var goal := spot(p)
			var to := (goal - position).slide(Vector3.UP)
			if to.length() < 0.15:
				state = "walk"
			else:
				var go := position + to.normalized() * minf(speed * dt, to.length())
				vel = (go - position) / maxf(dt, 0.0001)
				_move(Vector3(go.x, City.walk_y(go.x, go.z), go.z), dt)
		"flee":
			_flee_t -= dt
			p += dir * _run_speed * dt
			_at_end(true)
			if state == "flee":
				var pos2 := spot(p) + _aside
				vel = (pos2 - position) / maxf(dt, 0.0001)
				_move(pos2, dt)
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
						_seek_link()        # (the turning ahead of it is another one now)
			else:
				# facing well away from the way on (turned back after a stop): turn on the spot first, stepping
				var ahead := spot(p + dir * 0.3) + _aside - position
				ahead.y = 0.0
				var head := atan2(ahead.x, ahead.z)
				var look_ahead:=spot(p+dir*0.87)+_aside-position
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
				_at_end(false)
				if state != "walk":
					return true
				var pos := spot(p) + _aside
				vel = (pos - position) / maxf(dt, 0.0001)
				_move(pos, dt)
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
			waited += dt
			if not _cross_points.is_empty():
				var facing := _cross_points[0] - position
				if facing.length_squared() > 0.01:
					yaw = rotate_toward(yaw, atan2(facing.x, facing.z), 2.8 * dt)
			if allowed.call(self):
				state = "cross"
			elif waited > 45.0:
				state = "walk"
				zebra = -1
				_seek_link()
		"cross":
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
					path = _next[0]
					p = _next[1]
					zebra = -1
					var len_ := net.paths[path].length
					dir = 1 if p < 1.0 else -1 if p > len_ - 1.0 else (1 if randf() < 0.5 else -1)
					_seek_link()
					vel = Vector3.ZERO
					state = "walk"
					_cross_points.clear()
					_cross_point = 0
					if _flee_after_cross:
						_flee_after_cross = false
						flee(_flee_from)
			if state == "cross":
				position.y = move_toward(position.y, City.walk_y(position.x, position.z), dt * 0.9)

	if vel.length() > 0.2:
		var delta:=wrapf(atan2(vel.x,vel.z)-yaw,-PI,PI)
		yaw+=clampf(delta*(1.0-exp(-7.5*dt)),-5.2*dt,5.2*dt)
	model.rotation = Vector3(0, yaw, 0)
	if _lean_t < 0.9:
		var k := sin(minf(_lean_t / 0.32, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.30, 0.9, _lean_t))
		model.rotation = Vector3(_lean.dot(Vector3(sin(yaw), 0, cos(yaw))) * k, yaw, -_lean.dot(Vector3(cos(yaw), 0, -sin(yaw))) * k)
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


## up and down kerbs in a step, not a jump
func _move(to: Vector3, dt: float) -> void:
	var y := position.y
	position = to
	if absf(to.y - y) < 0.6:
		position.y = move_toward(y, to.y, dt * 0.9)


## a turning or the end of the pavement reached: now and then it takes it, at the end it has to
func _at_end(running: bool) -> void:
	var q := net.paths[path]
	var end := (p >= q.length - 0.05) if dir > 0 else (p <= 0.05)
	if _link_n >= 0 and (p - _link) * dir >= 0.0:
		var l: Array = q.links[_link_n]
		_seek_link()
		var z: int = l[3]
		if end or randf() < (0.12 if running else 0.45 if z < 0 else 0.35):
			if z < 0:
				_go_over(int(l[1]), l[2])
				return
			if not running:
				prepare_crossing(int(l[1]), l[2], z, l[4])
				return
	if end:
		var opts: Array = []
		for l: Array in q.links:
			if absf(l[0] - p) < 1.5:
				opts.append(l)
		if not opts.is_empty() and (not running or randf() < 0.7):
			var l: Array = opts[randi() % opts.size()]
			if l[3] < 0:
				_go_over(int(l[1]), l[2])
				return
			if not running:
				prepare_crossing(int(l[1]), l[2], l[3], l[4])
				return
		dir = -dir
		p = clampf(p, 0.0, q.length)
		_seek_link()


## on to another pavement that joins this one: a few steps straight over
func _go_over(k: int, pp: float) -> void:
	var was := position
	path = k
	p = pp
	var len_ := net.paths[k].length
	dir = 1 if pp < 1.0 else -1 if pp > len_ - 1.0 else (1 if randf() < 0.5 else -1)
	_seek_link()
	var to := spot(p)
	if was.distance_to(to) < 0.4 or state == "flee":
		return
	_next = [k, pp]
	zebra = -1
	_cross_points = PackedVector3Array([to])
	_cross_point = 0
	_flee_after_cross = false
	state = "cross"


## over the painted stripes. Each walk direction has a small right-hand offset, letting opposite directions pass.
func prepare_crossing(k: int, pp: float, z: int, from_a: bool) -> void:
	zebra = z
	_next = [k, pp]
	var q: Dictionary = net.zebras[z]
	var a: Vector2 = q.a if from_a else q.b
	var b: Vector2 = q.b if from_a else q.a
	if a.distance_to(Vector2(position.x, position.z)) > b.distance_to(Vector2(position.x, position.z)):
		var c := a
		a = b
		b = c
	var w := (b - a).normalized()
	var r := Vector2(-w.y, w.x) * (0.5 + randf_range(-0.25, 0.25))
	var e := net.path_at(k, pp)
	_cross_points = PackedVector3Array([Vector3(a.x + r.x, 0, a.y + r.y), Vector3(b.x + r.x, 0, b.y + r.y), Vector3(e.x, 0, e.y)])
	for i in 3:
		_cross_points[i].y = City.walk_y(_cross_points[i].x, _cross_points[i].z)
	_cross_point = 0
	waited = 0.0
	_flee_after_cross = false
	state = "wait"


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
	if state == "dead" or state == "knocked" or state == "back":
		return
	if state == "cross":
		# Keep moving across the protected zebra instead of teleporting
		# from the middle of the traffic lane back to an old pavement.
		_flee_after_cross = true
		_flee_from = pos
		return
	if state != "flee":
		var ahead := spot(p + dir * 2.0) - position
		if ahead.dot(position - pos) < 0.0:
			dir = -dir
			_seek_link()
	state = "flee"
	_flee_t = randf_range(7.0, 11.0)


func knock(v: Vector3) -> void:
	if state == "knocked" or state == "dead":
		return
	state = "knocked"
	var speed:=Vector2(v.x,v.z).length()
	_hurt_v = speed
	_rise = 0.0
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
		var flat:=vel.slide(Vector3.UP)
		if flat.length()>0.4 and is_inside_tree():
			# a wall, a post or a car stops a body as it stops anybody
			var ray:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*0.45,position+Vector3.UP*0.45+flat*dt+flat.normalized()*0.32,1)
			var wall:=get_world_3d().direct_space_state.intersect_ray(ray)
			if wall and absf(wall.normal.y)<0.6 and not wall.collider is Car:
				var wn:Vector3=(wall.normal as Vector3).slide(Vector3.UP).normalized()
				if flat.dot(wn)<0.0:flat=(flat-wn*flat.dot(wn)*1.25)*0.7
				vel=Vector3(flat.x,vel.y,flat.z)
		position+=vel*dt
		var ground:=City.walk_y(position.x,position.z)
		if position.y<=ground and vel.y<=0.0:
			position.y=ground
			vel.y=0.0
			_fall_grounded=true
		_pose_fall(ground)
		if _fall_grounded and _knock_t>1.6 and vel.length()<0.06:
			vel=Vector3.ZERO
			_fall_settled=true
	# Not badly hurt (up to some 45 km/h): it picks itself up and walks back to the pavement.
	if _fall_settled and state=="knocked" and _hurt_v<12.5 and _knock_t>3.0+_hurt_v*0.35:
		_rise+=dt/2.6
		_pose_rise(clampf(_rise,0.0,1.0))
		if _rise>=1.0:_up_again()
		return true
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
	_rest_on_ground(lerpf(_fall_hip,0.14,fall))


func _rest_on_ground(hip:float) -> void:
	if _hips>=0:
		var hip_y:float=(skel.global_transform*skel.get_bone_global_pose(_hips).origin).y
		model.position.y+=global_position.y+hip-hip_y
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
		var gy:=City.walk_y(pt.x,pt.z)
		support=maxf(support,gy+float(sample[1])-pt.y)
	model.position.y+=support


## From lying over hands and a knee to its feet.
func _pose_rise(k:float) -> void:
	var tilt:=PI*0.5*(1.0-smoothstep(0.04,0.86,k))
	var axis:=Vector3.UP.cross(_fall_dir).normalized()
	model.basis=(Basis(Quaternion(axis,tilt))*Basis(Vector3.UP,yaw)).scaled(_fall_scale)
	model.position.y=_model_y
	if not skel:return
	for i in _fall_pose:
		skel.set_bone_pose_rotation(i,_fall_pose[i])
	var front:=Vector3(sin(yaw),0,cos(yaw))
	var across:=Vector3(cos(yaw),0,-sin(yaw))
	var flat_side:=axis
	var crouch:=smoothstep(0.0,0.46,k)
	var w:=1.0-smoothstep(0.58,1.0,k)
	for side in ["Left","Right"]:
		var sg:=1.0 if side=="Left" else -1.0
		var lower:=sg==_fall_side
		var knee:=lower                       # one knee on the ground, the other foot planted
		var arm:=(-_fall_dir*0.70+flat_side*sg*(0.55 if lower else 0.75)).lerp(Vector3.DOWN*0.85+front*0.45+across*sg*0.22,crouch)
		var fore:=(-_fall_dir*(0.20 if lower else -0.21)+flat_side*sg*0.65).lerp(Vector3.DOWN*(0.9 if lower else 0.5)+front*(0.25 if lower else 0.7),crouch)
		var thigh:=(-_fall_dir*0.93+flat_side*sg*0.13+Vector3.UP*0.1).lerp(Vector3.DOWN*0.75+front*0.25 if knee else front*0.86+Vector3.DOWN*0.28,crouch)
		var shin:=(-_fall_dir*0.93+flat_side*sg*0.09-Vector3.UP*0.12).lerp(-front*0.9+Vector3.DOWN*0.2 if knee else Vector3.DOWN*0.98-front*0.12,crouch)
		_fall_aim(side+"Arm",side+"ForeArm",arm,w)
		_fall_aim(side+"ForeArm",side+"Hand",fore,w)
		_fall_aim(side+"UpLeg",side+"Leg",thigh,w)
		_fall_aim(side+"Leg",side+"Foot",shin,w)
	var hip:=lerpf(lerpf(0.14,0.46,smoothstep(0.04,0.46,k)),_fall_hip,smoothstep(0.52,1.0,k))
	_rest_on_ground(hip)


func _up_again() -> void:
	_set_fall_shadow(false)
	_fall_pose.clear()
	_fall_settled=false
	_rise=0.0
	_knock_t=0.0
	model.basis=Basis(Vector3.UP,yaw).scaled(_fall_scale)
	model.position.y=_model_y
	if _feet:_feet.reset()
	zebra=-1
	_cross_points.clear()
	_cross_point=0
	_aside=Vector3.ZERO
	_dodge_t=0.0
	p=clampf(RoadNet._closest(net.paths[path].pts,net.paths[path].cum,Vector2(position.x,position.z)).x,0.0,net.paths[path].length)
	_seek_link()
	state="back"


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
