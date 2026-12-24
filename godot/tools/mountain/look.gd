extends SceneTree
## godot --path . -s tools/mountain/look.gd -- OUTDIR "s,off,up[,car s,car off[,b]]:s,off,up;..." [FOV]
## Pictures of the mountain road alone, without the city: quick to compare with the film.

func _initialize() -> void:
	run()


func run() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_msec()
	var main: Node3D = load("res://tools/mountain/stub.gd").new()
	root.add_child(main)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 7000.0
	main.cam = cam
	main.add_child(cam)
	cam.make_current()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		Car.lod = 0.45
	var m := MountainRoad.new()
	main.add_child(m)
	m.setup(main)
	cam.environment = m.env
	print("LOOK built ms=", Time.get_ticks_msec() - t0)
	var car := Car.create(Car.TRACKER_ID)
	main.add_child(car)
	main.car = car
	root.msaa_3d = Viewport.MSAA_4X
	var layer := CanvasLayer.new()
	layer.layer = 0
	root.add_child(layer)
	var last := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/sharpen.gdshader")
	mat.set_shader_parameter("amount", 0.32)
	last.material = mat
	last.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(last)
	last.size = root.get_visible_rect().size
	var i := 0
	for shot in a[1].split(";"):
		var ab := shot.split(":")
		var p := ab[0].split_floats(",")
		var q := ab[1].split_floats(",")
		var cs := p[3] if p.size() > 3 else p[0] - 60.0
		m.put(car, cs, p[4] if p.size() > 4 else 1.9, p.size() > 5)
		for k in 40:
			await physics_frame
		cam.global_position = m.at(p[0], p[1]) + Vector3.UP * p[2]
		cam.look_at(m.at(q[0], q[1]) + Vector3.UP * q[2])
		cam.fov = float(a[2]) if a.size() > 2 else 50.0
		m._see(p[0])
		for k in 12:
			m.draw(0.1)
		m.grade(mat, true)
		for k in 3:
			await process_frame
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/m%d.jpg" % [a[0], i], 0.93)
		print("LOOK ", i, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " cell=", m._cell, " car_y=", snappedf(car.global_position.y - m.at(cs).y, 0.01))
		i += 1
	quit()
