class_name CarGloss
## The clear-lacquer layer on every car's paint (shaders/car_gloss.gdshader): one shared material, added as the
## body material's next pass. On at every quality (about 5% more draws in a busy street); CARGLOSS=0 turns it off.

## where the pictures of the street were taken that the paint mirrors (tools/cars/pano.gd)
const PLACES := {"markaz": Vector2(0, 0), "bulvar": Vector2(-336, 586), "kocha": Vector2(950, 742), "mahalla": Vector2(-275, 1496), "keng": Vector2(2045, 473),
	"shirin": Vector2(4151.8, -5949.4), "shirin_ich": Vector2(2925.6, -6541.4)}
static var _mat: ShaderMaterial = null
static var _glass: ShaderMaterial = null
static var _far: ShaderMaterial = null
static var enabled := true
static var wetness := 0.0
static var cloud_cover := 0.0

static func set_weather(wet: float, cloud: float) -> void:
	wetness = wet
	cloud_cover = cloud
	for material in [_mat, _glass, _far]:
		if material:
			material.set_shader_parameter("wetness", wet)
			material.set_shader_parameter("overcast", cloud)



static func mat() -> ShaderMaterial:
	if not enabled or OS.get_environment("CARGLOSS") == "0":
		return null
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/car_gloss.gdshader")
		_mat.set_shader_parameter("city_refl", _now if _now else load("res://textures/env/street_bulvar.webp"))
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


## and over the one-draw copies of cars further off, whose corners say what is paint, what glass and what metal
static func far() -> ShaderMaterial:
	var m := mat()
	if m == null:
		return null
	if _far == null:
		_far = m.duplicate() as ShaderMaterial
		_far.set_shader_parameter("far_copy", true)
	return _far


## daylight 1 .. night 0 (the street mirrored at night is mostly dark, with the lamps' glow)
static func set_light(day: float) -> void:
	for m in [_mat, _glass, _far]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("light_k", lerpf(0.32, 1.0, day))


## where the player stands (their faint reflection up close; none while driving) and whether they are indoors,
## where the cars mirror a plain room, not the city
static func set_viewer(feet: Vector3, outdoor: bool) -> void:
	for m in [_mat, _glass, _far]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("viewer", feet)
			(m as ShaderMaterial).set_shader_parameter("outdoor", 1.0 if outdoor else 0.0)


static var _now: Texture2D                 ## the picture in the paint, the one that comes in over it, and how far
static var _next: Texture2D
static var _k := 0.0
static var _at := ""
static var _want := ""


## what the paint and the windows mirror is the kind of street one is in. Another picture is read beside the game and
## comes in over some seconds, so that nobody sees it change.
static func follow(p: Vector3, dt: float) -> void:
	if _mat == null:
		return
	if _next:
		_k += dt / 4.0
		if _k >= 1.0:
			_now = _next
			_next = null
			_k = 0.0
		_show()
		return
	var best := ""
	var bd := INF
	for k: String in PLACES:
		var d := Vector2(p.x, p.z).distance_squared_to(PLACES[k]) * (0.7 if k == _at else 1.0)
		if d < bd:
			bd = d
			best = k
	if best == _at:
		return
	var file := "res://textures/env/street_%s.webp" % best
	if _at == "":                                 # the first one, while the game is still loading
		_at = best
		_now = load(file)
		_show()
		return
	if _want != best:
		_want = best
		ResourceLoader.load_threaded_request(file)
	elif ResourceLoader.load_threaded_get_status(file) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_next = ResourceLoader.load_threaded_get(file)
		_at = best
		_want = ""


static func _show() -> void:
	for m: ShaderMaterial in [_mat, _glass, _far]:
		if m:
			m.set_shader_parameter("city_refl", _now)
			m.set_shader_parameter("next_refl", _next)
			m.set_shader_parameter("next_k", smoothstep(0.0, 1.0, _k) if _next else 0.0)
	Car.lacquer_place(_now, _next, smoothstep(0.0, 1.0, _k) if _next else 0.0)
