class_name TrafficCar
extends AnimatableBody3D
## A car driven by the city: keeps to the right-hand inner lane, stops at red lights and behind whatever is ahead,
## and picks straight / left / right at each crossing. It is a moving solid body; when the player hits it or takes
## it over, main.gd replaces it with a physical Car.

const LANE := 2.6

var model_id := ""
var paint := Car.AS_MADE
var livery := ""
var axis := 0          ## 0: road runs along x (z fixed), 1: road runs along z (x fixed)
var line := 0          ## index of the road line, its coordinate is City.gl(line)
var dir := 1
var s := 0.0           ## coordinate along the road
var speed := 0.0
var cruise := 11.0
var length := 4.5
var half_width := 0.9
var turning := false
var gap := 1e9         ## free road ahead, filled in by Traffic each tick
var stuck := 0.0
var where := Vector3(0, -400, 0)   ## where the car is now (global_transform lags a physics step behind)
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
var _p0 := Vector3.ZERO
var _p1 := Vector3.ZERO
var _p2 := Vector3.ZERO
var _t := 0.0
var _len := 1.0
var _next := [0, 0, 1]   ## axis, line, dir after the crossing
var _wheels: Array = []
var _wheel_r := 0.33


static func lane_pos(a: int, ln: int, d: int, along: float) -> Vector3:
	var c := City.gl(ln)
	return Vector3(along, 0, c + d * LANE) if a == 0 else Vector3(c - d * LANE, 0, along)


static func fwd_of(a: int, d: int) -> Vector3:
	return Vector3(d, 0, 0) if a == 0 else Vector3(0, 0, d)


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
	cruise = randf_range(9.5, 13.0)


func place(a: int, ln: int, d: int, along: float) -> void:
	axis = a
	line = ln
	dir = d
	s = along
	turning = false
	stuck = 0.0
	gap = 1e9
	free_road = 0.0
	speed = cruise * 0.7
	asleep = false
	_nap = 0
	_apply(lane_pos(a, ln, d, along), fwd_of(a, d))
	reset_physics_interpolation()


func _apply(pos: Vector3, fwd: Vector3) -> void:
	var f := Vector3(fwd.x, 0.0, fwd.z).normalized()
	_fwd = f
	if asleep:
		_nap += 1
		if _nap % 4 != 0:
			where = pos + Vector3(0, City.rise(pos), 0)
			return
	# follow the street's rise and fall: pitch from the ground ahead and behind, roll from either side
	var sd := Vector3(-f.z, 0.0, f.x)
	var hl := length * 0.4
	var yf := City.rise(pos + f * hl)
	var yb := City.rise(pos - f * hl)
	var yl := City.rise(pos + sd * 0.8)
	var yr := City.rise(pos - sd * 0.8)
	var ahead := (f * (2.0 * hl) + Vector3(0, yf - yb, 0)).normalized()
	var up := (sd * 1.6 + Vector3(0, yl - yr, 0)).normalized().cross(ahead).normalized()
	if up.y < 0.0:
		up = -up
	var y := (yf + yb) * 0.5
	where = pos + Vector3(0, y, 0)
	global_transform = Transform3D(Basis.looking_at(-ahead, up), pos + Vector3(0, y + City.ROAD_Y, 0))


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


## light: "g", "a" or "r" for this car's road; returns false when it left the city and should be recycled
func tick(dt: float, light: String) -> bool:
	var grip := clampf(Car.grip_k, 0.7, 1.0)
	var target := cruise * sqrt(grip)
	if not turning:
		var j := int(floor((s - City.ORG) / City.PITCH)) + (1 if dir > 0 else 0)
		if dir < 0 and is_equal_approx(fposmod(s - City.ORG, City.PITCH), 0.0):
			j -= 1
		var centre := City.gl(j)
		var s_in := centre - dir * City.RH
		var stop_at := centre - dir * (City.RH + 4.5)
		var to_stop := dir * (stop_at - s) - length * 0.5
		if light != "g" and to_stop > -0.5:
			if light == "r" or to_stop > 6.0:
				var distance := maxf(0.0, to_stop)
				target = minf(target, minf(distance * 1.35, sqrt(6.5 * grip * distance)))
		if dir * (s - s_in) >= 0.0:
			if not _begin_turn(j):
				return false
	# keep a gap to whatever is ahead
	if turning and _next[0] != axis:
		# Peak curvature of a symmetric quadratic corner occurs halfway through.
		var radius := _p0.distance_to(_p1) * 0.7071
		target = minf(target, sqrt(4.2 * grip * maxf(radius, 1.0)))
	var clear := maxf(0.0, gap - 2.5)
	target = minf(target, clear * grip / 1.25)
	var acc := 2.7 * grip if target > speed else 4.5 * grip
	if clear < speed * speed / (9.0 * grip) or turning:
		acc = 8.0
	speed = move_toward(speed, target, acc * dt)
	stuck = stuck + dt if speed < 0.2 and target < 0.2 else 0.0
	var step := speed * dt
	if turning:
		# Integrate distance along the Bezier so the car and its tyres agree.
		var tangent := (_p1 - _p0).lerp(_p2 - _p1, _t)
		var mid := minf(1.0, _t + 0.25 * step / maxf(tangent.length(), 0.01))
		_len = maxf(0.01, 2.0 * (_p1 - _p0).lerp(_p2 - _p1, mid).length())
		_t += step / _len
		if _t >= 1.0:
			turning = false
			axis = _next[0]
			line = _next[1]
			dir = _next[2]
			s = (_p2.x if axis == 0 else _p2.z) + dir * (_t - 1.0) * _len
			_apply(lane_pos(axis, line, dir, s), fwd_of(axis, dir))
		else:
			var u := 1.0 - _t
			var pos := _p0 * u * u + _p1 * 2.0 * u * _t + _p2 * _t * _t
			var tan := ((_p1 - _p0) * u + (_p2 - _p1) * _t).normalized()
			_apply(pos, tan)
	else:
		s += dir * step
		_apply(lane_pos(axis, line, dir, s), fwd_of(axis, dir))
	if asleep:
		return true
	if far_off:
		return true
	for w in _wheels:
		(w as Node3D).rotate_object_local(w.get_meta("axle", Vector3(0, 0, 1)), -step / _wheel_r)
	var lamp := 3.5 if (target < speed - 0.5 or speed < 0.3) else 0.3 + Car.night_k * 1.4
	if absf(lamp - _lamp_was) > 0.02:
		_lamp_was = lamp
		Car.set_brake_lamps(self, lamp)
	return true


## at the entry of crossing j: choose where to go and set up the curve through it
func _begin_turn(j: int) -> bool:
	var opts: Array = []
	if j > 0 and j < City.NB:
		opts.append([axis, line, dir, 0.6])
	# right turn keeps traffic on the right; for axis 0 the right side is +z when going +x
	var right := dir if axis == 0 else -dir
	for turn in [[right, 0.22], [-right, 0.18]]:
		var nd: int = turn[0]
		if line + nd >= 0 and line + nd <= City.NB:
			opts.append([1 - axis, j, nd, turn[1]])
	if opts.is_empty():
		return false
	var total := 0.0
	for o in opts:
		total += o[3]
	var r := randf() * total
	var pick: Array = opts[0]
	for o in opts:
		r -= o[3]
		if r <= 0.0:
			pick = o
			break
	var cross := City.gl(line)
	_p0 = lane_pos(axis, line, dir, City.gl(j) - dir * City.RH)
	_p2 = lane_pos(pick[0], pick[1], pick[2], (City.gl(j) + dir * City.RH) if pick[0] == axis else (cross + pick[2] * City.RH))
	if pick[0] == axis:
		_p1 = (_p0 + _p2) * 0.5
	else:
		var np0 := lane_pos(pick[0], pick[1], pick[2], 0.0)
		_p1 = Vector3(np0.x, 0, _p0.z) if axis == 0 else Vector3(_p0.x, 0, np0.z)
	_next = [pick[0], pick[1], pick[2]]
	_t = 0.0
	turning = true
	return true
