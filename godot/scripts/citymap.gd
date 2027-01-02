class_name CityMap
extends CanvasLayer
## v139: the whole map on the whole screen (M, or a tap on the small map). Drag to move it, wheel or two fingers to come
## nearer, a tap sets the mark: the way there is drawn at once, and Guide shows it on the street. Tapping the mark takes it away.

const BACK := Color(0.10, 0.105, 0.10)
const CASE := Color(0.03, 0.035, 0.045)
const STREET := [Color(0.42, 0.45, 0.49), Color(0.62, 0.66, 0.70), Color(0.93, 0.80, 0.50)]      ## lanes, streets, avenues
const KINDS := {"bank": [Color(0.95, 0.78, 0.3), "B", "Bank"], "cafe": [Color(0.9, 0.5, 0.3), "K", "Kafe"],
	"restaurant": [Color(0.4, 0.65, 0.95), "R", "Restoran"], "clothes": [Color(0.85, 0.45, 0.85), "Y", "Kiyim doʻkoni"],
	"home": [Color(0.3, 0.85, 0.95), "U", "Uyim"], "podyezd": [Color(0.85, 0.72, 0.5), "P", "Podyezd"],
	"shop": [Color(0.4, 0.85, 0.55), "D", "Doʻkon"], "showroom": [Color(0.55, 0.85, 0.95), "A", "Avtosalon"]}

var main: Node
var _root: Control
var _land: Node2D
var _streets: MeshInstance2D
var _over: Control
var _info: Label
var _off: Button
var _list: VBoxContainer
var _at := Vector2.ZERO                      ## the place in the middle of the screen, metres
var _px := 0.4                               ## pixels a metre
var _drag := false
var _moved := 0.0
var _touch := {}                             ## finger -> place
var _pinch := false
var _names: Array = []                       ## [name, middle, direction, rank, length]
var _bounds := Rect2()
var _was_mouse := Input.MOUSE_MODE_CAPTURED
var _font: Font


func setup(m: Node) -> void:
	main = m
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _build() -> void:
	_font = ThemeDB.fallback_font
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.clip_contents = true
	_root.gui_input.connect(_on_input)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	_land = Node2D.new()
	_land.draw.connect(func(): main.minimap.draw_land(_land, true))
	_land.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_root.add_child(_land)
	_streets = MeshInstance2D.new()
	_streets.mesh = _street_mesh()
	_land.add_child(_streets)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	_root.add_child(_over)
	var th := Hud.theme()
	# right: where people mostly want to go
	var side := PanelContainer.new()
	side.theme = th
	side.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.grow_vertical = Control.GROW_DIRECTION_BOTH
	side.position.x = -16
	_root.add_child(side)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	side.add_child(_list)
	var t := Hud.label(18, Hud.ACCENT)
	t.text = "Qayerga boramiz?"
	_list.add_child(t)
	# bottom: what a tap does, and the buttons
	var foot := PanelContainer.new()
	foot.theme = th
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)          # (v165: left, clear of the list of places on the right)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.position = Vector2(16, -14)
	_root.add_child(foot)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	foot.add_child(row)
	_info = Hud.label(17, Hud.TEXT)
	_info.custom_minimum_size = Vector2(330, 0)
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_info)
	_off = _button(row, "Belgini olib tashlash", func(): main.guide.mark(null); _redraw())
	_button(row, " + ", func(): _zoom(1.5, _size() * 0.5))
	_button(row, " − ", func(): _zoom(1.0 / 1.5, _size() * 0.5))
	_button(row, "Men qayerdaman", func(): _go(_me(), maxf(_px, 0.8)))
	_button(row, "Yopish  (M)", close)
	_bounds = Rect2(City.NORTH_X, City.NORTH_Z, City.X1 - City.NORTH_X, City.Z1 - City.NORTH_Z)
	if main.hills:
		for w: MountainRoad.Way in main.hills.ways():
			for i in range(0, w.line.size(), 20):
				_bounds = _bounds.expand(Vector2(w.line[i].x, w.line[i].z))
	_bounds = _bounds.merge(Rect2(2400.0, -7250.0, 2500.0, 1700.0))
	_bounds = _bounds.grow(150.0)
	_name_streets()


func _button(to: Node, text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(act)
	to.add_child(b)
	return b


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _me() -> Vector2:
	var p: Vector3 = main.car.global_position if main.car else main.hero.global_position
	return Vector2(p.x, p.z)


func open() -> void:
	if visible or main.city == null or main.city.net == null or main.arrested or is_instance_valid(main._lab):
		return
	if main.menu.visible:
		main._show_menu(false)
	if get_tree().paused:
		return
	if _root == null:
		_build()
	_fill_list()
	visible = true
	# (v165: the arrow goes again with the map, also when Tab had brought it out to click the small map)
	_was_mouse = Input.MOUSE_MODE_VISIBLE if Phone.on() else Input.MOUSE_MODE_CAPTURED
	main.mouse_out = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_touch.clear()
	_drag = false
	if main.guide.target != null and main.guide.pts.size() > 1:
		var r := Rect2(_me(), Vector2.ZERO)
		for p: Vector3 in main.guide.pts:
			r = r.expand(Vector2(p.x, p.z))
		var s := _size()
		_go(r.get_center(), clampf(minf(s.x * 0.62 / maxf(r.size.x, 60.0), s.y * 0.66 / maxf(r.size.y, 60.0)), 0.12, 0.9))
	else:
		_go(_me(), 0.5)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _was_mouse
	Input.flush_buffered_events()


## places that open and close with the job at hand
func _fill_list() -> void:
	while _list.get_child_count() > 1:
		var c := _list.get_child(1)
		_list.remove_child(c)
		c.queue_free()
	var here := _me()
	if main.online:
		for q: Array in main.online.marks():
			_place(q[2], q[0], q[1])
	var near := {}
	for pl in main.interiors.places:
		var p: Vector3 = (pl.root as Node3D).global_position
		var d := here.distance_to(Vector2(p.x, p.z))
		if not near.has(pl.kind) or d < float(near[pl.kind][1]):
			near[pl.kind] = [_door(pl), d]
	for k: String in ["home", "bank", "shop", "cafe", "restaurant", "clothes", "showroom"]:
		if near.has(k):
			_place(KINDS[k][2], near[k][0], KINDS[k][0])
	for lm in main.city.landmarks:
		_place(lm[0], lm[1], Color(0.25, 0.72, 0.85))
	if main.hills:
		_place("Shirin shaharchasi", main.hills.loop.at(main.hills.join), Color("ff8a3c"))
		_place("Togʻ yoʻli", main.hills.pass_.ring.at(main.hills.pass_.join), Color("c98a4a"))
	if main.city.gates.has("crash"):
		_place("Krash-test", main.city.gates.crash.origin, Color("f0a73d"))
	if is_instance_valid(main.bebip):
		_place("Bebip", main.bebip.to_global(Vector3(-3.6, 0, 3.0)), Color("ff5a3a"))


## before the door, out in the street
func _door(pl: Dictionary) -> Vector3:
	var h: Variant = pl.get("half")
	return (pl.root as Node3D).to_global(Vector3(0, 0, (h.z if h is Vector3 else 0.0) + 2.5))


func _place(name: String, p: Vector3, col: Color) -> void:
	var b := _button(_list, "●  " + name, func(): _mark_at(p, name))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	for st in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		box.content_margin_top = 3
		box.content_margin_bottom = 3
		b.add_theme_stylebox_override(st, box)
	b.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.45))


func _mark_at(p: Vector3, name := "") -> void:
	main.guide.mark(p, name)
	var r := Rect2(_me(), Vector2.ZERO).expand(Vector2(p.x, p.z))
	for q: Vector3 in main.guide.pts:
		r = r.expand(Vector2(q.x, q.z))
	var s := _size()
	if not Rect2(Vector2(60, 60), s - Vector2(360, 190)).has_point(_screen(Vector2(p.x, p.z))) or name != "":
		_go(r.get_center() + Vector2(90.0 / _px, 0), clampf(minf(s.x * 0.62 / maxf(r.size.x, 60.0), s.y * 0.66 / maxf(r.size.y, 60.0)), 0.1, 0.9))
	_redraw()


# ---------------------------------------------------------------- moving about
func _screen(p: Vector2) -> Vector2:
	return (p - _at) * _px + _size() * 0.5


func _world(p: Vector2) -> Vector2:
	return (p - _size() * 0.5) / _px + _at


func _go(at: Vector2, px: float) -> void:
	_px = clampf(px, 0.09, 4.0)
	_at = at.clamp(_bounds.position, _bounds.end)
	_redraw()


func _zoom(f: float, about: Vector2) -> void:
	var w := _world(about)
	_px = clampf(_px * f, 0.09, 4.0)
	_at = (w - (about - _size() * 0.5) / _px).clamp(_bounds.position, _bounds.end)
	_redraw()


func _redraw() -> void:
	_land.transform = Transform2D(0.0, Vector2(_px, _px), 0.0, _size() * 0.5 - _at * _px)
	_over.queue_redraw()
	var g: Guide = main.guide
	_off.visible = g.own != null
	if g.target == null:
		_info.text = "Xaritada istalgan joyni bosing: yoʻl chiziladi"
	else:
		var rest := g.left if g.pts.size() > 1 else 0.0
		_info.text = (g.own_name + ":  " if g.own != null and g.own_name != "" else "Belgigacha:  " if g.own != null else "Topshiriq:  ") + Guide.metres(rest) \
			+ "  ·  mashinada ~%d daqiqa" % maxi(1, roundi(rest / 11.0 / 60.0))


func _process(_dt: float) -> void:
	if visible:
		_over.queue_redraw()                 # (the mark's ring breathes)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if visible and (e.physical_keycode == KEY_M or e.physical_keycode == KEY_ESCAPE):
			close()
			get_viewport().set_input_as_handled()
		elif not visible and e.physical_keycode == KEY_M and not main._warming and not main._boot_building:
			open()
			if visible:
				get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	# two fingers: nearer and farther
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch[e.index] = e.position
		else:
			_touch.erase(e.index)
		if _touch.size() >= 2:
			_pinch = true
		elif _touch.is_empty():
			(func(): _pinch = false).call_deferred()
	elif e is InputEventScreenDrag and _touch.size() == 2 and _touch.has(e.index):
		var o: Vector2 = _touch[_touch.keys()[0] if _touch.keys()[1] == e.index else _touch.keys()[1]]
		var a: float = o.distance_to(_touch[e.index])
		var b: float = o.distance_to(e.position)
		_touch[e.index] = e.position
		if a > 10.0 and b > 10.0:
			_zoom(b / a, (o + e.position) * 0.5)
	elif e is InputEventScreenDrag and _touch.has(e.index):
		_touch[e.index] = e.position


func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.18, e.position)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.0 / 1.18, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = true
				_moved = 0.0
			else:
				if _drag and _moved < 9.0 and not _pinch:
					_tap(e.position)
				_drag = false
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			main.guide.mark(null)
			_redraw()
	elif e is InputEventMouseMotion and _drag and not _pinch:
		_moved += e.relative.length()
		if _moved >= 9.0:
			_at = (_at - e.relative / _px).clamp(_bounds.position, _bounds.end)
			_redraw()
	elif e is InputEventMagnifyGesture:
		_zoom(e.factor, e.position)


func _tap(p: Vector2) -> void:
	var g: Guide = main.guide
	if g.own != null and _screen(Vector2(g.own.x, g.own.z)).distance_to(p + Vector2(0, 14)) < 22.0:
		g.mark(null)
		_redraw()
		return
	# a known place under the finger is taken as it is
	var best := 20.0
	var hit: Array = []
	for lm in main.city.landmarks:
		var d := _screen(Vector2(lm[1].x, lm[1].z)).distance_to(p)
		if d < best:
			best = d
			hit = [lm[1], lm[0]]
	for pl in main.interiors.places:
		var q := _door(pl)
		var d := _screen(Vector2(q.x, q.z)).distance_to(p)
		if d < best:
			best = d
			hit = [q, KINDS[pl.kind][2] if KINDS.has(pl.kind) else ""]
	if not hit.is_empty():
		_mark_at(hit[0], hit[1])
		return
	var w := _world(p)
	_mark_at(Vector3(w.x, City.walk_y(w.x, w.y), w.y))


# ---------------------------------------------------------------- the drawing
## all streets as one mesh: a dark edge, then the street in the colour of its rank
func _street_mesh() -> ArrayMesh:
	var net: RoadNet = main.city.net
	var v := PackedVector2Array()
	var c := PackedColorArray()
	for lay in 4:
		for i in net.edges.size():
			var e := net.edges[i]
			if e.rev > i or e.pts.size() < 2 or e.away:
				continue
			var k := 0 if e.yard or e.rank <= 1 else 2 if e.rank >= 4 else 1
			if (lay == 0 or lay == k + 1) and k == 0 and not City.inside(e.pts[0].x, e.pts[0].y):
				# (the thousands of lanes outside the town: without the round joints)
				var h := e.width * 0.5 + (2.2 if lay == 0 else 0.6)
				for j in range(1, e.pts.size()):
					var d := (e.pts[j] - e.pts[j - 1]).normalized() * minf(h, 2.0)
					var w := Vector2(-d.y, d.x).normalized() * h
					var p := e.pts[j - 1] - d
					var q := e.pts[j] + d
					v.append_array([p - w, p + w, q - w, p + w, q + w, q - w])
					for o in 6:
						c.append(STREET[0] if lay else CASE)
			elif lay == 0 or lay == k + 1:
				var line := e.pts.duplicate()
				if net.cross_at[e.a].distance_to(line[0]) < 45.0:
					line.insert(0, net.cross_at[e.a])
				if net.cross_at[e.b].distance_to(line[-1]) < 45.0:
					line.append(net.cross_at[e.b])
				_strip(v, c, line, (e.width * 0.5 + (0.6 if k == 0 else 1.4)) if lay else e.width * 0.5 + (2.2 if k == 0 else 3.8), STREET[k] if lay else CASE)
	for j in net.cross_at.size():
		var r := 0.0
		var k := 0
		for i: int in net.into[j]:
			var e := net.edges[i]
			if e.away:
				continue
			r = maxf(r, e.width * 0.5)
			k = maxi(k, 0 if e.yard or e.rank <= 1 else 2 if e.rank >= 4 else 1)
		if r > 0.0 and (k > 0 or City.inside(net.cross_at[j].x, net.cross_at[j].y)):
			_disc(v, c, net.cross_at[j], r + 1.4, STREET[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _strip(v: PackedVector2Array, c: PackedColorArray, p: PackedVector2Array, h: float, col: Color) -> void:
	for i in range(1, p.size()):
		var d := (p[i] - p[i - 1]).normalized()
		var s := Vector2(-d.y, d.x) * h
		v.append_array([p[i - 1] - s, p[i - 1] + s, p[i] - s, p[i - 1] + s, p[i] + s, p[i] - s])
		for k in 6:
			c.append(col)
		_disc(v, c, p[i], h, col)
	_disc(v, c, p[0], h, col)


static func _disc(v: PackedVector2Array, c: PackedColorArray, p: Vector2, r: float, col: Color) -> void:
	for k in 8:
		v.append_array([p, p + Vector2(r, 0).rotated(k * TAU / 8.0), p + Vector2(r, 0).rotated((k + 1) * TAU / 8.0)])
		for i in 3:
			c.append(col)


## each street's name once every so often along it, on its longest straight pieces
func _name_streets() -> void:
	var net: RoadNet = main.city.net
	var put := {}
	var order: Array = []
	for i in net.edges.size():
		var e := net.edges[i]
		if e.name != "" and e.rev < i and e.length > 25.0 and not e.away:
			order.append([e.length * (3.0 if e.rank >= 4 else 1.0), i])
	order.sort_custom(func(a, b): return a[0] > b[0])
	for q: Array in order:
		var e := net.edges[q[1]]
		var name := e.name.replace("'", "ʻ").replace("‘", "ʻ").replace(" koʻchasi", " koʻch.")
		var at := net.at(q[1], e.length * 0.5)
		var near := false
		for w: Vector2 in put.get(name, []):
			near = near or w.distance_to(at) < 420.0
		if near:
			continue
		if not put.has(name):
			put[name] = []
		put[name].append(at)
		_names.append([name, at, net.way(q[1], e.length * 0.5), e.rank, e.length])


func _text(p: Vector2, t: String, size: int, col: Color, turn := 0.0) -> void:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_over.draw_set_transform(p, turn)
	_over.draw_string_outline(_font, Vector2(-w * 0.5, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.03, 0.035, 0.045, 0.95))
	_over.draw_string(_font, Vector2(-w * 0.5, size * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	_over.draw_set_transform(Vector2.ZERO)


func _draw_over() -> void:
	var view := Rect2(Vector2(-60, -60), _size() + Vector2(120, 120))
	var g: Guide = main.guide
	# the way
	var way := PackedVector2Array()
	if g.pts.size() > 1:
		var line := PackedVector2Array([_screen(_me())])
		var last := Vector2.INF
		for i in range(maxi(g._i, 0), g.pts.size()):
			var p := _screen(Vector2(g.pts[i].x, g.pts[i].z))
			if i == g.pts.size() - 1 or p.distance_to(last) > 2.5:
				line.append(p)
				last = p
		way = line
		_over.draw_polyline(line, Color(1, 1, 1, 0.95), 11.0, true)
		_over.draw_polyline(line, g.colour(), 7.0, true)
		var end := _screen(Vector2(g.target.x, g.target.z))
		_over.draw_dashed_line(line[-1], end, Color(1, 1, 1, 0.9), 3.0, 7.0)
	# names of streets: more of them the nearer one is
	# (what is known best keeps its place: monuments, then the doors one can go in at, then the streets)
	var taken: Array[Rect2] = []
	var shown: Array = []                    # monuments: [place on the screen, name, room for the name]
	for lm in main.city.landmarks:
		var p := _screen(Vector2(lm[1].x, lm[1].z))
		if view.has_point(p):
			shown.append([p, lm[0], _room(taken, p + Vector2(0, 19), lm[0], 15)])
	for q: Array in shown:
		taken.append(Rect2(q[0] - Vector2(9, 9), Vector2(18, 18)))
	var doors: Array = []                    # [place on the screen, colour, letter, name]
	for pl in main.minimap._places_for_map():
		var q := _door(pl)
		var k: Array = KINDS.get(pl.kind, [Color(0.4, 0.85, 0.55), "D", "Doʻkon"])
		doors.append([_screen(Vector2(q.x, q.z)), k[0], k[1], k[2] if _px > 0.55 else ""])
	if main.hills:
		var j: Vector3 = main.hills.loop.at(main.hills.join)
		doors.append([_screen(Vector2(j.x, j.z)), Color("ff8a3c"), "S", "Shirin shaharchasi"])
		j = main.hills.pass_.ring.at(main.hills.pass_.join)
		doors.append([_screen(Vector2(j.x, j.z)), Color("c98a4a"), "▲", "Togʻ yoʻli"])
	if main.city.gates.has("crash"):
		var q: Vector3 = main.city.gates.crash.origin
		doors.append([_screen(Vector2(q.x, q.z)), Color("f0a73d"), "T", "Krash-test"])
	if is_instance_valid(main.bebip):
		var q: Vector3 = main.bebip.to_global(Vector3(-3.6, 0, 3.0))
		doors.append([_screen(Vector2(q.x, q.z)), Color("ff5a3a"), "B", "Bebip"])
	for q: Vector3 in main.missions.starts_for_map():
		doors.append([_screen(Vector2(q.x, q.z)), Color(1.0, 0.82, 0.2), "!", "Topshiriq" if _px > 0.55 else ""])
	for q: Array in doors:
		taken.append(Rect2(q[0] - Vector2(12, 12), Vector2(24, 24)))
	for q: Array in doors:
		if q[3] != "" and not _room(taken, q[0] + Vector2(0, 23), q[3], 13):
			q[3] = ""
	for n: Array in _names:
		if int(n[3]) < (4 if _px < 0.35 else 2 if _px < 0.8 else -9):
			continue
		var p := _screen(n[1])
		if not view.has_point(p):
			continue
		var size := 15 if int(n[3]) >= 4 else 13
		var w := _font.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var d: Vector2 = n[2]
		if d.x < 0.0:
			d = -d
		# a name that would lie on the way goes beside it
		for off: float in ([0.0] if way.is_empty() else [0.0, 17.0, -17.0, 28.0, -28.0]):
			var q := p + d.orthogonal() * off
			if _on_way(way, q, d, w * 0.5, size * 0.5 + 6.0):
				continue
			var box := Rect2(q - Vector2(absf(d.x) * w, absf(d.y) * w) * 0.5, Vector2(absf(d.x) * w, absf(d.y) * w)).grow(9.0)
			var free := true
			for b in taken:
				free = free and not b.intersects(box)
			if free:
				taken.append(box)
				_text(q, n[0], size, Color(0.97, 0.97, 0.95), d.angle())
				break
	# monuments and places
	for q: Array in shown:
		_over.draw_circle(q[0], 8.0, Color(0, 0, 0, 0.85))
		_over.draw_circle(q[0], 6.5, Color(0.22, 0.72, 0.86))
		if q[2]:
			_text(q[0] + Vector2(0, 19), q[1], 15, Color(0.70, 0.93, 1.0))
	for q: Array in doors:
		_badge(q[0], q[1], q[2], q[3])
	# the mark: a pin with a breathing ring
	if g.target != null:
		var p := _screen(Vector2(g.target.x, g.target.z))
		var t := Time.get_ticks_msec() * 0.001
		_over.draw_arc(p, 10.0 + 5.0 * absf(sin(t * 2.4)), 0, TAU, 32, Color(g.colour(), 0.8), 3.0, true)
		var top := p - Vector2(0, 26)
		for q: Array in [[14.0, Color(1, 1, 1)], [11.5, g.colour()]]:
			var r: float = q[0]
			_over.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 2.0 if r > 12.0 else -2.0), top + Vector2(r * 0.93, r * 0.4), top + Vector2(-r * 0.93, r * 0.4)]), q[1])
			_over.draw_circle(top, r, q[1])
		_over.draw_circle(top, 4.5, Color(1, 1, 1))
	# friends
	if main.online:
		for q: Array in main.online.marks():
			var p := _screen(Vector2(q[0].x, q[0].z))
			_over.draw_circle(p, 10.0, Color(0, 0, 0, 0.85))
			_over.draw_circle(p, 8.0, q[1])
			_over.draw_circle(p, 3.0, Color(1, 1, 1))
			_text(p + Vector2(0, 21), q[2], 16, (q[1] as Color).lerp(Color.WHITE, 0.4))
	# the player
	var me := _screen(_me())
	var f: Vector3 = main.car.global_transform.basis.z if main.car else -main.cam.global_transform.basis.z
	var a := atan2(f.x, -f.z)
	for s: Array in [[1.45, Color(0.03, 0.03, 0.04)], [1.0, Color(1, 1, 1)]]:
		var k: float = s[0]
		_over.draw_colored_polygon(PackedVector2Array([me + Vector2(0, -15 * k).rotated(a), me + Vector2(10 * k, 11 * k).rotated(a), me + Vector2(0, 5 * k).rotated(a)]), s[1])
		_over.draw_colored_polygon(PackedVector2Array([me + Vector2(0, -15 * k).rotated(a), me + Vector2(0, 5 * k).rotated(a), me + Vector2(-10 * k, 11 * k).rotated(a)]), s[1])


## does the way cross a text that lies round q along d?
func _on_way(way: PackedVector2Array, q: Vector2, d: Vector2, half: float, tall: float) -> bool:
	var a := q - d * half
	var b := q + d * half
	for i in range(1, way.size()):
		if minf(way[i].x, way[i - 1].x) > maxf(a.x, b.x) + tall or maxf(way[i].x, way[i - 1].x) < minf(a.x, b.x) - tall \
				or minf(way[i].y, way[i - 1].y) > maxf(a.y, b.y) + tall or maxf(way[i].y, way[i - 1].y) < minf(a.y, b.y) - tall:
			continue
		var c := Geometry2D.get_closest_points_between_segments(a, b, way[i - 1], way[i])
		if c[0].distance_to(c[1]) < tall:
			return true
	return false


## is there room for a text in the middle of p? then it is taken
func _room(taken: Array[Rect2], p: Vector2, t: String, size: int) -> bool:
	var w := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0
	var box := Rect2(p - Vector2(w * 0.5, size * 0.6), Vector2(w, size * 1.2))
	for b in taken:
		if b.intersects(box):
			return false
	taken.append(box)
	return true


func _badge(p: Vector2, col: Color, letter: String, name := "") -> void:
	_over.draw_circle(p, 11.5, Color(0, 0, 0, 0.85))
	_over.draw_circle(p, 9.8, col)
	var w := _font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_over.draw_string(_font, p + Vector2(-w * 0.5, 5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.07, 0.07, 0.08))
	if name != "":
		_text(p + Vector2(0, 21), name, 13, Color(1, 1, 1))
