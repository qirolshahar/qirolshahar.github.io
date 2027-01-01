class_name DayNight
extends Node
## Time of day: the sun crosses the sky, dusk turns the sky orange, at night the moon lights the city blue,
## street lamps, windows and car lights come on. Lights are a small pool moved to the lamps and cars nearest
## the player, so a night street costs a handful of lights however big the city is.

const MODE_NAMES := ["Avto", "Kun", "Tun"]
const SECONDS_PER_HOUR := 90.0     ## a whole day in 36 minutes
const LAMP_RANGE := 22.0

const SEEN_TOP := Color(0.400, 0.730, 0.960)
var main: Node
var mode := 0
var hours := 9.4                   ## the clear morning Samarkand's light was worked out for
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
var way: SunWay
var _sky_sun: DirectionalLight3D   ## the sun as the sky has it: moved in steps, for every move re-lights the whole sky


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
	_sky_sun = DirectionalLight3D.new()
	_sky_sun.sky_mode = DirectionalLight3D.SKY_MODE_SKY_ONLY
	_sky_sun.light_angular_distance = main.sun.light_angular_distance
	main.add_child(_sky_sun)
	main.sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	way = SunWay.new()
	main.add_child(way)
	way.setup(main.city, main.quality)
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
	way.step(dt, _want, _eye_at())
	if _light_t <= 0.0:
		_light_t = 0.25
		apply(false)
		var it = main.interiors
		var hp: Vector3 = main.hero.global_position if main.hero else Vector3.ZERO
		_indoor = it != null and (it.inside_any(hp) or (not it._home.is_empty() and it.inside(it._home, hp)))
	# houses and trees keep the sun off whoever stands in their shade
	var p: Vector3 = main.car.global_position if main.car else main.hero.global_position if main.hero else Vector3.ZERO
	# (at speed the shade of a row of trees is one even half-light, not a flicker over every car and person in sight)
	var sun_at := 1.0
	if not _indoor:
		var way: Vector3 = main.car.linear_velocity * 0.35 if main.car is RigidBody3D else main.hero.velocity * 0.25 if main.hero else Vector3.ZERO
		way = way.limit_length(16.0)
		sun_at = 0.0
		for i: int in [-1, 0, 1]:
			for side: float in [-1.2, 1.2]:
				var q := p + way * i + Vector3(side, 0, side * 0.6)
				sun_at += City.sunlit(q.x, q.z, p.y) / 6.0
	_sun_k += (sun_at - _sun_k) * (1.0 - exp(-dt * 2.6))
	main.sun.light_energy = _sun_e * lerpf(0.16, 1.0, _sun_k)
	main.shade.step()
	_eye = move_toward(_eye, 1.0 if _indoor else 0.0, dt * 1.6)
	main.env.tonemap_exposure = _expo * lerpf(1.0, 0.84, _eye)
	BakedRoom.expo = main.env.tonemap_exposure
	# (the rooms carry Blender's own film; the street's grade would only make their shade black)
	var lens: Camera3D = main.get_viewport().get_camera_3d()
	if lens:
		# two places a frame out of a ring round what the lens looks at, let in slowly: the lens opens in the shade within a second or two
		var sum := 0.0
		for k in 2:
			_look = (_look + 1) % 24
			var r: float = 6.0 + 7.0 * (_look % 3)
			var at := lens.global_position - lens.global_basis.z * 14.0 + Vector3(cos(_look * 2.4), 0.0, sin(_look * 2.4)) * r
			sum += City.sunlit(at.x, at.z, at.y) * 0.5
		sum = maxf(sum, smoothstep(9.0, 22.0, lens.global_position.y - City.hy(lens.global_position.x, lens.global_position.z)))      # high up: the open city
		open += (smoothstep(0.10, 0.55, sum) - open) * (1.0 - exp(-dt * 1.1))
	indoors = BakedRoom.within(lens.global_position) if lens else 0.0
	main.env.adjustment_saturation = lerpf(lerpf(0.98, 0.90, night), 1.0, indoors)
	main.env.adjustment_contrast = lerpf(lerpf(1.08, 1.0, night), 1.0, indoors)
	# the cars' glows ride with the cars every frame (the real lights above move only four times a second)
	glow.step()
	# the car lacquer: the player's own faint reflection, and no city mirrored indoors (v70)
	var h: Node3D = main.hero
	if h:
		var on_foot: bool = main.car == null
		CarGloss.follow(h.global_position, dt)
		CarGloss.set_viewer(h.global_position if on_foot else Vector3(0, -1000, 0), not _indoor)


var open := 1.0     ## how much of the ground round the lens lies in the sun: 0 in a street roofed by its trees (v145)
var _look := 0
var indoors := 0.0  ## 1 where the camera is in a room
var _sun_e := 2.35
var _sun_k := 1.0
var _clear := 0.0   ## 1 up on the mountain


## the city's worked-out light takes the hour's colours: the sun's and the moon's, the sky's, the lamps' and the air's
func _city_light(gold: float, dusk: float, wx: Node) -> void:
	var cloud: float = wx.cloud if wx else 0.0
	var fog: float = wx.fog if wx else 0.0
	var storm: float = wx.rain if wx else 0.0
	var sc: Color = main.sun.light_color.srgb_to_linear() * (_sun_e * SunWay.dir.y)
	var sky := Color(0.315, 0.375, 0.485).lerp(Color(0.30, 0.285, 0.33), dusk)
	sky = sky.lerp(Color(0.40, 0.43, 0.47), clampf(cloud + fog * 0.7, 0.0, 1.0)) * lerpf(1.0, 0.62, storm)
	sky = sky.lerp(Color(0.021, 0.027, 0.043), night)
	var air := Color(0.500, 0.605, 0.735).lerp(Color(0.60, 0.42, 0.30), dusk)
	air = air.lerp(Color(0.38, 0.41, 0.45), clampf(cloud * 0.9 + fog, 0.0, 1.0)) * lerpf(1.0, 0.7, storm)
	air = air.lerp(Color(0.012, 0.018, 0.032), night)
	var glow_ := Color(0.27, 0.22, 0.15).lerp(Color(0.62, 0.30, 0.12), gold) * ((1.0 - cloud) * (1.0 - fog) * (1.0 - night))
	if wx and wx.flash() > 0.0:
		sky = sky + Color(0.5, 0.55, 0.7) * lerpf(0.3, 1.0, night)
	# up on the mountain the air is clearer: one looks far over the plain
	_clear = move_toward(_clear, 1.0 if main.mountain else 0.0, 0.06)
	var reach: float = 1.0 / (main.fog_base * (wx.fog_k() if wx else 1.0)) * lerpf(1.35, 2.1, _clear * _clear * (3.0 - 2.0 * _clear))
	BakedRoom.hour(sc, sky)
	main.city.set_light(sc, sky, Color(1.0, 0.72, 0.42) * night, air, glow_, night, reach)
	main.env.fog_light_color = air.linear_to_srgb()
	main.env.fog_density = 0.62 / reach


var _want := City.TO_SUN            ## where the sun (at night the moon) stands at this hour


func _eye_at() -> Vector3:
	var lens: Camera3D = main.get_viewport().get_camera_3d() if main.is_inside_tree() else null
	return lens.global_position if lens else City.TO_SUN


func apply(force: bool) -> void:
	var h := hours
	if mode == 1:
		# "always day": the morning the city's light was worked out for
		h = 9.585
	elif mode == 2:
		h = 23.0
	var at := SunWay.at(h)
	var e := rad_to_deg(asin(at.y))
	_want = at if e > -3.0 else City.TO_SUN
	if force:
		way.hurry(_want, _eye_at())
	night = 1.0 - smoothstep(-8.0, 3.0, e)
	var day := smoothstep(-4.0, 12.0, e)
	var gold := (1.0 - smoothstep(3.0, 30.0, e)) * smoothstep(-7.0, 1.0, e)      # the sun's own light
	var dusk := (1.0 - smoothstep(-1.0, 13.0, e)) * smoothstep(-8.0, -1.0, e)    # the sky stays blue until the sun is really low
	_bounce.light_energy = lerpf(0.42, 1.32, night)
	var sun: DirectionalLight3D = main.sun
	var env: Environment = main.env
	sun.look_at_from_position(Vector3.ZERO, -SunWay.dir, Vector3.UP)
	if e > -3.0:
		# (its place in the sky follows the shade on the ground: scripts/sunway.gd)
		sun.light_energy = 2.35 * smoothstep(-3.0, 10.0, e)
		sun.light_color = Color(1.0, 0.965, 0.905).lerp(Color(1.0, 0.62, 0.34), gold)
	else:
		# the moon: a cool, faint light from the same side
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
	sun.shadow_opacity = 1.0 - clampf((wx.rain - 0.25) / 0.5, 0.0, 1.0) * 0.92 if wx else 1.0
	# less fill light than sunlight, so shadows keep their depth (flat, bright shade is what looks like a cartoon)
	env.ambient_light_energy = lerpf(0.83, 0.95, day)
	CarGloss.set_light(day)
	# at night the fill light turns a dim moonlit blue, and the sky's (slowly refreshed) light counts for less,
	# so grass and trees go dark instead of glowing green under a black sky
	# daylight shade nearly neutral: a blue fill turned brick, copper and teal glass on the shaded side the same grey
	env.ambient_light_color = Color(0.80, 0.81, 0.84).lerp(Color(0.38, 0.48, 0.61), night)
	env.ambient_light_sky_contribution = lerpf(0.45, 0.15, night)
	# (the lower the sun, the less of it the ground gets: the eye opens for it)
	_expo = lerpf(1.10, 0.62, day) * lerpf(1.0, clampf(pow(City.TO_SUN.y / SunWay.dir.y, 0.35), 0.88, 1.45), smoothstep(-2.0, 8.0, e))
	env.tonemap_exposure = _expo * lerpf(1.0, 0.84, _eye)
	env.glow_enabled = main.quality >= 1 and night > 0.02
	env.glow_intensity = lerpf(0.0, 0.9, night)
	env.glow_hdr_threshold = lerpf(1.2, 0.85, night)
	env.glow_bloom = lerpf(0.0, 0.08, night)
	_sun_e = sun.light_energy
	_city_light(gold, dusk, wx)
	if wx:
		env.ambient_light_energy *= lerpf(1.0, 0.72, wx.rain)
		if wx.flash() > 0.0:
			# a strike lights a dark street white; by day it only lifts the shade a little
			env.ambient_light_energy = lerpf(env.ambient_light_energy * 1.35, 2.4, night)
			env.ambient_light_color = Color(0.85, 0.88, 1.0)
	# the sky as one sees it follows the hour evenly (its light and reflections go in steps, see below)
	# (v151: and the clouds as they gather: what one sees used to change in quarter steps too, and the evening sky went pink at a stroke)
	var see := _sky_cols(dusk, gold, wx.cloud if wx else 0.0)
	var sees: float = wx.rain if wx and OS.get_environment("RAIN_OLD") != "1" else 0.0
	var stand := at if e > -3.0 else City.TO_SUN
	for c: Array in [[&"sky_now_top", see.seen], [&"sky_now_hor", see.hor], [&"sky_now_gh", see.gh], [&"sky_now_gb", see.gb], [&"sky_now_cloud", see.cloud], [&"sky_now_shade", see.under],
			[&"sky_now_sunlight", sun.light_color]]:
		var l := (c[1] as Color).srgb_to_linear() * (sun.light_energy if c[0] == &"sky_now_sunlight" else 1.0)
		RenderingServer.global_shader_parameter_set(c[0], Vector3(l.r, l.g, l.b))
	RenderingServer.global_shader_parameter_set(&"sky_now_sun", stand)
	RenderingServer.global_shader_parameter_set(&"sky_now_k", Vector4(night, see.cover, sees, dusk * (1.0 - see.cq) * (1.0 - night)))
	# what it lights: only when its colours really change. Every change re-lights the whole sky (its light and reflections),
	# which the light renderer does in one frame: done every few seconds, that was a regular hitch. In full daylight
	# and deep night the colours stay the same, so nothing is redone at all.
	if force or absf(h - _sky_hours) > (0.15 if main._light() else 0.05):
		_sky_hours = h
		var was := _sky_cols(dusk, gold, cq)
		var top: Color = was.top
		var hor: Color = was.hor
		var gh: Color = was.gh
		var cover: float = was.cover
		var sq: float = wx.storm_q if wx else 0.0
		var sm := env.sky.sky_material as ShaderMaterial
		var cur_top: Color = sm.get_shader_parameter("sky_top_color")
		var cur_hor: Color = sm.get_shader_parameter("sky_horizon_color")
		var cur_gh: Color = sm.get_shader_parameter("ground_horizon_color")
		if force or _col_d(top, cur_top) + _col_d(hor, cur_hor) + _col_d(gh, cur_gh) > 0.004 or \
				absf(float(sm.get_shader_parameter("cloud_cover")) - cover) > 0.01 or \
				absf(float(sm.get_shader_parameter("storm")) - sq) > 0.01:
			_sky_sun.look_at_from_position(Vector3.ZERO, -stand, Vector3.UP)
			_sky_sun.light_energy = sun.light_energy
			_sky_sun.light_color = sun.light_color
			sm.set_shader_parameter("storm", sq)
			sky_updates += 1
			sm.set_shader_parameter("sky_top_color", top)
			sm.set_shader_parameter("sky_horizon_color", hor)
			sm.set_shader_parameter("ground_horizon_color", gh)
			sm.set_shader_parameter("ground_bottom_color", was.gb)
			sm.set_shader_parameter("sun_angle_max", lerpf(20.0, 3.0, night))
			sm.set_shader_parameter("sun_curve", lerpf(0.15, 0.05, night))
			sm.set_shader_parameter("night", night)
			sm.set_shader_parameter("cloud_color", was.cloud)
			sm.set_shader_parameter("cloud_shade", was.under)
			sm.set_shader_parameter("cloud_cover", cover)
	main.city.set_night(night)
	Car.night_k = night
	for hm in Car.head_mats:
		(hm as StandardMaterial3D).emission_energy_multiplier = night * 5.0
	Car.far_night(night)
	glow.set_night(night)
	_place_lights()


## the sky's colours at this hour under so many clouds (cq 0..1)
func _sky_cols(dusk: float, gold: float, cq: float) -> Dictionary:
	var top: Color = (_day_sky.top as Color).lerp(Color(0.17, 0.36, 0.62), dusk).lerp(Color(0.008, 0.012, 0.035), night)
	var hor: Color = (_day_sky.hor as Color).lerp(Color(0.97, 0.66, 0.42), dusk).lerp(Color(0.067, 0.105, 0.18), night)
	var gh: Color = (_day_sky.gh as Color).lerp(hor * 0.8, dusk).lerp(Color(0.03, 0.035, 0.05), night)
	var gb: Color = (_day_sky.gb as Color).lerp(Color(0.01, 0.01, 0.015), night)
	# overcast: a flat grey sky, darker at the top
	var grey := Color(0.5, 0.53, 0.57).lerp(Color(0.03, 0.035, 0.045), night)
	top = top.lerp(grey * 0.85, cq * 0.85)
	hor = hor.lerp(grey * 1.1, cq * 0.8)
	gh = gh.lerp(grey, cq * 0.6)
	# what one sees of the day's sky is the blue of real pictures of the town (measured: 104 182 248); its light stays as it was
	var seen: Color = SEEN_TOP.lerp(Color(0.17, 0.36, 0.62), dusk).lerp(Color(0.008, 0.012, 0.035), night).lerp(top, cq)
	return {"top": top, "seen": seen, "hor": hor, "gh": gh, "gb": gb, "cq": cq, "cover": lerpf(0.55, 0.97, cq),
		"cloud": Color(0.90, 0.875, 0.84).lerp(Color(1.0, 0.68, 0.45), maxf(dusk, gold * 0.35)),
		"under": Color(0.555, 0.585, 0.64).lerp(Color(0.50, 0.45, 0.49), dusk).lerp(Color(0.45, 0.47, 0.5), cq)}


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
		if main.city.quarters and not City.inside(focus.x, focus.z, 70.0):
			heads = heads.duplicate()
			heads.append_array(main.city.quarters.heads_near(focus))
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
