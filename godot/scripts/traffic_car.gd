class_name TrafficCar
extends AnimatableBody3D
## A car driven by the city along Samarkand's real streets: it keeps to its lane, stops at red lights, gives way on the
## smaller streets and at zebras, and stays behind whatever is ahead. The way ahead is a line of points that always
## reaches further than the car can brake. It is a moving solid body; when the player hits it or takes it over, main.gd
## replaces it with a physical Car.

const FOLLOW_SPACE := 2.5
const AHEAD := 62.0            ## metres of road laid out before the car
const STEP := 3.0


## a crossing on the way
class Turn:
	var d0 := 0.0              ## metres along the car's way where it leaves its street
	var d1 := 0.0              ## and where it is on the next one
	var s1 := 0.0              ## metres along that one
	var stop := 0.0            ## where the front bumper waits
	var from := -1
	var to := -1
	var lane := 0              ## the lane it comes into
	var cross := -1
	var angle := 0.0
	var ctl := false           ## a real crossing: needs leave to go
	var n0 := 0                ## how many points the way had before it
	var line := PackedVector2Array()    ## the curve itself, for telling who is in whose way


var net: RoadNet
var model_id := ""
var paint := Car.AS_MADE
var livery := ""
var edge := -1                 ## the piece of street it is on
var lane := 0
var speed := 0.0
var keen := 1.0                ## how near the driver goes to the street's speed
var length := 4.5
var half_width := 0.9
var soft := false              ## it is somebody on their feet that is in the way: no car stops dead for them
var gap := 1e9                 ## free road ahead, filled in by Traffic each tick
var hold := 1e9                ## metres to a zebra with people on it (Traffic)
var stuck := 0.0
var behind: Variant = null     ## what it keeps its distance from (Traffic)
var siren := 0.0               ## seconds a police car's siren still sounds right behind: it moves on, whatever the light
var turning := false
## Traffic lets a car go when nobody's way across the crossing meets its own and there is room beyond it. A car that has
## been let go keeps the crossing until its rear bumper is clear, whatever the light does.
var permit := true
var claimed := false
var wait := 0.0
var asked := 0.0             ## how long it had waited when it last looked for another way out
var where := Vector3(0, -400, 0)   ## where the car is now (global_transform lags a physics step behind)
var side := 0.0                ## metres it stands right of its lane (a bus at its stop)
var side_v := 0.0
## out of the camera's view and away from the player: the body is moved only every 4th step and the wheels and
## brake lights rest (the car still drives, keeps its gap and stops at lights; `where` is always exact)
var asleep := false
## v117: free road ahead as last looked (Traffic looks every other step, for a car nobody sees every sixth)
var free_road := 1e9
## v117: so far from the camera that only its one-piece copy is drawn: the wheels do not turn and the parts of the full
## model are not moved along
var far_off := false
var _far_of: Node3D = null      ## the model that has a far copy
var _near_parts: Array = []
var _lamp_was := -1.0
var _fwd := Vector3(0, 0, 1)
var _nap := 0
var _wheels: Array = []
var _wheel_r := 0.33

var d := 0.0                   ## metres along its way
var _level := INF              ## the height of the street it is on; INF: only just put there
var e0 := 0.0                  ## where along its way the street it is on begins
var turns: Array[Turn] = []    ## the crossings ahead (the first one may be being crossed)
var pts := PackedVector2Array()
var cum := PackedFloat32Array()
var vmax := PackedFloat32Array()    ## how fast each place can be taken
var zebras: Array = []         ## [metres along the way, zebra]
var _tail_e := -1              ## the street and place the way is laid out to
var _tail_s := 0.0
var _tail_lane := 0
var _after: Array = []         ## [edge, turn angle] that comes after the tail's street
var _planned := false
var _then: Array = []          ## and what after that; the lane to come into and how much of both streets the curve takes
var _nl := 0
var _cut := 0.0
var _over := false             ## the way ends here


static func create(id: String, col: Color) -> TrafficCar:
	var sc := load("res://assets/vehicles/" + id + ".glb") as PackedScene
	if sc == null:
		return null
	return make(id, col, sc)


static func make(id: String, col: Color, sc: PackedScene, dress := "") -> TrafficCar:
	var t := TrafficCar.new()
	t.model_id = id
	t.paint = col
	t.livery = dress
	var m := sc.instantiate() as Node3D
	t._setup(m)
	Livery.dress(t, m, dress, id)
	return t


func _setup(model: Node3D) -> void:
	sync_to_physics = true
	model.rotation.y = -PI / 2.0
	add_child(model)
	Car.tune_materials(model, paint, self)
	var box := AABB()
	var first := true
	for mi in Car._meshes(model):
		(mi as GeometryInstance3D).visibility_range_end = Car.draw_range
		(mi as GeometryInstance3D).lod_bias = Car.lod
		var b: AABB = Car._rel_xform(mi, self) * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	model.position.y = -box.position.y
	length = box.size.z
	half_width = box.size.x / 2.0
	if Car.attach_far(model, model_id, paint, Car._meshes(model)) != null:
		_far_of = model
	for ch in model.get_children():
		if ch is Node3D and ch.name.begins_with("W_"):
			_wheels.append(ch)
			if Car.LEANING.has(model_id):       # its wheels lean in their shape: they turn about the axle as it leans
				var tilt := deg_to_rad(Car.LEANING[model_id]) * (1.0 if (ch as Node3D).position.z < 0.0 else -1.0)
				ch.set_meta("axle", Basis(Vector3(1, 0, 0), tilt) * Vector3(0, 0, 1))
				Car.part_caliper(ch as MeshInstance3D, (ch as Node3D).transform, model)
			var wb := AABB()
			for mi in Car._meshes(ch):
				wb = Transform3D((ch as Node3D).basis) * (mi as MeshInstance3D).mesh.get_aabb()
			_wheel_r = maxf(0.25, wb.size.y / 2.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(box.size.x * 0.96, box.size.y * 0.8, box.size.z * 0.97)
	cs.shape = sh
	cs.position = Vector3(box.get_center().x, box.size.y * 0.5, box.get_center().z)
	add_child(cs)
	keen = randf_range(0.78, 1.0)


## on a street, `s` metres along it
func place(e: int, s: float, ln := -1) -> void:
	edge = e
	stuck = 0.0
	permit = true
	claimed = false
	wait = 0.0
	gap = 1e9
	hold = 1e9
	free_road = 0.0
	turning = false
	_level = INF
	asleep = false
	_nap = 0
	side = 0.0
	side_v = 0.0
	turns.clear()
	zebras.clear()
	_over = false
	_planned = false
	_after = _choose(e)
	lane = ln if ln >= 0 else _lane_for(e, _after)
	pts = PackedVector2Array()
	cum = PackedFloat32Array()
	vmax = PackedFloat32Array()
	_tail_e = e
	_tail_lane = lane
	_tail_s = maxf(0.0, s - 5.0)
	d = s - _tail_s
	e0 = -_tail_s
	_note_zebras(e, _tail_s, 0.0)
	_add(net.at(e, _tail_s, net.edges[e].lanes[lane]))
	_lay()
	speed = _limit() * 0.8
	_apply()
	reset_physics_interpolation()


# ---------------------------------------------------------------- the way ahead
## where to go from the end of a street: mostly on, now and then round a corner; never into a yard or a dead end if
## there is another way
func _choose(e: int, not_to := -1) -> Array:
	var best: Array = []
	var total := 0.0
	var opts := net.edges[e].next
	for pass_ in 2:
		for o: Array in opts:
			var q := net.edges[o[0]]
			if o[0] == not_to:
				continue
			var w := 0.6 if absf(o[1]) < 0.5 else 0.2 if absf(o[1]) < 2.5 else 0.004
			w *= 0.5 + q.rank * 0.5
			if q.yard or q.dead:
				w = 0.0 if pass_ == 0 else 1.0
			elif q.out:
				w *= 0.1
			if w <= 0.0:
				continue
			total += w
			if randf() * total < w:
				best = o
		if not best.is_empty():
			break
	return best


func _lane_for(e: int, turn: Array) -> int:
	var n := net.edges[e].lanes.size()
	if n < 2:
		return 0
	if turn.is_empty() or absf(turn[1]) < 0.5:
		return randi() % n
	return n - 1 if turn[1] > 0.0 else 0


func _add(p: Vector2) -> void:
	var n := pts.size()
	if n > 0:
		var l := p.distance_to(pts[n - 1])
		if l < 0.05:
			return
		cum.append(cum[n - 1] + l)
	else:
		cum.append(0.0)
	pts.append(p)
	vmax.append(99.0)
	if n >= 2:
		var a := pts[n - 1] - pts[n - 2]
		var b := p - pts[n - 1]
		var bend := absf(a.angle_to(b)) / maxf((a.length() + b.length()) * 0.5, 0.3)
		if bend > 0.004:
			vmax[n - 1] = maxf(3.2, sqrt(3.4 / bend))


func _note_zebras(e: int, s: float, at: float) -> void:
	for z: Array in net.edges[e].zebras:
		if z[0] > s:
			zebras.append([at + z[0] - s, int(z[1])])


## the crossing at the end of the tail's street: what comes after it, hence which lane to come into
func _plan() -> void:
	_planned = true
	var e := net.edges[_tail_e]
	var n := net.edges[_after[0]]
	var ang: float = _after[1]
	_then = _choose(_after[0])
	_nl = _lane_for(_after[0], _then)
	if absf(ang) < 0.5:
		# straight on: those side by side stay side by side (counted from the kerb); one lane over at most for the next turn
		var to := maxi(n.lanes.size() - (e.lanes.size() - _tail_lane), 0)
		_nl = to if _then.is_empty() or absf(_then[1]) < 0.5 else clampi(_nl, maxi(to - 1, 0), mini(to + 1, n.lanes.size() - 1))
	_cut = cut(e, n, _tail_lane, _nl, ang)


## how much of both streets the curve takes: enough for a car to get round
static func cut(e: RoadNet.Edge, n: RoadNet.Edge, lane: int, nl: int, ang: float) -> float:
	var room := e.pts[e.pts.size() - 1].distance_to(n.pts[0])
	var c := clampf(6.5 * tan(minf(absf(ang), 2.2) * 0.5) - room * 0.5, 0.0, 9.0)
	return maxf(c, 7.0 - room * 0.5) if absf(e.lanes[lane] - n.lanes[nl]) > 0.3 else c


## the curve itself (Bezier): leaves along the one street, arrives along the other
static func bow(p0: Vector2, w0: Vector2, p2: Vector2, w2: Vector2, ang: float) -> PackedVector2Array:
	var far := p0.distance_to(p2)
	var o := PackedVector2Array()
	var k := clampf(tan(minf(absf(ang), 2.4) * 0.25) * 4.0 / 3.0 / maxf(2.0 * sin(minf(absf(ang), 2.4) * 0.5), 0.01), 0.33, 0.62) * far
	var m := clampi(ceili(far / 2.0), 2, 14)
	for i in range(1, m + 1):
		o.append(p0.bezier_interpolate(p0 + w0 * k, p2 - w2 * k, p2, float(i) / m))
	return o


## lay the way out until it is AHEAD metres past the car
func _lay() -> void:
	while not _over and cum[cum.size() - 1] < d + AHEAD:
		var e := net.edges[_tail_e]
		if _after.is_empty():
			# the street ends here
			while _tail_s < e.length - 0.1:
				_tail_s = minf(_tail_s + STEP, e.length)
				_add(net.at(_tail_e, _tail_s, e.lanes[_tail_lane]))
			_over = true
			return
		if not _planned:
			_plan()
		var n := net.edges[_after[0]]
		var ang: float = _after[1]
		var nl := _nl
		var ca := minf(_cut, maxf(0.0, (e.length - _tail_s) - 0.5)) if e.length - _tail_s < _cut + 0.5 else _cut
		var cb := minf(_cut, n.length * 0.45)
		var stop_s := e.length - ca
		if stop_s - _tail_s > STEP * 1.5:
			_tail_s += STEP
			_add(net.at(_tail_e, _tail_s, e.lanes[_tail_lane]))
			continue
		if _tail_s < stop_s - 0.05:
			_tail_s = stop_s
			_add(net.at(_tail_e, _tail_s, e.lanes[_tail_lane]))
		var t := Turn.new()
		t.from = _tail_e
		t.to = _after[0]
		t.lane = nl
		t.cross = e.b
		t.angle = ang
		t.ctl = net.cross_n[e.b] > 2 or e.phase >= 0
		t.n0 = pts.size()
		t.d0 = cum[cum.size() - 1]
		t.stop = t.d0 - (e.length - ca) + minf(e.stop, e.length - ca + length * 0.5 - 0.5)
		var p0 := pts[pts.size() - 1]
		var p2 := net.at(t.to, cb, n.lanes[nl])
		var far := p0.distance_to(p2)
		if far > 0.3:
			t.line.append(p0)
			for p in bow(p0, net.way(t.from, _tail_s), p2, net.way(t.to, cb), ang):
				_add(p)
				t.line.append(p)
		t.line.append(net.at(t.to, minf(cb + 5.0, n.length), n.lanes[nl]))
		t.d1 = cum[cum.size() - 1]
		t.s1 = cb
		turns.append(t)
		_note_zebras(t.to, cb, t.d1)
		_tail_e = t.to
		_tail_s = cb
		_tail_lane = nl
		_after = _then
		_planned = false


## another way out of the crossing ahead, when the one chosen stays blocked
func rethink() -> void:
	if turns.is_empty() or claimed:
		return
	var t := turns[0]
	var o := _choose(t.from, t.to)
	if o.is_empty():
		return
	pts.resize(t.n0)
	cum.resize(t.n0)
	vmax.resize(t.n0)
	var z: Array = []
	for q: Array in zebras:
		if q[0] <= t.d0:
			z.append(q)
	zebras = z
	turns.clear()
	_tail_e = t.from
	_tail_lane = lane
	_tail_s = t.d0 - e0
	_after = o
	_planned = false
	_over = false
	_lay()


func _index(at: float) -> int:
	return clampi(cum.bsearch(at, false) - 1, 0, cum.size() - 2)


func way_at(at: float) -> Vector2:
	var i := _index(at)
	return pts[i].lerp(pts[i + 1], (at - cum[i]) / maxf(cum[i + 1] - cum[i], 0.001))


## what the street and the bends ahead allow
func _limit() -> float:
	var v := net.edges[edge].speed * keen * 1.12          # (v162: the town's traffic gets along a little quicker)
	var i := _index(d)
	var reach := d + speed * speed / 5.0 + 6.0
	while i < cum.size() and cum[i] < reach:
		if vmax[i] < 60.0:
			v = minf(v, sqrt(vmax[i] * vmax[i] + 5.0 * maxf(0.0, cum[i] - d - 1.0)))
		i += 1
	return v


func _apply() -> void:
	var hl := length * 0.3
	var a := way_at(d + hl)
	var b := way_at(maxf(d - hl, 0.0))
	var f2 := (a - b).normalized()
	if f2 == Vector2.ZERO:
		f2 = Vector2(_fwd.x, _fwd.z)
	var mid := (a + b) * 0.5
	if side != 0.0 or side_v != 0.0:
		mid += Vector2(-f2.y, f2.x) * side
		if speed > 0.3:
			f2 = (f2 * speed + Vector2(-f2.y, f2.x) * side_v).normalized()
	_put(Vector3(mid.x, 0, mid.y), Vector3(f2.x, 0, f2.y))


func _put(pos: Vector3, f: Vector3) -> void:
	_fwd = f
	# which of two streets, one above the other: the one it has been on (a street's name changes right under the bridge)
	var by := _level + 0.4 if _level < INF else -INF if net.dips(edge) else INF
	if asleep:
		_nap += 1
		if _nap % 4 != 0:
			where = Vector3(pos.x, City.hy(pos.x, pos.z, by), pos.z)
			_level = where.y
			return
	# follow the street's rise and fall: pitch from the ground ahead and behind, roll from either side
	var sd := Vector3(-f.z, 0.0, f.x)
	var hl := length * 0.4
	var yf := City.hy(pos.x + f.x * hl, pos.z + f.z * hl, by)
	var yb := City.hy(pos.x - f.x * hl, pos.z - f.z * hl, by)
	var yl := City.hy(pos.x + sd.x * 0.8, pos.z + sd.z * 0.8, by)
	var yr := City.hy(pos.x - sd.x * 0.8, pos.z - sd.z * 0.8, by)
	var ahead := (f * (2.0 * hl) + Vector3(0, yf - yb, 0)).normalized()
	var up := (sd * 1.6 + Vector3(0, yl - yr, 0)).normalized().cross(ahead).normalized()
	if up.y < 0.0:
		up = -up
	var y := (yf + yb) * 0.5
	where = Vector3(pos.x, y, pos.z)
	_level = y
	global_transform = Transform3D(Basis.looking_at(-ahead, up), Vector3(pos.x, y + City.ROAD_Y, pos.z))


func forward() -> Vector3:
	return _fwd


## back in view: put the body exactly where the car is and draw it from there, with no slide from the old spot
func wake() -> void:
	asleep = false
	_nap = 0


## only the far copy is seen from here on (or the full model again)
func stand_off(on: bool) -> void:
	if on == far_off or _far_of == null:
		return
	far_off = on
	if _near_parts.is_empty():
		for ch in _far_of.get_children():
			if ch is Node3D and ch.name != "Far" and ch.name != "Shade":
				_near_parts.append(ch)
	for n: Node3D in _near_parts:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		n.visible = not on
		if not on:
			n.reset_physics_interpolation()


## the crossing it comes to, or is on
func turn() -> Turn:
	return turns[0] if not turns.is_empty() else null


## metres from the front bumper to where it has to wait
func stop_distance() -> float:
	return turns[0].stop - d - length * 0.5 if not turns.is_empty() else INF


## Yellow is a stop signal unless braking before the line is already
## uncomfortable. A stationary queue must never begin moving on yellow.
func may_enter(light: String, to_stop: float, grip: float) -> bool:
	return light == "g" or (light == "a" and speed > 1.0 and to_stop <= speed * speed / (9.0 * grip) + 0.4)


static func following_target(gap_: float, grip: float, headway := 1.25) -> float:
	var clear := maxf(0.0, gap_ - FOLLOW_SPACE)
	return minf(clear * grip / headway, sqrt(9.0 * grip * clear))


## light: what the crossing ahead shows this street; returns false when the car's way ends (it leaves the city).
func tick(dt: float, light: String) -> bool:
	var grip := clampf(Car.grip_k, 0.7, 1.0)
	_lay()
	if _over and d > cum[cum.size() - 1] - length * 0.5:
		return false
	var target := _limit() * sqrt(grip)
	var t := turn()
	var to_stop := INF
	var stop_limit := INF
	if t and t.ctl and not claimed:
		to_stop = stop_distance()
		var ok := permit and may_enter(light, to_stop, grip)
		if ok:
			# (leave given for a moment and taken back again must not send it to the end of the queue)
			if speed > 2.0:
				wait = 0.0
			if light == "a" or to_stop <= speed * speed / (9.0 * grip) + 0.4:
				# Commit from the dilemma zone: a new crossing request or a
				# change of signal must not force a sudden stop at the bumper.
				claimed = true
				wait = 0.0
		else:
			stop_limit = maxf(0.0, to_stop)
			wait = wait + dt if to_stop < 20.0 else 0.0
	if hold < stop_limit:
		stop_limit = maxf(0.0, hold)
	if stop_limit < INF:
		target = minf(target, minf(stop_limit * 1.35, sqrt(6.5 * grip * stop_limit)))
	# Keep a gap to whatever is ahead (including a queue on a green light).
	var clear := maxf(0.0, gap - FOLLOW_SPACE)
	target = minf(target, following_target(gap, grip))
	var old_speed := speed
	var acc := 2.7 * grip if target > speed else 4.5 * grip
	if clear < speed * speed / (9.0 * grip):
		acc = 8.0
	speed = move_toward(speed, target, acc * dt)
	# Even a suddenly stopped leader, or a long frame, must not let the
	# bumper tunnel through it or through a red stop line.
	# (somebody who steps out right before it is another matter: it brakes as hard as tyres can, and hits them)
	var travel := minf(speed * dt, stop_limit if soft and speed > 1.5 else minf(clear, stop_limit))
	if dt > 0.0:
		speed = travel / dt
	stuck = stuck + dt if speed < 0.2 and target < 0.2 else 0.0
	d += travel
	turning = t != null and d > t.d0 and d < t.d1 and absf(t.angle) > 0.3
	if t:
		if t.ctl and not claimed and d + length * 0.5 > t.stop + 0.3:
			claimed = true
		if edge != t.to and d >= t.d1:
			edge = t.to
			lane = t.lane
			e0 = t.d1 - t.s1
		if d - length * 0.5 > t.d1 + 0.5:
			turns.pop_front()
			claimed = false
			permit = false
	while not zebras.is_empty() and zebras[0][0] < d - length * 0.5:
		zebras.pop_front()
	if d > 240.0:
		_trim()
	_apply()
	if asleep or far_off:
		return true
	for w in _wheels:
		(w as Node3D).rotate_object_local(w.get_meta("axle", Vector3(0, 0, 1)), -travel / _wheel_r)
	var lamp := 3.5 if (speed < old_speed - 0.01 or speed < 0.3) else 0.3 + Car.night_k * 1.4
	if absf(lamp - _lamp_was) > 0.02:
		_lamp_was = lamp
		Car.set_brake_lamps(self, lamp)
	return true


## metres along the street it is on
func along() -> float:
	return d - e0


## forget the road already driven
func _trim() -> void:
	var k := _index(d - 12.0)
	if k < 1:
		return
	var off := cum[k]
	pts = pts.slice(k)
	vmax = vmax.slice(k)
	cum = cum.slice(k)
	for i in cum.size():
		cum[i] -= off
	d -= off
	e0 -= off
	for z: Array in zebras:
		z[0] -= off
	for t in turns:
		t.d0 -= off
		t.d1 -= off
		t.stop -= off
		t.n0 -= k
