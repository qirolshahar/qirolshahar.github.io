extends Node3D
## The house of the lift game "BEBIP" beside the crash test centre: whoever walks through its steel doors plays the game
## (bebip/Bebip.tscn, the owner's own) and comes out of the same doors again. The house is made by tools/bebip_house.py,
## its light by Blender (shaders/sam_bebip.gdshader). Front along +Z, 0,0,0 in the middle of the front.
const DIR := "res://models/bebip/"
const GAME := "res://bebip/Bebip.tscn"
const AT := Vector3(26.0, 0.0, 7.2)           ## in the metres of the crash test gate
const DOOR := -3.6                            ## the middle of the doors
const HALF := 1.05
const LOW := 4.25                             ## where the lift in the glass shaft stops
const HIGH := 10.55
const RISE := 9.0                             ## seconds from one to the other
const WAIT := 4.0

var main: Node3D
var open := 0.0                               ## the doors: 0 shut, 1 open
var _want := false
var _leaf: Array[MeshInstance3D] = []
var _cab: Node3D
var _storey: MeshInstance3D
var _arrow: MeshInstance3D
var _shown := -1
var _t := 0.0
var _scene: PackedScene
var _asked := false
var _told := false
var _out := true                              ## nobody in the doorway since the last visit
var _snd: AudioStreamPlayer3D
var game: Control
var _holder: CanvasLayer


func setup(m: Node3D) -> void:
	main = m
	name = "Bebip"
	transform = Transform3D(Basis(), AT)
	var city: City = main.city
	var kit: Node = (load(DIR + "house.glb") as PackedScene).instantiate()
	var got := {}
	for mi: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		got[String(mi.name)] = mi.mesh
	kit.free()
	var args := {"brick": load(DIR + "brick.webp"), "brick_n": load(DIR + "brick_n.webp"), "granite": load(DIR + "granite.webp"), "granite_n": load(DIR + "granite_n.webp"),
		"light_map": load(DIR + "light.webp"), "red_map": load(DIR + "light_red.webp"), "poster": load(DIR + "poster.webp"), "noise": City._tex("noise"), "ring": City._tex("ring"), "riders": load(DIR + "riders.webp")}
	var mats: Array[ShaderMaterial] = []
	for k in 4:
		args.kind = k
		mats.append(city._mat("bebip", args))
	_part(self, got.house, mats[0])
	for s in ["leafL", "leafR"]:
		_leaf.append(_part(self, got[s], mats[1]))
	_cab = Node3D.new()
	add_child(_cab)
	_part(_cab, got.cab, mats[2])
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2(1.02, 1.02)
		var at := [Vector3(-0.42, 1.42, -1.35), Vector3(0.45, 1.36, -0.95)]
		var arr := q.get_mesh_arrays()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			uv[i].x = (uv[i].x + k) * 0.5
		arr[Mesh.ARRAY_TEX_UV] = uv
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var who := _part(_cab, am, mats[3])
		who.position = at[k]
	_cab.position = Vector3(DOOR, LOW, 0.0)
	_part(self, got.glass, city._mat("bebip_glass", {"noise": City._tex("noise"), "ring": City._tex("ring")})).sorting_offset = 1.0
	var shade: ShaderMaterial = city.mats.shade
	var ground: ShaderMaterial = city._mat("bebip_ground", {"marks": load(DIR + "ground.png")})
	for u: Dictionary in shade.shader.get_shader_uniform_list():
		if u.name != "bones" and not city._told.has(u.name) and shade.get_shader_parameter(u.name) != null:
			ground.set_shader_parameter(u.name, shade.get_shader_parameter(u.name))
	ground.render_priority = 2
	var flat := PlaneMesh.new()                 # 38 m across, from 26 m behind the front to 6 m before it (bebip_light.py)
	flat.size = Vector2(38.0, 32.0)
	_part(self, flat, ground).position = Vector3(3.0, 0.03, -10.0)
	_solid()
	_board()
	_snd = AudioStreamPlayer3D.new()
	_snd.unit_size = 5.0
	_snd.max_distance = 45.0
	_snd.position = Vector3(DOOR, 1.5, 0.4)
	add_child(_snd)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_pose()


func _part(to: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = 900.0
	to.add_child(mi)
	return mi


func _solid() -> void:
	var body := StaticBody3D.new()
	# from, to (x, height, towards the street)
	for b: Array in [[Vector3(-7, -0.3, -6.6), Vector3(-5.4, 4.7, 0)], [Vector3(-5.5, -0.3, -6.6), Vector3(DOOR - HALF, 13.6, 0.55)], [Vector3(DOOR + HALF, -0.3, -6.6), Vector3(-1.7, 13.6, 0.55)],
			[Vector3(-1.8, -0.3, -6.6), Vector3(7, 9.9, 0.15)], [Vector3(-4.8, -0.3, -6.6), Vector3(-2.4, 13.6, -2.05)], [Vector3(-4.8, 2.5, -2.1), Vector3(-2.4, 13.6, 0.55)],
			[Vector3(-7.3, -0.5, -6.6), Vector3(7.3, 0.05, 2.05)], [Vector3(-5.31, 0, 1.77), Vector3(-5.13, 0.95, 1.95)], [Vector3(-2.07, 0, 1.77), Vector3(-1.89, 0.95, 1.95)]]:
		var s := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = (b[1] as Vector3) - (b[0] as Vector3)
		s.shape = box
		s.position = ((b[1] as Vector3) + (b[0] as Vector3)) * 0.5
		body.add_child(s)
	add_child(body)


## the floor the lift stands at, in red over the doors
func _board() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.24, 0.13)
	m.disable_fog = true
	var t := TextMesh.new()
	t.font = preload("res://fonts/Montserrat-ExtraBold.ttf")
	t.font_size = 44
	t.pixel_size = 0.0105
	t.depth = 0.012
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_storey = _part(self, t, m)
	_storey.position = Vector3(DOOR + 0.13, 3.045, 0.462)
	var p := PrismMesh.new()
	p.size = Vector3(0.30, 0.25, 0.012)
	_arrow = _part(self, p, m)
	_arrow.position = Vector3(DOOR + 0.42, 3.045, 0.462)
	for q in [_storey, _arrow]:
		q.visibility_range_end = 160.0


func _pose() -> void:
	var k := open * open * (3.0 - 2.0 * open) * (HALF - 0.05)
	_leaf[0].position = Vector3(DOOR - k, 0, 0.02)
	_leaf[1].position = Vector3(DOOR + k, 0, 0.02)


func _walker() -> Vector3:
	return to_local(main.hero.global_position)


func _process(dt: float) -> void:
	if main == null or main._boot_building:
		return
	var eye := get_viewport().get_camera_3d()
	var far := 1e9 if eye == null else global_position.distance_to(eye.global_position)
	if far > 420.0:
		if far > 700.0 and _scene:
			_scene = null
		return
	_ride(dt)
	var on_foot: bool = not is_instance_valid(main.car) and main.hero.visible and not main.arrested
	var p := _walker()
	var off := Vector2(p.x - DOOR, maxf(p.z - 0.5, 0.0)).length()
	if off < 45.0 and not _asked:
		_asked = true
		ResourceLoader.load_threaded_request(GAME)
	if off < 24.0 and not _told and not main._warming:
		_told = true
		main.show_msg("BEBIP: qoʻrqinchli lift oʻyini. Poʻlat eshikdan liftga kiring" if on_foot else "BEBIP: qoʻrqinchli lift oʻyini. Mashinadan tushib, eshikdan kiring", 6.0)
	elif off > 90.0:
		_told = false
	var inside := on_foot and absf(p.x - DOOR) < HALF + 0.1 and p.z < -0.35 and p.z > -2.3 and absf(p.y) < 1.5
	if not inside and p.z > 0.9:
		_out = true
	_call(on_foot and off < (4.6 if _want else 4.0) and p.z > -2.3)
	open = move_toward(open, 1.0 if _want else 0.0, dt / 0.85)
	_pose()
	if inside and _out and open > 0.9:
		enter()


func _call(on: bool) -> void:
	if on == _want:
		return
	_want = on
	_sound(on)


func _sound(on: bool) -> void:
	# the doors of the game itself (bebip/audio.gd, door())
	var at := 1.48 if on else 3.69
	var rate := 1.45 if on else 1.55
	_snd.stream = load("res://bebip/assets/metal6.mp3" if on else "res://bebip/assets/elevator.mp3")
	_snd.pitch_scale = rate
	_snd.play(at)
	get_tree().create_timer((0.99 if on else 0.69) / rate, false).timeout.connect(_snd.stop)


## the lift goes up and down in its glass shaft all day, with two people in it who would like to get out
func _ride(dt: float) -> void:
	_t = fposmod(_t + dt, 2.0 * (RISE + WAIT))
	var up := _t < RISE + WAIT
	var k := clampf(fposmod(_t, RISE + WAIT) / RISE, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	if not up:
		k = 1.0 - k
	_cab.position.y = lerpf(LOW, HIGH, k)
	var n := 1 + int(round(k * 19.0))
	if n != _shown:
		_shown = n
		(_storey.mesh as TextMesh).text = str(n)
		_arrow.rotation.z = 0.0 if up else PI


## through the doors: the city stops and sleeps, the lift game has the whole screen
func enter() -> void:
	if main._warming or main._lab_transition_busy or is_instance_valid(main._lab) or main.get_tree().paused:
		return
	_out = false
	main._lab_transition_busy = true
	main._show_menu(true)
	main.menu.hide()
	var tree := get_tree()
	var doors := Doors.new()
	main.add_child(doors)
	await doors.shut()
	if _scene == null:
		if not _asked:
			ResourceLoader.load_threaded_request(GAME)
		while ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		_scene = ResourceLoader.load_threaded_get(GAME) as PackedScene
		_asked = false if _scene == null else true
	if _scene == null:
		push_error("Bebip did not load")
		main._lab_transition_busy = false
		main._show_menu(false)
		await doors.part()
		main.show_msg("Lift ochilmadi. Eshikdan chiqib, qayta kiring", 5.0)
		return
	_holder = CanvasLayer.new()
	_holder.name = "BebipGame"
	_holder.layer = 100
	_holder.process_mode = Node.PROCESS_MODE_ALWAYS
	game = _scene.instantiate()
	game.render_height = 560 if Phone.on() else 760
	_holder.add_child(game)
	main._lab = _holder
	main.show_msg("", 0.0)                          # (the hint at the doors has done its work)
	main.hud_layer.visible = false
	main.visible = false
	main.add_child(_holder)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.get_viewport().disable_3d = true           # (nothing of the city is drawn meanwhile)
	game.exit_requested.connect(_leave, CONNECT_ONE_SHOT)
	for k in 3:
		await tree.process_frame
	main._lab_transition_busy = false
	await doors.fade()


func _leave(result: Dictionary) -> void:
	main._lab_transition_busy = true
	var doors := Doors.new()
	doors.ready_shut = true
	main.add_child(doors)
	await get_tree().process_frame
	_holder.queue_free()
	_holder = null
	game = null
	main._lab = null
	main.get_viewport().disable_3d = false
	main.visible = true
	main.hud_layer.visible = true
	# before the doors again, the street ahead
	var hero: Hero = main.hero
	var at := to_global(Vector3(DOOR, 0.12, 2.6))
	hero.global_position = at
	hero.velocity = Vector3.ZERO
	var f := global_basis.z
	hero.yaw = atan2(f.x, f.z)
	hero.model.rotation.y = hero.yaw
	main.cam_yaw = atan2(-f.x, -f.z)
	hero.reset_physics_interpolation()
	open = 1.0
	_want = true
	_pose()
	for k in 2:
		await get_tree().process_frame
	main._lab_transition_busy = false
	main._show_menu(false)
	if int(result.saved) + int(result.missed) + int(result.blocked) > 0:
		main.show_msg("BEBIP: %d kishi qutqarildi. Rekord: %d kishi" % [int(result.saved), maxi(int(result.best), int(result.saved))], 6.0)
	await doors.part()


## two steel leaves over the whole screen
class Doors extends CanvasLayer:
	var ready_shut := false
	var k := 0.0
	var dim := 1.0
	var _c: Control
	const PIC := preload("res://bebip/assets/2.webp")

	func _init() -> void:
		layer = 110
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_c = Control.new()
		_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_c.mouse_filter = Control.MOUSE_FILTER_STOP
		_c.draw.connect(_paint)
		add_child(_c)
		k = 1.0 if ready_shut else 0.0

	func _paint() -> void:
		var s := _c.size
		var half := Vector2(ceilf(s.x * 0.5), s.y)
		# each leaf a piece of the game's own door, at its own proportions
		var h := minf(1200.0, 395.0 * half.y / half.x)
		var w := h * half.x / half.y
		for side in 2:
			var at := Vector2(-half.x * (1.0 - k) if side == 0 else s.x - half.x * k, 0)
			_c.draw_texture_rect_region(PIC, Rect2(at, half), Rect2(470.0 - w if side == 0 else 470.0, 836.0 - h * 0.5, w, h), Color(1.25, 1.25, 1.25, dim))
			var edge := at.x + half.x if side == 0 else at.x
			_c.draw_rect(Rect2(edge - (3.0 if side == 0 else 0.0), 0, 3, s.y), Color(0.01, 0.015, 0.015, dim))

	func _run(what: String, to: float, secs: float) -> void:
		var tw := create_tween()
		tw.tween_property(self, what, to, secs).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.parallel().tween_method(func(_x: float): _c.queue_redraw(), 0.0, 1.0, secs)
		await tw.finished

	func shut() -> void:
		await _run("k", 1.0, 0.55)

	func part() -> void:
		await _run("k", 0.0, 0.6)
		queue_free()

	func fade() -> void:
		await _run("dim", 0.0, 0.35)
		queue_free()
