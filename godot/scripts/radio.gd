class_name Radio
extends Node
## The car radio: three stations, each one of the game's own tracks (tools/make_radio.py), on a loop. R changes the
## station while you drive, the last one is remembered, and a station keeps "playing" while you are not tuned in, so
## coming back to it picks up later in the song, as on a real radio.

const STATIONS := [
	["Qirol FM", "Qalbim boy", "res://assets/music/qoshiq.mp3"],
	["Doira FM", "Lazgi ritmi", "res://radio/lazgi.ogg"],
	["Kechki FM", "Kechki shahar", "res://radio/kechki.ogg"],
	["Yo'l FM", "Katta yo'l", "res://radio/yol.ogg"],
]
const VOLUME_DB := -9.0

var main: Node
var station := 0          ## -1 = off
var _player: AudioStreamPlayer
var _streams: Array[AudioStream] = []
var _on := false
var _clock := 0.0
var _offsets: Array[float] = []
var _static: AudioStreamPlayer       ## a second of tuning hiss when the radio comes on or the station changes
var _ad: AudioStreamPlayer           ## adverts between the songs (the music dips under them)
var _ad_t := 70.0
var _ads: Array[AudioStream] = []


func setup(m: Node) -> void:
	main = m
	_player = AudioStreamPlayer.new()
	_player.volume_db = -80.0
	add_child(_player)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for s in STATIONS:
		var st := load(s[2]) as AudioStream
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = true
		_streams.append(st)
		_offsets.append(rng.randf() * 60.0)
	# the owner's song starts from the singing, not the long intro
	_offsets[0] = 0.0
	_static = AudioStreamPlayer.new()
	_static.stream = _hiss()
	_static.volume_db = -20.0
	add_child(_static)
	_ad = AudioStreamPlayer.new()
	_ad.volume_db = -6.0
	add_child(_ad)
	for i in 5:
		var a := load("res://assets/vox/ad_%d.mp3" % (i + 1)) as AudioStream
		if a:
			if a is AudioStreamMP3:
				(a as AudioStreamMP3).loop = false
			_ads.append(a)


## radio hiss: filtered noise that fades out over about a second
func _hiss() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 1.0)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	for i in n:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.45)
		var env := minf(float(i) / 600.0, 1.0) * pow(1.0 - float(i) / float(n), 1.5)
		data.encode_s16(i * 2, int(clampf(lp * env * 0.8, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func _play_current() -> void:
	if _static:
		_static.play()
	if station < 0 or _streams[station] == null:
		_player.stop()
		return
	_player.stream = _streams[station]
	var length := _streams[station].get_length()
	_player.play(fmod(_clock + _offsets[station], maxf(length, 1.0)))


## R in the car: the next station, and after the last one, off
func next() -> void:
	station = station + 1
	if station >= STATIONS.size():
		station = -1
	_play_current()
	_player.volume_db = VOLUME_DB
	main.show_msg(label())


func label() -> String:
	if station < 0:
		return "Radio o'chiq"
	return "Radio: %s · %s" % [STATIONS[station][0], STATIONS[station][1]]


func step(dt: float, in_car: bool) -> void:
	_clock += dt
	if in_car and not _on:
		_on = true
		_play_current()
		_player.volume_db = -30.0
		if station >= 0:
			main.show_msg(label())
	elif not in_car and _on:
		_on = false
	if _on:
		# now and then an advert; the music dips under it
		if station >= 0 and not _ads.is_empty():
			_ad_t -= dt
			if _ad_t <= 0.0 and not _ad.playing:
				_ad.stream = _ads[randi() % _ads.size()]
				_ad.play()
				_ad_t = randf_range(150.0, 260.0)
		var want := VOLUME_DB - (16.0 if _ad.playing else 0.0)
		_player.volume_db = lerpf(_player.volume_db, want, 1.0 - exp(-3.0 * dt))
	elif _player.playing:
		if _ad.playing:
			_ad.stop()
		_player.volume_db = lerpf(_player.volume_db, -60.0, 1.0 - exp(-6.0 * dt))
		if _player.volume_db < -50.0:
			_player.stop()
