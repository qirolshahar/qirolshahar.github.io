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
var _away := Vector3.ZERO


var _drag_from := Vector3.ZERO
var _drag_to := Vector3.ZERO
var _drag_yaw := 0.0


func start(m: Node, c: Car, scene: PackedScene, drag := false) -> void:
	main = m
	car = c
	setup(scene)
	speed = 1.1
	if drag:
		_begin_drag()
	else:
		thrown_out()


## pulled out by the collar: from the seat, out through the open door, stumbling backwards
func _begin_drag() -> void:
	var out := car.global_transform.basis.x
	out.y = 0.0
	out = out.normalized()
	var door := car.door_point()
	_drag_from = car.global_transform * Vector3(car.half_width * 0.28, 0.0, car.length * 0.04)
	_drag_from.y = door.y
	_drag_to = Vector3(door.x, City.rise(door) + (City.SIDEWALK_H if _on_pavement_at(door) else City.ROAD_Y), door.z) + out * 0.9
	_drag_from.y = _drag_to.y
	_drag_yaw = atan2(out.x, out.z)        # facing out of the car, towards the player pulling
	position = _drag_from
	yaw = _drag_yaw
	model.rotation.y = yaw
	reset_physics_interpolation()
	visible = true
	state = "walk"
	mood = "dragged"
	_t = 0.0
	if car.driver == self:
		car.driver = null


## out of the driver's door onto the road, a short tumble
func thrown_out() -> void:
	var door := car.door_point()
	# the door is on the car's +x side
	var out := car.global_transform.basis.x
	out.y = 0.0
	out = out.normalized()
	visible = true
	position = Vector3(door.x, City.rise(door) + (City.SIDEWALK_H if _on_pavement_at(door) else City.ROAD_Y), door.z) + out * 0.5
	reset_physics_interpolation()
	state = "knocked"
	_knock_t = 0.0
	vel = out * 5.5 + Vector3(0, 2.6, 0)
	yaw = atan2(-out.x, -out.z)
	mood = "down"
	_t = 0.0
	_lost = 0.0
	if car.driver == self:
		car.driver = null


static func _on_pavement_at(p: Vector3) -> bool:
	var u := fposmod(p.x - City.ORG, City.PITCH)
	var v := fposmod(p.z - City.ORG, City.PITCH)
	return u > City.RH and u < City.PITCH - City.RH and v > City.RH and v < City.PITCH - City.RH


## false once the driver is gone for good (main removes them)
func step(dt: float) -> bool:
	if state == "knocked" and mood != "down":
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
			# half a second hauled out past the door, leaning back, feet scrabbling; then shoved down on the road
			var k := clampf(_t / 0.55, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			position = _drag_from.lerp(_drag_to, e)
			vel = (_drag_to - _drag_from) / 0.55
			model.rotation.y = _drag_yaw
			model.rotation.x = lerpf(0.0, -0.45, e)
			_animate(dt, true)
			if k >= 1.0:
				model.rotation.x = 0.0
				thrown_out()
				vel = vel.normalized() * 3.2 + Vector3(0, 1.8, 0)
			return true
		"down":
			tick(dt, Callable(), true)
			if _t > 1.5 and vel == Vector3.ZERO:
				mood = "getup"
				state = "walk"
				_t = 0.0
		"getup":
			# back on their feet
			model.rotation.x = lerpf(model.rotation.x, 0.0, 1.0 - exp(-6.0 * dt))
			model.position.y = lerpf(model.position.y, _model_y, 1.0 - exp(-6.0 * dt))
			if _t > 0.8:
				model.rotation.x = 0.0
				model.position.y = _model_y
				state = "flee"      # the fast gait while running back
				mood = "chase"
				_t = 0.0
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
				position.y = City.rise(position) + (City.SIDEWALK_H if _on_pavement() else City.ROAD_Y)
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
			vel = _away * speed
			position += vel * dt
			position.y = City.rise(position) + (City.SIDEWALK_H if _on_pavement() else City.ROAD_Y)
			if _t > 25.0 or (_t > 8.0 and position.distance_to(main.cam.global_position) > 70.0):
				return false
	if vel.length() > 0.2:
		yaw = lerp_angle(yaw, atan2(vel.x, vel.z), 1.0 - exp(-10.0 * dt))
	model.rotation.y = yaw
	if mood != "down":
		_animate(dt, vel.length() > 0.2)
	return true


func _walk_off() -> void:
	mood = "walk_off"
	state = "walk"
	_t = 0.0
	var away: Vector3 = position - main.hero.global_position
	away.y = 0.0
	_away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD


## the player is back at the wheel: out they go again
func eject() -> void:
	if not is_instance_valid(car):
		return
	thrown_out()


## drive the taken-back car down the road, away from the player, at a calm speed
func _drive(dt: float) -> void:
	var c := car
	var pos := c.global_position
	var away: Vector3 = pos - main.hero.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = c.global_transform.basis.z
	var target := pos + away.normalized() * 400.0
	var wp: Vector3 = main.police._waypoint(pos, target, c.global_transform.basis.z)
	var local := c.global_transform.affine_inverse() * wp
	var ang := atan2(local.x, local.z)
	var steer := clampf(ang * 1.6, -1.0, 1.0)
	var sp := c.linear_velocity.length()
	var th := 0.7 if sp < 12.0 else 0.0
	if absf(ang) > 0.6 and sp > 8.0:
		th = -0.5
	c.drive(dt, th, steer, false)
	position = c.door_point()
