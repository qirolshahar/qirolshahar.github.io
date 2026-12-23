extends SceneTree
## Matched views of the actual city geometry and production gate (not a standalone mockup).
const Gate=preload("res://scripts/crash_gate.gd")
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var out:=OS.get_environment("QS_FACILITY_SHOTS")
	if out.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var root3:=Node3D.new()
	root.add_child(root3)
	var w:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var sm:=ShaderMaterial.new()
	sm.shader=load("res://shaders/sky.gdshader")
	sm.set_shader_parameter("sky_top_color",Color(0.16,0.4,0.8))
	sm.set_shader_parameter("sky_horizon_color",Color(0.64,0.8,0.95))
	sm.set_shader_parameter("ground_horizon_color",Color(0.62,0.66,0.7))
	sm.set_shader_parameter("ground_bottom_color",Color(0.2,0.2,0.22))
	sm.set_shader_parameter("sky_curve",0.22)
	sky.sky_material=sm
	sky.radiance_size=Sky.RADIANCE_SIZE_64
	e.sky=sky
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution=0.45
	e.ambient_light_color=Color(0.68,0.68,0.66)
	e.ambient_light_energy=0.8
	e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure=0.62
	e.fog_enabled=true
	e.fog_light_color=Color(0.72,0.82,0.94)
	e.fog_density=0.0009
	e.adjustment_enabled=true
	e.adjustment_contrast=1.14
	e.adjustment_saturation=1.22
	w.environment=e
	root3.add_child(w)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-35,0)
	sun.light_energy=2.2
	sun.light_color=Color(1.0,0.93,0.8)
	sun.directional_shadow_max_distance=150.0
	sun.shadow_enabled=true
	root3.add_child(sun)
	var city:=City.new()
	city.light=true
	root3.add_child(city)
	city.build()
	var gate:=Gate.new()
	gate.name="Avtopoligon"
	var x:=City.gl(7)
	var z:=City.ORG-City.RH-0.7
	gate.position=Vector3(x,City.hy(x,z),z)
	root3.add_child(gate)
	if gate.has_method("build_facility"):gate.call("build_facility")
	var camera:=Camera3D.new()
	root3.add_child(camera)
	camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov=65
	camera.far=1250
	camera.make_current()
	var views:=[
		["approach",Vector3(0,2.2,28),Vector3(0,4,-18),60.0],
		["front",Vector3(25,5,10),Vector3(-8,4,-22),68.0],
		["overview",Vector3(48,52,5),Vector3(-4,2,-28),65.0],
		["inside",Vector3(16,4,-8),Vector3(-8,5,-25),65.0]
	]
	for view in views:
		camera.global_position=gate.position+view[1]
		camera.look_at(gate.position+view[2],Vector3.UP)
		camera.fov=view[3]
		camera.reset_physics_interpolation()
		for i in 5:
			await process_frame
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png(out.path_join(view[0]+".png"))
		print("GATEVIEW ",view[0]," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit(0)
