extends Node3D
# Isolated paused-world car viewer. Keep game time, damage and traffic unchanged.
var cam := Camera3D.new()
var yaw := -0.70
var elevation := 0.105
var distance_m := 6.5
var auto_turn := false
var vehicle: Car
var colors := [Color("cd571a"),Color("263449"),Color("b8bdc1"),Color("931318")]
var paint_index:=0

func _ready() -> void:
	var tex:=load("res://textures/env/bay.jpg") as Texture2D
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=tex
	sky.sky_material=pano
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=0.68
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	var lighting:=WorldEnvironment.new()
	lighting.environment=env
	add_child(lighting)
	var room:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3.ONE*60.
	room.mesh=box
	room.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/bay.gdshader")
	mat.set_shader_parameter("pano",tex)
	room.material_override=mat
	add_child(room)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-53,138,0)
	key.light_color=Color("fff3de")
	key.light_energy=0.93
	add_child(key)
	vehicle=Car.create("nissan_350z_2003",3,colors[0])
	vehicle.freeze=true
	vehicle.rotation.y=PI
	vehicle.position.y=-vehicle.floor_y+.003
	vehicle.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(vehicle)
	# A static showcase has no physics ticks to settle the suspension.
	for w in vehicle._wheels:
		var hub:=Node3D.new()
		vehicle.add_child(hub)
		hub.position=w.get_meta("axle_local")
		for part in w.get_children():part.reparent(hub,false)
	for mi in vehicle._mis:
		for i in mi.mesh.get_surface_count():
			var base=mi.get_active_material(i)
			if not base is StandardMaterial3D:continue
			if base in vehicle.get_meta("z_stops",[]):continue
			var m:StandardMaterial3D=base.duplicate()
			if m.clearcoat_enabled or m.next_pass is ShaderMaterial:
				var coat:=ShaderMaterial.new()
				coat.shader=preload("res://shaders/bay_coat.gdshader")
				coat.set_shader_parameter("pano",tex)
				coat.set_shader_parameter("glass",not m.clearcoat_enabled)
				coat.render_priority=2
				if m.clearcoat_enabled and m.next_pass:
					coat.next_pass=m.next_pass.next_pass
				m.next_pass=coat
			if m.clearcoat_enabled:
				m.metallic=.48
				m.roughness=.29
				m.clearcoat=.55
			mi.set_surface_override_material(i,m)
	add_child(cam)
	cam.current=true
	cam.near=.12
	cam.far=75.
	aim()

var cabin_view := false
var glance := Vector2.ZERO

var brake_preview := false

func toggle_brake() -> void:
	brake_preview = not brake_preview
	Car.set_z_stop(vehicle,brake_preview)
	if brake_preview:
		auto_turn = false
		cabin_view = false
		yaw = -2.82
		elevation = .075
		distance_m = 5.95
		aim()

func toggle_door() -> void:
	vehicle.set_door(vehicle.door_want < .5)

func toggle_cabin() -> void:
	cabin_view = not cabin_view
	auto_turn = false
	glance = Vector2.ZERO
	aim()

func spin() -> void:
	cabin_view = false
	auto_turn = not auto_turn
	aim()

func aim() -> void:
	if cabin_view:
		cam.near = .035
		cam.position = Vector3(-.37,1.115,.424)
		cam.look_at(Vector3(-.18,.842,-.40))
		cam.rotate_y(glance.x)
		cam.rotate_object_local(Vector3.RIGHT,glance.y)
		cam.fov = 62.
		return
	cam.near = .12
	var target:=Vector3(0,.71,0)
	cam.position=target+Vector3(sin(yaw)*cos(elevation),sin(elevation),-cos(yaw)*cos(elevation))*distance_m
	cam.look_at(target)
	var size:=get_viewport().get_visible_rect().size
	cam.fov=clampf(rad_to_deg(2.*atan(2.72/maxf(0.3,size.x/size.y)/6.5)),23.,92.)

func _process(dt:float)->void:
	if auto_turn:
		yaw+=dt*.23
		aim()

func orbit(delta:Vector2)->void:
	auto_turn=false
	if cabin_view:
		glance.x = clampf(glance.x+delta.x*.005,-1.75,1.75)
		glance.y = clampf(glance.y+delta.y*.004,-.66,.61)
		aim()
		return
	yaw+=delta.x*.006
	elevation=clampf(elevation+delta.y*.004,-.035,.68)
	aim()

func zoom(ratio:float)->void:
	if cabin_view:
		cam.fov = clampf(cam.fov*ratio,35.,80.)
		return
	distance_m=clampf(distance_m*ratio,3.1,10.)
	aim()

func change_color()->void:
	paint_index=(paint_index+1)%colors.size()
	vehicle.repaint(colors[paint_index])
