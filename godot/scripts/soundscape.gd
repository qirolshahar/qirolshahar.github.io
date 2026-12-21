class_name Soundscape
extends Node
## Everything you hear that is not a gunshot or a door: the player's engine (made at six engine speeds, on and off the
## throttle, crossfaded by the rpm of a simple gearbox, so it never sounds like a sped-up tape), tyres on the road,
## wind, tyre squeal when the car slides or brakes hard, brake squeal as it stops, a clunk at each gear change,
## metal scraping along walls, crashes that grow with the impact, the thud of hitting a person, bumps,
## the engines of the cars driving past, the city's hum, distant horns, birds by day, crickets at night, footsteps.
## Each car model has its own engine (ENGINE_OF, sfx/engines/<set>/, from tools/import_engine.py); the other vehicle and
## impact sounds are made by tools/make_sfx.py (in sfx/); the ambience is synthesized while the game loads.

const RATE := 22050
const RPMS := [800.0, 1500.0, 2500.0, 3500.0, 4800.0, 6200.0]
const GEARS := [0.0, 8.5, 16.0, 24.0, 33.0, 44.0, 60.0]   ## m/s where each gear tops out
## Which engine each car model has (sfx/engines/<set>/). The recorded sets are from Stunt Rally 3 (CryHam, CC BY 4.0,
## made in engine-sim); "dd" is the sedan from Drive & Destroy SFX (Rasterloom, tools/import_dd.py); "ev" is an electric motor made by tools/make_sfx.py. Models not listed get DEFAULT_ENGINE.
const DEFAULT_ENGINE := "dd"
# Field-recorded inline-four stand-in for the Gentra; see ASSET-CREDITS.
const RECORDED_I4 := "recorded_i4"
const ENGINE_OF := {
	"chevrolet_gentra": RECORDED_I4,
	"chevrolet_malibu_2022":"tsp", "chevrolet_tahoe_2007":"ct-v8", "hyundai_tucson_2015":"tsu",
	"generic_hatchback_2007":"su-mid", "generic_sedan_1991":"su-low", "generic_sedan_1995":"su-mid",
	"mercedes_sl65amg_2008_black": "v12d", "audi_q7_2015": "b-v8", "mercedes_g_class_2008": "b-v8",
	"generic_suv_1965": "gv8", "generic_wagon_1980": "ct-v8", "mazda_titan_1992": "ds8",
	"bmw_x4_2014": "b-i6r", "nissan_skyline_gtr_1989": "b-i6r", "volvo_v60_polestar_2013": "b-i6r",
	"nissan_350z_2003": "b-i6r", "generic_sedan_1999": "dd", "generic_sedan_2003": "dd", "audi_tt_2014_roadster": "tsp", "honda_prelude_1983": "su-low",
	"mini_countryman_2017": "tsp", "chevrolet_cobalt_2014": "dd", "dacia_duster_2010": "dd",
	"generic_sedan_1990": "dd", "generic_sedan_1994": "dd", "generic_sedan_1998": "dd",
	"fiat_ducato_2014": "ds8", "iveco_daily_1982": "ds8", "iveco_daily_2019": "ds8", "mercedes_sprinter_2006": "ds8",
	"mitsubishi_delica_1986": "ds8", "shacman_x6000_2019": "ds8", "generic_van_1992": "ds8",
	"tesla_model3_2017": "ev", "hyundai_ioniq_5_2022": "ev", "volvo_ex30_2024": "ev", "gmc_hummer_2021": "ev",
}

var main: Node
var _on: Array[AudioStreamPlayer] = []      ## engine layers, throttle open
var _off: Array[AudioStreamPlayer] = []     ## engine layers, coasting
var _road: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _scrape: AudioStreamPlayer
var _city: AudioStreamPlayer
var _night: AudioStreamPlayer
var _rain: AudioStreamPlayer                 ## rain (and the storm's thunder), from Weather
var _storm: AudioStreamPlayer
var _cafe: AudioStreamPlayer3D               ## people talking at the nearest pavement cafe
var _cafe_t := 0.0
var _gust: AudioStreamPlayer               ## the open-air wind out on the hills, louder the higher you stand
var _horn: AudioStreamPlayer3D
var _bird: AudioStreamPlayer3D
var _step: AudioStreamPlayer3D
var _shots: Array[AudioStreamPlayer3D] = []  ## one-shots: crashes, hits, squeals (a few can overlap)
var _shot_i := 0
var _crash_light: Array[AudioStream] = []
var _crash_heavy: Array[AudioStream] = []
var _body: Array[AudioStream] = []
var _squeal: Array[AudioStream] = []
var _gear_snd: AudioStream
var _start_snd: AudioStream
var _bump_snd: AudioStream
var _passing: Array[AudioStreamPlayer3D] = []
var _pass_cars: Array = [null, null, null]
var _birds: Array[AudioStreamWAV] = []
var _rpm := 900.0
var _thr := 0.0
var _load := 0.0
var _gear := 1
var _shift_t := 0.0
var _skid_v := 0.0
var _slide_t := 0.0
var _scrape_v := 0.0
var _fast_brake := false
var _prev_vel := Vector3.ZERO
var _impact_t := 0.0
var _engine_on := false
var _set := ""                                ## the engine set the layers hold now
var _pass_set: Array[String] = ["", "", ""]   ## and the one each passing-car voice holds
var _horn_t := 8.0
var _bird_t := 3.0
var _walked := 0.0
var _last_hero := Vector3.ZERO
var _pass_t := 0.0
var _rng := RandomNumberGenerator.new()
var stats := {"rpm_max": 0.0, "skid_max": 0.0, "gears": 0, "squeals": 0, "crashes": 0, "hits": 0, "bumps": 0}   ## for the self-test


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	for r in RPMS:
		_on.append(_player2d(null, -80.0))
		_off.append(_player2d(null, -80.0))
	_use_engine(DEFAULT_ENGINE)
	_road = _player2d(_sfx("road"), -80.0)
	_wind = _player2d(_sfx("wind"), -80.0)
	_skid = _player2d(_sfx("skid"), -80.0)
	_scrape = _player2d(_sfx("scrape"), -80.0)
	for k in 3:
		_crash_light.append(_sfx("crash_light_%d" % k))
		_crash_heavy.append(_sfx("crash_heavy_%d" % k))
		_body.append(_sfx("body_hit_%d" % k))
	for k in 2:
		_squeal.append(_sfx("brake_squeal_%d" % k))
	_gear_snd = _sfx("gear")
	_start_snd = _sfx("engine_start")
	_bump_snd = _sfx("bump")
	for k in 5:
		var sp := AudioStreamPlayer3D.new()
		sp.unit_size = 8.0
		sp.max_distance = 120.0
		sp.attenuation_filter_cutoff_hz = 9000.0
		add_child(sp)
		_shots.append(sp)
	# real recordings (see assets/ASSET-CREDITS.md): birds in the trees by day, crickets at night
	_city = _player2d(_amb("amb_birds"), -60.0)
	_night = _player2d(_amb("amb_crickets"), -60.0)
	_cafe = AudioStreamPlayer3D.new()
	_cafe.stream = _amb("amb_cafe")
	_cafe.unit_size = 5.0
	_cafe.max_distance = 40.0
	_cafe.volume_db = -6.0
	add_child(_cafe)
	_rain = _player2d(_amb("amb_rain"), -80.0)
	_storm = _player2d(_amb("amb_storm"), -80.0)
	_city.play()
	_night.play()
	_gust = _player2d(_sfx("wind"), -80.0)
	_gust.pitch_scale = 0.62
	_gust.play()
	var by: AudioStream = _engine_sfx(DEFAULT_ENGINE, "on", 1500.0)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.stream = by
		p.unit_size = 4.0
		p.max_distance = 70.0
		p.volume_db = -60.0
		p.attenuation_filter_cutoff_hz = 2500.0
		add_child(p)
		p.play(_rng.randf() * 1.2)
		_passing.append(p)
	_horn = AudioStreamPlayer3D.new()
	_horn.stream = load("res://assets/sfx/horn.mp3") as AudioStream
	_horn.unit_size = 30.0
	_horn.attenuation_filter_cutoff_hz = 3000.0
	add_child(_horn)
	for k in 3:
		_birds.append(_make_bird(k))
	_bird = AudioStreamPlayer3D.new()
	_bird.unit_size = 12.0
	_bird.volume_db = -10.0
	add_child(_bird)
	_step = AudioStreamPlayer3D.new()
	var st := load("res://assets/sfx/step_stone01.mp3") as AudioStream if ResourceLoader.exists("res://assets/sfx/step_stone01.mp3") else null
	_step.stream = st if st else _make_step()
	_step.unit_size = 3.0
	_step.max_polyphony = 2
	add_child(_step)


## a looped real ambience recording from sfx/amb (made by tools/make_ambience.py)
func _amb(n: String) -> AudioStream:
	var st := load("res://sfx/amb/" + n + ".ogg") as AudioStreamOggVorbis
	if st:
		st.loop = true
	return st


func _sfx(n: String) -> AudioStream:
	return load("res://sfx/" + n + ".wav") as AudioStream


static func engine_of(model: String) -> String:
	return ENGINE_OF.get(model, DEFAULT_ENGINE)


func _engine_sfx(set_name: String, kind: String, rpm: float) -> AudioStream:
	var stream := load("res://sfx/engines/%s/engine_%s_%d.wav" % [set_name, kind, int(rpm)]) as AudioStreamWAV
	if stream and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		# Older PCM engine assets have no embedded loop points. Leave one-shots
		# alone, and keep all RPM layers running during an uninterrupted drive.
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


## put another engine's recordings into the layers (when the player gets into a different car)
func _use_engine(set_name: String) -> void:
	if set_name == _set:
		return
	_set = set_name
	_shift_t=0.0
	_gear=1
	_load=0.0
	_thr=0.0
	for k in RPMS.size():
		var was := _on[k].playing
		_on[k].stream = _engine_sfx(set_name, "on", RPMS[k])
		_off[k].stream = _engine_sfx(set_name, "off", RPMS[k])
		if was:
			_on[k].play(_rng.randf() * 0.5)
			_off[k].play(_rng.randf() * 0.5)


## a looping recording faded towards a level; stopped while silent
func _loop_to(p: AudioStreamPlayer, level: float, dt: float) -> void:
	if level < 0.01 and p.volume_db < -50.0:
		if p.playing:
			p.stop()
		return
	if not p.playing:
		p.volume_db = -60.0
		p.play(_rng.randf() * 20.0)
	p.volume_db = lerpf(p.volume_db, linear_to_db(level * 0.8 + 0.0001), 1.0 - exp(-1.5 * dt))


func _player2d(s: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p


## a one-shot at a place in the world (the oldest of the five players gives way when all are busy)
func _shot(s: AudioStream, at: Vector3, db: float, pitch := 1.0) -> void:
	if s == null:
		return
	var p := _shots[_shot_i]
	_shot_i = (_shot_i + 1) % _shots.size()
	p.stream = s
	p.global_position = at
	p.volume_db = db
	p.pitch_scale = pitch * _rng.randf_range(0.94, 1.06)
	p.play()


## a crash: how hard decides the sound, from a knock to metal folding and glass breaking
func impact(strength: float, at: Vector3) -> void:
	if _impact_t > 0.0 or strength < 2.0:
		return
	_impact_t = 0.25
	stats.crashes += 1
	if strength < 7.0:
		_shot(_crash_light[_rng.randi() % 3], at, lerpf(-14.0, -3.0, (strength - 2.0) / 5.0))
	else:
		_shot(_crash_heavy[_rng.randi() % 3], at, lerpf(-3.0, 2.0, clampf((strength - 7.0) / 10.0, 0.0, 1.0)))


## the car hitting a person
func body_hit(at: Vector3) -> void:
	stats.hits += 1
	_shot(_body[_rng.randi() % 3], at, -2.0)


# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	var car: Car = main.car
	_impact_t = maxf(_impact_t - dt, 0.0)
	_tick_engine(dt, car)
	_tick_city(dt, car)
	_tick_passing(dt, car)
	_tick_steps(dt, car)


func _fade_all(dt: float) -> bool:
	var still_playing := false
	for p in _on + _off + [_road, _wind, _skid, _scrape]:
		var a: AudioStreamPlayer = p
		a.volume_db = move_toward(a.volume_db, -80.0, dt * 120.0)
		if a.volume_db <= -79.0 and a.playing:
			a.stop()
		still_playing = still_playing or a.playing
	return still_playing


func _tick_engine(dt: float, car: Car) -> void:
	if car == null or not is_instance_valid(car):
		if _engine_on:
			_engine_on = _fade_all(dt)
		_rpm = 900.0
		_skid_v = 0.0
		_scrape_v = 0.0
		return
	_use_engine(engine_of(car.model_id))
	if not _engine_on or not _on[0].playing:
		if not _engine_on and _set!="ev":
			_shot(_start_snd, car.global_position, -8.0, 1.0)   # the starter turning over as you get in
		_engine_on = true
		for p in _on + _off + [_road, _wind, _skid, _scrape]:
			var a: AudioStreamPlayer = p
			a.volume_db = -80.0
			a.play(_rng.randf() * 0.5)
		_prev_vel = car.linear_velocity
	var th := Input.get_action_strength("move_fwd") - Input.get_action_strength("move_back")
	var vel := car.linear_velocity
	var v := vel.length()
	var fwd_v := vel.dot(car.global_transform.basis.z)
	var pushing := (th > 0.05 and fwd_v > -1.0) or (th < -0.05 and fwd_v < 1.0)   # throttle, or reversing
	_thr = lerpf(_thr, absf(th) if pushing else 0.0, 1.0 - exp(-10.0 * dt))
	# gearbox: which gear this speed is in, and how far through it
	var ev := _set == "ev"
	var g := 1
	while not ev and g < GEARS.size() - 1 and v > GEARS[g]:
		g += 1
	if g != _gear:
		if not ev and g > _gear and _thr > 0.3:
			_shift_t = 0.22          # the revs drop for a moment while the clutch is in
			stats.gears += 1
			_shot(_gear_snd, car.global_position, -14.0)
		_gear = g
	_shift_t = maxf(_shift_t - dt, 0.0)
	var lo: float = GEARS[g - 1]
	var hi: float = GEARS[g]
	var f := clampf((v - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
	var want := lerpf(1700.0 if g > 1 else 850.0, 5800.0, f)
	if ev:
		want = 820.0 + clampf(v / 50.0, 0.0, 1.0) * 5300.0    # an electric motor: one gear, the whine just follows speed
	if v < 1.5 and not ev:
		want = 820.0 + _thr * 3200.0          # standing: revving in neutral
	if not ev and car.handbraking and _thr > 0.3:
		want = maxf(want, 2500.0 + _thr * 2500.0)
	if _set=="ds8":want=clampf(want*0.68,730.0,3700.0)
	if _shift_t > 0.0 and not ev:
		want *= 0.7
	_rpm = lerpf(_rpm, want, 1.0 - exp(-(8.0 if want > _rpm else 4.0) * dt))
	_load = lerpf(_load, _thr if _shift_t <= 0.0 else 0.0, 1.0 - exp(-12.0 * dt))
	# crossfade the two layers either side of the rpm (equal power), and pitch each a little toward it
	var j := 0
	while j < RPMS.size() - 2 and _rpm > RPMS[j + 1]:
		j += 1
	var u := clampf((_rpm - RPMS[j]) / (RPMS[j + 1] - RPMS[j]), 0.0, 1.0)
	var loud := lerpf(0.55, 1.0, _load) * lerpf(0.8, 1.0, clampf(_rpm / 6000.0, 0.0, 1.0))
	if ev:loud*=0.68*smoothstep(0.01,1.25,v)
	for k in RPMS.size():
		var w := 0.0
		if k == j:
			w = cos(u * PI * 0.5)
		elif k == j + 1:
			w = sin(u * PI * 0.5)
		var pitch := clampf(_rpm / RPMS[k], 0.5, 2.0)
		_on[k].pitch_scale = pitch
		_off[k].pitch_scale = pitch
		_on[k].volume_db = linear_to_db(w * sqrt(_load) * loud + 0.00001) - 4.0
		_off[k].volume_db = linear_to_db(w * sqrt(1.0 - _load) * loud + 0.00001) - 6.0
	# tyres on the road and the wind, both growing with speed
	var sp := clampf(v / 40.0, 0.0, 1.0)
	_road.volume_db = linear_to_db(sp * 0.7 + 0.00001) - 4.0
	_road.pitch_scale = 0.75 + sp * 0.6
	_wind.volume_db = linear_to_db(maxf(0.0, (v - 12.0) / 35.0) * 0.8 + 0.00001) - 6.0
	_wind.pitch_scale = 0.8 + sp * 0.5
	# tyre squeal: sliding, a locked handbrake, or braking hard at speed
	var slip := car.tyre_slip()
	if car.handbraking and v > 4.0:
		slip = maxf(slip, clampf(v / 15.0, 0.4, 1.0))
	if car.braking > 0.6 and v > 7.0:
		slip = maxf(slip, (car.braking - 0.5) * clampf((v - 7.0) / 12.0, 0.0, 1.0) * 1.4)
	slip = clampf((slip - 0.45) / 0.55, 0.0, 1.0)   # turning the wheel is silent: only a real slide or the handbrake
	if v < 2.0:
		slip = 0.0
	# and only once it lasts: a quick twitch of the wheel makes no sound
	_slide_t = minf(_slide_t + dt, 0.6) if slip > 0.05 else maxf(_slide_t - dt * 2.0, 0.0)
	if not car.handbraking:
		slip *= clampf((_slide_t - 0.2) / 0.3, 0.0, 1.0)
	_skid_v = lerpf(_skid_v, slip, 1.0 - exp(-(14.0 if slip > _skid_v else 7.0) * dt))
	_skid.volume_db = linear_to_db(_skid_v * 0.8 + 0.00001) - 7.0
	stats.rpm_max = maxf(stats.rpm_max, _rpm)
	stats.skid_max = maxf(stats.skid_max, _skid_v)
	_skid.pitch_scale = 0.85 + clampf(v / 30.0, 0.0, 1.0) * 0.25
	# brakes squeal as the car comes to a stop
	if car.braking > 0.6 and v > 10.0:
		_fast_brake = true
	elif _fast_brake and v < 3.0 and car.braking > 0.1:
		_fast_brake = false
		stats.squeals += 1
		_shot(_squeal[_rng.randi() % 2], car.global_position, -21.0)
	elif car.braking <= 0.05 and v > 6.0:
		_fast_brake = false
	# scraping: the body (not the wheels) rubbing on anything while moving
	var rubbing := false
	for b in car.get_colliding_bodies():
		if not (b is Ped):
			rubbing = true
			break
	var scrape := clampf((v - 1.5) / 10.0, 0.0, 1.0) if rubbing else 0.0
	_scrape_v = lerpf(_scrape_v, scrape, 1.0 - exp(-(20.0 if scrape > _scrape_v else 9.0) * dt))
	_scrape.volume_db = linear_to_db(_scrape_v * 0.8 + 0.00001) - 4.0
	_scrape.pitch_scale = 0.8 + _scrape_v * 0.4


## every physics step while driving: crashes and bumps, from how suddenly the car's velocity changed
func car_physics(car: Car, dt: float) -> void:
	var vel := car.linear_velocity
	var dvel := vel - _prev_vel
	_prev_vel = vel
	if not _engine_on:
		return
	var hit := Vector3(dvel.x, 0, dvel.z).length() - dt * 15.0     # what normal driving can't do in one step
	if hit > 2.0:
		impact(hit, car.global_position)
		car.hit(hit)
	elif dvel.y > 2.2 and _impact_t <= 0.0:
		_impact_t = 0.3
		stats.bumps += 1
		_shot(_bump_snd, car.global_position, lerpf(-14.0, -4.0, clampf((dvel.y - 2.2) / 4.0, 0.0, 1.0)))


func _tick_city(dt: float, car: Car) -> void:
	var night: float = main.daynight.night if main.daynight else 0.0
	var inside: bool = car != null
	# out past the ring the city's hum and horns fall away, and up on the hills the wind takes over
	var at0: Vector3 = main.cam.global_position if main.cam else Vector3.ZERO
	var out := smoothstep(560.0, 950.0, maxf(absf(at0.x), absf(at0.z)))
	var high := clampf((at0.y - 15.0) / 70.0, 0.0, 1.0)
	# (a car's cabin muffles the street)
	var wx = main.weather
	var rain: float = wx.rain if wx else 0.0
	var storm: float = rain if wx and wx.state == "storm" else 0.0
	var birds := clampf(1.0 - night * 1.6, 0.0, 1.0) * (0.35 if inside else 1.0) * (1.0 - clampf(rain * 1.5, 0.0, 1.0))
	_loop_to(_rain, rain * (0.7 if inside else 1.0), dt)
	_loop_to(_storm, storm * (0.6 if inside else 0.9), dt)
	_city.volume_db = lerpf(_city.volume_db, linear_to_db(birds * 0.55 + 0.0001), 1.0 - exp(-2.0 * dt))
	_cafe_t -= dt
	if _cafe_t <= 0.0 and main.city:
		_cafe_t = 1.0
		var best := 45.0 * 45.0
		var spot := Vector3.ZERO
		for c in main.city.cafes:
			var d := (c[0] as Vector3).distance_squared_to(at0)
			if d < best:
				best = d
				spot = c[0]
		if spot != Vector3.ZERO:
			_cafe.global_position = spot + Vector3(0, 1.2, 0)
			if not _cafe.playing:
				_cafe.play(_rng.randf() * 30.0)
		elif _cafe.playing:
			_cafe.stop()
	_cafe.volume_db = -6.0 - (10.0 if inside else 0.0)
	var g := (out * 0.18 + high * 0.55) * (0.35 if inside else 1.0) * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.0007))
	_gust.volume_db = lerpf(_gust.volume_db, linear_to_db(g + 0.0001) - 4.0, 1.0 - exp(-1.5 * dt))
	_night.volume_db = lerpf(_night.volume_db, linear_to_db(clampf(night * 1.4 - 0.4, 0.0, 1.0) * 0.5 + 0.0001) - (8.0 if inside else 0.0),
		1.0 - exp(-1.0 * dt))
	var at: Vector3 = main.cam.global_position
	_horn_t -= dt
	if _horn_t <= 0.0 and out > 0.6:
		_horn_t = 5.0
	elif _horn_t <= 0.0:
		_horn_t = _rng.randf_range(7.0, 22.0) * (1.0 + night * 2.0)
		var a := _rng.randf() * TAU
		_horn.global_position = at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(45.0, 110.0)
		_horn.pitch_scale = _rng.randf_range(0.8, 1.15)
		_horn.volume_db = _rng.randf_range(-14.0, -6.0)
		_horn.play()
	_bird_t -= dt
	if _bird_t <= 0.0:
		_bird_t = _rng.randf_range(2.5, 9.0)
		if false:
			var a2 := _rng.randf() * TAU
			_bird.stream = _birds[_rng.randi() % _birds.size()]
			_bird.global_position = at + Vector3(cos(a2), _rng.randf_range(4.0, 9.0), sin(a2)) * _rng.randf_range(10.0, 30.0)
			_bird.pitch_scale = _rng.randf_range(0.85, 1.2)
			_bird.play()


## the three nearest moving cars of the traffic each get an engine that follows them
func _tick_passing(dt: float, car: Car) -> void:
	_pass_t -= dt
	var at: Vector3 = main.cam.global_position
	if _pass_t <= 0.0:
		_pass_t = 0.3
		var best: Array = []
		for tc in main.traffic.cars:
			var t: TrafficCar = tc
			if not t.visible:
				continue
			var d := t.where.distance_squared_to(at)
			if d > 70.0 * 70.0:
				continue
			best.append([d, t])
		best.sort_custom(func(a, b): return a[0] < b[0])
		for i in _passing.size():
			_pass_cars[i] = best[i][1] if i < best.size() else null
	for i in _passing.size():
		var p := _passing[i]
		var t = _pass_cars[i]
		if t == null or not is_instance_valid(t):
			p.volume_db = move_toward(p.volume_db, -60.0, dt * 60.0)
			continue
		var tc: TrafficCar = t
		var es := engine_of(tc.model_id)
		if es != _pass_set[i]:                # each passing car with its own engine
			_pass_set[i] = es
			p.stream = _engine_sfx(es, "on", 1500.0)
			if p.stream:
				p.play(_rng.randf() * minf(1.2, p.stream.get_length() * 0.8))
		p.global_position = tc.where
		var r := 900.0 + clampf(tc.speed / 14.0, 0.0, 1.0) * 2200.0
		p.pitch_scale = lerpf(p.pitch_scale, clampf(r / 1500.0, 0.6, 2.0), 1.0 - exp(-4.0 * dt))
		p.volume_db = move_toward(p.volume_db, -9.0 + clampf(tc.speed / 14.0, 0.0, 1.0) * 4.0, dt * 40.0)


func _tick_steps(dt: float, car: Car) -> void:
	var h: Hero = main.hero
	var pos := h.global_position
	if car != null or not h.visible or h.hold or not h.is_on_floor():
		_last_hero = pos
		_walked = 0.0
		return
	var d := Vector2(pos.x - _last_hero.x, pos.z - _last_hero.z).length()
	_last_hero = pos
	if d > 2.0:
		return       # teleported
	var v := d / maxf(dt, 0.001)
	_walked += d
	var stride := 0.7 if v < 2.0 else (0.95 if v < 3.5 else 1.2)
	if _walked >= stride and v > 0.4:
		_walked = 0.0
		_step.global_position = pos
		_step.pitch_scale = _rng.randf_range(0.88, 1.12)
		_step.volume_db = lerpf(-14.0, -4.0, clampf(v / 4.0, 0.0, 1.0))
		_step.play()


# ---------------------------------------------------------------- synthesis
static func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var k := 0.9 / peak
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * k, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w


## seamless white noise through a one-pole low-pass run round the loop twice (so the end meets the start)
func _noise(n: int, a: float) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		raw[i] = _rng.randf() * 2.0 - 1.0
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for _round in 2:
		for i in n:
			y += a * (raw[i] - y)
			out[i] = y
	return out


## the city far off: a deep rumble of traffic with a slow swell, and a thinner wash above it
func _make_city() -> AudioStreamWAV:
	var n := RATE * 8
	var low := _noise(n, 0.02)
	var mid := _noise(n, 0.12)
	var mid2 := _noise(n, 0.04)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / n
		var swell := 0.75 + 0.25 * sin(TAU * 3.0 * t) * sin(TAU * 2.0 * t + 1.0)
		s[i] = low[i] * 2.2 * swell + (mid[i] - mid2[i]) * 0.5 * (0.8 + 0.2 * sin(TAU * 5.0 * t))
	return _wav(s, true)


## crickets: trills of a high tone, a few insects out of step with each other
func _make_crickets() -> AudioStreamWAV:
	var n := RATE * 4
	var s := PackedFloat32Array()
	s.resize(n)
	var bugs := [[4300.0, 0.0, 15.0], [4700.0, 0.37, 12.0], [3900.0, 0.71, 18.0]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for b in bugs:
			var chirp := fmod(t * 1.0 + b[1], 1.0)           # one trill a second
			var on := 1.0 if chirp < 0.35 else 0.0
			var pulse := 0.5 + 0.5 * sin(TAU * b[2] * 2.0 * t)
			v += sin(TAU * b[0] * t) * on * pulse * pulse * 0.3
		s[i] = v
	return _wav(s, true)


## a bird: a few quick whistled notes sliding up or down
func _make_bird(k: int) -> AudioStreamWAV:
	var n := int(RATE * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := 3 + k
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var slot := t / 1.0 * notes
		var j := int(slot)
		var u := slot - j
		var dur := 0.55
		var v := 0.0
		if j < notes and u < dur:
			var q := u / dur
			var f := 2600.0 + k * 500.0 + (1400.0 * q if (j + k) % 2 == 0 else 1400.0 * (1.0 - q)) + 120.0 * sin(TAU * 30.0 * t)
			ph += TAU * f / RATE
			v = sin(ph) * sin(PI * q)
		s[i] = v
	return _wav(s, false)


## fallback footstep when the recording is missing: a soft thud with a scuff
func _make_step() -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var nz := _noise(n, 0.3)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 90.0 * t) * 0.8 + nz[i]) * exp(-t * 45.0)
	return _wav(s, false)
