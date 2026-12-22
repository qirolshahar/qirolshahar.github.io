extends SceneTree
## Development tool: photos of one car in daylight on asphalt, from a few angles, to judge a model.
##   xvfb-run godot --path . --resolution 1600x900 -s tools/shot_car.gd -- --model=nissan_350z_2003 --out=/tmp/x
var model := "nissan_350z_2003"
var out := "/tmp"

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="): model = a.substr(8)
		if a.begins_with("--out="): out = a.substr(6)
	call_deferred("_run")

func _run() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pm := PanoramaSkyMaterial.new()
	pm.panorama = load("res://textures/env/city_refl.jpg")
	sky.sky_material = pm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(60, 60)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.16, 0.17)
	gm.roughness = 0.9
	pl.material = gm
	ground.mesh = pl
	root.add_child(ground)
	var floor_body := StaticBody3D.new()
	var fcs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(60, 1, 60)
	fcs.shape = fbox
	fcs.position.y = -0.5
	floor_body.add_child(fcs)
	root.add_child(floor_body)
	var car: Node3D
	if OS.get_environment("RAW") == "1":
		car = (load("res://assets/vehicles/" + model + ".glb") as PackedScene).instantiate()
		car.rotation.y = -PI / 2.0
		root.add_child(car)
	else:
		car = Car.create(model, -1, Color(0.62, 0.05, 0.05))
		root.add_child(car)
	car.global_position = Vector3(0, 0.05, 0)
	for i in 90: await physics_frame   # let the springs settle so the wheels sit in their arches
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.current = true
	var shots := [] if OS.get_environment("ONLY") == "side" else [["front34", Vector3(4.2, 1.3, 4.6)], ["side", Vector3(6.2, 1.1, 0.4)], ["rear34", Vector3(-4.0, 1.5, -4.8)],
		["front", Vector3(0.3, 0.9, 6.5)], ["cabin", Vector3(0.9, 1.25, 0.7)]]
	if OS.get_environment("ONLY") == "side":
		shots = [["side", Vector3(6.2, 1.1, 0.4)]]
	for s in shots:
		cam.global_position = car.global_position + s[1]
		var tgt := car.global_position + Vector3(0, 0.6, 0)
		if s[0] == "cabin":
			cam.global_position = car.global_position + Vector3(0.75, 1.35, 1.3)
			tgt = car.global_position + Vector3(0.1, 0.9, -0.1)
		cam.look_at(tgt, Vector3.UP)
		for i in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_jpg(out + "/" + s[0] + ".jpg", 0.92)
		print("SHOT ", s[0])
	quit(0)
