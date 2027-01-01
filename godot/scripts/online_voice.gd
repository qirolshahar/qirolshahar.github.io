class_name OnlineVoice
extends Node
## Voices of the players standing near each other, as in life: the microphone (only after the player has switched it on) is
## thinned to 16 kHz, one byte a sample, and sent only to those within a few steps; every friend's voice comes from where they
## stand and is gone past five metres.

const RATE := 16000
const PIECE := 640                                ## 40 ms
const FULL := 1.6                                 ## metres: as loud as it is
const FAR := 5.0                                  ## and where it has faded out
const SEND := 7.0                                 ## it is not even sent to anybody further off

static var _loud := PackedFloat32Array()          ## a byte -> the sample it stands for
static var _small := PackedByteArray()            ## a sample (-32768..32767, + 32768) -> its byte

var mic_on := false
var level := 0.0                                  ## how loud the player speaks, 0..1, for the picture of the microphone
var speaking := false
var loudness := 1.0                               ## the player's own choice for all friends
var out := Callable()                             ## gets every finished piece
var _mic: AudioStreamPlayer
var _cap: AudioEffectCapture
var _bus := -1
var _rest := PackedFloat32Array()                 ## samples waiting to make up a piece
var _pos := 0.0
var _floor := 0.006
var _hang := 0.0
var _mouths := {}                                 ## id -> Mouth
var _near := 0.0                                  ## how loud friends sound here right now


class Mouth:
	var at: AudioStreamPlayer3D
	var gen: AudioStreamGenerator
	var wait := PackedVector2Array()
	var going := false
	var heard := 0.0                              ## seconds since the last piece
	var gain := 0.0
	var loud := 0.0


static func _tables() -> void:
	if not _small.is_empty():
		return
	_loud.resize(256)
	for i in 256:
		var u := i - 128
		var a := (pow(256.0, absf(u) / 127.0) - 1.0) / 255.0
		_loud[i] = a * signf(u)
	_small.resize(65536)
	for i in 65536:
		var x := (i - 32768) / 32768.0
		_small[i] = clampi(int(roundf(signf(x) * 127.0 * log(1.0 + 255.0 * absf(x)) / log(256.0))) + 128, 0, 255)


static func pack(s: PackedFloat32Array) -> PackedByteArray:
	_tables()
	var b := PackedByteArray()
	b.resize(s.size())
	for i in s.size():
		b[i] = _small[clampi(int(s[i] * 32767.0) + 32768, 0, 65535)]
	return b


static func unpack(b: PackedByteArray) -> PackedVector2Array:
	_tables()
	var v := PackedVector2Array()
	v.resize(b.size())
	for i in b.size():
		var x := _loud[b[i]]
		v[i] = Vector2(x, x)
	return v


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## on a phone the first time asks for leave; the answer comes later (main tries again by itself)
func switch_mic(on: bool) -> bool:
	if on and OS.get_name() == "Android" and not OS.get_granted_permissions().has("android.permission.RECORD_AUDIO"):
		OS.request_permission("RECORD_AUDIO")
		return false
	if on and _mic == null:
		_bus = AudioServer.bus_count
		AudioServer.add_bus(_bus)
		AudioServer.set_bus_name(_bus, "Mikrofon")
		AudioServer.set_bus_mute(_bus, true)                 # (nobody wants to hear themselves)
		var low := AudioEffectHighPassFilter.new()
		low.cutoff_hz = 110.0
		AudioServer.add_bus_effect(_bus, low)
		var high := AudioEffectLowPassFilter.new()           # (what 16 kHz cannot carry would come back as a hiss)
		high.cutoff_hz = 6800.0
		high.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(_bus, high)
		_cap = AudioEffectCapture.new()
		_cap.buffer_length = 0.4
		AudioServer.add_bus_effect(_bus, _cap)
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "Mikrofon"
		add_child(_mic)
	mic_on = on
	if _mic:
		_rest.clear()
		_cap.clear_buffer()
		if on:
			_mic.play()
		else:
			_mic.stop()                                      # (off is off: the device is let go)
	if not on:
		speaking = false
		level = 0.0
	return true


func _process(dt: float) -> void:
	_near = 0.0
	for id: String in _mouths:
		_speak(_mouths[id], dt)
	if mic_on and _cap:
		var n := _cap.get_frames_available()
		if n > 0:
			feed(_cap.get_buffer(n), AudioServer.get_mix_rate())


## sound as the device gives it -> pieces of 40 ms, and only while somebody speaks
func feed(v: PackedVector2Array, rate: float) -> void:
	var step := rate / RATE
	while _pos < v.size():
		var i := int(_pos)
		_rest.append((v[i].x + v[i].y) * 0.5)
		_pos += step
	_pos -= v.size()
	while _rest.size() >= PIECE:
		var s := _rest.slice(0, PIECE)
		_rest = _rest.slice(PIECE)
		var e := 0.0
		for x in s:
			e += x * x
		e = sqrt(e / PIECE)
		# the room's own noise is learnt slowly; a voice stands well over it
		_floor = minf(e, _floor * 1.01 + 0.00001) if e < _floor * 2.0 else minf(_floor * 1.002, 0.03)
		_floor = clampf(_floor, 0.0015, 0.03)
		level = clampf(maxf(e * 7.0, level * 0.8), 0.0, 1.0)
		# (loudspeakers on: a friend's voice must not go back to them, so one has to be louder than that)
		var bar := maxf(_floor * 2.6, 0.006) + _near * 0.25
		_hang = 0.4 if e > bar else _hang - float(PIECE) / RATE
		speaking = _hang > 0.0
		if speaking and out.is_valid():
			# a quiet microphone is brought up, a loud one held back
			_gain = lerpf(_gain, clampf(0.13 / maxf(e, 0.01), 0.6, 5.0), 0.08) if e > bar else _gain
			for i in s.size():
				var y := s[i] * _gain
				s[i] = y / (1.0 + absf(y) * 0.35)
			out.call(pack(s))


var _gain := 1.5


## the voice of a friend comes out of `head`
func give_mouth(id: String, head: Node3D) -> void:
	take_mouth(id)
	var m := Mouth.new()
	m.gen = AudioStreamGenerator.new()
	m.gen.mix_rate = RATE
	m.gen.buffer_length = 0.5
	m.at = AudioStreamPlayer3D.new()
	m.at.stream = m.gen
	m.at.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	m.at.attenuation_filter_cutoff_hz = 20500.0
	m.at.panning_strength = 0.7
	m.at.volume_db = -80.0
	m.at.process_mode = Node.PROCESS_MODE_ALWAYS
	head.add_child(m.at)
	_mouths[id] = m


func take_mouth(id: String) -> void:
	var m: Mouth = _mouths.get(id)
	if m:
		if is_instance_valid(m.at):
			m.at.queue_free()
		_mouths.erase(id)


static func gain_at(d: float) -> float:
	var k := clampf((FAR - d) / (FAR - FULL), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## how far that friend stands from the player
func set_distance(id: String, d: float) -> void:
	var m: Mouth = _mouths.get(id)
	if m:
		m.gain = gain_at(d)


func hear(id: String, b: PackedByteArray) -> void:
	var m: Mouth = _mouths.get(id)
	if m == null or b.size() != PIECE or m.gain <= 0.0:
		return
	m.heard = 0.0
	var v := unpack(b)
	var e := 0.0
	for i in range(0, v.size(), 4):
		e += v[i].x * v[i].x
	m.loud = sqrt(e / (v.size() / 4.0))
	if m.wait.size() < RATE:                                  # (never more than a second behind)
		m.wait.append_array(v)


func talks(id: String) -> bool:
	var m: Mouth = _mouths.get(id)
	return m != null and m.heard < 0.35 and m.gain > 0.0


func _speak(m: Mouth, dt: float) -> void:
	m.heard += dt
	if not is_instance_valid(m.at) or not m.at.is_inside_tree():
		return
	m.at.volume_db = linear_to_db(maxf(m.gain * loudness, 0.0001))
	if m.heard < 0.1:
		_near = maxf(_near, m.loud * m.gain * loudness)
	if not m.going:
		# a little in store first, so that a late piece leaves no hole
		if m.wait.size() < PIECE * 3 and not (m.wait.size() > 0 and m.heard > 0.16):
			return
		m.going = true
		m.at.play()
	var pb := m.at.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var n := mini(pb.get_frames_available(), m.wait.size())
	if n > 0:
		pb.push_buffer(m.wait.slice(0, n))
		m.wait = m.wait.slice(n)
	elif m.heard > 0.7:
		m.going = false
		m.at.stop()
