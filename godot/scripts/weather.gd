class_name Weather
extends Node
## Changing weather: clear, cloudy, rain, a storm with lightning, fog. Kept cheap for weak laptops:
## the rain is two see-through cylinders around the camera with streaks drawn by a shader (no particles),
## the wet roads are the same asphalt with less roughness (so it mirrors the sky), the sky's colours change only
## in a few steps (every sky change re-lights the sky, which costs a frame), fog is the plain depth fog.

const NAMES := ["Avto", "Ochiq", "Bulutli", "Yomg'ir", "Tuman", "Chaqmoq"]
const STATES := ["clear", "cloudy", "rain", "storm", "fog"]

var main: Node
var mode := 0                  ## 0 changes by itself, 1.. one weather kept (see NAMES)
var state := "clear"
var rain := 0.0                ## 0..1 how hard it is raining now
var fog := 0.0                 ## 0..1 extra fog
var cloud := 0.0               ## 0..1 overcast
var wet := 0.0                 ## 0..1 the roads (dry slowly after the rain stops)
var cloud_q := 0.0             ## cloud in quarter steps: what the sky colours follow
var storm_q := 0.0             ## v75: rain in quarter steps: how heavy and dark the rain clouds are
var _t_rain := 0.0
var _t_fog := 0.0
var _t_cloud := 0.0
var _next := 0.0
var _flash := 0.0
var _flash_in := 20.0
var _rng := RandomNumberGenerator.new()
var _curtains: Array[MeshInstance3D] = []
var _rain_mat: ShaderMaterial
var _base := {}
var _apply_t := 0.0
var _puddle_mat: ShaderMaterial
var fx: RainFx                 ## v75: the falling drops, lightning and thunder
var mirror: RoadMirror         ## v75: what the wet road reflects
var _inside := false

const RAIN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
uniform float cols = 60.0;
uniform vec3 tint : source_color = vec3(0.78, 0.82, 0.9);
float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void fragment() {
	vec2 uv = UV * vec2(cols, 8.0);
	float c = floor(uv.x);
	float r = h1(c);
	float r2 = h1(c + 71.3);
	float y = fract(uv.y - TIME * (2.2 + 1.2 * r) + r2 * 9.0);
	float streak = smoothstep(0.0, 0.03, y) * (1.0 - smoothstep(0.03, 0.16, y));
	float x = abs(fract(uv.x) - (0.3 + 0.4 * r2));
	float thin = 1.0 - smoothstep(0.02, 0.12, x);
	float on = step(r, amount * 0.85 + 0.1);
	ALBEDO = tint;
	ALPHA = streak * thin * on * amount * 0.6;
}
"""


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	_rain_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RAIN_SHADER
	_rain_mat.shader = sh
	for spec in [[3.0, 110.0], [7.0, 200.0]]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec[0]
		cyl.bottom_radius = spec[0]
		cyl.height = 14.0
		cyl.radial_segments = 24
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mat := _rain_mat.duplicate() as ShaderMaterial
		mat.set_shader_parameter("cols", spec[1])
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.extra_cull_margin = 20.0
		main.cam.add_child(mi)
		_curtains.append(mi)
	fx = RainFx.new()
	main.add_child(fx)
	fx.setup(main, self)
	mirror = RoadMirror.new()
	main.add_child(mirror)
	mirror.setup(main)
	var asphalt: StandardMaterial3D = main.city._mats["asphalt"]
	var pave: StandardMaterial3D = main.city._mats["pave"]
	_base = {"asph_col": asphalt.albedo_color, "asph_r": asphalt.roughness,
		"pave_col": pave.albedo_color, "pave_r": pave.roughness}
	_next = 150.0 + _rng.randf() * 120.0     # the first few minutes stay clear
	var force := OS.get_environment("WEATHER")
	if force != "" and STATES.has(force):
		mode = -1            # fixed by the test, never changes by itself
		_set_state(force)
		_snap()
	elif main._test_mode:
		set_mode(1)


func set_mode(m: int) -> void:
	mode = clampi(m, 0, NAMES.size() - 1)
	if mode == 0:
		_next = 20.0
	else:
		_set_state(["clear", "cloudy", "rain", "fog", "storm"][mode - 1])


## jump straight to the targets (tests and screenshots)
func _snap() -> void:
	rain = _t_rain
	fog = _t_fog
	cloud = _t_cloud
	wet = rain
	_apply(true)


func _set_state(s: String) -> void:
	state = s
	match s:
		"clear":
			_t_rain = 0.0; _t_fog = 0.0; _t_cloud = 0.0
		"cloudy":
			_t_rain = 0.0; _t_fog = 0.15; _t_cloud = 0.75
		"rain":
			_t_rain = 0.75; _t_fog = 0.35; _t_cloud = 1.0
		"storm":
			_t_rain = 1.0; _t_fog = 0.45; _t_cloud = 1.0
		"fog":
			_t_rain = 0.0; _t_fog = 1.0; _t_cloud = 0.5


func step(dt: float) -> void:
	if mode == 0:
		_next -= dt
		if _next <= 0.0:
			# mostly fair weather, now and then rain or fog
			var roll := _rng.randf()
			var s := "clear"
			if state == "clear":
				s = "cloudy" if roll < 0.45 else ("fog" if roll < 0.6 else "clear")
			elif state == "cloudy":
				s = "rain" if roll < 0.45 else ("storm" if roll < 0.6 else "clear")
			elif state == "rain":
				s = "storm" if roll < 0.25 else "cloudy"
			else:
				s = "cloudy" if roll < 0.6 else "clear"
			_set_state(s)
			_next = 180.0 + _rng.randf() * 240.0
	# clouds gather over half a minute, rain starts and stops over about ten seconds, roads dry over minutes
	cloud = move_toward(cloud, _t_cloud, dt / 30.0)
	var rain_ok := cloud > 0.8 or _t_rain == 0.0
	rain = move_toward(rain, _t_rain if rain_ok else 0.0, dt / 10.0)
	fog = move_toward(fog, _t_fog, dt / 25.0)
	wet = move_toward(wet, 1.0, dt / 40.0) if rain > 0.2 else move_toward(wet, 0.0, dt / 180.0)
	# lightning in a storm: a bolt in the sky (RainFx) whose strokes flash the street's fill light, and its thunder
	if state == "storm" and rain > 0.6:
		_flash_in -= dt
		if _flash_in <= 0.0:
			fx.strike()
			_flash_in = 8.0 + _rng.randf() * 22.0
	var was := flash()
	fx.step(dt, _inside)
	_flash = maxf(_flash - dt, 0.0)
	if flash() != was:
		main.daynight.apply(false)
	_apply_t -= dt
	if _apply_t <= 0.0:
		_apply_t = 0.25
		_apply(false)


func _apply(force: bool) -> void:
	var inside := false
	if main.interiors and main.car == null:
		for pl in main.interiors.places:
			if main.interiors.inside(pl, main.hero.global_position):
				inside = true
				break
	_inside = inside
	# the old see-through rain cylinders only for the before pictures (RAIN_OLD=1); the drops are in RainFx
	var old_rain := OS.get_environment("RAIN_OLD") == "1"
	for i in _curtains.size():
		var mi := _curtains[i]
		mi.visible = old_rain and rain > 0.02 and not inside and (i == 0 or main.quality >= 2)
		(mi.material_override as ShaderMaterial).set_shader_parameter("amount", rain * (1.0 if i == 0 else 0.8))
	var asphalt: StandardMaterial3D = main.city._mats["asphalt"]
	var pave: StandardMaterial3D = main.city._mats["pave"]
	asphalt.albedo_color = (_base.asph_col as Color) * lerpf(1.0, 0.58, wet)
	asphalt.roughness = lerpf(_base.asph_r, 0.24, wet)
	asphalt.normal_scale = lerpf(0.68, 0.32, wet)
	var curb: StandardMaterial3D = main.city._mats["curb"]
	curb.roughness = lerpf(0.84, 0.48, wet)
	curb.albedo_color = Color(0.86, 0.86, 0.83) * lerpf(1.0, 0.74, wet)
	for stripe in ["paint", "yellow"]:
		(main.city._mats[stripe] as StandardMaterial3D).roughness = lerpf(0.7, 0.31, wet)
	var crossing_paint := main.city._mats.get("crossing_paint") as ShaderMaterial
	if crossing_paint:
		crossing_paint.set_shader_parameter("wet", wet)
	CarGloss.set_weather(wet, cloud)
	pave.albedo_color = (_base.pave_col as Color) * lerpf(1.0, 0.7, wet)
	pave.roughness = lerpf(_base.pave_r, 0.45, wet)
	# standing water: a puddle pass over the asphalt while the roads are wet
	var puddles: Material = null
	if wet > 0.05 and OS.get_environment("WET_OLD") != "1":
		if _puddle_mat == null:
			_puddle_mat = ShaderMaterial.new()
			_puddle_mat.shader = load("res://shaders/wet_puddles.gdshader")
		_puddle_mat.set_shader_parameter("wet", wet)
		_puddle_mat.set_shader_parameter("rain", rain)
		_puddle_mat.set_shader_parameter("overcast", cloud)
		# the puddles mirror the sky as it is now (grey in rain, dark at night)
		var sm: ShaderMaterial = (main.env.sky.sky_material as ShaderMaterial) if main.env and main.env.sky else null
		if sm:
			_puddle_mat.set_shader_parameter("sky_top", sm.get_shader_parameter("sky_top_color"))
			_puddle_mat.set_shader_parameter("sky_hor", sm.get_shader_parameter("sky_horizon_color"))
		puddles = _puddle_mat
		if mirror.mat != _puddle_mat:
			mirror.mat = _puddle_mat
			_puddle_mat.set_shader_parameter("mirror_tex", mirror.texture())
	# the reflection camera: only while there is water to show it and we are out in the street
	mirror.set_on(puddles != null and wet > 0.08 and not inside and OS.get_environment("MIRROR") != "0")
	if asphalt.next_pass != puddles:
		asphalt.next_pass = puddles
	# v75: the pavements carry the same water film and puddles
	var pp: Material = null if OS.get_environment("RAIN_OLD") == "1" else puddles
	if pave.next_pass != pp:
		pave.next_pass = pp
	if main.city.relief:
		for key in ["water", "terrain"]:
			var surface := main.city.relief._mats.get(key) as ShaderMaterial
			if surface:
				surface.set_shader_parameter("damp", rain if key == "water" else wet)
	for k in ["ring", "ramp"]:
		var rm = main.city.relief._mats.get(k) if main.city.relief else null
		if rm is ShaderMaterial:
			(rm as ShaderMaterial).set_shader_parameter("wet", wet)
			if (rm as Material).next_pass != puddles:
				(rm as Material).next_pass = puddles
	if main.daynight and main.daynight.glow:
		# the lamps' painted streaks only help where there is no real reflection
		if main.daynight.glow._lamp_streaks:
			main.daynight.glow._lamp_streaks.layers = RoadMirror.LAYER_NO_MIRROR
		main.daynight.glow.set_wet(wet * (0.3 if mirror.on else 1.0))
	Car.grip_k = lerpf(1.0, 0.82, wet)
	var q := snappedf(cloud, 0.25)
	var sq := 0.0 if OS.get_environment("RAIN_OLD") == "1" else snappedf(rain, 0.25)
	if q != cloud_q or sq != storm_q or force:
		cloud_q = q
		storm_q = sq
		main.daynight.apply(true)


## how much of the sun gets through, and the lightning flash (read by DayNight)
func sun_k() -> float:
	# under rain clouds the sun is gone: no sharp shadows in a storm
	return lerpf(1.0, 0.3, cloud) * lerpf(1.0, 0.2, storm_q)


func flash() -> float:
	return 1.0 if (fx and fx.lit > 0.35) else 0.0


func fog_k() -> float:
	return 1.0 + cloud * 0.55 + rain * 1.3 + fog * lerpf(4.0, 9.0, smoothstep(0.45, 1.0, fog))
