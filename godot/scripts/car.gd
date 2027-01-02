class_name Car
extends VehicleBody3D
## A drivable car built from one of the web game's OpenX vehicle GLBs (a "Body" plus wheel nodes W_<axle>_<side>).
## The GLB's forward axis is +X, turned here to +Z, the forward direction of VehicleBody3D.

const PAINTS := [Color(0.08, 0.08, 0.09), Color(0.85, 0.86, 0.87), Color(0.55, 0.56, 0.58), Color(0.6, 0.06, 0.06),
	Color(0.07, 0.17, 0.4), Color(0.9, 0.9, 0.92), Color(0.2, 0.22, 0.2), Color(0.45, 0.35, 0.22)]

const TRACKER_ID := "chevrolet_tracker_redline"
const AS_MADE := Color(0, 0, 0, 0)     ## no paint of our own: the car keeps the colour its model was published with

var model_id := ""
var livery := ""               ## the picture on its sides: "taxi", "police", "amb", an advert, or nothing
var paint_color := Color.BLACK
var driver: Node = null
var max_engine := 5200.0
var max_brake := 110.0
var max_steer := 0.55
var top_speed := 50.0
var tune := 0                  ## engine upgrade level bought at a workshop (only the player's car gets it)
var length := 4.5
var half_width := 0.9
var roof := 1.45               ## top of the body, in the car's frame
var floor_y := 0.0             ## the ground under the tyres, in the car's frame
var _steer := 0.0
var _wheels: Array[VehicleWheel3D] = []
var _leans: Array = []         ## [wheel, its model, lean]: a lowered car's wheels stand tilted (camber), as it was built
var _brakes: Array = []        ## [front wheel, its brake caliper, where that sits]: it steers and rides with the wheel but does not turn
const ACROSS := Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0))     ## the models' axes in the car's: -90 degrees about up
const FLIP := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))      ## the engine turns every rolling wheel into its mirror image (that lit two-sided rims from behind: silver ones looked black); this turns the model back
const LEANING := {"nissan_350z_2003": 10.0}      ## models whose wheels lean (degrees) in their very shape, not by the turn of the wheel's node
var pulling_off := false              ## the driven wheels spin: a hard start with all the power
var braking := 0.0             ## 0..1 how hard the driver is braking (the sounds read it)
var _drive_force := 0.0
var _brk_now := 0.0            ## brake pressure as it builds up and lets go
## Player vehicle drivetrain estimates, matched to this game's own model roster (not certified factory data).
## Unknown trim variants keep the original all-wheel traction.
const FRONT_DRIVE := [
	"chevrolet_cobalt_2014", "chevrolet_gentra", "daewoo_nexia_2", "chevrolet_malibu_2022",
	"toyota_corolla_2014", "chevrolet_tracker_redline", "dacia_duster_2010", "mini_countryman_2017",
	"generic_compact_2007", "generic_sedan_1995", "fiat_ducato_2014"]
const REAR_DRIVE := [
	"nissan_350z_2003", "mercedes_sl65amg_2008_black", "generic_hatchback_2011",
	"generic_sedan_1990", "generic_sedan_1991", "generic_sedan_1994", "generic_sedan_1998",
	"generic_sedan_1999", "generic_sedan_2003", "generic_wagon_1980", "generic_van_1992",
	"mercedes_sprinter_2006", "iveco_daily_1982", "iveco_daily_2019", "mazda_titan_1992",
	"shacman_x6000_2019"]
const SPORT_DRIVE := ["nissan_350z_2003", "mercedes_sl65amg_2008_black", "nissan_skyline_gtr_1989",
	"audi_tt_2014_roadster", "generic_hatchback_2011", "generic_sedan_2003"]
const DRIVE_GEARS := [0.0, 0.17, 0.32, 0.48, 0.66, 0.88, 1.16]
var drive_layout := "AWD"
var wheelbase := 2.6
var drive_gear := 1            ## virtual automatic used by both wheel torque and engine recording mixer
var drive_rpm := 850.0
var drive_load := 0.0
var drive_shift := 0.0
var ground_contact_ratio := 0.0
var _electric := false
var _diesel := false
var _sport := false
var _utility := false
var _service_brake_scale := 1.55
var _handbrake_grip := 0.94
var drift_k := 0.0                    ## 1 for the player's own car: a slide begun with the handbrake is held on the throttle
var _hold := 0.0                      ## how much of a held slide is going on
var _loose := 0.0                     ## how far the tyres have let go sideways
var _roll_was: Array[float] = []
var _course_was := 0.0
var _course_rate := 0.0
var _let_go := 0.0                    ## seconds the wheel has not been held into the slide
var _slide_v := 0.0                   ## the speed the slide keeps, m/s
var _slope := Vector3.UP              ## the slope of the ground last stood on, and how long ago
var _slope_t := 9.0
var _rolling_drag_area := 0.65
var _traction_pressure := 1.0
var _abs_pressure: Array[float] = []
var _parking_pressure := 0.0
var handbraking := false
var _mis: Array = []
var _model: Node3D = null
var _far: MeshInstance3D = null      ## the one-draw copy shown from far away (attach_far)
static var night_k := 0.0               ## 0 by day, 1 at night: tail lights glow, headlights are on
static var head_mats: Array = []        ## every headlight material, lit together at dusk
static var _head_cache := {}
var _shadow := true
## the driver's door (the model's D_L, or D_R where the wheel is on the right), swung on its hinge: 0 shut .. 1 open
var door_open := 0.0
var door_want := 0.0
var side := 1.0                       ## which side the driver sits on: 1 left, -1 right
var _door: Node3D = null
var _door_rest := Basis()
var _hinge := Vector3.ZERO            ## the door's hinge in the car's frame
var _door_len := 1.1
var _door_shut_t := -1.0              ## seconds until the door swings shut by itself (swing_door)
const DOOR_ANGLE := 1.1               ## about 63 degrees


## The models in the streets this time: the ones every Uzbek street is full of, and some of the others, drawn anew each
## start. All of them at once would fill the memory of a small computer.
const USUAL := ["chevrolet_cobalt_2014", "chevrolet_gentra", "daewoo_nexia_2", "generic_van_1992", "toyota_corolla_2014",
	"mercedes_sprinter_2006"]
static var _today: Array = []


static func todays(pool: Array, light: bool, always_same: bool) -> Array:
	if _today.is_empty():
		var rng := RandomNumberGenerator.new()
		if always_same:
			rng.seed = 77
		else:
			rng.randomize()
		var others: Array = pool.filter(func(id): return not id in USUAL)
		_today = USUAL.duplicate()
		for k in mini(Phone.makes() if Phone.on() else 12 if light else 20, others.size()):
			_today.append(others.pop_at(rng.randi() % others.size()))
	return _today


static func create(id: String, paint := -1, color := Color(0, 0, 0, 0), dress := "") -> Car:
	var sc := load("res://assets/vehicles/" + id + ".glb") as PackedScene
	if sc == null:
		return null
	var c := Car.new()
	c.model_id = id
	var m := sc.instantiate() as Node3D
	if id==TRACKER_ID:preload("res://scripts/tracker_portal.gd").apply(m)
	c._setup(m, paint, color)
	c.livery = dress
	Livery.dress(c, m, dress, id)
	CarDamage.attach(c)
	Car.link_far(c._far, c._mis)
	return c


func _setup(model: Node3D, paint: int, forced := Color(0, 0, 0, 0)) -> void:
	mass = 1250.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	can_sleep = true
	add_to_group(&"car")
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	model.rotation.y = -PI / 2.0
	add_child(model)
	_mis = _meshes(model)
	for mi in _mis:
		(mi as GeometryInstance3D).visibility_range_end = Car.draw_range
		(mi as GeometryInstance3D).visibility_range_end_margin = 20.0
		(mi as GeometryInstance3D).lod_bias = Car.lod
	# the colour its author gave it, unless one was chosen
	var color: Color = forced if forced.a > 0.0 else (PAINTS[paint % PAINTS.size()] if paint >= 0 else AS_MADE)
	if model_id == TRACKER_ID:
		color = Color(0.018, 0.020, 0.024)
	paint_color = color
	var box := AABB()
	var first := true
	var wheel_nodes: Array = []
	for ch in model.get_children():
		if ch is Node3D and ch.name.begins_with("W_"):
			wheel_nodes.append(ch)
	tune_materials(model, color, self)
	_model = model
	_far = Car.attach_far(model, model_id, color, _mis)
	side = Seat.side_of(model_id)
	_door = model.get_node_or_null("D_L" if side > 0.0 else "D_R") as Node3D
	if _door:
		_door_rest = _door.basis
		_hinge = _rel_xform(_door, self).origin
		var db := AABB()
		var df := true
		for mi in _meshes(_door):
			var b3: AABB = _rel_xform(mi, self) * (mi as MeshInstance3D).mesh.get_aabb()
			db = b3 if df else db.merge(b3)
			df = false
		_door_len = clampf(_hinge.z - db.position.z, 0.7, 1.6)
	# overall size in the car's frame (after the -90 degree turn)
	for mi in _meshes(model):
		var xf: Transform3D = _rel_xform(mi, self)
		var b: AABB = xf * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	length = box.size.z
	half_width = box.size.x / 2.0
	var ground := box.position.y
	set_process(false)
	# wheels: a VehicleWheel3D at each wheel centre, the wheel mesh moved under it so it spins and steers
	var radius := 0.33
	for wn in wheel_nodes:
		var wmesh_box := AABB()
		var f2 := true
		for mi in _meshes(wn):
			var b2: AABB = Transform3D((wn as Node3D).basis) * _rel_xform(mi, wn) * mi.mesh.get_aabb()
			wmesh_box = b2 if f2 else wmesh_box.merge(b2)
			f2 = false
		# Measured tyre radius from the high-resolution Tracker mesh, independent of trim.
		radius = 0.324996 if model_id == TRACKER_ID else maxf(0.25, wmesh_box.size.y / 2.0)
		var centre: Vector3 = _rel_xform(wn, self).origin
		var vw := VehicleWheel3D.new()
		var front: bool = centre.z > 0.0
		vw.use_as_steering = front
		vw.use_as_traction = true   # model-specific driven axle is assigned after mass/geometry are known
		vw.wheel_radius = radius
		# Higher rebound damping arrests the second hop on landing.
		vw.wheel_rest_length = 0.12
		vw.suspension_travel = 0.14
		var sport_spring := model_id in SPORT_DRIVE
		vw.suspension_stiffness = 125.0 if sport_spring else (88.0 if box.size.y > 1.7 else 100.0)
		vw.suspension_max_force = 30000.0
		vw.damping_compression = 2.1
		vw.damping_relaxation = 3.1
		vw.wheel_friction_slip = 2.2 if front else 2.0
		vw.wheel_roll_influence = 0.07 if sport_spring else (0.12 if box.size.y > 1.7 else 0.09)
		if model_id == TRACKER_ID:
			vw.suspension_stiffness = 90.0
			vw.suspension_travel = 0.16
			vw.damping_compression = 2.35
			vw.damping_relaxation = 3.45
			vw.wheel_roll_influence = 0.10
		# the VehicleWheel3D's own origin is the wheel centre (it hangs rest_length below its mount point)
		# on its springs the car stands as high above its wheels as its author built it
		# Godot's normalized spring force supports its portion of curb mass after compression.
		# Compensate the measured spring's static sag so the authored stance stays unchanged.
		var standing_sag := 9.81 / (4.0 * vw.suspension_stiffness)
		vw.transform = Transform3D(FLIP, centre + Vector3(0, vw.wheel_rest_length - standing_sag, 0))
		# A frozen or teleported VehicleWheel can retain the previous world pose.
		vw.set_meta("axle_local", centre)
		add_child(vw)
		var stood := (wn as Node3D).transform
		# The imported scene root is no longer an ancestor after reparenting.
		wn.owner = null
		wn.get_parent().remove_child(wn)
		vw.add_child(wn)
		(wn as Node3D).position = Vector3.ZERO
		var lean := (wn as Node3D).basis.orthonormalized()
		var upright := Basis.IDENTITY       # stands such a wheel up straight, so that it turns true
		if LEANING.has(model_id):
			lean = Basis(Vector3(1, 0, 0), deg_to_rad(LEANING[model_id]) * (1.0 if centre.x > 0.0 else -1.0))
			upright = lean.inverse()
		(wn as Node3D).basis = FLIP * ACROSS
		_wheels.append(vw)
		var still := model.get_node_or_null(NodePath("H" + String(wn.name).substr(1))) as Node3D
		if still == null and LEANING.has(model_id):
			still = Car.part_caliper(wn as MeshInstance3D, stood, model)
			if still:
				_mis.append(still)
		if still:
			_brakes.append([vw, still, still.transform])
		if not lean.is_equal_approx(Basis.IDENTITY):
			_leans.append([vw, wn, ACROSS * lean * ACROSS.inverse(), Basis.IDENTITY, upright])
		ground = minf(ground, centre.y - radius)
	# a lorry with two axles at the back: that pair shares the load of one, so the cab end keeps its share
	if _wheels.size() > 4:
		var behind: Array = _wheels.filter(func(w): return not w.use_as_steering)
		for w in behind:
			var share := 2.0 / behind.size()
			w.suspension_stiffness *= share
			w.damping_compression *= share
			w.damping_relaxation *= share
	set_physics_process(not _leans.is_empty() or not _brakes.is_empty())
	roof = box.end.y
	floor_y = ground
	# body collision: the hull from just above the wheels' contact to the roof
	var cs := CollisionShape3D.new()
	# Separate the greenhouse from the lower body. The roof no longer
	# extends to both bumpers, and bonnet corners have a chamfer.
	var sh := ConvexPolygonShape3D.new()
	var bottom := ground + radius * 0.75
	var tall := box.size.y>1.63
	var pts := PackedVector3Array()
	var centre := box.get_center()
	for side in [-1.0,1.0]:
		for end in [-1.0,1.0]:
			var x:float=half_width*side
			var z:float=box.size.z*end
			for y in [bottom,ground+box.size.y*(0.65 if tall else 0.57)]:
				pts.append(Vector3(x*0.96,y,z*0.419))
				pts.append(Vector3(x*0.75,y,z*0.485))
			var edge:float=(0.39 if tall else 0.29) if end<0 else (0.23 if tall else 0.16)
			pts.append(Vector3(x*0.76,box.end.y,z*edge))
	sh.points=pts
	sh.margin=0.015
	cs.shape=sh
	cs.position=Vector3(centre.x,0,centre.z)
	add_child(cs)
	# Approximate curb-loaded CG above the road: not below the axles for every car.
	# The real wheelbase/tyre contacts and anti-roll damping now keep the body stable.
	var cg_height := clampf(box.size.y * 0.31, 0.38, 0.80)
	center_of_mass = Vector3(0, ground + cg_height, box.get_center().z * 0.5)
	angular_damp = 0.6
	# (the engine's own drag of a tenth of the speed every second kept every car at a hundred: the air does that here)
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.012
	# vans and SUVs: heavier and slower
	var vol := box.size.x * box.size.y * box.size.z
	if vol > 16.0:
		mass = 2300.0
		max_engine = 7400.0
		top_speed = 43.0
	elif box.size.y < 1.35:
		max_engine = 6400.0
		top_speed = 66.0
	# Use the same mass as the test range for the seven matching vehicles.
	for spec in preload("res://lab/dynamics.gd").CARS:
		if spec[1]==model_id:
			mass=spec[2]
			break
	if model_id == TRACKER_ID:
		mass = 1350.0
		max_engine = 5100.0
		top_speed = 50.0
		center_of_mass = Vector3(0.0, floor_y + 0.50, box.get_center().z * 0.5)
	# springs strong enough for a lorry's weight as well
	for w in _wheels:
		w.suspension_max_force = maxf(w.suspension_max_force, mass * 12.0)
	_configure_drivetrain(box)


static func _meshes(n: Node) -> Array:
	var out: Array = []
	if n.name.begins_with("Far") or n.name.begins_with("Shade"):
		return out   # the light copies are not part of the car's own model
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out.append(n)
	for ch in n.get_children():
		out.append_array(_meshes(ch))
	return out


## transform of node relative to an ancestor, without needing the tree
static func _rel_xform(n: Node, ancestor: Node) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static var _mat_cache := {}
## past this many metres a car is drawn as its one-draw far copy (cars_far/, tools/make_car_proxies.gd)
static var FAR_FROM := float(OS.get_environment("CARFAR")) if OS.has_environment("CARFAR") else 32.0      # (tests set it)
## and past this many it throws no shadow
const SHADE_TO := 70.0
static var _shade_mat: ShaderMaterial = null
static var far_on := OS.get_environment("QS_NOFAR") == ""
static var _far_mats := {}


## the far copy of a car's model under its model node; the full model's parts are drawn only closer than FAR_FROM
## (the far copy is their visibility parent, so the swap happens at one distance for the whole car)
static func attach_far(model: Node3D, id: String, paint: Color, meshes: Array) -> MeshInstance3D:
	if not far_on:
		return null
	var path := "res://cars_far/" + id.get_file() + ".res"
	if not ResourceLoader.exists(path):
		return null
	var mesh := load(path) as Mesh
	if mesh == null:
		return null
	var p := MeshInstance3D.new()
	p.name = "Far"
	p.mesh = mesh
	# the metal and the smoothness of the near car's own paint go with it, and the same lacquer lies over it
	var metal := 0.3
	var rough := 0.28
	for mi: MeshInstance3D in meshes:
		for s in mi.mesh.get_surface_count():
			var o := mi.get_surface_override_material(s) as StandardMaterial3D
			if o and o.has_meta("paint") and o.metallic_texture == null:
				metal = snappedf(o.metallic, 0.05)
				rough = snappedf(o.roughness, 0.05)
	p.material_override = far_mat(shown_paint(id.get_file(), paint), metal, rough)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_begin = FAR_FROM
	p.visibility_range_begin_margin = 3.0
	p.visibility_range_end = draw_range
	p.visibility_range_end_margin = 20.0
	model.add_child(p)
	link_far(p, meshes)
	# the light copy also throws the near car's shadow: one draw instead of every part of a very detailed model
	if _shade_mat == null:
		_shade_mat = ShaderMaterial.new()
		_shade_mat.shader = preload("res://shaders/car_shade.gdshader")
	var sh := MeshInstance3D.new()
	sh.name = "Shade"
	sh.mesh = mesh
	sh.material_override = _shade_mat
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	sh.visibility_range_end = SHADE_TO
	model.add_child(sh)
	for mi in meshes:
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## (again) after parts were moved under other nodes: each part's way to the far copy
static func link_far(far: MeshInstance3D, meshes: Array) -> void:
	if far == null or not is_instance_valid(far):
		return
	for mi in meshes:
		if is_instance_valid(mi):
			(mi as Node3D).visibility_parent = (mi as Node).get_path_to(far)


## no far copy any more (the car is dented or burnt and must look it from everywhere)
static func detach_far(far: MeshInstance3D, meshes: Array) -> void:
	if far == null or not is_instance_valid(far):
		return
	for mi in meshes:
		if is_instance_valid(mi):
			(mi as Node3D).visibility_parent = NodePath()
	# from here on its own parts throw the shadow again
	var sh := far.get_parent().get_node_or_null("Shade") as Node3D
	if sh:
		if sh.visible:
			for mi in meshes:
				if is_instance_valid(mi):
					(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		sh.name = "ShadeGone"
		sh.queue_free()
	far.name = "FarGone"
	far.queue_free()


static func far_mat(paint: Color, metal := 0.3, rough := 0.28) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f" % [paint.to_html(), metal, rough]
	if not _far_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/car_far.gdshader")
		m.set_shader_parameter("paint", paint)
		m.set_shader_parameter("night", night_k)
		m.set_shader_parameter("metal", metal)
		m.set_shader_parameter("rough", rough)
		m.next_pass = CarGloss.far()
		_far_mats[key] = m
	return _far_mats[key]


## dusk and dawn: the far copies' lamps glow with the near cars' lamps
static func far_night(n: float) -> void:
	for m in _tracker_materials.values():
		(m as ShaderMaterial).set_shader_parameter("scene_light", lerpf(1.0, 0.16, n))
	for m in _far_mats.values():
		(m as ShaderMaterial).set_shader_parameter("night", n)

static var draw_range := 260.0
static var lod := 1.0             ## below 1 the models thin out sooner with distance (PCs without a graphics card)
static var grip_k := 1.0           ## less grip on wet roads (set by Weather)   ## how far cars are drawn (shorter on weak PCs)


## what the paint of a model looks like when nobody chose another (lab/dynamics.gd keeps it for all of them)
static func shown_paint(id: String, paint: Color) -> Color:
	if id == TRACKER_ID:
		return Color(0.018, 0.020, 0.024)
	if paint.a > 0.0:
		return paint
	for spec in preload("res://lab/dynamics.gd").CARS:
		if spec[1] == id:
			return spec[7]
	return Color(0.6, 0.6, 0.62)


## a pane: every model's glass has "glass" in its name (mirrors are metal)
static func glassy(nm: String) -> bool:
	return nm.containsn("glass") and not nm.containsn("mirror")


const DEEP_SHINE := 0.22   ## how much of the sky's gloss is left inside a cabin


## Lamps, glass and paint; everything else stays exactly as its author made it. The materials are shared between cars
## of the same model and colour (fewer GPU state changes). "Body" is plain paint, "Skin_..." paint with a picture on it.
static var _tracker_materials := {}


## The Tracker's own polished PBR materials, shared only by this model.
static func _tracker_surface(kind: int) -> ShaderMaterial:
	if not _tracker_materials.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/tracker_lacquer.gdshader")
		m.set_shader_parameter("panorama", preload("res://textures/env/street_bulvar.webp"))
		m.set_shader_parameter("tinted_glass", kind == 1)
		m.set_shader_parameter("body_polish", 1.0 if kind == 0 else 0.0)
		m.set_shader_parameter("roughness_value", 0.09 if kind == 1 else (0.26 if kind == 2 else 0.095))
		m.set_shader_parameter("reflection_strength", 0.15 if kind == 1 else (0.35 if kind == 2 else 0.85))
		if kind == 2:
			m.set_shader_parameter("base_tint", Color(0.009, 0.010, 0.013))
		m.set_shader_parameter("scene_light", lerpf(1.0, 0.16, night_k))
		_tracker_materials[kind] = m
	return _tracker_materials[kind]


static func lacquer_place(a: Texture2D, b: Texture2D, k: float) -> void:
	for m in _tracker_materials.values():
		(m as ShaderMaterial).set_shader_parameter("panorama", a)
		(m as ShaderMaterial).set_shader_parameter("next_refl", b)
		(m as ShaderMaterial).set_shader_parameter("next_k", k)
		(m as ShaderMaterial).set_shader_parameter("strips", 1.0)


static var _tracker_details := {}


static func _tracker_detail(kind: String) -> ShaderMaterial:
	if not _tracker_details.has(kind):
		var m := ShaderMaterial.new()
		if kind == "rotor":
			m.shader = preload("res://shaders/tracker_rotor.gdshader")
		else:
			m.shader = preload("res://shaders/tracker_trim.gdshader")
			m.set_shader_parameter("emboss", preload("res://textures/vehicles/tracker_tyre_emboss.png"))
			m.set_shader_parameter("tyre", kind == "tyre")
		_tracker_details[kind] = m
	return _tracker_details[kind]


static func tune_materials(root: Node, paint: Color, holder: Object) -> void:
	var brakes: Array = []
	var own := {}
	for mi in _meshes(root):
		var m: MeshInstance3D = mi
		m.layers = CarProbe.CAR_LAYER   # drawn as usual, but left out of the reflections cars show (CarProbe)
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if not (mat is StandardMaterial3D):
				continue
			var nm := String(mat.resource_name)
			var painted := nm == "Body" or nm == "Body_Alt"
			if holder is Car and holder.model_id == TRACKER_ID:
				if painted or nm == "Glass tinted" or nm == "Black chrome":
					m.set_surface_override_material(s, _tracker_surface(1 if nm == "Glass tinted" else (2 if nm == "Black chrome" else 0)))
					continue
				if nm == "Black textured trim" or nm == "Tyre rubber":
					m.set_surface_override_material(s, _tracker_detail("tyre" if nm == "Tyre rubber" else "plastic"))
					continue
				if nm == "Machined metal" and String(m.name).begins_with("W_"):
					m.set_surface_override_material(s, _tracker_detail("rotor"))
					continue
				if nm in ["Redline black alloy", "Machined metal", "Glass lens"]:
					# These details use conventional PBR so built-in lights and the car's environment still affect them.
					var tracker_key := "tracker|" + nm
					if not _mat_cache.has(tracker_key):
						var detail := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						detail.next_pass = null
						if nm == "Redline black alloy":
							detail.albedo_color = Color(0.12, 0.13, 0.15)
							detail.metallic = 0.78
							detail.roughness = 0.25
						elif nm == "Machined metal":
							detail.albedo_color = Color(0.25, 0.27, 0.30)
							detail.metallic = 0.85
							detail.roughness = 0.32
						else:
							detail.albedo_color = Color(0.82, 0.88, 0.94, 0.14)
							detail.roughness = 0.055
							detail.metallic = 0.06
							detail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						_mat_cache[tracker_key] = detail
					m.set_surface_override_material(s, _mat_cache[tracker_key])
					continue
				# Do not add an extra glass pass to any of the original lens materials.
				if glassy(nm):
					continue
			if nm.begins_with("Lamp_Red"):
				# tail lamps: this car's own, they brighten when it brakes
				if not own.has(mat):
					var rm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					rm.emission_enabled = true
					rm.emission = Color(1, 0.1, 0.06)
					rm.emission_energy_multiplier = 0.0
					own[mat] = rm
					brakes.append(rm)
				m.set_surface_override_material(s, own[mat])
				continue
			if nm.begins_with("Lamp_White"):
				# headlights: one shared copy of each model's lamp material, lit by DayNight
				if not _head_cache.has(mat.get_instance_id()):
					var hm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					hm.emission_enabled = true
					hm.emission = Color(1.0, 0.95, 0.85)
					hm.emission_energy_multiplier = night_k * 5.0
					_head_cache[mat.get_instance_id()] = hm
					head_mats.append(hm)
				m.set_surface_override_material(s, _head_cache[mat.get_instance_id()])
				continue
			var key := "%d|%s" % [mat.get_instance_id(), paint.to_html() if painted and paint.a > 0.0 else "fixed"]
			if _mat_cache.has(key):
				m.set_surface_override_material(s, _mat_cache[key])
				continue
			# cabins and the depths of grilles (tools/fleet/pack.mjs calls them Deep): the open sky does not shine in their plastics
			if nm.begins_with("Deep"):
				var dm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dm.metallic_specular = DEEP_SHINE
				_mat_cache[key] = dm
				m.set_surface_override_material(s, dm)
				continue
			if not (painted or nm.begins_with("Skin") or glassy(nm)):
				continue
			var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			if painted or nm.begins_with("Skin"):
				if painted and paint.a > 0.0:
					sm.albedo_color = paint
				# every one of them is a lacquered car. Where the author's file says "chalk" (0.5 and more, without a picture of
				# it: a slip on its way out of another program), the paint is as smooth as on the others; an old car's worn
				# paint (its picture says where) keeps its own and has no new coat
				if sm.roughness_texture == null and sm.roughness >= 0.5:
					sm.roughness = 0.28
				if not (sm.roughness_texture and nm.contains("VAZ2101")):
					sm.metallic = minf(sm.metallic, 0.5)
					sm.roughness = maxf(sm.roughness, 0.2)
					sm.clearcoat_enabled = true
					sm.clearcoat = 0.8
					sm.clearcoat_roughness = 0.1
					sm.next_pass = CarGloss.mat()
				if painted:
					sm.set_meta("paint", true)
			else:
				sm.roughness = maxf(sm.roughness, 0.05)
				sm.next_pass = CarGloss.glass()
			_mat_cache[key] = sm
			m.set_surface_override_material(s, sm)
	holder.set_meta("brake_mats", brakes)


## how brightly its tail lamps shine
static func set_brake_lamps(holder: Object, energy: float) -> void:
	if holder.has_meta("brake_mats"):
		for m in holder.get_meta("brake_mats"):
			(m as StandardMaterial3D).emission_energy_multiplier = energy


## A car that is frozen before its first step (the dealer's) shows its wheels where they stand on the road, not at the
## top of their springs. The physics took the springs' mounts when the wheels entered the tree.
func _ready() -> void:
	for vw: VehicleWheel3D in _wheels:
		vw.position = vw.get_meta("axle_local")


## a bent rim: tilted inside the spinning wheel's own frame, so it wobbles as it turns
func bend_wheel(wi: int, bend: Basis) -> void:
	for l in _leans:
		if l[0] == _wheels[wi]:
			l[3] = bend
			return
	var vw: VehicleWheel3D = _wheels[wi]
	if vw.get_child_count() > 0:
		(vw.get_child(0) as Node3D).basis = FLIP * bend * ACROSS


## v117: a car that stands frozen and has no damage at work rests: neither its wheels' lean nor its damage is stepped.
## Called again and again while it stands, so a bullet or a fire wakes it within a tenth of a second.
var resting := false
var _stood := 0


func rest(on: bool) -> void:
	_stood = _stood + 1 if on else 0
	var d := get_node_or_null("Damage") as CarDamage
	on = on and _stood > 3 and (d == null or d.idle())
	if on == resting:
		return
	resting = on
	set_physics_process(not on and (not _leans.is_empty() or not _brakes.is_empty()))
	if d:
		d.rest(on)


## The tilt of a wheel stays with the car while the wheel turns inside it.
func _physics_process(_dt: float) -> void:
	for l in _leans:
		var vw: VehicleWheel3D = l[0]
		var wn: Node3D = l[1]
		if not is_instance_valid(wn) or wn.get_parent() != vw:
			continue
		var roll_on := Basis(Vector3.UP, vw.steering).inverse() * vw.basis.orthonormalized()
		wn.basis = roll_on.inverse() * (l[2] as Basis) * roll_on * FLIP * (l[3] as Basis) * ACROSS * (l[4] as Basis)
	for b in _brakes:
		var vw: VehicleWheel3D = b[0]
		var at: Transform3D = b[2]
		var now := Transform3D(Basis(Vector3.UP, vw.steering) * at.basis, at.origin + Vector3(0, vw.position.y - (vw.get_meta("axle_local") as Vector3).y, 0))
		if not (b[1] as Node3D).transform.is_equal_approx(now):
			(b[1] as Node3D).transform = now


## The 350Z's callipers are part of its wheels' meshes: each is shown as a part of its own beside the wheel, and
## taken out of the wheel (a surface drawn as nothing).
static var _callipers := {}
static func part_caliper(wheel: MeshInstance3D, stood: Transform3D, model: Node3D) -> Node3D:
	if wheel == null or wheel.mesh == null:
		return null
	for si in wheel.mesh.get_surface_count():
		var m := wheel.mesh.surface_get_material(si)
		if m == null or not m.resource_name.to_lower().contains("caliper"):
			continue
		var key := wheel.mesh.get_rid()
		if not _callipers.has(key):
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wheel.mesh.surface_get_arrays(si))
			am.surface_set_material(0, wheel.get_active_material(si))
			_callipers[key] = am
		var h := MeshInstance3D.new()
		h.mesh = _callipers[key]
		h.name = "H" + String(wheel.name).substr(1)
		model.add_child(h)
		h.transform = stood
		h.layers = wheel.layers
		h.visibility_range_end = wheel.visibility_range_end
		h.visibility_range_end_margin = wheel.visibility_range_end_margin
		h.cast_shadow = wheel.cast_shadow
		var far := wheel.get_node_or_null(wheel.visibility_parent) as Node3D if not wheel.visibility_parent.is_empty() else null
		if far:
			h.visibility_parent = h.get_path_to(far)
		var none := ShaderMaterial.new()
		none.shader = preload("res://shaders/nothing.gdshader")
		wheel.set_surface_override_material(si, none)
		return h
	return null


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## Per-model gameplay drivetrain and force limits. Total engine effort no longer doubles merely
## because a second axle is driven. Brakes and suspension are scaled for actual vehicle load.
func _configure_drivetrain(box: AABB) -> void:
	drive_layout = "FWD" if model_id in FRONT_DRIVE else ("RWD" if model_id in REAR_DRIVE else "AWD")
	_sport = model_id in SPORT_DRIVE
	var roster := preload("res://lab/dynamics.gd")
	for i in roster.CARS.size():
		if roster.CARS[i][1] == model_id:
			_electric = roster.ENGINES[i] == "ev"
			_diesel = roster.ENGINES[i] == "ds8"
			break
	max_brake = clampf(110.0 * mass / 1250.0, 64.0, 1050.0)
	var front_z := -INF
	var rear_z := INF
	var driven := 0
	_abs_pressure.clear()
	for w in _wheels:
		w.use_as_traction = drive_layout == "AWD" or (w.use_as_steering if drive_layout == "FWD" else not w.use_as_steering)
		if w.use_as_traction:
			driven += 1
		var z: float = (w.get_meta("axle_local") as Vector3).z
		front_z = maxf(front_z, z)
		rear_z = minf(rear_z, z)
		_abs_pressure.append(1.0)
	if driven == 0:
		# A malformed/atypical wheel rig should still be drivable.
		for w in _wheels:
			w.use_as_traction = true
		drive_layout = "AWD"
	wheelbase = clampf(front_z - rear_z, 1.5, 7.0) if not _wheels.is_empty() else length * 0.6
	# The prior max_engine was per axle: set sensible total tractive force from curb mass and game class.
	var pull := 5.9
	var tall := box.size.y > 1.63
	_utility = tall or _diesel or mass > 2000.0
	_service_brake_scale = 1.63 if _sport else (1.12 if mass > 4200.0 else (1.40 if _utility else 1.55))
	_handbrake_grip = 0.83 if _sport else (1.08 if _utility else 0.94)
	if _sport:
		pull = 9.4
	elif _electric:
		pull = 8.8
	elif mass > 4200.0:
		pull = 3.0
	elif _diesel:
		pull = 4.4
	elif tall:
		pull = 5.4
	if model_id == TRACKER_ID:
		pull = 5.8
	elif model_id == "chevrolet_malibu_2022":
		pull = 7.2
	max_engine = mass * pull
	_rolling_drag_area = clampf(box.size.x * box.size.y * (0.27 if _sport else 0.32), 0.45, 3.2)


## A small virtual automatic gearbox, not a full transmission simulation. Speed comes from the
## longitudinal wheel motion; hysteresis prevents repeated gear shifts around a boundary.
func _update_gearbox(dt: float, pedal: float, v: float, wheel_speed: float, contact: float) -> void:
	var cap := maxf(14.0, top_speed * (1.0 + 0.05 * tune))
	var speed := maxf(absf(v), minf(wheel_speed, absf(v) + 5.0) * 0.85)
	drive_shift = maxf(drive_shift - dt, 0.0)
	var wanted_gear := drive_gear
	if _electric or v < -0.6:
		wanted_gear = 1
	elif drive_shift <= 0.0:
		var shift_up := lerpf(0.76, 1.0, pedal)
		if drive_gear < DRIVE_GEARS.size() - 1 and speed > cap * DRIVE_GEARS[drive_gear] * shift_up + 0.45:
			wanted_gear += 1
		elif drive_gear > 1 and speed < cap * DRIVE_GEARS[drive_gear - 1] * 0.68:
			wanted_gear -= 1
	if wanted_gear != drive_gear:
		if not _electric and v >= -0.6:
			drive_shift = 0.22
		drive_gear = wanted_gear
	var ratio: float = DRIVE_GEARS[drive_gear]
	var idle_rpm := 760.0 if _diesel else 850.0
	var redline := 3650.0 if _diesel else 5900.0
	var target := lerpf(idle_rpm, redline, clampf(speed / maxf(cap * ratio, 1.0), 0.0, 1.0))
	if _electric:
		target = 800.0 + clampf(speed / cap, 0.0, 1.0) * 5400.0
	elif v < -0.6:
		target = lerpf(idle_rpm, redline * 0.84, clampf(speed / 12.0, 0.0, 1.0))
	elif speed < 4.0:
		# torque-converter launch slip fades as the wheels get moving
		target += pedal * (1.0 - speed / 4.0) * (650.0 if _diesel else 1150.0)
	if contact < 0.01 and not _electric:
		target = lerpf(idle_rpm, redline * 0.65, pedal)
	if engine_dead:
		target = idle_rpm
	drive_rpm = lerpf(drive_rpm, target, 1.0 - exp(-(10.0 if target > drive_rpm else 7.0) * dt))
	var shift_fill := 1.0 - 0.65 * sin(PI * clampf(drive_shift / 0.22, 0.0, 1.0))
	var desired_load := pedal * shift_fill * (0.0 if engine_dead else 1.0)
	drive_load = lerpf(drive_load, desired_load, 1.0 - exp(-12.0 * dt))


## the player's drift: the handbrake with the wheel turned swings the tail out, and while the throttle stays in the slide
## is held at an angle the driver chooses with the wheel, as a good driver's hands would hold it: into the bend wider,
## let go and the car comes back in line, held the other way it swings over into a slide to the other side. The engine
## keeps the car at the speed it came in with. Returns how far the front wheels may turn.
func _slide(dt: float, v: float, spd: float, throttle: float, steer_in: float, handbrake: bool, contacts: int, lock: float) -> float:
	var beta := atan2(linear_velocity.dot(global_basis.x), maxf(v, 0.8))       # + : going left of where the nose points
	var angle := absf(beta)
	var way := -signf(beta)                                                     # the side the bend goes to
	var into := steer_in * way
	var course := atan2(linear_velocity.x, linear_velocity.z)
	var turning := wrapf(course - _course_was, -PI, PI) / dt if spd > 3.0 else 0.0
	_course_was = course
	_course_rate = lerpf(_course_rate, clampf(turning, -1.8, 1.8), 1.0 - exp(-8.0 * dt))
	_let_go = _let_go + dt if into < 0.15 else 0.0
	var keep := smoothstep(0.08, 0.20, angle) * (1.0 - smoothstep(1.25, 1.6, angle)) * smoothstep(4.0, 6.5, spd) * smoothstep(0.15, 0.6, throttle)
	if handbrake:
		keep = 0.0
	elif into > -0.3:
		keep *= 1.0 - smoothstep(0.25, 0.65, _let_go)
	_hold = move_toward(_hold, keep * drift_k, dt * (8.0 if keep > _hold else 2.4))
	if _hold < 0.05 and not handbrake:
		_slide_v = spd
	# a tyre going sideways holds about its own load, no more: that is what lets a car slide and not trip over its wheels
	_loose = move_toward(_loose, drift_k * maxf(smoothstep(0.05, 0.20, angle), 0.7 if handbrake else 0.0) * smoothstep(3.0, 6.0, spd), dt * 8.0)
	if contacts < 2 or v < -1.0:
		return lock
	var spin := angular_velocity.dot(global_basis.y)
	var weight := mass * (length * length + 4.0 * half_width * half_width) / 12.0
	if handbrake and spd > 6.0 and absf(steer_in) > 0.2 and angle < 0.95:
		# the tail steps out on the side away from the bend
		apply_torque(global_basis.y * weight * clampf(steer_in * 2.5 * (1.0 - smoothstep(0.55, 0.95, angle)) - spin, -2.6, 2.6) * 7.0 * drift_k)
		return lerpf(lock, max_steer, 0.7 * drift_k)
	if not handbrake and _let_go > 0.2 and into > -0.3 and angle > 0.04 and angle < 1.4 and _loose > 0.02:
		# let go: the tail comes back behind the nose
		apply_torque(global_basis.y * weight * clampf(_course_rate * 0.6 - way * angle * 4.5 - spin, -2.4, 2.4) * 6.0 * (1.0 - _hold) * smoothstep(3.0, 6.0, spd))
	if _hold > 0.01:
		var want := clampf(0.50 + 0.34 * into, 0.12, 0.84)
		if into < -0.3 and _let_go > 0.22:
			want = -0.55                                                        # over to the other side
		var turn := _course_rate + way * (want - angle) * 3.6
		apply_torque(global_basis.y * weight * clampf(turn - spin, -2.6, 2.6) * 7.0 * _hold)
		if spd > 1.0:
			# what the sliding tyres take away the spinning ones give back: the car keeps the speed it came in with, or
			# gathers some with the foot down; and it is drawn round the bend more tightly than sliding tyres alone could
			var along := linear_velocity / spd
			_slide_v = move_toward(_slide_v, maxf(_slide_v, 19.0) if throttle > 0.8 else 9.0, dt * (1.6 if throttle > 0.8 else 2.5))
			var pull := clampf((_slide_v - spd) * 5.0, 0.0, 9.5) * clampf(throttle, 0.0, 1.0)
			var round_ := global_basis.y.cross(along) * way
			apply_central_force((along * pull + round_ * (1.6 + 3.2 * clampf(into, 0.0, 1.0))) * mass * _hold)
	return lerpf(lock, max_steer, _hold)


## A car leans, but it does not go over for a kerb, a heap of earth or a knock in the side: beyond a few degrees more than
## the ground it stands on a strong hand holds it back. What throws it over all the same is a real crash.
func _hold_upright(normal: Vector3, spd: float) -> void:
	if normal.y < 0.5:
		return
	var fwd := global_basis.z
	var roll := atan2(global_basis.x.dot(normal), global_basis.y.dot(normal))      # + : the left side up
	if absf(roll) > 1.75:
		return
	var rate := angular_velocity.dot(fwd)
	var over := maxf(absf(roll) - 0.07, 0.0) * signf(roll)
	var going := rate if rate * roll > 0.0 else rate * 0.35
	var back := clampf(-(over * 60.0 + going * 9.0 * smoothstep(0.04, 0.14, absf(roll))), -46.0, 46.0)
	var box := mass * (4.0 * half_width * half_width + 2.2) / 12.0
	apply_torque(fwd * box * back * (1.0 - smoothstep(1.2, 1.75, absf(roll))))


## A wheel that runs up on a kerb finds the ground a hand higher from one moment to the next. A tyre gives way and the
## spring takes it up bit by bit; here the whole spring would push at once and throw the car over. So for the blink of an
## eye that wheel pushes no harder than a real one. Only for a wheel that was rolling on the ground just before: a car
## that comes down from a jump, or is set down somewhere, needs all four springs, or it goes over its nose.
var _kerb_y: PackedFloat32Array = []
var _kerb_on: PackedByteArray = []
var _kerb_at := Vector3.INF
var _kerb_f := -9
var _kerb_t: PackedFloat32Array = []

func _over_kerbs(dt: float) -> void:
	if _kerb_y.size() != _wheels.size():
		_kerb_y.resize(_wheels.size())
		_kerb_t.resize(_wheels.size())
		_kerb_on.resize(_wheels.size())
		_kerb_on.fill(0)
		_kerb_t.fill(0.0)
		for i in _wheels.size():
			_kerb_y[i] = _wheels[i].position.y
			if _wheels[i].has_meta("full_force"):
				_wheels[i].suspension_max_force = _wheels[i].get_meta("full_force")
	var sink := minf(linear_velocity.dot(global_basis.y), 0.0) * dt
	var now := Engine.get_physics_frames()
	var set_down := now - _kerb_f > 2 or global_position.distance_to(_kerb_at) > linear_velocity.length() * dt * 2.0 + 0.3
	_kerb_f = now
	_kerb_at = global_position
	for i in _wheels.size():
		var w: VehicleWheel3D = _wheels[i]
		var up := w.position.y - _kerb_y[i] + sink
		var rolling := _kerb_on[i] == 1 and not set_down
		_kerb_y[i] = w.position.y
		_kerb_on[i] = int(w.is_in_contact())
		if set_down and _kerb_t[i] > 0.0:
			_kerb_t[i] = 0.0
			w.suspension_max_force = w.get_meta("full_force")
		elif up > 0.05 and rolling and _kerb_on[i] == 1:
			if _kerb_t[i] <= 0.0:
				w.set_meta("full_force", w.suspension_max_force)
				w.suspension_max_force = mass * 26.0 / _wheels.size()
			_kerb_t[i] = 0.25
		elif _kerb_t[i] > 0.0:
			_kerb_t[i] -= dt
			if _kerb_t[i] <= 0.0:
				w.suspension_max_force = w.get_meta("full_force")


## throttle -1..1 (negative brakes, then reverses), steer -1..1 (positive = left), handbrake
func drive(dt: float, throttle: float, steer_in: float, handbrake: bool) -> void:
	_over_kerbs(dt)
	var fwd := global_basis.z
	var v := linear_velocity.dot(fwd)
	var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
	var grip := clampf(grip_k, 0.2, 1.15)
	var contacts := 0
	var front_count := 0
	var rear_count := 0
	var driven_count := 0
	var driven_contacts := 0
	var driven_grip := 1.0
	var wheel_speed := 0.0
	var support := Vector3.ZERO
	for w in _wheels:
		if w.use_as_steering:
			front_count += 1
		else:
			rear_count += 1
		if w.use_as_traction:
			driven_count += 1
		if w.is_in_contact():
			contacts += 1
			support += w.get_contact_normal()
			if w.use_as_traction:
				driven_contacts += 1
				driven_grip = minf(driven_grip, w.get_skidinfo())
				wheel_speed += absf(w.get_rpm()) * TAU * w.wheel_radius / 60.0
	ground_contact_ratio = float(contacts) / maxf(_wheels.size(), 1)
	wheel_speed /= maxf(driven_contacts, 1)
	# Limit road-wheel angle by lateral acceleration and actual wheelbase, rather than just by
	# a percentage of full lock. Reverse and wet roads also get this speed-sensitive assistance.
	var fast := smoothstep(3.0, 28.0, spd)
	var allowed_ay := (14.5 if _sport else (11.6 if _utility else 13.0)) * grip
	var corner_lock := atan(allowed_ay * wheelbase / maxf(spd * spd, 1.0))
	var lock := minf(max_steer, corner_lock)
	if handbrake:
		lock = minf(max_steer, lock * (1.34 if _sport else (1.12 if _utility else 1.24)))
	if drift_k > 0.0:
		lock = _slide(dt, v, spd, throttle, steer_in, handbrake, contacts, lock)
	elif _loose > 0.0 or _hold > 0.0:
		_hold = 0.0
		_loose = 0.0
		for k in _wheels.size():
			_wheels[k].wheel_roll_influence = _roll_was[k]
	var command := clampf(steer_in, -1.0, 1.0) * lerpf(0.68, 1.0, absf(steer_in))
	var returning := absf(command * lock) < absf(_steer) or command * _steer < 0.0
	var rate := lerpf(3.2, 1.25, fast) * (1.55 if returning else 1.0)
	_steer = move_toward(_steer, command * lock, dt * rate)
	steering = _steer + steer_pull * clampf(spd / 8.0, 0.0, 1.0)
	var eng := 0.0
	var brk := 0.0
	var pedal := 0.0
	var cap := top_speed * (1.0 + 0.05 * tune)
	if throttle > 0.01:
		if v < -0.6:
			brk = max_brake * throttle
		elif v < cap:
			pedal = throttle
			eng = max_engine * (1.0 + 0.2 * tune) * throttle * lerpf(1.0, 0.39, clampf(maxf(v, 0.0) / cap, 0.0, 1.0))
	elif throttle < -0.01:
		if v > 0.6:
			brk = max_brake * -throttle
		elif v > -12.0:
			pedal = -throttle
			eng = max_engine * 0.55 * throttle * lerpf(1.0, 0.45, clampf(absf(v) / 12.0, 0.0, 1.0))
	else:
		# Let a moving car coast; stronger hill hold only arrives at walking speed.
		brk = lerpf(max_brake * 0.48, 1.0, smoothstep(0.25, 2.0, spd))
	_update_gearbox(dt, pedal, v, wheel_speed, ground_contact_ratio)
	var ew := maxf(engine_wear, damage * 0.6)
	eng *= lerpf(1.0, 0.5, smoothstep(0.4, 1.0, ew)) * (1.0 - wheel_drag)
	if engine_dead:
		eng = 0.0
	# Brief, rounded torque interruption accompanies an actual virtual shift. No full-power
	# tug against a locked rear handbrake. Slowly restore torque after real contact/skid loss.
	eng *= 1.0 - 0.65 * sin(PI * clampf(drive_shift / 0.22, 0.0, 1.0))
	var traction_want := clampf(lerpf(0.38, 1.0, smoothstep(0.12, 0.75, driven_grip)), 0.38, 1.0)
	if driven_contacts == 0:
		traction_want = 0.15
	elif spd < 1.5:
		traction_want = maxf(traction_want, 0.72)
	traction_want = lerpf(traction_want, 1.0, _hold)
	_traction_pressure = move_toward(_traction_pressure, traction_want, dt * (12.0 if traction_want < _traction_pressure else 2.7))
	eng *= _traction_pressure
	if eng * _drive_force <= 0.0:
		_drive_force = 0.0
	var rise := 4.5 * grip if absf(eng) > absf(_drive_force) else 13.0
	_drive_force = move_toward(_drive_force, eng, max_engine * rise * dt)
	eng = _drive_force
	_brk_now = move_toward(_brk_now, brk, dt * max_brake * (3.7 if brk > _brk_now else 11.0))
	brk = _brk_now
	braking = brk / max_brake if brk > max_brake * 0.025 else 0.0
	handbraking = handbrake
	_parking_pressure = move_toward(_parking_pressure, 1.0 if handbrake else 0.0, dt * (9.0 if handbrake else 5.0))
	# Use the same mass-scaled total service-brake impulse on all axle counts (~0.83g dry), transfer bias to the loaded
	# end, and modulate pressure smoothly when a contact starts to skid instead of on/off braking.
	var decel := clampf(brk / max_brake, 0.0, 1.0) * grip * 0.87
	var transfer := decel * 0.54 / wheelbase * clampf(v / 3.0, -1.0, 1.0)
	var bias := clampf(0.56 + transfer, 0.38, 0.75)
	for k in _wheels.size():
		var wh := _wheels[k]
		var rear := not wh.use_as_steering
		var powered := eng / maxf(driven_count, 1) if wh.use_as_traction else 0.0
		if rear:
			powered *= 1.0 - _parking_pressure
		wh.engine_force = powered
		var abs_want := 1.0
		if braking > 0.18 and spd > 3.5 and wh.is_in_contact() and wh.get_skidinfo() < 0.5:
			abs_want = lerpf(0.45, 0.86, smoothstep(0.05, 0.5, wh.get_skidinfo()))
		_abs_pressure[k] = move_toward(_abs_pressure[k], abs_want, dt * (22.0 if abs_want < _abs_pressure[k] else 4.5))
		var service := brk * grip * _service_brake_scale * ((1.0 - bias) / maxf(rear_count, 1) if rear else bias / maxf(front_count, 1))
		wh.brake = service * _abs_pressure[k]
		if rear:
			wh.brake = maxf(wh.brake, max_brake * 0.49 * 2.0 / maxf(rear_count, 1) * _parking_pressure * grip)
		var wanted_grip := (lerpf(lerpf(2.38, 1.12, _hold), lerpf(_handbrake_grip, 0.5, drift_k), _parking_pressure) if rear else 2.28) * grip
		if drift_k > 0.0:
			if _roll_was.size() != _wheels.size():
				_roll_was.clear()
				for one in _wheels:
					_roll_was.append(one.wheel_roll_influence)
			wanted_grip = minf(wanted_grip, lerpf(2.38, (0.82 if rear else 1.0), _loose) * grip)
			wh.wheel_roll_influence = lerpf(_roll_was[k], 0.02, _loose)
			if wh.wheel_friction_slip > wanted_grip:
				wh.wheel_friction_slip = wanted_grip
		wh.wheel_friction_slip = move_toward(wh.wheel_friction_slip, wanted_grip, dt * (8.0 if handbrake else 5.0))
	if contacts > 0:
		_slope = support.normalized() if support.length_squared() > 0.1 else Vector3.UP
		_slope_t = 0.0
	else:
		_slope_t += dt
	if _slope_t < 0.6:
		_hold_upright(_slope, spd)
	# the nose goes where the front wheels point, at once and all the way, as far as the tyres can carry it
	if contacts >= 3 and _hold < 0.1 and _loose < 0.1 and not handbrake and absf(v) > 3.0:
		var wanted := clampf(v * tan(_steer) / wheelbase, -allowed_ay / spd, allowed_ay / spd)
		var yaw := angular_velocity.dot(global_basis.y)
		apply_torque(global_basis.y * mass * (length * length + 4.0 * half_width * half_width) / 12.0 * clampf(wanted - yaw, -0.8, 0.8) * 5.0 * grip)
	if contacts > 0:
		# Small speed-dependent air load; regular road cars don't gain half their weight at 100 km/h.
		var normal := support.normalized() if support.length_squared() > 0.1 else Vector3.UP
		var aero := 0.0016 if _sport else 0.00055
		apply_central_force(-normal * mass * minf(spd * spd * aero, 1.6) * ground_contact_ratio)
		var drag := (0.5 * 1.225 * _rolling_drag_area * v * v + mass * 9.81 * 0.010) * signf(v)
		apply_central_force(-fwd * drag * smoothstep(0.1, 1.0, absf(v)))
		# Ground-relative roll stiffness and roll damping only when tyres support the car.
		# No artificial upright torque in the air, no force flattening the car on a banked road.
		if contacts >= 2 and global_basis.y.dot(normal) > 0.45:
			var roll_error := global_basis.y.cross(normal).dot(fwd)
			var roll_rate := angular_velocity.dot(fwd)
			apply_torque(fwd * mass * (roll_error * 13.5 - roll_rate * 3.2) * ground_contact_ratio)
	set_brake_lamps(self, 4.0 if (braking > 0.025 or handbrake) else 0.4 + night_k * 1.4)


func idle() -> void:
	_drive_force = 0.0
	_brk_now = 0.0
	_traction_pressure = 1.0
	_parking_pressure = 0.0
	drive_gear = 1
	drive_shift = 0.0
	drive_load = 0.0
	drive_rpm = 760.0 if _diesel else 850.0
	_steer = move_toward(_steer, 0.0, 0.05)
	braking = 0.0
	handbraking = false
	steering = move_toward(steering, 0.0, 0.05)
	for k in _wheels.size():
		var wh := _wheels[k]
		_abs_pressure[k] = 1.0
		wh.engine_force = 0.0
		wh.brake = 8.0
		wh.wheel_friction_slip = (2.28 if wh.use_as_steering else 2.38) * grip_k


## 0..1: genuine lateral tyre slide and solver skid, never just steering input.
func tyre_slip() -> float:
	var grip := 1.0
	var on_ground := false
	for wh in _wheels:
		if wh.is_in_contact():
			on_ground = true
			grip = minf(grip, wh.get_skidinfo())
	if not on_ground:
		return 0.0
	var side := absf(linear_velocity.dot(global_basis.x))
	var along := absf(linear_velocity.dot(global_basis.z))
	var slip_angle := atan2(side, maxf(along, 0.8))
	var slide := smoothstep(0.13, 0.48, slip_angle)
	return clampf(maxf((1.0 - grip) * 1.15 - 0.26, slide) * smoothstep(1.5, 5.0, Vector2(linear_velocity.x, linear_velocity.z).length()), 0.0, 1.0)


## where a driver gets in / out: beside the driver's door, just behind where it swings open
func door_point() -> Vector3:
	if _door:
		return global_transform * Vector3(side * (half_width + 0.5), 0.0, _hinge.z - _door_len * 0.95)
	return global_transform * Vector3(side * (half_width + 0.7), 0.0, length * 0.08)


## open the driver's door, and shut it again after hold seconds (someone pulled out or pushed out)
func swing_door(hold: float) -> void:
	door_want = 1.0
	_door_shut_t = hold
	set_process(_door != null)


func set_door(open: bool) -> void:
	door_want = 1.0 if open else 0.0
	_door_shut_t = -1.0
	set_process(_door != null)


func _process(dt: float) -> void:
	if _door_shut_t >= 0.0:
		_door_shut_t -= dt
		if _door_shut_t < 0.0 and door_open > 0.9:
			door_want = 0.0
	# opening eases out of the latch; shutting swings faster and stops dead
	door_open = move_toward(door_open, door_want, dt * (2.2 if door_want > door_open else 3.4))
	var e := door_open * door_open * (3.0 - 2.0 * door_open) if door_want > 0.5 else door_open * (2.0 - door_open)
	if _door:
		_door.basis = Basis(Vector3.UP, -side * DOOR_ANGLE * e) * _door_rest
	if door_open == door_want and _door_shut_t < 0.0:
		set_process(false)


# ---------------------------------------------------------------- damage
## 0 = like new .. 1 = wrecked: the paint goes dull and scratched, smoke rises from the bonnet (grey, then black),
## the engine loses power and the driver's door no longer shuts. Repaired at a petrol station's workshop marker.
var damage := 0.0
var _smoke: CPUParticles3D = null
var _dmg_level := 0
var _own_mats := {}          ## the body materials this car had before it got its own scratched copies

## per part (set by the car's Damage node): the engine's own wear from blows to its end, a dead engine (burnt
## out), a bent wheel's pull and drag, and a door sprung open by a side hit
var engine_wear := 0.0
var engine_dead := false
var steer_pull := 0.0
var wheel_drag := 0.0
var door_sprung := false
const SMOKES := 0.62
var _hit_ms := 0
var _hit_peak := 0.0

## how much a knock of this strength (sudden change of speed, m/s) wears the car: a parking knock does nothing, a crash
## at 50 km/h a tenth (the sheet metal is bent, the car drives on as before), one at 100 about half
static func wear_of(strength: float) -> float:
	return 0.0042 * pow(maxf(0.0, strength - 5.0), 1.5)


## How hard a knock can have been at most: the change of speed (x) that running into the thing it touches gives a car of
## its weight, along n, the way it was pushed; and how fast that thing was going (y). The solver, finding two things deep
## in each other, throws them apart much harder than that, and a car of the traffic weighs nothing and everything to it.
func closing(was: Vector3, n: Vector3) -> Vector2:
	var out := Vector2(-1.0, 0.0)               # (nothing it touches: it was set going, or set down)
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st:
		var found := -1.0
		var stood := false
		for i in st.get_contact_count():
			var o := st.get_contact_collider_object(i)
			if o == null or absf(st.get_contact_local_normal(i).y) > 0.7:
				continue
			var u := Vector3.ZERO
			var m := 1400.0
			if o is TrafficCar:
				u = (o as TrafficCar).forward() * (o as TrafficCar).speed
				if (o as Node).has_meta("bus"):
					m = 9000.0
			elif o is RigidBody3D:
				u = (o as RigidBody3D).linear_velocity
				m = (o as RigidBody3D).mass
			else:
				stood = true
				continue
			out.y = maxf(out.y, u.length())
			found = maxf(found, maxf((u - was).dot(n), 0.0) * m / (m + mass))
		out.x = maxf(found, absf(was.dot(n)) if stood else -1.0)
	return out


func hit(strength: float) -> void:
	if strength < 3.5:
		return
	# one crash is reported over several physics steps (and scraping along a wall every step): within a
	# quarter of a second only the part of a knock that is harder than the last one counts
	var now := Time.get_ticks_msec()
	var add := wear_of(strength)
	if now - _hit_ms < 250:
		if strength <= _hit_peak:
			return
		add -= wear_of(_hit_peak)
	else:
		_hit_ms = now
		_hit_peak = 0.0
	_hit_peak = maxf(strength, _hit_peak)
	damage = minf(1.0, damage + add)
	_damage_look()


func repair() -> void:
	damage = 0.0
	engine_wear = 0.0
	engine_dead = false
	steer_pull = 0.0
	wheel_drag = 0.0
	door_sprung = false
	if has_node("Damage"):
		(get_node("Damage") as CarDamage).repair()
	# whole again: its light copies are right for it again
	if _far == null and _model and is_instance_valid(_model):
		_far = Car.attach_far(_model, model_id, paint_color, _mis)
		_shadow = not _shadow
		set_shadow(not _shadow)
	_damage_look()


## a new colour from the workshop
## has it plain paint a sprayer can change? (a car whose paint is a picture keeps it)
func paintable() -> bool:
	for mi in _mis:
		if is_instance_valid(mi):
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				var cur := (mi as MeshInstance3D).get_surface_override_material(si)
				if cur and cur.has_meta("paint"):
					return true
	return false


func repaint(c: Color) -> void:
	paint_color = c
	if _far and is_instance_valid(_far):
		_far.material_override = Car.far_mat(c)
	_own_mats.clear()
	_dmg_level = 0
	for mi in _mis:
		var m: MeshInstance3D = mi
		for si in m.mesh.get_surface_count():
			var cur := m.get_surface_override_material(si)
			if cur is StandardMaterial3D and cur.has_meta("paint"):
				var nm := (cur as StandardMaterial3D).duplicate() as StandardMaterial3D
				nm.albedo_color = c
				nm.set_meta("paint", true)
				m.set_surface_override_material(si, nm)


func _damage_look() -> void:
	if _far and damage > 0.02:
		Car.detach_far(_far, _mis)
		_far = null
	# smoke from the bonnet when the engine is close to its end
	var ew := maxf(engine_wear, damage * 0.6)
	if ew >= SMOKES:
		if _smoke == null:
			_smoke = _make_smoke()
		_smoke.emitting = true
		# Grey oil smoke at first; it only turns black as the engine nears
		# burning out.
		var k := pow(clampf((ew - SMOKES) / (1.0 - SMOKES), 0.0, 1.0), 2.0)
		var na := 14 if ew < 0.75 else 24
		if _smoke.amount != na:
			_smoke.amount = na
		(_smoke.color_ramp as Gradient).set_color(0, Color(0.55, 0.55, 0.55, 0.5).lerp(Color(0.08, 0.08, 0.08, 0.8), k))
		(_smoke.color_ramp as Gradient).set_color(1, Color(0.6, 0.6, 0.6, 0.0).lerp(Color(0.1, 0.1, 0.1, 0.0), k))
	elif _smoke:
		_smoke.emitting = false
	# a door that no longer shuts properly
	if (damage >= 0.75 or door_sprung) and door_want < 0.05 and driver == null:
		door_want = 0.14
		set_process(_door != null)
	elif damage < 0.75 and not door_sprung and door_want > 0.05 and door_want < 0.2:
		door_want = 0.0
		set_process(_door != null)
	# dull, scratched paint (the car gets its own copy of its body material the first time)
	var lvl := 0 if damage < 0.3 else (1 if damage < 0.65 else 2)
	if lvl == _dmg_level:
		return
	_dmg_level = lvl
	for mi in _mis:
		var m: MeshInstance3D = mi
		for si in m.mesh.get_surface_count():
			var key := "%d|%d" % [m.get_instance_id(), si]
			var cur := m.get_surface_override_material(si)
			if not _own_mats.has(key):
				if not (cur is StandardMaterial3D) or not (cur as StandardMaterial3D).clearcoat_enabled:
					continue
				_own_mats[key] = cur
			var orig: StandardMaterial3D = _own_mats[key]
			if lvl == 0:
				m.set_surface_override_material(si, orig)
				continue
			var dm := orig.duplicate() as StandardMaterial3D
			var f := 0.72 if lvl == 1 else 0.5
			dm.albedo_color = orig.albedo_color.lerp(Color(0.3, 0.28, 0.26), 1.0 - f)
			dm.roughness = 0.5 if lvl == 1 else 0.75
			dm.metallic = orig.metallic * f
			dm.clearcoat = 0.25 if lvl == 1 else 0.0
			m.set_surface_override_material(si, dm)


func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 1.8
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 18.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.9, 0)
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = sc
	var q := QuadMesh.new()
	q.size = Vector2(1.3, 1.3)
	# Wispy smoke that breaks up at its edges, not a smooth round blob.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/steam.gdshader")
	mat.set_shader_parameter("grain", load("res://assets/tex/track_grain.png"))
	mat.set_shader_parameter("lit_color", Color(0.78, 0.79, 0.8))
	mat.set_shader_parameter("shade_color", Color(0.42, 0.43, 0.45))
	mat.set_shader_parameter("density", 0.6)
	q.material = mat
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.55, 0.5))
	g.set_color(1, Color(0.6, 0.6, 0.6, 0.0))
	p.color_ramp = g
	p.position = Vector3(0, 0.95, length * 0.36)
	p.visibility_range_end = 160.0
	add_child(p)
	return p


static var _puff: Texture2D = null

static func _puff_tex() -> Texture2D:
	if _puff == null:
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = g
		_puff = gt
	return _puff


## Only nearby cars cast a shadow: a far car's shadow is a few pixels but costs as much as the car itself.
func set_shadow(on: bool) -> void:
	if on == _shadow:
		return
	_shadow = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _far and is_instance_valid(_far):
		var sh := _far.get_parent().get_node_or_null("Shade") as Node3D
		if sh:
			sh.visible = on
			return
	for mi in _mis:
		(mi as GeometryInstance3D).cast_shadow = mode

# Temporary race finish. Each car owns its materials, with the original
# shared gloss pass last. The decal follows the actual deformed vertices.
var club_finish:=false
var _factory_color:Color
var _factory:Array=[]       # [part, surface, material] as the car came
func toggle_club() -> void:
	if not club_finish:_factory_color=paint_color
	club_finish=not club_finish
	var tint:=Color("9aaabe") if club_finish else _factory_color
	paint_color=tint
	if not club_finish:
		for row in _factory:
			if is_instance_valid(row[0]):(row[0] as MeshInstance3D).set_surface_override_material(row[1],row[2])
		_factory.clear()
		return
	for item in _mis:
		var mi:=item as MeshInstance3D
		if not is_instance_valid(mi):continue
		for i in mi.mesh.get_surface_count():
			var source:=mi.mesh.surface_get_material(i)
			if not source or not Livery._paint_surface(source.resource_name):continue
			var paint:=mi.get_surface_override_material(i) as StandardMaterial3D
			if not paint:continue
			_factory.append([mi,i,paint])
			var copy:=paint.duplicate() as StandardMaterial3D
			copy.albedo_color=tint
			copy.metallic=0.59
			copy.roughness=0.185
			var band:=ShaderMaterial.new()
			band.shader=preload("res://shaders/club.gdshader")
			band.set_shader_parameter("to_car",Car._rel_xform(mi,self))
			band.next_pass=CarGloss.mat()
			copy.next_pass=band
			mi.set_surface_override_material(i,copy)
