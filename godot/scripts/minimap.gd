extends Control
## Compact GTA-style local map. Roads, park blocks, traffic and the player's heading are drawn in world space.

var game: Node
var _refresh := 0.0
const MAP_SIZE := 172.0
const SCALE := 0.58
const RANGE_M := MAP_SIZE / SCALE * 0.5


func setup(m: Node) -> void:
	game = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(MAP_SIZE, MAP_SIZE)


func _process(dt: float) -> void:
	_refresh -= dt
	if _refresh <= 0.0:
		_refresh = 0.12
		queue_redraw()


func _world_to_map(p: Vector3, center: Vector3) -> Vector2:
	return size * 0.5 + Vector2(p.x - center.x, p.z - center.z) * SCALE


func _draw() -> void:
	if game == null or game.city == null:
		return
	var center: Vector3 = game.car.global_position if game.car else game.hero.global_position
	var half := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.055, 0.07, 0.86), true, true, 8.0)
	# Park blocks are visible as green squares beneath the road grid.
	for b in game.city.blocks:
		if b.type != "park" and b.type != "stadium":
			continue
		var p := _world_to_map(Vector3(b.x0 + 36.0, 0, b.z0 + 36.0), center)
		var w := 72.0 * SCALE
		draw_rect(Rect2(p - Vector2(w, w) * 0.5, Vector2(w, w)), Color(0.12, 0.27, 0.18, 0.9), true)
	# A five-by-five local street grid, with sidewalks and subtle centre markings.
	var gx := int(round((center.x - City.ORG) / City.PITCH))
	var gz := int(round((center.z - City.ORG) / City.PITCH))
	for k in range(-3, 4):
		var wx := City.gl(gx + k)
		var wz := City.gl(gz + k)
		var px := half.x + (wx - center.x) * SCALE
		var py := half.y + (wz - center.z) * SCALE
		if px > -12.0 and px < size.x + 12.0:
			draw_line(Vector2(px, 0), Vector2(px, size.y), Color(0.48, 0.53, 0.56, 0.95), 9.5, true)
			draw_line(Vector2(px, 0), Vector2(px, size.y), Color(0.82, 0.78, 0.65, 0.55), 0.8, true)
		if py > -12.0 and py < size.y + 12.0:
			draw_line(Vector2(0, py), Vector2(size.x, py), Color(0.48, 0.53, 0.56, 0.95), 9.5, true)
			draw_line(Vector2(0, py), Vector2(size.x, py), Color(0.82, 0.78, 0.65, 0.55), 0.8, true)
	# Traffic dots, culled outside the map.
	if game.traffic:
		for t in game.traffic.cars:
			if not t.visible:
				continue
			var q := _world_to_map(t.where, center)
			if Rect2(Vector2.ZERO, size).has_point(q):
				draw_circle(q, 2.1, Color("f2b45b"))
		# pedestrians as tiny pale dots
		for p in game.traffic.peds:
			if not p.visible:
				continue
			var q := _world_to_map(p.position, center)
			if Rect2(Vector2.ZERO, size).has_point(q):
				draw_circle(q, 1.2, Color("d8e0d8"))
	# Player arrow points in the direction of travel / camera.
	var yaw: float = game.car.global_rotation.y if game.car else game.cam_yaw
	var fwd := Vector2(sin(yaw), cos(yaw))
	var right := Vector2(fwd.y, -fwd.x)
	var tip := half + fwd * 8.0
	var rear := half - fwd * 5.0
	draw_colored_polygon(PackedVector2Array([tip, rear + right * 4.5, rear - right * 4.5]), Color("fff1cf"))
	draw_arc(half, 7.0, 0.0, TAU, 28, Color("101820"), 2.0, true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.78, 0.76, 0.65), false, true, 1.2)
