class_name CarGloss
## The clear-lacquer layer on every car's paint (shaders/car_gloss.gdshader): one shared material, added as the
## body material's next pass. On at every quality (about 5% more draws in a busy street); CARGLOSS=0 turns it off.

static var _mat: ShaderMaterial = null
static var _glass: ShaderMaterial = null
static var enabled := true


static func mat() -> ShaderMaterial:
	if not enabled or OS.get_environment("CARGLOSS") == "0":
		return null
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/car_gloss.gdshader")
		_mat.set_shader_parameter("city_refl", load("res://textures/env/city_refl.jpg"))
		_mat.render_priority = 1
	return _mat


## the same mirror on the windows, a little stronger (glass has no colour of its own to cover it)
static func glass() -> ShaderMaterial:
	var m := mat()
	if m == null:
		return null
	if _glass == null:
		_glass = m.duplicate() as ShaderMaterial
		_glass.set_shader_parameter("strength", 1.35)
		_glass.render_priority = 2
	return _glass


## daylight 1 .. night 0 (the street mirrored at night is mostly dark, with the lamps' glow)
static func set_light(day: float) -> void:
	for m in [_mat, _glass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("light_k", lerpf(0.12, 1.0, day))
