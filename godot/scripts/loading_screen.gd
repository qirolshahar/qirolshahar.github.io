extends CanvasLayer
## Lightweight native loading UI: one imported texture, no video or looped audio.
const ART := preload("res://ui/qirol_shahar_loading.png")
const GROUP := "qirol_loading_screen"
const GOLD := Color("e8b978")
const WHITE := Color("fff4e8")
const MUTED := Color("cbd4df")
var _ui: Control
var _photo: TextureRect
var _status: Label
var _rail: ColorRect
var _bar: ColorRect
var _mark: Label
var _pct: Label                 ## how much is done, in figures
var _own := -1.0                ## a download counts its own 0..1 on the same bar
var _target := 0.06
var _shown := 0.06
var _clock := 0.0
var _done := false
var gate_mode := false
var later := false              ## the player would rather play now: the update waits (updater.gd)
var _later: Button
var _news: Label

func _ready() -> void:
	layer = 120 if gate_mode else 80
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_ui = Control.new()
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("101723")
	_ui.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo = TextureRect.new()
	_photo.texture = load("res://ui/avtopoligon_loading.png") as Texture2D if gate_mode else ART
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_photo)
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.resized.connect(_layout)
	var shade := TextureRect.new()
	var tex := GradientTexture2D.new()
	tex.width = 256
	tex.height = 16
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.39, 0.76, 1.0])
	gradient.colors = PackedColorArray([Color(0.025,0.046,0.075,0.88),Color(0.025,0.046,0.075,0.62),Color(0.025,0.046,0.075,0.09),Color(0.025,0.046,0.075,0.00)])
	tex.gradient = gradient
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label("eyebrow", "Q I R O L   /   C R A S H   T E S T" if gate_mode else "O C H I Q   D U N Y O", GOLD)
	_label("title", "AVTOPOLIGON" if gate_mode else "QIROL SHAHAR", WHITE)
	_label("location", "Mashinalar va sinov maydoni tayyorlanmoqda" if gate_mode else "Yo‘lni o‘zingiz tanlang", MUTED)
	_status = _label("status", "O‘yin yuklanmoqda", WHITE)
	_mark = _label("marker", "●", GOLD)
	_pct = _label("percent", "0 %", WHITE)
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var signature := _label("signature", "SINOV REJIMI" if gate_mode else "SHAHAR REJIMI", MUTED)
	signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rail = ColorRect.new()
	_rail.color = Color(0.74,0.83,0.94,0.28)
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_rail)
	_bar = ColorRect.new()
	_bar.color = GOLD
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rail.add_child(_bar)
	_layout()
	if gate_mode:
		var curtain := ColorRect.new()
		curtain.color = Color("090f19")
		curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(curtain)
		curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fade := create_tween()
		fade.tween_property(curtain, "modulate:a", 0.0, 0.23)
		fade.finished.connect(curtain.queue_free)

func _label(key: String, value: String, color: Color) -> Label:
	var label := Label.new()
	label.name = key
	label.text = value
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0,0.0,0.0,0.60))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(label)
	return label

func _put(key: String, at: Vector2, font: int, wide: float) -> void:
	var label := _ui.get_node(key) as Label
	label.position = at
	label.add_theme_font_size_override("font_size", font)
	label.size = Vector2(wide, 0.0)

func _layout() -> void:
	if _bar == null:
		return
	var sz := _ui.size
	var scale_factor := clampf(minf(sz.x / 1440.0, sz.y / 810.0), 0.46, 1.55)
	var margin := maxf(18.0, sz.x * 0.075)
	var top := sz.y * 0.38
	var x := maxf(14.0, margin)
	var base := sz.y * 0.84
	var wide := sz.x - 2.0 * x
	_put("eyebrow", Vector2(x, top), roundi(17.0 * scale_factor), wide)
	_put("title", Vector2(x, top + 27.0 * scale_factor), roundi(78.0 * scale_factor), wide)
	_put("location", Vector2(x + scale_factor * 3.0, top + 123.0 * scale_factor), roundi(22.0 * scale_factor), wide)
	_put("status", Vector2(x + 20.0 * scale_factor, base), roundi(21.0 * scale_factor), wide)
	_put("marker", Vector2(x, base + 3.0 * scale_factor), roundi(14.0 * scale_factor), 18.0 * scale_factor)
	_put("percent", Vector2(x, base - 34.0 * scale_factor), roundi(46.0 * scale_factor), wide)
	_put("signature", Vector2(x, base + 43.0 * scale_factor), roundi(12.0 * scale_factor), wide)
	_rail.position = Vector2(x, base + 36.0 * scale_factor)
	_rail.size = Vector2(wide, maxf(2.0, scale_factor * 3.0))
	_bar.size = Vector2(wide * _shown, _rail.size.y)
	if _news != null:
		_news.position = Vector2(x, top + 176.0 * scale_factor)
		_news.add_theme_font_size_override("font_size", maxi(14, roundi(24.0 * scale_factor)))
		_news.size = Vector2(minf(wide, sz.x * 0.6), 0.0)
	if _later != null:
		_later.add_theme_font_size_override("font_size", maxi(13, roundi(19.0 * scale_factor)))
		_later.reset_size()
		_later.position = Vector2(x, base + 62.0 * scale_factor)

func set_stage(message: String, amount: float, own := -1.0) -> void:
	if own < 0.0 and _own >= 0.0:
		_shown = 0.0                 # (the download is over: now the game itself loads)
	_own = own
	_target = maxf(_target, clampf(amount, 0.0, 1.0))
	if _status != null:
		_status.text = message

func _process(dt: float) -> void:
	_clock += dt
	if _own >= 0.0:
		_shown = _own
	elif _shown < _target - 0.002:
		_shown = lerpf(_shown, _target, 1.0 - exp(-9.0 * dt))
	elif not _done:
		_shown = move_toward(_shown, minf(_target + 0.03, 0.99), dt * 0.004)     # a long stage: still going
	if _bar == null:
		return
	_bar.size.x = _rail.size.x * _shown
	_pct.text = "%d %%" % floori(clampf(_shown, 0.0, 1.0) * 100.0 + 0.001)
	var sz := _ui.size
	var drift := Vector2(0.32 * sin(_clock * 0.21), 0.37 * cos(_clock * 0.18))
	var edge := sz * 0.025
	_photo.offset_left = -edge.x + edge.x * drift.x
	_photo.offset_right = edge.x + edge.x * drift.x
	_photo.offset_top = -edge.y + edge.y * drift.y
	_photo.offset_bottom = edge.y + edge.y * drift.y
	_mark.modulate.a = 0.68 + 0.30 * sin(_clock * 2.2)

## v165: an update is being fetched: what is new in it, and a button for those who want to play at once
func tell(text: String) -> void:
	if _ui == null:
		return
	if _news == null:
		_news = _label("news", "", GOLD)
		_news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_news.text = "Yangilik: " + text
	_layout()

func offer_later(on: bool) -> void:
	if _ui == null:
		return
	if _later == null and on:
		_later = Button.new()
		_later.text = "Hozir o‘ynash, keyinroq yangilash"
		_later.focus_mode = Control.FOCUS_NONE
		for state: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(0.05, 0.08, 0.13, 0.9 if state == "hover" else 0.66)
			box.border_color = GOLD
			box.set_border_width_all(1)
			box.set_corner_radius_all(8)
			box.content_margin_left = 16
			box.content_margin_right = 16
			box.content_margin_top = 8
			box.content_margin_bottom = 8
			_later.add_theme_stylebox_override(state, box)
		_later.add_theme_color_override("font_color", WHITE)
		_later.pressed.connect(func() -> void: later = true)
		_ui.add_child(_later)
	if _later != null:
		_later.visible = on
	if _news != null:
		_news.visible = on
	_layout()

func show_error(message: String) -> void:
	if _status != null:
		_status.text = message
		_mark.modulate.a = 1.0
		set_process(false)

func finish() -> void:
	if _done:
		return
	_done = true
	if _ui == null:
		queue_free()
		return
	_own = -1.0
	_shown = 1.0
	_bar.size.x = _rail.size.x
	_pct.text = "100 %"
	set_stage("Sinov maydoni tayyor" if gate_mode else "Qirol Shaharga xush kelibsiz", 1.0)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(_ui, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)
	tween.finished.connect(queue_free)
