extends Node3D
## Qirol Shahar (desktop, Godot 4) - stage 1: the city, walking and driving.

const Chase := preload("res://scripts/chase.gd")
const CAR_IDS := ["chevrolet_cobalt_2014", "chevrolet_gentra", "daewoo_nexia_2", "generic_van_1992", "toyota_corolla_2014",
	"mercedes_sprinter_2006", "chevrolet_malibu_2022", "chevrolet_tahoe_2007", "mercedes_g_class_2008",
	"nissan_350z_2003", "hyundai_tucson_2015", "dacia_duster_2010", "mini_countryman_2017", "bmw_x4_2014",
	"audi_q7_2015", "audi_tt_2014_roadster", "mercedes_sl65amg_2008_black", "volvo_v60_polestar_2013",
	"honda_prelude_1983", "nissan_skyline_gtr_1989", "tesla_model3_2017", "hyundai_ioniq_5_2022",
	"volvo_ex30_2024", "gmc_hummer_2021", "fiat_ducato_2014", "iveco_daily_2019", "mitsubishi_delica_1986",
	"generic_compact_2007", "generic_hatchback_2007", "generic_hatchback_2011", "generic_sedan_1990",
	"generic_sedan_1991", "generic_sedan_1994", "generic_sedan_1995", "generic_sedan_1998", "generic_sedan_1999",
	"generic_sedan_2003", "generic_suv_1965", "generic_wagon_1980"]
const QUALITY_NAMES := ["Past", "O'rta", "Yuqori", "Ultra", "Ultra 4K"]
const GraphicsPace = preload("res://scripts/graphics_pace.gd")

var city: City
var hero: Hero
var cars: Array[Car] = []
var car: Car = null           ## the car the player drives, or null on foot
var cam: Camera3D
var car_probe: CarProbe   ## the real reflections the cars show (CarProbe)
var env: Environment
var sun: DirectionalLight3D
var hud_speed: Label
var hud_car_hp: Label
var hud_hint: Label
var hud_fps: Label
var menu: Control
var _sharpen: ColorRect
var _contact: MeshInstance3D
var quality := 1
var preferred_quality := 1
var adaptive_graphics := true
var shadows := true          ## sun shadows: on by default, the slow-PC governor turns them off first
var _fps_acc := 0.0
var _fps_n := 0
var _fps_t := -8.0
var _note_t := 0.0
var _note := ""
var cam_yaw := 0.0
var cam_pitch := -0.18
var cam_dist := 4.2
var photo_lens := 0
var _focus_view: SubViewport
var _focus_cam: Camera3D
var _focus_objects: Array[GeometryInstance3D] = []
var _focus_subject: Node3D
var _standard_mat: Material
const FOCUS_LAYER := 1 << 19
var _focus_mat: ShaderMaterial
var arrested := false             ## an officer has hold of the player: no driving, walking or keys
var mouse_sens := 1.0          ## the menu's mouse sensitivity, 1 = standard
var mouse_invert := false      ## mouse up looks down (off by default, like most games)
var car_zoom := 1.0            ## the mouse wheel moves the car camera nearer or farther
var _car_cam_yaw := 0.0
var _sfx := {}
var _time := 0.0
var _test_mode := false
var traffic: Traffic
var buses: Buses
var arsenal: Arsenal
var fists: Fists                  ## bare-handed punches (real capture), when no gun is in hand
var touch: CanvasLayer           ## v120: the phone's touch buttons (touch.gd), null on a PC
var seat: Seat
var posture: Posture
var police: Police
var sound: Soundscape
var radio: Radio
var voices: Voices
var online: Online                    ## playing with friends
var interiors: Interiors
var money := 500
var dealer: Node3D = null      ## the car dealer downtown (dealer.gd)
var owned_model := ""          ## the car the player bought at the dealer, kept between games
var owned_color := Color.BLACK
var engine_level := 0          ## engine upgrades bought at a workshop, 0..3, applied to whatever car the player drives
var hud_money: Label
var hud_clock: Label
var daynight: DayNight
var weather: Weather
var fog_base := 0.0009          ## the depth fog of the chosen quality; the weather thickens it
var weather_mode := 0
var drivers: Array[JackedDriver] = []   ## people the player pulled out of their cars
var time_mode := 0           ## 0 the clock runs, 1 always day, 2 always night
var hud_mission: Label
var missions: Missions
var hud_msg: Label
var _msg_t := 0.0
var hud_stars: Label
var hud_health: ProgressBar
var hud_big: Label
var hud_hurt: ColorRect
var _big_t := 0.0
var _kills := 0
var hud_ammo: Label
var hud_cross: Control
var hud_layer: CanvasLayer
var minimap: Minimap
var guide: Guide                        ## v139: shows the way to the mark on the big map
var citymap: CityMap
var show_fps := false
var _p_mission: Control
var _p_msg: Control
var _p_hint: Control
var _p_speed: Control
var _p_ammo: Control
var _mission_title: Label
var _hint_t := 0.0
var _hint_last := ""
var _aim_k := 0.0
var test_cam := false        ## tests: leave the camera where the test put it
var _prev_speed := 0.0
var _boot_building := false
var _boot_cover: CanvasLayer
var _warming := false
## true once the first warm-up is over and the player is in the game
var _played := false
## a note left by the watchdog after a freeze, shown once the game is running
var _heal_note := ""
var _spinning := false        ## the loading screen turns the camera round to compile what the player will see
var _shadows_user := false    ## the player chose shadows on or off in the menu: the start-up check leaves it alone
## light renderer: [picture size, samples a point (Viewport.MSAA_*)] steps, each less work than the one before. v117: it starts
## with four, as the pictures of the cars were taken; the first step down asks for two and a picture an eighth smaller. The
## samples keep the thin lines of a car whole (its trim, lamps and seams are dashes with one, crawling as it moves), which
## shows more than the size does, so they go last. What stairs are left, sharpen.gdshader takes out of the finished picture.
const FINE := [[1.0, Viewport.MSAA_4X], [0.88, Viewport.MSAA_2X], [0.77, Viewport.MSAA_2X], [0.88, Viewport.MSAA_DISABLED],
		[0.77, Viewport.MSAA_DISABLED]]
## a PC without any graphics chip, where the processor draws every point: the plain picture of before v115
const PLAIN := [0.85, Viewport.MSAA_DISABLED]
## frames a second below which a step is taken: the first, and the ones after it
const PACE_FINE := 36.0
const PACE_SIZE := 29.0
var _fine: Array = FINE        ## the picture steps in use: FINE, or Phone.FINE on a phone (v120)
var _pace_fine := PACE_FINE
var _pace_size := PACE_SIZE
var _rough := 0
var _plain := false
var _pace_was := 0.0          ## frames a second before the last step; 0: no step being judged
var _pace_from := 0           ## and the step they were measured at
var _pace_set := false        ## the size has settled
var _gov_hold := 0.0          ## seconds the governor waits (after loading, after a change) before judging speed
var _last_us := 0
var _spike := 0.0
var _frames := 0
var _frame_sum := 0.0
var _hitch_q := false
var _hp := 0.0
var _hph := 0.0
## --hitch: microseconds spent in each part of the loop, so a slow frame can be traced to its cause
var prof := {}
var _prof_on := false


func _pt(key: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	if _prof_on:
		prof[key] = int(prof.get(key, 0)) + (now - t0)
	return now


func _ready() -> void:
	get_tree().quit_on_go_back = false
	_test_mode = OS.get_cmdline_user_args().has("--selftest") or OS.get_cmdline_user_args().has("--measure") \
		or OS.get_cmdline_user_args().has("--hitch") or OS.get_cmdline_user_args().has("--tracker-test")
	for a in OS.get_cmdline_user_args():
		_test_mode = _test_mode or a.begins_with("--shots=") or a.begins_with("--mountain=") or a.begins_with("--tour=")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_inputs()
	if Phone.on():
		# v120 phone: a steady 30 frames, smaller picture steps, and the governor judged against that cap
		if not _test_mode:
			Engine.max_fps = Phone.FPS
		_fine = Phone.FINE
		Phone.begin()
		_pace_fine = Phone.PACE
		_pace_size = Phone.PACE
	if _pick_renderer():
		return
	if _boot_guard():
		return
	_start_watchdog()
	_boot_building = true
	_boot_cover = get_tree().get_first_node_in_group("qirol_loading_screen") as CanvasLayer
	await _startup_stage("Shahar qurilmoqda", 0.68)
	_environment()
	city = City.new()
	city.light = _light()
	add_child(city)
	traffic = Traffic.new()
	if not city.light:
		traffic.prefetch_people()
	city.build()
	city.process_mode = Node.PROCESS_MODE_PAUSABLE
	Phone.mem("city built")
	_install_crash_gate()
	await _startup_stage("Ko‘chalar va transport tayyorlanmoqda", 0.75)
	hero = Hero.new()
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hero)
	city.stream(Vector2(city.spawn_point.x, city.spawn_point.z), true)       # (v166, phones: the ground and streets round the start)
	hero.global_position = city.spawn_point
	hero.reset_physics_interpolation()
	Car.draw_range = 130.0 if _light() else 260.0
	Car.lod = 0.45 if _light() else 1.0
	if Phone.on():
		Car.draw_range = Phone.DRAW
		Car.lod = 0.3
	Phone.mem("hero")
	_spawn_cars()
	Phone.mem("cars")
	dealer = preload("res://scripts/dealer.gd").new()
	dealer.name = "Dealer"
	dealer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dealer)
	dealer.setup(self)
	traffic.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(traffic)
	traffic.setup(_light())
	Phone.mem("traffic")
	traffic.ped_hit.connect(func(at): sound.body_hit(at))
	traffic.ped_struck.connect(func(at): sound.body_hit(at))
	jostle = Jostle.new()
	jostle.setup(self)
	buses = Buses.new()
	buses.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(buses)
	buses.setup(traffic, city.bus_stops, _light())
	await _startup_stage("O‘yin boshqaruvi tayyorlanmoqda", 0.83)
	cam = Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.05
	cam.far = 2200.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	if _light():
		# Local contact shadow. No camera overlay or depth-buffer copy.
		var patch := PlaneMesh.new()
		patch.size = Vector2(1.26, 1.54)
		var contact_mat := ShaderMaterial.new()
		contact_mat.shader = preload("res://shaders/contact.gdshader")
		contact_mat.render_priority = 4
		_contact = MeshInstance3D.new()
		_contact.name = "FootShadow"
		_contact.mesh = patch
		_contact.material_override = contact_mat
		_contact.layers = RoadMirror.LAYER_NO_MIRROR
		_contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_contact.visible = false
		hero.add_child(_contact)
	arsenal = Arsenal.new()
	arsenal.process_mode = Node.PROCESS_MODE_PAUSABLE
	# muzzle flashes, tracers and holes are placed every drawn frame: not smoothed between physics ticks
	arsenal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(arsenal)
	arsenal.setup(self, hero, cam)
	fists = Fists.new()
	fists.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fists)
	fists.setup(self, hero)
	seat = Seat.new()
	seat.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(seat)
	seat.setup(hero)
	var actor_skin := preload("res://scripts/actorcore.gd").new()
	actor_skin.name = "ActorSkin"
	add_child(actor_skin)
	actor_skin.setup(hero, arsenal, seat, fists)
	posture = Posture.new()
	posture.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(posture)
	posture.setup(hero, self)
	arsenal.shot_fired.connect(func(at): traffic.panic(at, 45.0))
	police = Police.new()
	police.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(police)
	police.setup(self)
	police.prebuild()
	arsenal.shot_fired.connect(func(at): police.gunfire(at))
	voices = Voices.new()
	voices.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(voices)
	voices.setup(self)
	arsenal.shot_fired.connect(func(_at): voices.fired())
	arsenal.ped_hit.connect(func(_p):
		_kills += 1
		police.crime(clampi(1 + _kills, 2, 5)))
	traffic.ped_hit.connect(func(_at): police.crime(1))
	Phone.mem("police, voices")
	interiors = Interiors.new()
	interiors.process_mode = Node.PROCESS_MODE_PAUSABLE
	interiors.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(interiors)
	interiors.setup(self)
	interiors.add_bank(city.lot_xf("bank"))
	interiors.add_shop(city.lot_xf("shop"))
	interiors.add_eatery("cafe", city.lot_xf("cafe"))
	interiors.add_eatery("restaurant", city.lot_xf("restaurant"))
	interiors.add_clothes(city.lot_xf("clothes"))
	interiors.add_home(city.lot_xf("home"))
	interiors.add_podyezd(city.lot_xf("podyezd"))
	if dealer.has_room:
		interiors.add_showroom(dealer.showroom)
	interiors.robbed.connect(func(kind, amount):
		voices.robbed()
		money += amount
		police.crime(2)
		if kind == "bank":
			show_msg("+$%d kassadan! Signal chalindi — seyfni burg'ulang (kassa ortida, E) yoki qoching" % amount, 6.0)
		else:
			show_msg("+$%d   Politsiya yo'lda — qoching!" % amount)
		missions.on_robbed(kind))
	interiors.heist.connect(func(step):
		if step == "open":
			police.crime(4)
		elif step == "loot":
			police.crime(4)
		if missions:
			missions.on_heist(step))
	Phone.mem("rooms")
	missions = Missions.new()
	missions.process_mode = Node.PROCESS_MODE_PAUSABLE
	missions.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(missions)
	missions.setup(self)
	if _light():
		# v117: what is too small or shut away to be seen is not drawn (scripts/sleeper.gd)
		interiors.settle()
		for part in [city, crash_gate, dealer, missions]:
			Sleeper.tiny(part)
	police.busted.connect(func():
		voices.busted(hero.global_position)
		_respawn("QO'LGA OLINDINGIZ"))
	police.wasted.connect(func():
		if online and _big_t <= 0.0:
			online.fell()
		_respawn("O'LDINGIZ"))
	Phone.mem("missions")
	_hud()
	Phone.mem("screens")
	online = Online.new()
	add_child(online)
	online.setup(self)
	city._tick("online")
	get_viewport().size_changed.connect(_viewport_resized)
	_load_settings()
	_apply_quality()
	city._tick("quality")
	daynight = DayNight.new()
	daynight.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(daynight)
	if _test_mode:
		# tests and screenshots: a fixed time of day (TIME=night for the night look)
		time_mode = 2 if OS.get_environment("TIME") == "night" else 1
		if OS.get_environment("TIME") == "auto":
			time_mode = 0
			if OS.get_environment("HOUR") != "":
				daynight.hours = float(OS.get_environment("HOUR"))
	shade = CityShade.new()
	add_child(shade)
	shade.setup(self)
	city._tick("shade")
	daynight.mode = time_mode
	daynight.setup(self)
	city._tick("day and night")
	weather = Weather.new()
	weather.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(weather)
	weather.setup(self)
	if not _test_mode and weather.mode >= 0:
		weather.set_mode(weather_mode)
	sound = Soundscape.new()
	sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sound)
	var t_snd := Time.get_ticks_msec()
	Phone.mem("weather")
	sound.setup(self)
	Phone.mem("sound")
	if not _light() and OS.get_environment("CARPROBE") != "0":
		car_probe = CarProbe.new()
		add_child(car_probe)
	radio = Radio.new()
	add_child(radio)
	radio.setup(self)
	if _test_mode:
		print("SELFTEST sound made in ", Time.get_ticks_msec() - t_snd, " ms")
	_boot_building = false
	_prewarm()
	for n in ["door_open", "door_shut", "horn", "crash", "punch", "pistol", "rifle"]:
		var own := {"horn": "res://sfx/horn_car.wav", "door_shut": "res://sfx/door_close.wav"}   # the owner's recordings
		var st := load(own[n]) as AudioStream if own.has(n) else load("res://assets/sfx/" + n + ".mp3") as AudioStream
		if st:
			var p := AudioStreamPlayer3D.new()
			p.stream = st
			p.unit_size = 6.0 if not n in ["pistol", "rifle"] else 14.0
			p.max_polyphony = 4 if n in ["pistol", "rifle"] else 1
			add_child(p)
			_sfx[n] = p
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_test_mode = true
			_shots(a.substr(8))
		if a.begins_with("--tour="):                  # (a film of the city, tools/film_tour.gd: not in the shipped game)
			_test_mode = true
			var tour: RefCounted = load("res://tools/film_tour.gd").new()
			set_meta("tour", tour)                    # (kept, or it is gone before its first picture)
			tour.go(self, a.substr(7))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--streamtest") and ResourceLoader.exists("res://tools/stream_test.gd"):      # (not in the shipped game)
			_test_mode = true
			var st: RefCounted = load("res://tools/stream_test.gd").new()
			set_meta("streamtest", st)
			st.go(self, a.get_slice("=", 1) if "=" in a else "")
	if OS.get_cmdline_user_args().has("--tracker-test"):
		_tracker_test()
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--mountain=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--mountain="):
				_mountain_test(a.substr(11))
	elif OS.get_cmdline_user_args().has("--entertest"):
		_test_mode = true
		_enter_test()
	elif OS.get_cmdline_user_args().has("--bebiptest"):
		_test_mode = true
		_bebip_test()
	elif OS.get_cmdline_user_args().has("--arresttest"):
		_test_mode = true
		_arrest_only("")
	elif OS.get_cmdline_user_args().has("--jamtest"):
		_test_mode = true
		_jam_test()
	elif OS.get_cmdline_user_args().has("--carentrytest"):
		_test_mode = true
		_car_entry_only()
	elif OS.get_cmdline_user_args().has("--kerbwalktest"):
		_test_mode = true
		_kerb_walk_test()
	elif OS.get_cmdline_user_args().has("--kerbtest"):
		_test_mode = true
		_kerb_test()
	elif OS.get_cmdline_user_args().has("--repairtest"):
		_test_mode = true
		_repair_only()
	elif OS.get_cmdline_user_args().has("--banktest"):
		_test_mode = true
		_bank_only()
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--roomshots=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--roomshots="):
				_room_shots(a.substr(12))
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--interiorshots=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--interiorshots="):
				_interior_shots(a.substr(16))
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--bustest")):
		_test_mode = true
		var bd := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bustest="):
				bd = a.substr(10)
		_bus_only(bd)
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--damagetest")):
		_test_mode = true
		var dd := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--damagetest="):
				dd = a.substr(13)
		_damage_only(dd)
	elif OS.get_cmdline_user_args().has("--chasetest"):
		_test_mode = true
		_chase_only()
	elif OS.get_cmdline_user_args().has("--camtest"):
		_test_mode = true
		_cam_only()
	elif OS.get_cmdline_user_args().has("--hometest"):
		_test_mode = true
		_home_only()
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--bakepano=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--bakepano="):
				_bake_pano(a.substr(11))
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--carshots=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--carshots="):
				_car_shots(a.substr(11))
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--wetshots=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--wetshots="):
				_wet_shots(a.substr(11))
	elif OS.get_cmdline_user_args().has("--moveshots"):
		_test_mode = true
		_move_shots()
	elif OS.get_cmdline_user_args().has("--actshots"):
		_test_mode = true
		_act_shots()
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--podtest")):
		_test_mode = true
		var pd := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--podtest="):
				pd = a.substr(10)
		_pod_only(pd)
	elif Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--arrestshots=")):
		_test_mode = true
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--arrestshots="):
				_arrest_only(a.substr(14))
	elif OS.get_cmdline_user_args().has("--hitch"):
		_hitch()
	elif OS.get_cmdline_user_args().has("--measure"):
		_measure()
	elif OS.get_cmdline_user_args().has("--selftest"):
		_selftest()
	elif Array(OS.get_cmdline_user_args()).any(func(a: String): return a.begins_with("--panes=")):
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--panes="):
				_pane_shots.call_deferred(a.substr(8))
	elif Array(OS.get_cmdline_user_args()).any(func(a: String): return a.begins_with("--maptest")):
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--maptest"):
				_map_test.call_deferred(a.get_slice("=", 1) if "=" in a else "")
	elif Array(OS.get_cmdline_user_args()).any(func(a: String): return a.begins_with("--ghosttest=")):
		_test_mode = true
		set_meta("bumptest", load("res://tools/ghosttest.gd").new())
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--ghosttest="):
				get_meta("bumptest").run(self, a.get_slice("=", 1))
	elif OS.get_cmdline_user_args().has("--herotest"):
		set_meta("herotest", load("res://tools/herotest.gd").new())
		get_meta("herotest").run(self)
	elif OS.get_cmdline_user_args().has("--suntest"):
		_test_mode = true
		set_meta("suntest", load("res://tools/suntest.gd").new())      # (held here, or it would be gone at its first await)
		get_meta("suntest").run(self)
	elif OS.get_cmdline_user_args().has("--bumptest"):
		_test_mode = true
		set_meta("bumptest", load("res://tools/bumptest.gd").new())      # (held here, or it would be gone at its first await)
		get_meta("bumptest").run(self)
	elif OS.get_cmdline_user_args().has("--hilltest"):
		_test_mode = true
		_hilltest()
	elif OS.get_cmdline_user_args().has("--savetest"):
		_save_test()
	else:
		if not Phone.on():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_load_progress()
	if Phone.on() and not _test_mode or OS.get_cmdline_user_args().has("--touchtest"):
		touch = preload("res://scripts/touch.gd").new()
		touch.name = "Touch"
		add_child(touch)
		touch.setup(self)


# ---------------------------------------------------------------- progress
## the money the player has earned stays between games: read at the start of normal play, written a few
## seconds after it changes and when the window closes. Tests and screenshots never read or write it.
const PROGRESS := "user://progress.cfg"
const LOOK_V := 160                 ## saves older than this hold the hero as he was before he was made anew
var _progress_on := false
var _saved_money := -1
var _saved_engine := -1
var _saved_owned := ""


func _load_progress() -> void:
	var cf := ConfigFile.new()
	if cf.load(PROGRESS) == OK:
		money = maxi(int(cf.get_value("player", "money", money)), 0)
		engine_level = clampi(int(cf.get_value("player", "engine", 0)), 0, 3)
		interiors.set_home_owned(cf.get_value("player", "home", false) == true)
		var om := str(cf.get_value("player", "owned_model", ""))
		if om != "" and om in dealer_models():
			owned_model = om
			var oc = cf.get_value("player", "owned_color", Color.BLACK)
			owned_color = oc if oc is Color else Color.BLACK
			_place_owned_car(interiors.home_owned)
		_been_up = bool(cf.get_value("player", "been_up", false))
		var lk := str(cf.get_value("player", "look", ""))
		# v160: the hero was made anew (v130, v151), but a save from before kept bringing back the man of that time: every
		# older save gets the new hero once; clothes bought from now on stay on him
		if int(cf.get_value("player", "look_v", 0)) < LOOK_V:
			lk = ""
		if lk != "" and lk != hero.look and _outfit_ok(lk):
			set_look(lk)
		var note := []
		if interiors.home_owned:
			_wake_at_home()
			note.append("Uyingizda uyg'ondingiz")
		if money != 500:
			note.append("pulingiz: $%d" % money)
		if owned_model != "":
			note.append("mashinangiz garajda turibdi" if interiors.home_owned else "mashinangiz yoningizda turibdi")
		if not note.is_empty():
			var txt := ", ".join(note)
			show_msg(txt.left(1).to_upper() + txt.substr(1), 5.0)
	_saved_money = money
	_saved_engine = engine_level
	_saved_owned = _owned_key()
	_progress_on = true
	var t := Timer.new()
	t.wait_time = 4.0
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(func():
		if money != _saved_money or engine_level != _saved_engine or _owned_key() != _saved_owned:
			_save_progress())
	add_child(t)
	t.start()


func _save_progress() -> void:
	if not _progress_on or _test_mode:
		return
	var cf := ConfigFile.new()
	cf.load(PROGRESS)
	cf.set_value("player", "money", money)
	cf.set_value("player", "engine", engine_level)
	cf.set_value("player", "been_up", _been_up)
	if owned_model != "":
		cf.set_value("player", "owned_model", owned_model)
		cf.set_value("player", "owned_color", owned_color)
	cf.set_value("player", "look", hero.look)
	cf.set_value("player", "look_v", LOOK_V)
	cf.set_value("player", "home", interiors.home_owned)
	if cf.save(PROGRESS) == OK:
		_saved_money = money
		_saved_engine = engine_level
		_saved_owned = _owned_key()


func _owned_key() -> String:
	return owned_model + str(owned_color) + hero.look + ("|uy" if interiors.home_owned else "")


## the player bought the flat
func home_changed() -> void:
	_save_progress()


## E by the bed in the player's own flat: sleep till seven in the morning, health back to full, the game saved
func sleep_at_home() -> void:
	police.health = 100.0
	daynight.hours = 7.0
	daynight.apply(true)
	_save_progress()
	show_msg("Yaxshi uxladingiz! Tong otdi, sog'lig'ingiz to'ldi, o'yin saqlandi", 5.0)


## only the clothes shop's outfits are accepted from the progress file
func _outfit_ok(m: String) -> bool:
	for o in preload("res://scripts/interiors.gd").OUTFITS:
		if o[0] == m:
			return true
	return false


## the player put on new clothes: swap the model and seat the gun in the new hand
func set_look(m: String) -> void:
	var old := hero.swap_model(m)
	if old:
		arsenal.rebind(hero.skel)
		if fists:
			fists.rebind(hero.skel)
		seat.rebind()
		old.queue_free()
	_save_progress()


## the models the dealer sells (only these are accepted from the progress file)
func dealer_models() -> Array:
	var out := []
	for st in preload("res://scripts/dealer.gd").STOCK:
		out.append(st[0])
	return out


## called by the dealer when the player buys a car
func set_owned_car(model: String, color: Color) -> void:
	owned_model = model
	owned_color = color
	_save_progress()


## a game starts in the player's own flat: on the edge of the bed, the camera looking into the room
func _wake_at_home() -> void:
	interiors.wake_at_home()
	if interiors.sitting.is_empty():
		return
	# the camera in front, looking back at them on the bed
	var f: Vector3 = interiors.sitting.f
	cam_yaw = atan2(f.x, f.z)
	cam_pitch = 0.12
	hero.reset_physics_interpolation()


## at the start of a game the car the player bought stands in the parking spot nearest to them, or in the garage
## of their flat once they have one
func _place_owned_car(in_garage := false) -> void:
	if parked.is_empty() and not in_garage:
		return
	var xf := interiors.garage_xf() if in_garage else (parked[0] as Car).global_transform
	var c := Car.create(owned_model, -1, owned_color)
	if c == null:
		return
	if not in_garage:
		var old: Car = parked[0]
		cars.erase(old)
		parked.erase(old)
		old.queue_free()
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(c)
	c.global_transform = xf
	c.reset_physics_interpolation()
	c.idle()
	cars.append(c)
	parked.insert(0, c)
	get_tree().create_timer(1.5, false, true).timeout.connect(func():
		if is_instance_valid(c) and c != car and c.driver == null and c.linear_velocity.length() < 0.3:
			c.freeze = true)


## --savetest: money saved and read back through the real progress file (kept as it was afterwards)
func _save_test() -> void:
	var keep := FileAccess.get_file_as_bytes(PROGRESS) if FileAccess.file_exists(PROGRESS) else PackedByteArray()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	_load_progress()
	var first := money
	money = 1234
	engine_level = 2
	set_owned_car("nissan_350z_2003", Color("1c8a27"))
	set_look("rb_m15")
	await get_tree().create_timer(5.0).timeout
	var cf := ConfigFile.new()
	cf.load(PROGRESS)
	var on_disk := int(cf.get_value("player", "money", -1))
	money = 77
	engine_level = 0
	owned_model = ""
	var old_model := hero.swap_model("qahramon")
	if old_model:
		arsenal.rebind(hero.skel)
		if fists:
			fists.rebind(hero.skel)
		seat.rebind()
		old_model.queue_free()
	_load_progress()
	await get_tree().process_frame
	var placed: bool = not parked.is_empty() and parked[0].model_id == owned_model
	print("SAVETEST first=", first, " written=", on_disk, " loaded=", money, " engine=", engine_level,
		" owned=", owned_model, " color=", owned_color, " placed=", placed, " look=", hero.look,
		" skel=", hero.skel != null and hero.skel.is_inside_tree())
	if keep.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	else:
		var f := FileAccess.open(PROGRESS, FileAccess.WRITE)
		f.store_buffer(keep)
		f.close()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and _played:
		_save_progress()      # put away on a phone: Android may close it there without asking
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_progress()
		if not _played:
			_boot_done()      # closed during loading on purpose: not a crash


## v169: the phone's Back (a swipe from the edge of the screen) threw the player out of the game at once. It is Esc now:
## closes the map or the menu, opens the menu. Thumbs that walk and look around touch those same edges: that is no Back
func _go_back() -> void:
	if not _played or (touch != null and touch.busy_lately()):
		print("BACK not meant")
		return
	print("BACK as Esc")
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = on
		Input.parse_input_event(e)


func _startup_stage(message: String, progress: float) -> void:
	Phone.mem(message)
	if not is_instance_valid(_boot_cover):
		return
	_boot_cover.call("set_stage", message, progress)
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


## Draws every pooled car and person once in front of the camera behind a loading screen, so the GPU driver
## compiles all their shaders now instead of the first time each one drives into view (a visible hitch).
func _prewarm() -> void:
	_warming = true
	if _light():
		_plain = _software(_gpu)
		if shadows and _plain and not _shadows_user and not _test_mode and adaptive_graphics:
			# the processor draws the picture: shadows always turned out too slow there, after every shader had been
			# made once with them and once more without
			shadows = false
			_apply_quality()
		_fit_picture()
	if not is_instance_valid(_boot_cover) and DisplayServer.get_name() != "headless":
		# Opening the game scene directly in Godot still has a loading overlay.
		_boot_cover = preload("res://scripts/loading_screen.gd").new()
		add_child(_boot_cover)
	if is_instance_valid(_boot_cover):
		_boot_cover.call("set_stage", "Grafika va ovoz tayyorlanmoqda", 0.90)
	Phone.mem("all made")
	await get_tree().process_frame
	await get_tree().process_frame
	var items := traffic.pooled()
	items.append_array(buses.pooled())
	var spots: Array = []
	var xf := cam.global_transform
	var fwd := -xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	# (seen, not felt: they stand where the player's own car and those along the kerb are, and would throw them about)
	var solid := {}
	for n: Node3D in items:
		for b in [n] + n.find_children("*", "CollisionObject3D", true, false):
			if b is CollisionObject3D:
				solid[b] = [b.collision_layer, b.collision_mask]
				b.collision_layer = 0
				b.collision_mask = 0
	for i in 2:
		await get_tree().physics_frame
	for k in items.size():
		var n: Node3D = items[k]
		spots.append(n.global_position)
		var row := k / 6
		n.global_position = xf.origin + fwd * (9.0 + row * 5.0) + right * ((k % 6) - 2.5) * 3.2 - Vector3(0, 0.5, 0)
		n.reset_physics_interpolation()
		n.visible = true
	# also what only shows up later: a police car with its light bar, the officers, and a street lamp's and a
	# headlight's light falling on all of it (each kind of light needs its own shader version on the light renderer)
	var extra: Array[Node3D] = []
	var pc := Car.create(Police.CAR_ID, -1, Color(0.93, 0.94, 0.95))
	if pc:
		add_child(pc)
		pc.freeze = true
		pc.collision_layer = 0
		pc.collision_mask = 0
		pc.global_position = xf.origin + fwd * 7.0 - right * 5.0
		pc.reset_physics_interpolation()
		police._dress(pc)
		extra.append(pc)
	for k in police._officer_scenes.size():
		var o := (police._officer_scenes[k] as PackedScene).instantiate() as Node3D
		add_child(o)
		o.global_position = xf.origin + fwd * 7.0 + right * (4.0 + k * 1.2) - Vector3(0, 1.0, 0)
		extra.append(o)
	arsenal.warm(true, xf)
	for nm in _sfx:
		var sp: AudioStreamPlayer3D = _sfx[nm]
		var vol := sp.volume_db
		sp.volume_db = -80.0
		sp.play()
		sp.set_meta("vol", vol)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 30.0
	lamp.light_energy = 0.5
	add_child(lamp)
	lamp.global_position = xf.origin + fwd * 10.0 + Vector3(0, 3.0, 0)
	extra.append(lamp)
	var beam := SpotLight3D.new()
	beam.spot_range = 40.0
	beam.light_energy = 0.5
	add_child(beam)
	beam.global_transform = xf
	extra.append(beam)
	for f in 4:
		await get_tree().process_frame
	beam.shadow_enabled = not _light()
	for f in 2:
		await get_tree().process_frame
	for e in extra:
		e.queue_free()
	arsenal.warm(false, xf)
	for nm in _sfx:
		var sp: AudioStreamPlayer3D = _sfx[nm]
		sp.stop()
		sp.volume_db = sp.get_meta("vol", 0.0)
	for k in items.size():
		var n: Node3D = items[k]
		n.global_position = spots[k]
		n.reset_physics_interpolation()
		n.visible = false
	for i in 3:
		await get_tree().physics_frame
	for b in solid:
		if is_instance_valid(b):
			b.collision_layer = solid[b][0]
			b.collision_mask = solid[b][1]
	# turn the camera round where the player stands: every material in view compiles its shaders (for the sun's
	# shadow pass too) now, behind the loading screen, not later when the player first moves the mouse
	Phone.mem("people and cars drawn")
	await _spin_warm()
	Phone.mem("city drawn")
	if _light():
		await _rooms_warm()
	Phone.mem("rooms drawn")
	if is_instance_valid(_boot_cover):
		_boot_cover.call("set_stage", "So‘nggi tekshiruvlar", 0.96)
	# a slow PC: decide on shadows now, behind the loading screen. Switching them later, in play, makes the
	# OpenGL renderer recompile every material on screen at once, and the picture freezes for seconds.
	if _light():
		_fit_picture(_fine.size() - 1)
	if shadows and _light() and not _shadows_user and not _test_mode and adaptive_graphics:
		var ms := await _measure_frames(24)
		print("STARTUP frame %.1f ms with shadows" % ms)
		if ms > 38.0:
			shadows = false
			_apply_quality()
			await _spin_warm()
			_note = "Kompyuter sekin: soyalar o'chirildi (Esc menyusida qaytarish mumkin)"
			_note_t = 6.0
	if _light():
		if _plain:
			_pace_set = true
		_fit_picture(_rough)
	if _light() and not _test_mode and not _pace_set and adaptive_graphics:
		# the picture size this PC can carry, found while the loading screen still covers it
		for i in _fine.size():
			if not _keep_pace(1000.0 / maxf(await _measure_frames(12), 0.1)):
				break
	_warming = false
	_played = true
	if _test_mode and cars.size() > 0:
		# (the pooled cars drawn behind the loading screen once wrecked it)
		print("OWNCAR ok=", cars[0].engine_wear == 0.0 and cars[0].damage == 0.0 and cars[0].global_basis.y.y > 0.9)
	if adaptive_graphics and _light() and not _test_mode and (_plain or _rough > 0 or not shadows):
		_picture_notice()
	get_tree().create_timer(20.0, true, false, true).timeout.connect(_boot_done)
	if _heal_note != "":
		_note = _heal_note
		_note_t = 9.0
	_gov_hold = 25.0
	preload("res://scripts/updater.gd").settled()
	Phone.mem("play")
	if OS.get_environment("MEMLOG") == "2":
		load("res://tools/memcensus.gd").run(get_tree())
	get_tree().create_timer(15.0).timeout.connect(func():
		Phone.mem("15 s of play")
		if Phone.on():
			Phone.settled())
	if Phone.lean:
		get_tree().create_timer(300.0).timeout.connect(func(): Phone.settled(true))
	if is_instance_valid(_boot_cover):
		_boot_cover.call("finish")
		_boot_cover = null
	if not _been_up and not _test_mode:
		# after the greeting of the save has gone
		get_tree().create_timer(7.0).timeout.connect(func():
			if not _been_up and mountain == null and not is_instance_valid(_lab):
				show_msg("Shahar chetidan Shirin massiviga yo‘l bor: Daxbet ko‘chasidan shimolga hayda, xaritadagi ▲ belgisi", 9.0))


func _spin_warm() -> void:
	# In a software preview the requested views themselves compile the shaders.
	if _test_mode and OS.get_environment("WETSHOT_QUICK") == "1":
		return
	if cam == null:
		return
	var keep := cam.global_transform
	_spinning = true
	for pitch in [0.0, -0.35]:
		for k in 8:
			var b := Basis(Vector3.UP, TAU * k / 8.0) * Basis(Vector3.RIGHT, pitch)
			cam.global_transform = Transform3D(keep.basis * b, keep.origin)
			await get_tree().process_frame
			await get_tree().process_frame
	cam.global_transform = keep
	_spinning = false
	await get_tree().process_frame


## v117: the insides sleep until the player comes to them, so what is in them was not drawn by the turn above. One look at
## every kind of room, awake, through its back wall: its shaders are made here and not in the doorway.
func _rooms_warm() -> void:
	if cam == null or (_test_mode and OS.get_environment("WETSHOT_QUICK") == "1"):
		return
	var keep := cam.global_transform
	var fov := cam.fov
	var far := cam.far
	_spinning = true
	var seen := {}
	var t0 := Time.get_ticks_msec()
	BakedRoom.hold = Phone.on()
	city.stay = true                      # (the eye only looks in: the streets round the player stay)
	for place in interiors.places:
		if seen.has(place.kind) or not place.has("room"):
			continue
		seen[place.kind] = true
		place.room.wake(true)
		var root: Node3D = place.root
		var h: Vector3 = place.half
		cam.global_transform = root.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, minf(h.y * 0.5, 2.0), -h.z - 2.0))
		cam.fov = 100.0
		cam.far = h.z * 2.0 + 4.0           # the room alone, not the street in front of it
		for f in 2:
			await get_tree().process_frame
		place.room.wake(false)
	BakedRoom.hold = false
	city.stay = false
	print("STARTUP %d kinds of rooms in %d ms" % [seen.size(), Time.get_ticks_msec() - t0])
	cam.far = far
	cam.fov = fov
	cam.global_transform = keep
	_spinning = false
	await get_tree().process_frame


## the average time of n frames (ms), after a few to settle
func _measure_frames(n: int) -> float:
	for f in 4:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for f in n:
		await get_tree().process_frame
		if f >= 2 and Time.get_ticks_usec() - t0 > 1500000:
			return (Time.get_ticks_usec() - t0) / 1000.0 / (f + 1)     # slow enough to know
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


# ---------------------------------------------------------------- hang watchdog
## A side thread notices when the game stops ticking for 3 s and writes where it was to user://hang.txt
## (and the log), so a freeze on the player's PC can be traced.
var _beat := 0
var _phase := "start"
var _wd: Thread
var _wd_quit := false
var _wd_info := ""
var _gpu := ""
var _drv := ""
var _method := ""
var _intel := false


func _mark_render() -> void:
	_phase = "render (drawing the frame / video driver)"
	_wd_info = "hero=%s car=%s fps=%d draws=%d q=%d shadows=%s warm=%s" % [str(hero.global_position.snappedf(0.1)) if hero else "-",
		car.model_id if car else "none", Engine.get_frames_per_second(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		quality, shadows, _warming]


func _start_watchdog() -> void:
	_gpu = RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name() + " " + \
		str(OS.get_video_adapter_driver_info()) + " " + RenderingServer.get_current_rendering_method() + "/" + \
		RenderingServer.get_current_rendering_driver_name()
	_drv = RenderingServer.get_current_rendering_driver_name()
	_method = RenderingServer.get_current_rendering_method()
	_intel = _is_intel_igpu()
	print("GFX ", _gpu)
	if OS.get_cmdline_user_args().has("--hangtest"):
		get_tree().create_timer(4.0).timeout.connect(func(): OS.delay_msec(4500))
	_wd = Thread.new()
	_wd.start(_watchdog)


func _watchdog() -> void:
	var last := -1
	var still := 0
	var reported := false
	while not _wd_quit:
		OS.delay_msec(250)
		if _beat != last:
			if reported:
				print("WATCHDOG: game moving again after ", still * 0.25, " s")
			last = _beat
			still = 0
			reported = false
			continue
		still += 1
		if still == 12 and not reported:
			reported = true
			var msg := "%s  HANG: no frame for 3 s, stuck in: %s | %s | %s %s" % [Time.get_datetime_string_from_system(),
				_phase, _wd_info, _gpu, ""]
			print(msg)
			var f := FileAccess.open("user://hang.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://hang.txt") else FileAccess.WRITE)
			if f:
				f.seek_end()
				f.store_line(msg)
				f.close()
			if _played and not _warming and not _test_mode:
				_heal_after_hang()


func _exit_tree() -> void:
	if _wd:
		_wd_quit = true
		_wd.wait_to_finish()


func _inputs() -> void:
	var keys := {
		"move_fwd": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT], "sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "enter": [KEY_F, KEY_ENTER],
		"walk": [KEY_ALT], "horn": [KEY_H], "menu": [KEY_ESCAPE], "handbrake": [KEY_SPACE],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	# gamepad
	var pad := {"move_fwd": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0]}
	for a in pad:
		var e := InputEventJoypadMotion.new()
		e.axis = pad[a][0]
		e.axis_value = pad[a][1]
		InputMap.action_add_event(a, e)
	for a in {"enter": JOY_BUTTON_Y, "jump": JOY_BUTTON_A, "sprint": JOY_BUTTON_B, "handbrake": JOY_BUTTON_RIGHT_SHOULDER}.keys():
		var b := InputEventJoypadButton.new()
		b.button_index = {"enter": JOY_BUTTON_Y, "jump": JOY_BUTTON_A, "sprint": JOY_BUTTON_B, "handbrake": JOY_BUTTON_RIGHT_SHOULDER}[a]
		InputMap.action_add_event(a, b)


# ---------------------------------------------------------------- look
func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("range", load("res://textures/env/range.webp"))
	# a clear, sunny sky: deep blue overhead, paling towards a bright horizon, with fair-weather clouds
	sm.set_shader_parameter("sky_top_color", Color(0.215, 0.475, 0.850))
	sm.set_shader_parameter("clouds", load("res://models/samarkand/clouds.webp"))
	sm.set_shader_parameter("sky_horizon_color", Color(0.800, 0.905, 0.985))
	sm.set_shader_parameter("ground_horizon_color", Color(0.62, 0.66, 0.7))
	sm.set_shader_parameter("ground_bottom_color", Color(0.2, 0.2, 0.22))
	sm.set_shader_parameter("sky_curve", 0.30)
	sky.sky_material = sm
	if _light():
		# the light renderer rebuilds the sky's lighting in one frame: a smaller map makes that quick
		sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# fill light mostly neutral: all-sky fill tints grey asphalt and pavements blue
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_color = Color(0.68, 0.68, 0.66)
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# the crash zone's film curve: AgX pressed the whole day into a grey middle, as if seen through a dusty window
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.62
	env.ssao_enabled = not _light()
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.82, 0.94)
	env.fog_density = 0.0009
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.11
	env.adjustment_enabled = true
	# a sunny, clean grade: a little more contrast and colour
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.22
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(-35.0), 0)
	sun.light_energy = 2.2
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 0.8
	add_child(sun)


func _apply_quality() -> void:
	_hitch_q = true
	var vp := get_viewport()
	var full_render := not _light()
	# Do not briefly enable unavailable effects before turning them off in
	# Compatibility. That can trigger redundant environment/shader updates.
	env.ssao_enabled = quality >= 1 and full_render
	env.ssil_enabled = quality >= 3 and full_render
	env.ssr_enabled = quality >= 2 and full_render
	env.sdfgi_enabled = false                        # (the city's light is worked out beforehand and none of it asks for this any more)
	env.volumetric_fog_enabled = false       # (the air is in the city's own shaders: a second fog greyed the cars and people in it)
	env.glow_enabled = quality >= 1 and (daynight == null or daynight.night > 0.02)   # glow belongs to the night
	if daynight and daynight.way:
		daynight.way.set_level(quality)
	sun.shadow_enabled = shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [50.0, 65.0, 110.0, 200.0, 280.0][quality]
	sun.directional_shadow_blend_splits = quality >= 4
	fog_base = [0.00046, 0.00042, 0.00038, 0.00035, 0.00033][quality]
	env.fog_density = fog_base * (weather.fog_k() if weather else 1.0)
	env.ssr_max_steps = 96 if quality >= 4 else 48
	# screen-space effects: cheap half-size versions below Ultra, the full ones on Ultra 4K
	if full_render:
		RenderingServer.environment_set_ssao_quality(
			[RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
			RenderingServer.ENV_SSAO_QUALITY_HIGH, RenderingServer.ENV_SSAO_QUALITY_ULTRA][quality], quality < 3, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssr_roughness_quality(
			RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_HIGH if quality >= 4 else RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW)
	# a crisp picture: full resolution from "O'rta" up, with multisample anti-aliasing (smooth edges, sharp textures)
	# in place of TAA and FXAA, which both blur the whole frame; a sharpening pass then restores fine detail
	vp.use_taa = false
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 0 and not _light() else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X, Viewport.MSAA_4X][quality]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality == 0 and not _light() else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.75 if quality == 0 else 1.0
	vp.fsr_sharpness = 1.1                    # (its own 0.2 draws dark lines round the leaves)
	if _light():
		# v115: the light renderer has no FXAA, so "Past" used to be a picture at 85 % with bare stair-stepped edges.
		# It now starts as the crash zone does, at the window's own size with smooth edges; _keep_pace() lowers the
		# size only on a PC that is too slow for it
		_fit_picture()
	if quality >= 4 and not _light():
		# Ultra 4K on capable GPU: target 2160 raster lines, including a true 2x
		# supersample from a 1080p window. Smaller windows remain bounded at 2x.
		# Other tiers and the compatibility governor retain their original budgets.
		var h := float(DisplayServer.window_get_size().y)
		vp.scaling_3d_scale = GraphicsPace.ultra_scale(h)
	if _sharpen:
		_sharpen.visible = true
		(_sharpen.material as ShaderMaterial).set_shader_parameter("amount", [0.42, 0.32, 0.29, 0.25, 0.22][quality])
	vp.mesh_lod_threshold = [1.2, 1.0, 0.9, 0.7, 0.4][quality]
	if city:
		city.set_landscape_quality(quality)
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 2048, 4096, 8192][quality], true)
	if cam:
		cam.far = _view_far()
	if Phone.on():
		# phone: simpler far models sooner, a nearer far plane (the fog hides it) and a small shadow map
		vp.mesh_lod_threshold = 2.4 if quality == 0 else 1.6
		RenderingServer.directional_shadow_atlas_set_size(1024, true)
	_save_settings()
	if menu:
		_refresh_menu()


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if Phone.on():
		quality = 0          # a phone starts on the lightest graphics without sun shadows; the menu can raise them
		shadows = false
	if cf.load("user://settings.cfg") == OK:
		quality = clampi(int(cf.get_value("gfx2", "quality", 1)), 0, QUALITY_NAMES.size() - 1)
		adaptive_graphics = bool(cf.get_value("gfx2", "automatic", true))
		shadows = bool(cf.get_value("gfx2", "shadows", true))
		_shadows_user = bool(cf.get_value("gfx2", "shadows_user", false))
		# the sunny look (v30) relies on shadows: switch them on once for settings saved before it
		if int(cf.get_value("gfx2", "look", 0)) < 1:
			shadows = true
		if Phone.on() and not _shadows_user:
			shadows = false
		time_mode = clampi(int(cf.get_value("world", "time", 0)), 0, 2)
		weather_mode = clampi(int(cf.get_value("world", "weather", 0)), 0, Weather.NAMES.size() - 1)
		mouse_sens = clampf(float(cf.get_value("input", "mouse_sens", 1.0)), 0.3, 2.5)
		mouse_invert = cf.get_value("input", "mouse_invert", false) == true
		var sc := ConfigFile.new()
		if sc.load("user://safe.cfg") == OK and String(sc.get_value("safe", "pending", "")) == "lite":
			quality = 0
			shadows = false
			adaptive_graphics = true
			_shadows_user = false
			sc.set_value("safe", "pending", "")
			sc.set_value("safe", "lite_done", true)
			sc.save("user://safe.cfg")
		var fs := bool(cf.get_value("gfx", "fullscreen", false))
		if fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	preferred_quality = quality


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("gfx2", "quality", preferred_quality)
	cf.set_value("gfx2", "automatic", adaptive_graphics)
	cf.set_value("gfx2", "shadows", shadows)
	cf.set_value("gfx2", "look", 1)
	cf.set_value("gfx2", "shadows_user", _shadows_user)
	cf.set_value("world", "time", time_mode)
	cf.set_value("world", "weather", weather_mode)
	cf.set_value("input", "mouse_sens", mouse_sens)
	cf.set_value("input", "mouse_invert", mouse_invert)
	cf.set_value("gfx", "fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	cf.save("user://settings.cfg")


# ---------------------------------------------------------------- cars
func _spawn_cars() -> void:
	# along the kerbs all over the city: a few real cars where the player is, light copies everywhere else (KerbCars)
	kerb = KerbCars.new()
	add_child(kerb)
	city.parking_spots.append_array(Shirin.spots())
	kerb.setup(self, Car.todays(CAR_IDS, _light(), _test_mode))
	var first := kerb.fill(city.spawn_point)
	if first >= 0:
		# The single Tracker is always in the parking spot nearest the start,
		# never duplicated among the random traffic cars with the same plate.
		var s: Array = city.parking_spots[first]
		var c: Car = Car.create(Car.TRACKER_ID)
		if c:
			c.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(c)
			c.global_position = (s[0] as Vector3) + Vector3(0, 0.12, 0)
			c.rotation.y = s[1]
			c.reset_physics_interpolation()
			c.idle()
			cars.push_front(c)
			parked.push_front(c)
	get_tree().create_timer(1.5, false, true).timeout.connect(func():
		for pc in parked:
			if is_instance_valid(pc) and pc != car and pc.driver == null and pc.linear_velocity.length() < 0.3:
				pc.freeze = true)


func _nearest_car(p: Vector3, max_d: float) -> Car:
	var best: Car = null
	var bd := max_d
	for c in cars:
		if c.global_position.distance_to(p) > max_d + c.length + 1.5:
			continue
		var d := minf(c.door_point().distance_to(p), _body_dist(c, p) + 1.2)
		if d < bd:
			bd = d
			best = c
	return best


## how far p is from the car's body, on the ground plane (0 next to it, whichever side)
static func _body_dist(c: Car, p: Vector3) -> float:
	var l := c.global_transform.affine_inverse() * p
	var dx := maxf(absf(l.x) - c.half_width, 0.0)
	var dz := maxf(absf(l.z) - c.length * 0.5, 0.0)
	return Vector2(dx, dz).length()


## how much room there is behind and in front of the car before the next thing stands there
func _end_room(c: Car) -> Array:
	var out := [9.0, 9.0]
	var sp := get_world_3d().direct_space_state
	for e in 2:
		for x: float in [-0.75, 0.0, 0.75]:
			var a := c.global_transform * Vector3(c.half_width * x, 0.7, 0.0)
			var z := (c.length * 0.5 + 2.0) * (-1.0 if e == 0 else 1.0)
			var q := PhysicsRayQueryParameters3D.create(a, a + c.global_basis.z * z)
			q.exclude = [c.get_rid(), hero.get_rid()]
			var h := sp.intersect_ray(q)
			if h:
				out[e] = minf(out[e], maxf(0.0, a.distance_to(h.position) - c.length * 0.5))
	return out


## which end of the car to walk round: the nearer one, unless nobody gets through there
static func _door_end(c: Car, from: Vector3, room: Array) -> float:
	var l := c.global_transform.affine_inverse() * from
	var end := signf(l.z) if absf(l.z) > 0.01 else 1.0
	var here: float = room[0] if end < 0.0 else room[1]
	var there: float = room[1] if end < 0.0 else room[0]
	return -end if here < 0.72 and there > here + 0.1 else end


## where to walk next to reach the driver's door without walking into the car: round the nearer end first
static func _door_path(c: Car, from: Vector3, room := [9.0, 9.0], held_end := 0.0) -> Vector3:
	var door := c.door_point()
	var l := c.global_transform.affine_inverse() * from
	var dl := c.global_transform.affine_inverse() * door
	var side := signf(dl.x)
	var hw := c.half_width
	var hl := c.length * 0.5
	if l.x * side > hw + 0.25:
		return door
	var end := held_end if held_end != 0.0 else _door_end(c, from, room)
	var gap: float = room[0] if end < 0.0 else room[1]
	var out := clampf(gap * 0.5, 0.36, 0.9)           # between two parked cars: right in the middle
	var zend := end * (hl + out)
	if l.z * end < hl + out * 0.66:
		# beside the car on the wrong side: walk along it to the nearer end
		return c.global_transform * Vector3(clampf(l.x, -hw - 0.8, hw + 0.8) if absf(l.x) > hw else (-hw - 0.8) * side, 0.0, zend)
	# past the end: round the corner on the door side
	return c.global_transform * Vector3((hw + 0.9) * side, 0.0, zend)


func _toggle_car() -> void:
	if car == null:
		var c := _nearest_car(hero.global_position, 3.2)
		if c == null:
			# take a car from the traffic: it stops and becomes the player's
			var t: TrafficCar = traffic.near_car(hero.global_position, 2.6)
			if t == null:
				return
			c = _to_physical(t)
			if c == null:
				return
			c.linear_velocity = Vector3.ZERO
			_spawn_driver(c)
		elif Sitter.of(c):
			_spawn_driver(c)
		elif c.driver is JackedDriver:
			# the owner is driving it away: out they go again
			(c.driver as JackedDriver).eject()
		_cancel_entry()
		_exit = {}
		_seat_in(c)
		_play("door_shut", car.global_position)
	else:
		if car.linear_velocity.length() > 6.0:
			return
		_leave_car(0.0)


## the hero is now the driver of c: sitting in the seat, hands on the wheel (seen through the glass)
func _seat_in(c: Car) -> void:
	car = c
	drive_view=0
	car.freeze = false
	car.sleeping = false
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	hero.visible = true
	hero.auto = false
	hero.face_lock = false
	hero.hold = true
	hero.velocity = Vector3.ZERO
	hero.yaw = car.global_rotation.y
	seat.car = c
	seat.sit = 1.0
	seat.place = 1.0
	seat.yaw_k = 1.0
	seat.wheel = 1.0
	seat.duck = 0.0
	seat.exterior_reach=0.0
	seat.hand_r_w = 0.0
	seat.hand_l_w = 0.0
	seat.leg_in = [1.0, 1.0]
	seat.legs_out = false
	seat.outside_targets.clear()
	seat.outside_w=1.0
	seat.roll = 0.0
	arsenal.stow(true)
	_car_cam_yaw = car.rotation.y


## back on foot, standing free
func _stand_up() -> void:
	seat.clear()
	hero.hold = false
	hero.auto = false
	hero.face_lock = false
	arsenal.stow(false)


# ---------------------------------------------------------------- getting in and out
## E on foot: walk to the driver's door, reach for the handle and open it (hauling the driver out of a car from the
## traffic), step round the door, duck in and sit down, swing the legs in, pull the door shut, hands to the wheel
var _entry := {}
var _cam_len := 4.2          ## the walking camera's distance from the head, after walls and rooms
var _cam_n_prev := Vector3.ZERO
var _cam_p_prev := Vector3.ZERO
var _cam_go := Vector3.ZERO
var _cam_soft := 4.2         ## the distance the room allows, eased so a doorway does not jerk the view
var _cam_k := 1.0          ## camera blend after getting in: eases from the walking view to the chase view


func _begin_entry() -> void:
	if not _entry.is_empty() or not _exit.is_empty() or arsenal.aiming:
		return
	var c := _nearest_car(hero.global_position, 4.5)
	var jack := false
	if c == null:
		var t: TrafficCar = traffic.near_car(hero.global_position, 4.0)
		if t == null:
			return
		c = _to_physical(t)
		if c == null:
			return
		c.linear_velocity = Vector3.ZERO
		jack = true
	elif Sitter.of(c) and not c.driver:
		jack = true                   # (one the player ran into: its driver still sits in it)
	var keys := Input.get_vector("move_left", "move_right", "move_fwd", "move_back").length() > 0.5
	_entry = {"car": c, "phase": "walk", "t": 0.0, "jack": jack, "from": Vector3.ZERO, "free": not keys, "room": _end_room(c)}
	_entry.end = _door_end(c, hero.global_position, _entry.room)
	hero.auto = true
	arsenal.stow(true)


func _cancel_entry() -> void:
	if _entry.is_empty():
		return
	var settled: bool = _entry.get("phase", "") == "shut"
	_entry = {}
	if not settled and car == null:
		_stand_up()


## the driver's seat (where the hips go), in world space
static func seat_point(c: Car) -> Vector3:
	return c.global_transform * Seat.hip_local(c)


## where the hero stands beside the car, in the car's frame: k = 0 at the handle, 1 behind the swung-open door
static func _stand_local(c: Car, k: float) -> Vector3:
	var hp := Seat.hip_local(c)
	var at_handle := Vector3(c.side * maxf(Seat.door_out(c)+0.39,c.half_width+0.32), c.floor_y, (c._hinge.z - c._door_len * 0.98) if c._door else hp.z - 0.35)
	var behind := Vector3(c.side * (c.half_width + 0.55), c.floor_y, (c._hinge.z - c._door_len * 1.22) if c._door else hp.z - 0.6)
	return at_handle.lerp(behind, k)


## the opening between the open door and the body, beside the seat
static func _gap_local(c: Car) -> Vector3:
	var hp := Seat.hip_local(c)
	return Vector3(c.side * (c.half_width + 0.12), c.floor_y, hp.z - 0.05)


## from the seat, the hand beside the door reaches for its inside
func _door_hand(c: Car, k: float) -> void:
	if not c._door:
		seat.hand_l_w=0.0
		seat.hand_r_w=0.0
		return
	if c.side > 0.0:
		seat.hand_l = Seat.inner_handle_world(c)
		seat.hand_l_w = k
	else:
		seat.hand_r = Seat.inner_handle_world(c)
		seat.hand_r_w = k


## Face the door and use the hand nearest its handle; don't cross the
## body with the opposite arm on left- and right-hand drive vehicles.
func _outside_door_hand(c:Car,k:float)->void:
	seat.hand_l_w=0.0
	seat.hand_r_w=0.0
	if not c._door:return
	var target:=Seat.handle_world(c)
	if not _entry.has("reach_left"):
		var left:=c.side>0.0
		if hero.skel:
			var li:=hero.skel.find_bone("LeftArm")
			var ri:=hero.skel.find_bone("RightArm")
			if li>=0 and ri>=0:
				left=(hero.skel.global_transform*hero.skel.get_bone_global_pose(li).origin).distance_squared_to(target)<(hero.skel.global_transform*hero.skel.get_bone_global_pose(ri).origin).distance_squared_to(target)
		_entry.reach_left=left
	if _entry.reach_left:
		seat.hand_l=target
		seat.hand_l_w=k
	else:
		seat.hand_r=target
		seat.hand_r_w=k


## Underfoot ground beside the car (curbs and slopes aren't necessarily
## level with the middle of its suspension). Keep the origin just clear
## of a valid standing surface; never project the actor onto the car.
func _door_ground(c:Car,p:Vector3)->Vector3:
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.55,p-Vector3.UP*0.8,hero._mask,[hero.get_rid(),c.get_rid()])
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and (hit.normal as Vector3).y>0.55:
		p.y=(hit.position as Vector3).y+0.018
	return p


## World-space ankle at the side of the opening, facing the vehicle's
## heading. A tiny clearance gives the sole room on sloped pavement.
func _door_ankle(c:Car,foot:Vector3,i:int)->Vector3:
	var lateral:=c.global_basis.x.normalized()
	return _door_ground(c,foot+lateral*(0.11 if i==0 else -0.11))+Vector3.UP*0.092


static func _smooth(a: float, b: float, x: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


func _tick_entry(dt: float) -> void:
	var c: Car = _entry.car
	if not is_instance_valid(c) or c.is_queued_for_deletion() or (car != null and car != c):
		_cancel_entry()
		return
	_entry.t += dt * (1.0 if _entry.phase == "walk" else ENTRY_PACE)
	var door := c.door_point()
	var inward := c.global_position - door
	inward.y = 0.0
	var cxf := c.global_transform
	if _entry.phase in ["walk", "reach", "open"]:
		hero.auto_to = cxf * _stand_local(c, 0.0) if _entry.phase != "walk" else _door_path(c, hero.global_position, _entry.room, _entry.end)
		hero.auto_haste = false
		if _entry.phase == "walk":
			hero.auto_to = door if hero.global_position.distance_to(door) < 2.0 and (cxf.affine_inverse() * hero.global_position).x * c.side > 0.0 else hero.auto_to
			hero.auto_haste = hero.auto_to != door or hero.global_position.distance_to(door) > 1.15
		hero.auto_face = atan2(inward.x, inward.z)
		if _entry.phase!="walk":
			var to_handle:=Seat.handle_world(c)-hero.global_position
			to_handle.y=0
			if to_handle.length()>0.35:
				hero.auto_face=atan2(to_handle.x,to_handle.z)
	match _entry.phase:
		"walk":
			var to := door - hero.global_position
			to.y = 0.0
			var d := to.length()
			# keys still held from walking up don't cancel; only a fresh press after letting go does
			var keys := Input.get_vector("move_left", "move_right", "move_fwd", "move_back").length() > 0.5
			if not keys:
				_entry.free = true
			# something stands in the way (a tree, a post): round the other end; no way there either: straight in
			if hero.global_position.distance_to(_entry.get("spot", Vector3.INF)) > 0.25:
				_entry.spot = hero.global_position
				_entry.still = 0.0
			else:
				_entry.still += dt
			if _entry.still > 0.9 and d > 0.6 and not (keys and _entry.free):
				_entry.still = 0.0
				_entry.stuck = int(_entry.get("stuck", 0)) + 1
				if _entry.stuck == 1:
					_entry.end = -float(_entry.end)
					_entry.t = minf(_entry.t, 2.0)
				elif d < 7.0:
					if c.driver is JackedDriver:
						(c.driver as JackedDriver).eject()
					elif Sitter.of(c):
						_spawn_driver(c)
					_cancel_entry()
					_seat_in(c)
					_play("door_shut", c.global_position)
					return
			if (keys and _entry.free and _entry.t > 0.35) or d > 12.0 or _entry.t > 8.0 or c.linear_velocity.length() > 4.0:
				_cancel_entry()
			elif (d < 0.3 or (_entry.still > 0.2 and d < 0.75) or (_entry.t > 3.0 and d < 1.0) or (_entry.t > 6.0 and d < 1.8)) and \
					(absf(wrapf(hero.yaw - hero.auto_face, -PI, PI)) < 0.35 or _entry.t > 6.5):
				_entry.phase = "reach"
				_entry.t = 0.0
				seat.car = c
				hero.face_lock = true
				seat.sit = 0.0
				seat.place = 0.0
				seat.yaw_k = 0.0
				seat.wheel = 0.0
		"reach":
			# the nearer hand goes to the handle
			seat.exterior_reach=_smooth(0.04,0.4,_entry.t) if c._door else 0.0
			_outside_door_hand(c,_smooth(0.12,0.48,_entry.t))
			if _entry.t > 0.53:
				_entry.phase = "open"
				_entry.t = 0.0
				c.set_door(true)
				_play("door_open", door)
				if c.driver is JackedDriver:
					# the owner is driving it away: out they go again
					(c.driver as JackedDriver).eject()
		"open":
			# the hand pulls the door round and the hero steps back behind it; let go once it is wide
			var opening:=c.door_open if c._door else 1.0
			# Initial pull unlatches the door; let its swing finish
			# without forcing the arm to follow past its actual reach.
			_outside_door_hand(c,1.0-_smooth(0.31,0.56,opening))
			seat.exterior_reach=1.0-_smooth(0.33,0.72,opening)
			hero.auto_to = cxf * _stand_local(c, _smooth(0.0, 0.85, opening))
			# a car from the traffic: once the door is open, the driver is hauled out (and the hero steps back with them)
			if _entry.jack and not _entry.get("pulled", false) and opening > 0.6:
				_entry.pulled = true
				_entry.pull_t = _entry.t
				_spawn_driver(c, true)
				sound.body_hit(door)
				voices.carjacked(door)
			if _entry.jack and _entry.get("pulled", false):
				var pk := clampf((_entry.t - float(_entry.pull_t)) / 0.55, 0.0, 1.0)
				hero.auto_to += -inward.normalized() * sin(pk * PI) * 0.6
			if _entry.t > (1.35 if _entry.jack else 0.55) and opening > 0.85 and (not _entry.jack or _entry.get("pulled", false)):
				_entry.phase = "in"
				_entry.t = 0.0
				_entry.from = cxf.affine_inverse() * hero.global_position
				_entry.yaw0 = hero.yaw
				# Preserve actual last planted ankles as the body starts a
				# separate step to the opening. Coordinates follow the car.
				var inv:=cxf.affine_inverse()
				var initial_feet: Array[Vector3]=[]
				for n in ["LeftFoot","RightFoot"]:
					var bi:=hero.skel.find_bone(n) if hero.skel else -1
					var offset:=Vector3(cos(hero.yaw),0,-sin(hero.yaw))*(0.11 if n=="LeftFoot" else -0.11)
					var ankle:=hero.skel.global_transform*hero.skel.get_bone_global_pose(bi).origin if bi>=0 else hero.global_position+offset+Vector3.UP*0.09
					initial_feet.append(inv*ankle)
				_entry.feet=initial_feet
				hero.auto = false
				hero.face_lock = false
				hero.hold = true
				seat.exterior_reach=0.0
				_outside_door_hand(c,0.0)
		"in":
			# like a person gets into a car: step into the gap facing forward, lift the right leg in over the sill,
			# lower in sideways onto the seat with the head ducked under the frame, then lift the left leg in after it
			var T := 1.7
			var k := clampf(_entry.t / T, 0.0, 1.0)
			var from: Vector3 = _entry.from
			var gap := _gap_local(c)
			var near := 1 if c.side > 0.0 else 0        # the leg on the car's side goes in first
			var base_l := from.lerp(gap + Vector3(0.1 * c.side, 0, 0), _smooth(0.0, 0.25, k))
			seat.base = _door_ground(c,cxf * base_l)
			hero.global_position = seat.base
			hero.yaw = _entry.yaw0
			seat.foot_out = cxf*(gap+Vector3(0.14*c.side,0.0,0.0))
			seat.legs_out = true
			seat.outside_w=1.0
			seat.outside_targets.clear()
			for i in 2:
				var moved:=_smooth(0.01,0.21,k) if i==near else _smooth(0.19,0.43,k)
				var planted:Vector3=cxf*_entry.feet[i]
				var goal:=_door_ankle(c,seat.foot_out,i)
				seat.outside_targets.append(planted.lerp(goal,moved)+Vector3.UP*sin(moved*PI)*0.075)
			seat.yaw_k = _smooth(0.0, 0.25, k)
			seat.leg_in[near] = _smooth(0.21, 0.46, k)
			seat.sit = _smooth(0.28, 0.8, k)
			seat.place = _smooth(0.39, 0.86, k)
			seat.roll = c.side * sin(_smooth(0.3, 0.9, k) * PI) * 0.33
			# Duck before crossing the door frame, and only straighten
			# once the pelvis and second leg are inside the cabin.
			seat.duck = _smooth(0.16,0.43,k)*(1.0-_smooth(0.78,0.99,k))
			seat.leg_in[1 - near] = _smooth(0.65, 0.96, k)
			if k >= 1.0:
				# seated: the car is the player's now, the left hand pulls the door shut, then goes to the wheel
				_entry.phase = "shut"
				_entry.t = 0.0
				_seat_in(c)
				seat.wheel = 0.0
				_cam_k = 0.0
		"shut":
			# lean out to the door, take the handle on its inside and pull it round; let go as it shuts
			var reach := _smooth(0.0, 0.3, _entry.t)
			if _entry.t > 0.3 and c.door_want > 0.5:
				c.set_door(false)
				_play_later("door_shut", c, 0.28)
			_door_hand(c, reach * (1.0 - _smooth(0.7, 0.95, _entry.t)))
			seat.roll = c.side * -0.35 * reach * clampf(c.door_open * 1.4, 0.0, 1.0)
			seat.wheel = _smooth(0.65, 1.0, _entry.t)
			if _entry.t > 1.0:
				seat.roll = 0.0
				_door_hand(c, 0.0)
				seat.wheel = 1.0
				_entry = {}


## E in a slow car: the left hand opens the door, the legs swing out, the hero stands up beside it and the door
## shuts behind
var _exit := {}
const ENTRY_PACE := 1.25  ## quick but deliberate: one distinct planted step per leg


func _begin_exit() -> void:
	if not _exit.is_empty() or car.linear_velocity.length() > 2.0:
		return
	if not _entry.is_empty():
		_entry = {}
	var c := car
	car.idle()
	car = null
	hero.yaw = c.global_rotation.y
	_exit = {"car": c, "t": 0.0, "phase": "open"}


func _tick_exit(dt: float) -> void:
	var c: Car = _exit.car
	if not is_instance_valid(c):
		_stand_up()
		_exit = {}
		return
	_exit.t += dt * ENTRY_PACE
	var cxf := c.global_transform
	var cy := c.global_rotation.y
	match _exit.phase:
		"open":
			seat.wheel = 1.0 - _smooth(0.0, 0.25, _exit.t)
			_door_hand(c, _smooth(0.05, 0.3, _exit.t))
			if _exit.t > 0.3 and c.door_want < 0.5:
				c.set_door(true)
				_play("door_open", c.global_position)
			if _exit.t > 0.3 and (c.door_open > 0.7 or not c._door):
				_exit.phase = "out"
				_exit.t = 0.0
				# from here the base is outside the door: the hips lift off the seat towards it
				hero.yaw = cy
				seat.wheel = 0.0
		"out":
			# the reverse: the left leg out onto the ground, out sideways under the frame and up, the right leg after,
			# then a step back clear of the door
			var T := 1.6
			var k := clampf(_exit.t / T, 0.0, 1.0)
			_door_hand(c, 1.0 - _smooth(0.0, 0.2, k))
			var gap := _gap_local(c)
			var near := 1 if c.side > 0.0 else 0
			var out_l := (gap + Vector3(0.1 * c.side, 0, 0)).lerp(_stand_local(c, 1.0), _smooth(0.78, 1.0, k))
			seat.base = _door_ground(c,cxf*out_l)
			hero.global_position = seat.base
			seat.foot_out = cxf*(gap+Vector3(0.14*c.side,0.0,0.0))
			seat.legs_out = true
			seat.outside_w=1.0-_smooth(0.89,1.0,k)
			seat.outside_targets.clear()
			for i in 2:
				var moved:=_smooth(0.74,0.9,k) if i==1-near else _smooth(0.82,0.98,k)
				var from:=_door_ankle(c,seat.foot_out,i)
				var goal:=_door_ankle(c,cxf*_stand_local(c,1.0),i)
				seat.outside_targets.append(from.lerp(goal,moved)+Vector3.UP*sin(moved*PI)*0.075)
			seat.yaw_k = 1.0
			seat.leg_in[1 - near] = 1.0 - _smooth(0.06, 0.32, k)
			seat.place = 1.0 - _smooth(0.23, 0.64, k)
			seat.sit = 1.0 - _smooth(0.28, 0.75, k)
			seat.roll = c.side * sin(_smooth(0.15, 0.7, k) * PI) * 0.28
			seat.duck = _smooth(0.0,0.23,k)*(1.0-_smooth(0.64,0.84,k))
			seat.leg_in[near] = 1.0 - _smooth(0.48, 0.79, k)
			if k >= 1.0:
				_stand_up()
				hero.global_position = _door_ground(c,cxf*_stand_local(c,1.0))
				hero.reset_physics_interpolation()
				hero.velocity = Vector3.ZERO
				cam_yaw = cy + PI
				_exit.phase = "away"
				_exit.t = 0.0
		"away":
			# a step clear, then the door swings shut
			if _exit.t > 0.35:
				c.set_door(false)
				_play_later("door_shut", c, 0.28)
				_exit = {}


## the hero gets out at once (pushed: how far from the door the owner shoves them)
func _leave_car(pushed: float) -> void:
	_exit = {}
	_cancel_entry()
	_stand_up()
	var p := car.door_point() + (car.door_point() - car.global_position).normalized() * pushed
	hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	hero.visible = true
	hero.global_position = _door_ground(car, p)          # (feet on the ground: no little drop beside the car)
	hero.reset_physics_interpolation()
	hero.velocity = Vector3.ZERO
	hero.yaw = car.rotation.y + PI / 2.0
	cam_yaw = car.rotation.y + PI
	car.idle()
	car.swing_door(0.9)
	_play("door_open", car.global_position)
	car = null


## a sound a moment from now, where the car is then (a door that is still swinging shut)
func _play_later(n: String, c: Node3D, after: float) -> void:
	# Cars can be recycled before a delayed door sound fires. Keep a weak
	# reference rather than capturing a node the timer may outlive.
	var ref:WeakRef=weakref(c)
	get_tree().create_timer(after, false).timeout.connect(func():
		var target:=ref.get_ref() as Node3D
		if is_instance_valid(target):
			_play(n, target.global_position))


func _spawn_driver(c: Car, drag := false) -> void:
	if traffic._people.is_empty():
		return
	# whoever sat at the wheel, and nobody else
	var sat := Sitter.of(c)
	var who: PackedScene = sat.person if sat else traffic._people[randi() % traffic._people.size()]
	var d := JackedDriver.new()
	d.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(d)
	d.start(self, c, who, drag)
	drivers.append(d)
	# those who rode along get out on their own side and run
	for s in Sitter.all(c):
		if s.at != "drive":
			var q := JackedDriver.new()
			q.process_mode = Node.PROCESS_MODE_PAUSABLE
			add_child(q)
			q.run_from(self, c, s.person, s.at == "back")
			drivers.append(q)
		s.leave()


## the owner reached the door while the car stood still: the player is pulled out, the owner drives off
func driver_took_back(d: JackedDriver) -> void:
	if car == d.car:
		_leave_car(1.4)
		show_msg("Egasi mashinasini qaytarib oldi!")
	d.car.freeze = false
	d.car.sleeping = false
	Sitter.put(d.car, d.car.model_id, d.car.floor_y, d.who)
	_play("door_shut", d.car.global_position)


func remove_car(c: Car) -> void:
	if c == car:
		return
	cars.erase(c)
	if kerb:
		kerb.loose.erase(c)
	c.queue_free()


## everyone a bullet can hit on the street
func shootable_peds() -> Array:
	var a: Array = []
	a.append_array(traffic.peds)
	a.append_array(drivers)
	return a


func _step_drivers(dt: float) -> void:
	for i in range(drivers.size() - 1, -1, -1):
		var d := drivers[i]
		# run over by the player's car
		if car and d.visible and d.state != "dead" and d.mood != "drive":
			var local := car.global_transform.affine_inverse() * d.position
			if absf(local.x) < car.half_width + 0.35 and absf(local.z) < car.length * 0.5 + 0.35 \
					and local.y > -1.0 and local.y < 2.0 and car.linear_velocity.length() > 3.0:
				d.knock(car.linear_velocity)
				police.crime(1)
		if not d.step(dt):
			drivers.remove_at(i)
			if is_instance_valid(d.car) and d.car.driver == d:
				d.car.driver = null
			d.queue_free()


func _play(n: String, at: Vector3) -> void:
	if _sfx.has(n):
		var p: AudioStreamPlayer3D = _sfx[n]
		p.global_position = at
		p.play()


# ---------------------------------------------------------------- loop
var _lab: CanvasLayer
const LAB_DRIVEN := "res://lab/live_lab.gd"
const LAB_OLDER := "res://lab/lab.gd"        # where the live solver has no library for the machine
const LiveSolver := preload("res://lab/live_solver.gd")
const Gate := preload("res://scripts/crash_gate.gd")
var crash_gate: Node3D
var bebip: Node3D                            ## the lift game's house beside it (bebip_gate.gd)
var jostle: Jostle                    ## people and cars are solid to each other
var _mend_t := 0.0
var shade: CityShade                  ## the cars' and people's shade on the city's ground
var tyres: Tyres                      ## smoke and black lines behind the player's car
var _driven: Car = null               ## the car the player drove last step
var _over_t := 0.0                    ## seconds it has lain on its side or roof
var hills: MountainRoad               ## v140: the real road north to Shirin massivi (v125 had a mountain here)
var mountain: MountainRoad = null    ## the same, but only while the player is out there
var _lab_card: Button
var _been_up := false                 ## the player has been on the mountain road once: no more word about it at the start
var _lab_transition_busy := false

# F7 cycles standard framing, a clean wide frame and a portrait lens.
# The usual camera collision sweep remains active at all three settings.
var _lens_hidden: Array[Node3D] = []

func _portrait_clearance() -> void:
	var a := cam.global_position
	var b := hero.global_position + Vector3.UP * 1.45
	for ped in traffic.peds:
		var centre := ped.global_position + Vector3.UP * 1.36
		var near := Geometry3D.get_closest_point_to_segment(centre, a, b)
		if centre.distance_squared_to(near) < 0.62 and ped.model.visible:
			_lens_hidden.append(ped.model)
			ped.model.hide()


func _restore_people() -> void:
	for model in _lens_hidden:
		if is_instance_valid(model): model.show()
	_lens_hidden.clear()


func _set_lens(value: int) -> void:
	_restore_people()
	photo_lens=value
	if value==2:
		_sync_focus()
	elif _focus_view:
		_focus_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_sharpen.material=_standard_mat
		_clear_focus()
	hud_layer.visible=value==0
	if missions:missions.visible=value==0


func _clear_focus() -> void:
	for obj in _focus_objects:
		if is_instance_valid(obj):obj.layers &= ~FOCUS_LAYER
	_focus_objects.clear()
	_focus_subject=null


func _sync_focus() -> void:
	if not _focus_view:
		_standard_mat=_sharpen.material
		_focus_view=SubViewport.new()
		_focus_view.name="SubjectCoverage"
		_focus_view.transparent_bg=true
		_focus_view.positional_shadow_atlas_size=0
		_focus_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(_focus_view)
		_focus_cam=Camera3D.new()
		_focus_cam.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		_focus_cam.cull_mask=FOCUS_LAYER
		_focus_cam.environment=Environment.new()
		_focus_cam.environment.background_mode=Environment.BG_COLOR
		_focus_cam.environment.background_color=Color.TRANSPARENT
		_focus_view.add_child(_focus_cam)
		_focus_mat=ShaderMaterial.new()
		_focus_mat.shader=preload("res://shaders/focus.gdshader")
		_focus_mat.set_shader_parameter("subject",_focus_view.get_texture())
	var subject:Node3D=car if car else hero.model
	if subject!=_focus_subject:
		_clear_focus()
		_focus_subject=subject
		for obj in subject.find_children("*","GeometryInstance3D",true,false):
			if (obj.layers & FOCUS_LAYER)==0:
				obj.layers |= FOCUS_LAYER
				_focus_objects.append(obj)
	var size_px:=get_viewport().get_visible_rect().size
	var target:=Vector2i(size_px*minf(0.65,850.0/maxf(1.0,size_px.x)))
	if target.x<2 or target.y<2:return
	if _focus_view.size!=target:_focus_view.size=target
	_focus_cam.global_transform=cam.global_transform
	_focus_cam.fov=cam.fov
	_focus_cam.near=cam.near
	_focus_cam.far=minf(cam.far,55.0)
	_focus_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_sharpen.material=_focus_mat


## the two ways out of the city (City._build_rim): Firdavsiy street leads west to the test ground, Motrid street north, up
## through the foothills to the mountain road
func _install_crash_gate() -> void:
	crash_gate = Gate.new()
	crash_gate.name = "Avtopoligon"
	crash_gate.transform = city.gates.crash
	add_child(crash_gate)
	crash_gate.call("build_facility")
	Phone.mem("crash zone")
	bebip = preload("res://scripts/bebip_gate.gd").new()
	crash_gate.add_child(bebip)
	bebip.setup(self)
	Phone.mem("bebip")
	hills = MountainRoad.new()
	hills.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(hills)
	hills.setup(self)
	Phone.mem("mountain road")
	tyres = Tyres.new()
	tyres.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(tyres)
	tyres.setup(self, quality <= 0 or OS.has_feature("mobile"))


func _open_lab_gate() -> void:
	if _warming or _lab_transition_busy or is_instance_valid(_lab) or get_tree().paused:
		return
	_lab_transition_busy = true
	_show_menu(true)
	menu.hide()
	var cover := preload("res://scripts/loading_screen.gd").new()
	cover.gate_mode = true
	add_child(cover)
	cover.set_stage("Avtopoligon fayllari yuklanmoqda", 0.14)
	var tree := get_tree()
	await tree.process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var lab_script: Script
	var lab_path := LAB_DRIVEN if LiveSolver.available() else LAB_OLDER
	if ResourceLoader.has_cached(lab_path):
		lab_script = load(lab_path) as Script
	elif ResourceLoader.load_threaded_request(lab_path, "Script", false) == OK:
		var progress: Array = []
		while is_inside_tree():
			var result := ResourceLoader.load_threaded_get_status(lab_path, progress)
			if result == ResourceLoader.THREAD_LOAD_LOADED:
				lab_script = ResourceLoader.load_threaded_get(lab_path) as Script
				break
			if result != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				break
			if not progress.is_empty():
				cover.set_stage("Avtopoligon fayllari yuklanmoqda", 0.14 + 0.59 * float(progress[0]))
			await tree.process_frame
	if lab_script == null:
		cover.queue_free()
		_lab_transition_busy = false
		crash_gate.call("reset_tracking")
		_show_menu(false)
		_note = "Avtopoligon ochilmadi. Orqaga chiqib, qayta kirib ko‘ring."
		_note_t = 6.0
		push_error("Crash lab failed to load")
		return
	cover.set_stage("Sinov maydoni tayyorlanmoqda", 0.82)
	await tree.process_frame
	var session: CanvasLayer = lab_script.new() as CanvasLayer
	_lab = session
	hud_layer.visible = false
	visible = false
	session.connect("leave", func():
		visible = true
		hud_layer.visible = true
		_lab = null
		crash_gate.call("reset_tracking")
		_show_menu(false))
	add_child(session)
	# two whole pictures behind the cover: the first one makes the shaders of all that is seen in it
	for k in 3:
		await tree.process_frame
	cover.finish()
	_lab_transition_busy = false


## the player has driven (or walked) out of the city up the mountain road, or has come back down
func on_hills(up: bool) -> void:
	if cam:
		cam.far = _view_far()
	if up and not _been_up:
		_been_up = true
		_save_progress()
		show_msg("Shirin massivi yo‘li: Motrid ko‘chasi, halqa yo‘li va Qoradaryo ko‘prigi. Shirinda radar, chegara %d km/soat" % int(MountainRoad.RADAR_KMH), 7.0)


## how far the eye reaches: the mountain stands behind the city from everywhere in it
func _view_far() -> float:
	if mountain:
		return MountainRoad.FAR
	return minf(3700.0, Phone.FAR) if Phone.on() else 3700.0


var drive_view:=0
var _return_sky:=Vector2i(-1,-1)
func _rainy_night() -> void:
	if _return_sky.x<0:
		_return_sky=Vector2i(time_mode,weather_mode)
		time_mode=2
		weather_mode=3
	else:
		time_mode=_return_sky.x
		weather_mode=_return_sky.y
		_return_sky=Vector2i(-1,-1)
	weather.set_mode(weather_mode)
	weather._snap()
	daynight.set_mode(time_mode)
	_refresh_menu()

## v120 phone: a finger dragged over the right of the screen turns the camera as the mouse does
func touch_look(rel: Vector2) -> void:
	if get_tree().paused or arrested:
		return
	var sx := 0.0052 * mouse_sens
	var sy := 0.0044 * mouse_sens * (-1.0 if mouse_invert else 1.0)
	cam_yaw -= rel.x * sx
	cam_pitch = clampf(cam_pitch + rel.y * sy, -1.2, 0.6)
	_car_cam_yaw -= rel.x * sx


## v165: the pointer in the middle of the game. The mouse turns the camera, so there is nothing to click the small map with:
## Tab brings the arrow out (and puts it away), a click on the small map then opens the big one, a click elsewhere goes on
## playing. While the arrow is out, and until that click is let go, the mouse neither shoots nor strikes (mouse_plays).
var mouse_out := false
var _mouse_held := false


func mouse_plays() -> bool:
	if _mouse_held and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_mouse_held = false
	return not mouse_out and not _mouse_held and not Phone.on()


func _pointer(e: InputEvent) -> bool:
	if Phone.on() or menu == null or menu.visible or _warming or (online and online.panel.visible):
		mouse_out = false
		return false
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_TAB and not e.alt_pressed and not get_tree().paused:
		_mouse_out(not mouse_out)
		return true
	if mouse_out and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var on_map: bool = Rect2(minimap.global_position, Vector2.ONE * Minimap.R * 1.52).grow(6.0).has_point(e.position)
		_mouse_held = true
		_mouse_out(false)
		if on_map:
			citymap.open.call_deferred()
		return true
	return false


func _mouse_out(on: bool) -> void:
	mouse_out = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	_note = "Kichik xaritani bosing: katta xarita ochiladi    Tab  Yopish"
	_note_t = 8.0 if on else 0.0
	if on:
		Input.warp_mouse(minimap.global_position + Vector2(Minimap.R * 1.52 + 70.0, Minimap.R * 0.5))


func _unhandled_input(e: InputEvent) -> void:
	if _boot_building or _lab_transition_busy:
		return
	if is_instance_valid(_lab):
		return
	if online and online.typing:
		return
	if citymap and citymap.visible:
		return
	if _pointer(e):
		get_viewport().set_input_as_handled()
		return
	if online and online.on() and e is InputEventKey and e.pressed and not e.echo and not menu.visible and not online.panel.visible and not _warming:
		if e.physical_keycode == KEY_V:
			online.mic(not online.voice.mic_on)
			return
		if e.physical_keycode == KEY_T:
			online.chat()
			get_viewport().set_input_as_handled()
			return
	if car and e is InputEventKey and e.pressed and not e.echo and not get_tree().paused and not _warming:
		if e.physical_keycode==KEY_B:
			car.toggle_club()
			return
		if e.physical_keycode==KEY_C:
			drive_view=(drive_view+1)%3
			return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_N and not get_tree().paused and not _warming:
		_rainy_night()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F7 and not get_tree().paused and not _warming:
		_set_lens((photo_lens+1)%3)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# mouse right turns right, mouse down looks down (unless the player chose inverted in the menu)
		var sx := 0.0026 * mouse_sens
		var sy := 0.0022 * mouse_sens * (-1.0 if mouse_invert else 1.0)
		cam_yaw -= e.relative.x * sx
		cam_pitch = clampf(cam_pitch + e.relative.y * sy, -1.2, 0.6)
		_car_cam_yaw -= e.relative.x * sx
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			if car:
				car_zoom = maxf(0.7, car_zoom - 0.1)
			else:
				cam_dist = maxf(2.2, cam_dist - 0.4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if car:
				car_zoom = minf(1.6, car_zoom + 0.1)
			else:
				cam_dist = minf(9.0, cam_dist + 0.4)
		elif menu and not menu.visible and not Phone.on():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if arrested and not e.is_action_pressed("menu"):
		return
	if e.is_action_pressed("menu"):
		if online and online.panel.visible:
			online.show_panel(false)
			_show_menu(false)
			return
		_show_menu(not menu.visible)
	elif e.is_action_pressed("enter") and not menu.visible:
		if online and car == null and _entry.is_empty() and _exit.is_empty() and online.try_ride():
			return
		if car:
			_begin_exit()
		else:
			_begin_entry()
	elif e is InputEventKey and e.pressed and not e.echo and car == null and not menu.visible and \
			e.physical_keycode in [KEY_1, KEY_2, KEY_3, KEY_Q, KEY_R]:
		match e.physical_keycode:
			KEY_1: arsenal.select(0)
			KEY_2: arsenal.select(1)
			KEY_3: arsenal.select(2)
			KEY_Q: arsenal.cycle(1)
			KEY_R: arsenal.reload()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E and car and not menu.visible:
		missions.buy_engine()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E and car == null and not menu.visible:
		if not interiors.sitting.is_empty():
			interiors.try_sit(hero.global_position)
		elif not dealer.try_buy() and not interiors.try_home(hero.global_position) \
				and not interiors.try_vault(hero.global_position) \
				and not interiors.try_lift(hero.global_position) \
				and not interiors.try_eat(hero.global_position) \
				and not interiors.try_dress(hero.global_position):
			interiors.try_sit(hero.global_position)
	elif e.is_action_pressed("horn") and car:
		_play("horn", car.global_position)
		if online:
			online.horn()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_R and car and not menu.visible:
		radio.next()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		show_fps = not show_fps
		hud_fps.visible = show_fps
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_F11:
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_save_settings()


## whoever has slipped through the ground of the city stands on it again
func _out_of_the_ground() -> void:
	var b: PhysicsBody3D = car if is_instance_valid(car) else hero
	var p := b.global_position
	if not City.streets(p.x, p.z) or p.y > City.hy(p.x, p.z, p.y) - 8.0:
		return
	b.global_position.y = City.walk_y(p.x, p.z, p.y) + (0.8 if b == car else 0.2)
	if b == car:
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_basis = Basis(Vector3.UP, car.global_rotation.y)
	else:
		hero.velocity = Vector3.ZERO
	b.reset_physics_interpolation()


## a car that has come to lie on its side or roof is put back on its wheels where it is
func _set_upright(c: Car) -> void:
	var p := c.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 8.0)
	q.exclude = [c.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var floor_at: Vector3 = hit.position if hit else p
	var ahead := c.global_basis.z
	ahead.y = 0.0
	if ahead.length() < 0.2:
		ahead = c.global_basis.y * Vector3(1, 0, 1)
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.global_transform = Transform3D(Basis.looking_at(-ahead.normalized(), Vector3.UP), Vector3(p.x, floor_at.y - c.floor_y + 0.25, p.z))
	c.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	if _boot_building:
		return
	_beat += 1
	_phase = "physics"
	if get_tree().paused:
		return
	if mountain == null and not _warming and not _lab_transition_busy and is_instance_valid(crash_gate):
		var player_at := car.global_position if is_instance_valid(car) else hero.global_position
		if crash_gate.call("track", player_at):
			_open_lab_gate.call_deferred()
			return
	if mountain == null and _beat % 30 == 0:
		_out_of_the_ground()
		if city.quarters:
			city.quarters.bounds(0.5, self)
	Ped.player_pos = hero.global_position if car == null else Vector3(1e9, 0, 0)
	if car:
		var th := Input.get_action_strength("move_fwd") - Input.get_action_strength("move_back")
		var st := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		if Hero.deaf:
			th = 0.0
			st = 0.0
		car.tune = engine_level
		if _driven != car:
			if is_instance_valid(_driven):
				_driven.drift_k = 0.0
			_driven = car
		car.drift_k = 1.0
		car.pulling_off = th > 0.9 and car._sport and car.speed_kmh() < 26.0
		_over_t = _over_t + dt if car.global_basis.y.y < 0.35 and car.linear_velocity.length() < 2.5 else 0.0
		if _over_t > 1.4:
			_over_t = 0.0
			_set_upright(car)
		if arrested or _entry.get("phase","")=="shut":
			# Player has sat down, but is still pulling the door shut.
			car.drive(dt, 0.0, 0.0, true)
		else:
			car.drive(dt, th, st, Input.is_action_pressed("handbrake"))
		hero.global_position = car.global_position
		hero.reset_physics_interpolation()
		# bumping a traffic car turns it into a real one that can be pushed and wrecked
		for b in car.get_colliding_bodies():
			if b is TrafficCar and not b.has_meta("bus") and not b.has_meta("friend"):
				_to_physical(b)
		sound.car_physics(car, dt)
	else:
		hero.cam_yaw = cam_yaw
		_prev_speed = 0.0
	_phase = "physics: traffic"
	var pt := Time.get_ticks_usec()
	if hills and not _warming:
		hills.physics(dt)
	if cam and not _warming:
		# the traffic keeps clear of police cars standing in the road as of any parked car
		var free: Array = kerb.loose if kerb else cars
		var stand: Array = free if police.units.is_empty() else free + police.street_cars()
		traffic.step(dt, car.global_position if car else hero.global_position, -cam.global_transform.basis.z, car, hero.global_position, stand)
		jostle.tick(dt)
		_mend_t += dt
		if _mend_t > 2.0:
			_mend_t = 0.0
			city.mend(hero.global_position)
		pt = _pt("traffic", pt)
		buses.step(dt, car.global_position if car else hero.global_position, -cam.global_transform.basis.z)
		pt = _pt("buses", pt)
	_phase = "physics: police"
	if not _warming:
		police.step(dt)
	pt = _pt("police", pt)
	_phase = "physics: drivers"
	if not _warming:
		_step_drivers(dt)
	pt = _pt("drivers", pt)
	_phase = "physics: parked cars"
	# parked cars wake up when something comes near, and freeze again once they are far and still
	var focus := car.global_position if car else hero.global_position
	var shadow_d: float = [30.0, 40.0, 60.0, 90.0, 120.0][quality]
	var shadow_pass := _beat % 15 == 0
	for c in cars:
		if shadow_pass:
			c.set_shadow(c == car or c.global_position.distance_to(focus) < shadow_d)
		if c == car or c.driver != null:
			continue
		var d := c.global_position.distance_to(focus)
		if c.freeze and d < 14.0 and car != null:
			c.freeze = false
		elif not c.freeze and d > 60.0 and c.linear_velocity.length() < 0.2:
			c.idle()
			c.freeze = true
	# v117: standing cars rest: nothing of theirs is worked out until they are moved or hit
	_rest_i += 1
	for i in cars.size():
		var rc: Car = cars[i]
		if rc.resting != rc.freeze and (rc.resting or (i + _rest_i) % 6 == 0):
			rc.rest(rc.freeze)
		elif rc.resting and (i + _rest_i) % 6 == 0:
			rc.rest(true)
	if dealer and _rest_i % 6 == 0:
		for dc in dealer._display:
			if is_instance_valid(dc[0]) and dc[0] is Car:
				(dc[0] as Car).rest((dc[0] as Car).freeze)
	if kerb and not _warming:
		kerb.step()
	_pt("parked", pt)


var _rest_i := 0


# ---------------------------------------------------------------- the cars by the player
## v117: on the light renderer every car is thinned a little more than elsewhere (Car.lod), which nobody sees across the
## street but showed on the one the player stood next to. The nearest few are drawn as they were made; what that takes
## comes from what now sleeps unseen.
const DETAIL_CARS := 3
const DETAIL_NEAR := 15.0
var _detailed: Array = []
var _detail_t := 0.0


func _near_detail(dt: float) -> void:
	_detail_t -= dt
	if _detail_t > 0.0 or Car.lod >= 1.0 or _plain or cam == null:
		return
	_detail_t = 0.25
	var eye := cam.global_position
	var found: Array = []
	var lists: Array = [cars, traffic.cars]
	if dealer:
		lists.append(dealer._display.map(func(d): return d[0]))
	for u in police.units:
		lists.append([u.get("car")])
	for list in lists:
		for c in list:
			if is_instance_valid(c) and c is Node3D and (c as Node3D).visible:
				var d: float = eye.distance_squared_to((c as Node3D).global_position)
				if c == car:
					d = 0.0
				if d < DETAIL_NEAR * DETAIL_NEAR and not found.any(func(f): return f[1] == c):
					found.append([d, c])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var now: Array = []
	var slow := _rough >= _fine.size() - 1          # even the smallest picture is hard on this PC: one car, not three
	for i in mini(1 if slow else DETAIL_CARS, found.size()):
		var c: Node3D = found[i][1]
		now.append(c)
		_set_detail(c, 1.8 if i == 0 and not slow and found[i][0] < 64.0 else 1.0)
	for c in _detailed:
		if is_instance_valid(c) and not now.has(c):
			_set_detail(c, Car.lod)
	_detailed = now


static func _set_detail(c: Node3D, k: float) -> void:
	if is_equal_approx(float(c.get_meta("detail", Car.lod)), k):
		return
	c.set_meta("detail", k)
	for mi in Car._meshes(c):
		(mi as GeometryInstance3D).lod_bias = k


func _process(dt: float) -> void:
	if _boot_building:
		return
	if not _lens_hidden.is_empty(): _restore_people()
	_beat += 1
	_phase = "process"
	call_deferred("_mark_render")
	if get_tree().paused:
		return
	_time += dt
	if _spinning:
		return
	_near_detail(dt)
	if _test_mode and _time > 3.0:
		var now := Time.get_ticks_usec()
		if _last_us > 0:
			var ms := (now - _last_us) / 1000.0
			if ms > 250.0:
				print("SELFTEST STALL ", int(ms), " ms at hero=", hero.global_position.snappedf(0.1), " car=", car != null)
			_spike = maxf(_spike, ms)
			_frames += 1
			_frame_sum += ms
			if _frames % 600 == 0:
				print("SELFTEST frames avg_ms=", snappedf(_frame_sum / _frames, 0.01), " worst_ms=", snappedf(_spike, 0.1))
				_spike = 0.0
		_last_us = now
	if not _entry.is_empty():
		_tick_entry(dt)
	if not _exit.is_empty():
		_tick_exit(dt)
	if car:
		# chase camera: swings in behind the car, the mouse can look around and it drifts back
		# the car as drawn this frame (between two physics ticks), so it does not judder against the camera
		var cxf := car.get_global_transform_interpolated()
		var target_yaw := cxf.basis.get_euler().y
		var v := car.linear_velocity
		if v.length() > 2.0 and v.dot(cxf.basis.z) < -1.0:
			target_yaw += PI
		var free_look := bool(touch.get("looking")) if touch else Input.get_last_mouse_velocity().length() > 5.0
		if not free_look:
			_car_cam_yaw = lerp_angle(_car_cam_yaw, target_yaw, 1.0 - exp(-2.4 * dt))
		# close behind the car (about 5.5 m for a sedan, a little more at speed); the wheel zooms
		var dist := (4.15 + car.length * 0.37 + clampf(v.length() / 30.0, 0.0, 1.0) * 0.8) * car_zoom
		var back := Vector3(sin(_car_cam_yaw), 0, cos(_car_cam_yaw))
		var target := cxf.origin + Vector3(0, 1.15, 0)
		# mouse down lifts the camera to look down on the car, mouse up lowers it
		var want := target - back * dist + Vector3(0, 1.12 + clampf(cam_pitch * 1.6, -0.6, 1.0), 0)
		# the follow below eases in at rate 10/s, which leaves it v/10 behind a moving car: lead by that much so
		# the car stays this close at speed too
		want += Vector3(v.x, 0, v.z) * 0.1 * _cam_k
		# just in: the camera eases round from the walking view instead of jumping behind the car
		_cam_k = minf(_cam_k + dt / 0.9, 1.0)
		if not test_cam:
			cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-lerpf(3.0, 10.0, _cam_k) * dt))
		var look := target + back * 3.45 + Vector3.UP*0.21
		if _cam_k < 1.0:
			var cur := cam.global_position - cam.global_transform.basis.z * 6.0
			look = cur.lerp(look, lerpf(0.15, 1.0, _cam_k * _cam_k))
		if not test_cam:
			cam.look_at(look, Vector3.UP)
		cam.fov = lerpf(cam.fov, (37.0 if photo_lens==2 else (52.0 if photo_lens==1 else 56.0)) + clampf(v.length() / 40.0, 0.0, 1.0) * 7.0, 1.0 - exp(-3.0 * dt))
		if drive_view>0 and not test_cam:
			# Use the interpolated chassis. Let the lens retreat from a wall or
			# overhead structure before approaching the requested framing.
			var forward:=cxf.basis.z.slide(Vector3.UP).normalized()
			var side:=forward.cross(Vector3.UP)
			var aim:=cxf.origin+Vector3.UP*0.75
			var high:=drive_view==1
			var offset:Vector3=(forward*5.35+side*2.37+Vector3.UP*7.0) if high else (forward*6.8+side*0.84+Vector3.UP*0.042)
			var ray:=PhysicsRayQueryParameters3D.create(aim,aim+offset*car_zoom)
			ray.exclude=[car.get_rid(),hero.get_rid()]
			var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
			var reach:float=car_zoom*offset.length()
			if not hit.is_empty():reach=minf(reach,aim.distance_to(hit.position)-0.22)
			if reach>car.length*0.64:
				cam.global_position=aim+offset.normalized()*reach
				cam.look_at(aim,Vector3.UP)
				cam.fov=33.0 if high else 31.0
		if not hero.model.visible:
			hero.model.visible = true
		hud_speed.text = "%d" % int(car.speed_kmh())
		var hp := int(round((1.0 - car.damage) * 100.0))
		hud_car_hp.text = "Mashina holati: %d%%" % hp + ("   ·   Motor %d/3" % engine_level if engine_level > 0 else "")
		hud_car_hp.modulate = Color(1, 1, 1) if hp > 60 else (Color(1.0, 0.8, 0.35) if hp > 30 else Color(1.0, 0.45, 0.4))
		var ait := Time.get_ticks_usec()
		arsenal.tick(dt, false)
		interiors.tick(dt, car.global_position, Vector3.ZERO, Vector3.ZERO)
		_pt("arsenal+interiors", ait)
		hud_ammo.text = ""
		hud_cross.visible = false
		hud_hint.text = "F  Tushish    M  Xarita    N  Tun    B  Bo‘yoq    C  Kamera    R  Radio"
	else:
		arsenal.aim_dir = -Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
		arsenal.aim_from = cam.global_position if not test_cam else hero.global_position + Vector3(0, 1.6, 0) - arsenal.aim_dir * 1.7
		var ait := Time.get_ticks_usec()
		arsenal.tick(dt, not menu.visible and not arsenal.stowed)
		interiors.tick(dt, hero.global_position, arsenal.aim_from, arsenal.aim_dir if arsenal.aiming and arsenal.kind != 0 else Vector3.ZERO)
		_pt("arsenal+interiors", ait)
		hero.aim_lock = arsenal.aiming
		_aim_k = move_toward(_aim_k, 1.0 if arsenal.aiming else 0.0, dt * 5.0)
		var ak := _aim_k * _aim_k * (3.0 - 2.0 * _aim_k)
		cam_pitch = clampf(cam_pitch + arsenal.recoil * dt * 6.0, -1.2, 0.6)
		# getting in or out the hero is placed by hand each frame against the car: follow that, not the physics body's
		# interpolated copy (a tick behind), and let the camera see through the car rather than jump in front of it
		var boarding: Car = null
		if not _entry.is_empty() and _entry.phase != "walk":
			boarding = _entry.car
		elif not _exit.is_empty():
			boarding = _exit.car
		var hp0 := hero.global_position if boarding else hero.get_global_transform_interpolated().origin
		var pivot := hp0 + Vector3(0, lerpf(1.55, 1.62, ak) + (0.0 if boarding else hero.lift), 0)
		var dir := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch))
		var want := pivot + dir * lerpf(2.25 if photo_lens==2 else cam_dist, 1.7, ak) + Basis(Vector3.UP, cam_yaw) * Vector3(lerpf(0.45, 0.62, ak), 0, 0)
		# keep the camera out of walls: a ball swept out from the head finds how far it can go (a thin ray slips past
		# door frames and corners and flickers on their edges, which shook the view indoors). A wall coming between
		# pulls it in at once; the room's own size eases it in, so walking through a door no longer jerks it; it eases
		# back out once there is room again
		var arm := want - pivot
		var full_len := arm.length()
		var n := arm / maxf(full_len, 0.001)
		var soft := minf(full_len, (interiors.keep_camera_in(pivot, want) - pivot).length())
		var ex: Array[RID] = [hero.get_rid()]
		if online and online.my_ride():
			ex.append(online.my_ride().get_rid())
		if boarding != null and is_instance_valid(boarding):
			ex.append(boarding.get_rid())
		var hard := _cam_clear_len(pivot, n, full_len, ex, 0.12)
		# a wider ball sees the wall a moment early, so the camera is already easing in when the strict one would snap
		soft = minf(soft, _cam_clear_len(pivot, n, full_len, ex, 0.4))
		# and when the view is being turned, it looks a little ahead the way it turns, so swinging round into a wall
		# eases in too instead of snapping
		var ahead := n
		if _cam_n_prev.is_normalized() and dt > 0.0001:
			var ta := _cam_n_prev.angle_to(n)
			var ax := _cam_n_prev.cross(n)
			if ta > 0.0002 and ax.length() > 0.00001:
				ahead = n.rotated(ax.normalized(), minf(ta / dt * 0.2, 0.7))
		_cam_n_prev = n
		if ahead.dot(n) < 0.9988:
			soft = minf(soft, _cam_clear_len(pivot, ahead, full_len, ex, 0.3))
		# and while walking, a step or two ahead, up and down stairs too: a pillar, a door jamb or the next flight about to come
		# between is known before it does
		var go := (pivot - _cam_p_prev) / maxf(dt, 0.001)
		_cam_p_prev = pivot
		_cam_go = _cam_go.lerp(go, 1.0 - exp(-12.0 * dt)) if go.length() < 14.0 else Vector3.ZERO
		if _cam_go.length() > 0.5 and boarding == null:
			var sd := _cam_go.normalized()
			var far_ := _cam_clear_len(pivot, sd, _cam_go.length() * 0.30, ex, 0.3)
			for part: float in [0.45, 1.0]:
				if far_ * part > 0.05:
					soft = minf(soft, _cam_clear_len(pivot + sd * far_ * part, ahead, full_len, ex, 0.3))
		_cam_soft = lerpf(_cam_soft, soft, 1.0 - exp(-(18.0 if soft < _cam_soft else 3.0) * dt))
		# Dampen sudden changes of the soft feeler at door jambs. The hard
		# sweep still wins immediately, even on long frames.
		var len_now := minf(maxf(_cam_soft, _cam_len - 20.0 * dt), hard)
		if len_now < _cam_len:
			_cam_len = len_now
		else:
			_cam_len = lerpf(_cam_len, len_now, 1.0 - exp(-4.0 * dt))
		want = pivot + n * _cam_len
		# backed right up against a wall the camera ends up at the head: hide the body then rather than look out
		# through the inside of it
		hero.model.visible = _cam_len > 0.45 or test_cam
		if test_cam:
			want = cam.global_position
		if boarding:
			want = cam.global_position.lerp(want, 1.0 - exp(-10.0 * dt))
		cam.global_position = want
		if test_cam:
			pass
		# look past the hero: what is under the crosshair is what a shot hits
		if not test_cam:
			# A wall can collapse the arm to zero. Keep the shoulder view
			# direction even when the camera and the pivot coincide.
			var focus_point := pivot.lerp(want - dir * 30.0, ak)
			if want.distance_squared_to(focus_point) < 0.0001:
				focus_point = want - n
			cam.look_at(focus_point, Vector3.UP)
		cam.fov = lerpf(cam.fov, lerpf(30.0 if photo_lens==2 else (49.0 if photo_lens==1 else 62.0), 48.0, ak), 1.0 - exp(-8.0 * dt))
		if photo_lens == 2:
			_portrait_clearance()
		hud_speed.text = ""
		hud_ammo.text = arsenal.ammo_text()
		hud_cross.visible = arsenal.kind != 0 and ak > 0.3
		var near := _nearest_car(hero.global_position, 4.5)
		if arrested:
			hud_hint.text = ""
		else:
			hud_hint.text = "F — mashinaga o'tirish" if near or traffic.near_car(hero.global_position, 4.0) else ("O'ng sichqoncha — nishon   ·   Chap — otish   ·   R — o'qlash   ·   1/2/3 — qurol" if arsenal.kind != 0 else "WASD  Yurish    Shift  Yugurish    M  Xarita    N  Yomg‘irli tun    Esc  Menyu")
		if online and online.riding:
			hud_hint.text = "F — tushish"
		elif online and online.lift_near():
			hud_hint.text = "F — doʻst mashinasiga oʻtirish"
	if photo_lens==2:_sync_focus()
	if show_fps:
		hud_fps.text = "%d FPS · %d%% 3D" % [Engine.get_frames_per_second(), roundi(get_viewport().scaling_3d_scale * 100.0)]
	_p_speed.visible = car != null
	_p_ammo.visible = car == null and hud_ammo.text != ""
	# the key hints: shown when they change, then they fade away
	if hud_hint.text != _hint_last:
		_hint_last = hud_hint.text
		_hint_t = 6.0
	_hint_t -= dt
	if hud_hint.text.begins_with("F — mashinaga"):
		_hint_t = maxf(_hint_t, 1.0)
	_p_hint.modulate.a = clampf(_hint_t, 0.0, 1.0)
	# (a list of keys says nothing to somebody without a keyboard; on a phone the buttons themselves are on the screen)
	_p_hint.visible = _hint_t > 0.0 and hud_hint.text != "" and (touch == null or hud_hint.text.count(" — ") == 1)
	hud_stars.text = police.hud_text()
	hud_money.text = "$%d" % money
	if _contact:
		_contact.visible = quality >= 1 and shadows and car == null and not hero.hold and hero.is_on_floor() and hero.model.visible
		if _contact.visible:
			var up := hero.get_floor_normal()
			var facing := Vector3.FORWARD.rotated(Vector3.UP, hero.yaw)
			_contact.basis = Basis.looking_at(facing.slide(up).normalized(), up)
			_contact.position = up * 0.027
	var _t_daynight := Time.get_ticks_usec()
	if hills:
		hills.draw(dt)
	daynight.step(dt)
	_pt("daynight", _t_daynight)
	var _t_weather := Time.get_ticks_usec()
	weather.step(dt)
	_pt("weather", _t_weather)
	if photo_lens==0 and _sharpen:
		var grade:=_sharpen.material as ShaderMaterial
		grade.set_shader_parameter("dusk",daynight.night)
		grade.set_shader_parameter("curve",0.80*(1.0-0.62*daynight.night)*(1.0-daynight.indoors))
		grade.set_shader_parameter("opened",(1.0-daynight.open)*(1.0-daynight.night)*(1.0-daynight.indoors))
		grade.set_shader_parameter("rain",weather.wet)
		grade.set_shader_parameter("moving",smoothstep(12.0,46.0,car.linear_velocity.length()) if car else 0.0)
		grade.set_shader_parameter("soft_lights",quality>=1)
	var _t_sound := Time.get_ticks_usec()
	sound.step(dt)
	if car_probe:
		car_probe.visible = quality >= 1 and mountain == null
		if car_probe.visible:
			car_probe.step(dt, (car.global_position if car else hero.global_position))
	_pt("sound", _t_sound)
	radio.step(dt, car != null)
	voices.step(dt)
	hud_clock.text = daynight.clock_text() if time_mode == 0 else ""
	missions.tick(dt)
	var mt := missions.hud_text()
	_p_mission.visible = mt != ""
	if mt != "":
		var nl := mt.find("\n")
		_mission_title.text = mt.substr(0, nl) if nl >= 0 else mt
		hud_mission.text = mt.substr(nl + 1) if nl >= 0 else ""
	if _msg_t > 0.0:
		_msg_t -= dt
		_p_msg.modulate.a = clampf(_msg_t, 0.0, 1.0)
	_p_msg.visible = _msg_t > 0.0 and hud_msg.text != ""
	hud_stars.visible = police.stars_visible()
	hud_health.value = police.health
	(hud_health.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(0.36, 0.84, 0.45) if police.health > 35.0 else Color(0.92, 0.3, 0.25)
	hud_hurt.color.a = police.hurt_flash() * 0.35 + (0.18 if police.health < 25.0 else 0.0)
	if _big_t > 0.0:
		_big_t -= dt
		if _big_t <= 0.0:
			hud_big.text = ""
	var _t_governor := Time.get_ticks_usec()
	_governor(dt)
	_pt("governor", _t_governor)


func show_msg(t: String, secs := 5.0) -> void:
	hud_msg.text = t
	_p_msg.modulate.a = 1.0
	_msg_t = secs


## tests: stand at a local point of an enterable building, looking into it (along its -Z)
## a close look at one of the bank's alarm beacons, on or off, from an offset (in the bank's own axes)

## v61: stand on the pavement by the bus stop nearest the start and look along the shopfronts behind it
func _view_shopfront(side: float, out: float, ahead: float) -> void:
	var best: Transform3D = city.bus_stops[0]
	for b in city.bus_stops:
		if (b as Transform3D).origin.length() < best.origin.length():
			best = b
	var p: Vector3 = best.origin + best.basis.x * side + best.basis.z * out
	var to: Vector3 = best.origin + best.basis.x * ahead - best.basis.z * 5.0 - p
	_view_at(p, atan2(-to.x, -to.z), 0.08)

func _view_beacon(i: int, on: bool, off: Vector3) -> void:
	for pl in interiors.places:
		if pl.has("heist"):
			var h: Dictionary = pl.heist
			h.alarm_t = 100.0 if on else 0.0
			var root: Node3D = pl.root
			var b: Node3D = (h.beacons[i] as Dictionary).node
			_view_place("bank", Vector3(0, 0.2, 2.0), 0.0)
			test_cam = true
			var at := b.global_position + Vector3(0, 0.1, 0)
			cam.global_position = at + root.global_transform.basis * off
			cam.look_at(at, Vector3.UP)
			return


## a test picture in the bank: at is relative to the first wall beacon, off is where the camera stands from it
func _view_bank(at_rel: Vector3, off: Vector3) -> void:
	for pl in interiors.places:
		if pl.has("heist"):
			var root: Node3D = pl.root
			var b: Node3D = (pl.heist.beacons[0] as Dictionary).node
			_view_place("bank", Vector3(0, 0.2, 2.0), 0.0)
			test_cam = true
			var at := root.to_global(root.to_local(b.global_position) + at_rel)
			cam.global_position = at + root.global_transform.basis * off
			cam.look_at(at, Vector3.UP)
			return


## a test picture inside a place: at in the place's own frame, off from it in the same frame
func _view_in(kind: String, at_local: Vector3, off: Vector3) -> void:
	for pl in interiors.places:
		if pl.kind == kind:
			var root: Node3D = pl.root
			_view_place(kind, Vector3(at_local.x - 2.5, 0.2, at_local.z - 2.0), 0.0)
			test_cam = true
			var at := root.to_global(at_local)
			cam.global_position = root.to_global(at_local + off)
			cam.look_at(at, Vector3.UP)
			return


func _view_place(kind: String, local: Vector3, pitch: float) -> void:
	for pl in interiors.places:
		if pl.kind == kind:
			var root: Node3D = pl.root
			hero.global_position = root.to_global(local)
			hero.reset_physics_interpolation()
			var f := -root.global_transform.basis.z
			cam_yaw = atan2(-f.x, -f.z)
			cam_pitch = pitch
			return


## a picture of the hero sitting on the flat's seat nearest a local point
func _shot_sit(local: Vector3, cam_dir: Vector3, pitch: float) -> void:
	interiors.stand_up()
	interiors.sitting = {}
	hero.hold = false
	for pl in interiors.places:
		if pl.kind == "home":
			var root: Node3D = pl.root
			var best := {}
			var bd := 9.0
			for st in interiors.seats:
				if st.root == root and (st.hip as Vector3).distance_to(local) < bd:
					bd = (st.hip as Vector3).distance_to(local)
					best = st
			_view_home(local + Vector3(0, 0.2, 0), cam_dir, pitch)
			if not best.is_empty():
				interiors.sit_on(best, true, -1.0)


## a picture inside the flat: the hero at a local point, the camera behind them along a local direction
func _view_home(local: Vector3, cam_dir: Vector3, pitch: float) -> void:
	for pl in interiors.places:
		if pl.kind == "home":
			var root: Node3D = pl.root
			hero.global_position = root.to_global(local)
			hero.reset_physics_interpolation()
			var d := root.global_transform.basis * cam_dir.normalized()
			cam_yaw = atan2(d.x, d.z)
			cam_pitch = pitch
			return


## busted or wasted: a moment on the big caption, then back on the street by the spawn point with no stars
func _respawn(caption: String) -> void:
	if _big_t > 0.0:
		return
	hud_big.text = caption
	_big_t = 3.5
	if _test_mode:
		print("SELFTEST respawn: ", caption)
	await get_tree().create_timer(2.2).timeout
	_cancel_entry()
	_exit = {}
	if car:
		_toggle_car()
		if car:
			car = null
			_stand_up()
			hero.process_mode = Node.PROCESS_MODE_PAUSABLE
			hero.visible = true
	police.reset()
	interiors.drop_bag()
	missions.on_respawn()
	_kills = 0
	hero.global_position = city.spawn_point
	hero.reset_physics_interpolation()
	hero.velocity = Vector3.ZERO
	arsenal.select(0)
	if caption.begins_with("QO'LGA"):
		# the police keep the guns' ammunition
		arsenal.spare = [0, 17, 30]


# ---------------------------------------------------------------- HUD and menu
func _hud() -> void:
	# sharpening over the 3D picture, under the HUD
	var sl := CanvasLayer.new()
	sl.layer = -1
	add_child(sl)
	_sharpen = ColorRect.new()
	_sharpen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sharpen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sharpen.gdshader")
	_sharpen.material = sm
	sl.add_child(_sharpen)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_layer = layer
	# red flash when hurt: under everything else
	hud_hurt = ColorRect.new()
	hud_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_hurt.color = Color(0.7, 0.0, 0.0, 0.0)
	hud_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud_hurt)

	# top centre: the compass strip
	var compass := Compass.new()
	compass.setup(self)
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.offset_left = -Compass.W * 0.5
	compass.offset_right = Compass.W * 0.5
	compass.offset_top = 12
	compass.offset_bottom = 12 + Compass.H
	layer.add_child(compass)
	# bottom left: the round map, the health bar under it
	minimap = Minimap.new()
	minimap.setup(self)
	minimap.scale=Vector2(0.76,0.76)
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.position = Vector2(22, -51 - Minimap.R * 1.52)
	layer.add_child(minimap)
	if Phone.on():
		var mk := Hud.label(13, Hud.MUTED, 4)
		mk.text = "XARITA"
		mk.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		mk.position = Vector2(24 + Minimap.R * 1.52 + 4, -72)
		layer.add_child(mk)
	else:
		# v165: the keys as keys, large enough to be seen on a laptop
		for k: Array in [["M", "Xarita", -108], ["Tab", "Sichqoncha", -78]]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 7)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			line.position = Vector2(22 + Minimap.R * 1.52 + 6, k[2])
			var cap := PanelContainer.new()
			var face := Hud.panel_box(6, 7)
			face.bg_color = Hud.ACCENT
			face.content_margin_top = 0
			face.content_margin_bottom = 0
			cap.add_theme_stylebox_override("panel", face)
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var kt := Hud.label(15, Color(0.08, 0.08, 0.1))
			kt.text = k[0]
			cap.add_child(kt)
			line.add_child(cap)
			var what := Hud.label(15, Hud.TEXT, 5)
			what.text = k[1]
			line.add_child(what)
			layer.add_child(line)
	guide = Guide.new()
	add_child(guide)
	guide.setup(self, layer)
	citymap = CityMap.new()
	add_child(citymap)
	citymap.setup(self)
	var hp := Hud.panel(8, 8)
	hp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hp.position = Vector2(24, -46)
	hp.size = Vector2(Minimap.R * 2.0, 22)
	hp.custom_minimum_size = Vector2(Minimap.R * 2.0, 22)
	layer.add_child(hp)
	hud_health = Hud.bar(Color(0.36, 0.84, 0.45), 8)
	hud_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp.add_child(hud_health)

	# top right: wanted stars, money, the clock
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.position = Vector2(-284, 18)
	tr.size = Vector2(260, 0)
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr.add_theme_constant_override("separation", 6)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tr)
	hud_stars = Hud.label(30, Hud.ACCENT, 6)
	hud_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(hud_stars)
	var mp := Hud.panel(12, 14)
	mp.size_flags_horizontal = Control.SIZE_SHRINK_END
	tr.add_child(mp)
	var mrow := VBoxContainer.new()
	mrow.add_theme_constant_override("separation", 0)
	mp.add_child(mrow)
	hud_money = Hud.label(28, Color(0.55, 0.93, 0.6))
	hud_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mrow.add_child(hud_money)
	hud_clock = Hud.label(16, Hud.MUTED)
	hud_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mrow.add_child(hud_clock)

	# top left: the job, in a panel that is only there while there is a job
	_p_mission = Hud.panel(12, 16)
	_p_mission.position = Vector2(24, 20)
	_p_mission.custom_minimum_size = Vector2(300, 0)
	layer.add_child(_p_mission)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 2)
	_p_mission.add_child(mv)
	var stripe := ColorRect.new()
	stripe.color = Hud.ACCENT
	stripe.custom_minimum_size = Vector2(36, 3)
	stripe.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(stripe)
	_mission_title = Hud.label(19, Hud.ACCENT)
	mv.add_child(_mission_title)
	hud_mission = Hud.label(17, Hud.TEXT)
	hud_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_mission.custom_minimum_size = Vector2(300, 0)
	mv.add_child(hud_mission)

	# top centre: short messages
	_p_msg = Hud.panel(20, 22)
	_p_msg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_p_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_p_msg.position = Vector2(0, 86)
	layer.add_child(_p_msg)
	hud_msg = Hud.label(24, Hud.TEXT)
	hud_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p_msg.add_child(hud_msg)

	# bottom centre: the keys you can press now. It fades after a few seconds and comes back when it changes.
	_p_hint = Hud.panel(16, 16)
	_p_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_p_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_p_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_p_hint.position = Vector2(0, -24)
	layer.add_child(_p_hint)
	hud_hint = Hud.label(16, Hud.MUTED)
	hud_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_p_hint.add_child(hud_hint)

	# bottom right: speed in the car, the gun and its rounds on foot
	_p_speed = Hud.panel(14, 18)
	_p_speed.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_p_speed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_p_speed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_p_speed.position = Vector2(-24, -24)
	layer.add_child(_p_speed)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	srow.alignment = BoxContainer.ALIGNMENT_END
	var scol := VBoxContainer.new()
	scol.add_theme_constant_override("separation", 2)
	_p_speed.add_child(scol)
	scol.add_child(srow)
	hud_car_hp = Hud.label(15, Hud.MUTED)
	hud_car_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	scol.add_child(hud_car_hp)
	hud_speed = Hud.label(46, Hud.TEXT)
	hud_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	srow.add_child(hud_speed)
	var unit := Hud.label(16, Hud.MUTED)
	unit.text = "km/soat"
	unit.size_flags_vertical = Control.SIZE_SHRINK_END
	srow.add_child(unit)
	_p_ammo = Hud.panel(14, 18)
	_p_ammo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_p_ammo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_p_ammo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_p_ammo.position = Vector2(-24, -24)
	layer.add_child(_p_ammo)
	hud_ammo = Hud.label(24, Hud.TEXT)
	hud_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_p_ammo.add_child(hud_ammo)

	# crosshair: a small ring with a dot, readable on any background
	hud_cross = Control.new()
	hud_cross.set_anchors_preset(Control.PRESET_CENTER)
	hud_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_cross.draw.connect(func():
		hud_cross.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color(0, 0, 0, 0.55), 3.5, true)
		hud_cross.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 32, Color(1, 1, 1, 0.92), 1.6, true)
		hud_cross.draw_circle(Vector2.ZERO, 2.4, Color(0, 0, 0, 0.6))
		hud_cross.draw_circle(Vector2.ZERO, 1.5, Color(1, 1, 1)))
	hud_cross.visible = false
	layer.add_child(hud_cross)

	hud_big = Label.new()
	hud_big.add_theme_font_size_override("font_size", 72)
	hud_big.add_theme_color_override("font_color", Color(0.95, 0.25, 0.2))
	hud_big.add_theme_color_override("font_outline_color", Color.BLACK)
	hud_big.add_theme_constant_override("outline_size", 14)
	hud_big.set_anchors_preset(Control.PRESET_CENTER)
	hud_big.position = Vector2(-500, -60)
	hud_big.size = Vector2(1000, 100)
	hud_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(hud_big)
	# frame rate: off unless F3 turns it on
	hud_fps = Hud.label(13, Hud.MUTED, 3)
	hud_fps.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_fps.position = Vector2(-176, 2)
	hud_fps.visible = show_fps
	layer.add_child(hud_fps)
	menu = PanelContainer.new()
	menu.set_anchors_preset(Control.PRESET_CENTER)
	menu.custom_minimum_size = Vector2(420, 0)
	menu.position = Vector2(-210, -200)
	menu.theme = Hud.theme()
	menu.visible = false
	layer.add_child(menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	menu.add_child(box)
	var title := Label.new()
	title.text = "QIROL SHAHAR"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Hud.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var resume := Button.new()
	resume.text = "Davom etish"
	resume.pressed.connect(func(): _show_menu(false))
	box.add_child(resume)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 10)
	box.add_child(pair)
	var big_map := Button.new()
	big_map.text = "Xarita  (M)"
	big_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_map.pressed.connect(func(): citymap.open())
	pair.add_child(big_map)
	var mates := Button.new()
	mates.text = "Onlayn oʻyinchilar"
	mates.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mates.pressed.connect(func():
		_show_menu(false)
		online.show_panel(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	pair.add_child(mates)
	# v125: the test ground, as a picture one cannot miss
	var places := HBoxContainer.new()
	places.add_theme_constant_override("separation", 10)
	box.add_child(places)
	_lab_card = _place_card(places, "res://ui/avtopoligon_loading.png")
	_lab_card.pressed.connect(func():
		_show_menu(false)
		_open_lab_gate())
	var ql := Label.new()
	ql.name = "QL"
	box.add_child(ql)
	var row := HBoxContainer.new()
	row.name = "Q"
	box.add_child(row)
	for i in QUALITY_NAMES.size():
		var b := Button.new()
		b.text = QUALITY_NAMES[i]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			# Choosing a preset explicitly locks it for this session and future launches.
			# Enable automatic adjustment below if you prefer the FPS governor.
			quality = i
			preferred_quality = i
			adaptive_graphics = false
			_reset_picture_governor()
			_apply_quality())
		row.add_child(b)
	var auto_graphics := CheckButton.new()
	auto_graphics.name = "AG"
	auto_graphics.text = "Avtomatik grafika moslashuvi"
	auto_graphics.toggled.connect(func(on: bool):
		adaptive_graphics = on
		quality = preferred_quality
		_reset_picture_governor()
		_apply_quality())
	box.add_child(auto_graphics)
	var sh := CheckButton.new()
	sh.name = "SH"
	sh.text = "Soyalar"
	sh.toggled.connect(func(on): shadows = on; _shadows_user = true; _apply_quality())
	box.add_child(sh)
	var tl := Label.new()
	tl.text = "Vaqt"
	box.add_child(tl)
	var trow := HBoxContainer.new()
	trow.name = "T"
	box.add_child(trow)
	for i in DayNight.MODE_NAMES.size():
		var tb := Button.new()
		tb.text = DayNight.MODE_NAMES[i]
		tb.toggle_mode = true
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func():
			_return_sky=Vector2i(-1,-1)
			time_mode = i
			daynight.set_mode(i)
			_save_settings()
			_refresh_menu())
		trow.add_child(tb)
	var wl := Label.new()
	wl.text = "Ob-havo"
	box.add_child(wl)
	var wrow := HBoxContainer.new()
	wrow.name = "W"
	box.add_child(wrow)
	for i in Weather.NAMES.size():
		var wb := Button.new()
		wb.text = Weather.NAMES[i]
		wb.toggle_mode = true
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.pressed.connect(func():
			_return_sky=Vector2i(-1,-1)
			weather_mode = i
			weather.set_mode(i)
			_save_settings()
			_refresh_menu())
		wrow.add_child(wb)
	var ml := Label.new()
	ml.name = "ML"
	box.add_child(ml)
	var ms := HSlider.new()
	ms.name = "MS"
	ms.min_value = 0.3
	ms.max_value = 2.5
	ms.step = 0.1
	ms.value = mouse_sens
	ms.custom_minimum_size = Vector2(0, 24)
	ms.value_changed.connect(func(v: float):
		mouse_sens = v
		_save_settings()
		_refresh_menu())
	box.add_child(ms)
	var mi := CheckButton.new()
	mi.name = "MI"
	mi.text = "Sichqoncha teskari (yuqoriga = pastga qarash)"
	mi.button_pressed = mouse_invert
	mi.toggled.connect(func(on: bool):
		mouse_invert = on
		_save_settings())
	box.add_child(mi)
	var rl := Label.new()
	var dx := RenderingServer.get_current_rendering_driver_name() == "opengl3_angle"
	rl.name = "RL"
	rl.set_meta("name", "Render: " + ("Yengil" + (" (DirectX)" if dx else " (OpenGL)") if _light() else "To'liq (videokarta)"))
	rl.text = rl.get_meta("name")
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(rl)
	var rb := Button.new()
	rb.visible = not _light() or (_has_graphics_card() and not _is_intel_igpu())
	rb.text = "To'liq renderga o'tish (videokarta kerak)" if _light() else "Yengil renderga o'tish (videokartasiz)"
	rb.pressed.connect(func():
		var m := "forward_plus" if _light() else "gl_compatibility"
		var d := _default_driver(m)
		_save_renderer(m, d)
		_restart_with(m, d))
	box.add_child(rb)
	if _light() and OS.get_name() == "Windows":
		# the same light renderer through the other driver: a fix to try when the game stalls or freezes
		var db := Button.new()
		db.text = "OpenGL orqali ishlatish" if dx else "DirectX orqali ishlatish (qotsa sinab ko'ring)"
		db.pressed.connect(func():
			var d := "opengl3" if dx else "opengl3_angle"
			_save_renderer("gl_compatibility", d)
			_restart_with("gl_compatibility", d))
		box.add_child(db)
	var fs := Button.new()
	fs.text = "To'liq ekran (F11)"
	fs.pressed.connect(func():
		var f := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if f else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_save_settings())
	box.add_child(fs)
	var cr := Label.new()   # CC-BY 4.0 asks for this credit
	cr.text = "Motor ovozlari: CryHam, Stunt Rally 3 (engine-sim), CC-BY 4.0\n" \
		+ "Xarita: © OpenStreetMap mualliflari, ODbL\n" \
		+ "Relyef: OpenGeoHub GEDTM30, CC-BY 4.0; Copernicus DEM. Binolar: Overture Maps, Microsoft, ODbL\n" \
		+ "Amir Temur haykali: Global Digital Heritage va GDH-Afrika, CC-BY-NC 4.0"
	cr.add_theme_font_size_override("font_size", 12)
	cr.modulate = Color(1, 1, 1, 0.6)
	cr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(cr)
	var quit := Button.new()
	quit.text = "Chiqish"
	quit.pressed.connect(func():
		_save_progress()
		get_tree().quit())
	box.add_child(quit)
	_refresh_menu()


## a picture with a name on it, to be pressed
func _place_card(into: Control, picture: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(230, 118)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	into.add_child(b)
	var face := TextureRect.new()
	face.texture = load(picture)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.02, 0.03, 0.05, 0.0), Color(0.02, 0.03, 0.05, 0.86)])
	var shade := GradientTexture2D.new()
	shade.gradient = fade
	shade.fill_from = Vector2(0, 0.25)
	shade.fill_to = Vector2(0, 0.8)
	var dark := TextureRect.new()
	dark.texture = shade
	dark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.alignment = BoxContainer.ALIGNMENT_END
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	for row in [["title", 20, Color("ffd98a")], ["line", 13, Color(0.92, 0.94, 0.96)]]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", row[1])
		l.add_theme_color_override("font_color", row[2])
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(l)
		b.set_meta(row[0], l)
	b.mouse_entered.connect(func(): face.modulate = Color(1.25, 1.25, 1.25))
	b.mouse_exited.connect(func(): face.modulate = Color.WHITE)
	return b


func _refresh_menu() -> void:
	if _lab_card:
		(_lab_card.get_meta("title") as Label).text = "AVTOPOLIGON"
		(_lab_card.get_meta("line") as Label).text = "Krash test  ·  xaritada T"
	var row := menu.find_child("Q", true, false)
	if row:
		for i in row.get_child_count():
			(row.get_child(i) as Button).button_pressed = i == quality
	var ql := menu.find_child("QL", true, false) as Label
	if ql:
		ql.text = "Grafika: " + QUALITY_NAMES[quality] + (" · avtomatik" if adaptive_graphics else " · belgilangan")
	var ag := menu.find_child("AG", true, false) as CheckButton
	if ag:
		ag.set_pressed_no_signal(adaptive_graphics)
	var sh := menu.find_child("SH", true, false) as CheckButton
	if sh:
		sh.set_pressed_no_signal(shadows)
	var trow := menu.find_child("T", true, false)
	if trow:
		for i in trow.get_child_count():
			(trow.get_child(i) as Button).button_pressed = i == time_mode
	var ml := menu.find_child("ML", true, false) as Label
	if ml:
		ml.text = "Sichqoncha sezgirligi: %d%%" % int(round(mouse_sens * 100.0))
	var wrow := menu.find_child("W", true, false)
	if wrow:
		for i in wrow.get_child_count():
			(wrow.get_child(i) as Button).button_pressed = i == weather_mode
	_picture_line()
	if menu.visible: _fit_menu()


func _viewport_resized() -> void:
	# Retarget only the full-renderer supersample. Avoid a shader rebuild
	# or settings rewrite on every intermediate size while dragging a window.
	if quality == 4 and not _light():
		var vp := get_viewport()
		var scale := GraphicsPace.ultra_scale(float(DisplayServer.window_get_size().y))
		if not is_equal_approx(vp.scaling_3d_scale, scale):
			vp.scaling_3d_scale = scale
	if is_instance_valid(menu) and menu.visible:
		_picture_line()
		_fit_menu()


## what this PC draws, in one line of the menu: a photograph of it says why the picture looks as it does
func _picture_line() -> void:
	var rl := menu.find_child("RL", true, false) as Label
	if rl == null:
		return
	var vp := get_viewport()
	var px := vp.get_visible_rect().size * vp.scaling_3d_scale
	if vp is Window:
		px = Vector2((vp as Window).size) * vp.scaling_3d_scale
	rl.text = "%s\nRasm: %d×%d (%d%%, %dx)  ·  %d kadr/s\n%s" % [rl.get_meta("name"), roundi(px.x), roundi(px.y),
			roundi(vp.scaling_3d_scale * 100.0), 1 << int(vp.msaa_3d), roundi(Engine.get_frames_per_second()), RenderingServer.get_video_adapter_name()]
	if quality == 4 and (px.x < 3840.0 or px.y < 2160.0):
		rl.text += "\nUHD 4K uchun 3840×2160 render kerak."


## the whole menu on the screen: on a laptop's low screen its last buttons were below the edge, there it is drawn smaller
func _fit_menu() -> void:
	var screen := get_viewport().get_visible_rect().size
	var need := menu.get_combined_minimum_size()
	menu.size = need
	var k := minf(1.0, (screen.y - 12.0) / maxf(need.y, 1.0))
	menu.scale = Vector2(k, k)
	menu.position = ((screen - need * k) * 0.5).round()


func _show_menu(on: bool) -> void:
	if online and online.panel.visible:
		online.panel.visible = false
	if on and photo_lens!=0:_set_lens(0)
	if on:
		_refresh_menu()
	menu.visible = on
	mouse_out = false
	if on:
		_fit_menu()
		get_tree().process_frame.connect(_fit_menu, CONNECT_ONE_SHOT)      # once more when its lines are laid out
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on or Phone.on() else Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- automated check (godot -- --selftest)
## The lift game: up to its doors on foot, in, a run of it, out again into the same street.
func _bebip_test() -> void:
	while _warming or is_instance_valid(_boot_cover):
		await get_tree().process_frame
	var g: Node3D = bebip
	hero.global_position = g.to_global(Vector3(g.DOOR, 0.3, 9.0))
	hero.velocity = Vector3.ZERO
	for i in 90:
		await get_tree().physics_frame
	var far_shut: bool = g.open < 0.01
	hero.global_position = g.to_global(Vector3(g.DOOR, 0.3, 3.4))
	for i in 90:
		await get_tree().physics_frame
	var opened: bool = g.open > 0.99
	# on his own feet through the doorway
	cam_yaw = atan2(g.global_basis.z.x, g.global_basis.z.z)
	cam_pitch = 0.0
	Input.action_press("move_fwd")
	var t := 0
	while not is_instance_valid(_lab) and t < 600:
		t += 1
		await get_tree().process_frame
	Input.action_release("move_fwd")
	for i in 60:
		await get_tree().process_frame
	var inside: bool = is_instance_valid(_lab) and is_instance_valid(g.game) and not visible and get_tree().paused and not _lab_transition_busy
	var ran := ""
	if inside:
		g.game.start_run()
		for i in 240:
			await get_tree().process_frame
		ran = "%s floor %d" % [g.game.state, g.game.floor_number]
		g.game.request_exit()
	t = 0
	while (is_instance_valid(_lab) or get_tree().paused or _lab_transition_busy) and t < 600:
		t += 1
		await get_tree().process_frame
	for i in 120:
		await get_tree().process_frame
	var p: Vector3 = g.to_local(hero.global_position)
	var back: bool = visible and hud_layer.visible and not get_tree().paused and not is_instance_valid(_lab) and not get_viewport().disable_3d
	print("BEBIPTEST ok=", far_shut and opened and inside and back and p.z > 1.5 and absf(p.y) < 0.4 and get_viewport().get_camera_3d() != null, " shut=", far_shut, " opened=", opened, " inside=", inside, " ran=", ran, " back=", back, " at=", p)
	get_tree().quit()


## The driven crash range as shipped: the solver's library loads, a car meets the wall at 100 km/h and its nose gives way.
func _live_range_test() -> void:
	if not LiveSolver.available():
		print("LIVETEST ok=false why=", LiveSolver.why)
		return
	var lab: CanvasLayer = (load(LAB_DRIVEN) as Script).new()
	lab.set("shot_mode", true)
	add_child(lab)
	lab.set("selected", 1)
	lab.set("car", 0)
	lab.set("speed", 110)  # not the speed that was set last: it decides how hard the car pulls on its way to the wall
	lab.call("_setup")
	var place: Node3D = lab.get("place")
	var session: RefCounted = lab.get("session")
	place.call("start_near", 14.0, 100.0 / 3.6)
	session.call("restart")
	session.set("gas", 1.0)
	var from := Time.get_ticks_msec()
	for i in 60:
		var shown: Dictionary = session.call("advance", 1.0 / 60.0)
		if not shown.is_empty():
			lab.call("_draw_frame", shown)
	var nose: float = place.get("cars")[0].depth[0]
	var state: PackedFloat32Array = session.call("main")
	print("LIVETEST ok=", int(session.get("hits")) > 0 and nose > 0.6 and nose < 1.8, " nose_m=", snappedf(nose, 0.01), " peak_g=", roundi(state[16]),
		" wheels_on=", [state[47], state[65], state[83], state[101]], " ms_per_second=", Time.get_ticks_msec() - from)
	lab.call("_quit")
	lab.queue_free()


func _selftest() -> void:
	var tree := get_tree()
	if OS.get_cmdline_user_args().has("--soak"):
		# wander the streets on foot for a long time, turning now and then, to catch hangs
		for i in 30:
			await tree.physics_frame
		Input.action_press("move_fwd")
		Input.action_press("sprint")
		for k in 60 * 300:
			if k % 240 == 0:
				cam_yaw += randf_range(-1.6, 1.6)
			if k % 1800 == 0:
				print("SELFTEST soak t=", k / 60, "s hero=", hero.global_position.snappedf(0.1), " peds=", traffic.peds.size(), " cars=", traffic.cars.size(), " pool=", traffic._car_pool.size(), " pedpool=", traffic._ped_pool.size())
			await tree.physics_frame
		print("SELFTEST soak done")
		tree.quit()
		return
	if not renderer_test():
		tree.quit(3)      # never ship a build that would start the full renderer on built-in graphics
		return
	_live_range_test()
	for i in 30:
		await tree.physics_frame
	var p0 := hero.global_position
	print("SELFTEST start hero=", p0, " cars=", cars.size(), " mocap=", Mocap.ready, " skel=", hero.skel != null,
		" lots=", city.get_child_count(), " parking=", city.parking_spots.size())
	Input.action_press("move_fwd")
	for i in 120:
		await tree.physics_frame
	Input.action_release("move_fwd")
	var p1 := hero.global_position
	print("SELFTEST friends library ", OnlineLink.possible())
	print("SELFTEST walked ", snappedf(p0.distance_to(p1), 0.01), " m on floor=", hero.is_on_floor(), " y=", snappedf(p1.y, 0.01),
		" mm_frame=", hero.mm.i if hero.mm else -1.0, " loco=", hero.loco != null)
	# city life: cars move, stop at lights, people walk and cross
	var snap := {}
	for t in traffic.cars:
		snap[t] = t.global_position
	var states := {}
	for k in (4800 if OS.get_cmdline_user_args().has("--long") else 600):
		await tree.physics_frame
		for pd in traffic.peds:
			states[pd.state] = int(states.get(pd.state, 0)) + 1
		if k % 300 == 299 and OS.get_cmdline_user_args().has("--long"):
			var vs := 0.0
			var st := 0
			for t in traffic.cars:
				vs += t.speed
				if t.stuck > 4.0:
					st += 1
			print("SELFTEST t=", k / 60, "s avg_speed=", snappedf(vs / maxf(traffic.cars.size(), 1), 0.1), " stuck>4s=", st, " lights=", _lights_seen())
	var moved := 0
	var dist := 0.0
	for t in traffic.cars:
		if snap.has(t):
			var d: float = (snap[t] as Vector3).distance_to(t.global_position)
			dist += d
			if d > 5.0:
				moved += 1
	var stopped := 0
	for t in traffic.cars:
		if t.speed < 0.3:
			stopped += 1
	print("SELFTEST traffic cars=", traffic.cars.size(), " moved=", moved, "/", snap.size(), " avg_m=", snappedf(dist / maxf(snap.size(), 1), 0.1),
		" stopped_now=", stopped, " lights=", _lights_seen(),
		" peds=", traffic.peds.size(), " ped_states=", states)
	var tc: TrafficCar = traffic.cars[0] if traffic.cars.size() > 0 else null
	if tc:
		hero.global_position = tc.global_position + tc.global_transform.basis.x * (tc.half_width + 1.0)
		hero.reset_physics_interpolation()
		await tree.physics_frame
		_toggle_car()
		print("SELFTEST jacked traffic car=", car != null, " model=", car.model_id if car else "", " cars=", cars.size())
		# sit still: the driver gets up, runs back and pulls the player out
		var jd: JackedDriver = drivers[-1] if not drivers.is_empty() else null
		var took := false
		for k in 600:
			await tree.physics_frame
			if car == null:
				took = true
				break
		var moods := ""
		for k in 120:
			await tree.physics_frame
		if jd and is_instance_valid(jd):
			moods = jd.mood
		print("SELFTEST driver took the car back=", took, " driver=", moods, " hero visible=", hero.visible,
			" car moved=", snappedf(jd.car.global_position.distance_to(hero.global_position), 0.1) if jd and is_instance_valid(jd) and is_instance_valid(jd.car) else -1.0)
		if car:
			_toggle_car()
		for d in drivers:
			if is_instance_valid(d.car):
				d.car.driver = null
				remove_car(d.car)
			d.queue_free()
		drivers.clear()
		await tree.physics_frame
	var c := _nearest_car(hero.global_position, 999.0)
	# walk up to the door from a few metres away, open it, climb in
	var outward := c.door_point() - c.global_position
	outward.y = 0.0
	hero.global_position = c.door_point() + outward.normalized() * 2.5 + Vector3(0, 0.2, 0)
	hero.reset_physics_interpolation()
	await tree.physics_frame
	_begin_entry()
	var ef := 0
	var phases := {}
	while car == null and ef < 420:
		await tree.physics_frame
		ef += 1
		if not _entry.is_empty():
			phases[_entry.phase] = true
	print("SELFTEST walked in, in car=", car != null, " frames=", ef, " phases=", phases.keys(), " hero hidden=", not hero.visible)
	if car == null:
		_cancel_entry()
		hero.global_position = c.door_point()
		hero.reset_physics_interpolation()
		await tree.physics_frame
		_toggle_car()
	print("SELFTEST in car=", car != null, " model=", car.model_id if car else "")
	var c0 := car.global_position
	var fwd := car.global_transform.basis.z
	Input.action_press("move_fwd")
	for i in 240:
		await tree.physics_frame
	var c1 := car.global_position
	print("SELFTEST drove from ", c0.snappedf(0.1), " to ", c1.snappedf(0.1), " touching=", car.get_colliding_bodies().map(func(b): return "%s/%s %s" % [b.get_parent().name, b.name, (b as Node3D).get_class()]))
	print("SELFTEST drove ", snappedf(c0.distance_to(c1), 0.1), " m, along fwd=", snappedf((c1 - c0).dot(fwd), 0.1),
		" speed=", int(car.speed_kmh()), " km/h, up=", snappedf(car.global_transform.basis.y.y, 0.01), " y=", snappedf(c1.y, 0.01))
	Input.action_press("move_left")
	var min_up := 1.0
	for i in 150:
		await tree.physics_frame
		min_up = minf(min_up, car.global_transform.basis.y.y)
	Input.action_release("move_left")
	print("SELFTEST hard turn min_up=", snappedf(min_up, 0.01), " (1 = level, <0.5 = rolling over)")
	Input.action_release("move_fwd")
	print("SELFTEST turned yaw ", snappedf(rad_to_deg(car.rotation.y), 1.0), " speed=", int(car.speed_kmh()), " up=", snappedf(car.global_transform.basis.y.y, 0.01))
	Input.action_press("move_back")
	for i in 240:
		await tree.physics_frame
		if car.linear_velocity.length() < 0.8:
			break
	Input.action_release("move_back")
	print("SELFTEST braked speed=", int(car.speed_kmh()))
	# a crash at 15 m/s: the car stops dead in one step
	car.linear_velocity = car.global_transform.basis.z * 15.0
	await tree.physics_frame
	car.linear_velocity = Vector3.ZERO
	await tree.physics_frame
	await tree.process_frame
	sound.body_hit(car.global_position)
	print("SELFTEST sound ", sound.stats, " engine layers playing=", sound._on.filter(func(p): return p.playing).size())
	var oc := car
	_begin_exit()
	for i in 240:
		await tree.physics_frame
		if _exit.is_empty():
			break
	if car:
		_toggle_car()
	print("SELFTEST out of car=", car == null, " hero visible=", hero.visible, " exit done=", _exit.is_empty(),
		" hold=", hero.hold, " from door=", snappedf(hero.global_position.distance_to(oc.door_point()), 0.01))
	# guns and police: shoot the nearest person, see the stars come and a police car close in
	var target: Ped = null
	for pd in traffic.peds:
		if target == null or pd.position.distance_to(hero.global_position) < target.position.distance_to(hero.global_position):
			target = pd
	if target:
		hero.global_position = target.spot(target.p - target.dir * 9.0) + Vector3(0, 0.1, 0)
		hero.reset_physics_interpolation()
		arsenal.select(1)
		arsenal.force_aim = true
		for i in 30:
			var to := target.position + Vector3(0, 1.1, 0) - arsenal.aim_from
			cam_yaw = atan2(-to.x, -to.z)
			cam_pitch = -asin(clampf(to.normalized().y, -1, 1))
			await tree.physics_frame
		arsenal.force_fire = true
		for i in 20:
			await tree.physics_frame
		arsenal.force_fire = false
		print("SELFTEST target dist=", target.position.distance_to(hero.global_position), " aim_from=", arsenal.aim_from, " aim=", arsenal.aim_dir, " to=", (target.position + Vector3(0, 1.1, 0) - arsenal.aim_from).normalized())
		print("SELFTEST shot ped state=", target.state, " ammo=", arsenal.loaded[1], " stars=", police.stars)
		var d0 := 1e9
		for i in 1500:
			await tree.physics_frame
			if i % 120 == 0 and not police.units.is_empty():
				var pc: Car = police.units[0].car
				print("SELFTEST police at ", pc.global_position.snappedf(0.1), " v=", snappedf(pc.linear_velocity.length(), 0.1), " stuck=", police.units[0].stuck)
			if not police.units.is_empty():
				d0 = minf(d0, (police.units[0].car as Car).global_position.distance_to(hero.global_position))
		print("SELFTEST police units=", police.units.size(), " closest=", snappedf(d0, 0.1), " officers=", police.officers.size(), " health=", police.health)
		if not police.officers.is_empty():
			print("SELFTEST officer dist=", snappedf((police.officers[0].node as Node3D).global_position.distance_to(hero.global_position), 0.1), " busted_caption=", hud_big.text)
		arsenal.force_aim = false
	tree.quit()


# drives a car flat out along streets over the city's hills, through the crossings (godot -- --hilltest)
func _hilltest() -> void:
	var tree := get_tree()
	for i in 30:
		await tree.process_frame
	# across the city along its own streets
	var runs := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var net := City.roads
	# (HILL="x,z,x,z;...": along these ways instead, from .. to)
	for w in OS.get_environment("HILL").split(";", false):
		var q := w.split_floats(",")
		var ends := []
		for k in [0, 2]:
			var on: Array = net.nearest_edge(Vector3(q[k], City.hy(q[k], q[k + 1]), q[k + 1]), 90.0, Vector3.ZERO, false, true)
			ends.append(net.at3(on[0], net.edges[on[0]].length * 0.5, net.edges[on[0]].lanes[0]))
		runs.append(ends)
	if not runs.is_empty():
		_underpass_rays()
	while runs.size() < 5 and not OS.has_environment("HILL"):
		var a := rng.randi() % net.edges.size()
		var b := rng.randi() % net.edges.size()
		if net.edges[a].main and net.edges[b].main and net.edges[a].length > 60.0 and net.at(a, 0.0).distance_to(net.at(b, 0.0)) > 500.0:
			runs.append([net.at3(a, 20.0, net.edges[a].lanes[0]), net.at3(b, 20.0, net.edges[b].lanes[0])])
	for r in runs:
		var c := Car.create("dacia_duster_2010")
		add_child(c)
		c.tune = OS.get_environment("HILL_TUNE").to_int()
		var ways := City.roads.route(r[0], r[1])
		if ways.is_empty():
			print("HILLTEST no way from ", r[0])
			continue
		var line := Array(City.roads.line(ways, 3.0)).map(func(p: Vector3) -> Vector3: return City.lift(p))
		var d: Vector3 = (line[1] - line[0]).normalized()
		var under_m := 0.0
		c.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), line[0] + Vector3(0, 0.7, 0))
		c.reset_physics_interpolation()
		var min_up := 1.0
		var max_off := 0.0
		var max_kmh := 0.0
		var dist := 0.0
		var back := 0
		var backs := 0
		var slow := 0
		var off_at := Vector3.ZERO
		var last := c.global_position
		var n := 1
		for i in (90 if not OS.has_environment("HILL") else 420) * Engine.physics_ticks_per_second:
			await tree.physics_frame
			var g := c.global_position
			while n < line.size() - 1 and Vector2(line[n].x - g.x, line[n].z - g.z).length() < 3.5 + c.linear_velocity.length() * 0.35:
				n += 1
			if n >= line.size() - 1:
				break
			var to: Vector3 = c.global_transform.basis.inverse() * ((line[n] as Vector3) - g)
			var turn_ := atan2(to.x, to.z)
			# slow down for the bend ahead, and back off for a second after nosing into something, as a driver would
			var far: Vector3 = c.global_transform.basis.inverse() * ((line[mini(n + 5, line.size() - 1)] as Vector3) - g)
			var bend := maxf(absf(turn_), absf(atan2(far.x, far.z)) * 0.8)
			if slow > 90:
				back = int(1.6 * Engine.physics_ticks_per_second)
				backs += 1
				slow = 0
			back -= 1
			if back > 0:
				c.drive(1.0 / Engine.physics_ticks_per_second, -1.0, clampf(-turn_ * 1.6, -1.0, 1.0), false)
			else:
				c.drive(1.0 / Engine.physics_ticks_per_second, 1.0 if c.linear_velocity.length() < lerpf(15.0, 4.0, clampf(bend * 1.5, 0.0, 1.0)) else -0.3, clampf(turn_ * 1.6, -1.0, 1.0), false)
			if OS.has_environment("HILL_TRACE") and i % 15 == 0:
				print("HILLTRACE ", g.snappedf(0.01), " ground=", snappedf(City.hy(g.x, g.z), 0.01), " up=", snappedf(c.global_transform.basis.y.y, 0.01), " v=", c.linear_velocity.snappedf(0.1), " to=", (line[n] as Vector3).snappedf(0.1), " ", c.get_colliding_bodies().size())
			if OS.has_environment("HILL_TRACE") and c.global_transform.basis.y.y < 0.988 and i % 3 == 0:      # (what is it that lifts the car?)
				var bx := PhysicsShapeQueryParameters3D.new()
				bx.shape = BoxShape3D.new()
				(bx.shape as BoxShape3D).size = Vector3(2.4, 2.2, 5.6)
				bx.transform = Transform3D(c.global_basis, g + Vector3(0, 0.4, 0))
				bx.exclude = [c.get_rid()]
				print("HILLNEAR ", g.snappedf(0.1), " ", c.get_world_3d().direct_space_state.intersect_shape(bx).map(func(h): return "%s<%s %s" % [h.collider.name, h.collider.get_parent().name, h.collider.global_position.snappedf(0.1)]))
			if c.global_transform.basis.y.y < 0.8 and min_up >= 0.8:
				print("HILLTEST tipping at ", g.snappedf(0.1), " kmh=", int(c.linear_velocity.length() * 3.6), " touching ", c.get_colliding_bodies().map(func(b): return "%s %s" % [b.name, (b as Node3D).global_position.snappedf(0.1)]))
			min_up = minf(min_up, c.global_transform.basis.y.y)
			var off := absf(g.y - City.hy(g.x, g.z, g.y + 1.0))
			if off > max_off:
				max_off = off
				off_at = g
			max_kmh = maxf(max_kmh, c.linear_velocity.length() * 3.6)
			dist += Vector2(g.x - last.x, g.z - last.z).length()
			under_m += Vector2(g.x - last.x, g.z - last.z).length() if City.roofed(g) else 0.0
			last = g
			slow = slow + 1 if c.linear_velocity.length() < 0.6 and i > 120 and back < -90 else 0
			if backs > 6:
				print("HILLTEST stuck at ", g.snappedf(0.1), " touching ", c.get_colliding_bodies().map(func(b): return "%s %s" % [b.name, (b as Node3D).global_position.snappedf(0.1)]), " next point ", line[n].snappedf(0.1), " furthest off the ground at ", off_at.snappedf(0.1))
				break
		print("HILLTEST from=", (r[0] as Vector3).snapped(Vector3.ONE), " dist=", int(dist), " of ", line.size() * 3, " max_kmh=", int(max_kmh), " min_up=", snappedf(min_up, 0.01), " backed off=", backs,
			" max_height_off=", snappedf(max_off, 0.01), " end_y=", snappedf(c.global_position.y, 0.1), " ground=", snappedf(City.rise(c.global_position), 0.1),
			" under_bridges=", int(under_m), " worst_at=", off_at.snappedf(0.1))
		c.queue_free()
		await tree.process_frame
	get_tree().quit()


## is there a floor everywhere in the underpasses and on the bridges over them, and room for a bus below?
func _underpass_rays() -> void:
	var space := get_world_3d().direct_space_state
	var down := func(at: Vector3, to: float) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(at, Vector3(at.x, to, at.z))
		for k in 6:
			var h := space.intersect_ray(q)
			if h.is_empty() or h.collider is StaticBody3D:
				return h
			q.exclude = q.exclude + [h.rid]
		return {}
	for u in City.unders:
		var n := 0
		var holes := []
		var worst := 0.0
		var room := 99.0
		var up_n := 0
		var up_holes := []
		var up_worst := 0.0
		var s := u.open.x + 1.0
		while s < u.open.y - 1.0:
			var i := clampi(u.cum.bsearch(s), 1, u.pts.size() - 1)
			var p := u.pts[i - 1].lerp(u.pts[i], (s - u.cum[i - 1]) / maxf(u.cum[i] - u.cum[i - 1], 0.01))
			var t := (u.pts[i] - u.pts[i - 1]).normalized()
			var hw := u.at(u.half, s) - 0.7
			var o := -hw
			while o <= hw:
				var g := p + Vector2(-t.y, t.x) * o
				var y := u.at(u.y, s)
				var h: Dictionary = down.call(Vector3(g.x, y + 1.6, g.y), y - 4.0)
				n += 1
				if h.is_empty():
					holes.append(Vector3(g.x, y, g.y).snappedf(0.1))
				elif h.position.y - y < 1.2:
					worst = maxf(worst, absf(h.position.y - y))
				if s > u.deck.x + 1.0 and s < u.deck.y - 1.0:
					var c: Dictionary = down.call(Vector3(g.x, y + 0.6, g.y), y + 9.0)
					room = minf(room, c.position.y - y if not c.is_empty() else 0.0)
					var top := City.walk_y(g.x, g.y)
					var b: Dictionary = down.call(Vector3(g.x, top + 1.6, g.y), top - 4.0)
					up_n += 1
					if b.is_empty() or b.position.y < top - 1.0:
						up_holes.append(Vector3(g.x, top, g.y).snappedf(0.1))
					elif b.position.y - top < 1.2:
						up_worst = maxf(up_worst, absf(b.position.y - top))
				o += 1.7
			s += 2.3
		print("UNDERTEST ", u.deck, " below: points=", n, " holes=", holes.size(), " ", holes.slice(0, 5), " worst=", snappedf(worst, 0.01), " headroom=", snappedf(room, 0.01),
			" | bridge: points=", up_n, " holes=", up_holes.size(), " ", up_holes.slice(0, 5), " worst=", snappedf(up_worst, 0.01))

	# nothing solid stands in a lane
	var net := City.roads
	var bad := {}
	var tight := {}
	var room_at := {}
	var tried := 0
	for i in net.edges.size():
		var e := net.edges[i]
		if e.dead or e.yard:
			continue
		for l: float in e.lanes:
			var d := 1.0
			while d < e.length - 1.0:
				var g := net.at3(i, d, l)
				var y := City.hy(g.x, g.z, -INF if e.low else INF)
				var h: Dictionary = down.call(Vector3(g.x, y + 2.0, g.z), y - 1.0)
				tried += 1
				if not h.is_empty() and h.position.y - y > 0.22:
					bad.get_or_add(i, []).append([snappedf(l, 0.1), int(d), snappedf(h.position.y - y, 0.01)])
				# (and a car has room for its wheels on both sides)
				for w: float in [-0.95, 0.95]:
					var gw := net.at3(i, d, l + w)
					var yw := City.hy(gw.x, gw.z, -INF if e.low else INF)
					var hw: Dictionary = down.call(Vector3(gw.x, yw + 2.0, gw.z), yw - 1.0)
					if not hw.is_empty() and hw.position.y - yw > 0.1:
						tight.get_or_add(i, []).append([snappedf(l, 0.1), w, int(d)])
						# where that kerb begins, from the street's middle line
						var o := absf(w)
						while o > 0.0:
							var gk := net.at3(i, d, l + signf(w) * o)
							var hk: Dictionary = down.call(Vector3(gk.x, yw + 2.0, gk.z), yw - 1.0)
							if hk.is_empty() or hk.position.y - yw < 0.1:
								break
							o -= 0.05
						var free: Vector2 = room_at.get(i, Vector2(-99.0, 99.0))
						room_at[i] = Vector2(maxf(free.x, l - o), free.y) if w < 0.0 else Vector2(free.x, minf(free.y, l + o))
				d += 2.0
	print("LANETEST points=", tried, " streets with something in a lane=", bad.size(), " with a lane too near a kerb=", tight.size())
	for i in room_at:
		print("LANEROOM ", i, " ", snappedf(room_at[i].x, 0.01), " ", snappedf(room_at[i].y, 0.01), " ", tight[i].size())
	for i in tight:
		var e := net.edges[i]
		if tight[i].size() > 4:
			print("LANETIGHT ", i, " ", e.name, " rank=", e.rank, " L=", int(e.length), " w=", e.width, " lanes=", e.lanes, " north=", e.pts[0].y < City.Z0, " n=", tight[i].size(), " ", tight[i].slice(0, 3))
	for i in bad:
		print("LANETEST ", i, " ", net.edges[i].name, " rank=", net.edges[i].rank, " L=", int(net.edges[i].length), " w=", net.edges[i].width, " lanes=", net.edges[i].lanes, " from ", net.edges[i].pts[0].round(), " n=", bad[i].size(), " ", bad[i].slice(0, 6))


# screenshots for checking the look (godot -- --shots=<dir>)
func _shots(dir: String) -> void:
	var tree := get_tree()
	if OS.get_environment("QUAL") != "":
		quality = clampi(int(OS.get_environment("QUAL")), 0, 4)
		city.grass.at_once = true
		_apply_quality()
		if OS.get_environment("LAND") != "":        # (the land of another level: its grass and how far one sees)
			city.set_landscape_quality(int(OS.get_environment("LAND")))
	for i in 20:
		await tree.process_frame
	var views := [["street", func(): cam_yaw = 2.6; cam_pitch = -0.1], ["tops", func(): pass], ["spot", func(): pass],
		["corner", func():
			hero.global_position = city.spawn_point
			hero.reset_physics_interpolation()
			cam_yaw = 0.0; cam_pitch = 0.12],
		["haykal", func(): _look_from(Vector3(-46.0, 0, 306.0), Vector3(-94.0, 7.0, 281.0))],
		["bulvar", func(): _look_from(city.spawn_point, city.spawn_point + Vector3(sin(city.spawn_yaw), 0.1, cos(city.spawn_yaw)) * 40.0)],
		["registon", func(): _look_from(Vector3(836.0, 0, -205.0), Vector3(839.0, 12.0, -262.0))],
		["gori_amir", func(): _look_from(Vector3(263.0, 0, 535.0), Vector3(263.0, 12.0, 485.0))],
		["bibixonim", func(): _look_from(Vector3(1104.0, 0, -842.0), Vector3(1152.0, 14.0, -851.0))],
		["svetofor", func():
			var at := _street(city.spawn_point, 60.0)
			_look_from(at.origin + at.basis.z * 30.0, at.origin + at.basis.z * 70.0 + Vector3(0, 3.0, 0))],
		["tog_shahardan", func(): _hill_view(hills.climb, -1.0, -150.0, 1.9, 60.0)],
		["tog_boshi", func(): _hill_view(hills.climb, 2.0, -1.0, 1.9, 60.0)],
		["tog_qiyalik", func(): _hill_view(hills.climb, 330.0, 1.0, 1.9, 40.0)],
		["tog_tutash", func(): _hill_view(hills.climb, 715.0, 1.0, 1.9, 40.0)],
		["tog_halqa", func(): _hill_view(hills.loop, 60.0, 1.0, 1.9, 40.0)],
		["tog_shahar", func(): _hill_view(hills.climb, 640.0, -1.0, 1.9, 60.0)],
		["poligon", func(): _look_from(crash_gate.to_global(Vector3(2.0, 0, 30.0)), crash_gate.to_global(Vector3(0, 3.5, 0)))],
		["avtosalon", func(): _view_lot("dealer", Vector3(6.0, 0.0, 26.0), 3.0)],
		["dokon_tashqi", func(): _view_lot("shop", Vector3(5.0, 0.0, 22.0), 2.5)],
		["zapravka", func(): _view_lot("gas", Vector3(8.0, 0.0, 24.0), 3.0)],
		["stop", func():
			var best: Transform3D = city.bus_stops[0]
			for b in city.bus_stops:
				if (b as Transform3D).origin.length() < best.origin.length():
					best = b
			hero.global_position = best.origin + best.basis.z * 7.0 + best.basis.x * 3.0
			hero.reset_physics_interpolation()
			var to := best.origin - hero.global_position
			cam_yaw = atan2(-to.x, -to.z); cam_pitch = -0.05],
		["vitrina", func(): _view_shopfront(5.5, 1.2, 9.0)],
		["vitrina_yon", func(): _view_shopfront(2.0, 0.8, 12.0)],
		["sky", func():
			hero.global_position = city.spawn_point
			hero.reset_physics_interpolation()
			cam_yaw = 1.0; cam_pitch = -0.7],
		["wreck", func():
			var wc: Car = cars[0]
			for k in 3:
				wc.hit(13.0)
			var at := wc.global_transform * Vector3(-wc.half_width - 3.5, 0.0, wc.length * 1.1)
			var to := wc.global_position - at
			_view_at(Vector3(at.x, wc.global_position.y + 0.2, at.z), atan2(-to.x, -to.z), -0.08)],
		["bankfront", func(): _view_place("bank", Vector3(0, 0.2, 32.0), 0.05)],
		["bank", func(): _view_place("bank", Vector3(0, 0.2, 9.5), 0.02)],
		["bankvault", func(): _view_place("bank", Vector3(5.0, 0.2, -2.0), -0.08)],
		["bankheist", func():
			for pl in interiors.places:
				if pl.has("heist"):
					pl.heist.state = 3
					pl.heist.alarm_t = 100.0
					(pl.heist.door as Node3D).rotation.y = deg_to_rad(100.0)
			_view_place("bank", Vector3(6.2, 0.2, -3.0), -0.08)],
		["vaultin", func(): _view_place("bank", Vector3(6.4, 0.2, -7.2), -0.12)],
		["sirena", func(): _view_beacon(0, true, Vector3(1.6, -0.5, 0.9))],
		["sirena_off", func(): _view_beacon(0, false, Vector3(1.6, -0.5, 0.9))],
		["sirena_zal", func(): _view_beacon(6, true, Vector3(-3.5, -1.0, 6.5))],
		["bankomat", func(): _view_bank(Vector3(0.45, -2.4, 4.6), Vector3(2.4, 0.5, 1.2))],
		["bankomat_yaqin", func(): _view_bank(Vector3(0.6, -2.55, 4.2), Vector3(0.9, 0.45, 0.35))],
		["navbat", func(): _view_bank(Vector3(15.62, -2.55, 9.0), Vector3(0.6, 0.55, 1.4))],
		["otochirgich", func(): _view_in("shop", Vector3(7.4, 0.7, 4.7), Vector3(-0.8, 0.9, -1.9))],
		["otochirgich_kafe", func(): _view_in("cafe", Vector3(7.4, 0.7, 3.2), Vector3(-1.8, 0.5, -0.9))],
		["otochirgich_bank", func(): _view_bank(Vector3(25.0, -3.0, 2.6), Vector3(-2.2, 0.6, 1.2))],
		["seyfshifr", func():
			for pl in interiors.places:
				if pl.has("heist"):
					var h: Dictionary = pl.heist
					h.state = 5
					h.code = [37, 81, 12]
					h.idx = 1
					h.val = 79.0
					_view_place("bank", Vector3(6.4, 0.2, -6.5), -0.08)
					interiors._enter_dial(pl)
					test_cam = true
					var r: Node3D = pl.root
					cam.global_position = r.to_global(Vector3(4.6, 1.95, -5.2))
					cam.look_at(r.to_global(Vector3(6.6, 1.25, -7.4)), Vector3.UP)],
		["liftdoor", func():
			test_cam = false
			for pl in interiors.places:
				if pl.has("heist"):
					interiors._leave_dial(pl, true)
					pl.heist.state = 0
			_view_place("bank", Vector3(0.6, 0.2, -4.6), -0.02)
			cam_yaw += PI],
		["uy_tashqi", func(): _view_place("home", Vector3(0, 0.2, 26.0), -0.45)],
		["uy_ichi", func(): _view_home(Vector3(-1.6, 0.2, 2.6), Vector3(1.0, 0, 0.35), 0.22)],
		["uy_oshxona", func(): _view_home(Vector3(4.6, 0.2, 2.4), Vector3(-1.0, 0, 0.9), 0.25)],
		["uy_yotoq", func(): _view_home(Vector3(-2.8, 0.2, -2.6), Vector3(1.0, 0, 1.0), 0.3)],
		["uy_divan", func(): _shot_sit(Vector3(-4.05, 0, 3.6), Vector3(-1.0, 0, -0.55), 0.12)],
		["uy_stul", func(): _shot_sit(Vector3(5.18, 0, 3.4), Vector3(-0.9, 0, 0.7), 0.22)],
		["uy_uygonish", func():
			interiors.stand_up()
			interiors.set_home_owned(true)
			_wake_at_home()],
		["uy_garaj", func():
			interiors.stand_up()
			interiors.set_home_owned(true)
			var gc := Car.create("nissan_350z_2003", -1, Color("1c8a27"))
			add_child(gc)
			gc.global_transform = interiors.garage_xf()
			gc.reset_physics_interpolation()
			_view_home(Vector3(12.4, 0.2, 9.0), Vector3(-0.35, 0, 1.0), 0.2)],
		["uy_garaj_ich", func(): _view_home(Vector3(11.0, 0.2, 5.6), Vector3(0.45, 0, 1.0), 0.25)],
		["heli", func():
			test_cam = true
			var road := _street()
			var p0 := road.origin + Vector3(0, 0.2, 0)
			hero.global_position = p0
			hero.reset_physics_interpolation()
			police.reset()
			police.cool_down = 0.0
			police.crime(5)
			police._heli_tick(0.016, p0)
			police.heli.global_position = p0 + Vector3(10, maxf(police.HELI_HEIGHT, police._top_y(p0 + Vector3(10, 0, 10)) - p0.y + 12.0), 10)
			var hp: Vector3 = police.heli.global_position
			police.heli.rotation = Vector3(-0.08, 0.6, 0.0)
			var hb: Basis = police.heli.global_transform.basis
			cam.global_position = hp + hb.x * 17.0 - hb.z * 5.0 + Vector3(0, -2.5, 0)
			cam.look_at(hp + hb.z * 1.5, Vector3.UP)],
		["heli_past", func():
			var hp: Vector3 = police.heli.global_position
			cam.global_position = hp + Vector3(-9.0, -police.HELI_HEIGHT + 2.0, 15.0)
			cam.look_at(hp, Vector3.UP)],
		["roadblock", func():
			test_cam = true
			var road := _street()
			var p0 := road.origin + Vector3(0, 0.2, 0)
			hero.global_position = p0
			hero.reset_physics_interpolation()
			police.reset()
			police.cool_down = 0.0
			police.crime(3)
			police.try_roadblock(p0, road.basis.z * 15.0)
			var bp: Vector3 = police.blocks[0].pos if not police.blocks.is_empty() else p0 + road.basis.z * 150.0
			cam.global_position = bp - road.basis.z * 13.0 + road.basis.x * 3.0 + Vector3(0, 6.5, 0)
			cam.look_at(bp + Vector3(0, 0.6, 0), Vector3.UP)
			print("SHOT roadblock at ", bp, " blocks=", police.blocks.size(), " cam=", cam.global_position)],
		["tikan", func(): _view_spikes(26.0, 3.2, 0.0)],
		["tikan_yaqin", func(): _view_spikes(5.5, 1.5, 2.8)],
		["bank2", func(): _view_place("bank", Vector3(6.5, 5.2, 9.5), -0.05)],
		["bank3", func(): _view_place("bank", Vector3(-3.0, 10.2, 9.5), -0.05)],
		["banktower", func(): _view_place("bank", Vector3(0, 0.2, 34.0), -0.55)],
		["shop", func(): _view_place("shop", Vector3(-1.0, 0.2, 4.5), -0.05)],
		["kafe", func(): _view_place("cafe", Vector3(2.9, 0.2, 1.1), -0.12)],
		["restoran", func(): _view_place("restaurant", Vector3(0.6, 0.2, 1.7), -0.12)],
		["kiyim", func(): _view_place("clothes", Vector3(1.0, 0.2, 3.0), -0.05)],
		["kiyim_tashqi", func(): _view_place("clothes", Vector3(4.0, 0.2, 15.0), 0.06)],
		["kafe_tashqi", func(): _view_place("cafe", Vector3(5.0, 0.2, 15.0), 0.06)],
		["pistol", func():
			hero.global_position = city.spawn_point
			hero.reset_physics_interpolation()
			cam_yaw = 2.6; cam_pitch = -0.05
			arsenal.select(1); arsenal.force_aim = true],
		["rifle", func():
			cam_yaw = 1.2
			arsenal.select(2); arsenal.force_fire = true],
		["aklevel", func():
			test_cam = false
			hero.global_position = city.spawn_point + Vector3(0, 0.2, 0)
			hero.reset_physics_interpolation()
			arsenal.force_fire = false
			arsenal.select(2); arsenal.force_aim = true
			cam_yaw = 2.6 + PI; cam_pitch = 0.05],
		["akdown", func(): cam_pitch = 0.5],
		["akup", func(): cam_pitch = -0.45],
		["akfront", func():
			cam_pitch = 0.05
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.55, 0) + f * 1.6 + r * 1.1
			cam.look_at(hero.global_position + Vector3(0, 1.35, 0) + f * 0.2, Vector3.UP)],
		["akright", func():
			cam_pitch = 0.05
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.5, 0) + f * 0.3 + r * 1.6
			cam.look_at(hero.global_position + Vector3(0, 1.35, 0) + f * 0.3, Vector3.UP)],
		["akrightdown", func():
			cam_pitch = 0.5
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.5, 0) + f * 0.3 + r * 1.6
			cam.look_at(hero.global_position + Vector3(0, 1.2, 0) + f * 0.3, Vector3.UP)],
		["akrightup", func():
			cam_pitch = -0.45
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.5, 0) + f * 0.3 + r * 1.6
			cam.look_at(hero.global_position + Vector3(0, 1.4, 0) + f * 0.3, Vector3.UP)],
		["akdownside", func():
			cam_pitch = 0.5
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.4, 0) + f * 0.9 - r * 1.9
			cam.look_at(hero.global_position + Vector3(0, 1.2, 0) + f * 0.3, Vector3.UP)],
		["gunside", func():
			test_cam = false
			cam_pitch = 0.0
			arsenal.force_fire = false
			test_cam = true
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.6, 0) + f * 0.5 + r * 1.7
			cam.look_at(hero.global_position + Vector3(0, 1.35, 0) + f * 0.3, Vector3.UP)],
		["akhandr", func(): _hand_cam("Right", 0.45, 0.15, 0.05)],
		["akhandl", func(): _hand_cam("Left", -0.45, 0.2, 0.08)],
		["pistolfront", func():
			arsenal.select(1)
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.55, 0) + f * 1.7 + r * 0.9
			cam.look_at(hero.global_position + Vector3(0, 1.35, 0) + f * 0.3, Vector3.UP)],
		["pistolhand", func(): _hand_cam("Right", 0.4, 0.25, 0.06)],
		["pistolhandl", func(): _hand_cam("Left", -0.4, 0.25, 0.06)],
		["pistolshoot", func():
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			test_cam = true
			cam.global_position = hero.global_position + Vector3(0, 1.5, 0) + f * 0.6 + r * 1.3
			cam.look_at(hero.global_position + Vector3(0, 1.4, 0) + f * 0.5, Vector3.UP)],
		["pistolside", func():
			arsenal.select(1)
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var r := f.cross(Vector3.UP)
			cam.global_position = hero.global_position + Vector3(0, 1.6, 0) + f * 0.5 - r * 1.7
			cam.look_at(hero.global_position + Vector3(0, 1.35, 0) + f * 0.3, Vector3.UP)],
		["entry", func():
			test_cam = false
			arsenal.force_aim = false; arsenal.force_fire = false; arsenal.select(0)
			var c := _nearest_car(hero.global_position, 999.0)
			var o := c.door_point() - c.global_position
			o.y = 0.0
			hero.global_position = c.door_point() + o.normalized() * 2.0 + Vector3(0, 0.2, 0)
			hero.reset_physics_interpolation()
			cam_yaw = atan2(o.x, o.z) + 0.5; cam_pitch = -0.1
			_begin_entry()],
		["car", func():
			test_cam = false
			_cancel_entry()
			arsenal.force_aim = false; arsenal.force_fire = false; arsenal.select(0)
			var c := _nearest_car(hero.global_position, 999.0)
			hero.global_position = c.door_point()
			hero.reset_physics_interpolation()
			_toggle_car()],
		["drive", func(): Input.action_press("move_fwd")],
		["parked", func():
			Input.action_release("move_fwd")
			test_cam = true
			var c: Car = null
			for pc in cars:
				if pc != car and pc.freeze and (c == null or pc.global_position.distance_to(city.spawn_point) < c.global_position.distance_to(city.spawn_point)):
					c = pc
			var side := c.global_transform.basis.x
			cam.global_position = c.global_position + side * 4.2 + c.global_transform.basis.z * 0.6 + Vector3(0, 0.55, 0)
			cam.look_at(c.global_position + Vector3(0, 0.45, 0), Vector3.UP)],
		["run", func():
			test_cam = false
			if car:
				_leave_car(0.0)
			hero.global_position = city.spawn_point
			hero.reset_physics_interpolation()
			cam_yaw = 0.0; cam_pitch = 0.0
			Input.action_press("move_fwd")
			Input.action_press("sprint")],
		["door", func():
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			test_cam = false
			var c := _nearest_car(hero.global_position, 999.0)
			var o := c.door_point() - c.global_position
			o.y = 0.0
			hero.global_position = c.door_point() + o.normalized() * 2.0 + Vector3(0, 0.2, 0)
			hero.reset_physics_interpolation()
			_shot_car = c
			_begin_entry()],
		["jump", func():
			test_cam = false
			hero.global_position = city.spawn_point + Vector3(0, 0.3, 0)
			hero.reset_physics_interpolation()
			cam_yaw = 0.0; cam_pitch = 0.0],
		["ride", func():
			test_cam = false
			_cancel_entry()
			if car:
				_leave_car(0.0)
			var c: Car = null
			for pc in cars:
				if pc.freeze and (c == null or pc.global_position.distance_to(hero.global_position) < c.global_position.distance_to(hero.global_position)):
					c = pc
			var o := c.door_point() - c.global_position
			o.y = 0.0
			hero.global_position = c.door_point() + o.normalized() * 2.2 - c.global_transform.basis.z * 1.0 + Vector3(0, 0.3, 0)
			hero.reset_physics_interpolation()
			_shot_car = c
			_begin_entry()],
		["livery", func(): pass],
		["talk", func(): pass],
		["seatfit", func():
			_cancel_entry()
			if car:
				_leave_car(0.0)
			hero.global_position = city.spawn_point + Vector3(0, 0.2, 0)
			hero.reset_physics_interpolation()]]
	var only := OS.get_environment("SHOTS_ONLY").split(",", false)
	# VIEWS="name x z tx ty tz;…": from the ground at x, z towards a point ty above the ground at tx, tz
	var flies := {}
	for spec in OS.get_environment("VIEWS").split(";", false):
		var w := spec.split(" ", false)
		if w.size() == 7:              # the camera itself at x y z, looking at tx ty tz (heights over the sea)
			flies[w[0]] = [Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6]))]
			views.append([w[0], func(): pass])
			only.append(w[0])
			continue
		views.append([w[0], func(): _look_from(Vector3(float(w[1]), 0, float(w[2])), Vector3(float(w[3]), float(w[4]), float(w[5])))])
		only.append(w[0])
	for v in views:
		if not only.is_empty() and not only.has(v[0]):
			continue
		(v[1] as Callable).call()
		if v[0] == "run":
			# a side view following the runner: a few frames across one stride
			test_cam = true
			for i in 75:
				await tree.process_frame
				_side_cam(3.6)
			for f in 8:
				for i in 2:
					await tree.process_frame
					_side_cam(3.6)
				get_viewport().get_texture().get_image().save_jpg(dir + "/run%d.jpg" % f, 0.85)
			Input.action_release("move_fwd")
			Input.action_release("sprint")
			continue
		if flies.has(v[0]):
			test_cam = true
			var eye: Vector3 = flies[v[0]][0]
			var way: Vector3 = (flies[v[0]][1] - eye).normalized()
			var foot := eye - Vector3(way.x, 0, way.z) * 3.0
			hero.global_position = Vector3(foot.x, City.walk_y(foot.x, foot.z, eye.y) + 0.2, foot.z)
			hero.reset_physics_interpolation()
			for j in 100:
				await tree.process_frame
				cam.global_position = eye
				cam.look_at(flies[v[0]][1], Vector3.UP)
			get_viewport().get_texture().get_image().save_jpg(dir + "/%s.jpg" % v[0], 0.88)
			print("SHOT ", v[0], " tris=", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " draws=", int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			if OS.has_environment("WHO"):
				_who_draws()
			test_cam = false
			continue
		if v[0] in ["pistolshoot", "akshoot"]:
			# a shot's kick, frame by frame
			for i in 30:
				await tree.process_frame
			arsenal.force_fire = true
			for f in 10:
				await tree.process_frame
				get_viewport().get_texture().get_image().save_jpg(dir + "/%s%d.jpg" % [v[0], f], 0.85)
			arsenal.force_fire = false
			continue
		if v[0] == "jump":
			for i in 40:
				await tree.process_frame
			test_cam = true
			Input.action_press("jump")
			await tree.physics_frame
			await tree.physics_frame
			Input.action_release("jump")
			for f in 10:
				await tree.process_frame
				_side_cam(3.2)
				get_viewport().get_texture().get_image().save_jpg(dir + "/jump%d.jpg" % f, 0.85)
				print("SHOT jump", f, " y=", snappedf(hero.global_position.y, 0.01), " vy=", snappedf(hero.velocity.y, 0.1), " floor=", hero.is_on_floor())
			test_cam = false
			continue
		if v[0] == "spot":
			# tests: a chase-camera-like view from SPOT="x,z,yaw" (yaw 0 looks along -z)
			var sp := OS.get_environment("SPOT").split(",")
			var sx := float(sp[0])
			var sz := float(sp[1])
			var syaw := float(sp[2])
			test_cam = true
			hero.global_position = City.lift(Vector3(sx, 0.2, sz)) + Vector3(0, 0.3, 0)
			hero.reset_physics_interpolation()
			var fw := Vector3(-sin(syaw), 0, -cos(syaw))
			for j in 120:
				await tree.process_frame
				cam.global_position = hero.global_position - fw * 9.0 + Vector3(0, 6.0, 0)
				cam.look_at(hero.global_position + fw * 20.0, Vector3.UP)
			get_viewport().get_texture().get_image().save_jpg(dir + "/spot.jpg", 0.85)
			test_cam = false
			continue
		if v[0] == "tops":
			# tests: the city from straight above, block by block, to find anything standing where it should not
			test_cam = true
			for gx in range(-1100, 1340, 200):
				for gz in range(-880, 1800, 200):
					hero.global_position = City.lift(Vector3(gx, 0.2, gz)) + Vector3(0, 0.3, 0)
					hero.reset_physics_interpolation()
					for j in 20:
						await tree.process_frame
						cam.global_position = Vector3(gx, 190.0 + City.hy(gx, gz), gz)
						cam.look_at(Vector3(gx, City.hy(gx, gz), gz + 0.01), Vector3.UP)
					get_viewport().get_texture().get_image().save_jpg(dir + "/top_%d_%d.jpg" % [gx, gz], 0.85)
			test_cam = false
			continue
		if v[0] == "talk":
			# two friends talking on the pavement: walk up to them and listen
			var pair: Ped = null
			for j in 600:
				await tree.process_frame
				for pd in traffic.peds:
					if pd.state == "talk" and pd.leads and is_instance_valid(pd.mate):
						pair = pd
						break
				if pair:
					break
			if pair == null:
				print("TALK no pair")
				continue
			var mid := (pair.global_position + pair.mate.global_position) * 0.5
			var side := (pair.mate.global_position - pair.global_position).cross(Vector3.UP).normalized()
			hero.global_position = mid + side * 4.0 + Vector3(0, 0.4, 0)
			hero.reset_physics_interpolation()
			test_cam = true
			for j in 900:
				await tree.process_frame
				cam.global_position = mid + side * 3.2 + Vector3(0, 1.7, 0)
				cam.look_at(mid + Vector3(0, 1.4, 0), Vector3.UP)
				if j == 200:
					get_viewport().get_texture().get_image().save_jpg(dir + "/talk.jpg", 0.85)
			print("TALK lines said=", pair.dlg_i, " dlg=", pair.dlg)
			test_cam = false
			continue
		if v[0] == "livery":
			# the liveries and number plates: a row of dressed cars, from the side, the front and the back
			test_cam = true
			var base := _street().origin + Vector3(0, 0.3, 0)
			hero.global_position = base + Vector3(-6, 0.5, 0)
			hero.reset_physics_interpolation()
			for j in 150:
				await tree.process_frame
			var row: Array = []
			var specs := [["chevrolet_cobalt_2014", "taxi"], ["mercedes_sprinter_2006", "ad_nonvoy"],
				["iveco_daily_2019", "amb"], ["toyota_corolla_2014", "police"], ["mercedes_sprinter_2006", "ad_tezkor"],
				["toyota_corolla_2014", "taxi"], ["generic_sedan_2003", ""]]
			var t0 := Time.get_ticks_msec()
			for k in specs.size():
				var col := Color(0.93, 0.93, 0.92) if specs[k][1] != "" else Color(0.1, 0.2, 0.5)
				var lc := Car.create(specs[k][0], -1, col, specs[k][1])
				add_child(lc)
				lc.freeze = true
				lc.global_position = base + Vector3(0, 0, k * 8.0)
				lc.rotation.y = 0.0
				row.append(lc)
			print("LIVERY built in ", Time.get_ticks_msec() - t0, " ms")
			for k in row.size():
				var lc: Car = row[k]
				for view in ["side", "front", "back"]:
					var off := Vector3(-5.5, 1.4, 0.0) if view == "side" else (Vector3(-1.2, 1.1, 3.6) if view == "front" else Vector3(-1.2, 1.1, -3.6))
					cam.global_position = lc.global_position + off
					cam.look_at(lc.global_position + Vector3(0, 0.8, 0), Vector3.UP)
					for j in 4:
						await tree.process_frame
					get_viewport().get_texture().get_image().save_jpg(dir + "/livery_%d_%s.jpg" % [k, view], 0.85)
			test_cam = false
			continue
		if v[0] == "seatfit":
			# the hero seated in each model (or those named in SEATS), seen from the door side; prints how far the head is
			# under the roof
			var n := 0
			test_cam = true
			var at := _street().origin
			var ids := OS.get_environment("SEATS").split(",", false)
			for id in (ids if not ids.is_empty() else PackedStringArray(CAR_IDS)):
				var pc := Car.create(id)
				if pc == null:
					continue
				add_child(pc)
				pc.freeze = true
				pc.global_position = at - Vector3(0, pc.floor_y, 0)
				_seat_in(pc)
				car = null
				for j in 45:
					await tree.process_frame
					cam.global_position = pc.global_transform * Vector3(pc.side * (pc.half_width + 2.6), Seat.hip_local(pc).y + 0.45, Seat.hip_local(pc).z)
					cam.look_at(seat_point(pc) + pc.global_transform.basis.y * 0.35, Vector3.UP)
				var hb := hero.skel.find_bone("Head")
				var head_w := hero.skel.global_transform * hero.skel.get_bone_global_pose(hb).origin + Vector3.UP * 0.2
				var over := (pc.global_transform.affine_inverse() * head_w).y - pc.roof
				get_viewport().get_texture().get_image().save_jpg(dir + "/seatfit_%s.jpg" % id, 0.8)
				print("SEATFIT ", id, " len=", snappedf(pc.length, 0.01), " roof-floor=", snappedf(pc.roof - pc.floor_y, 0.01),
					" head_top_minus_roof=", snappedf(over, 0.01), " recline=", snappedf(seat._recline, 0.01), " hdrop=", snappedf(seat._hdrop, 0.01))
				_stand_up()
				hero.global_position = pc.door_point() + Vector3(0, 0.5, 0)
				hero.reset_physics_interpolation()
				pc.queue_free()
				n += 1
			test_cam = false
			continue
		if v[0] == "ride":
			# getting in and out, frame by frame from beside the car
			var rc: Car = _shot_car
			var f := 0
			var last_phase := ""
			var stage := "in"
			for i in 900:
				await tree.process_frame
				var at := rc.global_position + rc.global_transform.basis.x * 3.4 - rc.global_transform.basis.z * 1.6 + Vector3(0, 1.45, 0)
				if stage == "in" and not _entry.is_empty() and _entry.phase != "walk":
					test_cam = true
				if test_cam:
					cam.global_position = at
					cam.look_at(rc.global_position + rc.global_transform.basis.x * 0.5 + Vector3(0, 0.85, 0), Vector3.UP)
				var ph: String = (_entry.get("phase", "") if stage == "in" else _exit.get("phase", ""))
				if test_cam and (ph != last_phase or i % 2 == 0) and f < 40:
					get_viewport().get_texture().get_image().save_jpg(dir + "/ride%02d.jpg" % f, 0.8)
					print("SHOT ride", f, " stage=", stage, " phase=", ph, " t=", snappedf(float((_entry if stage == "in" else _exit).get("t", 0.0)), 0.01),
						" sit=", snappedf(seat.sit, 0.01), " place=", snappedf(seat.place, 0.01), " door=", snappedf(rc.door_open, 0.01))
					f += 1
				last_phase = ph
				if stage == "in" and _entry.is_empty() and car == rc:
					stage = "seated"
					for j in 6:
						await tree.process_frame
						cam.global_position = at
						cam.look_at(rc.global_position + rc.global_transform.basis.x * 0.5 + Vector3(0, 0.85, 0), Vector3.UP)
					get_viewport().get_texture().get_image().save_jpg(dir + "/ride_seated.jpg", 0.85)
					# from the front quarter, through the windscreen
					cam.global_position = rc.global_position + rc.global_transform.basis.z * 3.8 + rc.global_transform.basis.x * 1.8 + Vector3(0, 1.5, 0)
					cam.look_at(seat_point(rc) + Vector3(0, 0.4, 0), Vector3.UP)
					await tree.process_frame
					await tree.process_frame
					get_viewport().get_texture().get_image().save_jpg(dir + "/ride_front.jpg", 0.85)
					var hl := Seat.hip_local(rc)
					cam.global_position = rc.global_transform * Vector3(-hl.x, hl.y + 0.55, hl.z + 0.05)
					cam.look_at(seat_point(rc) + rc.global_transform.basis.y * 0.25, rc.global_transform.basis.y)
					await tree.process_frame
					await tree.process_frame
					get_viewport().get_texture().get_image().save_jpg(dir + "/ride_inside.jpg", 0.85)
					stage = "out"
					_begin_exit()
				elif stage == "out" and _exit.is_empty():
					break
			test_cam = false
			continue
		if v[0] == "door":
			# the driver's door half open, then fully open, seen from behind the hero
			for i in 400:
				await tree.process_frame
				if _entry.is_empty() or _entry.phase != "walk":
					break
			test_cam = true
			var c: Car = _shot_car
			var at := c.global_position + c.global_transform.basis.x * 4.5 - c.global_transform.basis.z * 3.0 + Vector3(0, 1.7, 0)
			for f in 4:
				for i in 4:
					await tree.process_frame
					cam.global_position = at
					cam.look_at(c.global_position + c.global_transform.basis.x * 1.0 + Vector3(0, 0.8, 0), Vector3.UP)
				get_viewport().get_texture().get_image().save_jpg(dir + "/door%d.jpg" % f, 0.85)
				print("SHOT door", f, " phase=", _entry.get("phase", "done"), " open=", c.door_open if "door_open" in c else -1.0)
			continue
		if v[0] == "entry":
			# the moment the door is open and the hero turns to climb in
			for i in 400:
				await tree.process_frame
				if _entry.is_empty() or (_entry.phase == "in" and _entry.t > 0.15):
					break
		else:
			# a view that placed the camera itself keeps it there while the frames settle
			var keep := cam.global_transform
			var hold: bool = test_cam and String(v[0]).begins_with("otochirgich")
			for i in (90 if v[0] == "drive" else 40):
				await tree.process_frame
				if hold:
					cam.global_transform = keep
		var img := get_viewport().get_texture().get_image()
		if OS.get_environment("SHOT_DEBUG") != "":
			print("SHOTCAM ", v[0], " cam=", get_viewport().get_camera_3d().global_position, " ours=", get_viewport().get_camera_3d() == cam, " hero=", hero.global_position)
		img.save_jpg(dir + "/" + v[0] + ".jpg", 0.85)
		if OS.get_environment("GLOW_AB") != "" and daynight and daynight.glow:
			# the same view without the night glow, for before/after pictures
			daynight.glow.force_off = true
			daynight.glow.set_night(daynight.glow.night)
			for i in 3:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/" + v[0] + "_off.jpg", 0.85)
			daynight.glow.force_off = false
			daynight.glow.set_night(daynight.glow.night)
		if v[0] == "street":
			await _measure_parts()
		if v[0] in ["gunside", "pistolside"]:
			var g: Node3D = arsenal._guns[arsenal.kind]
			var hb := hero.skel.get_bone_global_pose(hero.skel.find_bone("RightHand"))
			print("GUN ", v[0], " gun_at=", g.global_position, " scale=", g.global_transform.basis.get_scale(), " vis=", g.is_visible_in_tree(),
				" hand_at=", hero.skel.global_transform * hb.origin, " hero=", hero.global_position, " skel_scale=", hero.skel.global_transform.basis.get_scale(),
				" barrel=", g.global_transform.basis.z.normalized(), " aim=", -cam.global_transform.basis.z)
		print("SHOTINFO q=", quality, " grass=", city.grass._live.size(), "/", city.grass._index.size(), " wait=", city.grass._wait.size(), " scale=", get_viewport().scaling_3d_scale, " msaa=", get_viewport().msaa_3d, " warming=", _warming)
		print("SHOT ", v[0], " tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			" draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			" vram=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, "MB")
	tree.quit()


var _shot_car: Car = null


## tests: stand somewhere and look one way
func _view_at(p: Vector3, yaw: float, pitch: float) -> void:
	p.y = maxf(p.y, City.rise(p) + 0.2)
	hero.global_position = p
	hero.reset_physics_interpolation()
	cam_yaw = yaw; cam_pitch = pitch


## tests: a place in the kerb-side lane of a straight street near `p` with `long` metres free ahead; +Z is the way the cars go
func _street(p := Vector3(-20, 0, 250), long := 130.0) -> Transform3D:
	var net := City.roads
	var best := -1
	var bd := 1e9
	for k in net.edges.size():
		var e: RoadNet.Edge = net.edges[k]
		if e.dead or e.yard or e.length < long + 14.0 or e.rank < 2:
			continue
		var w := net.way(k, 0.0)
		var bend := 0.0
		for i in 8:
			bend = maxf(bend, absf(w.angle_to(net.way(k, e.length * i / 7.0))))
		if bend > 0.10:
			continue
		var m := net.at(k, e.length * 0.5)
		var d := m.distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = k
	if best < 0:
		push_error("no straight street of %d m" % long)
		return Transform3D(Basis(), city.spawn_point)
	var e: RoadNet.Edge = net.edges[best]
	var at := net.place(best, 9.0, e.lanes[e.lanes.size() - 1])
	var f := net.way(best, 9.0)
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), at)


func _look_from(from: Vector3, to: Vector3) -> void:
	from.y = City.walk_y(from.x, from.z) + 0.2
	var t := Vector3(to.x, City.hy(to.x, to.z) + to.y, to.z) - from
	_view_at(from, atan2(-t.x, -t.z), -atan2(t.y - 1.7, Vector2(t.x, t.z).length()))


## tests: one of the game's own buildings from outside
func _view_lot(kind: String, off: Vector3, up: float) -> void:
	var xf := city.lot_xf(kind)
	var at := xf * off
	_look_from(at, Vector3(xf.origin.x, up, xf.origin.z))


## tests: how many lit crossings near the player show each colour to one of their streets
func _lights_seen() -> Dictionary:
	var got := {}
	for k: int in City.roads.edges_near(hero.global_position, 200.0):
		if City.roads.edges[k].phase >= 0:
			var l := City.roads.light_for(k, traffic.time)
			got[l] = int(got.get(l, 0)) + 1
	return got
var parked: Array[Car] = []      ## the cars parked along the kerbs at the start
var kerb: KerbCars               ## the cars along all the kerbs of the city


## tests: a camera level with the hero's middle, off to their side, following them

## shots: a close look at one hand from beside it (side +: the hero's right), a little ahead and above
func _hand_cam(side: String, off: float, ahead: float, up: float) -> void:
	test_cam = true
	var sk: Skeleton3D = hero.skel
	var hp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin
	var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var r := f.cross(Vector3.UP)
	cam.global_position = hp + r * off + f * ahead + Vector3.UP * up
	cam.look_at(hp + f * 0.06, Vector3.UP)

func _side_cam(dist: float) -> void:
	var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
	var r := f.cross(Vector3.UP)
	cam.global_position = hero.global_position + Vector3(0, 1.0, 0) + r * dist + f * 0.3
	cam.look_at(hero.global_position + Vector3(0, 0.9, 0), Vector3.UP)


## Development check (godot -- --entertest): walks the player from the pavement through the door of each shop and
## the bank, then up to a parked car and into it, and prints whether each worked.
func _enter_test() -> void:
	var tree := get_tree()
	for i in 90:
		await tree.physics_frame
	for pl in interiors.places:
		if pl.kind == "home":
			continue          # locked till it is bought: HOMETEST walks in
		var root: Node3D = pl.root
		var half: Vector3 = pl.half
		# straight in through the middle of the doors (the showroom's are off to one side)
		var dx := 0.0
		for leaf in pl.doors:
			dx += float((leaf[1] as Vector3).x) / pl.doors.size()
		hero.global_position = root.to_global(Vector3(dx, 0.3, half.z + 5.0))
		hero.reset_physics_interpolation()
		var goal := root.to_global(Vector3(dx, 0.0, half.z - 4.0))
		Input.action_press("move_fwd")
		var t := 0.0
		var closest := 1e9
		while t < 9.0:
			var d := goal - hero.global_position
			d.y = 0.0
			closest = minf(closest, d.length())
			if d.length() < 0.6:
				break
			cam_yaw = atan2(-d.x, -d.z)
			await tree.physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		Input.action_release("move_fwd")
		var l := root.to_local(hero.global_position)
		if not interiors.inside(pl, hero.global_position):
			var q := PhysicsShapeQueryParameters3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 0.6
			q.shape = sp
			var fwd := (goal - hero.global_position)
			fwd.y = 0.0
			q.transform = Transform3D(Basis(), hero.global_position + fwd.normalized() * 0.45 + Vector3(0, 0.75, 0))
			sp.radius = 0.7
			q.exclude = [hero.get_rid()]
			for h in get_world_3d().direct_space_state.intersect_shape(q, 8):
				var c: Object = h.collider
				print("ENTERTEST blocker ", c, " ", (c as Node).get_path() if c is Node else "", " shape=", h.shape)
			for leaf in pl.doors:
				print("ENTERTEST door ", (leaf[0] as Node3D).position, " closed=", leaf[1])
		print("ENTERTEST ", pl.kind, " inside=", interiors.inside(pl, hero.global_position), " t=", snappedf(t, 0.1),
			" local=", l.snappedf(0.1), " closest=", snappedf(closest, 0.1))
	await _car_entry_test("near_door", 1, false)
	await _car_entry_test("far_side_holding_w", -1, true)
	await _car_entry_test("jack", 0, true)
	await _repair_test()
	await _mission_test()
	await _dealer_test()
	await _eat_test()
	await _dress_test()
	await _bank_test()
	await _move_test()
	await _heist_test()
	await _chase_test()
	await _spike_pit_test()
	await _arrest_test(false)
	await _arrest_test(true)
	await _home_test()
	await _pod_test("")
	quit_after_enter()


## on foot: run and sprint speeds, a standing jump (crouch first, then up) and a running leap, both landing
func _move_test() -> void:
	var tree := get_tree()
	hero.global_position = city.spawn_point
	hero.reset_physics_interpolation()
	for i in 30:
		await tree.physics_frame
	var res := {}
	for mode in ["stand", "run"]:
		hero.global_position = city.spawn_point
		hero.reset_physics_interpolation()
		hero.velocity = Vector3.ZERO
		for i in 20:
			await tree.physics_frame
		if mode == "run":
			Input.action_press("move_fwd")
			Input.action_press("sprint")
			for i in 70:
				await tree.physics_frame
			res["sprint_v"] = snappedf(Vector2(hero.velocity.x, hero.velocity.z).length(), 0.1)
		var y0 := hero.global_position.y
		Input.action_press("jump")
		await tree.physics_frame
		Input.action_release("jump")
		var t := 0.0
		var lift := -1.0
		var peak := 0.0
		var kinds := {}
		var landed := false
		while t < 2.5:
			await tree.process_frame
			t += get_process_delta_time()
			var h := hero.global_position.y - y0
			peak = maxf(peak, h)
			if lift < 0.0 and h > 0.05:
				lift = t
			if hero.loco:
				kinds[hero.loco.jump] = true
			if lift > 0.0 and hero.is_on_floor() and h < 0.2:
				landed = true
				break
		for i in 40:
			await tree.process_frame
		Input.action_release("move_fwd")
		Input.action_release("sprint")
		res[mode] = {"lift_s": snappedf(lift, 0.01), "peak": snappedf(peak, 0.01), "kinds": kinds.keys(), "landed": landed,
			"after": hero.loco.jump if hero.loco else -1, "land_w": snappedf(hero.loco.land_w, 0.01) if hero.loco else 0.0}
	var ok: bool = res.stand.landed and res.run.landed and res.stand.lift_s > 0.12 and res.run.lift_s < 0.1 \
		and res.stand.peak > 0.5 and res.run.peak > 0.5 and float(res.sprint_v) > 5.0 and res.stand.after == 0 and res.run.after == 0 \
		and 1 in res.stand.kinds and 3 in res.run.kinds
	print("MOVETEST ", res, " ok=", ok)


## a chase on a city street: at four stars a roadblock goes up ahead and the sky stays empty; at five the Apache flies in
## and keeps over the player; then everyone stands down
func _chase_test() -> void:
	var tree := get_tree()
	var res := {}
	var road := _street()
	var p0 := road.origin + Vector3(0, 0.3, 0)
	hero.global_position = p0
	hero.reset_physics_interpolation()
	for i in 20:
		await tree.physics_frame
	police.reset()
	police.cool_down = 0.0
	police.crime(4)
	res.block = police.try_roadblock(hero.global_position, Vector3(15, 0, 0))
	if res.block:
		var bk: Dictionary = police.blocks[0]
		var ys := []
		for u in bk.units:
			var c: Car = u.car
			ys.append(snappedf(c.global_position.y - (bk.pos as Vector3).y, 0.01))
		res.block_dist = snappedf((bk.pos as Vector3).distance_to(hero.global_position), 0.1)
		res.block_y = ys
		res.block_cops = bk.cops.size()
	for i in 40:
		police.health = 100.0
		await tree.physics_frame
	res.empty_sky_at_4 = police.stars == 4 and not police.heli_on and not police.heli.visible
	police.crime(5)
	var t := 0.0
	var near_t := 0.0
	var dmin := 9999.0
	while t < 14.0:
		police.health = 100.0
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var hp: Vector3 = police.heli.global_position
		var dh := Vector2(hp.x - hero.global_position.x, hp.z - hero.global_position.z).length()
		dmin = minf(dmin, dh)
		if dh < police.HELI_SEES:
			near_t += 1.0 / Engine.physics_ticks_per_second
	var hp2: Vector3 = police.heli.global_position
	res.heli_on = police.heli_on and police.heli.visible
	res.heli_dmin = snappedf(dmin, 0.1)
	res.heli_alt = snappedf(hp2.y - hero.global_position.y, 0.1)
	res.heli_clear = snappedf(hp2.y - police._top_y(hp2), 0.1)
	res.heli_seen_s = snappedf(near_t, 0.1)
	res.stars = police.stars
	res.units = police.units.size()
	police.reset()
	for i in 10:
		await tree.physics_frame
	res.cleared = police.blocks.is_empty() and not police.heli_on and not police.heli.visible and police.officers.is_empty() \
		and police.units.is_empty()
	var ok: bool = res.block and res.block_cops >= 1 and absf(float(res.block_y[0])) < 1.0 and absf(float(res.block_y[1])) < 1.0 \
		and res.heli_on and res.heli_dmin < 30.0 and res.heli_alt > 18.0 and res.heli_alt < 90.0 and res.heli_clear > 5.0 and res.heli_seen_s > 3.0 \
		and res.stars == 5 and res.empty_sky_at_4 and res.cleared
	print("CHASETEST ", res, " ok=", ok)


## a roadblock at four stars seen as the driver comes up to it: the spike strip across the road, the barriers, the cars
func _view_spikes(back: float, up: float, off: float) -> void:
	test_cam = true
	var road := _street()
	var p0 := road.origin + Vector3(0, 0.2, 0)
	hero.global_position = p0
	hero.reset_physics_interpolation()
	police.reset()
	police.cool_down = 0.0
	police.crime(4)
	police._block_t = 999.0
	police.try_roadblock(p0, road.basis.z * 15.0)
	if police.blocks.is_empty() or not police.blocks[0].has("strip"):
		print("SHOT tikan: no strip")
		return
	var st: Dictionary = police.blocks[0].strip
	var sp: Vector3 = st.pos
	var fwd: Vector3 = st.fwd
	var side: Vector3 = st.side
	cam.global_position = sp - fwd * back + side * off + Vector3(0, up, 0)
	cam.look_at(sp + fwd * (back * 0.35) + Vector3(0, 0.3, 0), Vector3.UP)
	print("SHOT tikan at ", sp)


## Development check (part of --chasetest and --entertest): a car driven over a roadblock's spike strip gets flat
## tyres (lower top speed, wheels down on the rims) that the workshop replaces; a cruiser alongside a fleeing car's
## rear wheel PITs it round
func _spike_pit_test() -> void:
	var tree := get_tree()
	var res := {}
	if car != null:
		_leave_car(0.0)
		car = null
	police.reset()
	police.cool_down = 0.0
	hero.global_position = _street().origin + Vector3(0, 0.3, 0)
	hero.reset_physics_interpolation()
	for i in 15:
		await tree.physics_frame
	police.crime(4)
	var c: Car = null
	var best := 1e9
	for pc in cars:
		if pc.driver == null and pc.linear_velocity.length() < 0.5:
			var dd := pc.global_position.distance_to(hero.global_position)
			if dd < best:
				best = dd
				c = pc
	if c == null:
		print("SPIKETEST no car ok=false")
		return
	res.block = police.try_roadblock(hero.global_position, Vector3(15, 0, 0))
	var bk: Dictionary = police.blocks[0] if res.block else {}
	res.strip = bk.has("strip")
	res.props = (bk.get("props", []) as Array).size()
	var top0 := c.top_speed
	var r0: float = (c._wheels[0] as VehicleWheel3D).wheel_radius
	if res.strip:
		var st: Dictionary = bk.strip
		var fwd: Vector3 = st.fwd
		var at: Vector3 = (st.pos as Vector3) - fwd * 14.0 + (st.side as Vector3) * 1.5
		for tcar in traffic.cars.duplicate():               # nobody else in the way
			if (tcar as TrafficCar).where.distance_to(at) < 60.0:
				traffic.cars.erase(tcar)
				traffic._park_car(tcar)
		_seat_in(c)
		c.global_transform = Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), Vector3(at.x, (st.pos as Vector3).y + 0.45, at.z))
		c.linear_velocity = fwd * 14.0
		c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
		var t := 0.0
		while t < 2.5 and not Chase.is_spiked(c):
			c.drive(1.0 / Engine.physics_ticks_per_second, 0.6, 0.0, false)
			await tree.physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		res.spiked = Chase.is_spiked(c)
		res.spike_t = snappedf(t, 0.01)
		res.top_ratio = snappedf(c.top_speed / top0, 0.01)
		res.rim_drop = snappedf(r0 - (c._wheels[0] as VehicleWheel3D).wheel_radius, 0.01)
		Chase.unspike(c)
		res.fixed = not Chase.is_spiked(c) and is_equal_approx(c.top_speed, top0) \
			and is_equal_approx((c._wheels[0] as VehicleWheel3D).wheel_radius, r0)
	police.reset()
	for i in 5:
		await tree.physics_frame
	res.props_gone = bk.get("props", []).is_empty()
	# PIT: the player's car runs straight down a long road at speed, a cruiser comes up from behind
	police.cool_down = 0.0
	police.crime(4)
	police._spawn_t = 999.0
	police._block_t = 999.0
	var road := _street(Vector3.ZERO, 200.0)
	var fx := road.basis.z
	var p0 := road.origin
	if car == null:
		_seat_in(c)
	var gy0 := police._ground_y(p0)
	c.global_transform = Transform3D(Basis(Vector3.UP, atan2(fx.x, fx.z)), Vector3(p0.x, gy0 + 0.45, p0.z))
	c.linear_velocity = fx * 16.0
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	police.pit_count = 0
	for tcar in traffic.cars.duplicate():
		if (tcar as TrafficCar).where.distance_to(p0) < 300.0:
			traffic.cars.erase(tcar)
			traffic._park_car(tcar)
	var cp := p0 - fx * 14.0
	police.spawn_unit_at(Vector3(cp.x, police._ground_y(cp) + 0.45, cp.z), fx, 18.0)
	var yaw0 := c.global_rotation.y
	var t2 := 0.0
	var spun := 0.0
	var vmax := 0.0
	while t2 < 10.0 and police.pit_count == 0:
		police._spawn_t = 999.0
		police._block_t = 999.0
		# the fleeing driver holds about 16 m/s and keeps straight
		var v := c.linear_velocity.length()
		if v < 16.0:
			Input.action_press("move_fwd")
		else:
			Input.action_release("move_fwd")
		await tree.physics_frame
		t2 += 1.0 / Engine.physics_ticks_per_second
		if OS.has_environment("PITLOG") and int(t2 * 144.0) % 72 == 0:
			var pu: Dictionary = police.units[0] if not police.units.is_empty() else {}
			if not pu.is_empty():
				var pa := Chase.pit_aim(pu.car, c, Chase.pit_side(c))
				print("PIT t=%.1f side=%.0f along=%.1f across=%.1f gap=%.1f v=%.1f cop=%.1f on=%s" % [t2, pa.side, pa.along, pa.across, pa.gap,
					c.linear_velocity.length(), (pu.car as Car).linear_velocity.length(), City.roads.nearest_edge(c.global_position, 25.0, c.global_transform.basis.z)])
	Input.action_release("move_fwd")
	res.pit = police.pit_count
	res.pit_t = snappedf(t2, 0.1)
	for i in 45:
		await tree.physics_frame
		spun = maxf(spun, absf(wrapf(c.global_rotation.y - yaw0, -PI, PI)))
		vmax = maxf(vmax, absf(c.angular_velocity.y))
	res.spun_deg = snappedf(rad_to_deg(spun), 1.0)
	res.yaw_rate = snappedf(vmax, 0.01)
	police.reset()
	police._spawn_t = 0.0
	police._block_t = 0.0
	_leave_car(0.0)
	car = null
	for i in 10:
		await tree.physics_frame
	var ok: bool = res.block and res.strip and res.props == 4 and res.get("spiked", false) and res.top_ratio < 0.6 \
		and res.rim_drop > 0.03 and res.fixed and res.props_gone and res.pit >= 1 and res.spun_deg > 25.0
	print("SPIKETEST ", res, " ok=", ok)


func _home_only() -> void:
	for i in 90:
		await get_tree().physics_frame
	await _home_test()
	get_tree().quit()


func _bank_only() -> void:
	for i in 90:
		await get_tree().physics_frame
	await _bank_test()
	await _heist_test()
	get_tree().quit()


## Development check (godot -- --bustest[=dir]): a bus comes along to a shelter where people wait, pulls in to
## the kerb, opens its doors, the people get on, and it pulls back out into its lane and drives on
func _bus_only(dir: String) -> void:
	var tree := get_tree()
	for i in 90:
		await tree.physics_frame
	var res := {}
	# the shelter nearest the middle of the city
	var st: Dictionary = {}
	var bd := 1e9
	for s in buses.stops:
		var d: float = (s.xf as Transform3D).origin.length()
		if d < bd:
			bd = d
			st = s
	var xf: Transform3D = st.xf
	# far enough along the pavement that people may appear at the shelter (never within 25 m of the player)
	hero.global_position = xf.origin + xf.basis.x * 30.0
	hero.global_position.y = City.walk_y(hero.global_position.x, hero.global_position.z) + 0.2
	hero.reset_physics_interpolation()
	for i in 150:
		await tree.physics_frame
	var b: Buses.Bus = buses.buses[0]
	buses.spawn_at(b, st, 40.0)
	buses._scan = 0.0
	for i in 5:
		await tree.physics_frame
	var waiting := 0
	for r in buses.riders:
		if (r as Buses.Rider).state == "wait" and (r as Buses.Rider).stop == st:
			waiting += 1
	res.waiting = waiting
	var t := 0.0
	var max_pull := 0.0
	var stopped_at := 999.0
	var dwell_seen := false
	var shot := false
	var left_lane := -1.0
	var max_ms := 0.0
	while t < 45.0:
		var t0 := Time.get_ticks_usec()
		await tree.physics_frame
		max_ms = maxf(max_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		t += 1.0 / Engine.physics_ticks_per_second
		max_pull = maxf(max_pull, b.side)
		if not dwell_seen:
			var wn := 0
			for r in buses.riders:
				if (r as Buses.Rider).state == "wait" and (r as Buses.Rider).stop == st:
					wn += 1
			res.waiting = maxi(int(res.waiting), wn)
		if b.dwell > 0.0 and not dwell_seen:
			dwell_seen = true
			stopped_at = snappedf(b.along() - float(st.s) + 2.0, 0.01) if b.edge == int(st.e) else 99.0
			res.kerb_gap = snappedf(b.where.distance_to(Vector3(xf.origin.x, b.where.y, xf.origin.z)) , 0.01)
		if dir != "" and dwell_seen and not shot and b._door_t > 0.98:
			shot = true
			test_cam = true
			var side := xf.basis.x
			cam.global_position = b.where + side * 9.0 + xf.basis.z * 6.0 + Vector3(0, 2.6, 0)
			cam.look_at(b.where + Vector3(0, 1.4, 0), Vector3.UP)
			for i in 20:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/avtobus_bekat.jpg", 0.85)
			cam.global_position = xf.origin - xf.basis.z * 1.5 + side * 7.0 + Vector3(0, 1.7, 0)
			cam.look_at(xf.origin + xf.basis.z * 4.0 - side * 3.0 + Vector3(0, 1.2, 0), Vector3.UP)
			for i in 10:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/avtobus_odamlar.jpg", 0.85)
			cam.global_position = b.where + b.forward() * 6.0 + b.forward().cross(Vector3.UP) * -1.6 + Vector3(0, 1.9, 0)      # (its face: route board and driver)
			cam.look_at(b.where + b.forward() * 2.0 + Vector3(0, 1.6, 0), Vector3.UP)
			for i in 10:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/avtobus_old.jpg", 0.9)
			test_cam = false
		if dwell_seen and b.dwell <= 0.0 and b.side < 0.05 and left_lane < 0.0:
			left_lane = t
	res.dwell = dwell_seen
	res.stopped_at = stopped_at
	res.max_pull = snappedf(max_pull, 0.01)
	var se: RoadNet.Edge = city.net.edges[st.e]
	res.room = snappedf(maxf(0.0, se.width * 0.5 - b.half_width - 0.35 - se.lanes[se.lanes.size() - 1]), 0.01)
	res.opened = buses.opened_n
	res.boarded = buses.boarded_n
	res.back_in_lane = left_lane > 0.0
	res.active = b.active
	res.max_frame_ms = snappedf(max_ms, 0.1)
	var ok: bool = res.waiting >= 1 and res.dwell and absf(stopped_at) < 1.5 and res.max_pull > minf(0.8, float(res.room) * 0.7) and res.opened >= 1 \
		and res.boarded >= 1 and res.back_in_lane
	print("BUSTEST ", res, " ok=", ok)
	tree.quit()


func _chase_only() -> void:
	for i in 90:
		await get_tree().physics_frame
	if OS.get_environment("CHASE_ONLY_SPIKE") == "":
		for k in 3:
			await _chase_test()
	await _spike_pit_test()
	get_tree().quit()


func _arrest_only(shots: String) -> void:
	for i in 90:
		await get_tree().physics_frame
	await _arrest_test(false, shots)
	await _arrest_test(true, shots)
	get_tree().quit()


## one star, standing still on foot (or sitting in a stopped car): the police car pulls up, the officer gets out
## behind the open door with the pistol up, walks in (opens the car door and pulls the hero out), cuffs, lays the hero
## down, and the caption comes; afterwards the hero stands free again
func _arrest_test(in_car: bool, shots := "") -> void:
	var tree := get_tree()
	var snapped_k := {}
	var res := {}
	var road := _street(Vector3(-20, 0, 250), 90.0)
	var p0 := road.origin + Vector3(0, 0.3, 0)
	police.reset()
	if in_car:
		var oc: Car = cars[0]
		oc.global_transform = Transform3D(road.basis, p0 + Vector3(0, 0.3, 0))
		oc.linear_velocity = Vector3.ZERO
		oc.angular_velocity = Vector3.ZERO
		oc.freeze = false
		oc.reset_physics_interpolation()
		hero.global_position = oc.door_point()
		hero.reset_physics_interpolation()
		for i in 5:
			await tree.physics_frame
		_toggle_car()
	else:
		hero.global_position = p0
		hero.reset_physics_interpolation()
	for i in 30:
		await tree.physics_frame
	police.cool_down = 0.0
	police.crime(1)
	var phases := []
	var door_aim := false
	var gun_seen := false
	var pulled := false
	var lay_x := 0.0
	var caption := ""
	var t := 0.0
	var t_caught := 0.0
	var parked_at := {}
	var unit_moved := 0.0
	var dt := 1.0 / Engine.physics_ticks_per_second
	while t < 60.0:
		await tree.physics_frame
		t += dt
		if shots != "" and not police.officers.is_empty():
			# pictures along the way: look from the hero towards the officer (from the side once down)
			var o0: Dictionary = police.arrest.get("o", police.officers[0])
			var to: Vector3 = (o0.node as Node3D).global_position - hero.global_position
			var key: String = o0.get("st", "")
			if not police.arrest.is_empty():
				key = police.arrest.phase
				var f0: Vector3 = police.arrest.get("f0", Vector3(0, 0, 1))
				if key in ["down", "held", "cuff"]:
					to = f0.cross(Vector3.UP) * (1.0 if key != "cuff" else 0.7) + f0 * (0.3 if key != "cuff" else 1.0)
			var side_on := 0.55 if key in ["door", "walk", "open", "pull"] else 0.0
			cam_yaw = lerp_angle(cam_yaw, atan2(-to.x, -to.z) + side_on, 0.2)
			cam_pitch = 0.25 if key in ["down", "held"] else 0.05
			var when := {"door": 1.3, "walk": 2.5, "open": 0.9, "pull": 1.2, "turn": 0.8, "cuff": 1.0, "down": 1.75, "held": 0.6}
			var tk: float = police.arrest.t if not police.arrest.is_empty() else float(o0.get("t", 0.0))
			if when.has(key) and tk >= float(when[key]) and not snapped_k.has(key):
				snapped_k[key] = true
				print("ARRESTSHOT ", key, " cop=", snappedf((o0.node as Node3D).global_position.distance_to(hero.global_position), 0.1),
					" units=", police.units.map(func(u): return snappedf((u.car as Car).global_position.distance_to(hero.global_position), 0.1)),
					" cam=", cam.global_position.snappedf(0.1), " hero=", hero.global_position.snappedf(0.1), " cop_at=", (o0.node as Node3D).global_position.snappedf(0.1))
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [shots, "car" if in_car else "foot", key], 0.88)
		if OS.has_environment("COPLOG") and fmod(t, 2.0) < dt:
			for u in police.units:
				var uc: Car = u.car
				print("COP t=%.0f d=%.0f want=%.0f stuck=%.1f prog=%.0f v=%.1f rev=%.1f out=%s at=%s dir=%s way=%d on=%s" % [t, uc.global_position.distance_to(hero.global_position), u.get("want", 0.0), u.stuck, u.get("prog_t", 0.0), uc.linear_velocity.length(), u.reverse, u.out,
					uc.global_position.snappedf(0.1), uc.global_transform.basis.z.snappedf(0.01), (u.get("way", PackedInt32Array()) as PackedInt32Array).size(), City.roads.nearest_edge(uc.global_position, 60.0, uc.global_transform.basis.z, true)])
				if uc.linear_velocity.length() < 1.5 and not u.out:
					var qs := PhysicsShapeQueryParameters3D.new()
					var bx := BoxShape3D.new()
					bx.size = Vector3(2.6, 1.2, 6.5)
					qs.shape = bx
					qs.transform = uc.global_transform.translated(Vector3(0, 0.75, 0))
					qs.exclude = [uc.get_rid()]
					for h in get_world_3d().direct_space_state.intersect_shape(qs, 8):
						var hb := h.collider as Node3D
						print("   near ", hb.get_class(), " ", hb.name, " ", (hb.get_script().resource_path if hb.get_script() else ""), " at ", uc.to_local(hb.global_position).snappedf(0.1),
							" traffic=", [hb.speed, hb.stuck, hb.siren, hb.permit, hb.claimed, hb.gap, hb.hold] if hb is TrafficCar else [])
		for u in police.units:
			# a police car left standing while its officers are out must stay where they left it
			if u.out and (u.car as Car).linear_velocity.length() < 0.5 and not parked_at.has(u.car):
				parked_at[u.car] = (u.car as Car).global_position
			if parked_at.has(u.car):
				unit_moved = maxf(unit_moved, (u.car as Car).global_position.distance_to(parked_at[u.car]))
		for o in police.officers:
			if o.get("st", "") == "door" and o.gun and (o.gun as Node3D).visible:
				door_aim = true
			if o.gun and (o.gun as Node3D).visible and (o.gun as Node3D).is_visible_in_tree():
				gun_seen = true
		if not police.arrest.is_empty():
			var ph: String = police.arrest.phase
			if phases.is_empty() or phases[-1] != ph:
				phases.append(ph)
				if phases.size() == 1:
					t_caught = t
			if ph == "pull" and car == null:
				pulled = true
			if ph == "held":
				await tree.create_timer(0.0).timeout          # (goes off once every node has had its turn in the frame)
				if police.arrest.get("phase", "") == "held":
					lay_x = maxf(lay_x, absf(hero.model.global_transform.basis.y.normalized().dot(Vector3.UP)))
				caption = hud_big.text
		if hud_big.text.begins_with("QO'LGA"):
			caption = hud_big.text
		if not phases.is_empty() and police.arrest.is_empty() and not hero.hold:
			break
	for i in 30:
		await tree.physics_frame
	res.in_car = in_car
	res.phases = phases
	res.door_aim = door_aim
	res.gun = gun_seen
	if in_car:
		res.pulled = pulled
	res.lay_up = snappedf(lay_x, 0.01)          # 0 when flat on the ground
	res.caption = caption
	res.t = snappedf(t, 0.1)
	res.t_caught = snappedf(t_caught, 0.1)
	res.unit_moved = snappedf(unit_moved, 0.1)
	res.free = not hero.hold and not arrested and car == null and absf(hero.model.rotation.x) < 0.01
	var ok: bool = door_aim and gun_seen and phases.has("turn") and phases.has("cuff") and phases.has("down") \
		and phases.has("held") and lay_x < 0.35 and caption.begins_with("QO'LGA") and res.free and (pulled or not in_car) \
		and unit_moved < 1.5
	print("ARRESTTEST ", res, " ok=", ok)

## Development check (godot -- --wetshots=dir; WET_OLD=1 for the wet roads as before v73): the avenue and the
## crossing in the rain, by day and by night
func _wet_shots(dir: String) -> void:
	var tree := get_tree()
	# Software rendering on a CI runner can take several seconds per frame.
	var quick := OS.get_environment("WETSHOT_QUICK") == "1"
	while _warming:
		await tree.process_frame
	for i in (3 if quick else 60):
		await tree.physics_frame
	# WETSHOT_DRY=1: a clear night looking up at the blocks (v74 lit windows), else rain
	var dry := OS.get_environment("WETSHOT_DRY") == "1"
	# WETSHOT_STORM=1 (v75): a thunderstorm, with a bolt held lit in each picture
	var storm := OS.get_environment("WETSHOT_STORM") == "1"
	weather.set_mode(1 if dry else 3)
	if storm:
		weather._set_state("storm")
	weather._snap()
	var spots := [["bulvar", city.spawn_point, 2.6, -0.05], ["chorraha", city.spawn_point, 0.0, 0.12]]
	if storm:
		# on the road itself next to the crossing, so the player stands in the water and shows in it
		var rp := Vector3(11.0, 0.0, 24.0)
		var k := 0
		while City.on_pavement(rp.x, rp.z) and k < 40:
			rp.x -= 0.5
			k += 1
		rp.x -= 2.0
		spots = [["yol", City.lift(Vector3(rp.x, City.ROAD_Y, rp.z + 6.0)), 0.0, -0.12], ["bulvar", city.spawn_point, 2.6, 0.02],
			["chorraha", city.spawn_point, 0.0, 0.12]]
	if dry:
		spots = [["bulvar", city.spawn_point, 2.6, 0.3], ["chorraha", city.spawn_point, 0.0, 0.35],
			["minora", city.spawn_point, 0.9, 0.3]]
	var vp := get_viewport()
	for t in [["kun", 1], ["tun", 2]]:
		if OS.get_environment("WETSHOT_T") != "" and OS.get_environment("WETSHOT_T") != t[0]:
			continue
		daynight.mode = t[1]
		daynight.apply(true)
		for s in spots:
			hero.global_position = s[1] + Vector3(0, 0.3, 0)
			hero.reset_physics_interpolation()
			cam_yaw = s[2]
			cam_pitch = s[3]
			for i in (5 if quick else 90):
				await tree.process_frame
			weather._apply(true)
			if storm and "fx" in weather and weather.fx and OS.get_environment("RAIN_OLD") != "1":
				var f := -cam.global_transform.basis.z
				f.y = 0.0
				weather.fx.strike(f.normalized().rotated(Vector3.UP, 0.35) * 330.0)
				weather.fx.hold = true
			for i in (3 if quick else 5):
				await tree.process_frame
			vp.get_texture().get_image().save_jpg(dir + "/" + s[0] + "_" + t[0] + ".jpg", 0.85)
			if storm and "fx" in weather and weather.fx:
				weather.fx.hold = false
			print("WETSHOT %s_%s wet=%.2f rain=%.2f night=%.2f tris=%d draws=%d all_draws=%d all_tris=%d" % [s[0], t[0], weather.wet, weather.rain, daynight.night,
				vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
				vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	# Capture the same camera options available in live play.
	if quick and not dry and not storm:
		# Keep the four baseline weather comparisons separate from lens checks.
		var lenses := dir.path_join("lenses")
		if DirAccess.make_dir_recursive_absolute(lenses) != OK:
			tree.quit(1)
			return
		daynight.mode=1
		daynight.apply(true)
		cam_yaw=-0.64
		cam_pitch=0.04
		_set_lens(2)
		for i in 6:await tree.process_frame
		await RenderingServer.frame_post_draw
		var portrait := vp.get_texture().get_image()
		portrait.save_jpg(lenses + "/portrait.jpg",0.97)
		for face_mat in Hero._outfits.values():face_mat.set_shader_parameter("lid_preview",1.0)
		for j in 2:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(lenses+"/eyelids.jpg",0.98)
		for face_mat in Hero._outfits.values():face_mat.set_shader_parameter("lid_preview",-1.0)
		# A valid file can still be badly underexposed. Measure subject
		# coverage and overall brightness in addition to the file uniqueness checks.
		var meter := 0.0
		var samples := 0
		var mask_image := _focus_view.get_texture().get_image()
		var covered := 0
		for y in range(0,portrait.get_height(),8):
			for x in range(0,portrait.get_width(),8):
				meter+=portrait.get_pixel(x,y).get_luminance()
				samples+=1
				if mask_image.get_pixel(int(x*mask_image.get_width()/float(portrait.get_width())),int(y*mask_image.get_height()/float(portrait.get_height()))).a>0.5:covered+=1
		var level:=meter/maxi(samples,1)
		var fraction:=covered/float(maxi(samples,1))
		print("PORTRAIT brightness=",level," coverage=",fraction)
		if level<0.14 or level>0.90 or fraction<0.01 or fraction>0.94:
			push_error("Invalid portrait exposure or subject coverage")
			tree.quit(1)
			return
		_set_lens(1)
		hero.global_position=spots[0][1]+Vector3(0,0.05,0)
		hero.reset_physics_interpolation()
		cam_yaw=2.6
		cam_pitch=0.015
		for i in 6:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(lenses + "/avenue.jpg",0.97)
		if city.bus_stops.is_empty():
			push_error("Missing bus shelter")
			tree.quit(1)
			return
		var stop:Transform3D = city.bus_stops[0]
		for item in city.bus_stops:
			if item.origin.length_squared() < stop.origin.length_squared():
				stop = item
		weather.set_mode(1)
		weather._snap()
		test_cam = true
		hero.global_position = stop * Vector3(-0.8,0.24,0.91)
		hero.reset_physics_interpolation()
		cam.global_position = stop * Vector3(6.28,1.47,3.75)
		cam.look_at(stop * Vector3(0.9,1.37,0.18))
		cam.reset_physics_interpolation()
		for i in 6:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(lenses + "/shelter.jpg",0.97)
		# The kerb and the fronts of the first street, close by.
		var way := _street()
		hero.global_position=way*Vector3(2.6,0.5,3.0)
		hero.reset_physics_interpolation()
		cam.global_position=way*Vector3(-2.4,1.83,7.0)
		cam.look_at(way*Vector3(9.0,2.34,-2.0))
		cam.reset_physics_interpolation()
		for i in 4:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(lenses + "/corner.jpg",0.97)
		var seen := {}
		for shot in ["portrait","avenue","shelter","corner"]:
			var hash_value := FileAccess.get_sha256(lenses.path_join(shot+".jpg"))
			if hash_value.is_empty() or seen.has(hash_value):
				push_error("Missing or duplicate photo: "+shot)
				tree.quit(1)
				return
			seen[hash_value] = true
		_set_lens(0)
		# Use the same in-game high preset available from the settings panel.
		quality=2
		_apply_quality()
		DisplayServer.window_set_size(Vector2i(1600,900))
		for i in 4:await tree.process_frame
		test_cam=false
		var coupe:=Car.create("nissan_350z_2003",-1,Color("1c8a27"))
		if coupe==null:
			tree.quit(1)
			return
		add_child(coupe)
		cars.append(coupe)
		coupe.global_position=way.origin+Vector3(0,0.12,0)
		coupe.rotation.y=way.basis.get_euler().y
		coupe.reset_physics_interpolation()
		_seat_in(coupe)
		_cam_k=1.0
		cam_pitch=0.0
		cam.global_position=coupe.global_position+Vector3(0,2.27,0)-coupe.global_basis.z*5.8
		cam.reset_physics_interpolation()
		_rainy_night()
		for i in 23:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(lenses+"/drive.jpg",0.98)
		coupe.toggle_club()
		hud_layer.hide()
		missions.hide()
		for view_index in [1,2]:
			drive_view=view_index
			for i in 4:await tree.process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png(lenses+"/club%d.png"%view_index)
		daynight.set_mode(1)
		weather.set_mode(2)
		weather._snap()
		for i in 5:await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(lenses+"/overcast.png")
	print("WETSHOTS done")
	tree.quit()


## Development tool (godot -- --bakepano=dir): six 90-degree views of the city from a street crossing, from which
## tools/make_city_pano.py builds the panorama the sky shows in reflections (car paint, glass)
func _bake_pano(dir: String) -> void:
	var tree := get_tree()
	for i in 90:
		await tree.physics_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 768)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var c := Camera3D.new()
	c.fov = 90.0
	c.far = 1500.0
	vp.add_child(c)
	var at := _street().origin + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 400, at.z), Vector3(at.x, -200, at.z))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		at.y = (hit.position as Vector3).y + 1.6
	c.position = at
	hero.global_position = at + Vector3(0, 0, 40)
	var faces := {"px": Vector3(1, 0, 0), "nx": Vector3(-1, 0, 0), "pz": Vector3(0, 0, 1), "nz": Vector3(0, 0, -1),
		"py": Vector3(0, 1, 0), "ny": Vector3(0, -1, 0)}
	for k in faces:
		var d: Vector3 = faces[k]
		var up := Vector3(0, 0, -1) if k == "py" else (Vector3(0, 0, 1) if k == "ny" else Vector3.UP)
		c.look_at(at + d, up)
		c.current = true
		for i in 30:
			await tree.process_frame
		vp.get_texture().get_image().save_png(dir + "/face_%s.png" % k)
	print("BAKEPANO done at ", at)
	tree.quit()


## Development check (godot -- --carshots=dir[,id,id...]): close pictures of city car models parked by the hero
func _car_shots(arg: String) -> void:
	var parts := arg.split(",")
	var dir := parts[0]
	var ids: Array = []
	var dists := [4.0]
	for i in range(1, parts.size()):
		if parts[i].begins_with("q"):
			quality = int(parts[i].substr(1))
			_apply_quality()
		elif parts[i].begins_with("d") and parts[i].substr(1, 1).is_valid_int():
			dists = Array(parts[i].substr(1).split(":")).map(func(x): return float(x))
		else:
			ids.append(parts[i])
	if ids.is_empty():
		ids = ["generic_sedan_1998", "toyota_corolla_2014", "chevrolet_cobalt_2014", "hyundai_tucson_2015", "generic_hatchback_2011", "dacia_duster_2010"]
	var tree := get_tree()
	for i in 60:
		await tree.physics_frame
	var base := hero.global_position
	var fwd := -hero.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP)
	var n := 0
	for id in ids:
		var t := TrafficCar.create(id, Color(0.55, 0.06, 0.08) if n % 2 == 0 else Color(0.85, 0.86, 0.88))
		if t == null:
			print("CARSHOTS missing ", id)
			continue
		add_child(t)
		if OS.get_environment("CREW") == "1":
			Sitter.put(t, id, 0.0, traffic._people[(n * 3 + 1) % traffic._people.size()])
			Sitter.put(t, id, 0.0, traffic._people[(n * 2) % traffic._people.size()], "ride")
		var cp := base + fwd * 9.0
		t.global_transform = Transform3D(Basis.looking_at(side, Vector3.UP), cp)
		hero.global_position = cp - fwd * 25.0
		hero.reset_physics_interpolation()
		var sc := Camera3D.new()
		add_child(sc)
		sc.fov = 50.0
		if OS.get_environment("CARSHOT_HERO") == "1":
			# v70: the player standing beside the car's side, seen from behind by the game's own camera, to show
			# their faint reflection in the doors
			hero.global_position = cp - fwd * 1.6 + side * 0.6 + Vector3(0, 0.2, 0)
			hero.reset_physics_interpolation()
			var to := cp - hero.global_position
			cam_yaw = atan2(-to.x, -to.z) - 0.75
			cam_pitch = -0.12
			for i in 60:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/yonida_%d_%s.jpg" % [n, id], 0.85)
			t.queue_free()
			sc.queue_free()
			n += 1
			continue
		for dd in dists:
			var k: float = dd / 4.0
			sc.global_position = cp - fwd * 4.2 * k - side * 3.4 * minf(k, 1.6) + Vector3(0, 1.35, 0)
			sc.look_at(cp + Vector3(0, 0.6, 0), Vector3.UP)
			sc.fov = 50.0 / maxf(k, 1.0)
			sc.current = true
			for i in 45:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/mashina_%d_%s_%d.jpg" % [n, id, int(dd)], 0.85)
		t.queue_free()
		sc.queue_free()
		n += 1
	print("CARSHOTS done ", n)
	tree.quit()


func _pod_only(dir: String) -> void:
	for i in 90:
		await get_tree().physics_frame
	await _pod_test(dir)
	get_tree().quit()


## the block of flats next door: in through the front door, up the stairs into the neighbours' open flat on the 2nd
## floor, then on up every floor to the roof and out through the stair-house door. dir: save pictures on the way.
func _pod_test(dir: String) -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if pl.kind != "podyezd":
			continue
		var root: Node3D = pl.root
		var P := Interiors.Podyezd
		var res := {}
		police.reset()
		if car:
			_leave_car(0.0)
		hero.global_position = root.to_global(Vector3(0, 0.3, P.D * 0.5 + 4.0))
		hero.reset_physics_interpolation()
		for i in 30:
			await tree.physics_frame
		var snap := func(n: String) -> void:
			if dir == "":
				return
			for i in 20:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/" + n + ".jpg", 0.85)
		if dir != "":
			cam_yaw = root.global_rotation.y
			cam_pitch = -0.12
			await snap.call("podyezd_tashqi")
		var stuck := 0
		var r: Array = P.flat_route(1, 1)
		for i in r.size():
			var t := await _walk_to(root, r[i], 9.0)
			if t >= 9.0:
				stuck += 1
				print("  podyezd stuck at ", i, " goal ", r[i], " at ", root.to_local(hero.global_position).snappedf(0.01))
			if i == 1 and dir != "":
				await snap.call("podyezd_zina")
		var lf := root.to_local(hero.global_position)
		res.flat_y = snappedf(lf.y, 0.01)
		res.in_flat = absf(lf.y - P.lv(1)) < 0.4 and lf.x > 3.3
		if dir != "":
			cam_pitch = 0.1
			await snap.call("podyezd_qoshni_uyi")
		r = P.roof_route(1, 1)
		for i in r.size():
			var t := await _walk_to(root, r[i], 9.0)
			if t >= 9.0:
				stuck += 1
				print("  podyezd stuck at roof ", i, " goal ", r[i], " at ", root.to_local(hero.global_position).snappedf(0.01))
		var lr := root.to_local(hero.global_position)
		res.roof_y = snappedf(lr.y, 0.01)
		res.on_roof = lr.y > P.ROOF - 0.3 and lr.z > P.HOUSE_Z + 0.5
		res.stuck = stuck
		res.opened = 0
		for dr in pl.swing:
			if float(dr.peak) > 0.9:
				res.opened += 1
		if dir != "":
			await _walk_to(root, Vector3(-4.5, P.ROOF, 5.2), 6.0)
			cam_yaw = root.global_rotation.y + 0.75
			cam_pitch = -0.32
			await snap.call("podyezd_tom")
		var ok: bool = res.in_flat and res.on_roof and stuck == 0 and res.opened >= 2
		print("PODTEST ", res, " ok=", ok)
		hero.global_position = root.to_global(Vector3(0, 0.3, P.D * 0.5 + 4.0))
		hero.reset_physics_interpolation()
		return
	print("PODTEST no podyezd ok=false")


## walk the hero on foot towards a point in a building, for up to max_t seconds
func _walk_to(root: Node3D, local_goal: Vector3, max_t: float) -> float:
	var tree := get_tree()
	var goal := root.to_global(local_goal)
	Input.action_press("move_fwd")
	var t := 0.0
	while t < max_t:
		var d := goal - hero.global_position
		d.y = 0.0
		if d.length() < 0.5:
			break
		cam_yaw = atan2(-d.x, -d.z)
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	Input.action_release("move_fwd")
	for i in 10:
		await tree.physics_frame
	return t


## the flat: buy it at the door, the door opens for its owner, walk to the bedroom, sleep till morning
func _home_test() -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if pl.kind != "home":
			continue
		var root: Node3D = pl.root
		var res := {}
		police.reset()
		var money0 := money
		var hours0 := daynight.hours
		interiors.set_home_owned(false)
		money = 10000
		hero.global_position = root.to_global(pl.buy_at + Vector3(0, 0.3, 0.4))
		hero.reset_physics_interpolation()
		for i in 20:
			await tree.physics_frame
		res.locked = interiors.inside(pl, hero.global_position) == false
		res.prompt_buy = interiors.home_prompt(hero.global_position)
		interiors.try_home(hero.global_position)
		res.owned = interiors.home_owned
		res.paid = 10000 - money
		res.sale_hidden = not (pl.sale as Node3D).visible
		res.t_in = snappedf(await _walk_to(root, Vector3(0, 0, 3.0), 8.0), 0.1)
		res.inside = interiors.inside(pl, hero.global_position)
		res.door_deg = int(round(absf(rad_to_deg((pl.door as Node3D).rotation.y))))
		await _walk_to(root, Vector3(-2.4, 0, 1.0), 6.0)
		await _walk_to(root, Vector3(-2.4, 0, -1.6), 6.0)
		await _walk_to(root, pl.bed_at, 6.0)
		var bl := root.to_local(hero.global_position)
		res.at_bed = bl.snappedf(0.1)
		res.prompt_bed = interiors.home_prompt(hero.global_position)
		police.cool_down = 0.0
		police.crime(2)
		daynight.hours = 22.0
		interiors.try_home(hero.global_position)
		res.no_sleep_wanted = daynight.hours > 21.0
		police.reset()
		police.health = 30.0
		interiors.try_home(hero.global_position)
		res.hours = snappedf(daynight.hours, 0.1)
		res.health = police.health
		# sit on the living-room sofa with E, get up again with E
		await _walk_to(root, Vector3(-2.4, 0, -1.6), 6.0)
		await _walk_to(root, Vector3(-2.4, 0, 1.0), 6.0)
		await _walk_to(root, Vector3(-4.8, 0, 1.7), 6.0)
		await _walk_to(root, Vector3(-4.8, 0, 3.6), 6.0)
		res.prompt_sit = interiors.sit_prompt(hero.global_position)
		# the hips' height tells whether the body sat (the captured sit lowers the skeleton, not the model)
		var y_stand := _hips_y()
		var y_body := hero.global_position.y
		interiors.try_sit(hero.global_position)
		await tree.create_timer(1.6).timeout
		res.sat = hero.hold and not interiors.sitting.is_empty()
		res.sit_drop = snappedf(y_stand - _hips_y(), 0.01)
		var sl := root.to_local(hero.global_position)
		res.sit_at = Vector2(sl.x, sl.z).snappedf(0.1)
		interiors.try_sit(hero.global_position)
		# the captured get-up lasts 2.5 s
		await tree.create_timer(3.2).timeout
		res.stood = not hero.hold and interiors.sitting.is_empty()
		await tree.create_timer(0.5).timeout
		# standing again at floor height (the hips themselves sway a little in a live idle)
		res.stand_drop = snappedf(y_body - hero.global_position.y, 0.01)
		# a kitchen chair too
		await _walk_to(root, Vector3(-4.8, 0, 1.7), 6.0)
		await _walk_to(root, Vector3(2.0, 0, 1.7), 6.0)
		await _walk_to(root, Vector3(5.2, 0, 2.75), 6.0)
		res.chair = interiors.try_sit(hero.global_position)
		await tree.create_timer(1.0).timeout
		res.chair_sat = hero.hold
		interiors.stand_up()
		await tree.create_timer(3.2).timeout
		res.chair_up = not hero.hold
		# waking at home: on the bed's edge, up by themselves after a moment
		interiors.wake_at_home()
		await tree.create_timer(0.5).timeout
		res.woke_in = interiors.inside(pl, hero.global_position) and hero.hold
		await tree.create_timer(5.0).timeout
		res.woke_up = not hero.hold and interiors.sitting.is_empty()
		# the garage: the owner's car fits, settles on the floor, the door opens for the owner
		await _walk_to(root, Vector3(-2.4, 0, -1.6), 6.0)
		await _walk_to(root, Vector3(-2.4, 0, 1.0), 6.0)
		await _walk_to(root, Vector3(0, 0, 3.0), 8.0)
		await _walk_to(root, Vector3(0, 0, 8.4), 8.0)
		await _walk_to(root, Vector3(12.4, 0, 8.6), 8.0)
		await tree.create_timer(3.2).timeout
		res.g_at = root.to_local(hero.global_position).snappedf(0.1)
		res.gdoor_deg = int(round(rad_to_deg((pl.gdoor as Node3D).rotation.x)))
		var gc := Car.create("nissan_350z_2003", -1, Color("1c8a27"))
		if gc:
			add_child(gc)
			gc.global_transform = interiors.garage_xf()
			gc.reset_physics_interpolation()
			await tree.create_timer(2.0).timeout
			var gl := root.to_local(gc.global_position)
			res.car_in = gl.snappedf(0.05)
			res.car_ok = gl.x > 11.3 and gl.x < 13.6 and gl.z > 0.0 and gl.z < 5.5 and gl.y > -0.2 and gl.y < 0.6 \
				and gc.linear_velocity.length() < 0.5
			gc.queue_free()
		else:
			res.car_ok = false
		# driving in: the owner's car comes off the road, over the pavement and in through the door as it rises
		var dc := Car.create("nissan_350z_2003", -1, Color("1c8a27"))
		res.drove_in = false
		if dc:
			add_child(dc)
			var din := root.global_transform.basis * Vector3(0, 0, -1)
			var s0 := root.to_global(Vector3(12.45, 0, 18.0))
			# a passing car on the road in front would knock the test car off its line: park the ones close by
			for tc in traffic.cars.duplicate():
				if (tc as Node3D).global_position.distance_to(s0) < 40.0:
					traffic.cars.erase(tc)
					traffic._park_car(tc)
			dc.global_transform = Transform3D(Basis(Vector3.UP, atan2(din.x, din.z)), Vector3(s0.x, police._ground_y(s0) + 0.5, s0.z))
			dc.reset_physics_interpolation()
			_seat_in(dc)
			for i in 30:
				await tree.physics_frame
			Input.action_press("move_fwd")
			var t := 0.0
			while t < 12.0:
				await tree.physics_frame
				t += 1.0 / Engine.physics_ticks_per_second
				if root.to_local(dc.global_position).z < 3.6:
					break
			Input.action_release("move_fwd")
			res.drive_t = snappedf(t, 0.1)
			res.drive_door_deg = int(round(rad_to_deg((pl.gdoor as Node3D).rotation.x)))
			Input.action_press("handbrake")
			for i in 90:
				await tree.physics_frame
			Input.action_release("handbrake")
			var dl := root.to_local(dc.global_position)
			res.drive_in = dl.snappedf(0.05)
			res.drive_dmg = snappedf(dc.damage if "damage" in dc else 0.0, 0.1)
			res.drove_in = dl.z < 5.6 and dl.z > -0.6 and absf(dl.x - 12.45) < 1.3 and dl.y > -0.3 and dl.y < 0.8
			_leave_car(0.0)
			car = null
			for i in 10:
				await tree.physics_frame
			dc.queue_free()
		var ok: bool = res.locked and res.prompt_buy != "" and res.owned and res.paid == interiors.HOME_PRICE and res.sale_hidden \
			and res.inside and res.door_deg > 45 and res.prompt_bed != "" and res.no_sleep_wanted and res.hours < 8.0 \
			and res.health >= 100.0 and res.prompt_sit != "" and res.sat and res.sit_drop > 0.25 and res.stood \
			and absf(res.stand_drop) < 0.06 and res.chair and res.chair_sat and res.chair_up and res.woke_in and res.woke_up \
			and res.gdoor_deg > 70 and res.car_ok and res.drove_in
		print("HOMETEST ", res, " ok=", ok)
		interiors.set_home_owned(false)
		money = money0
		daynight.hours = hours0
		daynight.apply(true)
		return
	print("HOMETEST no home ok=false")


## the bank job: hold-up alarm, drill the vault, walk in through the door, bag the money, lose the police
func _heist_test() -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if not pl.has("heist"):
			continue
		var root: Node3D = pl.root
		var f := float(pl.levels[0]) if pl.has("levels") else 0.0
		var h: Dictionary = pl.heist
		var res := {}
		police.reset()
		police.cool_down = 0.0
		missions._begin("bank")
		hero.global_position = root.to_global(Vector3(6.4, f + 0.3, -6.3))
		hero.reset_physics_interpolation()
		for i in 20:
			await tree.physics_frame
		res.locked = not interiors.try_vault(hero.global_position) or int(h.state) == 0
		pl.robbed = 0.0
		h.state = 1
		h.alarm_t = 150.0
		interiors.robbed.emit("bank", 3000)
		res.stars_holdup = police.stars
		res.prompt = interiors.vault_prompt(hero.global_position)
		interiors.try_vault(hero.global_position)
		res.drilling = int(h.state) == 2 and missions.step == 2
		# the drill jams now and then: E cools it; then the three numbers of the lock, turned with D and picked with E
		var t := 0.0
		var jams := 0
		while int(h.state) == 2 and t < 40.0:
			await tree.physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			if h.jam and float(h.work) <= 0.0:
				jams += 1
				for i in 20:
					await tree.physics_frame
				interiors.try_vault(hero.global_position)
		res.drill_s = snappedf(t, 0.1)
		res.jams = jams
		res.lock = int(h.state) == 5 and missions.objective.contains("shifr")
		res.lock_prompt = interiors.vault_prompt(hero.global_position)
		interiors.try_vault(hero.global_position)
		res.at_dial = h.at_dial and hero.hold
		var picks := 0
		var wrong_tried := false
		t = 0.0
		while int(h.state) == 5 and t < 60.0:
			if not wrong_tried and not h.in_zone:
				interiors.try_vault(hero.global_position)
				wrong_tried = int(h.idx) == 0
			Input.action_press("move_right")
			while not h.in_zone and t < 60.0:
				await tree.physics_frame
				t += 1.0 / Engine.physics_ticks_per_second
			Input.action_release("move_right")
			for i in 6:
				await tree.physics_frame
			if h.in_zone:
				interiors.try_vault(hero.global_position)
				picks += 1
			for i in 10:
				await tree.physics_frame
		Input.action_release("move_right")
		res.picks = picks
		res.open = int(h.state) == 3
		for i in 60:
			await tree.physics_frame
		var la := root.to_local(hero.global_position)
		res.aside = Vector2(la.x - 4.5, la.z + 5.9).length() < 0.4 and not hero.hold
		res.stars_open = police.stars
		for i in 90:
			await tree.physics_frame
		res.door_deg = int(rad_to_deg((h.door as Node3D).rotation.y))
		var walk1 := await _walk_to(root, Vector3(6.4, f, -9.0), 6.0)
		var walk2 := await _walk_to(root, Vector3(4.9, f, -8.95), 6.0)
		var l := root.to_local(hero.global_position)
		res.in_vault = l.z < -7.6
		res.walk = [snappedf(walk1, 0.1), snappedf(walk2, 0.1), l.snappedf(0.1)]
		res.loot_prompt = interiors.vault_prompt(hero.global_position)
		var money0 := money
		interiors.try_vault(hero.global_position)
		res.carried = interiors.carried
		res.bag = interiors._bag != null and interiors._bag.visible
		res.step_loot = missions.step
		for i in 10:
			await tree.physics_frame
		res.not_yet = money == money0
		police.reset()
		for i in 10:
			await tree.physics_frame
		res.paid = money - money0
		res.mission_done = missions.active == ""
		interiors._heist_reset(pl)
		var ok: bool = res.locked and res.stars_holdup >= 2 and res.drilling and res.jams >= 1 and res.lock and res.at_dial \
			and res.picks == 3 and res.aside and res.open and res.stars_open >= 4 \
			and res.door_deg > 80 and res.in_vault and res.carried >= 18000 and res.paid >= 18000 \
			and res.not_yet and res.mission_done and res.step_loot == 4
		print("HEISTTEST ", res, " ok=", ok)
		return
	print("HEISTTEST no bank ok=false")


## the bank: the lift up a floor and up again, then both flights of stairs on foot
func _bank_test() -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if pl.kind != "bank" or not pl.has("levels"):
			continue
		var root: Node3D = pl.root
		var lv: Array = pl.levels
		var ys := []
		hero.global_position = root.to_global(Vector3(0.0, float(lv[0]) + 0.3, -2.0))
		hero.reset_physics_interpolation()
		for i in 30:
			await tree.physics_frame
		var at0 := interiors.lift_at(hero.global_position)
		var lf: Dictionary = pl.lift
		# call it, wait for the doors, walk in, ride up a floor, then up again; note the cabin on the way
		var mids := []
		var shut_seen := false
		interiors.try_lift(hero.global_position)
		for i in 400:
			await tree.physics_frame
			if lf.state == "open":
				break
		hero.global_position = root.to_global(Vector3(0.0, float(lv[0]) + 0.2, 0.2))
		hero.reset_physics_interpolation()
		for k in 2:
			for i in 30:
				await tree.physics_frame
			interiors.try_lift(hero.global_position)
			for i in 900:
				await tree.physics_frame
				if lf.state == "moving":
					mids.append(snappedf((lf.cabin as Node3D).position.y, 0.1))
					if (lf.cdoor as CollisionShape3D).disabled == false:
						shut_seen = true
				if lf.state == "open" and int(lf.level) == k + 1:
					break
			ys.append(snappedf(root.to_local(hero.global_position).y, 0.01))
		# out of the doors onto the third floor
		var outd := root.global_transform.basis * Vector3(0, 0, -1)
		cam_yaw = atan2(-outd.x, -outd.z)
		Input.action_press("move_fwd")
		for i in 90:
			await tree.physics_frame
		Input.action_release("move_fwd")
		var out_l := root.to_local(hero.global_position)
		var walked_out := out_l.z < -1.3 and absf(out_l.y - float(lv[2])) < 0.3
		var rode := mids.size() > 60 and shut_seen
		var lift_ok: bool = absf(float(ys[0]) - float(lv[1])) < 0.2 and absf(float(ys[1]) - float(lv[2])) < 0.2 and walked_out and rode
		var stairs := []
		for leg in [[Vector3(11.1, float(lv[0]) + 0.3, 7.5), Vector3(11.1, 0, -6.0), float(lv[1])],
				[Vector3(-11.1, float(lv[1]) + 0.3, -5.0), Vector3(-11.1, 0, 8.0), float(lv[2])]]:
			hero.global_position = root.to_global(leg[0])
			hero.reset_physics_interpolation()
			for i in 20:
				await tree.physics_frame
			var goal := root.to_global(leg[1])
			Input.action_press("move_fwd")
			var t := 0.0
			while t < 9.0:
				var d := goal - hero.global_position
				d.y = 0.0
				if d.length() < 0.6:
					break
				cam_yaw = atan2(-d.x, -d.z)
				await tree.physics_frame
				t += 1.0 / Engine.physics_ticks_per_second
			Input.action_release("move_fwd")
			for i in 20:
				await tree.physics_frame
			var y := root.to_local(hero.global_position).y
			stairs.append([snappedf(y, 0.01), y > float(leg[2]) - 0.3, snappedf(t, 0.1)])
		print("BANKTEST lift_prompt=", at0, " lift_y=", ys, " rode=", rode, " ride_frames=", mids.size(), " out=", snappedf(out_l.z, 0.1), " lift_ok=", lift_ok, " stairs=", stairs,
			" ok=", lift_ok and stairs[0][1] and stairs[1][1])


## the clothes shop: stand at an outfit, press E, the player wears it, the gun moves to the new hand; then back
func _dress_test() -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if pl.kind != "clothes":
			continue
		var root: Node3D = pl.root
		var lk: Array = pl.looks[4]
		hero.global_position = root.to_global(lk[4] + Vector3(0, 0.3, 0.3))
		hero.reset_physics_interpolation()
		for i in 20:
			await tree.physics_frame
		var m0 := money
		money = 5000
		var at := interiors.outfit_at(hero.global_position)
		var ok: bool = interiors.try_dress(hero.global_position)
		for i in 30:
			await tree.physics_frame
		arsenal.cycle(1)
		for i in 30:
			await tree.physics_frame
		var gun_ok := arsenal._socket != null and arsenal._socket.is_inside_tree() and arsenal._socket.get_child_count() > 0
		print("DRESSTEST outfits=", pl.looks.size(), " at=", at[2] if not at.is_empty() else "-", " dressed=", ok,
			" look=", hero.look, " paid=", 5000 - money, " anim=", hero.loco != null or hero.mm != null, " gun_socket=", gun_ok)
		arsenal.cycle(-1)
		money = m0
		set_look("qahramon")


## a meal in each cafe and restaurant: stand at the counter, press E, health comes back for the price of the food
func _eat_test() -> void:
	var tree := get_tree()
	for pl in interiors.places:
		if not pl.kind in ["cafe", "restaurant"]:
			continue
		var root: Node3D = pl.root
		hero.global_position = root.to_global(pl.counter + Vector3(0, 0.3, 0.6))
		hero.reset_physics_interpolation()
		for i in 20:
			await tree.physics_frame
		var m0 := money
		money = 100
		police.health = 40.0
		var ok: bool = interiors.try_eat(hero.global_position)
		print("EATTEST ", pl.kind, " inside=", interiors.inside(pl, hero.global_position), " ate=", ok, " paid=", 100 - money,
			" health=", police.health)
		money = m0


## the car dealer: stand next to the first car for sale, buy it, and check it became a car the player can drive
func _dealer_test() -> void:
	var tree := get_tree()
	if car != null:
		car.linear_velocity = Vector3.ZERO
		for i in 10:
			await tree.physics_frame
		_leave_car(0.0)
		for i in 120:
			await tree.physics_frame
	var shown: int = dealer._display.size()
	if shown == 0:
		print("DEALERTEST no cars for sale")
		return
	var target: Car = dealer._display[0][0]
	var price: int = int(dealer.STOCK[dealer._display[0][1]][2])
	hero.global_position = target.global_position + target.global_transform.basis.x * 2.2 + Vector3(0, 0.3, 0)
	hero.reset_physics_interpolation()
	for i in 20:
		await tree.physics_frame
	var m0 := money
	money = 3000
	var poor: bool = dealer.try_buy()
	money = 50000
	var ok: bool = dealer.try_buy()
	var paid := 50000 - money
	money = m0
	print("DEALERTEST for_sale=", shown, " poor_bought=", poor, " bought=", ok, " paid=", paid, " price=", price,
		" drivable=", cars.has(target), " frozen=", target.freeze, " owned=", owned_model, " left=", dealer._display.size())
	owned_model = ""


## drives (by placing the car) through the taxi, race and police escape jobs and prints how each ended
func _mission_test() -> void:
	var tree := get_tree()
	if car == null:
		print("MISSIONTEST no car")
		return
	var got := []
	missions.finished.connect(func(title: String, r: int) -> void: got.append([title, r]))
	for kind in ["taxi", "race", "escape"]:
		missions._done_t.clear()
		var st: Dictionary = {}
		for s in missions._starts:
			if s.kind == kind:
				st = s
		await _place_car(st.pos)
		for i in 10:
			await tree.physics_frame
		var began: bool = missions.active == kind
		var stars0: int = police.stars
		var hops := 0
		while missions.active == kind and hops < 12:
			hops += 1
			if kind == "escape":
				police.reset()
			else:
				await _place_car(missions._goal_pos)
			for i in 20:
				await tree.physics_frame
		print("MISSIONTEST ", kind, " began=", began, " stars_at_start=", stars0, " hops=", hops, " still_active=",
			missions.active == kind, " passenger_left=", missions._left_npcs.size())
	print("MISSIONTEST rewards ", got)


func _place_car(p: Vector3) -> void:
	car.global_position = Vector3(p.x, maxf(p.y, City.rise(p)) + 0.8, p.z)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	for i in 4:
		await get_tree().physics_frame


## Development check (godot -- --kerbwalktest, SEED=n): cars in the middle of a parked row, the player on the side away
## from the driver's door: do they get round the car and in, and how long does it take?
func _kerb_walk_test() -> void:
	var tree := get_tree()
	for i in 130:
		await tree.physics_frame
	var overlap := 0
	var tight := 0
	for i in kerb._xf.size():
		for n: int in kerb._around(kerb._xf[i].origin, 9.0):
			if n > i:
				var l := kerb._xf[i].affine_inverse() * kerb._xf[n].origin
				if absf(l.x) < 1.6:
					var g: float = absf(l.z) - kerb._half[kerb._kind[i]] - kerb._half[kerb._kind[n]]
					overlap += int(g < 0.05)
					tight += int(g < 0.7)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 1
	var tried := 0
	var good := 0
	var times := []
	var tries := 0
	while tried < 6 and tries < 4000:
		tries += 1
		var i := rng.randi() % kerb._xf.size()
		var ends := [false, false]
		for n: int in kerb._around(kerb._xf[i].origin, 8.0):
			var l := kerb._xf[i].affine_inverse() * kerb._xf[n].origin
			if n != i and absf(l.x) < 1.6 and absf(l.z) < 6.8:
				ends[int(l.z > 0.0)] = true
		if not (ends[0] and ends[1]) or kerb._gone[i]:
			continue
		hero.global_position = kerb._xf[i] * Vector3(2.4, 0.6, 0)
		hero.velocity = Vector3.ZERO
		hero.reset_physics_interpolation()
		for f in 60:
			await tree.physics_frame
		if not kerb._real.has(i):
			print("KERBWALK place ", i, " is no real car")
			tried += 1
			continue
		var c: Car = kerb._real[i]
		var beside := c.global_transform * Vector3(-(c.half_width + 0.75) * c.side, 0.5, rng.randf_range(-0.8, 0.8))
		# (not where a wall is)
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.36
		q.shape = ball
		q.transform = Transform3D(Basis(), beside + Vector3(0, 0.55, 0))
		q.exclude = [hero.get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		hero.global_position = beside
		hero.velocity = Vector3.ZERO
		hero.reset_physics_interpolation()
		for f in 20:
			await tree.physics_frame
		tried += 1
		_begin_entry()
		var got: Car = _entry.get("car")
		var room: Array = _entry.get("room", [])
		var stuck := 0
		var t := 0.0
		while t < 12.0 and car == null and not _entry.is_empty():
			stuck = maxi(stuck, int(_entry.get("stuck", 0)))
			await tree.physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
		good += int(car != null)
		times.append(snappedf(t, 0.1))
		print("KERBWALK ", kerb.kinds[kerb._kind[i]], " same=", got == c, " in=", car != null, " t=", snappedf(t, 0.1), " stuck=", stuck, " room=", room, " at=", c.global_transform.affine_inverse() * hero.global_position)
		_cancel_entry()
		if car != null:
			_leave_car(0.0)
			car = null
		_exit = {}
	print("KERBWALKTEST places=", kerb._xf.size(), " overlap=", overlap, " tight=", tight, " tried=", tried, " in=", good, " times=", times, " ok=", tried > 0 and good == tried)
	quit_after_enter()


## Development check (godot -- --kerbtest): the cars along the kerbs (KerbCars). Wherever the player goes the nearest ones
## are real, one of them can be taken and driven off, its place stays empty, one that is hit gives way and is dented,
## and what the player leaves far behind goes back to the stock
func _kerb_test() -> void:
	var tree := get_tree()
	for i in 130:
		await tree.physics_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var res := {"places": kerb._xf.size(), "kinds": kerb.kinds.size(), "missing": 0, "seen": 0, "most_real": 0, "off_ground": 0.0}
	var goto := func(p: Vector3) -> void:
		hero.global_position = p + Vector3(0, 0.6, 0)
		hero.velocity = Vector3.ZERO
		hero.reset_physics_interpolation()
	for k in 24:
		var i := rng.randi() % kerb._xf.size()
		goto.call(kerb._xf[i] * Vector3(2.6, 0, 0))
		for f in 90:
			await tree.physics_frame
		res.most_real = maxi(res.most_real, kerb._real.size())
		for n in kerb._around(hero.global_position, 8.0):
			if kerb._gone[n] == 0 and kerb._xf[n].origin.distance_to(hero.global_position) < 5.0:
				res.seen += 1
				if not kerb._real.has(n):
					res.missing += 1
				else:
					res.off_ground = maxf(res.off_ground, absf((kerb._real[n] as Car).global_position.y - kerb._xf[n].origin.y))
	# take the car next to the player and drive it off
	var mine := -1
	for n in kerb._real:
		if mine < 0 or kerb._xf[n].origin.distance_to(hero.global_position) < kerb._xf[mine].origin.distance_to(hero.global_position):
			mine = n
	var c: Car = kerb._real[mine]
	goto.call(c.global_transform * Vector3((c.half_width + 0.9) * c.side, 0, 0))
	for f in 20:
		await tree.physics_frame
	_seat_in(c)
	Input.action_press("move_fwd")
	for f in 150:
		await tree.physics_frame
	Input.action_release("move_fwd")
	res.drove = snappedf(c.global_position.distance_to(kerb._xf[mine].origin), 0.1)
	res.empty = kerb._gone[mine] == 1 and not kerb._real.has(mine)
	# into the back of another one
	var hit := -1
	for n in kerb._xf.size():
		if kerb._gone[n] == 0 and kerb._xf[n].origin.distance_to(c.global_position) > 150.0 and absf(City.slope_at(kerb._xf[n].origin.x, kerb._xf[n].origin.z).length()) < 0.02:
			var clear := true
			for m in kerb._around(kerb._xf[n].origin, 20.0):
				if m != n and kerb._gone[m] == 0 and (kerb._xf[n].affine_inverse() * kerb._xf[m].origin).abs().x < 3.0 and (kerb._xf[n].affine_inverse() * kerb._xf[m].origin).z < 0.0 and (kerb._xf[n].affine_inverse() * kerb._xf[m].origin).z > -20.0:
					clear = false
			if clear:
				hit = n
				break
	var xf := kerb._xf[hit]
	c.global_transform = Transform3D(xf.basis, xf * Vector3(0, 0.25, -14.0))
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	c.reset_physics_interpolation()
	for f in 10:                                   # (it may have been touching another car where it stood)
		await tree.physics_frame
	c.linear_velocity = xf.basis.z * 14.0
	var was: Car = null
	for f in 200:
		if kerb._real.has(hit):
			was = kerb._real[hit]
		await tree.physics_frame
	res.hit = was != null and kerb._gone[hit] == 1
	res.pushed = snappedf(was.global_position.distance_to(xf.origin), 0.1) if was else -1.0
	res.dent = was != null and KerbCars._hurt(was)
	# far away: everything but the player's own car goes back
	_leave_car(0.0)
	car = null
	goto.call(Vector3(-94, City.walk_y(-94, 300), 300))
	for f in 240:
		await tree.physics_frame
	res.back = was != null and not was in kerb._out and not was.visible and not KerbCars._hurt(was)
	var t0 := Time.get_ticks_usec()
	for k in 60:
		kerb.step()
	var t1 := Time.get_ticks_usec()
	kerb._eye = Vector3(-810, 2, 31)
	kerb._way = Vector3(-1, 0, 0)
	for k in 20:
		kerb._show(cam)
	res.step_us = (t1 - t0) / 60
	res.show_us = (Time.get_ticks_usec() - t1) / 20
	res.drawn = kerb.drawn
	res.tris = kerb.tris
	var ok: bool = res.missing == 0 and res.drove > 3.0 and res.empty and res.hit and res.pushed > 0.3 and res.dent and res.back and res.off_ground < 0.4
	print("KERBTEST ", res, " ok=", ok)
	quit_after_enter()


## Development check (godot -- --jamtest): does the traffic keep moving? The player stands at the busy crossings
## (JAM="x,z;x,z") for a while each; prints how many cars there are, how many stand, and for how long at most
func _jam_test() -> void:
	var tree := get_tree()
	for i in 90:
		await tree.physics_frame
	var at := OS.get_environment("JAM") if OS.has_environment("JAM") else "-370,-120;-290,-670;840,-390;11,250"
	var ok := true
	for a in at.split(";"):
		var xz: Array = Array(a.split_floats(","))
		# (on the pavement: nobody drives on while someone stands in the road)
		for k in 400:
			var o := Vector2.from_angle(k * 2.4) * sqrt(k) * 1.6
			if City.kind_at(xz[0] + o.x, xz[1] + o.y) == 2 and City.kind_at(xz[0] + o.x + 1.0, xz[1] + o.y) == 2 and City.kind_at(xz[0] + o.x, xz[1] + o.y + 1.0) == 2 \
					and City.kind_at(xz[0] + o.x - 1.0, xz[1] + o.y) == 2 and City.kind_at(xz[0] + o.x, xz[1] + o.y - 1.0) == 2:
				xz = [xz[0] + o.x, xz[1] + o.y]
				break
		hero.global_position = Vector3(xz[0], City.walk_y(xz[0], xz[1]) + 0.3, xz[1])
		hero.reset_physics_interpolation()
		var worst := 0.0
		var long := {}
		var moved := 0.0
		var n := 0
		for i in 144 * 75:
			await tree.physics_frame
			if i % 144 == 0:
				for t: TrafficCar in traffic.cars:
					worst = maxf(worst, t.stuck)
					moved += t.speed
					n += 1
					if t.stuck > 50.0:
						long[t.get_instance_id()] = traffic.why(t)
					if t.stuck > 30.0 and i % 720 == 0 and OS.get_environment("JAMLOG") == "1":
						print("JAMLOG ", i / 144, " ", traffic.why(t))
		print("JAMTEST at ", a, " me=", hero.global_position.snappedf(0.1), " cars=", traffic.cars.size(), " mean_speed=", snappedf(moved / maxf(n, 1), 0.1), " longest_stand=", snappedf(worst, 0.1), " over_50s=", long.size(), "\n     ", "\n     ".join(long.values().slice(0, 9)))
		ok = ok and long.size() < 3
	print("JAMTEST ok=", ok)
	tree.quit()


func _repair_only() -> void:
	for i in 60:
		await get_tree().physics_frame
	await _repair_test()
	get_tree().quit()


func _repair_test() -> void:
	var tree := get_tree()
	if car == null:
		for pc in cars:
			if pc.driver == null and pc.linear_velocity.length() < 0.5:
				hero.global_position = pc.door_point() + Vector3(0, 0.4, 0)
				hero.reset_physics_interpolation()
				await tree.physics_frame
				_toggle_car()
				break
	if car == null:
		print("REPAIRTEST no car")
		return
	for k in 4:
		car.hit(14.0)
	var smoke := car._smoke != null and car._smoke.emitting
	var dmg := car.damage
	var m0 := money
	var rp: Vector3 = city.repair_spots[0]
	car.global_position = rp + Vector3(0, 1.0, 0)
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	for i in 90:
		await tree.physics_frame
	print("REPAIRTEST marker=", missions._repairs[0].snappedf(0.1), " car=", car.global_position.snapped(Vector3.ONE * 0.1), " v=", snappedf(car.linear_velocity.length(), 0.1), " stars=", police.stars,
		" money=", money, " wait=", snappedf(missions._fix_t, 0.1))
	print("REPAIRTEST damage=", snappedf(dmg, 0.01), " smoke=", smoke, " after=", snappedf(car.damage, 0.01), " paid=", m0 - money,
		" hud=", hud_car_hp.text)
	# engine upgrades at the same marker, once the workshop is free again: three presses of E with money to spare
	for i in 420:
		await tree.physics_frame
	var m1 := money
	money = 20000
	for k in 4:
		for i in 10:
			await tree.physics_frame
		missions.buy_engine()
	var lv := engine_level
	var spent := 20000 - money
	money = m1
	engine_level = 0
	# how much faster a fully tuned car gets going: 1.5 s from rest on the level street downtown, untuned then tuned
	var got: Array = []
	for t in [0, 3]:
		var c := Car.create("dacia_duster_2010")
		add_child(c)
		c.global_transform = _street().translated(Vector3(0, 0.7, 0))
		c.reset_physics_interpolation()
		c.tune = t
		for i in 30:
			c.drive(1.0 / 60.0, 0.0, 0.0, false)
			await tree.physics_frame
		for i in 90:
			c.drive(1.0 / 60.0, 1.0, 0.0, false)
			await tree.physics_frame
		got.append(snappedf(c.speed_kmh(), 0.1))
		c.queue_free()
	print("UPGRADETEST level=", lv, " spent=", spent, " kmh_after_1.5s=", got)


## one way of getting into a car: side 1 starts by the door, -1 on the far side, 0 next to a car from the traffic
## Development check (godot -- --carentrytest, AT="x,z"): only the getting into cars of the test above, there
func _car_entry_only() -> void:
	for i in 130:
		await get_tree().physics_frame
	if OS.get_environment("AT") == "showroom":
		for pl in interiors.places:
			if pl.kind == "showroom":
				hero.global_position = (pl.root as Node3D).to_global(Vector3(-3.0, 0.3, 2.1))
		hero.reset_physics_interpolation()
		for i in 60:
			await get_tree().physics_frame
	elif OS.has_environment("AT"):
		var xz := OS.get_environment("AT").split_floats(",")
		hero.global_position = Vector3(xz[0], City.walk_y(xz[0], xz[1]) + 0.3, xz[1])
		hero.reset_physics_interpolation()
		for i in 60:
			await get_tree().physics_frame
	await _car_entry_test("near_door", 1, false)
	await _car_entry_test("far_side_holding_w", -1, true)
	await _car_entry_test("jack", 0, true)
	quit_after_enter()


func _car_entry_test(label: String, side: int, hold_w: bool) -> void:
	var tree := get_tree()
	if car != null:
		_leave_car(0.0)
		car = null
	var c: Car = null
	if side == 0:
		# one that stands or crawls: the others are gone before anybody reaches the door
		var slow: TrafficCar = null
		for n in 600:
			for tc: TrafficCar in traffic.cars:
				if tc.visible and not tc.has_meta("bus") and tc.speed < 0.5:
					slow = tc
			if slow:
				break
			await tree.physics_frame
		if slow:
			hero.global_position = slow.global_position + slow.global_transform.basis.x * 2.2 + Vector3(0, 0.6, 0)
	else:
		var best := 1e9
		# (the stock of the cars along the kerbs waits out of sight: first to where one of them stands)
		if kerb and not cars.any(func(q: Car) -> bool: return q.visible and q.driver == null and q.global_position.distance_to(hero.global_position) < 60.0):
			var near := -1
			for i in kerb._xf.size():
				if kerb._gone[i] == 0 and (near < 0 or kerb._xf[i].origin.distance_to(hero.global_position) < kerb._xf[near].origin.distance_to(hero.global_position)):
					near = i
			hero.global_position = kerb._xf[near] * Vector3(2.6, 0.6, 0)
			hero.reset_physics_interpolation()
			for i in 60:
				await tree.physics_frame
		for pc in cars:
			if pc.visible and pc.driver == null and pc != car and pc.linear_velocity.length() < 0.5:
				var dd := pc.global_position.distance_to(hero.global_position)
				if dd < best:
					best = dd
					c = pc
		if c == null:
			print("CARTEST ", label, " no parked car")
			return
		hero.global_position = c.global_transform * Vector3((c.half_width + 2.5) * side, 0.6, 0.0)
	hero.reset_physics_interpolation()
	for i in 20:
		await tree.physics_frame
	if hold_w:
		Input.action_press("move_fwd")
	_begin_entry()
	var started := not _entry.is_empty()
	var t := 0.0
	while t < 9.0 and car == null:
		if OS.has_environment("ENTRYLOG") and int(t * 60.0) % 30 == 0 and _entry.has("car"):
			print("ENTRY t=", snappedf(t, 0.1), " ", _entry.phase, " hero=", ((_entry.car as Car).global_transform.affine_inverse() * hero.global_position).snappedf(0.01),
				" door=", ((_entry.car as Car).global_transform.affine_inverse() * (_entry.car as Car).door_point()).snappedf(0.01), " end=", _entry.end, " stuck=", _entry.get("stuck", 0), " room=", _entry.room)
		await tree.physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	Input.action_release("move_fwd")
	var in_car := car != null
	var speed := 0.0
	if in_car:
		Input.action_press("move_fwd")
		for i in 180:
			await tree.physics_frame
		if car != null:
			speed = car.linear_velocity.length()
		Input.action_release("move_fwd")
	print("CARTEST ", label, " started=", started, " in_car=", in_car, " t=", snappedf(t, 0.1), " speed=", snappedf(speed, 0.1),
		" phase=", _entry.get("phase", "-"), " exit=", not _exit.is_empty(), " aiming=", arsenal.aiming, " at=", hero.global_position.snappedf(0.1), " drivers=", drivers.map(func(d): return d.mood))
	_cancel_entry()
	if car != null:
		_leave_car(0.0)
		car = null
	for i in 10:
		await tree.physics_frame


func quit_after_enter() -> void:
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


## Development check (godot -- --hitch): drives through the city and lists the frames that took much longer than
## the usual one. An average FPS hides these, and they are what a player feels as stutter.
func _hitch() -> void:
	var tree := get_tree()
	for i in 60:
		await tree.process_frame
	if OS.get_environment("HITCH_MODE") == "census":
		_census()
		return
	var shoot := OS.get_environment("HITCH_MODE") == "shoot"
	_prof_on = true
	prof.clear()
	var _tc0: int = traffic.us_cars
	var _tp0: int = traffic.us_peds
	if OS.get_environment("HITCH_MODE") == "jack":
		for k in 4:
			var t: TrafficCar = null
			for tc in traffic.cars:
				if (tc as Node3D).visible:
					t = tc
					break
			var t0 := Time.get_ticks_usec()
			var pc := Car.create(t.model_id, -1, t.paint)
			var t1 := Time.get_ticks_usec()
			add_child(pc)
			var t2 := Time.get_ticks_usec()
			var d := JackedDriver.new()
			add_child(d)
			d.start(self, pc, traffic._people[k % traffic._people.size()])
			var t3 := Time.get_ticks_usec()
			print("HITCH jack create_ms=", (t1 - t0) / 1000.0, " add_ms=", (t2 - t1) / 1000.0, " driver_ms=", (t3 - t2) / 1000.0, " model=", t.model_id)
			await tree.process_frame
			var t4 := Time.get_ticks_usec()
			print("HITCH jack next_frame_ms=", (t4 - t3) / 1000.0)
			pc.queue_free(); d.queue_free()
			await tree.process_frame
		var tp := Time.get_ticks_usec()
		police._spawn_unit()
		print("HITCH police_spawn_ms=", (Time.get_ticks_usec() - tp) / 1000.0)
		tree.quit()
		return
	var walk := OS.get_environment("HITCH_MODE") == "walk"
	if shoot:
		arsenal.select(2)
		arsenal.force_aim = true
		police.crime(3)
	elif walk:
		# on foot: walk and run while the camera keeps turning, as when the player starts walking with the mouse
		Input.action_press("move_fwd")
	else:
		var c := _nearest_car(hero.global_position, 999.0)
		hero.global_position = c.door_point()
		hero.reset_physics_interpolation()
		_toggle_car()
		Input.action_press("move_fwd")
	var times: PackedFloat32Array = []
	var marks: Array[String] = []
	var last := Time.get_ticks_usec()
	var n := int(OS.get_environment("HITCH_FRAMES")) if OS.get_environment("HITCH_FRAMES") != "" else 900
	for i in n:
		if shoot:
			# bursts of fire while turning round, so police come and officers step out
			arsenal.force_fire = (i % 120) < 50
			cam_yaw += 0.012
			var u0: int = police.units.size() + police.officers.size() * 100
			await tree.process_frame
			var now0 := Time.get_ticks_usec()
			times.append((now0 - last) / 1000.0)
			_hp += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			_hph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			var u1: int = police.units.size() + police.officers.size() * 100
			marks.append(("police " if u1 != u0 else "") + ("fire " if arsenal.force_fire else ""))
			last = now0
			continue
		if walk:
			cam_yaw += 0.03 * sin(i * 0.02) + 0.01
			cam_pitch = clampf(0.25 * sin(i * 0.013), -1.2, 0.6)
			if (i / 200) % 2 == 1:
				Input.action_press("sprint")
			else:
				Input.action_release("sprint")
		# steer now and then so the drive turns corners and passes new streets
		var phase := (i / 90) % 6 if not walk else 0
		Input.action_release("move_left"); Input.action_release("move_right")
		if phase == 2:
			Input.action_press("move_left")
		elif phase == 5:
			Input.action_press("move_right")
		if car and car.linear_velocity.length() < 1.0 and i % 120 == 60:
			car.global_position += Vector3(0, 1.0, 0)
			car.global_transform.basis = Basis(Vector3.UP, randf() * TAU)
			car.reset_physics_interpolation()
		var sky0 := DayNight.sky_updates
		var cars0 := cars.size()
		var drv0 := drivers.size()
		var prof0 := prof.duplicate()
		var tu0: int = traffic.us_cars + traffic.us_peds
		await tree.process_frame
		var top := ""
		var topv := 0
		for pk2 in prof:
			var dv: int = int(prof[pk2]) - int(prof0.get(pk2, 0))
			if dv > topv:
				topv = dv
				top = pk2
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		_hp += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		_hph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		marks.append(("sky " if DayNight.sky_updates != sky0 else "") + ("quality " if _hitch_q else "") + ("new-car " if cars.size() != cars0 else "") + ("driver " if drivers.size() != drv0 else "") + "top=%s %.1fms dmg=%.2f v=%.1f" % [top, topv / 1000.0, car.damage if car else 0.0, car.linear_velocity.length() if car else 0.0])
		_hitch_q = false
		last = now
	Input.action_release("move_fwd")
	var sorted := times.duplicate()
	sorted.sort()
	var med := sorted[sorted.size() / 2]
	var p99 := sorted[int(sorted.size() * 0.99)]
	var spikes := 0
	for i in times.size():
		if times[i] > med * 1.8 and times[i] > med + 8.0:
			spikes += 1
			print("HITCH frame=", i, " ms=", snappedf(times[i], 0.1), " median=", snappedf(med, 0.1), " ", marks[i])
	print("HITCH cpu process_ms=", snappedf(_hp / n, 0.01), " physics_ms=", snappedf(_hph / n, 0.01),
		" objects=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " bodies=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		" pairs=", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), " islands=", Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT))
	if shoot:
		print("HITCH shoot stars=", police.stars, " units=", police.units.size(), " officers=", police.officers.size(), " ammo=", arsenal.loaded, arsenal.spare)
	prof["traffic: cars"] = traffic.us_cars - _tc0
	prof["traffic: people"] = traffic.us_peds - _tp0
	var pk: Array = prof.keys()
	pk.sort_custom(func(a, b): return prof[a] > prof[b])
	for k in pk:
		print("HITCH part %-18s %.3f ms/frame" % [k, prof[k] / 1000.0 / n])
	print("HITCH summary frames=", times.size(), " median_ms=", snappedf(med, 0.1), " p99_ms=", snappedf(p99, 0.1),
		" worst_ms=", snappedf(sorted[-1], 0.1), " spikes=", spikes, " sky_updates=", DayNight.sky_updates)
	tree.quit()


## Development check (godot -- --measure): how much the GPU is asked to draw at two busy spots, for every
## graphics level with and without shadows. Draws, objects and triangles of the camera pass and the shadow pass.
func _measure() -> void:
	var tree := get_tree()
	for i in 30:
		await tree.process_frame
	var vp := get_viewport()
	_tri_budget(Vector3(11.0, 0.18, 24.0))
	var hide_tris := OS.get_environment("MEASURE_HIDE").to_int()
	if hide_tris > 0:
		var hstack: Array = [city]
		while not hstack.is_empty():
			var hn: Node = hstack.pop_back()
			hstack.append_array(hn.get_children())
			if hn is MultiMeshInstance3D and (hn as MultiMeshInstance3D).multimesh != null and (hn as MultiMeshInstance3D).multimesh.mesh != null:
				var hm := (hn as MultiMeshInstance3D).multimesh.mesh
				var ht := 0
				for si in hm.get_surface_count():
					var ha := hm.surface_get_arrays(si)
					var hidx = ha[Mesh.ARRAY_INDEX]
					ht += (hidx.size() if hidx != null and hidx.size() > 0 else (ha[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
				if ht == hide_tris:
					(hn as Node3D).visible = false
					print("HIDDEN ", hm.resource_name, " ", hm.get_aabb().size)
	var spots := [["corner", city.spawn_point, 0.0, 0.12], ["avenue", city.spawn_point, 2.6, -0.05]]
	if OS.get_environment("MEASURE_DRAWS") != "":
		await _measure_draws()
		return
	if OS.get_environment("MEASURE_SPLIT") != "":
		await _measure_split(spots)
		return
	var only := OS.get_environment("MEASURE_Q").split(",", false)
	for s in spots:
		hero.global_position = s[1]
		hero.reset_physics_interpolation()
		cam_yaw = s[2]
		cam_pitch = s[3]
		for q in QUALITY_NAMES.size():
			if not only.is_empty() and not only.has(str(q)):
				continue
			for sh in [false, true]:
				quality = q
				shadows = sh
				_apply_quality()
				for i in 8:
					await tree.process_frame
				var t0 := Time.get_ticks_usec()
				for i in 4:
					await tree.process_frame
				var ms := (Time.get_ticks_usec() - t0) / 4000.0
				print("MEASURE %s q=%d shadows=%s | cam draws=%d objs=%d tris=%d | shadow draws=%d objs=%d tris=%d | total draws=%d | %.0f ms/frame (software GPU)" % [s[0], q, sh,
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
					vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ms])
	tree.quit()


## A new user choice gets a clean measurement window and picture.
func _reset_picture_governor() -> void:
	_fps_t = 0.0
	_fps_acc = 0.0
	_fps_n = 0
	_rough = 0
	_pace_was = 0.0
	_pace_from = 0
	_pace_set = _plain
	_back_t = 0
	_back_left = 3
	_gov_hold = 15.0


## In automatic mode: adapt a slow PC and display every adjustment.
func _governor(dt: float) -> void:
	_note_t -= dt
	if _note_t > 0.0:
		hud_hint.text = _note
		# The normal control hint may have faded out; the adjustment itself
		# must always be visible, not only written to the console.
		if _p_hint:
			_p_hint.visible = true
			_p_hint.modulate.a = clampf(_note_t, 0.0, 1.0)
	if not adaptive_graphics or _test_mode or _warming:
		return
	if _gov_hold > 0.0:
		_gov_hold -= dt
		return
	var sample := GraphicsPace.sample_time(dt)
	_fps_t += sample
	if _fps_t < 0.0:
		return
	_fps_acc += sample
	_fps_n += 1
	if _fps_t < GraphicsPace.WINDOW:
		return
	var avg := GraphicsPace.rate(_fps_n, _fps_acc)
	_fps_t = 0.0
	_fps_acc = 0.0
	_fps_n = 0
	if _light() and not (avg < 26.0 and shadows and not _shadows_user) and (_keep_pace(avg) or _pace_back(avg)):
		return
	# a computer with a graphics card starts on "Ultra" (v146): it keeps that only while it runs it smoothly
	var least := 48.0 if quality >= 3 and not _light() else 26.0
	if avg >= least and not (OS.get_cmdline_user_args().has("--govtest") and _note_t <= 0.0 and quality > 0):
		return
	# The user selected automatic adaptation, and is told every adjustment.
	# preferred_quality stays on disk, so a busy session cannot permanently
	# turn an Ultra preset into Past for the next launch.
	if shadows and not _shadows_user and avg < 26.0:
		shadows = false
		_note = "Kompyuter sekin: soyalar o'chirildi (Esc menyusida qaytarish mumkin)"
	elif quality > 0:
		quality -= 1
		_note = "Kompyuter sekin: grafika %s darajasiga tushirildi" % QUALITY_NAMES[quality]
	else:
		return
	_note_t = 5.0
	_regraphics()


## The light renderer's picture (v115): the best first; one step down while the game runs slowly and the step before
## really helped. Where the processor is what takes the time the picture goes back up and stays.
func _keep_pace(avg: float) -> bool:
	if _pace_set:
		return false
	var to := _rough
	if _pace_was <= 0.0 or avg >= _pace_was * 1.06:
		_pace_was = 0.0
		if to < _fine.size() - 1 and avg < (_pace_fine if to == 0 else _pace_size):
			_pace_from = to
			_pace_was = avg
			to += 1
	elif _pace_from < to - 1 or not (_fine[_pace_from][1] and not _fine[to][1]):
		to = _pace_from
		_pace_was = 0.0
		_pace_set = true
	else:
		to += 1             # one sample a point is no quicker here at a larger size; the smallest may still be
	if to == _rough:
		return false
	_rough = to
	_fit_picture(_rough)
	_picture_notice()
	_gov_hold = 1.0
	print("GOVERNOR picture %d%% samples=%d at %.0f fps" % [roundi(_fine[_rough][0] * 100.0), 1 << int(_fine[_rough][1]), avg])
	return true


## the picture came down in a busy place and the game has been smooth since: the better picture is tried again, a few
## times at most. If it is too much after all, _keep_pace takes it back.
const PACE_EASY := 55.0
var _back_left := 3
var _back_t := 0


func _pace_back(avg: float) -> bool:
	if _rough == 0 or _plain or _back_left <= 0 or avg < PACE_EASY:
		_back_t = 0
		return false
	_back_t += 1
	if _back_t < 4:                 # twenty seconds without a slow stretch
		return false
	_back_t = 0
	_back_left -= 1
	_rough -= 1
	_pace_set = false
	_pace_was = 0.0
	_fit_picture(_rough)
	_picture_notice()
	_gov_hold = 1.0
	print("GOVERNOR picture back to %d%% samples=%d at %.0f fps" % [roundi(_fine[_rough][0] * 100.0), 1 << int(_fine[_rough][1]), avg])
	return true


## Report dynamic resolution and anti-aliasing where the player can see them.
func _picture_notice() -> void:
	if not _warming:
		_note = "Avtomatik grafika · " + GraphicsPace.label(get_viewport().scaling_3d_scale, get_viewport().msaa_3d) + " (Esc: boshqarish)"
		_note_t = 5.0
		if menu and menu.visible:
			_refresh_menu()


## step -1: the settled one, or behind a loading cover a small plain picture.
func _fit_picture(step := -1) -> void:
	var vp := get_viewport()
	var cover := step < 0 and _warming
	var fine: Array = PLAIN if _plain else _fine[_rough if step < 0 else step]
	if not adaptive_graphics:
		fine = GraphicsPace.fixed_compatibility(quality, _plain)
		if Phone.on():
			fine = Phone.FINE[0 if quality >= 1 else 1]
	vp.scaling_3d_scale = 0.5 if cover else fine[0]
	if cover or not fine[1]:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	else:
		vp.msaa_3d = fine[1] if quality <= 1 else Viewport.MSAA_4X
	var finish := (_standard_mat if photo_lens == 2 else (_sharpen.material if _sharpen else null)) as ShaderMaterial
	if finish:
		# a picture drawn smaller with two samples a point is soft enough at its edges once it is stretched
		finish.set_shader_parameter("smooth_edges", not _plain and (cover or not fine[1] or fine[0] >= 1.0))


## no graphics chip at all: the processor draws the picture
static func _software(nm: String) -> bool:
	nm = nm.to_lower()
	for soft in ["llvmpipe", "softpipe", "swiftshader", "basic render"]:
		if soft in nm:
			return true
	return false


func _regraphics() -> void:
	_warming = true
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var lb := Label.new()
	lb.text = "Grafika moslashtirilmoqda..."
	lb.add_theme_font_size_override("font_size", 26)
	lb.set_anchors_preset(Control.PRESET_CENTER)
	layer.add_child(lb)
	var was_paused := get_tree().paused
	get_tree().paused = true
	_apply_quality()
	await get_tree().process_frame
	await _spin_warm()
	get_tree().paused = was_paused
	layer.queue_free()
	_warming = false
	if _light():
		_fit_picture()
	_gov_hold = 20.0
	print("GOVERNOR shadows=%s quality=%d" % [shadows, quality])


# ---------------------------------------------------------------- renderer choice
## The game starts on the light OpenGL renderer, which runs on built-in (integrated) graphics and old drivers.
## On a PC with a real graphics card it switches itself once to the full Forward+ renderer (shadows, SSR, GI).
## The choice is kept in settings and in override.cfg next to the .exe, so later starts open straight in it.
static func _light() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _has_graphics_card() -> bool:
	var nm := (RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()).to_lower()
	if _virtual_gpu(nm):
		return false
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return true
	for k in ["geforce", "rtx", "gtx", "quadro", "radeon rx", "radeon pro", "arc a", "arc b"]:
		if nm.contains(k):
			return true
	return false


func _save_renderer(m: String, drv := "") -> void:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("gfx2", "renderer", m)
	cf.set_value("gfx2", "driver", drv)
	cf.save("user://settings.cfg")


## A graphics chip seen through a virtual machine or drawn by the processor: the Linux on a Chromebook (Crostini)
## passes the chip through "virgl"/"virtio"/"venus", and llvmpipe/SwiftShader draw in software. None of them can
## carry the full renderer, whatever real card the name mentions.
static func _virtual_gpu(nm: String) -> bool:
	for k in ["virgl", "virtio", "venus", "llvmpipe", "softpipe", "swiftshader", "lavapipe"]:
		if nm.contains(k):
			return true
	return false


static func _is_intel_igpu() -> bool:
	var nm := (RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()).to_lower()
	return nm.contains("intel") and not nm.contains("arc")


## On Windows the light renderer can talk to the graphics chip two ways: through its OpenGL driver ("opengl3"),
## or through DirectX by way of ANGLE ("opengl3_angle"). Intel's OpenGL drivers on Windows are known to stall and
## freeze, so built-in Intel graphics get DirectX.
static func _default_driver(m: String) -> String:
	if m != "gl_compatibility" or OS.get_name() != "Windows":
		return ""
	return "opengl3_angle" if _is_intel_igpu() else "opengl3"


## Which renderer and driver to start with, from the saved choice and the graphics chip. The full renderer (Forward+,
## Vulkan) needs a real graphics card: on built-in graphics (Intel UHD and the like) it loses the device under this
## city and the game dies, so there it is never used, whatever was saved. On Windows the light renderer goes through
## DirectX (ANGLE) on Intel, whose OpenGL drivers stall. Checked by the self-test on every build.
static func renderer_for(saved: String, saved_drv: String, adapter: String, discrete: bool, windows: bool) -> Array:
	var nm := adapter.to_lower()
	var intel := nm.contains("intel") and not nm.contains("arc")
	var card := discrete
	for k in ["geforce", "rtx", "gtx", "quadro", "radeon rx", "radeon pro", "arc a", "arc b"]:
		card = card or nm.contains(k)
	if _virtual_gpu(nm):
		card = false      # Chromebook Linux and software drawing: the light renderer only
	var m := saved
	var d := saved_drv
	if m == "":
		m = "forward_plus" if card else "gl_compatibility"
	if m == "forward_plus" and (intel or not card):
		m = "gl_compatibility"
		d = ""
	if m != "gl_compatibility":
		return [m, ""]
	if not windows:
		return [m, ""]
	if d == "":
		d = "opengl3_angle" if intel else "opengl3"
	return [m, d]


## the renderer choice for the chips people play on; prints RENDERTEST and false when one is wrong
static func renderer_test() -> bool:
	var cases := [
		# saved, saved driver, chip, discrete, windows -> renderer, driver
		["forward_plus", "", "Intel Intel(R) UHD Graphics", false, true, "gl_compatibility", "opengl3_angle"],
		["", "", "Intel Intel(R) UHD Graphics", false, true, "gl_compatibility", "opengl3_angle"],
		["forward_plus", "", "Intel Intel(R) Iris(R) Xe Graphics", false, true, "gl_compatibility", "opengl3_angle"],
		["gl_compatibility", "opengl3", "Intel Intel(R) UHD Graphics 620", false, true, "gl_compatibility", "opengl3"],
		["forward_plus", "", "AMD Radeon(TM) Graphics", false, true, "gl_compatibility", "opengl3"],
		["", "", "NVIDIA NVIDIA GeForce GTX 1650", true, true, "forward_plus", ""],
		["forward_plus", "", "NVIDIA NVIDIA GeForce RTX 3060", true, true, "forward_plus", ""],
		["forward_plus", "", "Intel Intel(R) Arc(TM) A750 Graphics", true, true, "forward_plus", ""],
		["forward_plus", "", "Mesa llvmpipe", false, false, "gl_compatibility", ""],
		# Chromebook Linux (Crostini): the chip comes through virgl, never the full renderer
		["", "", "Red Hat virgl (Mesa Intel(R) UHD Graphics 600 (GLK 2))", false, false, "gl_compatibility", ""],
		["forward_plus", "", "Mesa virgl", false, false, "gl_compatibility", ""],
		["forward_plus", "", "Red Hat virgl (NVIDIA GeForce GTX 1650)", true, false, "gl_compatibility", ""],
		["", "", "Mesa Intel(R) UHD Graphics 620 (KBL GT2)", false, false, "gl_compatibility", ""],
	]
	var ok := true
	for c in cases:
		var r := renderer_for(c[0], c[1], c[2], c[3], c[4])
		if r[0] != c[5] or r[1] != c[6]:
			ok = false
			print("RENDERTEST WRONG ", c, " -> ", r)
	print("RENDERTEST ok=", ok, " cases=", cases.size())
	return ok


## true when the game is being restarted in the other renderer
func _pick_renderer() -> bool:
	if _test_mode or not _shipped() or OS.has_feature("mobile"):
		return false     # a phone keeps the light renderer and cannot start itself again
	var sc := ConfigFile.new()
	if sc.load("user://safe.cfg") == OK and String(sc.get_value("safe", "note", "")) != "":
		_heal_note = String(sc.get_value("safe", "note", ""))
		sc.set_value("safe", "note", "")
		sc.save("user://safe.cfg")
	var cf := ConfigFile.new()
	var want := ""
	var want_drv := ""
	if cf.load("user://settings.cfg") == OK:
		want = String(cf.get_value("gfx2", "renderer", ""))
		want_drv = String(cf.get_value("gfx2", "driver", ""))
	var first := want == ""
	var adapter := RenderingServer.get_video_adapter_vendor() + " " + RenderingServer.get_video_adapter_name()
	var discrete := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	var pick := renderer_for(want, want_drv, adapter, discrete, OS.get_name() == "Windows")
	if pick[0] == "gl_compatibility" and (first or want == "forward_plus"):
		# the light renderer chosen for this PC, or forced on it: keep the city light enough for built-in graphics
		cf.load("user://settings.cfg")
		if first or bool(cf.get_value("gfx2", "automatic", true)):
			cf.set_value("gfx2", "quality", 0 if first else mini(int(cf.get_value("gfx2", "quality", 1)), 1))
			if not first:
				cf.set_value("gfx2", "shadows", false)
		# A locked preset keeps its compatibility-mode detail; renderer
		# fallback is required by hardware, not an invisible quality choice.
		cf.save("user://settings.cfg")
	if pick[0] == "forward_plus" and int(cf.get_value("gfx2", "strong", 0)) < 1:
		# v146: a real graphics card gets the full picture by itself (blades of grass, houses in relief far down the
		# street); once only, and never against a choice the player has made
		cf.load("user://settings.cfg")
		if first or bool(cf.get_value("gfx2", "automatic", true)):
			cf.set_value("gfx2", "quality", 3)
		cf.set_value("gfx2", "strong", 1)
		cf.save("user://settings.cfg")
	want = pick[0]
	want_drv = pick[1]
	if want != "gl_compatibility":
		want_drv = ""
	_save_renderer(want, want_drv)
	var cur := RenderingServer.get_current_rendering_method()
	var cur_drv := RenderingServer.get_current_rendering_driver_name()
	var relaunched := OS.get_cmdline_args().has("--rendering-method") or OS.get_cmdline_args().has("--rendering-driver")
	if relaunched:
		# the relaunch asked for a driver this PC could not start: keep the one that runs, so it doesn't ask again
		if want == cur and want_drv != "" and want_drv != cur_drv:
			_save_renderer(cur, cur_drv)
			_write_override(cur, cur_drv)
		return false
	if want == cur and (want_drv == "" or want_drv == cur_drv):
		return false
	_restart_with(want, want_drv)
	return true


func _write_override(m: String, drv := "") -> void:
	var f := FileAccess.open(OS.get_executable_path().get_base_dir().path_join("override.cfg"), FileAccess.WRITE)
	if f:
		var t := "[rendering]\nrenderer/rendering_method=\"%s\"\n" % m
		if drv != "":
			t += "gl_compatibility/driver.windows=\"%s\"\n" % drv
		f.store_string(t)
		f.close()


func _restart_with(m: String, drv := "") -> void:
	_write_override(m, drv)
	var args := ["--rendering-method", m]
	if drv != "":
		args += ["--rendering-driver", drv]
	OS.create_process(OS.get_executable_path(), args)
	get_tree().quit()


## Start-up crash guard. Each start marks "starting" in user://safe.cfg and clears it 20 s into play. If the mark
## is still there at the next start, the game crashed (or was killed) while starting, so this start is made safer,
## one step per crash: first the lowest graphics with no shadows, daytime and clear weather; then the other way of
## talking to the graphics chip (DirectX <-> OpenGL). After that it stops changing things. Returns true when the
## game is being restarted.
func _boot_guard() -> bool:
	if _test_mode or not _shipped():
		return false
	var sc := ConfigFile.new()
	sc.load("user://safe.cfg")
	var fails := int(sc.get_value("boot", "fails", 0))
	if bool(sc.get_value("boot", "starting", false)):
		fails += 1
		sc.set_value("boot", "fails", fails)
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			var d0 := _default_driver("gl_compatibility")
			sc.set_value("boot", "starting", false)
			sc.set_value("safe", "note", "O'yin oldingi safar ochilmay qoldi: yengil grafika rejimiga o'tildi")
			sc.save("user://safe.cfg")
			_save_renderer("gl_compatibility", d0)
			_restart_with("gl_compatibility", d0)
			return true
		if fails == 1:
			var cf := ConfigFile.new()
			cf.load("user://settings.cfg")
			cf.set_value("gfx2", "quality", 0)
			cf.set_value("gfx2", "shadows", false)
			cf.set_value("gfx2", "shadows_user", true)
			cf.set_value("gfx2", "look", 1)
			cf.set_value("world", "time", 1)
			cf.set_value("world", "weather", 1)
			cf.save("user://settings.cfg")
			_heal_note = "O'yin oldingi safar ochilmay qoldi: grafika \"Past\" qilindi, soyalar o'chirildi (Esc menyusida o'zgartirish mumkin)"
		elif fails == 2:
			var m := RenderingServer.get_current_rendering_method()
			var d := RenderingServer.get_current_rendering_driver_name()
			var nm := ""
			var nd := ""
			if m != "gl_compatibility":
				nm = "gl_compatibility"
				nd = _default_driver(nm)
			elif OS.get_name() == "Windows":
				nm = m
				nd = "opengl3" if d == "opengl3_angle" else "opengl3_angle"
			if nm != "":
				sc.set_value("boot", "starting", false)
				sc.set_value("safe", "note", "O'yin yana ochilmay qoldi: grafika boshqa yo'l bilan ishga tushirildi")
				sc.save("user://safe.cfg")
				_save_renderer(nm, nd)
				_restart_with(nm, nd)
				return true
	sc.set_value("boot", "starting", true)
	sc.save("user://safe.cfg")
	print("BOOT guard fails=", fails)
	return false


func _boot_done() -> void:
	if _test_mode or not _shipped():
		return
	var sc := ConfigFile.new()
	sc.load("user://safe.cfg")
	sc.set_value("boot", "starting", false)
	if _played:
		sc.set_value("boot", "fails", 0)
	sc.save("user://safe.cfg")


## Called from the watchdog thread when the game froze for 3 s in play. The frozen game may never come back, so
## the next start is set up in a safer way, one step at a time: Vulkan -> OpenGL, OpenGL -> DirectX (Windows),
## then the lowest graphics with no shadows. Only files are touched here, as the main thread may be stuck.
func _heal_after_hang() -> void:
	if not _shipped():
		return
	var sc := ConfigFile.new()
	sc.load("user://safe.cfg")
	if String(sc.get_value("safe", "pending", "")) != "" or String(sc.get_value("safe", "note", "")) != "":
		return
	var note := ""
	if _method == "forward_plus":
		# no RenderingServer calls here: this runs on the watchdog thread
		var d := ("opengl3_angle" if _intel else "opengl3") if OS.get_name() == "Windows" else ""
		_save_renderer("gl_compatibility", d)
		_write_override("gl_compatibility", d)
		note = "O'yin oldingi safar qotib qoldi: yengil grafika rejimiga o'tildi"
	elif OS.get_name() == "Windows" and _drv == "opengl3":
		_save_renderer("gl_compatibility", "opengl3_angle")
		_write_override("gl_compatibility", "opengl3_angle")
		note = "O'yin oldingi safar qotib qoldi: grafika DirectX orqali ishlaydigan qilindi"
	elif not bool(sc.get_value("safe", "lite_done", false)):
		sc.set_value("safe", "pending", "lite")
		note = "O'yin oldingi safar qotib qoldi: grafika \"Past\" qilindi, soyalar o'chirildi"
	else:
		return
	sc.set_value("safe", "note", note)
	sc.save("user://safe.cfg")
	print("SAFE next start: ", note)


func _tris() -> String:
	await get_tree().process_frame
	await get_tree().process_frame
	return "%d tris %d draws" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]


## which groups of objects really cost triangles on screen (LODs and culling included): hide each, see what drops
func _measure_split(spots: Array) -> void:
	var groups := {}
	var stack: Array = [city, traffic]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm != null and mm.mesh != null:
				var key := "%s %s %s" % [mm.mesh.resource_name, str(mm.mesh.get_aabb().size), mm.mesh.resource_path]
				if not groups.has(key):
					groups[key] = []
				groups[key].append(n)
			continue
		if n is MeshInstance3D and n.get_parent() == city:
			var mim := (n as MeshInstance3D).mesh
			var mk := "MI %s %s surf=%d" % [mim.resource_name if mim else "-", str(mim.get_aabb().size) if mim else "-", mim.get_surface_count() if mim else 0]
			if not groups.has(mk):
				groups[mk] = []
			groups[mk].append(n)
			continue
		stack.append_array(n.get_children())
	groups["CARS"] = cars.duplicate()
	groups["HERO"] = [hero]
	for s in spots:
		hero.global_position = s[1]
		hero.reset_physics_interpolation()
		cam_yaw = s[2]
		cam_pitch = s[3]
		quality = 1
		shadows = OS.get_environment("MEASURE_SPLIT") == "2"
		_apply_quality()
		for i in 10:
			await get_tree().process_frame
		var base := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var rows := []
		for k in groups:
			for nd in groups[k]:
				nd.visible = false
			await get_tree().process_frame
			await get_tree().process_frame
			var t := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			for nd in groups[k]:
				nd.visible = true
			rows.append([base - t, k, (groups[k] as Array).size()])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		print("SPLIT %s base=%d (camera+shadow)" % [s[0], base])
		for r in rows.slice(0, 30):
			print("SPLIT %s %d  %s  x%d" % [s[0], r[0], r[1], r[2]])


func _measure_parts() -> void:
	print("PART all ", await _tris())
	var th := get_viewport().mesh_lod_threshold
	get_viewport().mesh_lod_threshold = 16.0
	print("PART lod16 ", await _tris())
	get_viewport().mesh_lod_threshold = th
	for c in cars:
		c.visible = false
	print("PART -cars ", await _tris())
	traffic.visible = false
	print("PART -traffic(cars,peds,signals) ", await _tris())
	var mms: Array = []
	for ch in city.get_children():
		if ch is MultiMeshInstance3D:
			mms.append(ch)
			ch.visible = false
	print("PART -multimeshes(trees,props,lamps,marks) ", await _tris())
	for ch in city.get_children():
		if ch is Node3D and not (ch is MultiMeshInstance3D) and not (ch is StaticBody3D) and ch.get_child_count() > 0:
			ch.visible = false
	print("PART -buildings ", await _tris())
	hero.visible = false
	print("PART -hero ", await _tris())
	for ch in city.get_children():
		if ch is Node3D:
			ch.visible = true
	for m in mms:
		m.visible = true
	for c in cars:
		c.visible = true
	hero.visible = true
	traffic.visible = true


## replace a traffic car by a physical one in the same place, moving at the same speed
func _to_physical(t: TrafficCar) -> Car:
	# (a car sent away this very tick is still in the list of what was touched: it is not on the road any more)
	if t.has_meta("bus") or not t in traffic.cars:
		return null
	var c := Car.create(t.model_id, -1, t.paint, t.livery)
	var xf := t.global_transform
	var v := t.forward() * t.speed
	traffic.take(t)
	if c:
		Sitter.move(t, c)
	t.get_parent().remove_child(t)
	t.queue_free()
	if c == null:
		return null
	c.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(c)
	# the tyres exactly where they were: it stood 30 cm too high here and came down with a hop
	c.global_transform = Transform3D(xf.basis, xf.origin - xf.basis.y.normalized() * (c.floor_y + 0.01))
	c.reset_physics_interpolation()
	c.linear_velocity = v
	cars.append(c)
	return c

## triangles each kind of multimesh puts within its draw distance of a point (frustum ignored), biggest first
func _tri_budget(at: Vector3) -> void:
	var rows := {}
	var stack: Array = [city, traffic]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is MultiMeshInstance3D):
			continue
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null:
			continue
		var tris := 0
		for si in mm.mesh.get_surface_count():
			var a := mm.mesh.surface_get_arrays(si)
			var idx = a[Mesh.ARRAY_INDEX]
			tris += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var rng := mmi.visibility_range_end if mmi.visibility_range_end > 0.0 else 1e9
		var cnt := 0
		for i in mm.instance_count:
			if (mmi.global_transform * mm.get_instance_transform(i)).origin.distance_to(at) < rng:
				cnt += 1
		var lods := (RenderingServer.mesh_get_surface(mm.mesh.get_rid(), 0).get("lods", []) as Array).size()
		var key := "%s (%d tris, %d surf, %d lods, shadow=%d) %s %s" % [mm.mesh.resource_name if mm.mesh.resource_name != "" else str(mm.mesh.get_rid().get_id()), tris, mm.mesh.get_surface_count(), lods, mmi.cast_shadow, mm.mesh.resource_path, "%s|%s|%s" % [mmi.get_parent().name, str(mm.mesh.get_aabb().size), (mm.mesh.surface_get_material(0).resource_path + ":" + mm.mesh.surface_get_material(0).resource_name) if mm.mesh.surface_get_material(0) != null else "-"]]
		rows[key] = int(rows.get(key, 0)) + tris * cnt
	var keys := rows.keys()
	keys.sort_custom(func(a, b): return rows[a] > rows[b])
	for k in keys.slice(0, 25):
		print("TRIS ", rows[k], "  ", k)


## true in the exported game; "--as-shipped" lets a test run the editor binary through the start-up checks
static func _shipped() -> bool:
	return OS.has_feature("template") or OS.get_cmdline_user_args().has("--as-shipped")


## Development check (godot -- --roomshots=dir; ROOM=home LOOK="x y z tx ty tz fov;..."): the game's picture from exactly the
## places tools/rooms takes Blender's own (the same LOOK), so that the two can be laid side by side
func _room_shots(dir: String) -> void:
	var tree := get_tree()
	var kinds := OS.get_environment("ROOM").split("|", false)      # several rooms: a|b, and their looks likewise
	var looks := OS.get_environment("LOOK").split("|", false)
	while _warming or is_instance_valid(_boot_cover):
		await tree.process_frame
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	adaptive_graphics = false
	for at_ in kinds.size():
		var kind := kinds[at_]
		var here := BakedRoom.all.filter(func(b: BakedRoom) -> bool: return b.kind == kind)
		if here.is_empty():
			print("ROOMSHOT no ", kind)
			continue
		var r: BakedRoom = here[0]
		var n := 0
		for v in looks[at_].split(";", false):
			var q := v.split_floats(" ", false)
			hero.global_position = r.to_global(Vector3(q[0], q[1] - 1.3, q[2]))
			hero.reset_physics_interpolation()
			hero.visible = v.contains("hero")
			if n == 0:
				RenderingServer.render_loop_enabled = false      # (nobody looks yet: far quicker without a graphics card)
				for i in 50:
					await tree.physics_frame
				r.now()
			test_cam = true
			cam.keep_aspect = Camera3D.KEEP_WIDTH
			# the game's own camera work changes the lens every frame; the last word is ours
			var lens := func() -> void: cam.fov = q[6]
			RenderingServer.frame_pre_draw.connect(lens)
			for i in 8:
				hero.global_position = r.to_global(Vector3(q[0], q[1] - 1.3, q[2]))
				cam.global_position = r.to_global(Vector3(q[0], q[1], q[2]))
				cam.look_at(r.to_global(Vector3(q[3], q[4], q[5])), Vector3.UP)
				hud_layer.visible = false
				RenderingServer.render_loop_enabled = i > 4
				await tree.process_frame
			if n == 0 and OS.has_environment("WHAT"):      # what else stands in this room
				for q_: Node in tree.root.find_children("*", "GeometryInstance3D", true, false):
					var g_ := q_ as GeometryInstance3D
					var bx := r.global_transform.affine_inverse() * g_.global_transform * g_.get_aabb()
					var c_ := bx.get_center()
					if g_.is_visible_in_tree() and g_.get_parent() != r and absf(c_.x) < 13.0 and absf(c_.z) < 11.0 and c_.y > -1.0 and c_.y < 15.0 and bx.size.length() < 14.0:
						print("ROOMSHOT has ", g_.get_path(), " at ", c_.snapped(Vector3.ONE * 0.01), " size ", bx.size.snapped(Vector3.ONE * 0.01))
			var rs := RenderingServer
			print("ROOMSHOT ", kind, " ", n, " tris=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws=", rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " vram=", rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, "MB")
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [dir, kind, n], 0.93)
			RenderingServer.frame_pre_draw.disconnect(lens)
			n += 1
	tree.quit()


## Development check (godot -- --interiorshots=dir): a picture from inside each cafe, restaurant, clothes shop and
## the car showroom, from the front corner looking across the room, with the player standing at the counter
func _interior_shots(dir: String) -> void:
	var tree := get_tree()
	for i in 60:
		await tree.physics_frame
	var seen := {}
	for pl in interiors.places:
		var kind: String = pl.kind
		var want := OS.get_environment("INTERIOR_KINDS").split(",", false)
		if not kind in (want if not want.is_empty() else PackedStringArray(["cafe", "restaurant", "clothes", "showroom"])) or seen.has(kind):
			continue
		seen[kind] = true
		var root: Node3D = pl.root
		var hf: Vector3 = pl.half
		hero.global_position = root.to_global(pl.counter + Vector3(0, 0.3, 0.6))
		hero.reset_physics_interpolation()
		for i in 40:
			await tree.physics_frame
		test_cam = true
		for side in [1.0, -1.0]:
			cam.global_position = root.to_global(Vector3(hf.x * 0.8 * side, 2.0, hf.z * 0.8))
			cam.look_at(root.to_global(Vector3(-hf.x * 0.25 * side, 0.9, -hf.z * 0.45)), Vector3.UP)
			for i in 20:
				await tree.process_frame
			get_viewport().get_texture().get_image().save_jpg(dir + "/" + kind + ("_1" if side > 0 else "_2") + ".jpg", 0.85)
		test_cam = false
		if kind == "showroom" and not dealer._display.is_empty():
			# v70: the player beside the podium car, seen by the game camera, to check the paint shows no city
			var dc: Node3D = dealer._display[dealer._display.size() - 1][0]
			var cp := dc.global_position
			var fwd := -dc.global_transform.basis.z
			var sd := dc.global_transform.basis.x
			var spots := [[sd * 2.0 - fwd * 0.4, -0.6], [sd * 2.0 - fwd * 0.4, 0.6], [-sd * 2.0 + fwd * 0.4, -0.6]]
			for k in spots.size():
				hero.global_position = cp + spots[k][0] + Vector3(0, 0.4, 0)
				hero.reset_physics_interpolation()
				var to: Vector3 = cp - hero.global_position
				cam_yaw = atan2(-to.x, -to.z) + spots[k][1]
				cam_pitch = -0.12
				for i in 60:
					await tree.process_frame
				get_viewport().get_texture().get_image().save_jpg(dir + "/showroom_yaqin_%d.jpg" % k, 0.85)
		print("INTERIORSHOT ", kind, " half=", hf)
	print("INTERIORSHOTS done ", seen.keys())
	tree.quit()


## tests: no car of the traffic within 260 m of a place
func _no_traffic(p: Vector3) -> void:
	for t in traffic.cars.duplicate():
		if (t as Node3D).global_position.distance_to(p) < 260.0:
			traffic.cars.erase(t)
			traffic._park_car(t)


## Development check (godot -- --damagetest[=dir]): a car runs into a wall three times. A parking knock (15 km/h)
## leaves no mark; 45 km/h crumples the front, buckles the bonnet, leaves the bumper hanging, puts a headlight
## out, cracks the windscreen and splits the radiator; 62 km/h tears the bumper off. A side knock at a front wheel
## bends it (the car pulls) and bursts the side window; a ruined engine then catches fire and burns the car out. Then a fresh
## car brakes hard from speed and should stop straight and smoothly.
func _damage_only(dir: String) -> void:
	var tree := get_tree()
	for i in 60:
		await tree.physics_frame
	var res := {}
	var road := _street(Vector3.ZERO, 200.0)
	var d := -road.basis.z
	var start := road * Vector3(0, 0, 120.0) + Vector3(0, 0.7, 0)
	start.y = City.hy(start.x, start.z) + 0.7
	traffic.set_process(false)
	for t in traffic.cars.duplicate():
		if (t as Node3D).global_position.distance_to(start) < 80.0:
			traffic.cars.erase(t)
			traffic._park_car(t)
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(5.0, 3.0, 1.0)
	ws.shape = bx
	wall.add_child(ws)
	var wm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bx.size
	wm.mesh = bm
	wall.add_child(wm)
	add_child(wall)
	wall.global_position = start + d * 28.0 + Vector3(0, 0.8, 0)
	hero.global_position = start - d * 6.0 + Vector3(4.0, 0, 0)
	hero.reset_physics_interpolation()
	var c := Car.create("dacia_duster_2010", -1, Color(0.5, 0.06, 0.06))
	add_child(c)
	var max_ms := 0.0
	var hits: Array = []
	var dm: Node = c.get_node("Damage")
	var after_bump := {}
	var after_fifty := {}
	for run in [15.0, 50.0, 51.0, 52.0, 92.0]:
		_no_traffic(start)
		c.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), start)
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
		for i in 30:
			c.drive(1.0 / 60.0, 0.0, 0.0, false)
			await tree.physics_frame
		var peak := 0.0
		var hit_at := -1
		for i in 480:
			var t0 := Time.get_ticks_usec()
			if run > 80.0 and i == 4:
				c.linear_velocity = d * run / 3.6
			var kmh := c.speed_kmh()
			peak = maxf(peak, kmh)
			c.drive(1.0 / 60.0, (1.0 if kmh < run else 0.0) if hit_at < 0 else -0.3, 0.0, false)
			await tree.physics_frame
			if hit_at < 0 and c.global_position.distance_to(wall.global_position) < c.length * 0.5 + 1.2:
				hit_at = i
			if hit_at >= 0:
				max_ms = maxf(max_ms, (Time.get_ticks_usec() - t0) / 1000.0)
			if hit_at >= 0 and i > hit_at + 150:
				break
		hits.append(int(peak))
		if run == 15.0:
			after_bump = {"damage": snappedf(c.damage, 0.001), "bumper": dm._ends.get("f", {"state": "ok"}).state,
				"lamps": dm._lamps.size()}
		elif run == 52.0:
			# three crashes at 50: bent, but neither smoke nor steam, straight wheels and all but all of its power
			after_fifty = {"wear": snappedf(maxf(c.engine_wear, c.damage * 0.6), 0.01), "damage": snappedf(c.damage, 0.01), "steam": dm._steam != null and dm._steam.emitting,
				"smoke": c._smoke != null and c._smoke.emitting, "bent": dm._bent.size(), "front": dm._ends.get("f", {"state": "ok"}).state}
	res.after_fifty = after_fifty
	var moved := 0
	var deepest := 0.0
	for p in dm._parts:
		for sf in p.surfs:
			if not sf.has("opos"):
				continue
			var cp: PackedVector3Array = sf.cpos
			var op: PackedVector3Array = sf.opos
			for i in mini(cp.size(), op.size()):
				var off := cp[i].distance_to(op[i])
				if off > 0.02:
					moved += 1
				deepest = maxf(deepest, off)
	res.hit_kmh = hits
	res.parking_knock = after_bump
	res.dented = moved
	res.deepest = snappedf(deepest, 0.01)
	var ends := {}
	for k in dm._ends:
		ends[k] = dm._ends[k].state
	res.bumpers = ends
	res.lamps = dm._lamps.duplicate()
	res.pieces = dm._pieces.size()
	res.max_frame_ms = snappedf(max_ms, 0.1)
	var gl := {}
	for g in dm._glass:
		gl[g.kind + "_" + g.state] = int(gl.get(g.kind + "_" + g.state, 0)) + 1
	res.glass_front = gl
	res.steam = dm._steam != null and dm._steam.emitting
	res.engine_wear = snappedf(c.engine_wear, 0.01)
	res.car_damage = snappedf(c.damage, 0.01)
	# for the pictures the wrecked car is set down on the open road short of the wall, held still
	c.freeze = true
	var at := start + d * 12.0
	var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at - Vector3(0, 6, 0))
	rq.exclude = [c.get_rid()]
	var gh := get_world_3d().direct_space_state.intersect_ray(rq)
	if gh:
		at.y = gh.position.y
	else:
		at.y -= 0.7
	c.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), at + Vector3(0, -c.floor_y + 0.02, 0))
	c.reset_physics_interpolation()
	wall.visible = false
	if dir != "":
		test_cam = true
		var f := c.global_transform.basis.z
		var sd := c.global_transform.basis.x
		cam.global_position = c.global_position + f * 3.6 + sd * 3.0 + Vector3(0, 1.5, 0)
		cam.look_at(c.global_position + f * 1.4 + Vector3(0, 0.6, 0), Vector3.UP)
		wall.visible = false
		for i in 20:
			await tree.process_frame
		get_viewport().get_texture().get_image().save_jpg(dir + "/mashina_urilgan.jpg", 0.85)
		cam.global_position = c.global_position + f * 5.5 - sd * 2.5 + Vector3(0, 0.9, 0)
		cam.look_at(c.global_position + f * 2.4 + Vector3(0, 0.3, 0), Vector3.UP)
		for i in 10:
			await tree.process_frame
		get_viewport().get_texture().get_image().save_jpg(dir + "/bufer_yerda.jpg", 0.85)
		wall.visible = true
		test_cam = false
	# a hard knock on the left side at the front wheel: the wheel bends (pull), the side window bursts
	var fw: VehicleWheel3D = null
	for w in c._wheels:
		if w.use_as_steering and w.position.x > 0.0:
			fw = w
	dm._hits.append([Vector3(c.half_width, c.floor_y + 0.5, (fw.get_meta("axle_local") as Vector3).z - 0.35), 19.0])
	for i in 40:
		await tree.process_frame
	res.bent = dm._bent.size()
	res.pull = snappedf(c.steer_pull, 0.001)
	var gl2 := {}
	for g in dm._glass:
		gl2[g.kind + "_" + g.state] = int(gl2.get(g.kind + "_" + g.state, 0)) + 1
	res.glass_side = gl2
	if dir != "":
		test_cam = true
		var f := c.global_transform.basis.z
		var sd := c.global_transform.basis.x
		cam.global_position = c.global_position + sd * 3.9 + f * 2.4 + Vector3(0, 1.9, 0)
		cam.look_at(c.global_position + f * 0.7 + Vector3(0, 0.3, 0), Vector3.UP)
		wall.visible = false
		for i in 20:
			await tree.process_frame
		get_viewport().get_texture().get_image().save_jpg(dir + "/yon_urilgan.jpg", 0.85)
		test_cam = false
	# an engine beaten past saving catches fire, burns, and leaves the car charred and dead
	c.engine_wear = 1.0
	dm._fire_wait = 0.05
	for i in 30:
		await tree.process_frame
	res.fire = not dm._fire.is_empty()
	if dir != "" and res.fire:
		dm._fire.t = 3.0
		test_cam = true
		var f := c.global_transform.basis.z
		var sd := c.global_transform.basis.x
		cam.global_position = c.global_position + f * 5.0 - sd * 3.5 + Vector3(0, 1.8, 0)
		cam.look_at(c.global_position + f * 0.8 + Vector3(0, 0.9, 0), Vector3.UP)
		wall.visible = false
		for i in 30:
			await tree.process_frame
		get_viewport().get_texture().get_image().save_jpg(dir + "/yonayotgan.jpg", 0.85)
		test_cam = false
	if res.fire:
		dm._fire.t = 8.8
	for i in 30:
		await tree.process_frame
	res.burnt = dm._burnt
	res.engine_dead = c.engine_dead
	if dir != "" and res.fire:
		test_cam = true
		var f := c.global_transform.basis.z
		var sd := c.global_transform.basis.x
		cam.global_position = c.global_position + f * 5.0 - sd * 3.5 + Vector3(0, 1.8, 0)
		cam.look_at(c.global_position + f * 0.8 + Vector3(0, 0.9, 0), Vector3.UP)
		dm._fire.t = 40.0
		for i in 30:
			await tree.process_frame
		get_viewport().get_texture().get_image().save_jpg(dir + "/kuygan.jpg", 0.85)
		wall.visible = true
		test_cam = false
	# repair puts it all back
	c.repair()
	await tree.physics_frame
	res.repaired = dm._parts.is_empty() and dm._ends.is_empty() and dm._bent.is_empty() and dm._fire.is_empty() \
		and not c.engine_dead and c.steer_pull == 0.0
	c.queue_free()
	wall.queue_free()
	await tree.physics_frame
	# hard stop from about 80 km/h on the level: distance, how straight, and no sudden jolt
	var b := Car.create("dacia_duster_2010")
	add_child(b)
	var s2: Vector3 = road.origin + Vector3(0, 0.7, 0)
	_no_traffic(s2)
	b.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), s2)
	b.reset_physics_interpolation()
	for i in 30:
		b.drive(1.0 / 60.0, 0.0, 0.0, false)
		await tree.physics_frame
	for i in 900:
		if i % 10 == 0:
			_no_traffic(b.global_position)
		var vb := b.linear_velocity
		b.drive(1.0 / 60.0, 1.0, 0.0, false)
		await tree.physics_frame
		if b.linear_velocity.distance_to(vb) > 3.0:               # (something has struck it: what?)
			var by := []
			for o in b.get_colliding_bodies():
				by.append([o.name, o.get_class(), o.get_parent().name, snappedf(o.global_position.distance_to(b.global_position), 0.1)])
			print("STRUCK at ", i, " ", vb.snappedf(0.1), " -> ", b.linear_velocity.snappedf(0.1), " by ", by)
		if b.speed_kmh() > 80.0:
			break
	var v0 := b.speed_kmh()
	var p0 := b.global_position
	var yaw0 := b.global_transform.basis.z
	var max_jerk := 0.0
	var prev_a := 0.0
	var prev_v := b.linear_velocity.length()
	var frames := 0
	for i in 600:
		if i % 10 == 0:
			_no_traffic(b.global_position)
		b.drive(1.0 / 60.0, -1.0, 0.0, false)
		await tree.physics_frame
		var vv := b.linear_velocity.length()
		var a := (prev_v - vv) * 60.0
		if i > 2:
			max_jerk = maxf(max_jerk, absf(a - prev_a) * 60.0)
		prev_a = a
		prev_v = vv
		frames += 1
		if b.speed_kmh() < 1.0:
			break
	var dist := Vector2(b.global_position.x - p0.x, b.global_position.z - p0.z).length()
	res.brake = {"from_kmh": int(v0), "dist_m": snappedf(dist, 0.1), "time_s": snappedf(frames / 60.0, 0.01),
		"yaw_deg": snappedf(rad_to_deg(yaw0.angle_to(b.global_transform.basis.z)), 0.1)}
	b.queue_free()
	var ok: bool = after_fifty.wear < 0.4 and not after_fifty.steam and not after_fifty.smoke and after_fifty.bent == 0 \
		and res.dented > 20 and res.deepest > 0.1 and ends.has("f") and ends.f == "off" \
		and res.parking_knock.bumper == "ok" and res.parking_knock.damage < 0.03 and res.parking_knock.lamps == 0 \
		and res.lamps.values().has("off") and res.glass_front.has("front_cracked") and res.steam \
		and res.bent >= 1 and res.pull > 0.0 and res.glass_side.has("side_gone") and res.fire and res.burnt \
		and res.engine_dead and res.repaired and res.brake.dist_m < 45.0 and res.brake.yaw_deg < 4.0
	print("DAMAGETEST ", res, " ok=", ok)
	tree.quit()


## the walking camera in and out of every interior: never behind a wall or inside one, and no sudden jumps
func _cam_only() -> void:
	var tree := get_tree()
	for i in 90:
		await tree.physics_frame
	interiors.set_home_owned(true)
	var all_ok := true
	for pl in interiors.places:
		if OS.has_environment("CAM_ONLY") and not String(pl.kind) in OS.get_environment("CAM_ONLY").split(","):
			continue
		var root: Node3D = pl.root
		var half: Vector3 = pl.half
		var dx := 0.0
		if pl.has("doors"):
			for leaf in pl.doors:
				dx += float((leaf[1] as Vector3).x) / pl.doors.size()
		var st := {"frames": 0, "blocked": 0, "inwall": 0, "pops": 0, "max_pop": 0.0, "close": 0}
		var start_l := Vector3(dx, 0.3, half.z + 5.0)
		var mid_l := Vector3(dx, 0.0, half.z - 4.0)
		if pl.kind == "home":
			start_l = pl.buy_at + Vector3(0, 0.3, 0.4)
			mid_l = Vector3(0, 0, 3.0)
		hero.global_position = root.to_global(start_l)
		hero.reset_physics_interpolation()
		for i in 20:
			await tree.process_frame
		var last := Vector3(cam.global_position.distance_to(hero.get_global_transform_interpolated().origin + Vector3(0, 1.55, 0)), 0, 0)
		var routes: Array = [mid_l]
		if pl.kind != "home":
			# and on to the middle of the room, to look round where there is room to
			routes.append(Vector3(dx, 0.0, 0.0))
		if pl.kind == "home":
			routes = [mid_l, Vector3(-2.4, 0, 1.0), Vector3(-2.4, 0, -1.6), pl.bed_at, Vector3(-2.4, 0, -1.6), Vector3(-2.4, 0, 1.0), mid_l]
		if pl.kind == "podyezd":
			# in, past the post boxes and up two floors of the stair hall to the 3rd floor landing
			routes = Interiors.Podyezd.in_route() + Interiors.Podyezd.climb(0) + Interiors.Podyezd.climb(1)
		for goal_l in routes:
			var goal := root.to_global(goal_l)
			Input.action_press("move_fwd")
			var t := 0.0
			while t < 8.0:
				var d := goal - hero.global_position
				d.y = 0.0
				if d.length() < 0.5:
					break
				cam_yaw = lerp_angle(cam_yaw, atan2(-d.x, -d.z), 1.0 - exp(-5.0 * get_process_delta_time()))
				await tree.process_frame
				t += get_process_delta_time()
				last = _cam_sample(st, last)
			Input.action_release("move_fwd")
			if OS.has_environment("CAM_DEBUG"):
				print("  ", pl.kind, " goal ", goal_l, " reached ", root.to_local(hero.global_position).snappedf(0.01), " half ", half)
		# stand and look all round, level, from above and from below
		for pitch in [0.0, -0.45, 0.35, 0.0]:
			var t := 0.0 if pitch != 0.0 or cam_pitch == 0.0 else 3.4
			while t < 4.0:
				cam_yaw += 1.6 * get_process_delta_time()
				cam_pitch = move_toward(cam_pitch, pitch, 2.0 * get_process_delta_time())      # (a hand moves, it does not jump)
				await tree.process_frame
				t += get_process_delta_time()
				last = _cam_sample(st, last)
		cam_pitch = 0.0
		if pl.kind == "podyezd":
			# back down the way we came
			var back: Array = routes.duplicate()
			back.reverse()
			for goal_l in back:
				var goal := root.to_global(goal_l)
				Input.action_press("move_fwd")
				var t := 0.0
				while t < 8.0:
					var d := goal - hero.global_position
					d.y = 0.0
					if d.length() < 0.5:
						break
					cam_yaw = lerp_angle(cam_yaw, atan2(-d.x, -d.z), 1.0 - exp(-5.0 * get_process_delta_time()))
					await tree.process_frame
					t += get_process_delta_time()
					last = _cam_sample(st, last)
				Input.action_release("move_fwd")
		# and back out through the door
		var out := root.to_global(start_l)
		Input.action_press("move_fwd")
		var t2 := 0.0
		while t2 < 10.0:
			var d := out - hero.global_position
			d.y = 0.0
			if d.length() < 0.6:
				break
			cam_yaw = lerp_angle(cam_yaw, atan2(-d.x, -d.z), 1.0 - exp(-5.0 * get_process_delta_time()))
			await tree.process_frame
			t2 += get_process_delta_time()
			last = _cam_sample(st, last)
		Input.action_release("move_fwd")
		# a quick pull-in when turning straight into a wall or a shelf is fine; jumping in and out is not
		# small pull-ins allowed per stretch walked: the stair hall's walk up two floors and back down is twice as long
		var ok: bool = st.blocked == 0 and st.inwall == 0 and st.pops <= 3 + int(st.frames / 2500) and st.max_pop < 2.5
		all_ok = all_ok and ok
		st.max_pop = snappedf(st.max_pop, 0.01)
		print("CAMTEST ", pl.kind, " ", st, " ok=", ok)
	# out on the street too: walk along the pavement past the buildings, looking round
	var sst := {"frames": 0, "blocked": 0, "inwall": 0, "pops": 0, "max_pop": 0.0, "close": 0}
	hero.global_position = city.spawn_point
	hero.reset_physics_interpolation()
	for i in 20:
		await tree.process_frame
	var slast := Vector3(cam.global_position.distance_to(hero.get_global_transform_interpolated().origin + Vector3(0, 1.55, 0)), 0, 0)
	Input.action_press("move_fwd")
	var ts := 0.0
	while ts < 12.0:
		cam_yaw += 0.9 * get_process_delta_time()
		await tree.process_frame
		ts += get_process_delta_time()
		slast = _cam_sample(sst, slast)
	Input.action_release("move_fwd")
	var sok: bool = sst.blocked == 0 and sst.inwall == 0 and sst.pops <= 3
	all_ok = all_ok and sok
	sst.max_pop = snappedf(sst.max_pop, 0.01)
	print("CAMTEST street ", sst, " ok=", sok)
	print("CAMTEST all ok=", all_ok)
	get_tree().quit()


func _cam_sample(st: Dictionary, last: Vector3) -> Vector3:
	var hp := hero.get_global_transform_interpolated().origin
	var pivot := hp + Vector3(0, 1.55, 0)
	var cp := cam.global_position
	st.frames += 1
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pivot, cp)
	q.exclude = [hero.get_rid()]
	var hit := space.intersect_ray(q)
	if hit and hit.collider is StaticBody3D and (hit.collider as Node).get_parent().name != &"Poles":      # (a thin pole may pass between)
		st.blocked += 1
		if OS.has_environment("CAM_DEBUG") and st.blocked < 4:
			print("  blocked at ", cp.snappedf(0.01), " hit ", (hit.position as Vector3).snappedf(0.01), " ", (hit.collider as Node).name)
	var sq := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.1
	sq.shape = sp
	sq.transform = Transform3D(Basis(), cp)
	sq.exclude = [hero.get_rid()]
	for h in space.intersect_shape(sq, 4):
		if h.collider is StaticBody3D:
			st.inwall += 1
			if OS.has_environment("CAM_DEBUG") and st.inwall < 4:
				print("  inwall at ", cp.snappedf(0.01), " d=", snappedf(cp.distance_to(pivot), 0.01), " ", (h.collider as Node).get_path(), " shape ", h.shape)
			break
	if cp.distance_to(pivot) < 0.7:
		st.close += 1
		if OS.has_environment("CAM_DEBUG") and st.close % 150 == 1:
			var q2 := PhysicsRayQueryParameters3D.create(pivot, pivot + (cp - pivot).normalized() * 3.0)
			q2.exclude = [hero.get_rid()]
			var h2 := space.intersect_ray(q2)
			print("  close d=", snappedf(cp.distance_to(pivot), 0.01), " pivot=", pivot.snappedf(0.01), " yaw=", snappedf(cam_yaw, 0.01), " soft=", snappedf(_cam_soft, 0.01), " hit=", ((h2.collider as Node).get_path() if h2 else "none"), " at ", ((h2.position as Vector3).snappedf(0.01) if h2 else Vector3.ZERO))
	# a jump: the camera's distance from the head changing by a lot in one frame (turning round is not a jump)
	var rel := Vector3(cp.distance_to(pivot), 0, 0)
	var jump := absf(rel.x - last.x)
	if jump > 0.35:
		st.pops += 1
		if OS.has_environment("CAM_DEBUG") and st.pops < 6:
			var way := (cp - pivot) if cp.distance_to(pivot) > 0.05 else Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
			var q3 := PhysicsRayQueryParameters3D.create(pivot, pivot + way.normalized() * 3.0)
			q3.exclude = [hero.get_rid()]
			var h3 := space.intersect_ray(q3)
			print("  pop ", snappedf(last.x, 0.01), " to ", snappedf(rel.x, 0.01), " at ", cp.snappedf(0.01), " head ", pivot.snappedf(0.01), " yaw ", snappedf(cam_yaw, 0.01), " pitch ", snappedf(cam_pitch, 0.01),
				" soft ", snappedf(_cam_soft, 0.01), " dt ", snappedf(get_process_delta_time(), 0.001), " ", ((h3.collider as Node).get_path() if h3 else NodePath("-")), " ", h3.get("shape", -1), " ", (h3.get("position", Vector3.ZERO) as Vector3).snappedf(0.01))
	st.max_pop = maxf(st.max_pop, jump)
	return rel


## how far out from the head the walking camera can go along n before it would touch a wall, a floor or a ceiling;
## people passing by are looked past so the view doesn't jump each time someone walks behind
func _cam_clear_len(from: Vector3, n: Vector3, max_len: float, ex: Array[RID], radius: float) -> float:
	var space := get_world_3d().direct_space_state
	var sp := SphereShape3D.new()
	sp.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sp
	q.exclude = ex
	for k in 4:
		q.transform = Transform3D(Basis(), from)
		q.motion = n * max_len
		var r := space.cast_motion(q)
		if r.is_empty() or float(r[1]) >= 1.0:
			return max_len
		q.transform = Transform3D(Basis(), from + n * max_len * float(r[1]))
		q.motion = Vector3.ZERO
		var info := space.get_rest_info(q)
		if info.is_empty():
			# (only just touching: a little deeper, else one does not learn what it is)
			q.margin = 0.05
			info = space.get_rest_info(q)
			q.margin = 0.0
		var obj: Object = instance_from_id(int(info.collider_id)) if not info.is_empty() else null
		# (a thin pole passing between is looked past, it does not pull the camera in; only right where the camera stands)
		var thin: bool = obj is StaticBody3D and (obj as Node).get_parent().name == &"Poles" and max_len * float(r[0]) < _cam_len - 0.3 - 2.0 * radius
		if not (obj is CharacterBody3D) and not thin:
			return maxf(max_len * float(r[0]) - 0.03, 0.0)
		var ex2 := q.exclude
		ex2.append(info.rid)
		q.exclude = ex2
	return max_len


## Development check (godot --write-movie out.avi --fixed-fps 30 -- --actshots): bare-handed punches into the air and
## then at a person on the pavement, and sitting down on a chair at home and getting up again, filmed from the side.
## tests: the height of the hero's hips (the skeleton's root bone) in the world
func _hips_y() -> float:
	var sk: Skeleton3D = hero.skel
	if sk == null:
		return hero.model.global_position.y
	var b := sk.find_bone("Hips")
	if b < 0:
		b = 0
	return (sk.global_transform * sk.get_bone_global_pose(b)).origin.y


## Prints "ACTSHOTS thrown=.. landed=.. sat=.. stood=..".
func _act_shots() -> void:
	var tree := get_tree()
	for i in 60:
		await tree.physics_frame
	daynight.mode = 1
	daynight.apply(true)
	weather.set_mode(1)
	weather._snap()
	for ch in get_children():
		if ch is CanvasLayer and (ch as CanvasLayer).layer >= 0:
			(ch as CanvasLayer).visible = false
	var mc := Camera3D.new()
	mc.fov = 50.0
	add_child(mc)
	mc.make_current()
	arsenal.select(0)
	# 1) four punches into the air, on the pavement by the crossing
	var p0 := City.lift(Vector3(8.5, City.SIDEWALK_H, 24.0))
	hero.global_position = p0 + Vector3(0, 0.3, 0)
	hero.yaw = PI * 0.5
	hero.cam_yaw = hero.yaw + PI
	hero.reset_physics_interpolation()
	var t := 0.0
	while t < 5.0:
		await tree.process_frame
		var dt := get_process_delta_time()
		t += dt
		cam_yaw = hero.yaw + PI
		hero.cam_yaw = cam_yaw
		fists.force_punch = t > 0.8 and t < 3.8 and fmod(t, 0.5) < 0.25
		var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
		var side := f.cross(Vector3.UP)
		mc.global_position = hero.global_position + side * 3.2 + f * 1.2 + Vector3(0, 1.3, 0)
		mc.look_at(hero.global_position + f * 0.4 + Vector3(0, 1.1, 0), Vector3.UP)
	fists.force_punch = false
	# 2) a person on the pavement: step up to them and punch
	var best: Node3D = null
	var bd := 1e9
	for pp in shootable_peds():
		if pp.visible and pp.state == "walk" and pp.global_position.distance_to(hero.global_position) < bd:
			bd = pp.global_position.distance_to(hero.global_position)
			best = pp
	if best:
		t = 0.0
		while t < 3.0:
			await tree.process_frame
			var dt := get_process_delta_time()
			t += dt
			if t < 0.8:
				# stand in the person's way, facing them, as a player walking up to someone would
				var wv: Vector3 = best.vel if "vel" in best else Vector3.ZERO
				wv.y = 0.0
				var d := -wv.normalized() if wv.length() > 0.2 else best.global_position - hero.global_position
				d.y = 0.0
				d = d.normalized()
				hero.global_position = best.global_position - d * 1.1 + Vector3(0, 0.05, 0)
				hero.yaw = atan2(d.x, d.z)
				hero.reset_physics_interpolation()
			# the camera stays behind the hero (the game copies its own camera angle onto the hero each frame)
			cam_yaw = hero.yaw + PI
			hero.cam_yaw = cam_yaw
			fists.force_punch = t > 0.8 and t < 1.0
			var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
			var side := f.cross(Vector3.UP)
			mc.global_position = hero.global_position + side * 3.4 + f * 0.8 + Vector3(0, 1.4, 0)
			mc.look_at(hero.global_position + f * 0.6 + Vector3(0, 1.0, 0), Vector3.UP)
	fists.force_punch = false
	# 3) at home: sit down on a chair, stay a moment, get up
	var seat := {}
	for pl in interiors.places:
		if pl.kind == "home":
			for st in interiors.seats:
				if st.root == pl.root and float(st.h) < 0.55 and float(st.h) > 0.38:
					seat = st
					break
	var sat := false
	var stood := false
	if not seat.is_empty():
		var root: Node3D = seat.root
		var hip: Vector3 = root.to_global(seat.hip)
		var f: Vector3 = root.global_basis * Vector3(sin(seat.yaw), 0, cos(seat.yaw))
		f.y = 0.0
		f = f.normalized()
		hero.global_position = hip + f * 0.7 + Vector3(0, 0.05, 0)
		hero.yaw = atan2(-f.x, -f.z)
		hero.reset_physics_interpolation()
		var side := f.cross(Vector3.UP)
		for i in 20:
			await tree.process_frame
		interiors.sit_on(seat, false, 3.2)
		t = 0.0
		while t < 8.0:
			await tree.process_frame
			t += get_process_delta_time()
			if interiors.sitting.get("phase", "") == "on":
				sat = true
			if sat and interiors.sitting.is_empty():
				stood = true
			mc.global_position = hip + side * 2.3 + f * 1.3 + Vector3(0, 1.2, 0)
			mc.look_at(hip + f * 0.3 + Vector3(0, 0.7, 0), Vector3.UP)
	print("ACTSHOTS thrown=%d landed=%d sat=%s stood=%s cap=%s" % [fists.thrown, fists.landed, sat, stood, Acts.sit_ready()])
	tree.quit()


## Development check (godot --write-movie out.avi --fixed-fps 30 -- --moveshots): the player standing, walking,
## running, turning sharply, sprinting and stopping on a quiet road, filmed from the side and from behind, so the
## movement can be judged frame by frame (MOVE_CAM=back for the view from behind)
## Run with QS_GAIT_AUDIT=1 QS_GAIT_DIR=/tmp/gait and --fixed-fps 30 for the
## actual desktop game's posture/foot-contact regression test, including jumps.
## QS_GAIT_RENDER=1 captures sampled frames; QS_GAIT_FRAMES=1 saves a private
## 15 FPS image sequence for review instead of recording every rendered frame.
func _move_shots() -> void:
	var tree := get_tree()
	var sampled_render := OS.get_environment("QS_GAIT_RENDER") == "1" and DisplayServer.get_name() != "headless"
	if sampled_render: RenderingServer.render_loop_enabled = false
	for i in 60:
		await tree.physics_frame
	daynight.mode = 1
	daynight.apply(true)
	weather.set_mode(1)
	weather._snap()
	if traffic and OS.get_environment("MOVE_TRAFFIC") == "0":
		traffic.process_mode = Node.PROCESS_MODE_DISABLED
		traffic.visible = false
	# on the road next to the crossing (no cars), the road running along z
	var rp := Vector3(11.0, 0.0, 24.0)
	var k := 0
	while City.on_pavement(rp.x, rp.z) and k < 40:
		rp.x -= 0.5
		k += 1
	rp.x -= 2.5
	hero.global_position = City.lift(Vector3(rp.x, City.ROAD_Y, rp.z + 14.0)) + Vector3(0, 0.3, 0)
	hero.yaw = PI
	hero.reset_physics_interpolation()
	cam_yaw = 0.0
	var mc := Camera3D.new()
	mc.fov = 50.0
	add_child(mc)
	mc.make_current()
	var back := OS.get_environment("MOVE_CAM") == "back"
	for ch in get_children():
		if ch is CanvasLayer and (ch as CanvasLayer).layer >= 0:
			(ch as CanvasLayer).visible = false
	var follow := hero.global_position
	# the script: [seconds, input x, input y (-1 forward), sprint, walk, cam_yaw]
	var plan := [[1.5, 0, 0, false, false, 0.0], [3.5, 0, -1, false, true, 0.0], [3.0, 0, -1, false, false, 0.0],
		[1.6, -1, 0, false, false, 0.0], [1.2, 0, -1, false, false, 0.0], [2.2, 0, -1, true, false, 0.0], [1.6, 0, 0, false, false, 0.0],
		[2.6, 0, 1, false, false, 0.0], [1.4, 0, 0, false, false, 0.0], [2.4, 0, 1, false, true, 0.0], [1.5, 0, 0, false, false, 0.0]]
	var t_all := 0.0
	var audit := OS.get_environment("QS_GAIT_AUDIT") == "1"
	var capture_frames := OS.get_environment("QS_GAIT_FRAMES") == "1" and sampled_render
	var frame_id := 0
	var audit_path := OS.get_environment("QS_GAIT_DIR")
	var report: FileAccess
	var skin = get_node("ActorSkin")
	var step := 0
	var audit_frames := 0
	var audit_bad := 0
	var audit_air := 0
	var audit_max_speed := 0.0
	if audit:
		if audit_path.is_empty(): audit_path = "user://locomotion_audit"
		audit_path = ProjectSettings.globalize_path(audit_path)
		DirAccess.make_dir_recursive_absolute(audit_path)
		report = FileAccess.open(audit_path.path_join("gait.csv"), FileAccess.WRITE)
		if not report:
			push_error("Cannot write movement audit")
			tree.quit(1)
			return
		report.store_line("phase,t,speed,clip,hip,head,neck_pitch,shoulder_pitch,left_foot_y,right_foot_y,left_foot_x,left_foot_z,right_foot_x,right_foot_z,left_toe_y,right_toe_y,source_left_toe_y,source_right_toe_y,left_hand_side,right_hand_side,left_elbow_side,right_elbow_side,left_hand_y,right_hand_y,grounded")
		plan.append([1.4, 0, 0, false, false, 0.0])
		plan.append([1.5, 0, -1, false, false, 0.0])
	for st in plan:
		var t := 0.0
		step += 1
		var saved := false
		var stage_frame := 0
		var jump_at := 0.1 if step==12 else 0.55
		var jump_started := false
		hero.walk_mode = st[4]
		cam_yaw = st[5]
		for a in ["move_left", "move_right", "move_fwd", "move_back", "sprint"]:
			Input.action_release(a)
		if st[1] < 0: Input.action_press("move_left")
		if st[1] > 0: Input.action_press("move_right")
		if st[2] < 0: Input.action_press("move_fwd")
		if st[2] > 0: Input.action_press("move_back")
		if st[3]: Input.action_press("sprint")
		while t < float(st[0]):
			await tree.process_frame
			var dt := get_process_delta_time()
			t += dt
			t_all += dt
			if audit:
				if step>=12 and not jump_started and t>=jump_at:
					Input.action_press("jump")
					jump_started=true
				elif jump_started and t>jump_at+0.12:
					Input.action_release("jump")
				var sk: Skeleton3D = skin.dst
				if sk:
					var hip := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_Hip")).origin
					var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_Head")).origin
					var neck := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_NeckTwist01")).origin
					var chest := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_Spine02")).origin
					var left := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_L_Foot")).origin
					var right := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_R_Foot")).origin
					var fwd := Vector3(sin(hero.yaw),0,cos(hero.yaw))
					var neck_pitch := rad_to_deg(atan2((head-neck).dot(fwd),(head-neck).y))
					var shoulder_pitch := rad_to_deg(atan2((neck-chest).dot(fwd),(neck-chest).y))
					var lt := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_L_ToeBase")).origin
					var rt := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_R_ToeBase")).origin
					var sl := hero.skel.global_transform * hero.skel.get_bone_global_pose(hero.skel.find_bone("LeftToeBase")).origin
					var sr := hero.skel.global_transform * hero.skel.get_bone_global_pose(hero.skel.find_bone("RightToeBase")).origin
					var lh := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_L_Hand")).origin
					var rh := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_R_Hand")).origin
					var le := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_L_Forearm")).origin
					var re := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("CC_Base_R_Forearm")).origin
					var side := Vector3(cos(hero.yaw),0,-sin(hero.yaw))
					audit_frames+=1
					var speed:=Vector2(hero.velocity.x,hero.velocity.z).length()
					audit_max_speed=maxf(audit_max_speed,speed)
					if not hero.is_on_floor() and step>=12: audit_air+=1
					# Skip the initial teleport and settling frames. The visible
					# rig must stay on one locomotion path and shoes above the road.
					var posture_bad:=false
					if t>0.8:
						match step:
							2, 10:
								# A walk is not a slow jog: wrists hang near the hips and
								# the two foot tracks are separated instead of crossing.
								posture_bad=absf(neck_pitch)>22.0 or absf(shoulder_pitch)>8.0
								posture_bad=posture_bad or maxf(lh.y,rh.y)>hip.y+0.055 or (left-right).dot(side)<0.10
							3: posture_bad=absf(neck_pitch)>23.0 or absf(shoulder_pitch)>13.0
							6: posture_bad=absf(neck_pitch)>27.0 or absf(shoulder_pitch)>19.0
					if step>1 and (skin.current!="Locomotion" or (hero.is_on_floor() and minf(lt.y,rt.y)<hero.global_position.y-0.015) or posture_bad):
						audit_bad+=1
					report.store_csv_line(PackedStringArray([step,t,Vector2(hero.velocity.x,hero.velocity.z).length(),skin.current,hip.y-hero.position.y,head.y-hero.position.y,neck_pitch,shoulder_pitch,left.y-hero.position.y,right.y-hero.position.y,left.x,left.z,right.x,right.z,lt.y-hero.position.y,rt.y-hero.position.y,sl.y-hero.position.y,sr.y-hero.position.y,(lh-hip).dot(side),(rh-hip).dot(side),(le-hip).dot(side),(re-hip).dot(side),lh.y-hero.position.y,rh.y-hero.position.y,hero.is_on_floor()]))
			follow = follow.lerp(hero.global_position, 1.0 - exp(-3.0 * dt))
			var off := Vector3(0, 1.5, 5.2) if back else Vector3(3.4 if sampled_render else 6.0, 1.3, 0.0)
			if back:
				var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
				off = -f * 4.6 + Vector3(0, 1.6, 0)
			mc.global_position = follow + off
			mc.look_at(follow + Vector3(0, 0.95, 0), Vector3.UP)
			stage_frame += 1
			if capture_frames and step in [2,3,12,13] and stage_frame%2==0:
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg(audit_path.path_join("motion_%04d.jpg" % frame_id),0.90)
				frame_id += 1
			if audit and not saved and t > float(st[0])*0.65 and DisplayServer.get_name() != "headless":
				saved = true
				if sampled_render: RenderingServer.force_draw(false)
				else: await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(audit_path.path_join("stage_%02d.png" % step))
	for a in ["move_left", "move_right", "move_fwd", "move_back", "sprint"]:
		Input.action_release(a)
	if report: report.close()
	if audit: Input.action_release("jump")
	if audit:
		var ok:=audit_frames>600 and audit_air>10 and audit_max_speed>5.5 and audit_bad==0
		print("LOCOMOTION_AUDIT frames=",audit_frames," air=",audit_air," bad=",audit_bad," speed=",audit_max_speed," ok=",ok)
		if not ok and OS.get_environment("QS_LOCOMOTION_LEGACY")!="1":
			tree.quit(1)
			return
	print("MOVESHOTS done t=%.1f anim=%s" % [t_all, "loco" if hero.loco else ("mm" if hero.mm else "none")])
	tree.quit()


## --hitch with HITCH_MODE=census: what the camera would draw at the start spot, grouped by owner, so the
## heavy groups can be found without a GPU (draw = one mesh surface in view within its draw range)
func _census() -> void:
	var cpos := cam.global_position
	var planes := cam.get_frustum()
	var groups := {}
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is GeometryInstance3D) or not (n as Node3D).is_visible_in_tree():
			continue
		var gi := n as GeometryInstance3D
		var aabb := gi.global_transform * gi.get_aabb()
		var c := aabb.get_center()
		var r := aabb.size.length() * 0.5
		var inside := true
		for pl in planes:
			if pl.distance_to(c) > r:
				inside = false
				break
		if not inside:
			continue
		var d := cpos.distance_to(c) - r
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end:
			continue
		if gi.visibility_range_begin > 0.0 and d < gi.visibility_range_begin:
			continue
		var surf := 1
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			surf = (n as MeshInstance3D).mesh.get_surface_count()
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			surf = (n as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		var owner_n: Node = n
		var key := ""
		while owner_n != null and owner_n != self:
			if owner_n.get_script() != null:
				key = (owner_n.get_script() as Script).resource_path.get_file()
				break
			owner_n = owner_n.get_parent()
		key += " " + n.get_class() + (" shadow" if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "")
		if OS.get_environment("CENSUS_MESH") != "" and n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
			var mmx := (n as MultiMeshInstance3D).multimesh
			key += " %s n=%d" % [(mmx.mesh.resource_path.get_file() + mmx.mesh.resource_name) if mmx.mesh else "-", mmx.visible_instance_count if mmx.visible_instance_count >= 0 else mmx.instance_count]
		if not groups.has(key):
			groups[key] = [0, 0]
		groups[key][0] += 1
		groups[key][1] += surf
	var ks: Array = groups.keys()
	ks.sort_custom(func(a, b): return groups[a][1] > groups[b][1])
	var tot := 0
	for k in ks:
		tot += groups[k][1]
		print("CENSUS %5d draws %5d nodes  %s" % [groups[k][1], groups[k][0], k])
	print("CENSUS total draws ", tot)
	get_tree().quit()


## godot -- --measure with MEASURE_DRAWS=1: draw calls of the camera pass that each kind of thing costs at the
## first spot, found by hiding one kind at a time (occlusion and draw ranges included, unlike the census)
func _measure_draws() -> void:
	var groups := {}
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is GeometryInstance3D) or not (n as Node3D).visible:
			continue
		var key := ""
		var o: Node = n
		while o != null and o != self:
			if o.get_script() != null:
				key = (o.get_script() as Script).resource_path.get_file()
				break
			o = o.get_parent()
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var mm := (n as MultiMeshInstance3D).multimesh
			key += " MM " + (mm.mesh.resource_path.get_file() + mm.mesh.resource_name if (mm.mesh.resource_path + mm.mesh.resource_name) != "" else "surf%d" % mm.mesh.get_surface_count())
		else:
			key += " " + n.get_class()
		if not groups.has(key):
			groups[key] = []
		groups[key].append(n)
	var vp := get_viewport()
	var spot := city.spawn_point
	hero.global_position = spot
	hero.reset_physics_interpolation()
	cam_yaw = 0.0
	cam_pitch = 0.12
	quality = 0
	shadows = OS.get_environment("MEASURE_DRAWS") == "2"
	_apply_quality()
	for i in 10:
		await get_tree().process_frame
	var base := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var rows := []
	for k in groups:
		for nd in groups[k]:
			nd.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		var t := vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		for nd in groups[k]:
			nd.visible = true
		if base - t > 0:
			rows.append([base - t, k, (groups[k] as Array).size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("DRAWS base=", base)
	for r in rows.slice(0, 45):
		print("DRAWS %4d  %s  x%d" % [r[0], r[1], r[2]])
	get_tree().quit()


## Exercise the same spawn, enter, drive, and exit functions used by the player.
func _tracker_test() -> void:
	var tree := get_tree()
	for i in 120:
		await tree.physics_frame
	var tracker: Car = null
	var count := 0
	for c in cars:
		if c.model_id == Car.TRACKER_ID:
			tracker = c
			count += 1
	if tracker == null:
		push_error("TRACKER TEST missing dedicated car")
		tree.quit(2)
		return
	var distance := tracker.global_position.distance_to(city.spawn_point)
	var fwd := 0
	var rear := 0
	for wheel_node in tracker._wheels:
		if wheel_node.use_as_traction:
			fwd += 1
			if not wheel_node.use_as_steering:
				rear += 1
	print("TRACKER TEST count=", count, " spawn distance=", distance, " wheels=", tracker._wheels.size(), " driven=", fwd, " rear driven=", rear)
	var passed := count == 1 and tracker._wheels.size() == 4 and fwd == 2 and rear == 0
	hero.global_position = tracker.door_point() + Vector3(0, 0.1, 0)
	hero.reset_physics_interpolation()
	await tree.physics_frame
	_begin_entry()
	for i in 420:
		if car == tracker:
			break
		await tree.physics_frame
	print("TRACKER TEST entered=", car == tracker, " phase=", _entry.get("phase", "-"), " door=", tracker._door != null, " actual=", car.model_id if car else "none")
	passed = passed and car == tracker
	for i in 75:
		await tree.physics_frame
	var p := tracker.global_position
	Input.action_press("move_fwd")
	for i in 120:
		await tree.physics_frame
	Input.action_release("move_fwd")
	var moved := tracker.global_position.distance_to(p)
	print("TRACKER TEST driven distance=", moved, " speed=", tracker.speed_kmh())
	passed = passed and moved > 1.0
	# Settle to exercise the normal stationary exit transition.
	tracker.linear_velocity = Vector3.ZERO
	tracker.angular_velocity = Vector3.ZERO
	if car == tracker:
		_begin_exit()
	for i in 180:
		await tree.physics_frame
	print("TRACKER TEST exited=", car == null, " PASS=", passed and car == null and _exit.is_empty())
	tree.quit(0 if passed and car == null and _exit.is_empty() else 2)


## tests: a place on one of the two mountain roads, seen along the road (dir 1 on, -1 back), from `up` metres above it
func _hill_view(w: MountainRoad.Way, s: float, dir: float, up: float, on: float) -> void:
	var from := w.at(maxf(s, 0.0), MountainRoad.LANE * signf(dir))
	if s < 0.0:                                 # from the city's side: |dir| metres down Motrid street
		from = w.at(0.0) - w.along(1.0) * absf(dir)
		from.y = City.walk_y(from.x, from.z)
	var to := w.at(maxf(s, 0.0) + on * signf(dir)) if s >= 0.0 else w.at(60.0)
	if s > 0.0 and s < 5.0:
		to = from - w.along(s) * on
	var t := to - from
	_view_at(from + Vector3.UP * 0.2, atan2(-t.x, -t.z), -atan2(t.y, Vector2(t.x, t.z).length()))


## the last leg of --mountain=test (MTN_ONLY=home: nothing else)
func _mountain_home(res: Dictionary, goal: MountainRoad.Spot) -> void:
	var tree := get_tree()
	var hz := float(Engine.physics_ticks_per_second)
	var m := hills
	var f := m.climb.along(1.0)
	var t := 0.0
	var worst := 0.0
	# and home again by the same road
	m.put(car, m.climb, 320.0, -MountainRoad.LANE, true)
	goal = MountainRoad.Spot.new(m.climb, Vector3(0, 0, 0))
	t = 0.0
	worst = 0.0
	# (home is a car's length or eight down the street the road starts from)
	while t < 110.0 and (car.global_position - m.climb.at(0.0)).dot(f) > -36.0:
		var w := m.place(car.global_position)
		if w.way == m.climb and w.s < 9.0:
			var l: Vector3 = car.global_transform.affine_inverse() * (m.climb.at(0.0, -MountainRoad.LANE) - f * 45.0)
			_mtn_keys(0.3, clampf(atan2(l.x, l.z) * 2.0, -1.0, 1.0), false)
		else:
			_mtn_pilot(15.0, goal)
			if w.way == m.climb and w.s < m.climb.length - 12.0:
				worst = maxf(worst, absf(w.off))
		if OS.get_environment("MTN_TRACE") == "1" and int(t * hz) % int(3.0 * hz) == 0:
			print("MTNTRACE home t=", snappedf(t, 0.1), " s=", snappedf(w.s, 1.0), " off=", snappedf(w.off, 0.1), " v=", snappedf(car.linear_velocity.length(), 0.1), " at=", car.global_position.snapped(Vector3.ONE * 0.1), " up=", snappedf(car.global_basis.y.y, 0.01))
		await tree.physics_frame
		t += 1.0 / hz
	_mtn_keys(0, 0, true)
	for i in 60:
		await tree.physics_frame
	_mtn_keys(0, 0, false)
	res.down = [snappedf(t, 0.1), snappedf(worst, 0.1), mountain == null, snappedf(car.global_position.y - City.walk_y(car.global_position.x, car.global_position.z), 0.01), car.drift_k]


## the mountain road: pictures from fixed places (MTN="way,s,off,up:way,s,off,up;…", way 0 the road up, 1 the loop) into
## dir, or (dir "test") a drive up from the city, round the loop and back
func _mountain_test(dir: String) -> void:
	while _warming:
		await get_tree().process_frame
	if dir == "test":
		await _mountain_drive()
		return
	if dir == "film":
		await _shirin_film()
		return
	DirAccess.make_dir_recursive_absolute(dir)
	test_cam = true
	hud_layer.visible = OS.get_environment("HUD") == "1"
	var i := 0
	for q in OS.get_environment("MTN_PROBE").split(";", false):        # "x,z;…": what lies there
		var xz := q.split_floats(",")
		hero.global_position = Vector3(xz[0] + 9.0, -60.0, xz[1])
		hills.pass_.finish()
		if cam:
			cam.global_position = hero.global_position + Vector3(0, 3, 6)
		for k in 60:
			await get_tree().physics_frame
		var ray := PhysicsRayQueryParameters3D.create(Vector3(xz[0], 90.0, xz[1]), Vector3(xz[0], -120.0, xz[1]))
		ray.exclude = [hero.get_rid()]
		var out := "PROBE " + q
		for k in 4:
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty():
				break
			out += "  %.3f %s" % [hit.position.y, str((hit.collider as Node).get_path()).trim_prefix("/root/Main/")]
			ray.exclude = ray.exclude + [hit.rid]
		print(out)
	for shot in OS.get_environment("MTN").split(";", false):
		var ab := shot.split(":")
		var a := ab[0].split_floats(",")
		var b := ab[1].split_floats(",")
		var w := [hills.climb, hills.loop, hills.pass_.up, hills.pass_.ring]
		hero.global_position = (w[int(a[0])] as MountainRoad.Way).at(a[1], 3.0) + Vector3.UP * 0.2
		await get_tree().create_timer(0.6).timeout
		if ab.size() > 2 and absf(daynight.hours - float(ab[2])) > 0.01:          # ("…:hour")
			daynight.hours = float(ab[2])
			daynight.set_mode(0)
			await get_tree().create_timer(4.0).timeout
		cam.fov = float(OS.get_environment("FOV")) if OS.get_environment("FOV") != "" else 50.0
		cam.global_position = (w[int(a[0])] as MountainRoad.Way).at(a[1], a[2]) + Vector3.UP * a[3]
		cam.look_at((w[int(b[0])] as MountainRoad.Way).at(b[1], b[2]) + Vector3.UP * b[3])
		for k in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/m%d.jpg" % [dir, i], 0.93)
		print("MOUNTAIN shot ", i, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()


## --mountain=film (with --write-movie): a flight along the road to Shirin: the ring road, over the bridge, up over the
## quarters and down into a street. Keys: [way, s, off, up, look ahead, look up, seconds to the next]
func _shirin_film() -> void:
	test_cam = true
	hud_layer.visible = false
	var w := [hills.climb, hills.loop]
	var keys := [[0, 10150.0, 2.0, 3.0, 120.0, 2.0, 6.0], [0, 10730.0, 2.0, 2.5, 150.0, 8.0, 6.0], [0, 11120.0, 2.0, 3.0, 120.0, 16.0, 6.0],
		[0, 11300.0, -230.0, 95.0, -170.0, 0.0, 8.0], [1, 400.0, -150.0, 120.0, 300.0, -20.0, 7.0], [1, 800.0, 2.0, 6.0, 60.0, 2.0, 6.0],
		[1, 1000.0, 2.0, 2.0, 50.0, 2.0, 0.0]]
	var fps := 30.0
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		var n := int(float(a[6]) * fps)
		for f in n:
			var u := float(f) / n
			u = u * u * (3.0 - 2.0 * u)
			var wa: MountainRoad.Way = w[int(a[0])]
			var wb: MountainRoad.Way = w[int(b[0])]
			var pa: Vector3 = wa.at(a[1], a[2]) + Vector3.UP * float(a[3])
			var pb: Vector3 = wb.at(b[1], b[2]) + Vector3.UP * float(b[3])
			var la: Vector3 = wa.at(a[1] + a[4], 0.0) + Vector3.UP * float(a[5])
			var lb: Vector3 = wb.at(b[1] + b[4], 0.0) + Vector3.UP * float(b[5])
			var p: Vector3 = pa.lerp(pb, u)
			hero.global_position = Vector3(p.x, MountainRoad.ground(p.x, p.z) + 0.1, p.z)
			cam.fov = 55.0
			cam.global_position = p
			cam.look_at(la.lerp(lb, u))
			await get_tree().process_frame
	get_tree().quit()


## a driver for the test: holds the lane towards a place, brakes for the bends (keys pressed as a player would)
func _mtn_pilot(top: float, goal: MountainRoad.Spot = null, off := MountainRoad.LANE) -> void:
	var me := hills.place(car.global_position, hills.here)
	var speed := car.linear_velocity.length()
	var step := func(d: float) -> Array: return hills.toward(me, goal, d) if goal else [me.way, me.s + d, 1.0]
	var a: Array = step.call(5.0 + speed * 0.32)
	var l: Vector3 = car.global_transform.affine_inverse() * (a[0] as MountainRoad.Way).at(a[1], off * float(a[2]))
	var want := top
	for k in 8:
		var q: Array = step.call(k * 7.0)
		want = minf(want, sqrt(5.0 / maxf(absf((q[0] as MountainRoad.Way).turn(q[1])), 0.001) + 2.0 * 5.0 * k * 7.0) * 0.9)
	if goal and goal.way != me.way:             # the turn at the junction
		want = minf(want, sqrt(25.0 + 2.0 * 4.0 * maxf(absf(me.way.gap(me.s, hills.join if me.way == hills.loop else me.way.length)) - 10.0, 0.0)))
	# behind whoever stands or drives in front (Shirin's streets have lights, and queues before them)
	var mine := car.global_transform.affine_inverse()
	for o: Node3D in traffic.cars + traffic.peds:
		var r: Vector3 = mine * o.global_position
		if r.z > 0.5 and r.z < 60.0 and absf(r.x) < 1.9 + r.z * 0.02 and absf(r.y) < 3.0:
			var on: float = maxf(o.speed * o.global_transform.basis.z.dot(car.global_transform.basis.z), 0.0) if o is TrafficCar else 0.0
			want = minf(want, on + sqrt(2.0 * 4.0 * maxf(r.z - 8.5, 0.0)))
			if want < 0.5 and OS.get_environment("MTN_TRACE") == "1" and Engine.get_physics_frames() % 300 == 0:
				print("MTNWAIT behind ", o.name, " ", o.get_class(), " at ", r.snappedf(0.1), " speed ", o.speed if o is TrafficCar else -1.0, " asleep ", o.asleep if o is TrafficCar else false, " waits for ", o.behind if o is TrafficCar else "-", " gap ", o.gap if o is TrafficCar else 0.0, " hold ", o.hold if o is TrafficCar else 0.0, " stuck ", o.stuck if o is TrafficCar else 0.0, " over ", o._over if o is TrafficCar else false, " visible ", o.visible, " there ", (o.global_position).snappedf(0.1))
	# caught against a car it has run into: back a little, then on, as anybody would
	_mtn_stood = _mtn_stood + get_physics_process_delta_time() if speed < 0.7 and want > 1.0 or _mtn_stood > 3.0 else 0.0
	if _mtn_stood > 3.0:
		if _mtn_stood > 5.0:
			_mtn_stood = 0.0
		_mtn_keys(-0.7, clampf(-l.x * 0.5, -1.0, 1.0), false)
		return
	_mtn_keys(clampf((want - speed) * 0.5, -1.0, 1.0), clampf(atan2(l.x, l.z) * 2.0, -1.0, 1.0), false)


var _mtn_stood := 0.0


func _mtn_keys(th: float, st: float, hb: bool) -> void:
	for a in [["move_fwd", th], ["move_back", -th], ["move_left", st], ["move_right", -st], ["handbrake", 1.0 if hb else 0.0]]:
		if a[1] > 0.01:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


## the police cars taken off the road, so that what is in the air can be looked at in peace
func _mtn_alone() -> void:
	for u in police.units:
		if is_instance_valid(u.car):
			u.car.queue_free()
	police.units.clear()


## --mountain=test: in the player's own car from Motrid street to Shirin's ring of streets without a stop or a loading
## screen (the ring road, the cloverleaf, the bridge), a lap, a slide, out over the field, the speed
## camera, the police, the Apache only at five stars, and back into the city
## v162: from the end of the town's road up to the mountain's loop, once round it, and then over the edge
func _mountain_ring(res: Dictionary) -> bool:
	var tree := get_tree()
	var hz := float(Engine.physics_ticks_per_second)
	var m := hills
	var h := m.pass_
	m.put(car, h.up, 200.0, MountainRoad.LANE)
	h.finish()
	var goal := MountainRoad.Spot.new(h.ring, Vector3(fposmod(h.join + 60.0, h.ring.length), 0, 0))
	var t := 0.0
	var low := 9.0
	var high := -9.0
	var edge := -99.0
	var slow := 99.0
	var bump := 0.0
	var vy := 0.0
	var at_ := ""
	while t < 110.0:
		_mtn_pilot(24.0, goal)
		await tree.physics_frame
		t += 1.0 / hz
		var w := m.place(car.global_position, m.here)
		var d := car.global_position.y - w.at().y
		low = minf(low, d)
		high = maxf(high, d)
		if absf(car.linear_velocity.y - vy) > bump and t > 1.0:
			bump = absf(car.linear_velocity.y - vy)
			at_ = "%s %d" % ["up" if w.way == h.up else "ring", int(w.s)]
		vy = car.linear_velocity.y
		if t > 6.0:
			slow = minf(slow, car.linear_velocity.length())
		if w.way == h.up:
			edge = maxf(edge, absf(w.off) - h.up.wide(w.s))
		if w.way == h.ring and absf(h.ring.gap(w.s, goal.s)) < 8.0:
			break
	res.up = [snappedf(t, 0.1), snappedf(low, 0.01), snappedf(high, 0.01), snappedf(edge, 0.1), snappedf(slow, 0.1), snappedf(bump, 0.01), at_, snappedf(car.damage, 0.01), h._post_down.size()]
	var gone := 0.0
	var s0 := m.here.s
	var worst := 0.0
	var fast := 0.0
	t = 0.0
	low = 9.0
	high = -9.0
	bump = 0.0
	while gone < h.ring.length - 20.0 and t < 150.0:
		_mtn_pilot(26.0)
		await tree.physics_frame
		t += 1.0 / hz
		var w := m.place(car.global_position, m.here)
		if w.way == h.ring:
			gone += h.ring.gap(s0, w.s)
			s0 = w.s
			worst = maxf(worst, absf(w.off - MountainRoad.LANE))
			low = minf(low, car.global_position.y - w.at().y)
			high = maxf(high, car.global_position.y - w.at().y)
			if absf(car.linear_velocity.y - vy) > bump:
				bump = absf(car.linear_velocity.y - vy)
				at_ = "ring %d" % int(w.s)
		vy = car.linear_velocity.y
		fast = maxf(fast, car.speed_kmh())
	res.lap = [int(gone), int(t), snappedf(worst, 0.1), snappedf(low, 0.01), snappedf(high, 0.01), int(fast), snappedf(bump, 0.01), at_, snappedf(car.damage, 0.01), h._post_down.size()]
	# a post met on the way, and over the edge
	m.put(car, h.ring, 800.0, 0.0)
	var out := h.ring.right_at(800)         # (the rock is on the other side)
	car.global_transform.basis = Basis.looking_at(-out, Vector3.UP)
	car.linear_velocity = out * 15.0
	sound._prev_vel = car.linear_velocity
	var y0 := car.global_position.y
	var far := 0.0
	var jump := 0.0
	var was := car.global_position
	t = 0.0
	var fell := 0.0
	while t < 9.0:
		_mtn_keys(0.0, 0.0, false)
		await tree.physics_frame
		t += 1.0 / hz
		if car == null:
			break
		jump = maxf(jump, car.global_position.distance_to(was) - 60.0 / hz)
		was = car.global_position
		fell = maxf(fell, y0 - was.y)
		far = maxf(far, h.ring.at(800.0).distance_to(was))
	print("SHIRIN at ", m.origin)
	res.over = [h._post_down.size(), snappedf(fell, 0.1), snappedf(far, 0.1), snappedf(jump, 0.1), snappedf(car.damage, 0.01) if car else -1.0, car != null]
	return res.up[0] < 100.0 and res.up[1] > -0.4 and res.up[3] < 0.0 and res.up[7] < 0.02 and res.lap[0] > h.ring.length - 25.0 and res.lap[2] < 3.5 \
		and res.lap[3] > -0.4 and res.lap[8] < 0.02 and res.lap[9] == 0 and fell > 5.0


func _mountain_drive() -> void:
	var tree := get_tree()
	var hz := float(Engine.physics_ticks_per_second)
	var res := {}
	var m := hills
	var own: Car = cars[0]
	_seat_in(own)
	var f := m.climb.along(1.0)
	var start := m.climb.at(0.0) - f * 70.0 + m.climb.right_at(0) * MountainRoad.LANE
	start.y = City.walk_y(start.x, start.z) + 0.4
	own.freeze = false
	own.global_transform = Transform3D(Basis.looking_at(-Vector3(f.x, 0, f.z), Vector3.UP), start)
	own.linear_velocity = Vector3.ZERO
	own.reset_physics_interpolation()
	sound._prev_vel = Vector3.ZERO
	if OS.get_environment("MTN_FROM") != "":
		m.put(own, m.climb, float(OS.get_environment("MTN_FROM")), MountainRoad.LANE)
	for i in 60:
		await tree.physics_frame
	if OS.get_environment("MTN_ONLY") == "home":
		await _mountain_home(res, null)
		print("MOUNTAINTEST home ", res)
		tree.quit()
		return
	if OS.get_environment("MTN_ONLY") == "ring":
		var fine := await _mountain_ring(res)
		print("MOUNTAINTEST ring ", res, " ok=", fine)
		tree.quit(0 if fine else 1)
		return
	var stars0 := police.stars
	# out of the city and up: straight on along the street, then by the road
	var felt := func() -> String:
		var l := ""
		for o: Node3D in car.get_colliding_bodies():
			l += " %s@%s" % [str(o.get_path()).trim_prefix("/root/Main/"), o.global_position.snappedf(0.1)]
		return l + " keys %.1f %.1f" % [Input.get_axis("move_back", "move_fwd"), Input.get_axis("move_right", "move_left")]
	var t := 0.0
	var worst := 0.0
	var edge := -99.0
	var low := 9.0
	var slowest := 99.0
	var goal := MountainRoad.Spot.new(m.loop, Vector3(m.join + 60.0, 0, 0))
	var seen_up := -1.0
	var up_limit := m.climb.length / 17.0 + 40.0
	while t < up_limit:
		if car.global_position.z > City.Z0 - 2.0:
			var l: Vector3 = car.global_transform.affine_inverse() * (m.climb.at(4.0, MountainRoad.LANE) + f * 6.0)
			_mtn_keys(clampf((12.0 - car.linear_velocity.length()) * 0.5, -1.0, 1.0), clampf(atan2(l.x, l.z) * 2.0, -1.0, 1.0), false)
		else:
			if seen_up < 0.0:
				seen_up = t
			_mtn_pilot(25.0, goal)
			var w := m.place(car.global_position, m.here)
			if t > seen_up + 1.0:
				slowest = minf(slowest, car.linear_velocity.length())
			if w.way == m.climb and w.s < m.climb.length - 12.0:
				worst = maxf(worst, absf(w.off))
				edge = maxf(edge, absf(w.off) - m.climb.wide(w.s))
			low = minf(low, car.global_position.y - w.at().y)
			if w.way == m.loop and absf(m.loop.gap(w.s, goal.s)) < 8.0:
				break
			if OS.get_environment("MTN_TRACE") == "1" and int(t * hz) % int(5.0 * hz) == 0:
				print("MTNTRACE t=", snappedf(t, 0.1), " s=", snappedf(w.s, 1.0), " way=", "climb" if w.way == m.climb else "loop", " off=", snappedf(w.off, 0.1), " v=", snappedf(car.linear_velocity.length(), 0.1), " p=", car.global_position.snapped(Vector3.ONE * 0.1), " dmg=", snappedf(own.damage, 0.01))
		if OS.get_environment("MTN_TRACE") == "1" and int(t * hz) % int(hz) == 0 and t < 60.0:
			print("MTNFELT ", snappedf(t, 0.1), " ", car.global_position.snappedf(0.1), " v ", snappedf(car.linear_velocity.length(), 0.1), felt.call())
		await tree.physics_frame
		t += 1.0 / hz
	res.up = [snappedf(t, 0.1), snappedf(worst, 0.1), snappedf(edge, 0.1), snappedf(low, 0.01), snappedf(slowest, 0.1), snappedf(own.damage, 0.01), mountain != null, m.pass_._post_down.size()]
	var ok_up: bool = t < up_limit - 5.0 and edge < -1.0 and low > -0.4 and own.damage < 0.02 and mountain != null and m.pass_._post_down.is_empty()
	print("MOUNTAINTEST up ", res.up, " ok=", ok_up)
	# a lap
	var s0 := m.here.s
	var gone := 0.0
	worst = 0.0
	low = 9.0
	t = 0.0
	var fast := 0.0
	while gone < m.loop.length - 20.0 and t < m.loop.length / 15.0 + 150.0:         # (with time to wait at the lights)
		_mtn_pilot(18.0)
		await tree.physics_frame
		t += 1.0 / hz
		var w := m.place(car.global_position, m.here)
		if w.way == m.loop:
			gone += m.loop.gap(s0, w.s)
			s0 = w.s
			if absf(m.loop.gap(w.s, m.join)) > 30.0:            # (at the T with Shirin's street the car may cut in)
				worst = maxf(worst, absf(w.off - MountainRoad.LANE))
				low = minf(low, car.global_position.y - w.at().y)
		fast = maxf(fast, car.speed_kmh())
		if OS.get_environment("MTN_TRACE") == "1" and int(t * hz) % int(5.0 * hz) == 0:
			print("MTNLAP t=", snappedf(t, 0.1), " s=", snappedf(w.s, 1.0), " way=", "climb" if w.way == m.climb else "loop", " gone=", int(gone), " off=", snappedf(w.off, 0.1), " v=", snappedf(car.linear_velocity.length(), 0.1), " p=", car.global_position.snapped(Vector3.ONE * 0.1), " dmg=", snappedf(own.damage, 0.01))
	res.lap = [int(gone), int(t), snappedf(worst, 0.1), snappedf(low, 0.01), int(fast), police.stars, m.pass_._post_down.size()]
	var ok_lap: bool = gone > m.loop.length - 25.0 and worst < 5.5 and low > -0.5 and police.stars == stars0
	print("MOUNTAINTEST lap ", res.lap, " ok=", ok_lap)
	# a slide begun with the handbrake and held on the throttle, in the film's bend
	m.best_slide = 0.0
	var best_s := 0.0
	var sharp := 0.0
	for i in m.loop.bend.size():
		if absf(m.loop.bend[i]) > sharp:
			sharp = absf(m.loop.bend[i])
			best_s = float(i)
	var way := signf(m.loop.turn(best_s))
	m.put(car, m.loop, best_s - 40.0, MountainRoad.LANE)
	car.linear_velocity = m.loop.along(best_s - 40.0) * 19.0
	sound._prev_vel = car.linear_velocity
	t = 0.0
	var angle := 0.0
	while t < 7.0:
		var w := m.place(car.global_position, m.here)
		var d := m.loop.gap(best_s, w.s)
		var v := car.linear_velocity
		var slip := atan2(v.dot(car.global_basis.x), maxf(v.dot(car.global_basis.z), 0.5))      # + : the tail hangs out to the right
		angle = maxf(angle, absf(slip) if v.length() > 7.0 else 0.0)
		if d < -24.0:
			_mtn_pilot(19.0)
		elif d < -14.0:
			_mtn_keys(0.6, way, true)
		else:
			var turn := v.normalized().cross(m.loop.along(w.s + 7.0)).y                # where the road goes, seen from where the car goes
			_mtn_keys(0.9, clampf(turn * 3.0 + w.off * 0.16, -1.0, 1.0), false)
		await tree.physics_frame
		t += 1.0 / hz
	_mtn_keys(0, 0, false)
	res.slide = [snappedf(m.best_slide, 0.1), snappedf(rad_to_deg(angle), 1.0), tyres.made, tyres.drawn]
	# off the road over the field (out of town, on the land along the road up), and back on the road
	m.put(car, m.climb, 4200.0, 0.0)
	var out := m.climb.right_at(4200)
	car.global_transform.basis = Basis.looking_at(-out, Vector3.UP)
	car.linear_velocity = out * 17.0
	var before := m.pass_._post_down.size()
	var deep := 0.0
	t = 0.0
	while t < 9.0:
		await tree.physics_frame
		t += 1.0 / hz
		deep = minf(deep, car.global_position.y - m.land_y(car.global_position.x, car.global_position.z))
	res.wear = snappedf(car.damage, 0.01)
	res.fell = [m.pass_._post_down.size() - before, snappedf(deep, 0.1), snappedf(car.global_position.y - m.place(car.global_position).at().y, 0.01)]
	# the speed camera, and the police cars it brings
	police.reset()
	police.cool_down = 0.0
	m.put(car, m.loop, MountainRoad.RADARS[0] - 30.0, MountainRoad.LANE)
	car.linear_velocity = m.loop.along(MountainRoad.RADARS[0] - 30.0) * 30.0
	sound._prev_vel = car.linear_velocity
	t = 0.0
	while t < 2.0:
		_mtn_keys(0.4, 0.0, false)
		await tree.physics_frame
		t += 1.0 / hz
	res.radar = police.stars
	police.stars = maxi(police.stars, 2)
	t = 0.0
	var near_ := 999.0
	var lost := 0
	while t < 28.0 and near_ > 9.0 and car:
		police.health = 100.0
		_mtn_pilot(15.0)
		await tree.physics_frame
		t += 1.0 / hz
		if car == null:
			break
		for u in police.units:
			var c: Car = u.car
			if is_instance_valid(c):
				near_ = minf(near_, c.global_position.distance_to(car.global_position))
	for u in police.units:
		if is_instance_valid(u.car) and u.car.global_position.y < m.place(u.car.global_position).at().y - 5.0:
			lost += 1
	res.police = [police.units.size(), snappedf(near_, 0.1), lost, snappedf(t, 0.1)]
	print("MOUNTAINTEST so far ", res)
	police.reset()
	police.cool_down = 0.0
	# four stars: an empty sky; five: the Apache, up from below the edge
	police.stars = 4
	for i in int(3.0 * hz):
		police.health = 100.0
		police.stars = 4
		_mtn_alone()
		_mtn_pilot(13.0)
		await tree.physics_frame
	res.sky_at_4 = police.heli_on
	police.stars = 5
	await tree.physics_frame
	await tree.physics_frame
	var from: float = police.heli.global_position.y - m.here.at().y if police.heli else 0.0
	var close := 999.0
	var up := -99.0
	t = 0.0
	while t < 14.0:
		police.health = 100.0
		police.stars = 5
		_mtn_alone()
		_mtn_pilot(13.0)
		await tree.physics_frame
		t += 1.0 / hz
		var hp: Vector3 = police.heli.global_position
		close = minf(close, Vector2(hp.x - car.global_position.x, hp.z - car.global_position.z).length())
		up = hp.y - m.here.at().y
	res.apache = [police.heli_on, snappedf(from, 0.1), snappedf(close, 0.1), snappedf(up, 0.1)]
	police.reset()
	police.cool_down = 0.0
	await _mountain_home(res, goal)
	# (v162: the player's car slides everywhere, so the handbrake run must hang the tail out, but not turn the car round)
	var ok: bool = ok_up and ok_lap and res.slide[1] > 20.0 and res.slide[1] < 70.0 and res.fell[1] > -1.5 \
		and absf(res.fell[2]) < 0.6 and res.radar == 1 and res.police[0] >= 1 and res.police[1] < 30.0 and not res.sky_at_4 \
		and res.apache[0] and res.apache[1] > 10.0 and res.apache[2] < 60.0 and res.apache[3] > 3.0 and res.apache[3] < 40.0 \
		and t < 105.0 and res.down[1] < 4.5 and res.down[2] and absf(res.down[3]) < 0.4 and res.down[4] == 1.0
	print("MOUNTAINTEST ", res, " ok=", ok)
	tree.quit(0 if ok else 1)


## v165: the same done with a keyboard and a mouse (it needs a screen): Tab, a click on the small map, a click on a street,
## M to go back; then M alone; then the button of the menu
func _map_hands(shot: Callable) -> bool:
	var key := func(k: Key):
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			e.keycode = k
			e.pressed = down
			Input.parse_input_event(e)
			await get_tree().process_frame
			await get_tree().process_frame
	var click := func(p: Vector2):
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			e.pressed = down
			e.position = get_viewport().get_screen_transform() * p
			e.global_position = e.position
			Input.parse_input_event(e)
			await get_tree().process_frame
			await get_tree().process_frame
	var res := {}
	var gone := Input.MOUSE_MODE_CAPTURED
	var out := Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = gone
	await shot.call("hand0")
	var mid := minimap.global_position + Vector2.ONE * Minimap.R * 0.76
	await key.call(KEY_TAB)
	res.tab = Input.mouse_mode == out and not citymap.visible
	await shot.call("hand1")
	await click.call(Vector2(900, 300))
	res.elsewhere = Input.mouse_mode == gone and not citymap.visible and fists.thrown == 0
	await key.call(KEY_TAB)
	await click.call(mid)
	res.small = citymap.visible and Input.mouse_mode == out
	await click.call(Vector2(500, 300))
	res.mark = guide.own != null and citymap.visible and Input.mouse_mode == out
	await shot.call("hand2")
	await key.call(KEY_M)
	res.back = not citymap.visible and Input.mouse_mode == gone and not get_tree().paused and guide.own != null
	await shot.call("hand3")
	guide.mark(null)
	await key.call(KEY_M)
	await click.call(Vector2(620, 420))
	res.m = citymap.visible and Input.mouse_mode == out and guide.own != null
	await key.call(KEY_ESCAPE)
	res.esc = not citymap.visible and not menu.visible and Input.mouse_mode == gone
	guide.mark(null)
	_show_menu(true)
	await shot.call("hand4")
	var b: Button = menu.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with("Xarita"))[0]
	await click.call(b.get_global_rect().get_center())
	res.menu = citymap.visible and not menu.visible and Input.mouse_mode == out
	await key.call(KEY_M)
	res.end = not citymap.visible and not get_tree().paused and Input.mouse_mode == gone and fists.thrown == 0
	print("MAPHANDS ", res)
	return not res.values().has(false)


## v139: pictures of the big map and of the way it shows (godot -- --maptest=DIR), and checks that a way is found to every
## place on its list
func _map_test(dir: String) -> void:
	while _boot_building or _warming or is_instance_valid(_boot_cover):
		await get_tree().process_frame
	for i in 40:
		await get_tree().physics_frame
	var ok := true
	var here := hero.global_position
	for q: Array in [["Registon", Vector3(839, 0, -253)], ["vokzal", Vector3(-3166, 0, -3560)], ["tog", hills.pass_.ring.at(hills.pass_.join + 600.0)], ["shirin", hills.loop.at(hills.join + 900.0)], ["bulvar oxiri", Vector3(-616, 0, 1100)],
			["krash", city.gates.crash.origin]]:
		guide.mark(q[1], q[0])
		var gap := guide.pts[-1].distance_to(Vector3(q[1].x, guide.pts[-1].y, q[1].z)) if guide.pts.size() > 1 else -1.0
		var jump := 0.0
		for i in range(1, guide.pts.size()):
			jump = maxf(jump, guide.pts[i].distance_to(guide.pts[i - 1]))
		var good := guide.pts.size() > 1 and gap < 120.0 and jump < 25.0
		ok = ok and good
		print("MAPWAY %s metres=%d turns=%d gap=%.0f jump=%.1f ok=%s" % [q[0], guide.cum[-1] if guide.pts.size() > 1 else -1, guide.turns.size(), gap, jump, good])
	guide.mark(null)
	print("MAPTEST ok=", ok)
	if dir != "":
		var shot := func(n: String):
			for i in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(dir + "/%s.jpg" % n, 0.9)
			print("SHOT ", n)
		ok = await _map_hands(shot) and ok
		print("MAPTEST hands ok=", ok)
		citymap.open()
		await shot.call("map0")
		citymap._tap(citymap._screen(Vector2(842, -200)))
		await shot.call("map1")
		citymap._go(citymap._me(), 1.6)
		await shot.call("map2")
		citymap._mark_at(Vector3(-3166, 0, -3560), "Temir yoʻl vokzali")
		await shot.call("map3")
		guide.mark(Vector3(839, 0, -253), "Registon")
		citymap.close()
		var at := guide.pts[6]
		var to := guide.pts[16]
		hero.global_position = at + Vector3(0, 0.3, 0)
		hero.reset_physics_interpolation()
		cam_yaw = atan2(-(to.x - at.x), -(to.z - at.z))
		for i in 60:
			await get_tree().physics_frame
		await shot.call("way1")
		guide.mark(null)
		await _signal_shots(dir, shot)
	get_tree().quit()


## the traffic lights from the driver's seat: far off, near, a zebra's own
func _signal_shots(_dir: String, shot: Callable) -> void:
	var net: RoadNet = city.net
	var seen := {}
	for i in net.edges.size():
		var e := net.edges[i]
		if e.phase < 0 or e.length < 110.0 or not net.cross_lit[e.b] or seen.has(e.rank) or seen.size() >= 3:
			continue
		seen[e.rank] = true
		for back: float in [100.0, 45.0, 16.0]:
			var p := net.at3(i, e.stop - back, e.lanes[-1])
			var q := net.at3(i, e.stop, e.lanes[-1])
			_look_from(p, q + Vector3(0, 3.0, 0))
			for k in 40:
				await get_tree().physics_frame
			await shot.call("sg_%d_%d" % [e.rank, back])


## for whoever looks for what is heavy: the triangles in sight, by the branch of the scene they hang on
func _who_draws() -> void:
	var cam := get_viewport().get_camera_3d()
	var planes := cam.get_frustum()
	var sum := {}
	for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D):
			continue
		var box := g.global_transform * g.get_aabb()
		var seen := true
		for q: Plane in planes:
			seen = seen and q.distance_to(box.get_support(-q.normal)) < 0.0
		var far := cam.global_position.distance_to(box.get_center())
		if not seen or g.visibility_range_end > 0.0 and far > g.visibility_range_end or g.visibility_range_begin > far:
			continue
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else (g as MultiMeshInstance3D).multimesh.mesh
		if m == null:
			continue
		var t := 0
		for i in m.get_surface_count():
			var a: int = m.surface_get_array_index_len(i) if m is ArrayMesh else 0
			t += (a if a > 0 else int(m.surface_get_array_len(i)) if m is ArrayMesh else 36) / 3
		var c := (g as MultiMeshInstance3D).multimesh.instance_count if g is MultiMeshInstance3D else 1
		var path := String(g.get_path()).split("/")
		var key := "/".join(path.slice(3, 5)) + (" M" if g is MultiMeshInstance3D else "")
		if not sum.has(key):
			sum[key] = [0, 0, 0]
		sum[key][0] += t * c
		sum[key][1] += m.get_surface_count()
		sum[key][2] += c
	var keys := sum.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sum[a][0] > sum[b][0])
	for k: String in keys.slice(0, 14):
		print("WHO ", k, " tris=", sum[k][0], " draws=", sum[k][1], " things=", sum[k][2])


## v139: pictures for the city's windows (godot -- --panes=DIR): the finished rooms as one sees them through their own
## window, nobody in them, and the street all round for what the glass mirrors. tools/samarkand/blender/panes.py packs them.
func _pane_shots(dir: String) -> void:
	while _boot_building or _warming or is_instance_valid(_boot_cover):
		await get_tree().process_frame
	hud_layer.visible = false
	var eye := Camera3D.new()
	add_child(eye)
	eye.near = 0.05
	eye.far = 1500.0
	var take := func(n: String, at: Vector3, to: Vector3, fov: float):
		hero.global_position = at + Vector3(0, -1.0, 0)
		hero.velocity = Vector3.ZERO
		hero.visible = false
		eye.global_position = at
		eye.look_at(to)
		eye.fov = fov
		eye.current = true
		for i in 25:
			await get_tree().process_frame
			hero.global_position = at + Vector3(0, -1.0, 0)
			eye.current = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/%s.png" % n)
		print("PANE ", n)
	var done := {}
	for pl: Dictionary in interiors.places:
		if done.has(pl.kind) or not pl.kind in ["shop", "cafe", "restaurant", "clothes", "showroom"]:
			continue
		done[pl.kind] = true
		var root: Node3D = pl.root
		var half: Vector3 = pl.half
		interiors.wake(pl) if interiors.has_method("wake") else null
		for x: float in [-0.5, 0.0, 0.5]:
			for npc in pl.get("people", []) + pl.get("staff", []):
				if npc is Node3D:
					npc.visible = false
			await take.call("%s_%d" % [pl.kind, roundi(x * 10.0)], root.to_global(Vector3(half.x * x, 1.75, half.z - 0.35)), root.to_global(Vector3(half.x * x * 0.9, 1.45, 0.0)), 62.0)
	var o := Vector3(-641.5, 0, -436.0)
	o.y = City.hy(o.x, o.z) + 2.0
	for k in 8:
		await take.call("ring_%d" % k, o, o + Vector3(sin(k * TAU / 8.0), 0.18, -cos(k * TAU / 8.0)), 52.0)
	get_tree().quit()
