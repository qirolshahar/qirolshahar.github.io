class_name Minimap
extends Control
## The round map in the bottom-left corner. It turns with the camera (what is ahead is up), draws the blocks,
## parks and roads straight from the city grid, and marks the jobs, the goal, the bank and shop, the police and
## the player. No extra viewport, no render of the 3D city. v117: the land is drawn once and only turned and moved after
## that; what is redrawn every frame is the handful of marks on it.

const R := 96.0                 ## radius in pixels
const PARK := Color(0.12, 0.37, 0.31)
const BLOCK := Color(0.13, 0.22, 0.27)
const ROAD := Color(0.46, 0.64, 0.69)
const LAND := Color(0.13, 0.28, 0.25)
const WATER := Color(0.25, 0.55, 0.75)

var main: Node
var metres_per_px := 1.6
var _inner: Control
var _land: Node2D               ## roads, blocks, water: drawn once in metres
var _strip: Texture2D
var _out: Texture2D
var _shirin: Texture2D
var _map: Texture2D             ## (held on to: the drawing alone does not keep it)
var _marks: Control             ## pins, icons, the police, the player


func setup(m: Node) -> void:
	main = m
	custom_minimum_size = Vector2(R * 2.0, R * 2.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the round mask: this control draws a disc and clips its child to it
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_inner = Control.new()
	_inner.size = size
	_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.draw.connect(func(): _inner.draw_rect(Rect2(Vector2.ZERO, size), LAND))
	add_child(_inner)
	_land = Node2D.new()
	_land.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # moved every drawn frame, not every tick
	_land.draw.connect(func(): draw_land(_land))
	_inner.add_child(_land)
	_marks = Control.new()
	_marks.size = size
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_inner.add_child(_marks)
	var ring := Control.new()
	ring.size = size
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		ring.draw_arc(Vector2(R, R), R - 1.5, 0.0, TAU, 64, Color(0.05, 0.06, 0.07, 0.9), 3.0, true)
		ring.draw_arc(Vector2(R, R), R - 4.0, 0.0, TAU, 64, Hud.ACCENT * Color(1, 1, 1, 0.55), 1.5, true))
	add_child(ring)
	var north := Control.new()
	north.size = size
	north.mouse_filter = Control.MOUSE_FILTER_IGNORE
	north.draw.connect(func():
		var n := _to_screen(Vector3(0, 0, -1e6), Vector3.ZERO)
		var dir := (n - Vector2(R, R)).normalized()
		var at := Vector2(R, R) + dir * (R - 12.0)
		north.draw_circle(at, 9.0, Color(0.06, 0.07, 0.08, 0.95))
		north.draw_string(ThemeDB.fallback_font, at + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1)))
	add_child(north)
	_north = north


func _draw() -> void:
	draw_circle(Vector2(R, R), R, Color(1, 1, 1, 1))


var _heading := 0.0
var _centre := Vector3.ZERO
var _north: Control
var _north_was := 1e9


func _process(_dt: float) -> void:
	if main == null or main.cam == null:
		return
	var f: Vector3 = -main.cam.global_transform.basis.z
	if Vector2(f.x, f.z).length() > 0.05:
		_heading = atan2(f.x, -f.z)     # 0 = looking north (-z)
	_centre = main.car.global_position if main.car else main.hero.global_position
	var want := 1.6
	if main.car:
		want = 1.6 + clampf(main.car.linear_velocity.length() / 30.0, 0.0, 1.0) * 1.4
	metres_per_px = lerpf(metres_per_px, want, 0.05)
	var k := 1.0 / metres_per_px
	_land.transform = Transform2D(-_heading, Vector2(k, k), 0.0, Vector2(R, R) - (Vector2(_centre.x, _centre.z) * k).rotated(-_heading))
	_marks.queue_redraw()
	if absf(wrapf(_heading - _north_was, -PI, PI)) > 0.004:
		_north_was = _heading
		_north.queue_redraw()


## world point to map pixels: the camera's heading is up
func _to_screen(p: Vector3, c: Vector3) -> Vector2:
	var d := Vector2(p.x - c.x, p.z - c.z) / metres_per_px
	return Vector2(R, R) + d.rotated(-_heading)


## the land, once, in metres: _land's own transform puts the player in the middle and turns it with the camera
## `bare`: without the plain ground around the city (the big map has its own)
func draw_land(on: Node2D, bare := false) -> void:
	if not bare:
		on.draw_rect(Rect2(City.X0 - 900.0, City.Z0 - 900.0, City.X1 - City.X0 + 1800.0, City.Z1 - City.Z0 + 1800.0), LAND)
	_draw_hills(on, bare)
	# the quarters round the city (v156), and the city over them
	_out = load(City.DIR + "outmap.webp")
	on.draw_texture_rect(_out, Rect2(-3904.0, -4864.0, _out.get_width() * 4.0, _out.get_height() * 4.0), false)
	_map = load(City.DIR + "map.webp")
	on.draw_texture_rect(_map, Rect2(City.X0, City.Z0, City.X1 - City.X0, City.Z1 - City.Z0), false)
	# the way to the railway station, a strip through the hills
	_strip = load(City.NORTH + "map.webp")
	on.draw_texture_rect(_strip, Rect2(City.NORTH_X, City.NORTH_Z, _strip.get_width() * 2.0, _strip.get_height() * 2.0), false)
	_shirin = load("res://models/shirin/map.webp")
	on.draw_texture_rect(_shirin, Rect2(2300.0, -7300.0, _shirin.get_width() * 2.0, _shirin.get_height() * 2.0), false)
	for k in main.city.gates:
		var g: Transform3D = main.city.gates[k]
		var a := g * Vector3(0, 0, 40.0)
		var b := g * Vector3(0, 0, -6.0 if k == "mountain" else -60.0)
		on.draw_line(Vector2(a.x, a.z), Vector2(b.x, b.z), ROAD, 13.0)


## Keep the actual draw list testable; mission availability is owned by Missions.
func _places_for_map() -> Array:
	var places: Array = []
	for pl in main.interiors.places:
		if not main.missions or main.missions.place_for_map(pl.kind, pl.root):
			places.append(pl)
	return places


## the mountain north of the city: its land, the road up to it and the loop
func _draw_hills(on: Node2D, bare := false) -> void:
	var m: MountainRoad = main.hills
	if m == null:
		return
	if not bare:
		on.draw_rect(Rect2(City.NORTH_X - 900.0, City.NORTH_Z - 900.0, City.X1 + 900.0 - City.NORTH_X + 900.0, City.Z0 - City.NORTH_Z + 900.0), Color(0.24, 0.20, 0.155))
	for w: MountainRoad.Way in [m.climb, m.loop]:
		var pts := PackedVector2Array()
		for i in range(0, w.line.size(), 4):
			pts.append(Vector2(w.line[i].x, w.line[i].z))
		pts.append(pts[0] if w.closed else Vector2(w.line[-1].x, w.line[-1].z))
		on.draw_polyline(pts, Color(0.16, 0.13, 0.10), 16.0)
	for w: MountainRoad.Way in [m.climb, m.loop]:
		var pts := PackedVector2Array()
		for i in range(0, w.line.size(), 4):
			pts.append(Vector2(w.line[i].x, w.line[i].z))
		pts.append(pts[0] if w.closed else Vector2(w.line[-1].x, w.line[-1].z))
		on.draw_polyline(pts, ROAD, 9.0)


func _draw_marks() -> void:
	var c := _centre
	_draw_way(c)
	if main.mountain:
		for r in MountainRoad.RADARS:
			_icon(_to_screen(main.mountain.loop.at(r, 6.0), c), Color(0.95, 0.35, 0.3), "!")
	_draw_city_marks(c)
	_draw_movers(c)


## v139: the way to the mark the player set, or to a job's goal
func _draw_way(c: Vector3) -> void:
	var g: Guide = main.guide
	if g == null or g.pts.size() < 2:
		return
	var line := PackedVector2Array([_to_screen(c, c)])
	var last := Vector2.INF
	for i in range(maxi(g._i, 0), g.pts.size()):
		var p := _to_screen(g.pts[i], c)
		if p.distance_to(last) > 4.0:
			line.append(p)
			last = p
			if p.distance_to(Vector2(R, R)) > R * 1.5:
				break
	if line.size() > 1:
		_marks.draw_polyline(line, Color(1, 1, 1, 0.9), 7.0)
		_marks.draw_polyline(line, g.colour(), 4.6)


func _draw_city_marks(c: Vector3) -> void:
	for lm in main.city.landmarks:
		var at := _to_screen(lm[1], c)
		if at.distance_to(Vector2(R, R)) < R + 8.0:
			_marks.draw_circle(at, 9.0 / 1.6, Color(0.18, 0.62, 0.78))
	# places you can go in; mission locations obey current mission focus
	for pl in _places_for_map():
		var at := _to_screen((pl.root as Node3D).global_position, c)
		var ic: Array = {"bank": [Color(0.95, 0.78, 0.3), "B"], "cafe": [Color(0.9, 0.5, 0.3), "K"],
			"restaurant": [Color(0.4, 0.65, 0.95), "R"], "clothes": [Color(0.85, 0.45, 0.85), "Y"],
			"home": [Color(0.3, 0.85, 0.95), "U"], "podyezd": [Color(0.85, 0.72, 0.5), "P"]}.get(pl.kind, [Color(0.4, 0.85, 0.55), "D"])
		_icon(at, ic[0], ic[1])
	# jobs and the goal
	for s in main.missions.starts_for_map():
		_pin(_to_screen(s, c), Color(1.0, 0.82, 0.2))
	var g: Variant = main.missions.goal_for_map()
	if g != null:
		_pin(_to_screen(g, c), Color(0.3, 0.75, 1.0), true)
	if main.guide and main.guide.own != null:
		_pin(_to_screen(main.guide.own, c), Guide.COL.lightened(0.15), true)
	# The testing gate is a persistent marker, kept on the rim off-screen.
	if is_instance_valid(main.crash_gate):
		var gate := _to_screen(main.crash_gate.global_position, c)
		var ray := gate - Vector2(R, R)
		if ray.length() > R - 16.0:
			gate = Vector2(R, R) + ray.normalized() * (R - 16.0)
		_icon(gate, Color("f0a73d"), "T")
	# v125: and so is the way up to the mountain road
	if main.hills and main.mountain == null:
		var up := _to_screen(main.city.gates.mountain.origin, c)
		var way := up - Vector2(R, R)
		if way.length() > R - 15.0:
			up = Vector2(R, R) + way.normalized() * (R - 15.0)
		_marks.draw_circle(up, 10.5, Color(0, 0, 0, 0.85))
		_marks.draw_circle(up, 9.0, Color("ff8a3c"))
		_marks.draw_colored_polygon(PackedVector2Array([up + Vector2(-6.4, 4.4), up + Vector2(-1.4, -5.6), up + Vector2(1.4, -1.6), up + Vector2(2.9, -3.6), up + Vector2(6.6, 4.4)]), Color(0.13, 0.09, 0.07))


func _draw_movers(c: Vector3) -> void:
	# the police
	for u in main.police.units:
		var pc: Node3D = u.car
		if is_instance_valid(pc):
			var at := _to_screen(pc.global_position, c)
			if at.distance_to(Vector2(R, R)) < R - 4.0:
				_marks.draw_circle(at, 4.0, Color(0.95, 0.2, 0.2) if int(main._time * 4.0) % 2 == 0 else Color(0.25, 0.45, 1.0))
	# the player: an arrow pointing where they face
	var face := _heading
	if main.car:
		var fz: Vector3 = main.car.global_transform.basis.z
		face = atan2(fz.x, -fz.z)
	elif main.hero.velocity.length() > 0.5:
		var v: Vector3 = main.hero.velocity
		face = atan2(v.x, -v.z)
	var a := face - _heading
	var tip := Vector2(R, R) + Vector2(0, -9).rotated(a)
	var l := Vector2(R, R) + Vector2(-6, 7).rotated(a)
	var r := Vector2(R, R) + Vector2(6, 7).rotated(a)
	var m := Vector2(R, R) + Vector2(0, 3).rotated(a)
	_marks.draw_colored_polygon(PackedVector2Array([tip, r, m, l]), Color(0.05, 0.05, 0.05))
	var s := 0.7
	var tip2 := Vector2(R, R) + Vector2(0, -9 * s).rotated(a)
	_marks.draw_colored_polygon(PackedVector2Array([tip2, Vector2(R, R) + Vector2(5 * s, 6 * s).rotated(a),
		Vector2(R, R) + Vector2(0, 3 * s).rotated(a), Vector2(R, R) + Vector2(-5 * s, 6 * s).rotated(a)]), Color(1, 1, 1))


## a marker that stays on the rim when its place is off the map
func _pin(at: Vector2, col: Color, big := false) -> void:
	var d := at - Vector2(R, R)
	var lim := R - 9.0
	if d.length() > lim:
		at = Vector2(R, R) + d.normalized() * lim
	var rad := 6.5 if big else 5.0
	_marks.draw_circle(at, rad + 1.5, Color(0, 0, 0, 0.8))
	_marks.draw_circle(at, rad, col)


func _icon(at: Vector2, col: Color, letter: String) -> void:
	if at.distance_to(Vector2(R, R)) > R - 8.0:
		return
	_marks.draw_circle(at, 8.0, Color(0, 0, 0, 0.8))
	_marks.draw_circle(at, 6.5, col)
	_marks.draw_string(ThemeDB.fallback_font, at + Vector2(-4, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.08, 0.08, 0.08))
