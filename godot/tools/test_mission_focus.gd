extends SceneTree
## Actual Missions ticks and the map/compass selectors, in a light fixture.
## Does not load the city or external character/car resources.

class HeroStub extends Node3D:
	var velocity := Vector3.ZERO

class InteriorStub extends Node:
	var places: Array = []
	var _people: Array = []
	func _heist_state() -> int:
		return 1

class PoliceStub extends Node:
	var stars := 0
	var cool_down := 0.0
	var units: Array = []
	func crime(level: int) -> void:
		stars = level

class ArsenalStub extends Node:
	var kind := 1
	func select(k: int) -> void:
		kind = k

class GameFixture extends Node3D:
	var city: City
	var car: Car
	var hero: HeroStub
	var interiors: InteriorStub
	var police: PoliceStub
	var arsenal: ArsenalStub
	var missions: Missions
	var cam: Camera3D
	var crash_gate: Node3D
	var mountain = null
	var hills: MountainRoad = null
	var _test_mode := false
	var money := 0
	var _time := 0.0
	var messages: Array = []
	func show_msg(message: String, _duration: float) -> void:
		messages.append(message)
	func add_place(kind: String, pos: Vector3) -> Node3D:
		var place := Node3D.new()
		add_child(place)
		place.position = pos
		interiors.places.append({"kind": kind, "root": place, "half": Vector3(4, 4, 4)})
		return place

var failures := 0
var game: GameFixture
var missions: Missions
var minimap: Minimap
var compass: Compass
var bank_a: Node3D
var bank_b: Node3D
var shop: Node3D
var cafe: Node3D
var photo_dir := ""

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, title: String) -> void:
	print("MISSION_FOCUS ", "PASS " if ok else "FAIL ", title)
	if not ok:
		failures += 1

func _start(kind: String, place: Node3D = null) -> Dictionary:
	for s in missions._starts:
		if s.kind == kind and (place == null or s.place == place):
			return s
	return {}

func _world_starts() -> int:
	var visible_starts := 0
	for s in missions._starts:
		if (s.node as Node3D).is_visible_in_tree():
			visible_starts += 1
	return visible_starts

func _map_has_place(place: Node3D) -> bool:
	for pl in minimap._places_for_map():
		if pl.root == place:
			return true
	return false

func _focus_check(note: String, has_goal: bool) -> void:
	compass._process(0.0)
	_check(_world_starts() == 0 and missions.starts_for_map().is_empty(), note + " (world + minimap start pins hidden)")
	_check((missions.goal_for_map() != null) == has_goal and (compass._goal != null) == has_goal, note + " (single active goal/compass)")
	_check(_map_has_place(cafe), note + " (unrelated city service stays available)")
	_check(missions.hud_text() != "", note + " (active mission HUD stays visible)")

func _snapshot(name: String) -> void:
	if photo_dir == "" or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	pic.save_png(photo_dir.path_join(name + ".png"))

func _run() -> void:
	photo_dir = OS.get_environment("QS_MISSION_SHOTS")
	if photo_dir != "":
		DirAccess.make_dir_recursive_absolute(photo_dir)
	game = GameFixture.new()
	root.add_child(game)
	# the real streets, so that routes, bus stops and kerbs are those of the game
	var streets: Dictionary = load("res://models/samarkand/net.res").more
	City._load_land(streets)
	City.roads = RoadNet.new()
	City.roads.setup(streets)
	game.city = City.new()
	game.add_child(game.city)
	game.city.spawn_point = Vector3(-28, 0, 0)
	game.city.bus_stops = []
	for q: Array in streets.stops:
		game.city.bus_stops.append(Transform3D(Basis.IDENTITY, Vector3(q[0], 0, q[2])))
	game.city.repair_spots = [Vector3(80, 0, 80)]
	game.hero = HeroStub.new()
	game.add_child(game.hero)
	game.hero.position = Vector3(0, 0, -25)
	game.interiors = InteriorStub.new()
	game.add_child(game.interiors)
	bank_a = game.add_place("bank", Vector3(-30, 0, 0))
	bank_b = game.add_place("bank", Vector3(30, 0, 0))
	shop = game.add_place("shop", Vector3(0, 0, -8))
	cafe = game.add_place("cafe", Vector3(0, 0, 28))
	game.police = PoliceStub.new()
	game.add_child(game.police)
	game.arsenal = ArsenalStub.new()
	game.add_child(game.arsenal)
	# Optional render proof: neutral test floor, no synthetic mission UI.
	# The beams, rings, minimap and compass are the production game objects.
	if photo_dir != "":
		var stage := WorldEnvironment.new()
		stage.environment = Environment.new()
		stage.environment.background_mode = Environment.BG_COLOR
		stage.environment.background_color = Color("#687c92")
		stage.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		stage.environment.ambient_light_color = Color.WHITE
		stage.environment.ambient_light_energy = 0.6
		game.add_child(stage)
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(220, 220)
		ground.mesh = plane
		ground.position.y = -0.04
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#30363c")
		ground.material_override = mat
		game.add_child(ground)
	game.cam = Camera3D.new()
	game.add_child(game.cam)
	game.cam.global_position = Vector3(0, 56, 70)
	game.cam.look_at(Vector3.ZERO)
	game.cam.make_current()
	missions = Missions.new()
	game.missions = missions
	game.add_child(missions)
	missions.setup(game)
	minimap = Minimap.new()
	minimap.setup(game)
	minimap.position = Vector2(14, 60)
	game.add_child(minimap)
	compass = Compass.new()
	compass.setup(game)
	compass.position = Vector2(210, 8)
	game.add_child(compass)
	await process_frame
	var total := missions._starts.size()
	_check(total == 7 and _world_starts() == total and missions.starts_for_map().size() == total, "idle: all eligible mission start markers exist")
	_check(_map_has_place(bank_a) and _map_has_place(bank_b) and _map_has_place(shop) and _map_has_place(cafe), "idle: building map icons visible")
	await _snapshot("01_idle")

	# Start by actually walking into the chosen entrance marker.
	game.hero.global_position = _start("bank", bank_b).pos
	missions.tick(0.016)
	_check(missions.active == "bank" and missions._active_start.place == bank_b, "specific bank start selected by player")
	_focus_check("bank entry", true)
	_check(missions.goal_for_map() == _start("bank", bank_b).pos and missions._goal.is_visible_in_tree(), "active blue entrance marker stays in world")
	_check(not _map_has_place(shop) and not _map_has_place(bank_a) and not _map_has_place(bank_b), "no unrelated bank/shop or duplicate active map pin")
	await _snapshot("02_focused_bank")
	# Cross another mission location and call start directly: neither may steal focus.
	game.hero.global_position = _start("delivery").pos
	missions.tick(0.016)
	missions._begin("shop")
	_check(missions.active == "bank" and missions.goal_for_map() == _start("bank", bank_b).pos, "other start cannot replace active mission")
	missions.on_robbed("bank")
	game.police.stars = 2
	_focus_check("bank escape or vault stage", false)
	_check(_map_has_place(bank_b) and not _map_has_place(bank_a) and not _map_has_place(shop), "only correct active bank location remains")
	missions.on_heist("loot")
	_check(not _map_has_place(bank_b) and missions.goal_for_map() == null, "escape after vault has no obsolete entrance target")
	missions.on_heist("safe")
	_check(missions.active == "" and game.money == Missions.REWARD.bank * 2, "real completion and reward")
	_check(_world_starts() == total - 2 and missions.starts_for_map().size() == total - 2, "completion restores eligible starts synchronously; bank cooldown stays dark")
	_check(not _map_has_place(bank_a) and not _map_has_place(bank_b) and _map_has_place(shop), "map places honor completion cooldown")
	_check(missions.hud_text() == "" and missions.goal_for_map() == null, "completed mission HUD and goal cleared")
	await _snapshot("03_completed")
	# Observe a cooldown expire while another mission is active.
	game.hero.global_position = _start("shop").pos
	missions.tick(0.016)
	_check(missions.active == "shop", "next eligible mission starts")
	missions._done_t["bank"] = 0.05
	missions.tick(0.06)
	_focus_check("cooldown expiry during another mission", true)
	_check(not _map_has_place(bank_a) and not _map_has_place(bank_b), "expired cooldown still hidden during active job")
	missions.on_respawn()
	_check(missions.active == "" and _world_starts() == total - 1 and missions.starts_for_map().size() == total - 1, "respawn/cancel restores eligible bank starts but failed shop stays dark")
	missions._begin("shop")
	_check(missions.active == "", "cannot restart cooled-down job directly")
	game.hero.global_position = Vector3(0, 0, 50)
	missions.tick(21.0)
	_check(_world_starts() == total and missions.starts_for_map().size() == total, "cooldown expiration restores mission start")

	# A delivery has no fixed waypoint until the player actually enters a car.
	game.hero.global_position = _start("delivery").pos
	missions.tick(0.016)
	_check(missions.active == "delivery" and missions.step == 0, "walking start enters delivery")
	_focus_check("delivery waiting for a car", false)
	game.car = Car.new()
	game.car.freeze = true
	game.add_child(game.car)
	game.car.global_position = game.hero.global_position
	missions.tick(0.016)
	_check(missions.step == 1, "delivery begins navigating when a car is entered")
	_focus_check("delivery destination", true)
	game.car.global_position = missions.goal_for_map()
	missions.tick(0.016)
	_check(missions.active == "" and _world_starts() == total - 1, "delivery destination completes and frees other markers")
	# Let delivery cooldown expire outside every start.
	game.car.global_position = Vector3(200, 0, 200)
	missions.tick(91.0)
	_check(_world_starts() == total, "delivery cooldown restores start")
	# Drive into the real taxi marker. The pickup, dropoff and completion all
	# use ordinary tick() and the real mission goal, not a fabricated marker.
	game.car.global_position = _start("taxi").pos
	missions.tick(0.016)
	_check(missions.active == "taxi" and missions.step == 0, "driving start enters taxi mission")
	_focus_check("taxi pickup", true)
	var first_goal: Vector3 = missions.goal_for_map()
	game.car.global_position = first_goal
	missions.tick(0.016)
	_check(missions.step == 1, "taxi reaches pickup")
	_focus_check("taxi dropoff", true)
	game.car.global_position = missions.goal_for_map()
	missions.tick(0.016)
	_check(missions.active == "" and _world_starts() == total - 1, "taxi completion releases other markers immediately")
	_check(not missions.starts_for_map().has(_start("taxi").pos), "taxi cooldown absent on map")
	game.car.global_position = _start("race").pos
	missions.tick(0.016)
	_check(missions.active == "race", "driving start enters race")
	_focus_check("race checkpoint", true)
	var active_cp: Vector3 = missions.goal_for_map()
	var next_cp: Vector3 = missions._route[1] if missions._route.size() > 1 else active_cp
	game.car.global_position = active_cp
	missions.tick(0.016)
	_check(missions._cp == 1 and missions.goal_for_map() == next_cp, "race displays next checkpoint, not previous one")
	_focus_check("next race checkpoint", true)
	missions.timer = 0.01
	missions.tick(0.016)
	_check(missions.active == "" and missions.goal_for_map() == null and missions._done_t.has("race"), "time-out hides failed mission and clears waypoint")
	_check(_world_starts() == total - 2, "time-out restores eligible starts, leaves both cooldowns hidden")
	# No point exists for the escape objective; HUD remains enabled, no fake waypoint.
	game.car.global_position = _start("escape").pos
	missions.tick(0.016)
	_check(missions.active == "escape" and game.police.stars == 3, "escape starts by driving into marker")
	_focus_check("escape without fixed destination", false)
	game.police.stars = 0
	missions.tick(0.016)
	_check(missions.active == "" and missions.goal_for_map() == null and _world_starts() == total - 3, "escape success releases focus")
	_check(not missions._done_t.has(""), "cooldown keys are real missions only")
	print("MISSION_FOCUS RESULT failures=", failures)
	game.free()
	quit(1 if failures else 0)
