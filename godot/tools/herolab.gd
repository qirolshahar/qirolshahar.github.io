extends SceneTree
## A bare floor with the hero and his guns, for looking at one hand, foot or fold in seconds instead of minutes:
## LAB="name:gun:aim:move:bone:angle:height:distance:frames[:pitch];…" LAB_DIR=folder  -s res://tools/herolab.gd
## move 0 stand, .45 walk, 1 run, 2 sprint; the eye stands `angle` degrees round him from his front, `height` degrees up
var root3: Node3D
var hero: Hero
var guns: Arsenal
var cam: Camera3D

class Stub extends Node:
	func mouse_plays() -> bool: return true
	pass

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	for a in ["move_left", "move_right", "move_fwd", "move_back", "sprint", "jump", "walk"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	root3 = Node3D.new()
	root.add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.52, 0.60)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.62, 0.68, 0.78)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	root3.add_child(sun)
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(400, 1, 400)
	cs.shape = bx
	cs.position.y = -0.5
	floor_.add_child(cs)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	fm.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = _checks()
	mt.uv1_scale = Vector3(200, 200, 1)
	mt.roughness = 0.95
	fm.material_override = mt
	floor_.add_child(fm)
	root3.add_child(floor_)
	hero = Hero.new()
	root3.add_child(hero)
	cam = Camera3D.new()
	cam.near = 0.03
	root3.add_child(cam)
	cam.make_current()
	guns = Arsenal.new()
	root3.add_child(guns)
	var stub := Stub.new()
	root3.add_child(stub)
	guns.setup(stub, hero, cam)
	await physics_frame
	var dir := OS.get_environment("LAB_DIR")
	for v in OS.get_environment("LAB").split(";", false):
		var p := v.strip_edges().split(":")
		await _shot(p, dir)
	quit()

func _checks() -> ImageTexture:
	var im := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			im.set_pixel(x, y, Color(0.34, 0.34, 0.33) if (x / 32 + y / 32) % 2 == 0 else Color(0.40, 0.395, 0.38))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _shot(p: PackedStringArray, dir: String) -> void:
	var mv := float(p[3])
	hero.global_position = Vector3(0, 0.05, 0)
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	guns.select(int(p[1]))
	guns.force_aim = p[2] == "1"
	var pitch := deg_to_rad(float(p[9])) if p.size() > 9 else 0.0
	hero.cam_yaw = hero.yaw + PI
	if mv > 0.0:
		Input.action_press("move_fwd", 1.0)
		hero.walk_mode = mv < 0.6
		if mv > 1.5:
			Input.action_press("sprint")
	for i in int(p[8]):
		var f := Vector3(sin(hero.yaw), 0, cos(hero.yaw))
		guns.aim_dir = (f * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		guns.aim_from = hero.global_position + Vector3(0, 1.55, 0) - f * 1.5
		guns.tick(1.0 / 60.0, true)
		hero.aim_lock = guns.aiming
		await process_frame
	_eye(p)
	await RenderingServer.frame_post_draw
	_eye(p)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir + "/" + p[0] + ".jpg", 0.93)
	Input.action_release("move_fwd")
	Input.action_release("sprint")
	hero.walk_mode = false
	for i in 20:
		guns.force_aim = false
		guns.tick(1.0 / 60.0, true)
		await process_frame

func _eye(p: PackedStringArray) -> void:
	var at := hero.global_position + Vector3(0, float(p[4]), 0)
	if not p[4].is_valid_float():
		at = hero.skel.global_transform * hero.skel.get_bone_global_pose(hero.skel.find_bone(p[4])).origin
	var a := hero.yaw + deg_to_rad(float(p[5]))
	var e := deg_to_rad(float(p[6]))
	var d := float(p[7])
	cam.global_position = at + Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e)) * d
	cam.look_at(at, Vector3.UP)
	cam.fov = 38.0
