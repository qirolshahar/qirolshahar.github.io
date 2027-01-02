class_name Voices
extends Node
## The city's spoken lines (the ElevenLabs recordings in vox/): police shouting in a chase and the dispatcher on the
## police radio, people screaming as they run, someone shoved or dragged out of their car, shop staff, the taxi
## passenger, and two friends talking on the pavement that you only hear when you walk past them. Every line comes
## from the speaker's own mouth and goes along with them: loud close by, fainter and duller with every step away, gone
## beyond reach, and muffled behind a wall or from inside a car (v164). Each kind waits a while before it is said again.

const DIR := "res://assets/vox/"
const GROUPS := {
	"cop_chase": ["cop_chase_1", "cop_chase_2", "cop_chase_3", "cop_chase_4", "cop_chase_5", "cop_chase_6"],
	"cop_arrest": ["cop_arrest_1", "cop_arrest_2"],
	"d_carjack": ["dispatch_carjack"], "d_shoot": ["dispatch_shoot"], "d_rob": ["dispatch_rob"],
	"d_seen": ["dispatch_seen"], "d_lost": ["dispatch_lost"],
	"civ_flee": ["civ_flee_1", "civ_flee_2", "civ_flee_3", "civ_flee_4", "civ_flee_5"],
	"civ_hit": ["civ_hit_1", "civ_hit_2"],
	"civ_carjack": ["civ_carjack_1", "civ_carjack_2"],
	"clerk_hi": ["clerk_hi_1", "clerk_hi_2"], "clerk_rob": ["clerk_rob_1"], "clerk_thanks": ["clerk_thanks_1"],
	"food_hi": ["food_hi"],
	"taxi_hello": ["taxi_hello_1", "taxi_hello_2"], "taxi_hello_f": ["taxi_hello_f"],
	"taxi_pay": ["taxi_pay_1", "taxi_pay_2"], "taxi_pay_f": ["taxi_pay_f"],
	"taxi_fast": ["taxi_fast_1", "taxi_fast_2"], "taxi_crash": ["taxi_crash_1"],
	"taxi_hurry": ["taxi_hurry_1"], "taxi_late": ["taxi_late_1"],
	"laugh_m": ["laugh_1", "laugh_3", "laugh_4", "laugh_6"], "laugh_f": ["laugh_2", "laugh_5"],
	"hello_m": ["hello_m"], "hello_f": ["hello_f"],
}
## street talk: two friends, four lines, taking turns
const DLGS := {"m": ["m1", "m2", "m3", "m4"], "f": ["f1", "f2", "f3"]}
const COOL := {"cop_arrest": 10.0, "civ_carjack": 4.0, "cop_chase": 7.0, "civ_flee": 4.5, "civ_hit": 2.0, "clerk_hi": 20.0, "taxi_fast": 14.0,
	"taxi_hurry": 30.0, "taxi_crash": 6.0, "hello_m": 16.0, "hello_f": 16.0, "d_seen": 25.0, "d_shoot": 25.0, "d_carjack": 25.0, "d_lost": 10.0}
## how a voice carries: [metres within which it is at its loudest, metres at which it is gone, decibels]
const TALK := [1.8, 17.0, 0.0]
const SHOUT := [4.5, 55.0, 3.0]
const HORN := [9.0, 120.0, 4.0]                 ## the loudspeaker of a police car
const CARRY := {"cop_chase": SHOUT, "cop_arrest": SHOUT, "civ_flee": SHOUT, "civ_hit": [3.0, 34.0, 2.0], "civ_carjack": [3.5, 42.0, 3.0],
	"clerk_rob": [3.0, 30.0, 2.0], "laugh_m": [2.2, 22.0, 0.0], "laugh_f": [2.2, 22.0, 0.0]}


## one voice on its way from a mouth to the ears
class Mouth:
	var p: AudioStreamPlayer3D
	var low: AudioEffectLowPassFilter
	var who: WeakRef                                ## who says it (the sound goes where they go)
	var up := Vector3.ZERO                          ## from their feet to the mouth
	var carry: Array = TALK
	var wall := 0.0                                 ## 1: something solid stands between
	var wall_to := 0.0
	var look_t := 0.0
	var mine := false                               ## said inside the hero's own car


var main: Node
var _cache := {}               ## file -> AudioStream
var _mouths: Array[Mouth] = []
var _radio: AudioStreamPlayer  ## the police dispatcher, through a radio-speaker filter
var _cool := {}                ## group -> time it may be said again
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _stars := 0
var _shot_t := -100.0          ## when the player last fired (the dispatcher reports shots)
var _jack_t := -100.0          ## when the player last dragged someone out of a car
var _place: Dictionary = {}    ## the building the hero is inside
var _taxi_step := -1
var _taxi_dmg := 0.0
var _taxi_female := false
var _flee_seen := {}           ## ped -> true: already screamed this time
var _knocked := {}
var _dlg_q := {"m": [], "f": []}
var _greeted := {}
var _greet_t := 0.0


func setup(m: Node) -> void:
	main = m
	_rng.randomize()
	for i in 6:
		var q := Mouth.new()
		q.p = AudioStreamPlayer3D.new()
		# (how loud it is and how dull is worked out below, from the hero's ears and not from the camera behind them)
		q.p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		q.p.attenuation_filter_cutoff_hz = 20500.0
		q.p.max_db = 6.0
		q.p.panning_strength = 1.25
		q.low = AudioEffectLowPassFilter.new()
		q.low.cutoff_hz = 16000.0
		q.p.bus = _bus("Mouth%d" % i, [q.low])
		add_child(q.p)
		_mouths.append(q)
	# the dispatcher: a band-passed, slightly crunchy bus, like a police radio in the car
	var bp := AudioEffectBandPassFilter.new()
	bp.cutoff_hz = 1700.0
	bp.resonance = 0.6
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_CLIP
	dist.drive = 0.25
	dist.post_gain = -3.0
	_bus("Radio", [bp, dist])
	_radio = AudioStreamPlayer.new()
	_radio.bus = "Radio"
	_radio.volume_db = -4.0
	add_child(_radio)


static func _bus(name_: String, effects: Array) -> String:
	if AudioServer.get_bus_index(name_) < 0:
		AudioServer.add_bus()
		var b := AudioServer.bus_count - 1
		AudioServer.set_bus_name(b, name_)
		AudioServer.set_bus_send(b, "Master")
		for e: AudioEffect in effects:
			AudioServer.add_bus_effect(b, e)
	elif effects.size() == 1:                       # (the game began anew: the old bus takes the new filter)
		var b := AudioServer.get_bus_index(name_)
		while AudioServer.get_bus_effect_count(b) > 0:
			AudioServer.remove_bus_effect(b, 0)
		AudioServer.add_bus_effect(b, effects[0])
	return name_


func _stream(file: String) -> AudioStream:
	if not _cache.has(file):
		var st := load(DIR + file + ".mp3") as AudioStream
		if st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = false
		_cache[file] = st
	return _cache[file]


func _ready_for(group: String) -> bool:
	return _clock >= float(_cool.get(group, 0.0))


## a line from `group` said at `at`, by `who` (a Node3D) if given: the voice then goes along with them.
## Returns how long it lasts (0 if nothing was said)
func say(group: String, at: Vector3, pitch := 1.0, force := false, who: Node3D = null, carry: Array = []) -> float:
	if not force and not _ready_for(group):
		return 0.0
	var files: Array = GROUPS.get(group, [group])
	return say_file(files[_rng.randi() % files.size()], at, pitch, group, who, carry)


func say_file(file: String, at: Vector3, pitch := 1.0, group := "", who: Node3D = null, carry: Array = []) -> float:
	var st := _stream(file)
	if st == null:
		return 0.0
	var m: Mouth = null
	for q in _mouths:
		if not q.p.playing:
			m = q
			break
	if m == null:
		return 0.0
	m.p.stream = st
	m.p.pitch_scale = pitch
	m.carry = carry if not carry.is_empty() else CARRY.get(group, TALK)
	m.who = weakref(who) if who else null
	m.up = at - who.global_position if who else Vector3.ZERO
	m.mine = group.begins_with("taxi_")
	if OS.has_environment("VOXLOG"):
		print("VOX ", file, " at ", at.snapped(Vector3.ONE * 0.1))
	m.p.global_position = at
	m.look_t = 0.0
	_carry(m, 0.0)
	m.p.play()
	var dur := st.get_length() / maxf(pitch, 0.1)
	if group != "":
		_cool[group] = _clock + float(COOL.get(group, 3.0)) + dur
	return dur


## how loud a voice is at `d` metres: full close by, half as strong at twice the distance, and nothing beyond its reach
static func gain_at(carry: Array, d: float) -> float:
	var g := minf(1.0, float(carry[0]) / maxf(d, 0.1))
	return g * (1.0 - smoothstep(float(carry[1]) * 0.55, float(carry[1]), d))


## where a voice comes from now, and what the way to the ears does to it (dt 0: it begins)
func _carry(m: Mouth, dt: float) -> void:
	var w: Node3D = m.who.get_ref() if m.who else null
	if w and w.is_inside_tree():
		m.p.global_position = w.global_position + m.up
	var ear: Vector3 = _ears()
	var at := m.p.global_position
	var d := at.distance_to(ear)
	m.look_t -= dt
	if m.look_t <= 0.0 and not m.mine and d < float(m.carry[1]):
		m.look_t = 0.2
		var q := PhysicsRayQueryParameters3D.create(ear, at, 1)
		var out: Array[RID] = []
		for n: Variant in [main.hero, main.car, w]:
			if n is CollisionObject3D and is_instance_valid(n):
				out.append((n as CollisionObject3D).get_rid())
		q.exclude = out
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
		m.wall_to = 1.0 if not hit.is_empty() and hit.collider is StaticBody3D and (hit.position as Vector3).distance_to(at) > 0.6 else 0.0
	m.wall = m.wall_to if dt == 0.0 else lerpf(m.wall, m.wall_to, 1.0 - exp(-7.0 * dt))
	var g := gain_at(m.carry, d)
	# the air takes the high notes first; a wall, and the windows of the car one sits in, take most of them
	var hz := lerpf(15000.0, 2600.0, smoothstep(float(m.carry[0]), float(m.carry[1]), d))
	var db := float(m.carry[2]) - 9.0 * m.wall
	hz = lerpf(hz, minf(hz, 900.0), m.wall)
	if main.car and not m.mine:
		db -= 7.0
		hz = minf(hz, 2400.0)
	m.p.volume_db = linear_to_db(maxf(g, 0.0001)) + db
	m.low.cutoff_hz = hz


## the hero's own ears, not the camera that looks over their shoulder
func _ears() -> Vector3:
	if main.car:
		return main.car.global_position + Vector3(0, 1.1, 0)
	return main.hero.global_position + Vector3(0, 1.6, 0)


## the police dispatcher on the radio
func dispatch(group: String) -> void:
	if not _ready_for(group) or _radio.playing:
		return
	var files: Array = GROUPS[group]
	var st := _stream(files[_rng.randi() % files.size()])
	if st == null:
		return
	_radio.stream = st
	_radio.play()
	if OS.has_environment("VOXLOG"):
		print("VOX radio ", group)
	_cool[group] = _clock + float(COOL.get(group, 10.0)) + st.get_length()


# ---------------------------------------------------------------- events the game tells us about
func fired() -> void:
	_shot_t = _clock


func carjacked(at: Vector3) -> void:
	_jack_t = _clock
	say("civ_carjack", at + Vector3(0, 1.5, 0))


func busted(at: Vector3) -> void:
	say("cop_arrest", at + Vector3(0, 1.7, 0))


func robbed() -> void:
	var at: Vector3 = main.hero.global_position
	for n in _place.get("staff", []):
		if not (n as Npc).dead:
			at = (n as Npc).global_position
			break
	say("clerk_rob", at + Vector3(0, 1.6, 0), 1.0, true)
	get_tree().create_timer(2.5, false).timeout.connect(func(): dispatch("d_rob"))


# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	_clock += dt
	for m in _mouths:
		if m.p.playing:
			_carry(m, dt)
	var hero: Hero = main.hero
	var hp := hero.global_position
	var on_foot: bool = main.car == null and hero.visible
	_police(hp)
	_panic(hp)
	_shops(hp)
	_taxi(hp)
	if on_foot:
		_street_talk(hp)
		_greet(hp)


func _police(hp: Vector3) -> void:
	var pol: Police = main.police
	if pol == null:
		return
	var s := pol.stars
	if s > _stars:
		if _clock - _shot_t < 6.0:
			dispatch("d_shoot")
		elif _clock - _jack_t < 8.0:
			dispatch("d_carjack")
		elif _stars == 0:
			dispatch("d_seen")
	elif s == 0 and _stars > 0:
		dispatch("d_lost")
	_stars = s
	if s <= 0 or not _ready_for("cop_chase"):
		return
	# the nearest officer (or police car) within shouting distance
	var best: Node3D = null
	var bd := 46.0
	for o in pol.officers:
		var n: Node3D = o.get("node")
		if n and is_instance_valid(n) and not o.get("dead", false):
			var d := n.global_position.distance_to(hp)
			if d < bd:
				bd = d
				best = n
	var horn := false
	bd = minf(bd, 90.0) if best else 90.0
	for u in pol.units:
		var c: Node3D = u.get("car")
		if c and is_instance_valid(c):
			var d := c.global_position.distance_to(hp)
			if d < bd:
				bd = d
				best = c
				horn = true
	if best:
		say("cop_chase", best.global_position + Vector3(0, 1.5 if horn else 1.7, 0), 1.0, false, best, HORN if horn else SHOUT)


## people running away scream, people knocked down cry out (once each, the nearest ones)
func _panic(hp: Vector3) -> void:
	var tr: Traffic = main.traffic
	if tr == null:
		return
	for pd in tr.peds:
		if not is_instance_valid(pd):
			continue
		var d := pd.global_position.distance_to(hp)
		if pd.state == "flee":
			if not _flee_seen.has(pd) and d < 40.0 and say("civ_flee", pd.global_position + Vector3(0, 1.6, 0), 1.12 if pd.female else 1.0, false, pd) > 0.0:
				_flee_seen[pd] = true
		elif _flee_seen.has(pd):
			_flee_seen.erase(pd)
		if pd.state == "knocked":
			if not _knocked.has(pd) and d < 25.0:
				_knocked[pd] = true
				say("civ_hit", pd.global_position + Vector3(0, 0.6, 0), 1.12 if pd.female else 1.0, false, pd)
		elif _knocked.has(pd):
			_knocked.erase(pd)


## shop and cafe staff greet you when you come in
func _shops(hp: Vector3) -> void:
	var it: Interiors = main.interiors
	if it == null:
		return
	var now: Dictionary = {}
	for pl in it.places:
		if it.inside(pl, hp):
			now = pl
			break
	if now != _place and not now.is_empty():
		var staff: Array = now.get("staff", [])
		if not staff.is_empty() and not (staff[0] as Npc).dead:
			var k: String = now.get("kind", "")
			say("food_hi" if k in ["cafe", "restaurant"] else "clerk_hi", (staff[0] as Npc).global_position + Vector3(0, 1.6, 0))
	_place = now


## the taxi passenger: hello when they get in, a word about your driving, thanks when they get out
func _taxi(hp: Vector3) -> void:
	var ms: Missions = main.missions
	if ms == null:
		return
	var st: int = ms.step if ms.active == "taxi" else -1
	var c: Car = main.car
	var head := hp + Vector3(0, 1.3, 0)
	if c:
		head = c.global_transform * Vector3(-0.4, 1.1, -0.3)
	if st == 1 and _taxi_step == 0:
		_taxi_female = _rng.randf() < 0.4
		say("taxi_hello_f" if _taxi_female else "taxi_hello", head, 1.0, true)
		_taxi_dmg = c.damage if c else 0.0
	elif st == 1 and c:
		if c.damage > _taxi_dmg + 0.03:
			say("taxi_crash", head)
		_taxi_dmg = c.damage
		var kmh := c.speed_kmh()
		if kmh > 95.0:
			say("taxi_fast", head, 1.08 if _taxi_female else 1.0)
		elif ms.timer < 20.0 and kmh < 40.0:
			say("taxi_hurry", head, 1.08 if _taxi_female else 1.0)
	elif st == -1 and _taxi_step == 1 and ms.timer > 0.0:
		say("taxi_pay_f" if _taxi_female else "taxi_pay", head, 1.0, true)
	elif st == -1 and _taxi_step == 1:
		say("taxi_late", head, 1.08 if _taxi_female else 1.0, true)
	_taxi_step = st


## who walks right past the hero in the street nods and says hello now and then (nobody does with the police about)
func _greet(hp: Vector3) -> void:
	_greet_t -= get_process_delta_time()
	if _greet_t > 0.0 or _stars > 0 or main.traffic == null:
		return
	_greet_t = 0.25
	for pd: Variant in main.traffic.peds:
		if not is_instance_valid(pd) or pd.state != "walk" or _greeted.has(pd):
			continue
		if pd.global_position.distance_to(hp) < 2.6:
			_greeted[pd] = true
			if _greeted.size() > 60:
				_greeted.clear()
			if _rng.randf() < 0.3:
				say("hello_f" if pd.female else "hello_m", pd.global_position + Vector3(0, 1.6, 0), _rng.randf_range(0.96, 1.05), false, pd)
			return


## two friends standing on the pavement talking: four lines, turn about, heard only when you walk past
func _street_talk(hp: Vector3) -> void:
	var tr: Traffic = main.traffic
	if tr == null:
		return
	for a in tr.peds:
		if not is_instance_valid(a) or a.state != "talk" or not a.leads or a.mate == null:
			continue
		var b: Ped = a.mate
		if not is_instance_valid(b) or b.state != "talk":
			continue
		if a.dlg == "":
			var g := "f" if a.female else "m"
			if _dlg_q[g].is_empty():
				_dlg_q[g] = DLGS[g].duplicate()
				_dlg_q[g].shuffle()
			a.dlg = _dlg_q[g].pop_back()
		if a.dlg_i >= 4 or _clock < a.dlg_next:
			continue
		var mid := (a.global_position + b.global_position) * 0.5
		if mid.distance_to(hp) > 15.0:
			continue
		var sp: Ped = a if a.dlg_i % 2 == 0 else b
		# one recorded voice per conversation: two pitches make it two different people
		var pitch := (0.97 if a.dlg_i % 2 == 0 else 1.08) if a.female else (1.0 if a.dlg_i % 2 == 0 else 0.93)
		var dur := say_file("dlg_%s_%d" % [a.dlg, a.dlg_i + 1], sp.global_position + Vector3(0, 1.6, 0), pitch, "", sp)
		if dur > 0.0:
			sp.speaking = dur
			a.dlg_i += 1
			a.dlg_next = _clock + dur + _rng.randf_range(0.25, 0.6)
			if a.dlg_i >= 4:
				# and a laugh at the end, now and then
				if _rng.randf() < 0.5:
					var who: Ped = b if _rng.randf() < 0.5 else a
					get_tree().create_timer(dur + 0.4, false).timeout.connect(func():
						if is_instance_valid(who):
							say_file(GROUPS["laugh_f" if who.female else "laugh_m"][_rng.randi() % GROUPS["laugh_f" if who.female else "laugh_m"].size()], who.global_position + Vector3(0, 1.6, 0), 1.0, "", who, CARRY.laugh_m))
		else:
			a.dlg_next = _clock + 0.35
