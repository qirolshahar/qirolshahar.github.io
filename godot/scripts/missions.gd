class_name Missions
extends Node3D
## Simple GTA-style jobs: glowing start markers in the street; walk into one to begin.
##   bank     - rob the bank, then lose the police
##   shop     - hold up the 24/7, then lose the police
##   delivery - take any car and bring it to the garage marker before the clock runs out

signal finished(title: String, reward: int)

var main: Node
var active := ""
var step := 0
var timer := 0.0
var objective := ""
var _starts: Array = []        ## Dictionary: kind, title, pos, node
var _goal: Node3D
var _goal_pos := Vector3.ZERO
var _done_t := {}             ## kind -> seconds until it can be taken again
var _rng := RandomNumberGenerator.new()
var _mat_start: StandardMaterial3D
var _mat_goal: StandardMaterial3D
var _t := 0.0
var _mat_fix: StandardMaterial3D
var _repairs: Array = []
var _fix_t := 0.0             ## seconds until the workshop can be used again

const TITLES := {"bank": "BANK O'G'IRLIGI", "shop": "TUNGI DO'KON", "delivery": "MASHINA YETKAZISH"}
const REWARD := {"bank": 5000, "shop": 1000, "delivery": 1500}


func setup(m: Node) -> void:
	main = m
	_rng.seed = 4242
	_mat_start = _glow_mat(Color(1.0, 0.82, 0.15))
	_mat_goal = _glow_mat(Color(0.2, 0.75, 1.0))
	for pl in main.interiors.places:
		var root: Node3D = pl.root
		var half: Vector3 = pl.half
		# out in front of the door, on the pavement
		var p := root.to_global(Vector3(-3.5, 0.0, half.z + 4.5))
		_add_start(pl.kind, p)
	# the delivery job starts next to the spawn point
	_add_start("delivery", main.city.spawn_point + Vector3(3.0, 0.0, -6.0))
	if main._test_mode:
		print("SELFTEST missions starts=", _starts.size(), " far=", _far_point(main.city.spawn_point).snappedf(0.1))
	# car workshops by the petrol stations: drive in slowly to fix and respray the car
	_mat_fix = _glow_mat(Color(0.3, 1.0, 0.45))
	for rp in main.city.repair_spots:
		var n := _marker(_mat_fix, 2.6)
		n.position = rp
		add_child(n)
		var l := Label3D.new()
		l.text = "TA'MIRLASH"
		l.font_size = 40
		l.outline_size = 10
		l.outline_modulate = Color(0.05, 0.05, 0.06, 0.85)
		l.modulate = Color(0.55, 1.0, 0.6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 3.2, 0)
		l.pixel_size = 0.005
		l.visibility_range_begin = 4.0
		l.visibility_range_end = 120.0
		n.add_child(l)
		_repairs.append(rp)
	if main._test_mode:
		print("SELFTEST repair spots=", _repairs.size())
	_goal = _marker(_mat_goal, 3.0)
	_goal.visible = false
	add_child(_goal)


func _glow_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c.r, c.g, c.b, 0.55)
	m.no_depth_test = false
	return m


## a glowing ring on the ground, a low soft glow above it that fades upward, and a thin beam seen from far away
func _marker(mat: StandardMaterial3D, r: float) -> Node3D:
	var n := Node3D.new()
	var col := CylinderMesh.new()
	col.top_radius = r
	col.bottom_radius = r
	col.height = 1.4
	col.radial_segments = 32
	col.cap_top = false
	col.cap_bottom = false
	var mi := MeshInstance3D.new()
	mi.mesh = col
	mi.material_override = _fade_mat(mat)
	mi.position.y = 0.7
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var ring := TorusMesh.new()
	ring.inner_radius = r - 0.12
	ring.outer_radius = r
	ring.rings = 40
	ring.ring_segments = 6
	var d := MeshInstance3D.new()
	d.mesh = ring
	d.material_override = mat
	d.scale = Vector3(1, 0.25, 1)
	d.position.y = 0.04
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(d)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.06
	beam.bottom_radius = 0.12
	beam.height = 60.0
	beam.radial_segments = 6
	beam.cap_top = false
	beam.cap_bottom = false
	var bm := MeshInstance3D.new()
	bm.mesh = beam
	bm.material_override = _fade_mat(mat)
	bm.position.y = 30.0
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(bm)
	return n


var _fades := {}


## the same glow, fading out towards the top of the mesh
func _fade_mat(base: StandardMaterial3D) -> ShaderMaterial:
	if _fades.has(base):
		return _fades[base]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color;
varying float h;
void vertex() { h = UV.y; }
void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 0.6);
	ALBEDO = col.rgb;
	ALPHA = col.a * h * h * (0.35 + 0.65 * edge);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("col", base.albedo_color)
	_fades[base] = m
	return m


func _add_start(kind: String, p: Vector3) -> void:
	var n := _marker(_mat_start, 1.3)
	n.position = p
	add_child(n)
	var l := Label3D.new()
	l.text = TITLES[kind]
	l.font_size = 40
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.05, 0.06, 0.85)
	l.modulate = Color(1.0, 0.86, 0.42)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 2.3, 0)
	l.pixel_size = 0.004
	l.visibility_range_begin = 3.5
	l.visibility_range_end = 70.0
	n.add_child(l)
	_starts.append({"kind": kind, "pos": p, "node": n})


## a slow car in a workshop marker: fixed and resprayed for a price that grows with the damage; it also throws
## off the police, unless they can see you drive in
func _tick_repair(dt: float, pp: Vector3) -> void:
	_mat_fix.albedo_color.a = 0.45 + 0.15 * sin(_t * 3.0)
	_fix_t = maxf(_fix_t - dt, 0.0)
	var c: Car = main.car
	if c == null or _fix_t > 0.0:
		return
	for rp in _repairs:
		if _flat_d(pp, rp) > 3.0 or c.linear_velocity.length() > 5.0:
			continue
		var wanted: bool = main.police.stars > 0
		if c.damage < 0.02 and not wanted:
			return
		_fix_t = 6.0
		if wanted and main.police._unseen < 2.0:
			main.show_msg("Politsiya sizni ko'rib turibdi: avval ulardan qoching", 3.0)
			return
		var cost := 50 + int(c.damage * 300.0) + (100 if wanted else 0)
		if main.money < cost:
			main.show_msg("Ta'mirlash $%d turadi, pulingiz yetmaydi" % cost, 3.0)
			return
		main.money -= cost
		c.repair()
		c.repaint(Car.PAINTS[_rng.randi() % Car.PAINTS.size()])
		if wanted:
			main.police.reset()
		main.show_msg("Mashina ta'mirlandi va bo'yaldi: -$%d" % cost + ("  ·  politsiya izingizni yo'qotdi" if wanted else ""), 4.0)
		return


func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _player_pos() -> Vector3:
	return main.car.global_position if main.car else main.hero.global_position


func _begin(kind: String) -> void:
	active = kind
	step = 0
	timer = 0.0
	for s in _starts:
		s.node.visible = false
	match kind:
		"bank":
			objective = "Bankka kiring va kassirni qurol bilan qo'rqiting (o'ng sichqoncha)"
		"shop":
			objective = "Do'konga kiring va sotuvchini qurol bilan qo'rqiting"
		"delivery":
			objective = "Istalgan mashinaga o'tiring (F)"
	if main.arsenal.kind == 0 and kind != "delivery":
		main.arsenal.select(1)
	main.show_msg(TITLES[kind] + " — boshlandi", 4.0)


func _set_goal(p: Vector3) -> void:
	_goal_pos = p
	_goal.position = p
	_goal.visible = true


func _end(ok: bool, why := "") -> void:
	var kind := active
	active = ""
	objective = ""
	_goal.visible = false
	for s in _starts:
		s.node.visible = true
	_done_t[kind] = 90.0 if ok else 20.0
	if ok:
		var r: int = REWARD[kind]
		main.money += r
		main.show_msg("MISSIYA BAJARILDI!  +$%d" % r, 6.0)
		finished.emit(TITLES[kind], r)
	else:
		main.show_msg("MISSIYA BARBOD BO'LDI" + (" — " + why if why != "" else ""), 5.0)


## the robbery handler in main tells us about every hold-up
func on_robbed(kind: String) -> void:
	if active == kind and step == 0:
		step = 1
		objective = "Politsiyadan qutuling — yulduzlar o'chsin"


func on_respawn() -> void:
	if active != "":
		_end(false)


## a pavement point next to a bus stop far from where the player is
func _far_point(from: Vector3) -> Vector3:
	var stops: Array = main.city.bus_stops
	if stops.is_empty():
		return from + Vector3(200, 0, 0)
	var best := Vector3.ZERO
	var tries := 0
	while tries < 40:
		tries += 1
		var t: Transform3D = stops[_rng.randi() % stops.size()]
		var p := t.origin + t.basis.z * 3.6      # out on the kerb lane in front of the shelter
		p.y = 0.02
		var d := _flat_d(p, from)
		if d > 260.0 and d < 520.0:
			return p
		best = p
	return best


func tick(dt: float) -> void:
	_t += dt
	var pulse := 0.45 + 0.15 * sin(_t * 3.0)
	_mat_start.albedo_color.a = pulse
	_mat_goal.albedo_color.a = pulse
	for base in _fades:
		(_fades[base] as ShaderMaterial).set_shader_parameter("col", (base as StandardMaterial3D).albedo_color)
	for k in _done_t.keys():
		_done_t[k] -= dt
		if _done_t[k] <= 0.0:
			_done_t.erase(k)
	var pp := _player_pos()
	_tick_repair(dt, pp)
	if active == "":
		if main.car != null:
			return
		for s in _starts:
			if _done_t.has(s.kind):
				s.node.visible = false
				continue
			s.node.visible = true
			if _flat_d(pp, s.pos) < 1.5 and absf(pp.y - s.pos.y) < 2.0:
				_begin(s.kind)
				return
		return
	match active:
		"bank", "shop":
			if step == 1 and main.police.stars == 0:
				_end(true)
		"delivery":
			if step == 0:
				if main.car != null:
					step = 1
					_set_goal(_far_point(pp))
					timer = 40.0 + _flat_d(pp, _goal_pos) / 7.0
					objective = "Mashinani ko'k belgiga olib boring"
			else:
				timer -= dt
				if main.car == null:
					objective = "Mashinaga qayting!"
				else:
					objective = "Mashinani ko'k belgiga olib boring  (%d m)" % int(_flat_d(pp, _goal_pos))
				if timer <= 0.0:
					_end(false, "vaqt tugadi")
				elif main.car != null and _flat_d(pp, _goal_pos) < 3.5 and main.car.linear_velocity.length() < 4.0:
					_end(true)


## where the jobs start, for the map (none while a job runs)
func starts_for_map() -> Array:
	var out: Array = []
	if active != "":
		return out
	for st in _starts:
		if not _done_t.has(st.kind):
			out.append(st.pos)
	return out


func goal_for_map() -> Variant:
	return _goal_pos if _goal and _goal.visible else null


func hud_text() -> String:
	if active == "":
		return ""
	var s: String = TITLES[active] + "\n" + objective
	if active == "delivery" and step == 1:
		s += "\nVaqt: %d s" % int(maxf(timer, 0.0))
	return s
