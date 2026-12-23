class_name DayNight
extends Node
## Time of day: the sun crosses the sky, dusk turns the sky orange, at night the moon lights the city blue,
## street lamps, windows and car lights come on. Lights are a small pool moved to the lamps and cars nearest
## the player, so a night street costs a handful of lights however big the city is.

const MODE_NAMES := ["Avto", "Kun", "Tun"]
const SECONDS_PER_HOUR := 90.0     ## a whole day in 36 minutes
const LAMP_RANGE := 22.0

var main: Node
var mode := 0
var hours := 16.5
var night := 0.0                   ## 0 day .. 1 full night
var _sky_t := 0.0
var _light_t := 0.0
var _sky_hours := -100.0
var _bounce: OmniLight3D
var _lamps: Array[OmniLight3D] = []
var _heads: Array[SpotLight3D] = []
var _day_sky := {}
var glow: NightGlow
static var sky_updates := 0


func setup(m: Node) -> void:
	main = m
	# One broad, shadowless fill for nearby people under street and shop lights.
	# Its layer excludes the street, glass, vehicles and rain.
	_bounce = OmniLight3D.new()
	_bounce.light_cull_mask = Hero.ACTOR_LAYER
	_bounce.omni_range = 11.0
	_bounce.omni_attenuation = 0.54
	_bounce.light_specular = 0.18
	_bounce.light_color = Color(1.0, 0.90, 0.80)
	_bounce.position = Vector3(-1.65, 1.15, -0.25)
	main.cam.add_child(_bounce)
	var sm := main.env.sky.sky_material as ShaderMaterial
	_day_sky = {"top": sm.get_shader_parameter("sky_top_color"), "hor": sm.get_shader_parameter("sky_horizon_color"),
		"gh": sm.get_shader_parameter("ground_horizon_color"), "gb": sm.get_shader_parameter("ground_bottom_color")}
	glow = NightGlow.new()
	main.add_child(glow)
	glow.setup(main)
	if not main._light():
		# the sky's lighting is rebuilt over a few frames instead of in one go when its colours change
		main.env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	apply(true)


## how many lamp and headlight lights: the light renderer pays for every light on every object it touches
func _pool_sizes() -> Vector2i:
	var q: int = main.quality
	if main._light():
		return Vector2i([2, 4, 4, 6, 6][q], 2)
	return Vector2i([4, 8, 12, 18, 24][q], [2, 4, 6, 10, 14][q])


func set_mode(m: int) -> void:
	mode = m
	apply(true)


func clock_text() -> String:
	var h := int(hours) % 24
	var mi := int((hours - floor(hours)) * 60.0)
	return "%02d:%02d" % [h, mi]


var _indoor := false
var _expo := 1.0    ## the street's exposure for this hour
var _eye := 0.0     ## 1: the eye has settled to a room's lamps and white walls (v115)


func step(dt: float) -> void:
	if mode == 0:
		hours = fmod(hours + dt / SECONDS_PER_HOUR, 24.0)
	_light_t -= dt
	if _light_t <= 0.0:
		_light_t = 0.25
		apply(false)
		var it = main.interiors
		var hp: Vector3 = main.hero.global_position if main.hero else Vector3.ZERO
		_indoor = it != null and (it.inside_any(hp) or (not it._home.is_empty() and it.inside(it._home, hp)))
	_eye = move_toward(_eye, 1.0 if _indoor else 0.0, dt * 1.6)
	main.env.tonemap_exposure = _expo * lerpf(1.0, 0.84, _eye)
	# the cars' glows ride with the cars every frame (the real lights above move only four times a second)
	glow.step()
	# the car lacquer: the player's own faint reflection, and no city mirrored indoors (v70)
	var h: Node3D = main.hero
	if h:
		var on_foot: bool = main.car == null
		CarGloss.set_viewer(h.global_position if on_foot else Vector3(0, -1000, 0), not _indoor)


## sun height in degrees: up at 6:00, highest at 12:30, down at 19:00; below the horizon at night
static func sun_elevation(h: float) -> float:
	if h >= 6.0 and h <= 19.0:
		return 64.0 * sin(PI * (h - 6.0) / 13.0)
	var t := h - 19.0 if h > 19.0 else h + 5.0
	return -40.0 * sin(PI * t / 11.0)


func apply(force: bool) -> void:
	var h := hours
	if mode == 1:
		# "always day": an early-afternoon sun, high enough to light the streets between the buildings
		h = 14.5
	elif mode == 2:
		h = 23.0
	var e := sun_elevation(h)
	night = 1.0 - smoothstep(-8.0, 3.0, e)
	var day := smoothstep(-4.0, 12.0, e)
	var gold := (1.0 - smoothstep(3.0, 30.0, e)) * smoothstep(-7.0, 1.0, e)
	_bounce.light_energy = lerpf(0.42, 1.32, night)
	var sun: DirectionalLight3D = main.sun
	var env: Environment = main.env
	if e > -3.0:
		# the sun: east in the morning, west in the evening
		var az := lerpf(-110.0, 110.0, clampf((h - 6.0) / 13.0, 0.0, 1.0)) - 35.0
		sun.rotation = Vector3(deg_to_rad(-maxf(e, 1.5)), deg_to_rad(az), 0)
		sun.light_energy = 2.35 * smoothstep(-3.0, 10.0, e)
		sun.light_color = Color(1.0, 0.955, 0.88).lerp(Color(1.0, 0.62, 0.34), gold)
	else:
		# the moon: a cool, faint light high in the south-east
		sun.rotation = Vector3(deg_to_rad(-42.0), deg_to_rad(150.0), 0)
		sun.light_energy = 0.22 * (1.0 - smoothstep(-10.0, -3.0, e))
		sun.light_color = Color(0.55, 0.66, 1.0)
	var wx = main.weather if "weather" in main else null
	var cq: float = wx.cloud_q if wx else 0.0
	if wx:
		sun.light_energy *= wx.sun_k()
	# v75: under storm clouds there is no direct sun, so no sharp shadows. They are faded out rather than switched
	# off: switching shadows makes the OpenGL renderer recompile every material on screen (a freeze of seconds)
	# A broader penumbra at low sun and under clouds.
	sun.shadow_blur = 0.86 + 0.38 * gold + (0.36 * wx.cloud if wx else 0.0)
	env.adjustment_saturation = lerpf(0.87, 0.90, night)
	env.adjustment_contrast = lerpf(1.08, 1.0, night)
	sun.shadow_opacity = 1.0 - clampf((wx.storm_q - 0.25) / 0.5, 0.0, 1.0) * 0.92 if wx else 1.0
	# less fill light than sunlight, so shadows keep their depth (flat, bright shade is what looks like a cartoon)
	env.ambient_light_energy = lerpf(0.83, 0.95, day)
	CarGloss.set_light(day)
	# at night the fill light turns a dim moonlit blue, and the sky's (slowly refreshed) light counts for less,
	# so grass and trees go dark instead of glowing green under a black sky
	# daylight shade nearly neutral: a blue fill turned brick, copper and teal glass on the shaded side the same grey
	env.ambient_light_color = Color(0.80, 0.81, 0.84).lerp(Color(0.38, 0.48, 0.61), night)
	env.ambient_light_sky_contribution = lerpf(0.45, 0.15, night)
	_expo = lerpf(1.10, 0.62, day)
	env.tonemap_exposure = _expo * lerpf(1.0, 0.84, _eye)
	env.glow_enabled = main.quality >= 1 and night > 0.02
	env.glow_intensity = lerpf(0.0, 0.9, night)
	env.glow_hdr_threshold = lerpf(1.2, 0.85, night)
	env.glow_bloom = lerpf(0.0, 0.08, night)
	var fog_day := Color(0.64, 0.72, 0.785).lerp(Color(0.92, 0.66, 0.48), gold)
	fog_day = fog_day.lerp(Color(0.54, 0.61, 0.69), clampf((wx.cloud + wx.fog) * 0.8, 0.0, 1.0) if wx else 0.0)
	env.fog_light_color = fog_day.lerp(Color(0.12, 0.174, 0.245), night)
	if wx:
		env.fog_density = main.fog_base * wx.fog_k()
		env.ambient_light_energy *= lerpf(1.0, 0.72, wx.storm_q)
		if wx.flash() > 0.0:
			# a strike lights a dark street white; by day it only lifts the shade a little
			env.ambient_light_energy = lerpf(env.ambient_light_energy * 1.35, 2.4, night)
			env.ambient_light_color = Color(0.85, 0.88, 1.0)
	# the sky: only when its colours really change. Every change re-lights the whole sky (its light and reflections),
	# which the light renderer does in one frame: done every few seconds, that was a regular hitch. In full daylight
	# and deep night the colours stay the same, so nothing is redone at all.
	if force or absf(h - _sky_hours) > (0.15 if main._light() else 0.05):
		_sky_hours = h
		var sm := env.sky.sky_material as ShaderMaterial
		var top: Color = (_day_sky.top as Color).lerp(Color(0.22, 0.28, 0.5), gold).lerp(Color(0.008, 0.012, 0.035), night)
		var hor: Color = (_day_sky.hor as Color).lerp(Color(0.98, 0.56, 0.3), gold).lerp(Color(0.067, 0.105, 0.18), night)
		var gh: Color = (_day_sky.gh as Color).lerp(hor * 0.8, gold).lerp(Color(0.03, 0.035, 0.05), night)
		var gb: Color = (_day_sky.gb as Color).lerp(Color(0.01, 0.01, 0.015), night)
		# overcast: a flat grey sky, darker at the top, in a few steps only (see Weather)
		var grey := Color(0.5, 0.53, 0.57).lerp(Color(0.03, 0.035, 0.045), night)
		top = top.lerp(grey * 0.85, cq * 0.85)
		hor = hor.lerp(grey * 1.1, cq * 0.8)
		gh = gh.lerp(grey, cq * 0.6)
		var cur_top: Color = sm.get_shader_parameter("sky_top_color")
		var cur_hor: Color = sm.get_shader_parameter("sky_horizon_color")
		var cur_gh: Color = sm.get_shader_parameter("ground_horizon_color")
		var sq: float = wx.storm_q if wx else 0.0
		if force or _col_d(top, cur_top) + _col_d(hor, cur_hor) + _col_d(gh, cur_gh) > 0.004 or \
				absf(float(sm.get_shader_parameter("cloud_cover")) - lerpf(0.55, 0.97, cq)) > 0.01 or \
				absf(float(sm.get_shader_parameter("storm")) - sq) > 0.01:
			sm.set_shader_parameter("storm", sq)
			sky_updates += 1
			sm.set_shader_parameter("sky_top_color", top)
			sm.set_shader_parameter("sky_horizon_color", hor)
			sm.set_shader_parameter("ground_horizon_color", gh)
			sm.set_shader_parameter("ground_bottom_color", gb)
			sm.set_shader_parameter("sun_angle_max", lerpf(20.0, 3.0, night))
			sm.set_shader_parameter("sun_curve", lerpf(0.15, 0.05, night))
			sm.set_shader_parameter("night", night)
			sm.set_shader_parameter("cloud_color", Color(1, 1, 1).lerp(Color(1.0, 0.78, 0.6), gold))
			sm.set_shader_parameter("cloud_shade", Color(0.72, 0.78, 0.88).lerp(Color(0.62, 0.48, 0.5), gold).lerp(Color(0.45, 0.47, 0.5), cq))
			sm.set_shader_parameter("cloud_cover", lerpf(0.55, 0.97, cq))
	main.city.set_night(night)
	Car.night_k = night
	for hm in Car.head_mats:
		(hm as StandardMaterial3D).emission_energy_multiplier = night * 5.0
	Car.far_night(night)
	glow.set_night(night)
	_place_lights()


static func _col_d(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _place_lights() -> void:
	var want := _pool_sizes()
	# a beam rides on its car; a car that was removed took its beam with it
	_heads.assign(_heads.filter(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion()))
	while _lamps.size() < want.x:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.84, 0.65)
		l.omni_range = LAMP_RANGE
		l.omni_attenuation = 0.9
		l.shadow_enabled = false
		l.light_specular = 0.6
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		l.visible = false
		main.add_child(l)
		_lamps.append(l)
	while _heads.size() < want.y:
		var s := SpotLight3D.new()
		s.light_color = Color(1.0, 0.95, 0.85)
		s.spot_range = 38.0
		s.spot_angle = 28.0
		s.spot_attenuation = 1.2
		s.spot_angle_attenuation = 1.6
		s.shadow_enabled = false
		s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		s.visible = false
		main.add_child(s)
		_heads.append(s)
	var lit := night > 0.05
	var focus: Vector3 = main.cam.global_position if main.cam else Vector3.ZERO
	# street lamps: the nearest ones to the camera
	var near: Array = []
	if lit:
		var heads: PackedVector3Array = main.city.lamp_heads
		var r2 := 70.0 * 70.0
		for p in heads:
			var d := p.distance_squared_to(focus)
			if d < r2:
				near.append([d, p])
		near.sort_custom(func(a, b): return a[0] < b[0])
	var positions:=PackedVector3Array()
	var colours:=PackedVector3Array()
	for j in 4:
		var pos:Vector3=near[j][1] if j<near.size() else Vector3.ZERO
		var rgb:=NightGlow.lamp_tint(pos)
		positions.append(pos)
		colours.append(Vector3(rgb.r,rgb.g,rgb.b)*night if j<near.size() else Vector3.ZERO)
	for coat in [CarGloss._mat,CarGloss._glass]:
		if coat:
			coat.set_shader_parameter("lamp_position",positions)
			coat.set_shader_parameter("lamp_colour",colours)
	for i in _lamps.size():
		var l := _lamps[i]
		if i < want.x and i < near.size():
			l.global_position = near[i][1]
			l.light_color=NightGlow.lamp_tint(l.global_position)
			l.light_energy = 7.4 * night
			# the farthest of the pool fade out, so a light moving to another lamp does not pop
			l.distance_fade_enabled = true
			l.distance_fade_begin = 45.0
			l.distance_fade_length = 20.0
			l.visible = true
		else:
			l.visible = false
	# headlights: the player's car first (two beams), then the nearest moving cars (one beam each)
	var cars: Array = []
	if lit:
		if main.car:
			cars.append([-1.0, main.car])
		for t in main.traffic.cars:
			var d: float = (t as Node3D).global_position.distance_squared_to(focus)
			if d < 90.0 * 90.0:
				cars.append([d, t])
		for u in main.police.units:
			var c: Node3D = u.car
			if is_instance_valid(c):
				cars.append([c.global_position.distance_squared_to(focus), c])
		cars.sort_custom(func(a, b): return a[0] < b[0])
	var used := 0
	for entry in cars:
		var c: Node3D = entry[1]
		if c.is_queued_for_deletion():
			continue
		var beams := 2 if c == main.car else 1
		var clen: float = c.length
		var hw: float = c.half_width
		for b in beams:
			if used >= want.y or used >= _heads.size():
				break
			var s := _heads[used]
			used += 1
			if s.get_parent() != c:
				s.get_parent().remove_child(s)
				c.add_child(s)
			var x := 0.0 if beams == 1 else (hw * 0.62 if b == 0 else -hw * 0.62)
			# a TrafficCar's forward is +Z like Car's; the beam points forward and a little down
			s.position = Vector3(x, 0.75, clen * 0.5 + 0.16)
			s.rotation = Vector3(deg_to_rad(-6.0), PI, 0)
			s.light_energy = night * (5.0 if beams == 2 else 3.5)
			s.shadow_enabled = beams == 2 and main.quality >= 3 and not main._light()
			s.visible = true
	for i in range(used, _heads.size()):
		var s := _heads[i]
		s.visible = false
		if s.get_parent() != main:
			s.get_parent().remove_child(s)
			main.add_child(s)
