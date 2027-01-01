class_name Guide
extends Node3D
## v139: shows the way. The player taps a place on the big map (CityMap) and from then on a coloured band with arrows lies on
## the street all the way there, a light column stands over the place, the small map draws the same line and a panel says how
## far the next turn is, into which street, and how far it still is. A job's goal gets the same help.

const COL := Color(0.62, 0.26, 1.0)          ## the player's own mark (violet: no lamp, sign or street mark in the city has it)
const JOB := Color(0.12, 0.62, 1.0)          ## a job's goal
const HALF := 0.95                           ## half the band's width
const STEP := 3.0

var main: Node
var own: Variant = null                      ## Vector3: the mark the player set
var own_name := ""
var target: Variant = null                   ## where the way leads now
var pts := PackedVector3Array()              ## the way, a point every few metres
var cum := PackedFloat32Array()
var turns: Array = []                        ## [metres along, how far it turns (+ right), the street's name]
var left := 0.0                              ## metres still to go
var gone := 0.0                              ## metres along
var _i := 0                                  ## where on the way the player is
var _band: MeshInstance3D
var _mat: ShaderMaterial
var _post: MeshInstance3D
var _post_mat: ShaderMaterial
var _tick := 0.0
var _again := 0.0
var _back := 0.0
var _panel: PanelContainer
var _arrow: Control
var _far: Label
var _name: Label
var _rest: Label
var _bend := 0.0
var _turned := false                         ## facing the wrong way


func setup(m: Node, layer: CanvasLayer) -> void:
	main = m
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/guide.gdshader")
	_mat.render_priority = 2
	_band = MeshInstance3D.new()
	_band.material_override = _mat
	_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_band)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://shaders/guidepost.gdshader")
	var c := CylinderMesh.new()
	c.top_radius = 1.5
	c.bottom_radius = 1.5
	c.height = 60.0
	c.radial_segments = 20
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	_post = MeshInstance3D.new()
	_post.mesh = c
	_post.material_override = _post_mat
	_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_post.visible = false
	add_child(_post)
	_panel = Hud.panel(12, 12)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.position = Vector2(22, -51 - Minimap.R * 1.52 - 70)
	_panel.custom_minimum_size = Vector2(Minimap.R * 1.52, 58)
	layer.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)
	_arrow = Control.new()
	_arrow.custom_minimum_size = Vector2(40, 44)
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	row.add_child(_arrow)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	row.add_child(col)
	_far = Hud.label(22, Hud.TEXT)
	col.add_child(_far)
	_name = Hud.label(14, Hud.TEXT)
	col.add_child(_name)
	_rest = Hud.label(13, Hud.MUTED)
	col.add_child(_rest)
	_panel.visible = false


## the player's mark; null takes it away
func mark(p: Variant, title := "") -> void:
	own = p
	own_name = title
	_aim()


func colour() -> Color:
	return COL if own != null else JOB


func _where() -> Vector3:
	return main.car.global_position if main.car else main.hero.global_position


func _facing() -> Vector3:
	return main.car.global_transform.basis.z if main.car else Vector3.ZERO


## chooses where the way leads and works it out
func _aim() -> void:
	var g: Variant = own
	if g == null and main.missions:
		g = main.missions.goal_for_map()
	target = g
	_i = 0
	_again = 0.0
	_back = 0.0
	turns = []
	if g == null:
		pts = PackedVector3Array()
		cum = PackedFloat32Array()
		_band.mesh = null
		_post.visible = false
		_panel.visible = false
		return
	var here := _where()
	pts = _way_to(here, g)
	cum = PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	_lay()
	_post.visible = own != null
	_post.position = (g as Vector3) + Vector3(0, City.walk_y(g.x, g.z) + 30.0 - (g as Vector3).y, 0)
	for m: ShaderMaterial in [_mat, _post_mat]:
		m.set_shader_parameter("tint", colour())
	_follow()


# ---------------------------------------------------------------- the way
func _in_hills(p: Vector3) -> bool:
	return main.hills != null and p.z < City.Z0 and MountainRoad.beyond_city(p)


func _way_to(from: Vector3, to: Vector3) -> PackedVector3Array:
	var o := PackedVector3Array()
	turns = []
	var a := _in_hills(from)
	var b := _in_hills(to)
	if a and b:
		return _hill(main.hills.place(from), main.hills.place(to))
	var gate: Vector3 = main.city.gates.mountain.origin if main.city.gates.has("mountain") else to
	if a:
		o = _hill(main.hills.place(from), main.hills.place(main.hills.climb.at(0.0)))
		o.append_array(_streets(gate, to, Vector3.ZERO, o[-1].y if not o.is_empty() else INF))
		return o
	o = _streets(from, gate if b else to, _facing(), from.y)
	if b:
		o.append_array(_hill(main.hills.place(main.hills.climb.at(0.0)), main.hills.place(to)))
	return o


## along the mountain's roads
func _hill(a: MountainRoad.Spot, b: MountainRoad.Spot) -> PackedVector3Array:
	var o := PackedVector3Array()
	var h: MountainRoad = main.hills
	var legs: Array = [[a.way, a.s, b.way, b.s]]
	if a.way != b.way:
		legs = [[a.way, a.s, a.way, h.climb.length if a.way == h.climb else h.join], [b.way, h.climb.length if b.way == h.climb else h.join, b.way, b.s]]
	for l: Array in legs:
		var w: MountainRoad.Way = l[0]
		var g: float = w.gap(l[1], l[3])
		var n := maxi(1, int(absf(g) / STEP))
		for k in n + 1:
			o.append(w.at(float(l[1]) + g * k / n, w.wide(float(l[1]) + g * k / n) * 0.45 * signf(g)) + Vector3(0, 0.07, 0))
	return o


## along the city's streets, in the lane one drives in; where one street goes over into the next, a round bend
func _streets(from: Vector3, to: Vector3, heading: Vector3, y0: float) -> PackedVector3Array:
	var net: RoadNet = main.city.net
	var o := PackedVector2Array()
	var out := PackedVector3Array()
	var a_ := net.any_edge(from)
	if heading != Vector3.ZERO:
		var h := net.nearest_edge(from, 60.0, heading, true)
		a_ = h if not h.is_empty() else a_
	var b_ := net.any_edge(to)
	if a_.is_empty() or b_.is_empty():
		return out
	var r := net._search(a_, b_, to, heading, false, true)
	if r.is_empty():
		return out
	var joins: Array = []                    # [index of the point where it turns, angle, name]
	for k in r.size():
		var e := net.edges[r[k]]
		var s0 := RoadNet._closest(e.pts, e.cum, Vector2(from.x, from.z)).x if k == 0 else 0.0
		var s1 := RoadNet._closest(e.pts, e.cum, Vector2(to.x, to.z)).x if k == r.size() - 1 else e.length
		var lane: float = e.lanes[(e.lanes.size() - 1) / 2] if not e.lanes.is_empty() else 0.0
		if k == r.size() - 1 and s1 < s0:
			s0 = s1
		if k > 0:
			var a := o[-1]
			var da := net.way(r[k - 1], net.edges[r[k - 1]].length)
			var b := net.at(r[k], s0, lane)
			var db := net.way(r[k], s0)
			var bend := da.angle_to(db)
			joins.append([o.size() - 1, bend, e.name])
			var c := (a + b) * 0.5
			if absf(bend) > 0.2 and absf(bend) < 2.6:
				var x: Variant = Geometry2D.line_intersects_line(a, da, b, db)
				if x != null and (x as Vector2).distance_to(c) < a.distance_to(b) * 1.2 + 2.0:
					c = x
			var n := maxi(2, int(a.distance_to(b) / 1.5))
			for i in range(1, n):
				var t := float(i) / n
				o.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
		var n := maxi(1, int((s1 - s0) / STEP))
		for i in n + 1:
			o.append(net.at(r[k], lerpf(s0, s1, float(i) / n), lane))
	_ease(o, joins)
	var y := y0
	for p in o:
		y = City.hy(p.x, p.y, y)
		out.append(Vector3(p.x, y + 0.07, p.y))
	var c := 0.0
	var at := PackedFloat32Array([0.0])
	for i in range(1, out.size()):
		c += out[i].distance_to(out[i - 1])
		at.append(c)
	for j: Array in joins:
		var n: String = String(j[2]).replace("'", "ʻ").replace("‘", "ʻ")
		if absf(j[1]) > 0.5:
			turns.append([at[j[0]], j[1], n])
	return out


## where one street goes over into the next with its lanes a few metres to the side, the way slides across instead of jumping
func _ease(o: PackedVector2Array, joins: Array) -> void:
	var raw := o.duplicate()
	var s := PackedFloat32Array([0.0])
	for i in range(1, raw.size()):
		s.append(s[i - 1] + raw[i].distance_to(raw[i - 1]))
	for j: Array in joins:
		if absf(j[1]) > 0.5:
			continue
		var m := s[mini(int(j[0]) + 1, s.size() - 1)]
		var i := int(j[0])
		while i > 1 and m - s[i - 1] < 22.0:
			i -= 1
		while i < raw.size() - 1 and s[i] - m < 22.0:
			var r := minf(13.0, minf(s[i], s[-1] - s[i]))
			var sum := Vector2.ZERO
			var all := 0.0
			for d: int in [-1, 1]:
				var k := i if d < 0 else i + 1
				while k >= 0 and k < raw.size() and absf(s[k] - s[i]) < r:
					var w := (1.0 - absf(s[k] - s[i]) / r) * (s[mini(k + 1, s.size() - 1)] - s[maxi(k - 1, 0)] + 0.01)
					sum += raw[k] * w
					all += w
					k += d
			if all > 0.0:
				o[i] = sum / all
			i += 1


# ---------------------------------------------------------------- the band on the street
func _lay() -> void:
	if pts.size() < 2:
		_band.mesh = null
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in pts.size():
		var d := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var r := Vector3(-d.z, 0, d.x).normalized() * HALF
		v.append_array([pts[i] - r, pts[i] + r])
		uv.append_array([Vector2(-1, cum[i]), Vector2(1, cum[i])])
		if i > 0:
			var k := i * 2
			ix.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_band.mesh = m
	_mat.set_shader_parameter("total", cum[-1])


func _process(dt: float) -> void:
	if main == null or main.city == null or main.city.net == null:
		return
	_tick -= dt
	_again -= dt
	if target != null and not pts.is_empty():
		_mat.set_shader_parameter("here", gone)
	if _tick > 0.0:
		return
	_tick = 0.15
	if own == null:
		var g: Variant = main.missions.goal_for_map() if main.missions else null
		if (g == null) != (target == null) or g != null and (g as Vector3).distance_to(target) > 3.0:
			_aim()
	if target != null:
		_follow()


## where on the way the player is; off it, a new way is worked out
func _follow() -> void:
	var p := _where()
	var close := Vector2(p.x - target.x, p.z - target.z).length()
	if own != null and close < (14.0 if main.car else 6.0):
		main.show_msg("Yetib keldingiz" + (": " + own_name if own_name != "" else ""))
		mark(null)
		return
	if pts.size() < 2:
		left = close
		_say(close, "", 0.0)
		if _again <= 0.0:
			_again = 3.0
			pts = _way_to(p, target)
			if pts.size() >= 2:
				_aim()
		return
	var best := 1e18
	var q := Vector2(p.x, p.z)
	var lo := maxi(1, _i - 8)
	var hi := mini(pts.size() - 1, _i + 40)
	for i in range(lo, hi + 1):
		var a := Vector2(pts[i - 1].x, pts[i - 1].z)
		var b := Vector2(pts[i].x, pts[i].z)
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var d := c.distance_squared_to(q)
		if d < best:
			best = d
			_i = i
			gone = cum[i - 1] + a.distance_to(c)
	left = maxf(cum[-1] - gone, 0.0)
	var f := _facing()
	var along := pts[_i] - pts[_i - 1]
	_turned = main.car and main.car.linear_velocity.length() > 3.0 and Vector2(f.x, f.z).dot(Vector2(along.x, along.z).normalized()) < -0.3
	_back = _back + 0.15 if _turned else 0.0
	if (sqrt(best) > (26.0 if main.car else 45.0) or _back > 2.5) and _again <= 0.0:
		_aim()
		_again = 3.0
		return
	var to := left
	var name := own_name
	_bend = 0.0
	for t: Array in turns:
		if float(t[0]) > gone + 2.0:
			to = float(t[0]) - gone
			name = t[2]
			_bend = t[1]
			break
	_say(to, name, left)


static func metres(d: float) -> String:
	if d < 1000.0:
		return "%d m" % (int(round(d / 10.0)) * 10 if d > 30.0 else int(round(d)))
	return ("%.1f km" % (d / 1000.0)).replace(".", ",")


func _say(to: float, name: String, rest: float) -> void:
	_panel.visible = main.menu == null or not main.menu.visible
	_far.text = metres(to)
	_name.text = name if name.length() < 25 else name.substr(0, 23) + "…"
	_name.visible = name != ""
	_rest.text = "manzilgacha " + metres(rest)
	_rest.visible = rest > 0.0
	_panel.reset_size()
	_panel.position.y = -51.0 - Minimap.R * 1.52 - _panel.size.y - 8.0 + _screen_y()
	_arrow.queue_redraw()


func _screen_y() -> float:
	return get_viewport().get_visible_rect().size.y


func _draw_arrow() -> void:
	var c := colour()
	var w := 7.0
	var o := Vector2(20, 22)
	var a := clampf(_bend, -2.7, 2.7)
	var from := o + Vector2(0, 19)
	var mid := o + Vector2(0, 2)
	var d := Vector2(0, -1).rotated(a)
	var tip := mid + d * 15.0
	_arrow.draw_line(from, mid, c, w, true)
	_arrow.draw_circle(mid, w * 0.5, c)
	_arrow.draw_line(mid, tip, c, w, true)
	var s := Vector2(-d.y, d.x)
	_arrow.draw_colored_polygon(PackedVector2Array([tip + d * 9.0, tip + s * 10.0, tip - s * 10.0]), c)
