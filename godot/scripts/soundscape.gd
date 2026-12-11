class_name Soundscape
extends Node
## Everything you hear that is not a single event: the player's engine (rpm from a simple gearbox, so it climbs,
## drops at each gear change and growls on the throttle) with tyre and wind roar, the engines of the cars driving
## past, the city's hum, distant horns, birds by day and crickets at night, and the hero's footsteps.
## The engine and the ambience are synthesized once while the game loads (no recordings needed), as seamless loops.

const RATE := 22050
const ENGINE_RPM := 1800.0          ## the rpm the engine loop was made at (pitch 1.0)
const GEARS := [0.0, 8.5, 16.0, 24.0, 33.0, 44.0, 60.0]   ## m/s where each gear tops out

var main: Node
var _engine: AudioStreamPlayer
var _roar: AudioStreamPlayer
var _city: AudioStreamPlayer
var _night: AudioStreamPlayer
var _horn: AudioStreamPlayer3D
var _bird: AudioStreamPlayer3D
var _step: AudioStreamPlayer3D
var _passing: Array[AudioStreamPlayer3D] = []
var _pass_cars: Array = [null, null, null]
var _birds: Array[AudioStreamWAV] = []
var _rpm := 900.0
var _thr := 0.0
var _gear := 1
var _shift_t := 0.0
var _horn_t := 8.0
var _bird_t := 3.0
var _walked := 0.0
var _last_hero := Vector3.ZERO
var _pass_t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	var eng := _make_engine()
	_engine = _player2d(eng, -60.0)
	_roar = _player2d(_make_noise(2.0, 0.08, 0.6), -60.0)
	_city = _player2d(_make_city(), -20.0)
	_night = _player2d(_make_crickets(), -60.0)
	_city.play()
	_night.play()
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.stream = eng
		p.unit_size = 4.0
		p.max_distance = 70.0
		p.volume_db = -60.0
		p.attenuation_filter_cutoff_hz = 2500.0
		add_child(p)
		p.play(_rng.randf() * 0.4)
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


func _player2d(s: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p


# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	var car: Car = main.car
	_tick_engine(dt, car)
	_tick_city(dt, car)
	_tick_passing(dt, car)
	_tick_steps(dt, car)


func _tick_engine(dt: float, car: Car) -> void:
	if car == null or not is_instance_valid(car):
		_engine.volume_db = move_toward(_engine.volume_db, -60.0, dt * 80.0)
		_roar.volume_db = move_toward(_roar.volume_db, -60.0, dt * 80.0)
		if _engine.volume_db <= -59.0 and _engine.playing:
			_engine.stop()
			_roar.stop()
		_rpm = 900.0
		return
	if not _engine.playing:
		_engine.play()
		_roar.play()
	var th := Input.get_action_strength("move_fwd") - Input.get_action_strength("move_back")
	_thr = lerpf(_thr, absf(th), 1.0 - exp(-8.0 * dt))
	var v := car.linear_velocity.length()
	# gearbox: which gear this speed is in, and how far through it
	var g := 1
	while g < GEARS.size() - 1 and v > GEARS[g]:
		g += 1
	if g != _gear:
		_shift_t = 0.18          # the revs dip for a moment while the clutch is in
		_gear = g
	_shift_t = maxf(_shift_t - dt, 0.0)
	var lo: float = GEARS[g - 1]
	var hi: float = GEARS[g]
	var f := clampf((v - lo) / maxf(hi - lo, 0.1), 0.0, 1.0)
	var want := lerpf(1500.0 if g > 1 else 900.0, 5600.0, f) + _thr * 500.0
	if v < 1.0:
		want = 850.0 + _thr * 2600.0          # standing: revving in neutral
	if _shift_t > 0.0:
		want *= 0.72
	_rpm = lerpf(_rpm, want, 1.0 - exp(-(9.0 if want > _rpm else 5.0) * dt))
	_engine.pitch_scale = clampf(_rpm / ENGINE_RPM, 0.4, 3.4)
	_engine.volume_db = lerpf(-17.0, -6.0, _thr) + f * 2.0
	_roar.volume_db = linear_to_db(clampf(v / 40.0, 0.0, 1.0) * 0.6 + 0.0001)
	_roar.pitch_scale = 0.7 + clampf(v / 50.0, 0.0, 1.0) * 0.8


func _tick_city(dt: float, car: Car) -> void:
	var night: float = main.daynight.night if main.daynight else 0.0
	var inside: bool = car != null
	# a car's cabin muffles the street
	_city.volume_db = lerpf(_city.volume_db, lerpf(-17.0, -26.0, night) - (6.0 if inside else 0.0), 1.0 - exp(-2.0 * dt))
	_night.volume_db = lerpf(_night.volume_db, linear_to_db(clampf(night * 1.4 - 0.4, 0.0, 1.0) * 0.5 + 0.0001) - (8.0 if inside else 0.0),
		1.0 - exp(-1.0 * dt))
	var at: Vector3 = main.cam.global_position
	_horn_t -= dt
	if _horn_t <= 0.0:
		_horn_t = _rng.randf_range(7.0, 22.0) * (1.0 + night * 2.0)
		var a := _rng.randf() * TAU
		_horn.global_position = at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(45.0, 110.0)
		_horn.pitch_scale = _rng.randf_range(0.8, 1.15)
		_horn.volume_db = _rng.randf_range(-14.0, -6.0)
		_horn.play()
	_bird_t -= dt
	if _bird_t <= 0.0:
		_bird_t = _rng.randf_range(2.5, 9.0)
		if night < 0.3 and not inside:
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
		p.global_position = tc.where
		var r := 900.0 + clampf(tc.speed / 14.0, 0.0, 1.0) * 2200.0
		p.pitch_scale = lerpf(p.pitch_scale, r / ENGINE_RPM, 1.0 - exp(-4.0 * dt))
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


## a four-cylinder at 1800 rpm: a firing pulse every 1/60 s over the crank's half order, with a rough exhaust edge
func _make_engine() -> AudioStreamWAV:
	var n := RATE / 2                 # 0.5 s: a whole number of every component's periods, so it loops cleanly
	var f0 := 60.0
	var s := PackedFloat32Array()
	s.resize(n)
	var amps := [0.35, 1.0, 0.25, 0.6, 0.15, 0.4, 0.1, 0.25, 0.08, 0.15, 0.05, 0.1]
	var ph := []
	for k in amps.size():
		ph.append(_rng.randf() * TAU)
	var rough := _noise(n, 0.35)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in amps.size():
			v += amps[k] * sin(TAU * f0 * 0.5 * (k + 1) * t + ph[k])
		# each firing: a short burst of exhaust noise
		var fp := fmod(t * f0, 1.0)
		v += rough[i] * exp(-fp * 9.0) * 1.4
		s[i] = tanh(v * 0.6)
	return _wav(s, true)


func _make_noise(secs: float, a: float, gain: float) -> AudioStreamWAV:
	var s := _noise(int(RATE * secs), a)
	for i in s.size():
		s[i] *= gain
	return _wav(s, true)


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
