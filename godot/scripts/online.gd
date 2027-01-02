class_name Online
extends Node3D
## Playing together (v164: no codes, no rooms to pick): whoever starts the game is among those who play it now. The server
## fills a line of ten; who comes when it is full begins the next one. Everybody runs their own city; what goes between them is
## where they are, what they drive, what they shout and say. Voices carry five metres, as in life (online_voice.gd).

const CFG := "user://online.cfg"
const HALL := "umumiy"                            ## where everybody meets: the server counts it off in lines (umumiy, umumiy2, …)
const LINE := 10                                  ## players in a line
const COLS := [Color("4fc3f7"), Color("ffb74d"), Color("81c784"), Color("f06292"), Color("ba68c8"), Color("fff176"), Color("4db6ac"), Color("ff8a65"), Color("90a4ae")]
const HURTS := [12.0, 20.0, 15.0]                 ## bare hands, pistol, rifle: what a hit takes

var main: Node
var link: OnlineLink
var voice: OnlineVoice
var friends := {}                                 ## id -> Friend
var nick := ""
var live := true                                  ## among the others; the switch in the panel turns it off
var fights := true                                ## friends' bullets hurt me
var typing := false
var riding: Friend = null                         ## whose car I sit in
var _asked := {}
var _seq := 0
var _t := {}
var _since := 0.0
var _told := ""
var _ages := {}
var _hit_by := ""
var _hit_t := 0.0
var _mic_ask := 0.0
var _dist_was := 4.2
var _still := 0.0
# what is on the screen
var panel: PanelContainer
var _list: VBoxContainer
var _say: Label
var _in_nick: LineEdit
var _live_sw: CheckButton
var _rows: HBoxContainer                          ## the lines and how many play in each
var _lines := {}                                  ## line -> players, as the server told last
var _was_line := 0
var _wait_t := 2.0
var _alone := 0.0
var _lines_t := 0.0
var _mic_sw: CheckButton
var _log: VBoxContainer
var _write: LineEdit
var _sign: Control
var _who: Label
var _list_was := ""


func setup(m: Node) -> void:
	main = m
	name = "Online"
	process_mode = Node.PROCESS_MODE_ALWAYS
	link = OnlineLink.new()
	link.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(link)
	voice = OnlineVoice.new()
	add_child(voice)
	voice.out = _say_piece
	link.joined.connect(_joined)
	link.left.connect(_left)
	link.came.connect(_came)
	link.moved.connect(func(id: String, b: PackedByteArray) -> void:
		if friends.has(id):
			friends[id].take(b))
	link.heard.connect(func(id: String, b: PackedByteArray) -> void: voice.hear(id, b))
	var c := ConfigFile.new()
	c.load(CFG)
	nick = _clean_nick(String(c.get_value("me", "nick", "")))
	if nick == "":
		nick = "Oʻyinchi %d" % randi_range(10, 99)
	live = bool(c.get_value("me", "live", true))
	fights = bool(c.get_value("me", "fights", true))
	voice.loudness = clampf(float(c.get_value("me", "loud", 1.0)), 0.0, 2.0)
	_screen()


func _keep() -> void:
	var c := ConfigFile.new()
	c.set_value("me", "nick", nick)
	c.set_value("me", "live", live)
	c.set_value("me", "fights", fights)
	c.set_value("me", "loud", voice.loudness)
	c.save(CFG)


static func _clean_nick(s: String) -> String:
	var o := ""
	for ch in s.strip_edges():
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			o += ch
	return o.left(14)


func on() -> bool:
	return link != null and link.room != ""


## the line the player is in: 1, 2, 3 … (0: not there yet)
func line() -> int:
	return line_of(link.room) if on() else 0


static func line_of(room: String) -> int:
	if not room.begins_with("gd" + HALL):
		return 0
	var n := room.trim_prefix("gd" + HALL)
	return maxi(n.to_int(), 1) if n == "" or n.is_valid_int() else 0


## the game itself is running (not a test, nor a picture being taken): then it goes among the others by itself
func _by_itself() -> bool:
	if OS.get_environment("QS_SERVER") != "":
		return OS.get_environment("QS_AUTO") != ""
	return OS.has_feature("template") and not OS.has_environment("CI") and OS.get_cmdline_user_args().is_empty()


func _join_in(dt: float) -> void:
	if not live or main._warming or is_instance_valid(main._boot_cover) or not OnlineLink.possible() or not _by_itself():
		return
	if not on():
		_was_line = 0
		if not link.busy():
			_wait_t -= dt
			if _wait_t <= 0.0:
				_wait_t = 10.0
				enter(HALL)
		return
	var n := line()
	if n != _was_line:
		if n > 1 and _was_line == 0:
			_note("Oldingi liniya toʻla, siz %d-liniyadasiz" % n, Hud.ACCENT)
		elif n > 0:
			_note("Onlayn: %d-liniya" % n, Hud.ACCENT)
		_was_line = n
	# who is left alone in a later line goes back to where the others are
	_alone = _alone + dt if friends.is_empty() and n > 1 else 0.0
	if _alone > 60.0:
		_alone = 0.0
		enter(HALL)


func enter(room: String) -> void:
	_since = 0.0
	link.join(room)


func quit_room() -> void:
	leave_ride()
	if voice.mic_on:
		voice.switch_mic(false)
	link.leave()
	for id: String in friends.keys():
		_left(id)


func cars() -> Array:
	var out: Array = []
	for f: Friend in friends.values():
		if is_instance_valid(f.ride) and f.ride.visible:
			out.append(f.ride)
	return out


func colour(id: String) -> Color:
	return COLS[absi(id.hash()) % COLS.size()]


## [where, colour, name] of everybody, for the maps
func marks() -> Array:
	var out: Array = []
	for id: String in friends:
		var f: Friend = friends[id]
		if f.has:
			out.append([f.at, colour(id), f.nick])
	return out


# ---------------------------------------------------------------- what comes and goes
func _joined(id: String) -> void:
	var f := Friend.new()
	f.setup(main, id)
	add_child(f)
	friends[id] = f
	voice.give_mouth(id, f.skel_head())
	link.to_one(id, _about_me(true))


func _left(id: String) -> void:
	var f: Friend = friends.get(id)
	if f == null:
		return
	if riding == f:
		leave_ride()
	voice.take_mouth(id)
	friends.erase(id)
	_ages.erase(id)
	_note("%s oʻyindan chiqdi" % f.nick, Color(0.8, 0.82, 0.85))
	f.gone()


func _about_me(first := false) -> Dictionary:
	var c: Car = main.car
	var m := {"t": "me", "n": nick, "look": main.hero.look, "car": c.model_id if c else "", "paint": "", "dress": "", "with": riding.id if riding else ""}
	if c:
		m.paint = c.paint_color.to_html()
		m.dress = c.livery
	if first:
		m.hi = 1
		m.age = _since
	return m


func _came(id: String, m: Dictionary) -> void:
	var f: Friend = friends.get(id)
	if f == null:
		return
	match m.t:
		"me":
			f.nick = _clean_nick(String(m.get("n", "")))
			if f.nick == "":
				f.nick = "Oʻyinchi"
			if m.get("hi") == 1.0:
				_ages[id] = float(m.get("age", 0.0)) - _since
				_note("%s oʻyinga kirdi" % f.nick, colour(id))
				if main.sound:
					main._play("door_shut", main.hero.global_position)
			f.dress(String(m.get("look", "")))
			var p := String(m.get("paint", ""))
			f.set_car(String(m.get("car", "")), Color.html(p) if Color.html_is_valid(p) else Car.AS_MADE, String(m.get("dress", "")))
			f.with = String(m.get("with", "")).left(24)
		"chat":
			var s := String(m.get("s", "")).strip_edges().left(120)
			if s != "":
				_note("%s: %s" % [f.nick, s], colour(id))
		"shot":
			var b := _vec(m.get("b"))
			if f.has and b.is_finite() and not _often("shot" + id, 0.05):
				main.arsenal.shot_of(int(clampf(float(m.get("k", 1)), 1, 2)), f.arms.fire() if f.visible and f.gun else f.at + Vector3.UP * 1.4, b)
		"punch":
			f.fists.force_punch = f.visible
		"hit":
			if fights and not _often("hit" + id, 0.05) and main.police.health > 0.0 and f.at.distance_to(main.hero.global_position) < 320.0:
				_hit_by = id
				_hit_t = 6.0
				main.police.hurt(HURTS[int(clampf(float(m.get("k", 1)), 0, 2))])
		"down":
			_note("%s yiqildi" % f.nick if not m.get("by") is String or String(m.by) != link.me else "%s ni yiqitdingiz" % f.nick, Color(1.0, 0.62, 0.5))
		"horn":
			if f.has and not _often("horn" + id, 0.3):
				main._play("horn", f.at)
		"sky":
			# the one who has been here longest keeps the time of day and the traffic lights
			if _elder() == id:
				var h := float(m.get("h", -1.0))
				if main.time_mode == 0 and h >= 0.0 and h < 24.0 and absf(wrapf(h - main.daynight.hours, -12.0, 12.0)) > 0.05:
					main.daynight.hours = h
				var c := float(m.get("c", -1.0))
				if c >= 0.0 and c < 1.0e7 and absf(c - main.traffic.time) > 0.6:
					main.traffic.time = c


static func _vec(v: Variant) -> Vector3:
	if v is Array and v.size() == 3 and v.all(func(x: Variant) -> bool: return x is float or x is int):
		var p := Vector3(v[0], v[1], v[2])
		return p if p.length() < 50000.0 else Vector3.INF
	return Vector3.INF


func _often(k: String, gap: float) -> bool:
	var now := Time.get_ticks_msec() * 0.001
	if now - float(_t.get(k, -9.0)) < gap:
		return true
	_t[k] = now
	return false


func _elder() -> String:
	var best := ""
	var age := 0.0
	for id: String in _ages:
		if _ages[id] > age:
			age = _ages[id]
			best = id
	return best


# ---------------------------------------------------------------- what I do
func _physics_process(_dt: float) -> void:
	if friends.is_empty() or main == null or main.hero == null:
		return
	if riding:
		_sit()
	_seq += 1
	if _seq % 4 != 0:
		return
	var b := Friend.pack(main, _seq / 4, voice.speaking, riding != null)
	var mine := _where()
	for id: String in friends:
		var d: float = friends[id].at.distance_to(mine) if friends[id].has else 0.0
		# (across the town four a second are enough for the map)
		if d < 350.0 or _seq % 16 == 0:
			link.moved_to(id, b)


func _where() -> Vector3:
	return main.car.global_position if main.car else main.hero.global_position


func _process(dt: float) -> void:
	_since += dt
	_hit_t -= dt
	_join_in(dt)
	if panel.visible and link.possible():
		_lines_t -= dt
		if _lines_t <= 0.0:
			_lines_t = 5.0
			link.lines("gd" + HALL, func(o: Dictionary) -> void:
				_lines = {}
				for k: String in o:
					if line_of(k) > 0:
						_lines[line_of(k)] = int(o[k])
				_refresh())
	if _mic_ask > 0.0:
		_mic_ask -= dt
		if OS.get_granted_permissions().has("android.permission.RECORD_AUDIO"):
			_mic_ask = 0.0
			mic(true)
	if on() and not friends.is_empty():
		var now := JSON.stringify(_about_me())
		if now != _told:
			_told = now
			link.to_all(_about_me())
		if _elder() == "" and not _often("sky", 10.0):
			link.to_all({"t": "sky", "h": main.daynight.hours, "c": main.traffic.time})
		if not _often("seats", 0.4):
			_seats()
		var mine := _where()
		for id: String in friends:
			voice.set_distance(id, (friends[id].at + Vector3.UP).distance_to(mine + Vector3.UP) if friends[id].has else 99.0)
	_draw_screen(dt)


func _say_piece(b: PackedByteArray) -> void:
	var mine := _where()
	for id: String in friends:
		if friends[id].has and friends[id].at.distance_to(mine) < OnlineVoice.SEND:
			link.talk_to(id, b)


func mic(want: bool) -> void:
	if want and not voice.switch_mic(true):
		_mic_ask = 20.0
		main.show_msg("Mikrofonga ruxsat bering", 4.0)
		return
	if not want:
		voice.switch_mic(false)
	main.show_msg("Mikrofon yoqildi: 5 metr ichidagilar eshitadi" if want else "Mikrofon oʻchirildi", 2.5)
	if _mic_sw:
		_mic_sw.set_pressed_no_signal(want)


## a shot of mine: seen and heard by the others
func shot(kind: int, to: Vector3) -> void:
	if not friends.is_empty():
		link.to_all({"t": "shot", "k": kind, "b": [snappedf(to.x, 0.01), snappedf(to.y, 0.01), snappedf(to.z, 0.01)]})


## the friends' bodies, for a ray that is to pass them by
func bodies() -> Array:
	return friends.values().map(func(f: Friend) -> RID: return f.get_rid())


## whom the ray meets before max_t: {who, t} or nothing
func shoot(from: Vector3, dir: Vector3, max_t: float) -> Dictionary:
	var out := {}
	for f: Friend in friends.values():
		if not f.visible or f.flags & Friend.DEAD:
			continue
		var t := Arsenal._ray_capsule(from, dir, f.at + Vector3(0, 0.25, 0), f.at + Vector3(0, 1.55, 0), 0.3)
		if t >= 0.0 and t < max_t:
			max_t = t
			out = {"who": f, "t": t}
	return out


## a blow with the fist: the nearest friend before it gets it
func punch(at: Vector3, fwd: Vector3) -> bool:
	for f: Friend in friends.values():
		var d := f.at - at
		if f.visible and absf(d.y) < 1.2 and d.length() < 1.45 and d.dot(fwd) > 0.3 * d.length():
			hit(f, 0)
			main._play("punch", at + fwd * 0.8 + Vector3.UP * 1.4)
			return true
	return false


func swing() -> void:
	if not friends.is_empty():
		link.to_all({"t": "punch"})


func my_ride() -> TrafficCar:
	return riding.ride if is_instance_valid(riding) else null


func hit(f: Friend, kind: int) -> void:
	link.to_one(f.id, {"t": "hit", "k": kind})


func fell() -> void:
	if on():
		link.to_all({"t": "down", "by": _hit_by if _hit_t > 0.0 else ""})


func horn() -> void:
	if not friends.is_empty():
		link.to_all({"t": "horn"})


# ---------------------------------------------------------------- riding along
## a friend's car within reach whose seat beside the driver is free
func lift_near() -> Friend:
	if riding or main.car or friends.is_empty():
		return null
	var best: Friend = null
	var d := 3.4
	for f: Friend in friends.values():
		if is_instance_valid(f.ride) and f.flags & Friend.IN_CAR and f.pace.length() < 4.0 and not _taken(f.id):
			var q: float = f.at.distance_to(main.hero.global_position)
			if q < d + f.ride.length * 0.3:
				d = q
				best = f
	return best


func _taken(driver: String) -> bool:
	for o: Friend in friends.values():
		if o.with == driver:
			return true
	return false


func try_ride() -> bool:
	if riding:
		leave_ride()
		return true
	var f := lift_near()
	if f == null:
		return false
	riding = f
	main._cancel_entry()
	main.arsenal.stow(true)
	main.hero.hold = true
	main.hero.visible = false
	_dist_was = main.cam_dist
	main.cam_dist = 5.6
	main._play("door_shut", f.at)
	main.show_msg("%s bilan ketyapsiz  ·  F — tushish" % f.nick, 4.0)
	return true


func leave_ride() -> void:
	if riding == null:
		return
	var f := riding
	riding = null
	var h: Hero = main.hero
	h.visible = true
	h.hold = false
	main.arsenal.stow(false)
	main.cam_dist = _dist_was
	if is_instance_valid(f) and f.ride:
		# out on the right-hand side
		var at: Vector3 = f.at - f.ride.global_transform.basis.x * (f.ride.half_width + 0.75)
		h.global_position = at + Vector3.UP * 0.25
		h.velocity = Vector3.ZERO
		h.reset_physics_interpolation()
		main._play("door_shut", f.at)


func _sit() -> void:
	if not is_instance_valid(riding) or riding.ride == null or not riding.flags & Friend.IN_CAR:
		leave_ride()
		return
	main.hero.global_position = riding.at
	main.hero.velocity = Vector3.ZERO
	# the view swings in behind the car when the mouse rests
	_still = 0.0 if Input.get_last_mouse_velocity().length() > 5.0 or (main.touch and main.touch.get("looking")) else _still + get_physics_process_delta_time()
	if _still > 1.2 and riding.pace.length() > 2.0:
		main.cam_yaw = lerp_angle(main.cam_yaw, atan2(riding.ride._fwd.x, riding.ride._fwd.z) + PI, 0.03)


## whoever rides with somebody is seen on the seat beside them
func _seats() -> void:
	var want := {}
	for f: Friend in friends.values():
		if f.with == link.me and main.car:
			want[main.car] = f
		elif friends.has(f.with) and is_instance_valid(friends[f.with].ride):
			want[friends[f.with].ride] = f
	if riding and is_instance_valid(riding.ride):
		want[riding.ride] = null
	var all := cars()
	if main.car:
		all.append(main.car)
	for c: Node3D in all:
		var s := Sitter.of(c, "ride")
		if want.has(c) and s == null:
			var who: Friend = want[c]
			var sc := load("res://assets/people/%s.glb" % (who.look if who else main.hero.look)) as PackedScene
			if not Sitter.known(sc):
				sc = load("res://assets/people/rb_m05.glb") as PackedScene
			s = Sitter.put(c, c.model_id, c.floor_y if c is Car else 0.0, sc, "ride")
			if s:
				s.set_meta("friend", true)
		elif not want.has(c) and s and s.has_meta("friend"):
			s.leave()


## to a friend at once: the city is thirteen kilometres long
func go_to(id: String) -> void:
	var f: Friend = friends.get(id)
	if f == null or not f.has:
		return
	leave_ride()
	if main.car:
		main.car.linear_velocity = Vector3.ZERO
		main._toggle_car()
	var h: Hero = main.hero
	var side := Vector3(cos(f.yaw), 0, -sin(f.yaw)) * (2.6 if f.flags & Friend.IN_CAR else 1.3)
	h.global_position = f.at + side + Vector3.UP * 0.4
	h.velocity = Vector3.ZERO
	h.reset_physics_interpolation()
	main._show_menu(false)
	show_panel(false)


# ---------------------------------------------------------------- the screen
func _screen() -> void:
	var layer: CanvasLayer = main.hud_layer
	_log = VBoxContainer.new()
	_log.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_log)
	_write = LineEdit.new()
	_write.placeholder_text = "Yozing va Enter bosing"
	_write.max_length = 120
	_write.custom_minimum_size = Vector2(420, 40)
	_write.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_write.position.y += 30
	_write.visible = false
	_write.text_submitted.connect(func(s: String) -> void: _send_text(s))
	_write.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			_write.accept_event()
			_send_text(""))
	layer.add_child(_write)
	_sign = Control.new()
	_sign.custom_minimum_size = Vector2(46, 46)
	_sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 18)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.draw.connect(_draw_mic)
	_sign.visible = false
	layer.add_child(_sign)
	_who = Hud.label(16, Hud.TEXT, 5)
	_who.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 70)
	_who.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(_who)
	panel = PanelContainer.new()
	panel.theme = Hud.theme()
	panel.visible = false
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(panel)
	_fill_panel()
	link.changed.connect(_refresh)


func _row(into: Node, name_: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	into.add_child(h)
	var l := Label.new()
	l.text = name_
	l.custom_minimum_size = Vector2(130, 0)
	h.add_child(l)
	return h


func _button(into: Node, text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(act)
	into.add_child(b)
	return b


func _fill_panel() -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := Hud.label(26, Hud.ACCENT)
	head.text = "Onlayn oʻyin"
	box.add_child(head)
	var tip := Hud.label(15, Hud.MUTED)
	tip.text = "Oʻyinga kirgan hamma birga oʻynaydi, kod kerak emas. Bir liniyaga %d kishi sigʻadi,\ntoʻlsa keyingi liniya ochiladi. Yaqin turganlar bir-birini 5 metrgacha eshitadi." % LINE
	box.add_child(tip)
	var r := _row(box, "Ismingiz")
	_in_nick = LineEdit.new()
	_in_nick.text = nick
	_in_nick.max_length = 14
	_in_nick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_in_nick.text_changed.connect(func(s: String) -> void:
		if _clean_nick(s) != "":
			nick = _clean_nick(s)
			_keep())
	r.add_child(_in_nick)
	_live_sw = CheckButton.new()
	_live_sw.text = "Onlayn oʻynash"
	_live_sw.button_pressed = live
	_live_sw.toggled.connect(func(v: bool) -> void:
		live = v
		_keep()
		if v:
			_wait_t = 0.0
			if not on() and not link.busy():
				enter(HALL)
		else:
			quit_room()
			_was_line = 0
		_refresh())
	box.add_child(_live_sw)
	_rows = HBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	box.add_child(_rows)
	_say = Hud.label(16, Hud.TILE)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_say)
	_list = VBoxContainer.new()
	box.add_child(_list)
	_mic_sw = CheckButton.new()
	_mic_sw.text = "Mikrofon (V)"
	_mic_sw.toggled.connect(func(v: bool) -> void: mic(v))
	box.add_child(_mic_sw)
	r = _row(box, "Doʻstlar ovozi")
	var s := HSlider.new()
	s.max_value = 2.0
	s.step = 0.05
	s.value = voice.loudness
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float) -> void:
		voice.loudness = v
		_keep())
	r.add_child(s)
	var w := CheckButton.new()
	w.text = "Doʻstlarning oʻqi menga tegadi"
	w.button_pressed = fights
	w.toggled.connect(func(v: bool) -> void:
		fights = v
		_keep())
	box.add_child(w)
	_button(box, "Orqaga", func() -> void:
		show_panel(false)
		main._show_menu(true))


func show_panel(v: bool) -> void:
	panel.visible = v
	get_tree().paused = v                 # (the menu's own pause goes on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if v or Phone.on() else Input.MOUSE_MODE_CAPTURED
	if v:
		main.menu.visible = false
		_list_was = "?"
		_lines_t = 0.0
		_refresh()
		if not get_tree().process_frame.is_connected(_middle):
			get_tree().process_frame.connect(_middle, CONNECT_ONE_SHOT)


func _middle() -> void:
	panel.reset_size()
	var z := get_viewport().get_visible_rect().size
	var k := minf(1.0, (z.y - 12.0) / maxf(panel.size.y, 1.0))
	panel.scale = Vector2(k, k)
	panel.position = ((z - panel.size * k) * 0.5).round()


func _refresh() -> void:
	if not panel or not panel.visible:
		return
	_live_sw.set_pressed_no_signal(live)
	var t := link.say
	if not live:
		t = "Onlayn oʻchirilgan: faqat oʻzingiz oʻynayapsiz"
	elif on():
		t = "%d-liniya  ·  oʻyinchilar: %d" % [maxi(line(), 1), friends.size() + 1]
		if not link.on:
			t += "\nServer bilan aloqa uzildi, qayta ulanmoqda…"
		elif friends.is_empty():
			t += "\nHozircha boshqa oʻyinchi yoʻq. Kim kirsa, shu yerda chiqadi"
	elif t == "":
		t = "Ulanmoqda…"
	_say.text = t
	_mic_sw.set_pressed_no_signal(voice.mic_on)
	_show_lines()
	var key := ",".join(friends.values().map(func(f: Friend) -> String: return f.nick))
	if key != _list_was:
		_list_was = key
		for c in _list.get_children():
			c.queue_free()
		for id: String in friends:
			var h := HBoxContainer.new()
			_list.add_child(h)
			var l := Hud.label(18, colour(id))
			l.text = "●  " + friends[id].nick
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			_button(h, "Yoniga borish", func() -> void: go_to(id))
		if not get_tree().process_frame.is_connected(_middle):
			get_tree().process_frame.connect(_middle, CONNECT_ONE_SHOT)


func _note(s: String, col: Color) -> void:
	var l := Hud.label(17, col.lerp(Color.WHITE, 0.25), 5)
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(430, 0)
	l.set_meta("till", Time.get_ticks_msec() + 9000)
	_log.add_child(l)
	while _log.get_child_count() > 6:
		var o := _log.get_child(0)
		_log.remove_child(o)
		o.queue_free()


func chat() -> void:
	if friends.is_empty() or typing:
		return
	typing = true
	Hero.deaf = true
	_write.visible = true
	_write.text = ""
	_write.grab_focus.call_deferred()


func _send_text(s: String) -> void:
	typing = false
	Hero.deaf = false
	_write.release_focus()
	_write.visible = false
	s = s.strip_edges().left(120)
	if s != "":
		link.to_all({"t": "chat", "s": s})
		_note("Siz: " + s, Color(1, 1, 1))


func _draw_screen(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	for l: Label in _log.get_children():
		var left_ := float(int(l.get_meta("till")) - now) / 1000.0
		l.modulate.a = clampf(left_, 0.0, 1.0)
		if left_ <= 0.0:
			l.queue_free()
	_sign.visible = on() and not main.menu.visible and not panel.visible
	if _sign.visible:
		_sign.queue_redraw()
	# who talks near by
	var t: Array = []
	for id: String in friends:
		if voice.talks(id):
			t.append(friends[id].nick)
	_who.text = "•)))  " + ", ".join(t) if not t.is_empty() else ""
	if panel.visible and not _often("list", 0.5):
		_refresh()


## a microphone: grey and crossed out, or white, green while it hears the player
func _draw_mic() -> void:
	var c := Vector2(23, 20)
	var col := Color(0.62, 0.64, 0.66, 0.75) if not voice.mic_on else (Color(0.42, 0.95, 0.5) if voice.speaking else Color(1, 1, 1, 0.92))
	_sign.draw_circle(Vector2(23, 23), 22.0, Color(0.03, 0.04, 0.06, 0.55))
	if voice.mic_on:
		_sign.draw_arc(Vector2(23, 23), 21.0, -PI * 0.5, -PI * 0.5 + TAU * voice.level, 40, Color(0.42, 0.95, 0.5), 2.5, true)
	_sign.draw_line(c + Vector2(0, -5), c + Vector2(0, 3), col, 9.0)
	_sign.draw_circle(c + Vector2(0, -5), 4.5, col)
	_sign.draw_circle(c + Vector2(0, 3), 4.5, col)
	_sign.draw_arc(c + Vector2(0, 2), 8.0, 0.0, PI, 20, col, 2.0, true)
	_sign.draw_line(c + Vector2(0, 10), c + Vector2(0, 15), col, 2.0)
	_sign.draw_line(c + Vector2(-5, 15), c + Vector2(5, 15), col, 2.0)
	if not voice.mic_on:
		_sign.draw_line(Vector2(11, 11), Vector2(35, 35), Color(0.95, 0.35, 0.32), 2.5, true)


## a button for every line that somebody plays in, to go where a friend is
func _show_lines() -> void:
	var mine := line()
	var want := PackedStringArray()
	for n in range(1, 31):
		if _lines.has(n) or n == mine:
			want.append("%d:%d:%d" % [n, maxi(int(_lines.get(n, 0)), friends.size() + 1 if n == mine else 0), int(n == mine)])
	if not live or want.size() < 2:
		want.clear()
	if _rows.get_meta("was", "") == ",".join(want):
		return
	_rows.set_meta("was", ",".join(want))
	for c in _rows.get_children():
		c.queue_free()
	for w in want.slice(0, 5):
		var v := w.split(":")
		var b := _button(_rows, "%s-liniya  %s/%d" % [v[0], v[1], LINE], func() -> void:
			_was_line = v[0].to_int()
			enter(HALL + ("" if v[0] == "1" else v[0])))
		b.disabled = v[2] == "1" or v[1].to_int() >= LINE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not get_tree().process_frame.is_connected(_middle):
		get_tree().process_frame.connect(_middle, CONNECT_ONE_SHOT)
