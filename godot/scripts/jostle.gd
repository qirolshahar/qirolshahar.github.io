class_name Jostle
extends RefCounted
## People and cars are solid to each other. Nobody walks or drives through anybody: whoever is touched gives way, sways or
## falls, whoever does the touching is held up by it. It holds for the player, for every car in the street whoever
## drives it, and for the people themselves.

const CELL := 12.0
const NEAR := 75.0

var main: Node
var pushed := 0               ## (for the checks) how often people were pushed, thrown down, driven over
var thrown := 0
var over := 0
var hero_hit := 0
var _turn := 0
var _cells := {}
var _wait := 0.0              ## till the player can be hit again
var _bump_wait := {}


func setup(m: Node) -> void:
	main = m


## a car as a box that moves: where, half width, half length, how fast, itself
func _add(xf: Transform3D, hw: float, hl: float, v: Vector3, o: Object) -> void:
	var b := [xf, hw, hl, v, o]
	var r := hl + 1.0
	var c := xf.origin
	for i in range(floori((c.x - r) / CELL), floori((c.x + r) / CELL) + 1):
		for j in range(floori((c.z - r) / CELL), floori((c.z + r) / CELL) + 1):
			_cells.get_or_add(Vector2i(i, j), []).append(b)


func _cars(focus: Vector3) -> void:
	_cells.clear()
	var far := NEAR * NEAR
	var own: Car = main.car
	if own:
		_add(own.global_transform, own.half_width, own.length * 0.5, own.linear_velocity, own)
	var free: Array = main.kerb.loose if main.kerb else main.cars
	for list: Array in [free, main.police.street_cars() if not main.police.units.is_empty() else []]:
		for c: Variant in list:
			if is_instance_valid(c) and c != own and (c as Car).global_position.distance_squared_to(focus) < far:
				_add((c as Car).global_transform, (c as Car).half_width, (c as Car).length * 0.5, (c as Car).linear_velocity, c)
	for t: TrafficCar in main.traffic.cars:
		if t.where.distance_squared_to(focus) < far:
			var f := t.forward()
			_add(Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), t.where), t.half_width, t.length * 0.5, f * t.speed, t)
	if main.online:
		for t: TrafficCar in main.online.cars():
			if t != main.online.my_ride() and t.where.distance_squared_to(focus) < far:
				_add(t.global_transform, t.half_width, t.length * 0.5, t._fwd * t.speed, t)


func tick(dt: float) -> void:
	var hero: Node3D = main.hero
	var on_foot: bool = main.car == null and hero.visible
	var focus: Vector3 = main.car.global_position if main.car else hero.global_position
	_turn += 1
	_wait = maxf(_wait - dt, 0.0)
	_cars(focus)
	if on_foot and not hero.hold:
		_hero(dt, hero)
	var peds: Array[Ped] = main.traffic.peds
	if _turn % 7 == 0:
		# who walks looks where it goes: round posts and benches, round whoever stands there, round the player
		var stand := PackedVector3Array()
		if on_foot:
			stand.append(Vector3(focus.x, focus.z, 0.3))
		for pd in peds:
			if (pd.state == "talk" or pd.state == "wait" or pd.vel.length_squared() < 0.02) and pd.position.distance_squared_to(focus) < NEAR * NEAR:
				stand.append(Vector3(pd.position.x, pd.position.z, 0.28))
		for i in peds.size():
			var pd := peds[i]
			if (i + _turn / 7) % 2 == 0 and pd.state == "walk" and pd.vel.length_squared() > 0.02 and pd.position.distance_squared_to(focus) < NEAR * NEAR:
				pd.look_out(stand)
	for i in peds.size():
		var pd := peds[i]
		if (i + _turn) % 2 or pd.position.distance_squared_to(focus) > NEAR * NEAR:
			continue
		_person(pd, on_foot)


## the player on foot: people are in the way, cars hit
func _hero(dt: float, hero: CharacterBody3D) -> void:
	var p := hero.global_position
	for pd: Ped in main.traffic.peds:
		var d := p - pd.position
		if absf(d.x) > 0.6 or absf(d.z) > 0.6 or absf(d.y) > 1.5 or pd.state in ["knocked", "dead"]:
			continue
		d.y = 0.0
		var l := d.length()
		var deep := 0.52 - l
		if deep <= 0.0:
			continue
		var n := d / l if l > 0.02 else Vector3(cos(pd.yaw), 0, -sin(pd.yaw))
		var into := maxf(-(hero.velocity.dot(n)), 0.0)
		hero.move_and_collide(n * deep * 0.6)
		pd.shove(-n * (deep * 0.4 + into * dt * 0.35))
		if into > 0.7:
			if pd.bump(-n, into):
				pushed += 1
				if main.sound and into > 2.6:
					main.sound.body_hit(pd.position)
			# whoever runs into somebody is stopped by them
			var keep := 0.45 if into < 3.0 else 0.15
			hero.velocity += n * into * (1.0 - keep)
	if _wait > 0.0:
		return
	for b: Array in _cells.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		var v: Vector3 = b[3]
		if v.length_squared() < 5.0:
			continue
		var q: Vector3 = (b[0] as Transform3D).affine_inverse() * p
		if absf(q.x) > float(b[1]) + 0.3 or absf(q.z) > float(b[2]) + 0.35 or q.y < -1.6 or q.y > 1.3:
			continue
		var out := (p - (b[0] as Transform3D).origin).slide(Vector3.UP).normalized()
		var hit := (v - hero.velocity).slide(Vector3.UP).length()
		if v.dot(out) < 0.6 or hit < 2.4:
			continue
		_wait = 1.1
		hero_hit += 1
		hero.thrown(v.slide(Vector3.UP) * 0.62 + out * 1.2 + Vector3.UP * clampf(1.6 + hit * 0.14, 1.6, 4.2))
		main.police.hurt(clampf((hit - 2.0) * 4.6, 3.0, 75.0))
		if main.sound:
			main.sound.body_hit(p)
		if b[4] is TrafficCar:
			(b[4] as TrafficCar).speed *= 0.35
		break


## somebody in the street, and the cars around
func _person(pd: Ped, on_foot: bool) -> void:
	var p := pd.position
	for b: Array in _cells.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		var q: Vector3 = (b[0] as Transform3D).affine_inverse() * p
		var hw := float(b[1]) + 0.24
		var hl := float(b[2]) + 0.24
		if absf(q.x) > hw or absf(q.z) > hl or q.y < -1.7 or q.y > 1.4:
			continue
		var v: Vector3 = b[3]
		var o: Object = b[4]
		if pd.state in ["knocked", "dead"]:
			# over somebody lying there: the wheels feel it
			if o is Car and v.length() > 1.2 and pd.position.y < (b[0] as Transform3D).origin.y + 0.6 and absf(q.x) < float(b[1]) and absf(q.z) < float(b[2]):
				var now := Time.get_ticks_msec()
				if now > int(_bump_wait.get(o.get_instance_id(), 0)):
					_bump_wait[o.get_instance_id()] = now + 230
					over += 1
					var c := o as Car
					c.apply_impulse(Vector3.UP * c.mass * 0.42 - v.slide(Vector3.UP).normalized() * c.mass * 0.25, c.global_basis * Vector3(q.x, 0.0, q.z) * 0.8)
			continue
		var along := v.slide(Vector3.UP)
		var gap := along - pd.vel.slide(Vector3.UP)
		# out by the nearest side
		var side := hw - absf(q.x)
		var end := hl - absf(q.z)
		var n := Vector3(signf(q.x) if q.x != 0.0 else 1.0, 0, 0) if side < end else Vector3(0, 0, signf(q.z))
		n = ((b[0] as Transform3D).basis * n).slide(Vector3.UP).normalized()
		if gap.length() > 2.4 and along.length() > 1.6 and (gap.dot(n) > 1.2 or side > 0.35 and end > 0.35):
			pd.knock(along)
			thrown += 1
			main.traffic.emit_signal("ped_hit" if o == main.car else "ped_struck", p)
			if o is Car:
				# seventy-five kilograms against the car's own weight
				(o as Car).linear_velocity *= 1.0 - 75.0 / ((o as Car).mass + 75.0)
			elif o is TrafficCar:
				(o as TrafficCar).speed *= 0.4
			return
		pd.shove(n * minf(side, end))
		if along.length() > 0.4:
			pd.bump(n, along.length())
