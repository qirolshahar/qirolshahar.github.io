class_name Missions
extends Node3D
## Simple GTA-style jobs: glowing start markers in the street; walk into one to begin.
##   bank     - rob the bank, then lose the police
##   shop     - hold up the 24/7, then lose the police
##   delivery - take any car and bring it to the garage marker before the clock runs out
## and three that start by driving slowly into their marker:
##   taxi     - pick up a waiting passenger and drive them to their stop; the fare drops for every dent
##   race     - checkpoints along the street grid against the clock
##   escape   - three police stars at once; lose them before the clock runs out

const Chase := preload("res://scripts/chase.gd")

signal finished(title: String, reward: int)

var main: Node
var active := ""
var step := 0
var timer := 0.0
var objective := ""
var _starts: Array = []        ## Dictionary: kind, pos, node, place (optional interior root)
var _active_start: Dictionary = {}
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

const TITLES := {"bank": "BANK O'G'IRLIGI", "shop": "TUNGI DO'KON", "delivery": "MASHINA YETKAZISH",
	"taxi": "TAKSI", "race": "POYGA", "escape": "POLITSIYADAN QOCHISH"}
const REWARD := {"bank": 5000, "shop": 1000, "delivery": 1500, "taxi": 600, "race": 2500, "escape": 3000}
const CAR_KINDS := ["taxi", "race", "escape"]
const RACE_POINTS := 7

var _reward := 0
var _passenger: Npc
var _left_npcs: Array = []     ## [Npc, seconds left] passengers who got out, standing a moment before they go
var _fare := 0
var _dmg0 := 0.0
var _out_t := 0.0             ## seconds out of the car during a driving job
var _route: Array = []        ## race checkpoints
var _cp := 0
var _time0 := 0.0


func setup(m: Node) -> void:
	main = m
	_rng.seed = 4242
	_mat_start = _glow_mat(Color(1.0, 0.82, 0.15))
	_mat_goal = _glow_mat(Color(0.2, 0.75, 1.0))
	for pl in main.interiors.places:
		if not TITLES.has(pl.kind):
			continue     # cafes and restaurants have no job (a meal, not a hold-up)
		var root: Node3D = pl.root
		var half: Vector3 = pl.half
		# out in front of the door, on the pavement
		var p := root.to_global(Vector3(-3.5, 0.0, half.z + (2.0 if pl.kind == "shop" else 4.0)))
		p.y = maxf(City.walk_y(p.x, p.z), minf(root.global_position.y, City.walk_y(p.x, p.z) + 0.6)) + 0.03
		_add_start(pl.kind, p, root)
	# the delivery job starts next to the spawn point
	var by: Vector3 = main.city.spawn_point
	for k in 48:
		var p := by + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * (6.0 + 2.0 * floorf(k / 16.0))
		if City.kind_at(p.x, p.z) == 2 and City.kind_at(p.x + 1.0, p.z + 1.0) == 2 and City.kind_at(p.x - 1.0, p.z - 1.0) == 2:
			by = Vector3(p.x, City.walk_y(p.x, p.z), p.z)
			break
	_add_start("delivery", by)
	# the driving jobs: on the streets near the start, by the kerb
	var spots := _by_kerb(main.city.spawn_point, 3)
	for k in spots.size():
		_add_start(CAR_KINDS[k], spots[k])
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
	mi.visibility_range_end = 130.0            # from further off its beam shows the place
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
	d.visibility_range_end = 130.0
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


func _add_start(kind: String, p: Vector3, place: Node3D = null) -> void:
	var by_car: bool = kind in CAR_KINDS
	var n := _marker(_mat_start, 2.6 if by_car else 1.3)
	n.position = p
	add_child(n)
	var l := Label3D.new()
	l.text = TITLES[kind] + ("\n(mashinada kiring)" if by_car else "")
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
	_starts.append({"kind": kind, "pos": p, "node": n, "place": place})
	n.visible = _start_available(kind)


## a slow car in a workshop marker: fixed and resprayed for a price that grows with the damage; it also throws
## off the police, unless they can see you drive in
const ENGINE_PRICE := [2000, 4000, 7000]
var _at_shop := 0.0          ## seconds the player still counts as stopped at a workshop marker
var _shop_note_t := 0.0


## E at a workshop, in a car that needs no repair: the next engine upgrade, if the money is there
func buy_engine() -> void:
	if _at_shop <= 0.0:
		return
	var lv: int = main.engine_level
	if lv >= ENGINE_PRICE.size():
		main.show_msg("Motor eng kuchli darajada (3/3)", 3.0)
		return
	if main.money < ENGINE_PRICE[lv]:
		main.show_msg("Kuchaytirish $%d turadi, pulingiz yetmaydi" % ENGINE_PRICE[lv], 3.0)
		return
	main.money -= ENGINE_PRICE[lv]
	main.engine_level = lv + 1
	main.show_msg("Motor kuchaytirildi: %d/3 daraja, -$%d. Har qanday mashinangiz tezroq yuradi" % [lv + 1, ENGINE_PRICE[lv]], 4.0)
	_shop_note_t = 4.0


func _tick_repair(dt: float, pp: Vector3) -> void:
	_mat_fix.albedo_color.a = 0.45 + 0.15 * sin(_t * 3.0)
	_fix_t = maxf(_fix_t - dt, 0.0)
	_at_shop = maxf(_at_shop - dt, 0.0)
	_shop_note_t = maxf(_shop_note_t - dt, 0.0)
	var c: Car = main.car
	if c == null or _fix_t > 0.0:
		return
	for rp in _repairs:
		if _flat_d(pp, rp) > 3.0 or c.linear_velocity.length() > 5.0:
			continue
		var wanted: bool = main.police.stars > 0
		var flat := Chase.is_spiked(c)
		if c.damage < 0.02 and not wanted and not flat:
			_at_shop = 0.5
			if main.engine_level < ENGINE_PRICE.size() and _shop_note_t <= 0.0:
				_shop_note_t = 4.0
				main.show_msg("E — motorni kuchaytirish (%d-daraja): $%d" % [main.engine_level + 1, ENGINE_PRICE[main.engine_level]], 4.0)
			return
		_fix_t = 6.0
		if wanted and main.police._unseen < 2.0:
			main.show_msg("Politsiya sizni ko'rib turibdi: avval ulardan qoching", 3.0)
			return
		var cost := 50 + int(c.damage * 300.0) + (100 if wanted else 0) + (80 if flat else 0)
		if main.money < cost:
			main.show_msg("Ta'mirlash $%d turadi, pulingiz yetmaydi" % cost, 3.0)
			return
		main.money -= cost
		c.repair()
		Chase.unspike(c)
		var painted := c.paintable()
		if painted:
			c.repaint(Car.PAINTS[_rng.randi() % Car.PAINTS.size()])
		if wanted:
			main.police.reset()
		main.show_msg("Mashina ta'mirlandi" + (", yangi shinalar qo'yildi" if flat else "") + (" va bo'yaldi" if painted else "") + ": -$%d" % cost + ("  ·  politsiya izingizni yo'qotdi" if wanted else ""), 4.0)
		return


func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _player_pos() -> Vector3:
	return main.car.global_position if main.car else main.hero.global_position


## A single availability rule drives world markers, map pins and activation.
## Never show a start again during its cooldown, even for the completion frame.
func _start_available(kind: String) -> bool:
	return active == "" and TITLES.has(kind) and not _done_t.has(kind)


func _sync_start_markers() -> void:
	for s in _starts:
		s.node.visible = _start_available(s.kind)


func _begin(kind: String, source: Dictionary = {}) -> void:
	if not _start_available(kind):
		return
	# Preserve the precise start selected by the player, rather than showing
	# a second bank/shop marker at a different location of the same kind.
	_active_start = source
	if _active_start.is_empty():
		var nearest := INF
		var pp := _player_pos()
		for s in _starts:
			if s.kind == kind and _flat_d(pp, s.pos) < nearest:
				nearest = _flat_d(pp, s.pos)
				_active_start = s
	active = kind
	step = 0
	timer = 0.0
	_goal.hide()
	_goal.scale = Vector3.ONE
	_sync_start_markers()
	match kind:
		"bank":
			objective = "Bankka kiring va kassirni qurol bilan qo'rqiting (o'ng sichqoncha)"
			_mark_active_entrance()
		"shop":
			objective = "Do'konga kiring va sotuvchini qurol bilan qo'rqiting"
			_mark_active_entrance()
		"delivery":
			objective = "Istalgan mashinaga o'tiring (F)"
		"taxi":
			_begin_taxi()
		"race":
			_begin_race()
		"escape":
			main.police.cool_down = 0.0
			main.police.crime(3)
			timer = 150.0
			objective = "Politsiyadan qoching: yulduzlar o'chsin"
	_reward = REWARD[kind]
	_out_t = 0.0
	_time0 = timer
	if main.arsenal.kind == 0 and kind in ["bank", "shop"]:
		main.arsenal.select(1)
	main.show_msg(TITLES[kind] + " — boshlandi", 4.0)


## a passenger waits at a bus stop a few blocks away
func _begin_taxi() -> void:
	var pp := _player_pos()
	var stop := _stop_near(pp, 110.0, 300.0)
	var t: Transform3D = stop[1]
	_set_goal(stop[0])
	var people: Array = main.interiors._people
	if not people.is_empty():
		_passenger = Npc.new()
		add_child(_passenger)
		var wait := t.origin + t.basis.z * 1.3
		_passenger.global_position = Vector3(wait.x, City.walk_y(wait.x, wait.z), wait.z)
		_passenger.setup(people[_rng.randi() % people.size()], atan2(t.basis.z.x, t.basis.z.z))
	objective = "Yo'lovchini bekatdan oling"


## a round through the town by its real streets: to three places some way off and on, a checkpoint every 170 metres
func _begin_race() -> void:
	var pp := _player_pos()
	var net := City.roads
	_route.clear()
	var from := pp
	var head: Vector3 = main.car.global_transform.basis.z if main.car else Vector3.ZERO
	var line := PackedVector3Array()
	var total := 0.0
	for leg in 24:
		if total > 170.0 * RACE_POINTS:
			break
		var a := _rng.randf() * TAU
		var to := from + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(300.0, 520.0)
		var on := net.nearest_edge(to, 80.0)
		if not City.inside(to.x, to.z, 120.0) or on.is_empty() or net.edges[on[0]].rank < 2 or net.edges[on[0]].dead:
			continue
		var way := net.route(from, to, head)
		if way.size() < 2:
			continue
		for p in net.line(way, 10.0):
			if not line.is_empty():
				total += line[line.size() - 1].distance_to(p)
			line.append(p)
		from = line[line.size() - 1]
		head = line[line.size() - 1] - line[line.size() - 2]
	var gone := 0.0
	var next := 110.0
	for k in range(1, line.size()):
		gone += line[k].distance_to(line[k - 1])
		if gone >= next and _route.size() < RACE_POINTS and _flat_d(line[k], pp) > 40.0:
			next = gone + 170.0
			_route.append(City.lift(line[k] + Vector3(0, 0.02, 0)))
	if _route.is_empty():
		_route.append(_far_point(pp))
	_cp = 0
	_set_goal(_route[0])
	_goal.scale = Vector3(2.6, 1.0, 2.6)
	timer = 25.0 + (110.0 + 170.0 * (_route.size() - 1)) / 10.5
	objective = "Nazorat nuqtalaridan o'ting: 1/%d" % _route.size()


## places by the kerb of the streets round a point, not at a crossing and not next to each other
func _by_kerb(at: Vector3, n: int) -> Array:
	var net := City.roads
	var found: Array = []
	for i: int in net.edges_near(at, 170.0):
		var e := net.edges[i]
		if e.yard or e.dead or e.rank < 2 or e.length < 50.0:
			continue
		var s := 20.0
		while s < e.length - 20.0:
			var p := net.at3(i, s, e.lanes[e.lanes.size() - 1])
			found.append([_flat_d(p, at), p])
			s += 12.0
	found.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for f: Array in found:
		var ok: bool = f[0] > 30.0
		for o: Vector3 in out:
			ok = ok and _flat_d(o, f[1]) > 45.0
		if ok:
			out.append(City.lift(f[1] + Vector3(0, 0.02, 0)))
			if out.size() == n:
				break
	return out


## how far it is to drive from one place to another
func _drive_d(a: Vector3, b: Vector3) -> float:
	var way := City.roads.route(a, b)
	var d := 0.0
	for i in way:
		d += City.roads.edges[i].length + 8.0
	return maxf(d, _flat_d(a, b))


## For indoor jobs the entrance, not a second yellow start, is the active
## objective until the indoor objective changes to an escape/heist stage.
func _mark_active_entrance() -> void:
	if _active_start.is_empty():
		return
	_set_goal(_active_start.pos)
	_goal.scale = Vector3(0.45, 1.0, 0.45)


func _set_goal(p: Vector3) -> void:
	_goal_pos = p
	_goal.position = p
	_goal.visible = true


func _end(ok: bool, why := "") -> void:
	if active == "":
		return
	var kind := active
	active = ""
	_active_start = {}
	objective = ""
	_goal.visible = false
	_goal.scale = Vector3.ONE
	if _passenger:
		_passenger.queue_free()
		_passenger = null
	_route.clear()
	_done_t[kind] = (15.0 if kind == "taxi" else 90.0) if ok else 20.0
	_sync_start_markers()
	if ok:
		var r: int = _reward
		main.money += r
		main.show_msg("MISSIYA BAJARILDI!  +$%d" % r, 6.0)
		finished.emit(TITLES[kind], r)
	else:
		main.show_msg("MISSIYA BARBOD BO'LDI" + (" — " + why if why != "" else ""), 5.0)


## the robbery handler in main tells us about every hold-up
func on_robbed(kind: String) -> void:
	if active == kind and step == 0:
		step = 1
		_goal.hide()
		_goal.scale = Vector3.ONE
		if kind == "bank":
			objective = "Seyfni burg'ulang (kassa ortidagi eshik, E) yoki qochib qutuling"
		else:
			objective = "Politsiyadan qutuling — yulduzlar o'chsin"


## the bank vault reports each stage: drill, open, loot, safe
func on_heist(what: String) -> void:
	if active != "bank":
		return
	if what in ["drill", "lock", "open", "loot", "safe"]:
		_goal.hide()
		_goal.scale = Vector3.ONE
	match what:
		"drill":
			step = 2
			objective = "Burg'u ishlayapti — yonida turing, qizib ketsa E bilan sovuting"
		"lock":
			objective = "Seyf shifrini toping: E, keyin A/D bilan diskni aylantiring"
		"open":
			step = 3
			objective = "Seyf ochildi — ichkariga kiring va pulni oling (E)"
		"loot":
			step = 4
			_reward = REWARD.bank * 2
			objective = "Sumka bilan politsiyadan qutuling — yulduzlar o'chsin"
		"safe":
			if step == 4:
				_end(true)


func on_respawn() -> void:
	if active != "":
		_end(false)


## a pavement point next to a bus stop far from where the player is
func _far_point(from: Vector3) -> Vector3:
	return _stop_near(from, 260.0, 520.0)[0]


## [the kerb lane in front of a bus shelter, the shelter's transform] at a distance between dmin and dmax
func _stop_near(from: Vector3, dmin: float, dmax: float) -> Array:
	var stops: Array = main.city.bus_stops
	if stops.is_empty():
		return [from + Vector3(200, 0, 0), Transform3D(Basis(), from + Vector3(200, 0, 0))]
	var best := []
	var tries := 0
	while tries < 60:
		tries += 1
		var t: Transform3D = stops[_rng.randi() % stops.size()]
		# out on the kerb lane in front of the shelter
		var on := City.roads.nearest_edge(t.origin, 30.0)
		if on.is_empty():
			continue
		var e := City.roads.edges[on[0]]
		var p := City.lift(City.roads.at3(int(on[0]), float(on[1]), e.lanes[e.lanes.size() - 1]) + Vector3(0, 0.02, 0))
		var d := _flat_d(p, from)
		if d > dmin and d < dmax:
			return [p, t]
		best = [p, t]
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
	_sync_start_markers()
	var pp := _player_pos()
	_tick_repair(dt, pp)
	if _passenger:
		_passenger.tick(dt)
	for k in range(_left_npcs.size() - 1, -1, -1):
		var e: Array = _left_npcs[k]
		(e[0] as Npc).tick(dt)
		e[1] -= dt
		if e[1] <= 0.0:
			(e[0] as Npc).queue_free()
			_left_npcs.remove_at(k)
	if active == "":
		var c: Car = main.car
		for s in _starts:
			if not _start_available(s.kind):
				continue
			if (s.kind in CAR_KINDS) != (c != null):
				continue
			if c == null:
				if _flat_d(pp, s.pos) < 1.5 and absf(pp.y - s.pos.y) < 2.0:
					_begin(s.kind, s)
					return
			elif _flat_d(pp, s.pos) < 4.0 and c.linear_velocity.length() < 9.0:
				_begin(s.kind, s)
				return
		return
	if active in CAR_KINDS and active != "escape":
		_out_t = _out_t + dt if main.car == null else 0.0
		if _out_t > 25.0:
			_end(false, "mashinani tashlab ketdingiz")
			return
	match active:
		"taxi":
			_tick_taxi(dt, pp)
		"race":
			_tick_race(dt, pp)
		"escape":
			timer -= dt
			objective = "Politsiyadan qoching: yulduzlar o'chsin"
			if main.police.stars == 0:
				_reward = REWARD.escape + int(maxf(timer, 0.0)) * 10
				_end(true)
			elif timer <= 0.0:
				_end(false, "vaqt tugadi")
		"bank", "shop":
			if step == 1 and main.police.stars == 0:
				_end(true)
			elif active == "bank" and step in [2, 3] and main.police.stars == 0 \
					and main.interiors._heist_state() == 0:
				_end(false, "seyf yopilib qoldi")
		"delivery":
			if step == 0:
				if main.car != null:
					step = 1
					_set_goal(_far_point(pp))
					timer = 40.0 + _drive_d(pp, _goal_pos) / 8.0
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


func _tick_taxi(dt: float, pp: Vector3) -> void:
	var c: Car = main.car
	var here := c != null and _flat_d(pp, _goal_pos) < 5.0 and c.linear_velocity.length() < 3.0
	if step == 0:
		if c == null:
			objective = "Mashinaga qayting!"
			return
		objective = "Yo'lovchini bekatdan oling  (%d m)" % int(_flat_d(pp, _goal_pos))
		if _passenger:
			# the passenger turns to watch the car come
			var to := pp - _passenger.global_position
			if to.length() < 40.0:
				_passenger.post_yaw = atan2(to.x, to.z)
		if here:
			if _passenger:
				_passenger.queue_free()
				_passenger = null
			step = 1
			_dmg0 = c.damage
			var dest: Array = _stop_near(pp, 220.0, 480.0)
			_set_goal(dest[0])
			var d := _flat_d(pp, _goal_pos)
			timer = 25.0 + _drive_d(pp, _goal_pos) / 8.5
			_time0 = timer
			_fare = 300 + int(d * 2.0)
			main.show_msg("Yo'lovchi o'tirdi. Manzilga eltib qo'ying", 3.0)
		return
	timer -= dt
	objective = "Yo'lovchini manzilga eltib qo'ying  (%d m)" % int(_flat_d(pp, _goal_pos)) if c else "Mashinaga qayting!"
	if timer <= 0.0:
		_end(false, "yo'lovchi kechikkani uchun tushib qoldi")
		return
	if here:
		var dent := clampf((c.damage - _dmg0) * 2.0, 0.0, 0.8)
		var tip := 0.3 if timer > _time0 * 0.4 else 0.0
		_reward = int(_fare * (1.0 + tip - dent))
		var people: Array = main.interiors._people
		if not people.is_empty():
			var n := Npc.new()
			add_child(n)
			n.global_position = c.door_point() + Vector3(0, 0.1, 0)
			n.setup(people[_rng.randi() % people.size()], c.rotation.y + PI / 2.0)
			_left_npcs.append([n, 6.0])
		_end(true)
		if tip > 0.0:
			main.show_msg("Yo'lovchi xursand, choychaqa qoldirdi!  +$%d" % _reward, 5.0)
		elif dent > 0.05:
			main.show_msg("Mashina urilgani uchun haq kamaydi:  +$%d" % _reward, 5.0)


func _tick_race(dt: float, pp: Vector3) -> void:
	timer -= dt
	if timer <= 0.0:
		_end(false, "vaqt tugadi")
		return
	objective = "Nazorat nuqtasi %d/%d  (%d m)" % [_cp + 1, _route.size(), int(_flat_d(pp, _goal_pos))]
	if main.car == null:
		objective = "Mashinaga qayting!"
		return
	if _flat_d(pp, _goal_pos) < 9.0:
		_cp += 1
		if _cp >= _route.size():
			_reward = REWARD.race + (700 if timer > _time0 * 0.25 else 0)
			_end(true)
			return
		_set_goal(_route[_cp])
		main.show_msg("Nazorat nuqtasi %d/%d" % [_cp, _route.size()], 1.5)


## where the jobs start, for the map (none while a job runs)
func starts_for_map() -> Array:
	var out: Array = []
	for st in _starts:
		if _start_available(st.kind):
			out.append(st.pos)
	return out


## Bank/shop entrance icons used to remain on the minimap even when the
## competing job starts were hidden. These are also destinations, so filter
## only mission-related places and leave everyday city services untouched.
func place_for_map(kind: String, place: Node3D) -> bool:
	if not TITLES.has(kind):
		return true
	if active == "":
		return _start_available(kind)
	if active != kind or _active_start.is_empty() or _active_start.get("place") != place:
		return false
	# No duplicate location icon over a blue active objective. Once the shop
	# or vault loot is taken and only the escape remains, there is no fixed
	# destination; the mission text and police display provide its progress.
	if goal_for_map() != null or kind == "shop" or step == 4:
		return false
	return true


func goal_for_map() -> Variant:
	return _goal_pos if active != "" and is_instance_valid(_goal) and _goal.visible else null


func hud_text() -> String:
	if active == "":
		return ""
	var s: String = TITLES[active] + "\n" + objective
	if (active == "delivery" and step == 1) or (active == "taxi" and step == 1) or active in ["race", "escape"]:
		s += "\nVaqt: %d s" % int(maxf(timer, 0.0))
	if active == "taxi" and step == 1:
		s += "   ·   Haq: $%d" % _fare
	return s
