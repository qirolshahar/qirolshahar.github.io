class_name Compass
extends Control
## The compass strip across the top of the screen: the direction the camera looks, the four sides of the world
## named in Uzbek, a tick every 15 degrees, and a gold mark towards the current goal.

const W := 440.0
const H := 34.0
const SPAN := 120.0   ## degrees shown across the strip

var main: Node
var _heading := 0.0
var _goal = null
var _drawn := false


func setup(m: Node) -> void:
	main = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)


func _process(_dt: float) -> void:
	if main == null or main.cam == null:
		return
	var f: Vector3 = -main.cam.global_transform.basis.z
	var h := rad_to_deg(atan2(f.x, -f.z))
	var had = _goal
	_goal = null
	if main.missions and main.missions.has_method("goal_for_map"):
		var g = main.missions.goal_for_map()
		if g is Vector3:
			_goal = g
	# v117: drawn again only when the view turned (or there is a goal to point at)
	if _goal == null and had == null and _drawn and absf(wrapf(h - _heading, -180.0, 180.0)) < 0.06:
		return
	_drawn = true
	_heading = h
	queue_redraw()


func _x_of(deg: float) -> float:
	var d := wrapf(deg - _heading, -180.0, 180.0)
	return W * 0.5 + d / SPAN * W


func _draw() -> void:
	var font := get_theme_default_font()
	# a soft dark band that fades out at both ends
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 13:
		var t := float(i) / 12.0
		var a := 0.55 * (1.0 - pow(absf(t * 2.0 - 1.0), 3.0))
		pts.append(Vector2(t * W, 0))
		cols.append(Color(0.04, 0.05, 0.07, a))
	for i in range(12, -1, -1):
		var t := float(i) / 12.0
		var a := 0.55 * (1.0 - pow(absf(t * 2.0 - 1.0), 3.0))
		pts.append(Vector2(t * W, H))
		cols.append(Color(0.04, 0.05, 0.07, a))
	draw_polygon(pts, cols)
	var names := {0: "SHIMOL", 90: "SHARQ", 180: "JANUB", 270: "G'ARB"}
	for k in range(0, 360, 15):
		var x := _x_of(k)
		if x < 6.0 or x > W - 6.0:
			continue
		var fade := 1.0 - pow(absf(x / W * 2.0 - 1.0), 2.0)
		if names.has(k):
			var s: String = names[k]
			var fs := 16
			var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(x - tw * 0.5, 23), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(Hud.ACCENT.r, Hud.ACCENT.g, Hud.ACCENT.b, fade) if k == 0 else Color(1, 1, 1, fade))
		elif k % 45 == 0:
			draw_line(Vector2(x, 9), Vector2(x, 25), Color(1, 1, 1, 0.75 * fade), 2.0)
		else:
			draw_line(Vector2(x, 13), Vector2(x, 21), Color(1, 1, 1, 0.45 * fade), 1.5)
	# the goal
	if _goal != null and main.hero:
		var p: Vector3 = main.car.global_position if main.car else main.hero.global_position
		var d: Vector3 = (_goal as Vector3) - p
		var gx := _x_of(rad_to_deg(atan2(d.x, -d.z)))
		gx = clampf(gx, 8.0, W - 8.0)
		draw_colored_polygon(PackedVector2Array([Vector2(gx, H - 2), Vector2(gx - 6, H - 11), Vector2(gx + 6, H - 11)]), Hud.ACCENT)
	# the centre mark
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5, 4), Vector2(W * 0.5 - 5, -2), Vector2(W * 0.5 + 5, -2)]), Color(1, 1, 1, 0.9))
