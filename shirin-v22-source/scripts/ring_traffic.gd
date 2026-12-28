class_name RingTraffic
extends Node3D
## Cars on the ring road: two lanes each way at highway speed, kept within a few hundred metres of the player along
## the ring and recycled ahead of them, parked out of sight while the player is far from the ring. They are the same
## solid traffic cars as in the city, so bumping one turns it into a real car (main.gd does that).

const STEP := 2.0             ## spacing of the resampled centre line
const LANES := [2.0, 6.0]     ## offsets from the centre line, to the right of the direction of travel
const SPEEDS := [19.0, 24.0]  ## inner lane a little slower, the fast lane outside
const NEAR := 420.0           ## cars are kept within this distance along the ring from the player
const ACTIVE := 380.0         ## the player must be this close to the ring for it to have traffic

var pts := PackedVector3Array()
var total := 0.0
var count := 16
var items: Array = []         ## {car, s, lane, dir, speed}
var _scenes := {}
var _rng := RandomNumberGenerator.new()
var _active := false
var lanes: Array = LANES
var speeds: Array = SPEEDS
var one_way := false          ## every car runs the same way round the loop (the mountain road's up-and-back loop)
var hide_ends := 0.0          ## cars are hidden this close to the loop's start, where the mountain loop turns back on itself
var near := NEAR
var focus_body: Node3D        ## the player on foot: cars stop short of them too


func setup(relief: Relief, scenes: Dictionary, light: bool) -> void:
	_scenes = scenes
	count = 10 if light else 16
	_rng.randomize()
	# resample the closed centre line at an even spacing so a car's place is just a distance along it
	var r := relief.ring
	var n := r.size()
	var acc := 0.0
	var next := 0.0
	for i in n:
		var a := r[i]
		var b := r[(i + 1) % n]
		var d := a.distance_to(b)
		while next <= acc + d:
			pts.append(a.lerp(b, (next - acc) / d))
			next += STEP
		acc += d
	total = pts.size() * STEP
	for k in count:
		_add_car(k)


## cars that go up the mountain road on its right side, round the lookout and back down: an up-and-back loop
func setup_mountain(relief: Relief, scenes: Dictionary, light: bool) -> void:
	_scenes = scenes
	count = 3 if light else 4
	lanes = [3.0]
	speeds = [12.5]
	one_way = true
	hide_ends = 14.0
	near = 600.0
	_rng.randomize()
	var m := relief.mtn
	var path := PackedVector3Array()
	for i in m.size() - 1:
		path.append(m[i])
	# round the lookout, keeping well inside its benches
	var top := m[m.size() - 1]
	var inn := (m[m.size() - 2] - top)
	inn.y = 0.0
	var a0 := atan2(inn.z, inn.x)
	for k in 25:
		var a := a0 - TAU * k / 24.0
		path.append(top + Vector3(cos(a), 0, sin(a)) * 11.0)
	for i in range(m.size() - 2, 0, -1):
		path.append(m[i])
	var n := path.size()
	var acc := 0.0
	var next := 0.0
	for i in n - 1:
		var a := path[i]
		var b := path[i + 1]
		var d := maxf(a.distance_to(b), 0.001)
		while next <= acc + d:
			pts.append(a.lerp(b, (next - acc) / d))
			next += STEP
		acc += d
	total = pts.size() * STEP
	for k in count:
		_add_car(k)


func _add_car(k: int) -> void:
	var ids := _scenes.keys()
	if ids.is_empty():
		return
	var id: String = ids[_rng.randi() % ids.size()]
	var t := TrafficCar.make(id, Car.PAINTS[_rng.randi() % Car.PAINTS.size()], _scenes[id])
	add_child(t)
	t.global_position = Vector3(0, -420, k * 8.0)
	t.visible = false
	var lane := k % lanes.size()
	var dir := 1 if one_way or (k / 2) % 2 == 0 else -1
	items.append({"car": t, "s": 0.0, "lane": lane, "dir": dir, "speed": speeds[lane], "live": false})


func _sample(s: float) -> Array:
	s = fposmod(s, total)
	var f := s / STEP
	var i := int(f)
	var a := pts[i % pts.size()]
	var b := pts[(i + 1) % pts.size()]
	var tan := (b - a).normalized()
	return [a.lerp(b, f - i), tan]


## distance along the ring of the centre-line point nearest to p (coarse search, then refined)
func nearest_s(p: Vector3) -> Array:
	var best := 0
	var bd := 1e18
	for i in range(0, pts.size(), 8):
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = i
	for i in range(best - 8, best + 9):
		var j := posmod(i, pts.size())
		var d := Vector2(pts[j].x - p.x, pts[j].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = j
	return [best * STEP, sqrt(bd)]


func _lane_clear(it: Dictionary, k: int, gap: float) -> bool:
	for j in items.size():
		if j == k:
			continue
		var o: Dictionary = items[j]
		if o.lane == it.lane and o.dir == it.dir and is_instance_valid(o.car) and o.live:
			if absf(wrapf(o.s - it.s, -total / 2.0, total / 2.0)) < gap:
				return false
	return true


func _place(it: Dictionary) -> void:
	var t: TrafficCar = it.car
	var sm := _sample(it.s)
	var pos: Vector3 = sm[0]
	var tan: Vector3 = sm[1] * it.dir
	var right := tan.cross(Vector3.UP).normalized()
	pos += right * lanes[it.lane]
	t.where = pos
	t.speed = it.speed
	t.global_transform = Transform3D(Basis.looking_at(-tan, Vector3.UP), pos + Vector3(0, 0.02, 0))
	if hide_ends > 0.0:
		var ss := fposmod(it.s, total)
		t.visible = ss > hide_ends and ss < total - hide_ends


func _park(it: Dictionary, k: int) -> void:
	var t: TrafficCar = it.car
	t.visible = false
	it.live = false
	t.global_position = Vector3(0, -420, k * 8.0)


func step(dt: float, focus: Vector3, player_car: Car) -> void:
	if pts.is_empty():
		return
	var ns := nearest_s(focus)
	var on: bool = ns[1] < ACTIVE
	if not on:
		if _active:
			for k in items.size():
				if is_instance_valid(items[k].car):
					_park(items[k], k)
		_active = false
		return
	var ps: float = ns[0]
	for k in items.size():
		var it: Dictionary = items[k]
		if not is_instance_valid(it.car) or (it.car as Node).get_parent() != self:
			# the player crashed into it and it became a real car: a new one takes its place
			var lane: int = it.lane
			var dir: int = it.dir
			items.remove_at(k)
			_add_car(k)
			var nw: Dictionary = items.pop_back()
			nw.lane = lane
			nw.dir = dir
			nw.speed = speeds[lane]
			nw.s = ps - dir * near
			items.insert(k, nw)
			it = nw
		var t: TrafficCar = it.car
		var rel := wrapf(it.s - ps, -total / 2.0, total / 2.0)
		if not _active or not it.live or absf(rel) > near:
			# (re)start it out of sight: behind the player for its direction, spread along its lane
			# a few tries for a spot clear of the other cars in the same lane
			for attempt in 8:
				var back: float = -it.dir * _rng.randf_range(near * 0.55, near * 0.95) if _active else _rng.randf_range(-near, near)
				it.s = ps + back
				if _lane_clear(it, k, 28.0):
					break
			t.visible = true
			it.live = true
			_place(it)
			t.reset_physics_interpolation()
			continue
		# slow down behind the player's car when it is in the lane ahead
		var target: float = speeds[it.lane]
		var blocker: Node3D = player_car if player_car else (focus_body if is_instance_valid(focus_body) else null)
		if blocker:
			var to := blocker.global_position - t.where
			var fwd := t.global_transform.basis.z
			var ahead := to.dot(fwd)
			var side := absf(to.dot(fwd.cross(Vector3.UP)))
			if ahead > 0.0 and ahead < 45.0 and side < 2.6:
				target = minf(target, maxf(0.0, ahead - 9.0) * 0.8)
		# Queue before the Shirin crossroads while a vehicle approaches from either ramp.
		if not one_way and absf(t.where.z+650)<10 and absf(focus.x+270)<10 and absf(focus.z+650)<105:
			var stop_dist: float = (-270.0-t.where.x)*it.dir
			if stop_dist>9 and stop_dist<115:
				for other in items:
					if other.live and other.dir==it.dir and other.lane==it.lane and is_instance_valid(other.car):
						var ahead_gap: float = (other.car.where.x-t.where.x)*it.dir
						if ahead_gap>0:stop_dist=minf(stop_dist,ahead_gap+4.)
				target=minf(target,maxf(0.,stop_dist-12.)*.48)
		it.speed = move_toward(it.speed, target, (3.0 if target > it.speed else 9.0) * dt)
		it.s += it.dir * it.speed * dt
		_place(it)
		var stepd: float = it.speed * dt
		for w in t._wheels:
			(w as Node3D).rotate_object_local(Vector3(0, 0, 1), -stepd / t._wheel_r)
	_active = true
