class_name JackedDriver
extends Ped
## The driver the player pulled out of a car. Lands on the road, gets up and runs back for the car.
## If they reach the door while the car is standing or crawling, they pull the player out and drive off in it.
## If the player gets away, they give up and walk off. They can be shot or run over like anyone on the street.

const RUN := 3.8
const GIVE_UP_DIST := 55.0

var main: Node
var car: Car
var mood := "down"       ## down, getup, chase, pull, drive, walk_off
var _t := 0.0
var _lost := 0.0


var _drag_from := Vector3.ZERO
var _drag_to := Vector3.ZERO
var _drag_yaw := 0.0
var _seat_yaw := 0.0
var who: PackedScene
var owns := true            ## the one at the wheel wants the car back; who rode along only runs
var _sink := 0.0            ## how much lower the hips are on the seat than standing


func start(m: Node, c: Car, scene: PackedScene, drag := false) -> void:
	main = m
	car = c
	who = scene
	net = m.traffic.net
	setup(scene)
	speed = 1.1
	if drag:
		_begin_drag()
	else:
		thrown_out()


## somebody who rode along: out at their own door and away
func run_from(m: Node, c: Car, scene: PackedScene, behind := false) -> void:
	main = m
	car = c
	who = scene
	owns = false
	net = m.traffic.net
	setup(scene)
	var out := -_outward()
	var at := c.global_transform * Vector3(-c.side * (c.half_width + 0.45), 0.0, Seat.hip_local(c).z - (0.95 if behind else 0.1))
	position = Vector3(at.x, City.walk_y(at.x, at.z, at.y), at.z)
	yaw = atan2(out.x, out.z)
	model.rotation.y = yaw
	reset_physics_interpolation()
	_join_street()
	flee(c.global_position)
	mood = "walk_off"
	_t = 0.0


## onto the nearest pavement, and along it from now on like anybody else
func _join_street() -> void:
	var best := INF
	for i: int in net.paths_near(position, 40.0):
		var c2: Vector3 = Vector3(RoadNet._closest(net.paths[i].pts, net.paths[i].cum, Vector2(position.x, position.z)).x, 0, 0)
		var q := net.path_at(i, clampf(c2.x, 0.0, net.paths[i].length))
		var d := q.distance_to(Vector2(position.x, position.z))
		if d < best:
			best = d
			path = i
	_up_again()
	dir = 1 if randf() < 0.5 else -1
	if best == INF:
		state = "walk"


## away from the car on the side its driver sits, level
func _outward() -> Vector3:
	var out := car.global_transform.basis.x * car.side
	out.y = 0.0
	return out.normalized()


## pulled out by the collar: from the seat, out through the open door, stumbling backwards
func _begin_drag() -> void:
	var out := _outward()
	var door := car.door_point()
	var hp := Seat.hip_local(car)
	_drag_from = car.global_transform * Vector3(hp.x, car.floor_y, hp.z)
	_drag_to = Vector3(door.x, City.walk_y(door.x, door.z, door.y), door.z) + out * 0.9
	_drag_from.y = City.walk_y(_drag_from.x, _drag_from.z, door.y)
	_drag_yaw = atan2(out.x, out.z)        # facing out of the car, towards the player pulling
	_seat_yaw = car.global_rotation.y
	var stood := 0.95
	if skel and _hips >= 0:
		stood = (Car._rel_xform(skel, self) * skel.get_bone_global_rest(_hips).origin).y
	_sink = maxf(0.0, stood - (hp.y - car.floor_y))
	position = _drag_from
	yaw = _seat_yaw
	visible = true
	state = "walk"
	mood = "dragged"
	_t = 0.0
	_animate(0.0, false)
	_drag_pose(0.0)
	reset_physics_interpolation()
	if car.driver == self:
		car.driver = null


## k = 0 on the seat, 1 on their feet by the car: turned to the door, pulled out over the sill and up
func _drag_pose(k: float) -> void:
	var e := k * k * (3.0 - 2.0 * k)
	var sat := 1.0 - smoothstep(0.2, 0.9, k)
	yaw = lerp_angle(_seat_yaw, _drag_yaw, smoothstep(0.0, 0.5, k))
	position = _drag_from.lerp(_drag_to, e)
	model.rotation = Vector3(-0.3 * smoothstep(0.35, 1.0, k), yaw, 0.0)
	model.position.y = _model_y - _sink * sat
	if skel == null:
		return
	var front := Vector3(sin(yaw), 0, cos(yaw))
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var step_ := sin(k * TAU * 1.5)
	for s in ["Left", "Right"]:
		var sg := 1.0 if s == "Left" else -1.0
		_fall_aim(s + "UpLeg", s + "Leg", (front * (0.95 * sat + 0.25 * step_ * sg) + Vector3.DOWN * (1.0 - 0.8 * sat) + across * sg * 0.12).normalized(), 0.9)
		_fall_aim(s + "Leg", s + "Foot", (Vector3.DOWN + front * (0.35 * sat - 0.3 * maxf(0.0, -step_ * sg))).normalized(), 0.9)
		# the hands come up in front of them
		_fall_aim(s + "Arm", s + "ForeArm", (front * 0.55 + Vector3.DOWN * 0.7 + across * sg * 0.35).normalized(), 0.8)
		_fall_aim(s + "ForeArm", s + "Hand", (front * 0.8 + Vector3.UP * 0.45 - across * sg * 0.1).normalized(), 0.8)


## out of the driver's door onto the road: shoved over, down on the ground (no leap into the air)
func thrown_out() -> void:
	var out := _outward()
	visible = true
	if mood != "dragged":
		var door := car.door_point()
		position = Vector3(door.x, City.walk_y(door.x, door.z, door.y), door.z) + out * 0.35
		yaw = atan2(out.x, out.z)
		model.rotation = Vector3(0, yaw, 0)
		model.position.y = _model_y
		_animate(0.0, false)
		reset_physics_interpolation()
	state = "knocked"
	_hurt_v = 99.0                 # (gets up by step(), sooner than somebody a car has hit)
	_rise = 0.0
	_begin_fall(out * 2.3, 0.15)
	mood = "down"
	_t = 0.0
	_lost = 0.0
	if car.driver == self:
		car.driver = null


static func _on_pavement_at(p: Vector3) -> bool:
	return City.on_pavement(p.x, p.z)


## false once the driver is gone for good (main removes them)
func step(dt: float) -> bool:
	if state == "knocked" and mood not in ["down", "getup"]:
		# run over: down again, and up again after a moment
		mood = "down"
		_t = 0.0
	if state == "dead":
		mood = "dead"
		return tick(dt, Callable(), true)
	_t += dt
	var car_ok := is_instance_valid(car) and not car.is_queued_for_deletion()
	match mood:
		"dragged":
			# half a second hauled out past the door, feet scrabbling; then shoved down on the road
			var k := clampf(_t / 0.55, 0.0, 1.0)
			vel = (_drag_to - _drag_from) / 0.55
			_drag_pose(k)
			if k >= 1.0:
				thrown_out()
			return true
		"down":
			tick(dt, Callable(), true)
			if _fall_settled and _t > 1.5:
				mood = "getup"
				_rise = 0.0
				_t = 0.0
			return true
		"getup":
			# over a knee and back on their feet, as tall as before
			_rise += dt / 1.5
			vel = Vector3.ZERO
			_pose_rise(clampf(_rise, 0.0, 1.0))
			if _rise >= 1.0:
				_on_their_feet()
				if not owns:
					_walk_off()
					return true
				state = "flee"      # the fast gait while running back
				mood = "chase"
				_t = 0.0
			return true
		"chase":
			if not car_ok:
				_walk_off()
				return true
			var door := car.door_point()
			var to := door - position
			to.y = 0.0
			var d := to.length()
			var sp := car.linear_velocity.length()
			if d < 1.1 and sp < 2.5:
				mood = "pull"
				_t = 0.0
				vel = Vector3.ZERO
			else:
				vel = to / maxf(d, 0.001) * RUN
				position += vel * dt
				position.y = City.walk_y(position.x, position.z, position.y + 0.5)
				# lost the car: it drives away faster than they can run
				_lost = _lost + dt if (d > 14.0 and sp > 7.0) or d > GIVE_UP_DIST else maxf(_lost - dt, 0.0)
				if _lost > 3.0:
					_walk_off()
		"pull":
			vel = Vector3.ZERO
			if not car_ok:
				_walk_off()
				return true
			var to2 := car.global_position - position
			yaw = lerp_angle(yaw, atan2(to2.x, to2.z), 1.0 - exp(-10.0 * dt))
			if car.linear_velocity.length() > 3.0 or car.door_point().distance_to(position) > 2.0:
				mood = "chase"
			elif _t > 0.7:
				# their car again: the player is put out on the road and the driver takes off
				main.driver_took_back(self)
				mood = "drive"
				_t = 0.0
				visible = false
				car.driver = self
		"drive":
			if not car_ok:
				return false
			_drive(dt)
			var cam: Camera3D = main.cam
			var far := car.global_position.distance_to(cam.global_position) > 160.0
			if (_t > 40.0 and far) or _t > 120.0:
				main.remove_car(car)
				return false
			return true
		"walk_off":
			# back to the pavement and on along it, one of the people in the street again
			var there := tick(dt, main.traffic._can_ped_cross, true)
			return there and not ((_t > 25.0 and position.distance_to(main.cam.global_position) > 45.0) or position.distance_to(main.cam.global_position) > 110.0)
	if vel.length() > 0.2:
		yaw = lerp_angle(yaw, atan2(vel.x, vel.z), 1.0 - exp(-10.0 * dt))
	model.rotation.y = yaw
	_animate(dt, vel.length() > 0.2)
	return true


func _on_their_feet() -> void:
	_set_fall_shadow(false)
	_fall_pose.clear()
	_fall_settled = false
	_rise = 0.0
	_knock_t = 0.0
	model.basis = Basis(Vector3.UP, yaw).scaled(_fall_scale)
	model.position.y = _model_y
	if _feet:
		_feet.reset()


func _walk_off() -> void:
	mood = "walk_off"
	_t = 0.0
	_join_street()


## the player is back at the wheel: out they go again
func eject() -> void:
	if not is_instance_valid(car):
		return
	Sitter.empty(car)
	thrown_out()


var _way := {}


## drive the taken-back car down the road, away from the player, at a calm speed
func _drive(dt: float) -> void:
	var c := car
	var pos := c.global_position
	var away: Vector3 = pos - main.hero.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = c.global_transform.basis.z
	var target := pos + away.normalized() * 400.0
	var wp: Vector3 = Police._waypoint(pos, target, c.global_transform.basis.z, _way)
	var local := c.global_transform.affine_inverse() * wp
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 1.6, -1.0, 1.0)
	var sp := c.linear_velocity.length()
	var th := 0.7 if sp < 12.0 else 0.0
	if absf(ang) > 0.6 and sp > 8.0:
		th = -0.5
	c.drive(dt, th, steer, false)
	position = c.door_point()
