class_name Tyres
extends Node3D
## What the tyres of the player's car leave behind: smoke when they slide or spin (dust beside the road), and the black
## lines on the asphalt. The same for the whole world, the town, the roads out of it and the mountain.

const MARKS := 1400
const STEP := 0.3                                ## metres between two pieces of a line

var main: Node
var puffs := 84
var made := 0                                    ## puffs and pieces of line so far (for the tests)
var drawn := 0
var _smoke: MultiMesh
var _live: Array = []
var _next := 0
var _due := 0.0
var _busy := false
var _marks: MultiMesh
var _at := 0
var _was := {}                                   ## wheel -> where its line has got to


func setup(m: Node, light: bool) -> void:
	main = m
	name = "Tyres"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if light:
		puffs = 44
	var far := AABB(Vector3(-9000, -400, -12000), Vector3(20000, 1200, 24000))
	_smoke = MultiMesh.new()
	_smoke.transform_format = MultiMesh.TRANSFORM_3D
	_smoke.use_colors = true
	_smoke.use_custom_data = true
	_smoke.mesh = QuadMesh.new()
	_smoke.instance_count = puffs
	for i in puffs:
		_live.append({"t": 99.0, "life": 1.0, "p": Vector3.ZERO, "v": Vector3.ZERO, "r": 1.0, "s": 0.0, "a": 0.0, "e": 0.0})
		_smoke.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
		_smoke.set_instance_color(i, Color(0, 0, 0, 0))
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/hill_dust.gdshader")
	sm.set_shader_parameter("puff", load("res://models/shirin/dust.webp"))
	main.city.adopt(sm)
	_add(_smoke, sm, far, 5.0)
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	_marks.mesh = q
	_marks.instance_count = MARKS if not light else 500
	_marks.visible_instance_count = 0
	var mm := ShaderMaterial.new()
	mm.shader = load("res://shaders/tyre_mark.gdshader")
	_add(_marks, mm, far, -3.0)


func _add(mm: MultiMesh, mat: Material, far: AABB, order: float) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.custom_aabb = far
	mi.sorting_offset = order
	add_child(mi)


## how much of what is under the car is earth (1) rather than asphalt (0)
func _earth() -> float:
	var h = main.hills
	if h == null or h.here == null:
		return 0.0
	return smoothstep(-0.3, 0.7, absf(h.here.off) - h.here.way.wide(h.here.s) - 1.0) if h.here.d < 90.0 else 0.6


func _physics_process(dt: float) -> void:
	if main == null or get_tree().paused:
		return
	var c: Car = main.car
	if c == null or not is_instance_valid(c) or c.ground_contact_ratio < 0.2:
		_was.clear()
		return
	var v := c.linear_velocity
	var speed := v.length()
	var earth := _earth()
	# the wheels spinning on the spot, all four sliding, or the rear ones held by the handbrake
	var slide := smoothstep(0.30, 0.85, c.tyre_slip()) * smoothstep(2.5, 8.0, speed)
	if c.handbraking and speed > 5.0:
		slide = maxf(slide, 0.55)
	if c.pulling_off and speed < 9.0:
		slide = maxf(slide, 0.5)
	var rate := slide * (1.0 - earth * 0.4) + earth * smoothstep(5.0, 18.0, speed) * 0.6
	_due += rate * dt * puffs * 0.62
	while _due >= 1.0:
		_due -= 1.0
		_puff(c, v, rate, earth)
	if slide > 0.12 and earth < 0.5:
		for w in c._wheels:
			if w.is_in_contact() and (not w.use_as_steering or c.braking > 0.5 or slide > 0.75):
				_line(w, c, slide)
			else:
				_was.erase(w)
	elif not _was.is_empty():
		_was.clear()


func _puff(c: Car, v: Vector3, rate: float, earth: float) -> void:
	var d: Dictionary = _live[_next]
	_next = (_next + 1) % puffs
	made += 1
	var sd := 1.0 if randf() < 0.5 else -1.0
	d.p = c.global_transform * Vector3(sd * (c.half_width - 0.15), c.floor_y + 0.15, -c.wheelbase * 0.5 - 0.2)
	d.v = v * randf_range(0.14, 0.36) + Vector3(randf_range(-0.8, 0.8), randf_range(0.5, 1.5), randf_range(-0.8, 0.8))
	d.t = 0.0
	d.life = randf_range(1.2, 2.2)
	d.r = randf() * TAU
	d.s = randf_range(0.5, 0.8)
	d.a = clampf(rate, 0.3, 1.0) * lerpf(randf_range(0.40, 0.62), randf_range(0.34, 0.5), earth)
	d.e = earth


func _line(w: VehicleWheel3D, c: Car, k: float) -> void:
	var n := w.get_contact_normal()
	var p := w.global_position + c.global_basis.y * 0.0
	# the foot of the wheel on the ground
	p = (w.get_child(0) as Node3D).global_position - n * (w.wheel_radius - 0.02)
	if not _was.has(w):
		_was[w] = p
		return
	var from: Vector3 = _was[w]
	var go := p - from
	var far := go.length()
	if far < STEP:
		return
	_was[w] = p
	if far > 3.0:
		return
	var z := go / far
	var x := n.cross(z).normalized()
	_marks.set_instance_transform(_at, Transform3D(Basis(x * 0.21, z.cross(x).normalized(), z * (far + 0.05)), (from + p) * 0.5))
	_marks.set_instance_color(_at, Color(1, 1, 1, 0.62 * k))
	_at = (_at + 1) % _marks.instance_count
	drawn += 1
	_marks.visible_instance_count = mini(drawn, _marks.instance_count)


func _process(dt: float) -> void:
	if _smoke == null or (not _busy and _due == 0.0 and made == 0):
		return
	_busy = false
	for i in puffs:
		var d: Dictionary = _live[i]
		if d.t >= d.life:
			if d.t < 90.0:
				d.t = 99.0
				_smoke.set_instance_color(i, Color(0, 0, 0, 0))
				_smoke.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))
			continue
		_busy = true
		d.t += dt
		var u: float = d.t / d.life
		d.v = d.v.lerp(Vector3(0.5, 0.3, 0.2), 1.0 - exp(-1.9 * dt))
		d.p += d.v * dt
		var size: float = d.s + 3.2 * (1.0 - exp(-u * 2.2))
		_smoke.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), d.p + Vector3.UP * size * 0.36))
		_smoke.set_instance_color(i, Color(d.e, 1, 1, d.a * smoothstep(0.0, 0.08, u) * pow(1.0 - u, 1.3)))
		_smoke.set_instance_custom_data(i, Color(d.r, 1.0, float(i % 4), u))
