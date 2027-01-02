extends Node3D
## The car dealer: an open lot downtown with a glass pavilion and a row of cars for sale. Walk up to one and
## press E to buy it with your money. The car you bought is yours: it waits parked next to you each time
## the game starts (main saves its model and colour with the money).

const STOCK := [
	["bmw_x4_2014", "BMW M3 E30", 6000],
	["nissan_350z_2003", "Nissan 350Z", 9000],
	["tesla_model3_2017", "Tesla Model 3", 12000],
	["nissan_skyline_gtr_1989", "Nissan GT-R Liberty Walk", 15000],
	["mercedes_g_class_2008", "Mercedes G-Class", 20000],
]

var main: Node
var _display: Array = []     ## [Car, stock index, Label3D]
var _note_t := 0.0
var _near := -1              ## index into _display of the car the player stands next to, -1 if none
var _glass: StandardMaterial3D
var _lamp: OmniLight3D       ## one light over the cars at night (no shadows, so it costs little)
var _night := -1.0
var showroom := Transform3D()   ## Interiors builds the showroom there (main calls it after setup)
var has_room := false


func setup(m: Node) -> void:
	main = m
	if not m.city.lots.has("dealer"):
		return
	# everything below is measured on the lot itself: 32 m square, the street towards +Z
	global_transform = m.city.lot_xf("dealer")
	var x0 := -15.0
	var fz := 15.0                          ## the street side
	var bz := -15.0                         ## the back
	var cx := 0.0
	var y := 0.0
	var front := 1
	showroom = global_transform * Transform3D(Basis(), Vector3(cx, y, bz + front * 6.5))
	has_room = true
	_build_sign(cx, fz - front * 1.2, y, front)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.92, 0.8)
	_lamp.omni_range = 24.0
	_lamp.omni_attenuation = 0.8
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(cx, y + 6.0, fz - front * 8.0)
	_lamp.visible = false
	add_child(_lamp)
	if not Phone.on():
		for i in STOCK.size():
			_stand(i)
	if main._test_mode:
		print("SELFTEST dealer cars=", _display.size())


## car i of the stock on its place, with its price over it
func _stand(i: int) -> void:
	var x0 := -15.0
	var fz := 15.0
	var bz := -15.0
	var cx := 0.0
	var y := 0.0
	var front := 1
	var st: Array = STOCK[i]
	var c := Car.create(st[0])
	if c == null:
		return
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(c)
	var px := x0 + 3.5 + i * 5.75
	var pz := fz - front * 9.5
	# angled a little toward the street, like a showroom row
	var yaw := (0.0 if front > 0 else PI) + 0.35
	var at := Vector3(px, y + 0.12, pz)
	if i == STOCK.size() - 1:
		# the dearest one stands inside the showroom on its podium, turned toward the glass
		var rb := Basis(Vector3.UP, 0.0 if front > 0 else PI)
		at = Vector3(cx, y, bz + front * 6.5) + rb * Interiors.SHOWROOM_CAR
		yaw = (0.0 if front > 0 else PI) - 0.55
		px = at.x
		pz = at.z
	c.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	c.reset_physics_interpolation()
	c.idle()
	c.freeze = true
	var l := Label3D.new()
	l.text = "%s\n$%d" % [st[1], st[2]]
	l.font_size = 40
	l.outline_size = 10
	l.outline_modulate = Color(0.05, 0.05, 0.06, 0.85)
	l.modulate = Color(1.0, 0.9, 0.5)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.0058
	l.position = Vector3(px, at.y + 2.5, pz)
	l.visibility_range_end = 60.0
	add_child(l)
	if i == STOCK.size() - 1 and BakedRoom.has("showroom"):      # (indoors no sun draws its shadow: a soft one lies under it)
		l.add_child(_shade(Vector3(px, at.y + 0.012, pz) - l.position, yaw))
	_display.append([c, i, l])


## v166, phones: the cars on sale come one by one as the player gets near, and go again: five makes more than the street has
const COME := 90.0
const GO := 150.0
var _sold := {}
var _wait := 0.0

func _stock(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0 or not has_room:
		return
	_wait = 0.4
	var d: float = global_position.distance_to(main.hero.global_position)
	if d > GO:
		for e: Array in _display:
			(e[0] as Node).queue_free()
			(e[2] as Node).queue_free()
		_display.clear()
	elif d < COME:
		for i in STOCK.size():
			if not _sold.has(i) and not _display.any(func(e): return e[1] == i):
				_stand(i)
				return


## the soft shade under a car that stands in a room (goes away with its price tag)
func _shade(at: Vector3, yaw: float) -> MeshInstance3D:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(3.2, 6.0);
	float d = length(max(abs(p) - vec2(0.62, 2.0), 0.0));
	ALBEDO = vec3(0.0);
	ALPHA = 0.78 * pow(1.0 - smoothstep(0.0, 0.92, d), 1.5);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 6.0)
	q.orientation = PlaneMesh.FACE_Y
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	mi.rotation.y = yaw
	return mi


func _box(size: Vector3, pos: Vector3, mat: Material, collide := true) -> void:
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.position = pos
		body.add_child(cs)
		add_child(body)


## a glass showroom at the back of the lot: a white frame, dark glass walls and a flat roof
func _build_pavilion(cx: float, cz: float, y: float, front: int) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.93, 0.92)
	white.roughness = 0.4
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.16, 0.22, 0.27)
	glass.metallic = 0.6
	glass.roughness = 0.08
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.85, 0.6)
	glass.emission_energy_multiplier = 0.0
	_glass = glass
	var w := 22.0
	var d := 9.0
	var h := 5.5
	_box(Vector3(w, h - 0.6, d), Vector3(cx, y + (h - 0.6) * 0.5, cz), glass)
	_box(Vector3(w + 1.2, 0.6, d + 1.2), Vector3(cx, y + h - 0.3, cz), white, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.5, h, 0.5), Vector3(cx + sx * w * 0.5, y + h * 0.5, cz + sz * d * 0.5), white, false)
	# a white band over the glass on the street side
	_box(Vector3(w, 0.9, 0.3), Vector3(cx, y + h - 1.0, cz + front * (d * 0.5 + 0.15)), white, false)
	Interiors.plate(self, "sign_motors", Vector3(cx, y + h - 1.0, cz + front * (d * 0.5 + 0.42)), 6.4, 0.0 if front > 0 else PI, 0.1)


## a tall sign by the street
func _build_sign(cx: float, z: float, y: float, front: int) -> void:
	var post := StandardMaterial3D.new()
	post.albedo_color = Color(0.2, 0.2, 0.22)
	post.metallic = 0.5
	_box(Vector3(0.35, 6.0, 0.35), Vector3(cx + 13.0, y + 3.0, z), post)
	var board := StandardMaterial3D.new()
	board.albedo_color = Color(0.07, 0.075, 0.085)
	board.roughness = 0.4
	_box(Vector3(4.2, 1.0, 0.3), Vector3(cx + 13.0, y + 6.4, z), board, false)
	for side in [1.0, -1.0]:
		Interiors.plate(self, "sign_motors", Vector3(cx + 13.0, y + 6.4, z + side * 0.20), 4.0, 0.0 if side > 0 else PI, 0.04)


func _process(dt: float) -> void:
	_note_t = maxf(_note_t - dt, 0.0)
	if _lamp and absf(Car.night_k - _night) > 0.02:
		_night = Car.night_k
		_lamp.visible = _night > 0.05
		_lamp.light_energy = _night * 7.0
		if _glass:
			_glass.emission_energy_multiplier = _night * 0.12
	if Phone.on():
		_stock(dt)
	_near = -1
	if main.car != null or _display.is_empty():
		return
	var p: Vector3 = main.hero.global_position
	var best := 3.5
	for i in _display.size():
		var c: Car = _display[i][0]
		var d := Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() - 1.5
		if d < best:
			best = d
			_near = i
	if _near >= 0 and _note_t <= 0.0:
		var st: Array = STOCK[_display[_near][1]]
		main.show_msg("E — sotib olish: %s, $%d" % [st[1], st[2]], 3.0)
		_note_t = 3.0


## E on foot: buy the car the player stands next to
func try_buy() -> bool:
	if _near < 0 or _near >= _display.size():
		return false
	var entry: Array = _display[_near]
	var c: Car = entry[0]
	var st: Array = STOCK[entry[1]]
	if main.money < int(st[2]):
		main.show_msg("%s $%d turadi, pulingiz yetmaydi" % [st[1], st[2]], 3.0)
		_note_t = 3.0
		return false
	main.money -= int(st[2])
	(entry[2] as Label3D).queue_free()
	_sold[entry[1]] = true
	_display.remove_at(_near)
	_near = -1
	# it is an ordinary car now: the player can get in, and it is remembered as theirs
	c.freeze = false
	main.cars.append(c)
	main.parked.append(c)
	main.set_owned_car(c.model_id, c.paint_color)
	main.show_msg("Tabriklaymiz! %s endi sizniki. F — mashinaga o'tirish" % st[1], 5.0)
	_note_t = 5.0
	return true
