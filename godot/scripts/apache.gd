class_name Apache
extends Node3D
## The police helicopter: the black AH-64 Apache of the film, one skin of 26 000 triangles that wears the 1.9 million
## triangle original's panels, rivets and lettering as pictures. Nose towards -Z, the origin in the middle of the hull.
const DIR := "res://models/heli/"
const SIT := Vector3(0, -2.0, 0)             ## from the origin to the ground under its wheels
const MAST := Vector3(0, 3.81, 0)
const TAIL := Vector3(-0.6, 3.52, 7.44)
const MUZZLE := Vector3(0, -1.42, -3.75)

var rotor: Node3D
var tail: Node3D
var lamps: Array = []                         ## red, blue
var light: SpotLight3D
var lens: MeshInstance3D
var flash: MeshInstance3D
var snd: AudioStreamPlayer3D
var _flash_t := 0.0


func build(red: Material, blue: Material) -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load(DIR + "apache_col.webp")
	skin.albedo_color = Color(1.55, 1.55, 1.6)
	skin.normal_enabled = true
	skin.normal_texture = load(DIR + "apache_nrm.webp")
	skin.roughness_texture = load(DIR + "apache_orm.webp")
	skin.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	skin.metallic_specular = 0.32
	var body := Node3D.new()
	body.name = "Hull"
	body.position = SIT
	add_child(body)
	var src := (load(DIR + "apache.glb") as PackedScene).instantiate()
	rotor = Node3D.new()
	rotor.position = MAST
	body.add_child(rotor)
	tail = Node3D.new()
	tail.position = TAIL
	body.add_child(tail)
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		var own := MeshInstance3D.new()
		own.name = mi.name
		own.mesh = mi.mesh
		own.material_override = skin
		own.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(rotor if String(mi.name).begins_with("HUB") else (tail if String(mi.name).begins_with("THUB") else body)).add_child(own)
	src.free()
	_disc(rotor, "rotor_blur.png", 14.66, Vector3.ZERO, Vector3(0, -0.06, 0))
	_disc(tail, "tail_blur.png", 2.72, Vector3(0, 0, PI / 2.0), Vector3(-0.02, 0, 0))
	for k in 2:
		lamps.append(_ball(red if k == 0 else blue, 0.10, Vector3(0, 0.90 if k == 0 else 0.83, 1.3 if k == 0 else -0.55), body))
	lamps.append(_ball(red, 0.09, Vector3(0, 2.8, 1.9), body))
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(3.2, 3.4, 3.6)
	lens = _ball(white, 0.13, Vector3(0, 0.99, -3.72), body)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(4.0, 2.6, 1.0)
	flash = _ball(fire, 0.15, Vector3.ZERO, self)
	flash.position = MUZZLE
	flash.scale = Vector3(0.7, 0.7, 2.0)
	flash.visible = false
	light = SpotLight3D.new()
	light.spot_range = 80.0
	light.spot_angle = 13.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.light_color = Color(0.92, 0.96, 1.0)
	light.position = Vector3(0, -1.1, -3.75)
	add_child(light)
	snd = AudioStreamPlayer3D.new()
	var loop := load("res://sfx/apache.wav") as AudioStreamWAV
	if loop:
		loop = loop.duplicate()
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = int(loop.get_length() * loop.mix_rate)
	snd.stream = loop
	snd.unit_size = 40.0
	snd.max_db = 2.0
	snd.max_distance = 420.0
	add_child(snd)


## the turning blades: from below they are a dark blur, not separate blades, so one see-through disc carries all four
func _disc(on: Node3D, pic: String, across: float, turn: Vector3, at: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + pic)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var p := PlaneMesh.new()
	p.size = Vector2(across, across)
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.material_override = m
	mi.position = at
	mi.rotation = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)


func _ball(mat: Material, r: float, at: Vector3, on: Node3D) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(mi)
	return mi


## one shot of the nose gun, seen
func shot() -> void:
	flash.visible = true
	_flash_t = 0.05


## the blades and the lamps; `clock` is the chase's own, so every lamp blinks with the police cars'
func turn(dt: float, clock: float) -> void:
	# the blur of four blades looks the same every quarter turn: a slow drift of it reads as great speed and never flickers
	rotor.rotation.y = fposmod(rotor.rotation.y + dt * 9.5, TAU)
	tail.rotation.x = fposmod(tail.rotation.x + dt * 13.0, TAU)
	(lamps[0] as Node3D).visible = fmod(clock, 0.7) < 0.12
	(lamps[1] as Node3D).visible = fmod(clock + 0.35, 0.7) < 0.12
	(lamps[2] as Node3D).visible = fmod(clock + 0.15, 1.1) < 0.12
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash_t <= 0.0:
			flash.visible = false
