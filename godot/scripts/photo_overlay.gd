extends CanvasLayer

var bay := preload("res://scripts/photo_bay.gd").new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var frame := SubViewportContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.stretch = true
	frame.gui_input.connect(_drag)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	frame.add_child(view)
	view.add_child(bay)
	view.size_changed.connect(bay.aim)
	var bar := HBoxContainer.new()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_bottom = -16
	bar.offset_top = -62
	for label in ["Ortga", "Rang", "Aylantirish", "−", "+", "Eshik", "Salon", "Stop"]:
		var button := Button.new()
		button.text = label
		button.custom_minimum_size = Vector2(58,44)
		button.focus_mode = Control.FOCUS_NONE
		bar.add_child(button)
		match label:
			"Ortga": button.pressed.connect(queue_free)
			"Rang": button.pressed.connect(bay.change_color)
			"Aylantirish": button.pressed.connect(bay.spin)
			"Eshik": button.pressed.connect(bay.toggle_door)
			"Salon": button.pressed.connect(bay.toggle_cabin)
			"Stop":
				button.toggle_mode = true
				button.pressed.connect(bay.toggle_brake)
			"−": button.pressed.connect(bay.zoom.bind(1.1))
			"+": button.pressed.connect(bay.zoom.bind(0.91))

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		queue_free()

func _drag(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		bay.orbit(e.relative)
	elif e is InputEventScreenDrag:
		bay.orbit(e.relative)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: bay.zoom(.91)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: bay.zoom(1.1)
