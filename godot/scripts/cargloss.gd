class_name CarGloss
## The clear-lacquer layer on every car's paint (shaders/car_gloss.gdshader): one shared material, added as the
## body material's next pass. On at every quality (about 5% more draws in a busy street); CARGLOSS=0 turns it off.

static var _mat: ShaderMaterial = null
static var _glass: ShaderMaterial = null
static var _zglass: ShaderMaterial = null
static var _optic: ShaderMaterial
static var _zcoat: ShaderMaterial = null
static var enabled := true
static var wetness := 0.0
static var cloud_cover := 0.0

static func set_weather(wet: float, cloud: float) -> void:
	wetness = wet
	cloud_cover = cloud
	for material in [_mat, _glass, _zcoat, _zglass]:
		if material:
			material.set_shader_parameter("wetness", wet)
			material.set_shader_parameter("overcast", cloud)



static func mat() -> ShaderMaterial:
	if not enabled or OS.get_environment("CARGLOSS") == "0":
		return null
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/car_gloss.gdshader")
		_mat.set_shader_parameter("city_refl", load("res://textures/env/city_refl.jpg"))
		# v70: toned well down from v66 (the city showed too brightly in the paint)
		_mat.set_shader_parameter("strength", 0.78)
		_mat.render_priority = 1
		set_weather(wetness, cloud_cover)
	return _mat


static func optic() -> ShaderMaterial:
	if not _optic:
		_optic = ShaderMaterial.new()
		_optic.shader = preload("res://shaders/z_optics.gdshader")
		_optic.set_shader_parameter("street",load("res://textures/env/street.jpg"))
	return _optic


static func zcoat() -> ShaderMaterial:
	var source := mat()
	if not source:
		return null
	if not _zcoat:
		_zcoat = source.duplicate() as ShaderMaterial
		_zcoat.set_shader_parameter("multi_layer", true)
		_zcoat.set_shader_parameter("city_refl",load("res://textures/env/street.jpg"))
		_zcoat.set_shader_parameter("strength", 0.82)
		var lines := ShaderMaterial.new()
		lines.shader = preload("res://shaders/z_panel.gdshader")
		lines.render_priority = 3
		_zcoat.next_pass = lines
	return _zcoat


static func zglass() -> ShaderMaterial:
	var source := glass()
	if not source:
		return null
	if not _zglass:
		_zglass = source.duplicate() as ShaderMaterial
		_zglass.set_shader_parameter("city_refl",load("res://textures/env/street.jpg"))
		_zglass.set_shader_parameter("strength", 1.18)
	return _zglass


## the same mirror on the windows, about as faint as on the paint
static func glass() -> ShaderMaterial:
	var m := mat()
	if m == null:
		return null
	if _glass == null:
		_glass = m.duplicate() as ShaderMaterial
		_glass.set_shader_parameter("strength", 0.84)
		_glass.set_shader_parameter("window_glass", true)
		_glass.render_priority = 2
	return _glass


## daylight 1 .. night 0 (the street mirrored at night is mostly dark, with the lamps' glow)
static func set_light(day: float) -> void:
	if _optic: _optic.set_shader_parameter("daylight", day)
	for m in [_mat, _glass, _zcoat, _zglass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("light_k", lerpf(0.32, 1.0, day))


## where the player stands (their faint reflection up close; none while driving) and whether they are indoors,
## where the cars mirror a plain room, not the city
static func set_viewer(feet: Vector3, outdoor: bool) -> void:
	for m in [_mat, _glass, _zcoat, _zglass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("viewer", feet)
			(m as ShaderMaterial).set_shader_parameter("outdoor", 1.0 if outdoor else 0.0)
