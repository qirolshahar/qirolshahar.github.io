extends SceneTree
## Pictures of the game's Samarkand, for the eye: xvfb-run godot --path godot -s tools/samarkand/view.gd -- <out> <mode> "name|x,y,z|tx,ty,tz|fov" ...
## y counts from the ground. mode: agx or filmic, and night

var shots: Array = []
var out := ""
var cam: Camera3D
var city: City
var env: Environment


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	for i in range(2, a.size()):
		shots.append(a[i].split("|"))
	_go.call_deferred(a[1])


func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


func _go(mode: String) -> void:
	var t0 := Time.get_ticks_msec()
	root.size = Vector2i(1280, 720)
	root.msaa_3d = Viewport.MSAA_4X
	city = City.new()
	root.add_child(city)
	city.build()
	print("BUILD ", Time.get_ticks_msec() - t0, " ms")
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	for k in {"sky_top_color": Color(0.16, 0.4, 0.8), "sky_horizon_color": Color(0.64, 0.8, 0.95), "ground_horizon_color": Color(0.62, 0.66, 0.7),
			"ground_bottom_color": Color(0.2, 0.2, 0.22), "sky_curve": 0.22}:
		sm.set_shader_parameter(k, {"sky_top_color": Color(0.16, 0.4, 0.8), "sky_horizon_color": Color(0.64, 0.8, 0.95), "ground_horizon_color": Color(0.62, 0.66, 0.7),
			"ground_bottom_color": Color(0.2, 0.2, 0.22), "sky_curve": 0.22}[k])
	sky.sky_material = sm
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if mode.contains("filmic") else Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.1 if mode.contains("filmic") else 1.8
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.61, 0.69)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.62
	sun.light_color = Color(1.0, 0.823, 0.627).linear_to_srgb()
	root.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -City.TO_SUN, Vector3.UP)
	cam = Camera3D.new()
	cam.far = 2200.0
	root.add_child(cam)
	cam.make_current()
	if mode.contains("night"):
		city.set_light(Color(0.012, 0.016, 0.028), Color(0.010, 0.014, 0.024), Color(1.0, 0.72, 0.42), Color(0.012, 0.018, 0.03), Color(0, 0, 0), 1.0, 2600.0)
		sm.set_shader_parameter("night", 1.0)
		sm.set_shader_parameter("sky_top_color", Color(0.008, 0.012, 0.035))
		sm.set_shader_parameter("sky_horizon_color", Color(0.067, 0.105, 0.18))
	for s: PackedStringArray in shots:
		var at := _v(s[1])
		var to := _v(s[2])
		at.y += City.hy(at.x, at.z)
		to.y += City.hy(to.x, to.z)
		cam.fov = float(s[3]) if s.size() > 3 else 60.0
		cam.look_at_from_position(at, to)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out + s[0] + ".jpg", 0.92)
		var seen := {"Trees": 0, "Things": 0, "Streets": 0}
		for g: String in seen:
			for x in city.get_node(g).get_children():
				seen[g] += int(x.visible)
		print("SHOT ", s[0], " ", seen, " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" objects ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	print("MEM tex ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " buf ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576)
	quit()
