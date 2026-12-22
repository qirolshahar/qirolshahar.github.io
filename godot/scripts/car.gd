class_name Car
extends VehicleBody3D
## A drivable car built from one of the web game's OpenX vehicle GLBs (a "Body" plus wheel nodes W_<axle>_<side>).
## The GLB's forward axis is +X, turned here to +Z, the forward direction of VehicleBody3D.

const Z_LAYER := 1 << 14
const PAINTS := [Color(0.08, 0.08, 0.09), Color(0.85, 0.86, 0.87), Color(0.55, 0.56, 0.58), Color(0.6, 0.06, 0.06),
	Color(0.07, 0.17, 0.4), Color(0.9, 0.9, 0.92), Color(0.2, 0.22, 0.2), Color(0.45, 0.35, 0.22)]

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
var braking := 0.0             ## 0..1 how hard the driver is braking (the sounds read it)
var _drive_force := 0.0
var _brk_now := 0.0            ## brake pressure as it builds up and lets go
var handbraking := false
var _mis: Array = []
var _far: MeshInstance3D = null      ## the one-draw copy shown from far away (attach_far)
static var night_k := 0.0               ## 0 by day, 1 at night: tail lights glow, headlights are on
static var head_mats: Array = []        ## every headlight material, lit together at dusk
static var _head_cache := {}
var _shadow := true
var _uprights: Array[Node3D] = []
var _footprint: MeshInstance3D
## the driver's door (the model's D_L), swung on its hinge: 0 shut .. 1 open
var door_open := 0.0
var door_want := 0.0
var _door: Node3D = null
var _door_rest := Basis()
var _hinge := Vector3.ZERO            ## the door's hinge in the car's frame
var _door_len := 1.1
var _door_shut_t := -1.0              ## seconds until the door swings shut by itself (swing_door)
const DOOR_ANGLE := 1.1               ## about 63 degrees


static func create(id: String, paint := -1, color := Color(0, 0, 0, 0), dress := "") -> Car:
	var sc := load("res://assets/vehicles/" + id + ".glb") as PackedScene
	if sc == null:
		return null
	var c := Car.new()
	c.model_id = id
	var m := sc.instantiate() as Node3D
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
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	model.rotation.y = -PI / 2.0
	add_child(model)
	if model_id == "nissan_350z_2003":
		preload("res://scripts/z_insert.gd").attach(model)
	_mis = _meshes(model)
	for mi in _mis:
		if model_id == "nissan_350z_2003":
			(mi as GeometryInstance3D).layers = Z_LAYER
		(mi as GeometryInstance3D).visibility_range_end = Car.draw_range
		(mi as GeometryInstance3D).visibility_range_end_margin = 20.0
	var color: Color = forced if forced.a > 0.0 else PAINTS[paint if paint >= 0 else randi() % PAINTS.size()]
	paint_color = color
	var box := AABB()
	var first := true
	var wheel_nodes: Array = []
	for ch in model.get_children():
		if ch is Node3D and ch.name.begins_with("W_"):
			wheel_nodes.append(ch)
	tune_materials(model, color, self)
	_far = Car.attach_far(model, model_id, color, _mis)
	_door = model.get_node_or_null("D_L") as Node3D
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
			var b2: AABB = _rel_xform(mi, wn) * mi.mesh.get_aabb()
			wmesh_box = b2 if f2 else wmesh_box.merge(b2)
			f2 = false
		radius = maxf(0.25, wmesh_box.size.y / 2.0)
		var centre: Vector3 = _rel_xform(wn, self).origin
		var vw := VehicleWheel3D.new()
		var front: bool = centre.z > 0.0
		vw.use_as_steering = front
		vw.use_as_traction = true
		vw.wheel_radius = radius
		# Higher rebound damping arrests the second hop on landing.
		vw.wheel_rest_length = 0.12
		vw.suspension_travel = 0.14
		vw.suspension_stiffness = 115.0
		vw.suspension_max_force = 30000.0
		vw.damping_compression = 1.6
		vw.damping_relaxation = 2.35
		vw.wheel_friction_slip = 2.2 if front else 2.0
		vw.wheel_roll_influence = 0.04   # small: the body leans in turns but does not tip over
		# the VehicleWheel3D's own origin is the wheel centre (it hangs rest_length below its mount point)
		vw.position = centre + Vector3(0, vw.wheel_rest_length, 0)
		# A frozen or teleported VehicleWheel can retain the previous world pose.
		vw.set_meta("axle_local", centre)
		add_child(vw)
		# The imported scene root is no longer an ancestor after reparenting.
		wn.owner = null
		wn.get_parent().remove_child(wn)
		vw.add_child(wn)
		(wn as Node3D).position = Vector3.ZERO
		(wn as Node3D).rotation = Vector3(0, -PI / 2.0, 0)
		_wheels.append(vw)
		var clamp_mesh := model.get_node_or_null("ZC_" + str(wn.name)) as Node3D
		if clamp_mesh:
			clamp_mesh.owner = null
			clamp_mesh.reparent(self, false)
			clamp_mesh.position = centre
			clamp_mesh.rotation.y = -PI * 0.5
			_uprights.append(clamp_mesh)
		ground = minf(ground, centre.y - radius)
	roof = box.end.y
	floor_y = ground
	if _wheels.size() == 4:
		var plane := PlaneMesh.new()
		plane.size = Vector2(half_width * 2.0 + 1.1, length + 1.1)
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://shaders/underbody.gdshader")
		shade.set_shader_parameter("extent", Vector2(half_width, length * 0.5))
		var hubs := PackedVector2Array()
		for wh in _wheels:
			var axle: Vector3 = wh.get_meta("axle_local") - box.get_center()
			hubs.append(Vector2(axle.x, axle.z))
		shade.set_shader_parameter("hub", hubs)
		plane.material = shade
		_footprint = MeshInstance3D.new()
		_footprint.name = "UnderbodyShade"
		_footprint.mesh = plane
		_footprint.position = Vector3(box.get_center().x, ground + 0.016, box.get_center().z)
		_footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_footprint.visibility_range_end = 35.0
		add_child(_footprint)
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
	# low centre of mass: real cars keep it near axle height, which is what stops them rolling over in turns
	center_of_mass = Vector3(0, ground + radius * 0.7, box.get_center().z * 0.5)
	angular_damp = 0.6
	# vans and SUVs: heavier and slower
	var vol := box.size.x * box.size.y * box.size.z
	if vol > 16.0:
		mass = 2300.0
		max_engine = 7400.0
		top_speed = 38.0
	elif box.size.y < 1.35:
		max_engine = 6400.0
		top_speed = 62.0
	# Use the same mass as the test range for the seven matching vehicles.
	for spec in preload("res://lab/dynamics.gd").CARS:
		if spec[1]==model_id:
			mass=spec[2]
			break


static func _meshes(n: Node) -> Array:
	var out: Array = []
	if n.name == &"Far" or n.name == &"UnderbodyShade":
		return out   # exclude auxiliary geometry from deformation and decals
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
const FAR_FROM := 32.0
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
	p.material_override = far_mat(paint)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_begin = FAR_FROM
	p.visibility_range_begin_margin = 3.0
	p.visibility_range_end = draw_range
	p.visibility_range_end_margin = 20.0
	model.add_child(p)
	link_far(p, meshes)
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
	far.queue_free()


static func far_mat(paint: Color) -> ShaderMaterial:
	var key := paint.to_html()
	if not _far_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/car_far.gdshader")
		m.set_shader_parameter("paint", paint)
		m.set_shader_parameter("night", night_k)
		_far_mats[key] = m
	return _far_mats[key]


## dusk and dawn: the far copies' lamps glow with the near cars' lamps
static func far_night(n: float) -> void:
	for m in _far_mats.values():
		(m as ShaderMaterial).set_shader_parameter("night", n)

static var draw_range := 260.0
static var grip_k := 1.0           ## less grip on wet roads (set by Weather)   ## how far cars are drawn (shorter on weak PCs)


## paint, glass and lamp materials; shared between cars of the same model and colour (fewer GPU state changes)
static func tune_materials(root: Node, paint: Color, holder: Object) -> void:
	var rear: ShaderMaterial
	var centre_lights: Array[StandardMaterial3D] = []
	for mi in _meshes(root):
		var m: MeshInstance3D = mi
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if not (mat is StandardMaterial3D):
				continue
			var nm := String(mat.resource_name)
			var z_car := holder is Car and (holder as Car).model_id == "nissan_350z_2003"
			var rear_z: bool = z_car or holder.get("model_id") == "nissan_350z_2003"
			if rear_z and nm in ["Lens_Red", "BumperPrism"]:
				if not rear:
					rear = ShaderMaterial.new()
					rear.shader = preload("res://shaders/z_tail.gdshader")
					rear.set_shader_parameter("running", night_k)
					rear.set_shader_parameter("braking",0.0)
					holder.set_meta("z_tail",rear)
				m.set_surface_override_material(s,rear)
				continue
			var painted := nm == "Body" or nm == "Body_Alt"
			var key := "%d|%s" % [mat.get_instance_id(), paint.to_html() if painted else "fixed"]
			if z_car: key += "|Z"
			if nm != "Lamp_Red" and _mat_cache.has(key):
				m.set_surface_override_material(s, _mat_cache[key])
				continue
			var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			if painted or nm == "Body_Black":
				if painted:
					sm.albedo_color = paint
				# Preserve the factory black of the Gentra, including its rims.
				sm.metallic = 0.41 if painted else 0.21
				sm.roughness = 0.205 if painted else 0.18
				sm.clearcoat_enabled = true
				sm.clearcoat = 0.8
				sm.clearcoat_roughness = 0.1
				if z_car and painted:
					sm.albedo_color = _z_tint(paint)
					sm.cull_mode = BaseMaterial3D.CULL_BACK
					sm.vertex_color_use_as_albedo = true
					sm.metallic = 0.73
					sm.roughness = 0.275
					sm.clearcoat = 0.31
					sm.clearcoat_roughness = 0.105
				sm.next_pass = CarGloss.zcoat() if z_car else CarGloss.mat()
			elif z_car and nm == "Lens_Clear":
				sm.cull_mode = BaseMaterial3D.CULL_BACK
				sm.next_pass = CarGloss.zglass() if z_car else CarGloss.glass()
			elif z_car and nm == "Reflector":
				var reflector := CarGloss.optic()
				_mat_cache[key] = reflector
				m.set_surface_override_material(s, reflector)
				continue
			elif z_car and nm == "DaylightRing":
				sm.emission_enabled = true
				sm.emission = Color(0.83,0.91,1.0)
				sm.emission_energy_multiplier = 1.4
			elif z_car and nm == "Projector":
				if not _head_cache.has(mat.get_instance_id()):
					sm.emission_enabled = true
					sm.emission = Color(0.83,0.91,1.0)
					sm.emission_energy_multiplier = 5.0 * night_k
					_head_cache[mat.get_instance_id()] = sm
					head_mats.append(sm)
				m.set_surface_override_material(s, _head_cache[mat.get_instance_id()])
				continue
			elif z_car and nm in ["CaliperRed", "Brake_Disc"]:
				sm.metallic = .44 if nm == "CaliperRed" else .68
				sm.roughness = .30 if nm == "CaliperRed" else .37
				sm.vertex_color_use_as_albedo = false
			elif z_car and nm == "Tire":
				var rubber := ShaderMaterial.new()
				rubber.shader = preload("res://lab/tyre.gdshader")
				rubber.set_shader_parameter("radius", 0.37234)
				rubber.set_shader_parameter("half_width", 0.144)
				rubber.set_shader_parameter("grain", preload("res://assets/tex/track_grain.png"))
				_mat_cache[key] = rubber
				m.set_surface_override_material(s, rubber)
				continue
			elif nm == "Tire":
				sm.metallic = 0.0
				sm.metallic_specular = 0.24
				sm.roughness = 0.84
			elif nm in ["Rim", "Brake_Disc", "Chrome_Satin"]:
				sm.metallic = 0.86
				sm.roughness = 0.41 if nm == "Brake_Disc" else (0.3 if nm == "Rim" else 0.23)
			elif nm in ["Trim_Black", "Black_Plastic", "Grey_Plastic", "Seat_Fabric"]:
				sm.metallic = 0.0
				sm.roughness = 0.91 if nm == "Seat_Fabric" else 0.58
			elif nm == "Tint_Black":
				sm.roughness = 0.09
				sm.next_pass = CarGloss.zglass() if z_car else CarGloss.glass()
			elif nm.contains("Glass") and not nm.contains("Mirror"):
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm.albedo_color = Color(0.035, 0.058, 0.072, 0.39) if z_car else Color(0.1, 0.15, 0.2, 0.42)
				sm.metallic = 0.2
				sm.roughness = 0.06
				sm.next_pass = CarGloss.zglass() if z_car else CarGloss.glass()
			elif nm == "Lamp_White":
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
			elif nm == "Lamp_Red":
				sm.emission_enabled = true
				sm.emission = Color(1, 0.1, 0.06)
				sm.emission_energy_multiplier = 0.0
				if rear_z:
					centre_lights.append(sm)
					holder.set_meta("z_stops",centre_lights)
				else:
					holder.set_meta("brake_mat", sm)
			else:
				continue
			if nm != "Lamp_Red":
				_mat_cache[key] = sm
			m.set_surface_override_material(s, sm)


static func set_z_stop(holder:Object,on:bool,reverse_on:bool=false) -> void:
	if not holder.has_meta("z_tail"): return
	var tail := holder.get_meta("z_tail") as ShaderMaterial
	tail.set_shader_parameter("braking",1.0 if on else 0.0)
	tail.set_shader_parameter("running",night_k)
	tail.set_shader_parameter("reverse_on",reverse_on)
	for led in holder.get_meta("z_stops",[]):
		led.emission_energy_multiplier = 3.8 if on else 0.0


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## throttle -1..1 (negative brakes, then reverses), steer -1..1 (positive = left), handbrake
func drive(dt: float, throttle: float, steer_in: float, handbrake: bool) -> void:
	var fwd := global_transform.basis.z
	var v := linear_velocity.dot(fwd)
	var spd := linear_velocity.length()
	# less steering lock at speed, like a real car (and like GTA's)
	var fast := smoothstep(3.0, 32.0, absf(v))
	var lock := max_steer * lerpf(1.0, 0.22, fast)
	# Fine control near centre for sticks. Keyboard taps ramp in more slowly at speed.
	var command := steer_in * lerpf(0.65, 1.0, absf(steer_in))
	var returning := absf(command * lock) < absf(_steer) or command * _steer < 0.0
	var rate := lerpf(2.3, 0.48, fast) * (1.65 if returning else 1.0)
	_steer = move_toward(_steer, command * lock, dt * rate)
	# a bent wheel pulls the car to one side as it rolls
	steering = _steer + steer_pull * clampf(spd / 8.0, 0.0, 1.0)
	var eng := 0.0
	var brk := 0.0
	if throttle > 0.01:
		if v < -1.0:
			brk = max_brake * throttle
		elif v < top_speed * (1.0 + 0.05 * tune):
			eng = max_engine * (1.0 + 0.2 * tune) * throttle * lerpf(1.0, 0.4, clampf(v / (top_speed * (1.0 + 0.05 * tune)), 0.0, 1.0))
	elif throttle < -0.01:
		if v > 1.0:
			brk = max_brake * -throttle
		elif v > -12.0:
			eng = max_engine * 0.55 * throttle
	else:
		# rolling to a stop with no pedal pressed it is held there, on a hill too, instead of rolling away
		brk = lerpf(max_brake * 0.6, 2.0, clampf((absf(v) - 1.5) / 3.0, 0.0, 1.0))
	# a battered engine pulls less and less
	var ew := maxf(engine_wear, damage * 0.6)
	eng *= lerpf(1.0, 0.4, ew * ew) * (1.0 - wheel_drag)
	if engine_dead:
		eng = 0.0
	# Build torque progressively. Let go immediately when braking or changing direction.
	if eng * _drive_force <= 0.0:
		_drive_force = 0.0
	var rise := 4.8 * grip_k if absf(eng) > absf(_drive_force) else 12.0
	_drive_force = move_toward(_drive_force, eng, max_engine * rise * dt)
	eng = _drive_force
	# the brakes bite in over a moment instead of grabbing at once, and let go again quickly
	_brk_now = move_toward(_brk_now, brk, dt * max_brake * (3.0 if brk > _brk_now else 10.0))
	brk = _brk_now
	braking = brk / max_brake if brk > 3.0 else 0.0
	handbraking = handbrake
	# Approximate axle load shift using requested deceleration and a 0.54 m CG.
	# Keep the original total brake effort. Reverse shifts load to the rear.
	var decel := clampf(brk/max_brake,0.0,1.0)*grip_k*0.87
	var transfer := decel*0.54/maxf(1.8,length*0.59)*clampf(v/3.0,-1.0,1.0)
	var bias := clampf(0.56+transfer,0.38,0.75)
	for wh in _wheels:
		wh.engine_force = eng / _wheels.size() * 2.0 if wh.use_as_traction else 0.0
		# more of the braking on the front wheels, and a wheel that starts to lock is eased off (ABS)
		wh.brake = brk * 1.44 * (bias if wh.use_as_steering else 1.0-bias)
		if brk > 20.0 and spd > 4.0 and wh.is_in_contact() and wh.get_skidinfo() < 0.35:
			wh.brake *= 0.45
		if handbrake and not wh.use_as_steering:
			wh.brake = 40.0
			wh.wheel_friction_slip = move_toward(wh.wheel_friction_slip, 1.1 * grip_k, dt * 7.0)
		elif not wh.use_as_steering:
			wh.wheel_friction_slip = move_toward(wh.wheel_friction_slip, 2.4 * grip_k, dt * 4.0)
		else:
			wh.wheel_friction_slip = 2.2 * grip_k
	# keeps the tyres pressed to the road as speed builds (aerodynamic downforce), so the car does not go light
	var contacts := 0
	for wh in _wheels:
		if wh.is_in_contact(): contacts+=1
	if contacts>0:
		apply_central_force(-global_transform.basis.y * mass * minf(spd * spd * 0.0045, 6.0) * float(contacts)/_wheels.size())
	# anti-roll bar: push the body back upright when it leans hard (keeps cars on four wheels in fast turns)
	var up := global_transform.basis.y
	if up.y > 0.3:
		var lean := up.cross(Vector3.UP)
		apply_torque(lean * mass * 9.0 * (1.0 if up.y < 0.97 else 0.4))
	if has_meta("z_tail"): set_z_stop(self,brk > 3.0 or handbrake,throttle < -.01 and v <= 1.0)
	if has_meta("brake_mat"):
		(get_meta("brake_mat") as StandardMaterial3D).emission_energy_multiplier = 4.0 if (brk > 3.0 or handbrake) else 0.4 + night_k * 1.4


func idle() -> void:
	if has_meta("z_tail"): set_z_stop(self,false)
	_drive_force = 0.0
	_steer = move_toward(_steer, 0.0, 0.05)
	braking = 0.0
	handbraking = false
	steering = move_toward(steering, 0.0, 0.05)
	for wh in _wheels:
		wh.engine_force = 0.0
		wh.brake = 8.0


## 0..1: how much the tyres are sliding (lost grip, or the car moving sideways)
func tyre_slip() -> float:
	var grip := 1.0
	var on_ground := false
	for wh in _wheels:
		if wh.is_in_contact():
			on_ground = true
			grip = minf(grip, wh.get_skidinfo())
	if not on_ground:
		return 0.0
	var side := absf(linear_velocity.dot(global_transform.basis.x))
	return clampf(maxf((1.0 - grip) * 1.3 - 0.3, (side - 5.0) / 6.0), 0.0, 1.0)


## where a driver gets in / out: beside the driver's door, just behind where it swings open
func door_point() -> Vector3:
	if _door:
		return global_transform * Vector3(half_width + 0.5, 0.0, _hinge.z - _door_len * 0.95)
	return global_transform * Vector3(half_width + 0.7, 0.0, length * 0.08)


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
		_door.basis = Basis(Vector3.UP, -DOOR_ANGLE * e) * _door_rest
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
var _hit_ms := 0
var _hit_peak := 0.0

## how much a knock of this strength (sudden change of speed, m/s) wears the car: a parking knock does
## nothing, a 30 km/h crash about a tenth, a 70 km/h one more than half
static func wear_of(strength: float) -> float:
	return 0.011 * pow(maxf(0.0, strength - 3.5), 1.4)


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
	_damage_look()


## a new colour from the workshop
static func _z_tint(c: Color) -> Color:
	# Preserve neutral colours and deepen the metallic copper finish.
	var copper := smoothstep(.12,.45,c.r-c.b)*smoothstep(.05,.23,c.g-c.b)
	return c * Color("cecfce").lerp(Color("a66a37"),copper)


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
			if cur is StandardMaterial3D and (cur as StandardMaterial3D).clearcoat_enabled:
				var nm := (cur as StandardMaterial3D).duplicate() as StandardMaterial3D
				nm.albedo_color = _z_tint(c) if model_id == "nissan_350z_2003" else c
				m.set_surface_override_material(si, nm)


func _damage_look() -> void:
	if _far and damage > 0.02:
		Car.detach_far(_far, _mis)
		_far = null
	# smoke from the bonnet from about half way
	var ew := maxf(engine_wear, damage * 0.6)
	if ew >= 0.45:
		if _smoke == null:
			_smoke = _make_smoke()
		_smoke.emitting = true
		# Grey oil smoke at first; it only turns black as the engine nears
		# burning out.
		var k := pow(clampf((ew - 0.45) / 0.55, 0.0, 1.0), 2.0)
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
			if model_id == "nissan_350z_2003":
				dm.next_pass = CarGloss.mat() if lvl == 1 else null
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


## Keep the shade attached to the road as the suspension moves.
func update_footprint() -> void:
	# Follow suspension and steering, never the spin of the tyre.
	if not _uprights.is_empty() and _uprights.size() == _wheels.size():
		for i in _uprights.size():
			var wheel := _wheels[i]
			_uprights[i].position = wheel.get_meta("axle_local") if freeze else wheel.position
			_uprights[i].rotation.y = -PI * 0.5 + wheel.steering
	if not _footprint:
		return
	if freeze:
		_footprint.visible = global_basis.y.y > 0.78
		_footprint.position.y = floor_y + 0.016
		return
	var count := 0
	var height := 0.0
	for wh in _wheels:
		if wh.is_in_contact():
			height += to_local(wh.get_contact_point()).y
			count += 1
	_footprint.visible = count >= 3 and global_basis.y.y > 0.65
	if _footprint.visible:
		_footprint.position.y = height / count + 0.024


func set_shadow(on: bool) -> void:
	if on == _shadow:
		return
	_shadow = on
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in _mis:
		(mi as GeometryInstance3D).cast_shadow = mode
	if _far and is_instance_valid(_far):
		_far.cast_shadow = mode

# Temporary race finish. Each car owns its materials, with the original
# shared gloss pass last. The decal follows the actual deformed vertices.
var club_finish:=false
var _factory_color:Color
func toggle_club() -> void:
	if not club_finish:_factory_color=paint_color
	club_finish=not club_finish
	var tint:=Color("9aaabe") if club_finish else _factory_color
	paint_color=tint
	for item in _mis:
		var mi:=item as MeshInstance3D
		if not is_instance_valid(mi):continue
		for i in mi.mesh.get_surface_count():
			var source:=mi.mesh.surface_get_material(i)
			if not source or not Livery._paint_surface(source.resource_name):continue
			var paint:=mi.get_surface_override_material(i) as StandardMaterial3D
			if not paint:continue
			var copy:=paint.duplicate() as StandardMaterial3D
			copy.albedo_color=tint
			copy.metallic=0.59 if club_finish else 0.32
			copy.roughness=0.185 if club_finish else 0.23
			copy.next_pass=CarGloss.zcoat() if model_id=="nissan_350z_2003" and not club_finish else CarGloss.mat()
			if club_finish:
				var band:=ShaderMaterial.new()
				band.shader=preload("res://shaders/club.gdshader")
				band.set_shader_parameter("to_car",Car._rel_xform(mi,self))
				band.next_pass=CarGloss.mat()
				copy.next_pass=band
			mi.set_surface_override_material(i,copy)
