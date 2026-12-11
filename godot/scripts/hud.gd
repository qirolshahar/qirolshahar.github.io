class_name Hud
extends RefCounted
## One look for everything on screen: dark rounded panels, white text, a warm gold accent and the turquoise of
## the city's tiles. Every HUD element is made with these helpers so they stay alike.

const ACCENT := Color(0.98, 0.78, 0.32)      ## gold
const TILE := Color(0.2, 0.72, 0.78)          ## turquoise
const PANEL := Color(0.04, 0.05, 0.07, 0.62)
const TEXT := Color(0.96, 0.96, 0.94)
const MUTED := Color(0.78, 0.8, 0.82)


static func panel_box(radius := 12, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s


static func panel(radius := 12, pad := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_box(radius, pad))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func label(size: int, col := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func bar(col: Color, h := 8) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 100.0
	b.custom_minimum_size = Vector2(0, h)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(h / 2)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(h / 2)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## the menu's look: the same panels, gold for the pressed buttons
static func theme() -> Theme:
	var t := Theme.new()
	var p := panel_box(16, 22)
	p.bg_color = Color(0.05, 0.06, 0.08, 0.92)
	p.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.5)
	p.set_border_width_all(1)
	t.set_stylebox("panel", "PanelContainer", p)
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(9)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 7
		s.content_margin_bottom = 7
		match state:
			"normal": s.bg_color = Color(1, 1, 1, 0.07)
			"hover": s.bg_color = Color(1, 1, 1, 0.14)
			"pressed", "hover_pressed": s.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85)
			"focus":
				s.draw_center = false
				s.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.6)
				s.set_border_width_all(1)
		t.set_stylebox(state, "Button", s)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", Color(0.08, 0.07, 0.05))
	t.set_color("font_hover_pressed_color", "Button", Color(0.08, 0.07, 0.05))
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Button", 18)
	t.set_font_size("font_size", "Label", 17)
	t.set_font_size("font_size", "CheckButton", 18)
	return t
