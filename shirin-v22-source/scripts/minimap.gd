class_name Minimap
extends Control
## The round map in the bottom-left corner. It turns with the camera (what is ahead is up), draws the blocks,
## parks and roads straight from the city grid, and marks the jobs, the goal, the bank and shop, the police and
## the player. Drawn with a handful of rects per frame: no extra viewport, no render of the 3D city.

const R := 96.0                 ## radius in pixels
const PARK := Color(0.12, 0.37, 0.31)
const BLOCK := Color(0.13, 0.22, 0.27)
const ROAD := Color(0.46, 0.64, 0.69)
const LAND := Color(0.13, 0.28, 0.25)
const WATER := Color(0.25, 0.55, 0.75)

var main: Node
var district_tex: Texture2D
var metres_per_px := 1.6
var _inner: Control


func setup(m: Node) -> void:
	main = m
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://shirin/map22.dat")) == OK:
		district_tex = ImageTexture.create_from_image(img)
	custom_minimum_size = Vector2(R * 2.0, R * 2.0)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the round mask: this control draws a disc and clips its child to it
	clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_inner = Control.new()
	_inner.size = size
	_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.draw.connect(_draw_map)
	add_child(_inner)
	var ring := Control.new()
	ring.size = size
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(func():
		ring.draw_arc(Vector2(R, R), R - 1.5, 0.0, TAU, 64, Color(0.05, 0.06, 0.07, 0.9), 3.0, true)
		ring.draw_arc(Vector2(R, R), R - 4.0, 0.0, TAU, 64, Hud.ACCENT * Color(1, 1, 1, 0.55), 1.5, true)
		# north
		var n := _to_screen(Vector3(0, 0, -1e6), Vector3.ZERO)
		var dir := (n - Vector2(R, R)).normalized()
		var at := Vector2(R, R) + dir * (R - 12.0)
		ring.draw_circle(at, 9.0, Color(0.06, 0.07, 0.08, 0.95))
		ring.draw_string(ThemeDB.fallback_font, at + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1)))
	add_child(ring)


func _draw() -> void:
	draw_circle(Vector2(R, R), R, Color(1, 1, 1, 1))


var _heading := 0.0
var _centre := Vector3.ZERO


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
	_inner.queue_redraw()
	(get_child(1) as Control).queue_redraw()


## world point to map pixels: the camera's heading is up
func _to_screen(p: Vector3, c: Vector3) -> Vector2:
	var d := Vector2(p.x - c.x, p.z - c.z) / metres_per_px
	return Vector2(R, R) + d.rotated(-_heading)


func _draw_map() -> void:
	var c := _centre
	_inner.draw_rect(Rect2(Vector2.ZERO, size), LAND)
	# map space: translate so the player is at the centre, turn with the camera, scale metres to pixels
	_inner.draw_set_transform(Vector2(R, R), -_heading, Vector2.ONE / metres_per_px)
	var e := City.END + City.RH
	_inner.draw_rect(Rect2(-e - c.x, -e - c.z, 2.0 * e, 2.0 * e), ROAD)
	var rel: Relief = main.city.relief
	if rel:
		var off := Vector2(c.x, c.z)
		var rv := PackedVector2Array()
		for p in rel.river:
			rv.append(p - off)
		_inner.draw_polyline(rv, WATER, 26.0)
		for r in rel.ramps:
			_inner.draw_line(Vector2(r[0].x, r[0].z) - off, Vector2(r[1].x, r[1].z) - off, ROAD, Relief.CW)
		var rg := PackedVector2Array()
		for i in range(0, rel.ring.size(), 3):
			rg.append(Vector2(rel.ring[i].x, rel.ring[i].z) - off)
		rg.append(rg[0])
		_inner.draw_polyline(rg, ROAD, Relief.RW)
		var mr := PackedVector2Array()
		for i in range(0, rel.mtn.size(), 3):
			mr.append(Vector2(rel.mtn[i].x, rel.mtn[i].z) - off)
		if mr.size() > 1:
			_inner.draw_polyline(mr, ROAD, Relief.CW)
	var w := City.PITCH - 2.0 * City.RH
	var view := R * metres_per_px * 1.45
	for b in main.city.blocks:
		var x0: float = b.x0 - c.x
		var z0: float = b.z0 - c.z
		if x0 > view or z0 > view or x0 + w < -view or z0 + w < -view:
			continue
		var col := PARK if b.type == "park" or b.type == "stadium" else BLOCK
		_inner.draw_rect(Rect2(x0, z0, w, w), col)
		if b.type != "park" and b.type != "stadium":
			# lots: four buildings with a little courtyard between them
			_inner.draw_rect(Rect2(x0 + w * 0.5 - 1.5, z0, 3.0, w), col.darkened(0.12))
			_inner.draw_rect(Rect2(x0, z0 + w * 0.5 - 1.5, w, 3.0), col.darkened(0.12))
	if c.z < -1120 and district_tex:
		_inner.draw_texture(district_tex,Vector2(-1750-c.x,-3550-c.z))
	var offset := Vector2(c.x,c.z)
	var ink := Color("42ebcf")
	_inner.draw_line(Vector2(-270,-658)-offset,Vector2(-270,-2210)-offset,ROAD,12)
	if c.z > -2330.0:
		var turn := clampf(roundf(c.z/90.0)*90.0,-540,540)
		if c.z > -549.0 and absf(c.x+270)>11:
			_inner.draw_line(Vector2(c.x,turn)-offset,Vector2(-270,turn)-offset,ink,4.5)
		_inner.draw_line(Vector2(-270,turn)-offset,Vector2(-270,-2285)-offset,ink,4.5)
	# landmarks
	for lm in main.city.landmarks:
		var p: Vector3 = lm - c
		_inner.draw_circle(Vector2(p.x, p.z), 9.0 * metres_per_px / 1.6, Color(0.18, 0.62, 0.78))
	_inner.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# places you can go in
	for pl in main.interiors.places:
		var at := _to_screen((pl.root as Node3D).global_position, c)
		var ic: Array = {"bank": [Color(0.95, 0.78, 0.3), "B"], "cafe": [Color(0.9, 0.5, 0.3), "K"],
			"restaurant": [Color(0.4, 0.65, 0.95), "R"], "clothes": [Color(0.85, 0.45, 0.85), "Y"],
			"home": [Color(0.3, 0.85, 0.95), "U"], "podyezd": [Color(0.85, 0.72, 0.5), "P"]}.get(pl.kind, [Color(0.4, 0.85, 0.55), "D"])
		_icon(at, ic[0], ic[1])
	# the lookout at the top of the mountain road
	var rl: Relief = main.city.relief
	if rl and rl.mtn.size() > 1:
		_icon(_to_screen(rl.mtn[rl.mtn.size() - 1], c), Color(0.75, 0.55, 0.95), "C")
	# jobs and the goal
	for s in main.missions.starts_for_map():
		_pin(_to_screen(s, c), Color(1.0, 0.82, 0.2))
	var g: Variant = main.missions.goal_for_map()
	if g != null:
		_pin(_to_screen(g, c), Color(0.3, 0.75, 1.0), true)
	# The testing gate is a persistent marker, kept on the rim off-screen.
	if is_instance_valid(main.crash_gate):
		var gate := _to_screen(main.crash_gate.global_position, c)
		var ray := gate - Vector2(R, R)
		if ray.length() > R - 16.0:
			gate = Vector2(R, R) + ray.normalized() * (R - 16.0)
		_icon(gate, Color("f0a73d"), "T")
	var entry := Vector3(-270,0,-2285)
	if c.z> -549 and absf(c.x+270)>11:
		entry.z=clampf(roundf(c.z/90.0)*90.0,-540,540)
	var route_tip := _to_screen(entry,c)-Vector2(R,R)
	_icon(Vector2(R,R)+route_tip.limit_length(R-15),ink,"S")
	# the police
	for u in main.police.units:
		var pc: Node3D = u.car
		if is_instance_valid(pc):
			var at := _to_screen(pc.global_position, c)
			if at.distance_to(Vector2(R, R)) < R - 4.0:
				_inner.draw_circle(at, 4.0, Color(0.95, 0.2, 0.2) if int(main._time * 4.0) % 2 == 0 else Color(0.25, 0.45, 1.0))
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
	_inner.draw_colored_polygon(PackedVector2Array([tip, r, m, l]), Color(0.05, 0.05, 0.05))
	var s := 0.7
	var tip2 := Vector2(R, R) + Vector2(0, -9 * s).rotated(a)
	_inner.draw_colored_polygon(PackedVector2Array([tip2, Vector2(R, R) + Vector2(5 * s, 6 * s).rotated(a),
		Vector2(R, R) + Vector2(0, 3 * s).rotated(a), Vector2(R, R) + Vector2(-5 * s, 6 * s).rotated(a)]), Color(1, 1, 1))


## a marker that stays on the rim when its place is off the map
func _pin(at: Vector2, col: Color, big := false) -> void:
	var d := at - Vector2(R, R)
	var lim := R - 9.0
	if d.length() > lim:
		at = Vector2(R, R) + d.normalized() * lim
	var rad := 6.5 if big else 5.0
	_inner.draw_circle(at, rad + 1.5, Color(0, 0, 0, 0.8))
	_inner.draw_circle(at, rad, col)


func _icon(at: Vector2, col: Color, letter: String) -> void:
	if at.distance_to(Vector2(R, R)) > R - 8.0:
		return
	_inner.draw_circle(at, 8.0, Color(0, 0, 0, 0.8))
	_inner.draw_circle(at, 6.5, col)
	_inner.draw_string(ThemeDB.fallback_font, at + Vector2(-4, 4.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.08, 0.08, 0.08))
