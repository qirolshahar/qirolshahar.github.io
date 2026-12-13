extends Node3D
## The car dealer: an open lot downtown with a glass pavilion and a row of cars for sale. Walk up to one and
## press E to buy it with your money. The car you bought is yours: it waits parked next to you each time
## the game starts (main saves its model and colour with the money).

const STOCK := [
	["volvo_ex30_2024", "Volvo EX30", 6000, 4],
	["nissan_350z_2003", "Nissan 350Z", 9000, 3],
	["tesla_model3_2017", "Tesla Model 3", 12000, 1],
	["nissan_skyline_gtr_1989", "Nissan Skyline GT-R", 15000, 6],
	["mercedes_g_class_2008", "Mercedes G-Class", 20000, 0],
]

var main: Node
var _display: Array = []     ## [Car, stock index, Label3D]
var _note_t := 0.0
var _near := -1              ## index into _display of the car the player stands next to, -1 if none
var _glass: StandardMaterial3D
var _lamp: OmniLight3D       ## one light over the cars at night (no shadows, so it costs little)
var _night := -1.0
var showroom: Array = []     ## [cx, cz, y, front]: Interiors builds the showroom there (main calls it after setup)


func setup(m: Node) -> void:
	main = m
	var lot: Array = m.city.dealer_lot
	if lot.is_empty():
		return
	var x0: float = lot[0]
	var z0: float = lot[1]
	var x1: float = lot[2]
	var z1: float = lot[3]
	var front: int = lot[4]
	var fz := z1 if front > 0 else z0       ## the street side
	var bz := z0 if front > 0 else z1       ## the back
	var cx := (x0 + x1) * 0.5
	var y: float = City.lift(Vector3(cx, City.SIDEWALK_H, (z0 + z1) * 0.5)).y
	showroom = [cx, bz + front * 6.5, y, front]
	_build_sign(cx, fz - front * 1.2, y, front)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.92, 0.8)
	_lamp.omni_range = 24.0
	_lamp.omni_attenuation = 0.8
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(cx, y + 6.0, fz - front * 8.0)
	_lamp.visible = false
	add_child(_lamp)
	var paint_list: Array = Car.PAINTS
	for i in STOCK.size():
		var st: Array = STOCK[i]
		var c := Car.create(st[0], int(st[3]) % paint_list.size())
		if c == null:
			continue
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
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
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
		_display.append([c, i, l])
	if main._test_mode:
		print("SELFTEST dealer cars=", _display.size())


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
	var l := Label3D.new()
	l.text = "AVTOSALON"
	l.font_size = 96
	l.outline_size = 0
	l.modulate = Color(0.85, 0.12, 0.1)
	l.shaded = false
	l.pixel_size = 0.012
	l.position = Vector3(cx, y + h - 1.0, cz + front * (d * 0.5 + 0.32))
	l.rotation.y = 0.0 if front > 0 else PI
	add_child(l)


## a tall sign by the street
func _build_sign(cx: float, z: float, y: float, front: int) -> void:
	var post := StandardMaterial3D.new()
	post.albedo_color = Color(0.2, 0.2, 0.22)
	post.metallic = 0.5
	_box(Vector3(0.35, 6.0, 0.35), Vector3(cx + 13.0, y + 3.0, z), post)
	var board := StandardMaterial3D.new()
	board.albedo_color = Color(0.8, 0.1, 0.08)
	board.emission_enabled = true
	board.emission = Color(0.9, 0.12, 0.08)
	board.emission_energy_multiplier = 0.5
	_box(Vector3(4.2, 1.5, 0.3), Vector3(cx + 13.0, y + 6.4, z), board, false)
	for side in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "AVTOSALON"
		l.font_size = 64
		l.modulate = Color(1, 1, 1)
		l.shaded = false
		l.pixel_size = 0.0075
		l.position = Vector3(cx + 13.0, y + 6.4, z + side * 0.17)
		l.rotation.y = 0.0 if side > 0 else PI
		add_child(l)


func _process(dt: float) -> void:
	_note_t = maxf(_note_t - dt, 0.0)
	if _lamp and absf(Car.night_k - _night) > 0.02:
		_night = Car.night_k
		_lamp.visible = _night > 0.05
		_lamp.light_energy = _night * 7.0
		if _glass:
			_glass.emission_energy_multiplier = _night * 0.12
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
