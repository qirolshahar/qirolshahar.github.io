extends CanvasLayer
## v120: the phone's touch controls. Left half: a stick that appears where the thumb lands (walk, pushed to the edge:
## run; in a car: steer, and forward/back as gas/brake). Right half: drag to turn the camera. Round buttons on the right
## send the same keys as the PC (F, E, Q, C, H, R, Esc, space), so every hint in the game that names a key matches the
## letter on its button. Touches that Android also reports as a mouse are swallowed here while playing, so a finger
## never fires a gun or turns the camera by accident; when the menu is open they go through to its buttons.

var main: Node
var looking := false              ## a finger is turning the camera (main keeps the car camera from easing back)

var _pad: Control
var _busy_ms := -10000
var _stick_id := -1
var _stick_from := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _stick := Vector2.ZERO        ## -1..1, y down
var _look_id := -1
var _held := {}                   ## touch index -> button id
var _down := {}                   ## button id -> true while held
var _pressed := {}                ## actions this script pressed, so it only lets go of its own
var _aim := false
var _in_car := false

## id, label, kind (key / action / fire / aim), what, place in units from the bottom-right (x left, y up), radius;
## the menu button's place is from the bottom-left
const FOOT := [
	["jump", "SAKRASH", "action", "jump", Vector2(1.7, 1.7), 1.0],
	["fire", "MUSHT", "fire", "", Vector2(3.9, 1.3), 0.85],
	["enter", "F\nMASHINA", "key", KEY_F, Vector2(3.5, 3.5), 0.7],
	["aim", "NISHON", "aim", "", Vector2(1.5, 4.0), 0.68],
	["use", "E\nAMAL", "key", KEY_E, Vector2(5.6, 2.6), 0.62],
	["gun", "Q\nQUROL", "key", KEY_Q, Vector2(1.3, 5.8), 0.55],
	["reload", "R", "key", KEY_R, Vector2(2.6, 5.8), 0.45],
]
const CAR := [
	["gas", "GAZ", "action", "move_fwd", Vector2(1.7, 1.8), 1.05],
	["brake", "TORMOZ", "action", "move_back", Vector2(4.0, 1.3), 0.85],
	["hand", "QO'L\nTORMOZ", "action", "handbrake", Vector2(1.5, 4.2), 0.68],
	["exit", "F\nCHIQISH", "key", KEY_F, Vector2(3.6, 3.6), 0.68],
	["engine", "E", "key", KEY_E, Vector2(5.6, 2.6), 0.5],
	["horn", "H\nSIGNAL", "key", KEY_H, Vector2(1.3, 5.8), 0.5],
	["view", "C\nKAMERA", "key", KEY_C, Vector2(2.6, 5.8), 0.5],
	["radio", "R\nRADIO", "key", KEY_R, Vector2(3.9, 5.8), 0.5],
]
const MENU := ["menu", "MENYU", "key", KEY_ESCAPE, Vector2(0.9, 9.0), 0.5]


class Pad extends Control:
	var t: Node
	func _draw() -> void:
		t._paint(self)


func setup(m: Node) -> void:
	main = m
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Pad.new()
	_pad.t = self
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pad)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--touchshot="):
			_shot_test.call_deferred(a.substr(12))


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _unit() -> float:
	return _size().y / 10.0


func _buttons() -> Array:
	var b: Array = (CAR if _in_car else FOOT).duplicate()
	b.append(MENU)
	if main.online and main.online.on():
		b.append(["mic", "OVOZ", "key", KEY_V, Vector2(7.2, 2.6), 0.5])
		b.append(["chat", "YOZISH", "key", KEY_T, Vector2(7.2, 3.9), 0.5])
	return b


func _center(b: Array) -> Vector2:
	var s := _size()
	var u := _unit()
	var at: Vector2 = b[4]
	if b[0] == "menu":
		return Vector2(at.x * u, s.y - at.y * u)        # the top-left corner, clear of the money and clock
	return Vector2(s.x - at.x * u, s.y - at.y * u)


func _blocked() -> bool:
	return main == null or (main.menu != null and main.menu.visible) or get_tree().paused


func _process(_dt: float) -> void:
	if main == null:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var car_now: bool = main.car != null
	if car_now != _in_car:
		_let_go()
		_in_car = car_now
	if _blocked():
		_let_go()
		_pad.visible = false
		return
	_pad.visible = true
	_apply()
	_pad.queue_redraw()


func _input(e: InputEvent) -> void:
	if main == null:
		return
	if _blocked():
		return            # the menu's buttons get the touches (as a mouse)
	if e is InputEventMouseButton or e is InputEventMouseMotion:
		if e.device == InputEvent.DEVICE_ID_EMULATION:
			get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch_down(e.index, e.position)
		else:
			_touch_up(e.index)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_touch_drag(e.index, e.position, e.relative)
		get_viewport().set_input_as_handled()


## v169: a thumb played just now: what Android takes for a Back swipe was meant for the stick or the look
func busy_lately() -> bool:
	return Time.get_ticks_msec() - _busy_ms < 700


func _touch_down(i: int, p: Vector2) -> void:
	_busy_ms = Time.get_ticks_msec()
	var u := _unit()
	var best: Array = []
	var best_d := INF
	for b in _buttons():
		var d := p.distance_to(_center(b))
		if d < float(b[5]) * u * 1.15 and d < best_d:
			best = b
			best_d = d
	if not best.is_empty():
		_held[i] = best[0]
		_press(best, true)
		return
	if main.minimap and main.minimap.is_visible_in_tree() and Rect2(main.minimap.global_position, Vector2.ONE * Minimap.R * 1.52).has_point(p):
		main.citymap.open.call_deferred()             # v139: a tap on the small map opens the big one
		return
	if p.x < _size().x * 0.45:
		if _stick_id < 0:
			_stick_id = i
			_stick_from = p
			_stick_at = p
			_stick = Vector2.ZERO
	elif _look_id < 0:
		_look_id = i
		looking = true


func _touch_drag(i: int, p: Vector2, rel: Vector2) -> void:
	_busy_ms = Time.get_ticks_msec()
	if i == _stick_id:
		var r := _unit() * 1.1
		var d := p - _stick_from
		if d.length() > r:
			_stick_from = p - d.normalized() * r       # the stick's base follows the thumb
			d = p - _stick_from
		_stick_at = p
		_stick = d / r
	elif i == _look_id:
		main.touch_look(rel)


func _touch_up(i: int) -> void:
	_busy_ms = Time.get_ticks_msec()
	if i == _stick_id:
		_stick_id = -1
		_stick = Vector2.ZERO
	elif i == _look_id:
		_look_id = -1
		looking = false
	elif _held.has(i):
		var id: String = _held[i]
		_held.erase(i)
		for b in _buttons():
			if b[0] == id:
				_press(b, false)


func _press(b: Array, on: bool) -> void:
	var id: String = b[0]
	if on:
		_down[id] = true
	else:
		_down.erase(id)
	match String(b[2]):
		"key":
			var e := InputEventKey.new()
			e.physical_keycode = b[3]
			e.keycode = b[3]
			e.pressed = on
			Input.parse_input_event(e)
		"action":
			pass                # held state is applied every frame in _apply()
		"fire":
			if main.arsenal and main.arsenal.kind > 0:
				main.arsenal.force_fire = on
			elif main.fists:
				main.fists.force_punch = on
			if not on:
				if main.arsenal:
					main.arsenal.force_fire = false
				if main.fists:
					main.fists.force_punch = false
		"aim":
			if on:
				_aim = not _aim
				if main.arsenal:
					main.arsenal.force_aim = _aim and main.arsenal.kind > 0


func _axis(a: String, s: float) -> void:
	if s > 0.12:
		Input.action_press(a, clampf(s, 0.0, 1.0))
		_pressed[a] = true
	elif _pressed.has(a):
		Input.action_release(a)
		_pressed.erase(a)


func _apply() -> void:
	var v := _stick
	var gas := 1.0 if _down.has("gas") else 0.0
	var brake := 1.0 if _down.has("brake") else 0.0
	_axis("move_right", maxf(v.x, 0.0))
	_axis("move_left", maxf(-v.x, 0.0))
	_axis("move_fwd", maxf(maxf(-v.y, 0.0), gas))
	_axis("move_back", maxf(maxf(v.y, 0.0), brake))
	_axis("sprint", 1.0 if not _in_car and v.length() > 0.92 else 0.0)
	_axis("jump", 1.0 if _down.has("jump") else 0.0)
	_axis("handbrake", 1.0 if _down.has("hand") else 0.0)
	if main.arsenal and main.arsenal.kind == 0 and _aim:
		_aim = false
		main.arsenal.force_aim = false


## lets go of everything this script holds (the menu opened, the player got into or out of a car)
func _let_go() -> void:
	for i in _held.keys():
		_touch_up(i)
	_held.clear()
	_down.clear()
	for a in _pressed.keys():
		Input.action_release(a)
	_pressed.clear()
	_stick_id = -1
	_stick = Vector2.ZERO
	_look_id = -1
	looking = false
	if main and main.arsenal:
		main.arsenal.force_fire = false
	if main and main.fists:
		main.fists.force_punch = false


func _paint(c: Control) -> void:
	var u := _unit()
	var font := ThemeDB.fallback_font
	var fs := int(u * 0.3)
	# the stick: where the thumb is, or a faint ring where it usually goes
	if _stick_id >= 0:
		c.draw_circle(_stick_from, u * 1.1, Color(0, 0, 0, 0.22))
		c.draw_arc(_stick_from, u * 1.1, 0, TAU, 48, Color(1, 1, 1, 0.45), 2.0, true)
		c.draw_circle(_stick_from + _stick * u * 1.1, u * 0.45, Color(1, 1, 1, 0.5))
	else:
		var home := Vector2(u * 4.3, _size().y - u * 2.6)     # beside the map
		c.draw_arc(home, u * 1.1, 0, TAU, 48, Color(1, 1, 1, 0.18), 2.0, true)
		c.draw_circle(home, u * 0.45, Color(1, 1, 1, 0.14))
	for b in _buttons():
		var at := _center(b)
		var r: float = float(b[5]) * u
		var on: bool = _down.has(b[0]) or (b[0] == "aim" and _aim)
		c.draw_circle(at, r, Color(1, 1, 1, 0.38) if on else Color(0, 0, 0, 0.3))
		c.draw_arc(at, r, 0, TAU, 40, Color(1, 1, 1, 0.55), 2.0, true)
		var label: String = b[1]
		if b[0] == "fire" and main.arsenal and main.arsenal.kind > 0:
			label = "OTISH"
		var lines := label.split("\n")
		var size := fs if r > u * 0.55 else int(fs * 0.85)
		for k in lines.size():          # (the longest word keeps clear of the ring)
			size = mini(size, int(size * r * 1.68 / maxf(font.get_string_size(lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 1.0)))
		for k in lines.size():
			var y := at.y + (k - (lines.size() - 1) * 0.5) * size * 1.05 + size * 0.35
			c.draw_string(font, Vector2(at.x - r, y), lines[k], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size,
					Color(1, 1, 1, 0.92))


## check (-- --phone --touchshot=dir): a thumb on the stick walks the hero, a drag on the right turns the camera, the
## buttons are where they are drawn; leaves a picture of the screen with the thumb down and quits
func _shot_test(dir: String) -> void:
	while not bool(main.get("_played")):
		await get_tree().process_frame
	for f in 60:
		await get_tree().process_frame
	var u := _unit()
	var s := _size()
	var from: Vector3 = main.hero.global_position
	var yaw: float = main.cam_yaw
	var home := Vector2(u * 4.3, s.y - u * 2.6)
	_fake_touch(0, home, true)
	for f in 20:
		_fake_drag(0, home + Vector2(0, -u * 1.3 * (f + 1) / 20.0), Vector2(0, -u * 0.065))
		await get_tree().process_frame
	for f in 90:
		await get_tree().process_frame
	var walked: float = (main.hero.global_position - from).length()
	var look := Vector2(s.x * 0.62, s.y * 0.4)
	_fake_touch(1, look, true)
	for f in 20:
		_fake_drag(1, look + Vector2(8.0 * (f + 1), 0), Vector2(8, 0))
		await get_tree().process_frame
	var turned: float = absf(float(main.cam_yaw) - yaw)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join("touch.png"))
	_fake_touch(1, look, false)
	_fake_touch(0, home, false)
	for f in 5:
		await get_tree().process_frame
	var jump := _center(FOOT[0])
	_fake_touch(2, jump, true)
	await get_tree().process_frame
	var held := _down.has("jump")
	_fake_touch(2, jump, false)
	for f in 4:
		await get_tree().process_frame
	var let_go := _pressed.is_empty()
	# v169: the phone's Back right after a thumb does nothing; later it opens the menu, closes it, closes the map
	_busy_ms = Time.get_ticks_msec()
	var back: Array[bool] = [await _fake_back() and not main.menu.visible]
	await get_tree().create_timer(0.9).timeout
	back.append(await _fake_back() and main.menu.visible)
	back.append(await _fake_back() and not main.menu.visible)
	main.citymap.open()
	await get_tree().process_frame
	back.append(main.citymap.visible)
	back.append(await _fake_back() and not main.citymap.visible and not main.menu.visible)
	print("TOUCHTEST walked=%.1f turned=%.2f jump_button=%s released=%s back=%s size=%s" % [walked, turned, held, let_go, back, s])
	get_tree().quit(0 if walked > 1.0 and turned > 0.05 and held and let_go and not back.has(false) else 1)


func _fake_back() -> bool:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	for f in 4:
		await get_tree().process_frame
	return true


func _fake_touch(i: int, p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = on
	Input.parse_input_event(e)


func _fake_drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	e.relative = rel
	Input.parse_input_event(e)
