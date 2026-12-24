class_name CarGloss
## The clear-lacquer layer on every car's paint (shaders/car_gloss.gdshader): one shared material, added as the
## body material's next pass. On at every quality (about 5% more draws in a busy street); CARGLOSS=0 turns it off.

static var _mat: ShaderMaterial = null
static var _glass: ShaderMaterial = null
static var enabled := true
static var wetness := 0.0
static var cloud_cover := 0.0

static func set_weather(wet: float, cloud: float) -> void:
	wetness = wet
	cloud_cover = cloud
	for material in [_mat, _glass]:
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
		_mat.set_shader_parameter("strength", 1.0)   # v107: mixed, not added, so it can no longer glare
		_mat.render_priority = 1
		set_weather(wetness, cloud_cover)
	return _mat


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
	for m in [_mat, _glass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("light_k", lerpf(0.32, 1.0, day))


## where the player stands (their faint reflection up close; none while driving) and whether they are indoors,
## where the cars mirror a plain room, not the city
static func set_viewer(feet: Vector3, outdoor: bool) -> void:
	for m in [_mat, _glass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("viewer", feet)
			(m as ShaderMaterial).set_shader_parameter("outdoor", 1.0 if outdoor else 0.0)


## what the paint and the windows mirror: the city's streets, or (up on the mountain road) two pictures of the place
## between which the car is, blended by k
static func set_place(a: Texture2D = null, b: Texture2D = null, k := 0.0) -> void:
	var city := load("res://textures/env/city_refl.jpg") as Texture2D
	for m in [_mat, _glass]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("city_refl", a if a else city)
			(m as ShaderMaterial).set_shader_parameter("next_refl", b)
			(m as ShaderMaterial).set_shader_parameter("next_k", k if b else 0.0)
	Car.lacquer_place(a if a else city, b, k if b else 0.0)
