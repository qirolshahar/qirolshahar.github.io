class_name Radio
extends Node
## The car radio: three stations, each one of the game's own tracks (tools/make_radio.py), on a loop. R changes the
## station while you drive, the last one is remembered, and a station keeps "playing" while you are not tuned in, so
## coming back to it picks up later in the song, as on a real radio.

const STATIONS := [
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
		_streams.append(st)
		_offsets.append(rng.randf() * 60.0)


func _play_current() -> void:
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
		_player.volume_db = lerpf(_player.volume_db, VOLUME_DB, 1.0 - exp(-3.0 * dt))
	elif _player.playing:
		_player.volume_db = lerpf(_player.volume_db, -60.0, 1.0 - exp(-6.0 * dt))
		if _player.volume_db < -50.0:
			_player.stop()
