extends SceneTree
## City car (scripts/car.gd + cardamage.gd) into a wall on an empty lot,
## filmed from the side for a short clip. Args: OUT_DIR speed_kmh car_id
var out := ""
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var kmh := float(args[1]) if args.size() > 1 else 50.0
	var id := args[2] if args.size() > 2 else "chevrolet_gentra"
	DirAccess.make_dir_recursive_absolute(out)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.9
	world.add_child(sun)
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(80, 1, 200)
	fs.shape = fb
	floor_body.add_child(fs)
	var fm := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = fb.size
	fm.mesh = fbm
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("4d4b47")
	concrete.roughness = 0.8
	fm.material_override = concrete
	floor_body.add_child(fm)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(6, 3, 1.5)
	ws.shape = wb
	wall.add_child(ws)
	var wm := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = wb.size
	wm.mesh = wbm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color("6f6b64")
	wm.material_override = wmat
	wall.add_child(wm)
	wall.position = Vector3(0, 1.5, -40)
	world.add_child(wall)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var c: Car = Car.create(id, -1, Color(0.02, 0.02, 0.02))
	world.add_child(c)
	c.global_transform = Transform3D(Basis.looking_at(Vector3(0, 0, 1), Vector3.UP), Vector3(0, 0.8, 30))
	for i in 40: await physics_frame
	var n := 0
	var hit := -1
	var dm: Node = c.get_node("Damage")
	for i in 900:
		var v := c.speed_kmh()
		c.drive(1.0 / 60.0, (1.0 if v < kmh else 0.0) if hit < 0 else 0.0, 0.0, false)
		await physics_frame
		var front_z := c.global_position.z - c.length * 0.5
		if hit < 0 and front_z < -39.25 + 0.3: hit = i
		if c.global_position.z < -31.0 or hit >= 0:
			cam.global_position = Vector3(3.6, 1.15, -37.4)
			cam.look_at(Vector3(-0.2, 0.6, -38.4), Vector3.UP)
			cam.fov = 50.0
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out.path_join("f%03d.jpg" % n), 0.9)
			n += 1
		if hit >= 0 and i > hit + 200: break
	print("CITYCRASH kmh=%.0f hit_frame=%d frames=%d lamps=%s steam=%s" % [kmh, hit, n, str(dm._lamps), str(dm._steam != null and dm._steam.emitting)])
	quit()
