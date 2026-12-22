extends Node3D
const D=preload("res://lab/dynamics.gd")
const Auto=preload("res://lab/vehicle.gd")
var rig: Node3D
var actor: Node3D
var cam: Camera3D
var speed_readout:Label3D
var speed_needle:Node3D
var train := []
const COMPARE_LANE := Vector3(0,0,3.05)
var comparison: Auto
var slabs := []
var panels := []
var hammers := []
const FX=preload("res://lab/impact_fx.gd")
const Site=preload("res://lab/scenery.gd")
const Track=preload("res://lab/pavement.gdshader")
var fx:FX
const PartFX=preload("res://lab/part_fx.gd")
var part_fx:PartFX
var track:ShaderMaterial
var barrier:ShaderMaterial
var bellows:Node3D
var rollers: Array[Node3D]=[]
var storm:ShaderMaterial
var foam:ShaderMaterial
var surge:ShaderMaterial
var dust_rng:=RandomNumberGenerator.new()
var rotor := []
var stripes := []
var dust := []
var mats := {}
var batches := {}
var sim: D
var shadow: MeshInstance3D
var camera_mode := 0
var portrait := false
var orbit := 0.0
var zoom := 1.0
var blast: Node3D


func mat(hex: String, metal:=0.0, rough:=0.76, glow:=0.0) -> StandardMaterial3D:
	var key:=str([hex,metal,rough,glow])
	if mats.has(key): return mats[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(hex)
	m.metallic=metal
	m.roughness=rough
	if glow>0:
		m.emission_enabled=true
		m.emission=Color(hex)
		m.emission_energy_multiplier=glow
	mats[key]=m
	return m

func industrial(hex:String,metal:float,rough:float) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://lab/metal.gdshader")
	m.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	m.set_shader_parameter("finish",Color(hex))
	m.set_shader_parameter("metallicity",metal)
	m.set_shader_parameter("satin",rough)
	return m

func beam(p:Vector3,extent:Vector3,m:Material,yaw:float) -> void:
	if not batches.has(m):batches[m]=[]
	batches[m].append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(extent),p))

func surface(tex: String, tint: String, size_m: float, gloss:=0.8) -> StandardMaterial3D:
	var m:=mat(tint,0.0,gloss).duplicate() as StandardMaterial3D
	m.albedo_texture=load("res://assets/tex/"+tex+"_c.jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/tex/"+tex+"_n.jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE/size_m
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func node(p:=Vector3.ZERO, parent:Node=null) -> Node3D:
	var n:=Node3D.new()
	(parent if parent else self).add_child(n)
	n.position=p
	return n

func piece(mesh:Mesh,p:Vector3,m:Material,parent:Node=null) -> MeshInstance3D:
	var inst:=MeshInstance3D.new()
	inst.mesh=mesh
	inst.material_override=m
	(parent if parent else self).add_child(inst)
	inst.position=p
	return inst

func box(p:Vector3,size:Vector3,m:Material,parent:Node=null,tilt:=0.0) -> MeshInstance3D:
	if parent==null:
		if not batches.has(m): batches[m]=[]
		batches[m].append(Transform3D(Basis(Vector3.BACK,tilt)*Basis.from_scale(size),p))
		return null
	var b:=BoxMesh.new()
	b.size=size
	var inst:=piece(b,p,m,parent)
	inst.rotation.z=tilt
	return inst

func flush() -> void:
	for m in batches:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=BoxMesh.new()
		mm.instance_count=batches[m].size()
		for i in mm.instance_count: mm.set_instance_transform(i,batches[m][i])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=m
		add_child(inst)
	batches.clear()

func drum(p:Vector3,r:float,h:float,m:Material,parent:Node=null,rot:=0.0) -> MeshInstance3D:
	var c:=CylinderMesh.new()
	c.top_radius=r
	c.bottom_radius=r
	c.height=h
	c.radial_segments=36
	c.rings=0
	var inst:=piece(c,p,m,parent)
	inst.rotation.x=rot
	return inst

func caption(p:Vector3,txt:String,sz:float,side:float=1.0,parent:Node=null) -> void:
	var l:=Label3D.new()
	l.text=txt
	l.font_size=72
	l.outline_size=3
	l.pixel_size=sz/72
	l.modulate=Color("f6f4dc")
	l.rotation.y=0 if side>0 else PI
	(parent if parent else self).add_child(l)
	l.position=p

func _world() -> void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.background_energy_multiplier=0.85
	var sky:=Sky.new()
	var sm:=PanoramaSkyMaterial.new()
	sm.panorama=load("res://assets/tex/sky_env.jpg")
	sky.sky_material=sm
	env.sky=sky
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		env.ssao_enabled=true
		env.ssao_radius=0.87
		env.ssao_intensity=1.36
		env.ssr_enabled=true
		env.ssr_max_steps=48
		env.ssr_depth_tolerance=0.21
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color=Color("ccd7e2")
	env.ambient_light_energy=0.63
	env.ambient_light_sky_contribution=0.68
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=0.91
	env.fog_enabled=true
	env.fog_light_color=Color("a6bac9")
	env.fog_density=0.00151
	env.fog_sky_affect=0.11
	env.fog_sun_scatter=0.17
	env.adjustment_enabled=true
	env.adjustment_contrast=1.045
	env.adjustment_saturation=0.86
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-21,-42,0)
	sun.light_color=Color("ffdbad")
	sun.light_energy=1.18
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=92.0
	# two cascades: the near one reaches past the car, the far one holds the still scenery (four drew it all twice more)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=0.16
	sun.shadow_bias=0.08
	sun.shadow_normal_bias=2.2       # lower values stripe the floor: the sun stands low
	sun.shadow_blur=1.12
	add_child(sun)
	cam=Camera3D.new()
	cam.far=3200.0
	cam.near=0.09
	add_child(cam)
	cam.make_current()

# Frontal test lane as crash labs build it: a smooth concrete pad
# with painted guide and distance lines, and two lighting towers aimed at
# the impact point for the high-speed cameras. The lights cast no shadows,
# which keeps the cost on built-in Intel graphics low.
func _crash_hall() -> void:
	var concrete:=surface("ph_asphalt","6f7378",3.1,0.74)
	var paint_y:=mat("e8b21a",0.0,0.5)
	var paint_w:=mat("eeeeea",0.0,0.5)
	var dark:=mat("1c1d1f",0.3,0.5)
	var lamp:=mat("ffffff",0.0,0.4,6.0)
	var start:=4.0
	var stop:=D.WALL_X-0.55
	box(Vector3((start+stop)*0.5,-0.004,0),Vector3(stop-start,0.02,7.6),concrete)
	box(Vector3((start+stop)*0.5,0.0075,0),Vector3(stop-start,0.003,0.06),paint_y)
	for x in range(int(start)+1,int(stop)):
		var major:=(int(stop)-x)%5==0
		for side in [-1,1]:
			box(Vector3(x,0.0075,side*3.3),Vector3(0.05,0.003,0.9 if major else 0.4),paint_w)
	for side in [-1,1]:
		box(Vector3((start+stop)*0.5,0.0075,side*3.75),Vector3(stop-start,0.003,0.1),paint_w)
		var foot:=Vector3(D.WALL_X-6.5,0,side*5.8)
		var mast:=node(foot)
		box(Vector3(0,2.9,0),Vector3(0.16,5.8,0.16),dark,mast)
		box(Vector3(0,0.05,0),Vector3(0.9,0.1,0.9),dark,mast)
		var head:=node(foot+Vector3(0,5.6,0))
		head.look_at_from_position(head.position,Vector3(D.WALL_X-2.6,0.6,0),Vector3.UP)
		box(Vector3(0,0,0.05),Vector3(1.9,0.9,0.12),dark,head)
		for i in 3:
			for j in 2:
				box(Vector3(-0.6+i*0.6,-0.2+j*0.4,-0.02),Vector3(0.5,0.32,0.02),lamp,head)
		# the low sun would draw the mast as a dark stripe across the car
		for part in mast.get_children()+head.get_children():
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flood:=SpotLight3D.new()
		head.add_child(flood)
		flood.position=Vector3(0,0,-0.3)
		flood.light_color=Color("f4f7ff")
		flood.light_energy=3.2
		flood.spot_range=18.0
		flood.spot_angle=34.0
		flood.spot_attenuation=0.6
		flood.shadow_enabled=false
		flood.light_specular=0.5

func pavement() -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=Track
	var files:={"stone":"ph_asphalt_c.jpg","relief":"ph_asphalt_n.jpg","grain":"track_grain.png"}
	for key in files:
		var name_:String=files[key]
		m.set_shader_parameter(key,load("res://assets/tex/"+name_))
	m.set_shader_parameter("skyline",load("res://assets/tex/sky_env.jpg"))
	m.set_shader_parameter("frozen",sim.mode in [14,15])
	m.set_shader_parameter("paint",D.CARS[sim.vehicle][7])
	m.set_shader_parameter("car_length",sim.length_m)
	return m

func _storm(water:bool) -> void:
	rig=node()
	storm=ShaderMaterial.new()
	storm.shader=preload("res://lab/storm.gdshader")
	storm.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	storm.set_shader_parameter("wave",water)
	if water:
		var front:=PlaneMesh.new()
		front.orientation=PlaneMesh.FACE_X
		front.size=Vector2(63,12.5)
		front.subdivide_width=124
		front.subdivide_depth=28
		var wave:=piece(front,Vector3(0,5,0),storm,rig)
		wave.extra_cull_margin=6
		wave.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surge=storm.duplicate() as ShaderMaterial
		surge.set_shader_parameter("trailing",true)
		var sheet:=PlaneMesh.new()
		sheet.size=Vector2(68,63)
		sheet.subdivide_width=92
		sheet.subdivide_depth=84
		var wake:=piece(sheet,Vector3(-36.35,5.74,0),surge,rig)
		wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake.extra_cull_margin=2.0
	else:
		var funnel:=CylinderMesh.new()
		funnel.bottom_radius=2.5
		funnel.top_radius=14.7
		funnel.height=57
		funnel.rings=66
		funnel.cap_bottom=false
		funnel.cap_top=false
		var vortex:=piece(funnel,Vector3(0,27,0),storm,rig)
		vortex.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam=fx.plume(Color("7aafbc") if water else Color("504743"),Color("e4f5f6") if water else Color("b9afa1"))
	foam.set_shader_parameter("alpha_scale",0.88)
	dust_rng.seed=4172
	var quad:=QuadMesh.new()
	for j in 78:
		var spray:=piece(quad,Vector3.ZERO,foam,rig)
		spray.scale=Vector3.ONE*dust_rng.randf_range(1.4,4.6)
		spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.append(spray)

func build(s:D, comparison_vehicle: int = -1) -> void:
	sim=s
	_world()
	var mode:=s.mode
	var steel:=industrial("39474e",0.62,0.37)
	var bright:=industrial("959d9e",0.79,0.24)
	var orange:=industrial("d65c1b",0.33,0.42)
	var red:=industrial("ac3924",0.21,0.47)
	var yellow:=industrial("ce8b18",0.22,0.46)
	var white:=surface("ph_asphalt","eeeae1",6.75,0.62)
	var rubber:=mat("171b20",0.03,0.93)
	var concrete:=surface("ph_pave","9097a0",4.5)
	track=pavement()
	var road:=track
	var ice:=track
	fx=FX.new()
	add_child(fx)
	fx.build(sim)
	part_fx=PartFX.new()
	add_child(part_fx)
	part_fx.build()
	var ground_y:float=-42.0 if mode==5 else 0.0
	box(Vector3(600,ground_y-0.53,0),Vector3(2200,1,1700),surface("asphalt","746d5d",19.0))
	if mode==5:
		box(Vector3(-17,-0.35,0),Vector3(46,0.7,14),road)
		box(Vector3(900,-0.35,0),Vector3(1320,0.7,14),road)
		for i in 39:
			var slab:=node(Vector3(9+i*6,-0.33,0))
			slabs.append(slab)
			box(Vector3.ZERO,Vector3(5.98,0.66,14),road,slab)
			for side in [-1,1]:
				box(Vector3(0,0.67,side*6.7),Vector3(5.98,0.68,0.5),yellow,slab)
				box(Vector3(0,-0.98,side*4.8),Vector3(6,1.45,0.55),red,slab)
				if i%5==0: drum(Vector3(i*6+8,-23,side*4.7),1.2,42.0,concrete)
	elif mode==8:
		box(Vector3(-14,90,0),Vector3(44,180,14),concrete)
		for i in 1000:
			var y:float=(999-i)*D.STEP_H
			box(Vector3(8+(i+0.5)*D.STEP_X,y-0.4,0),Vector3(D.STEP_X,0.8,14),concrete)
			if i%10==0: box(Vector3(8+(i+0.5)*D.STEP_X,y+0.005,0),Vector3(0.1,0.012,14),yellow)
	else:
		box(Vector3(750,-0.31,0),Vector3(1700,0.62,16),ice if mode in [14,15] else road)
		for side in [-1,1]:
			box(Vector3(750,0.01,side*5.92),Vector3(1700,0.016,0.14),yellow)
			for i in range(-4,154):
				var x:=i*10.0
				box(Vector3(x,0.009,side*3.1),Vector3(4,0.014,0.11),white)
				box(Vector3(x,0.015,side*5.52),Vector3(0.14,0.02,0.64),white)
				# Keep the low camera and the vehicle on one unobstructed
				# apron, including the wider standoff for vertical video.
				if (side==-1 and i>=-1 and i<22) or (mode in [2,3,11] and abs(i)<2) or (mode==7 and i<85):continue
				box(Vector3(x,0.39,side*7.5),Vector3(9.98,0.78,0.5),concrete)
				box(Vector3(x,0.81,side*7.5),Vector3(9.9,0.08,0.52),steel)
				box(Vector3(x,1.0,side*7.5),Vector3(0.10,0.36,0.14),steel)
				if i<50:
					box(Vector3(x+4.85,0.58,side*7.23),Vector3(0.18,0.31,0.08),orange if i%2==0 else white)
					for k in 4:
						box(Vector3(x-4.0+2.3*k,0.29,side*7.24),Vector3(0.095,0.095,0.035),steel)
		for x in ([] if mode==7 else [0,12,240]):
			for i in 20:
				box(Vector3(x+0.32*(i%2),0.022,(i-10)*0.56),Vector3(0.32,0.012,0.55),white)
	Site.new().build(self,ground_y)
	var sheds:=[surface("lf1","b0a8a2",10.0),surface("bk0","c0c3c8",10.0),surface("lf0","adaaa3",12.0)]
	var shutters:=surface("f2","939998",7.0,0.38)
	var rng:=RandomNumberGenerator.new()
	rng.seed=171
	for side in [-1,1]:
		for i in range(-2,26):
			var x:=float(i*60+8)
			var z:float=side*rng.randf_range(50,83)
			var h:=rng.randf_range(6.0,13.8)
			var facade:StandardMaterial3D=sheds[rng.randi()%3]
			box(Vector3(x,h*0.5+ground_y,z),Vector3(40,h,16),facade)
			box(Vector3(x,h+ground_y,z),Vector3(41,0.5,17.2),steel)
			box(Vector3(x,h*0.72+ground_y,z-side*8.1),Vector3(39,0.36,0.12),steel)
			for j in 11:
				box(Vector3(x-19+j*3.8,h*0.5+ground_y,z-side*8.28),Vector3(0.23,h,0.38),bright)
			for j in 3:
				box(Vector3(x-12+j*12,2.55+ground_y,z-side*8.46),Vector3(6.9,5.1,0.28),shutters)
			if i<10:
				for j in 3:
					var bay:=Vector3(x-12+j*12,ground_y,z-side*8.73)
					box(bay+Vector3.UP*5.34,Vector3(7.7,0.17,1.48),steel)
					for k in [-1,1]:
						box(bay+Vector3(k*3.56,2.6,0),Vector3(0.19,5.2,0.32),steel)
						box(bay+Vector3(k*3.37,0.61,-side*0.94),Vector3(0.17,1.22,0.17),yellow)
					for k in 14:box(bay+Vector3(0,k*0.35+0.16,side*0.09),Vector3(6.88,0.036,0.095),steel)
			for j in 4: box(Vector3(x-12+j*8,h+0.88+ground_y,z),Vector3(3.1,1.40,3.4),steel)
			if i<8:caption(Vector3(x,h-1.0+ground_y,z-side*8.55),"QIROL   /   %02d" % (i+3),0.98,-side)
			var mast:=Vector3(x+20,ground_y,side*13)
			drum(mast+Vector3.UP*7.5,0.14,15,bright)
			box(mast+Vector3.UP*15,Vector3(4.4,1.7,0.32),steel)
			for j in 5:
				box(mast+Vector3(-1.65+j*0.83,15,-side*0.2),Vector3(0.71,1.29,0.12),mat("ffefcb",0.05,0.4,1.2))
	if mode in [0,1]:
		barrier=industrial("787774",0.0,0.83)
		barrier.set_shader_parameter("wall",true)
		if s.padded:barrier.set_shader_parameter("finish",Color("3b687d"))
		if s.pole==4:
			# Offset block: its face ends 40% of the way across the car.
			box(Vector3(D.WALL_X+0.4,0.55,-0.86),Vector3(0.6,1.1,1.5),concrete)
			bellows=node(Vector3(D.WALL_X+0.1,0.55,-0.86))
			for layer in 10:
				box(Vector3(-0.03-0.06*layer,0,0),Vector3(0.06,1.1,1.5),bright if layer%2 else rubber,bellows)
			box(Vector3(-0.59,0,0),Vector3(0.02,1.11,1.51),orange,bellows)
		elif s.pole>0:
			var post:=(preload("res://lab/QS_Post.glb") as PackedScene).instantiate() as Node3D
			add_child(post)
			post.position=Vector3(D.WALL_X-0.5,0,s.pole_z())
		for i in (100 if mode==0 else (0 if s.pole>0 else 1)):
			var root:=node(Vector3(D.WALL_X+i*D.SPACING,0,0))
			panels.append(root)
			var thick:=0.11 if mode==0 else 1.0
			if s.padded:
				# Fixed backplate, guided folding layers and a moving strike face.
				thick=0.11
				root.position.x=D.WALL_X-0.445
				box(Vector3(D.WALL_X+1.10,1.45,0),Vector3(1.0,2.9,12.6),concrete)
				bellows=node(Vector3(D.WALL_X+0.60,0,0))
				for j in 10:
					var x:float=-0.99*(j+0.5)/10.0
					box(Vector3(x,1.38,0),Vector3(0.096,2.62,12.14),rubber,bellows)
					for edge in [-1,1]:
						box(Vector3(x,1.36,edge*6.11),Vector3(0.067,2.59,0.12),bright,bellows)
					box(Vector3(x,2.70,0),Vector3(0.064,0.09,12.24),orange,bellows)
			box(Vector3(0,1.45,0),Vector3(thick,2.9,12.6),barrier,root)
			if s.padded:
				for z in [-2.38,-1.78,1.78,2.38]:
					for h in [0.22,1.28,2.56]:
						box(Vector3(-0.072,h,z),Vector3(0.04,0.083,0.083),bright,root)
				for j in 16:
					box(Vector3(-0.062,1.71,-3.0+0.4*j),Vector3(0.012,0.086,0.394),orange if j%2 else white,root)
			for j in 9:
				if mode==1 and j in [3,4,5]:continue
				box(Vector3(-thick*0.5-0.02,1.45,j*1.4-5.6),Vector3(0.035,2.86,0.18),steel,root)
			for side in [-1,1]:
				box(Vector3(0,1.45,side*6.25),Vector3(thick+0.085,2.9,0.15),orange,root)
			box(Vector3(0,2.84,0),Vector3(thick+0.09,0.17,12.6),yellow,root)
			var num:=Label3D.new()
			num.text=("DAMPER    /    02" if s.padded else "IMPACT    /    02") if mode==1 else "%03d" % (i+1)
			num.position=Vector3(-thick*0.5-0.06,2.29 if mode==1 else 1.48,0)
			num.rotation.y=-PI/2
			num.font_size=80
			num.pixel_size=0.0048 if mode==1 else 0.011
			num.modulate=Color("dad7c5")
			num.outline_size=0 if mode==1 else 3
			root.add_child(num)
	if mode==1:
		_crash_hall()
		if not panels.is_empty():
			for z in [-5.1,-3.9,3.9,5.1]:
				for n in 6:
					box(Vector3(-0.095 if s.padded else -0.54,0.23+0.46*n,z),Vector3(0.06,0.44,1.11),yellow if n%2 else rubber,panels[0])
		for x in [17.0,22.0,27.0]:
			for z in [-4.5,4.5]:
				box(Vector3(x,0.06,z),Vector3(0.52,0.11,0.52),rubber)
				var cone:=CylinderMesh.new()
				cone.top_radius=0.05
				cone.bottom_radius=0.21
				cone.height=0.71
				piece(cone,Vector3(x,0.45,z),orange)
				drum(Vector3(x,0.49,z),0.14,0.12,white)
	if mode==2:
		box(Vector3(0,0.026,0),Vector3(8.48,0.06,4.46),steel)
		box(Vector3(0,0.09,0),Vector3(8,0.14,3.0),rubber)
		var machined:=industrial("637482",0.74,0.31)
		var signal_lamp:=mat("ffa536",0.04,0.15,1.4)
		for side in [-1,1]:
			box(Vector3(0,0.23,side*1.65),Vector3(8.1,0.38,0.29),steel)
			box(Vector3(0,0.41,side*1.65),Vector3(8.19,0.077,0.36),orange)
			box(Vector3(0,0.086,side*2.13),Vector3(8.38,0.09,0.11),orange)
			for x in [-4,4]:
				box(Vector3(x,0.30,side*1.82),Vector3(0.39,0.52,0.61),machined)
				box(Vector3(x,0.41,side*2.14),Vector3(0.17,0.068,0.047),signal_lamp)
			for j in 14:
				var center:=Vector3(j*0.55-3.575,0.244,side*1.87)
				var hub:=node(center)
				rollers.append(hub)
				drum(Vector3.ZERO,0.18,0.25,machined,hub,PI/2)
				drum(Vector3(0,0,side*0.136),0.145,0.036,rubber,hub,PI/2)
				drum(Vector3(0,0,side*0.155),0.077,0.05,bright,hub,PI/2)
				box(Vector3(0,0,side*0.182),Vector3(0.10,0.022,0.013),steel,hub)
				for k in 4:
					box(center+Vector3(0.111*cos(PI*0.5*k),0.111*sin(PI*0.5*k),side*0.16),Vector3(0.029,0.029,0.02),bright)
		for j in 18:
			stripes.append(box(Vector3.ZERO,Vector3(0.045,0.014,2.96),machined,self))
	if mode in [3,11]:
		var tall:=5.6 if mode==3 else 12.0
		for side in [-1,1]:
			box(Vector3(0,0.065,side*2.5),Vector3(7.5,0.13,0.79),steel)
			box(Vector3(0,0.14,side*2.68),Vector3(7.42,0.02,0.1),orange)
		for x in [-3.4,3.4]:
			for z in [-2.4,2.4]:
				drum(Vector3(x,tall/2,z),0.17,tall,bright)
				drum(Vector3(x,0.32,z),0.36,0.64,steel)
				for k in 6:
					drum(Vector3(x,0.67+k*0.12,z),0.19,0.093,orange if k%2 else rubber)
				for k in 8:
					drum(Vector3(x+cos(k*PI/4)*0.295,0.67,z+sin(k*PI/4)*0.295),0.041,0.10,bright)
		box(Vector3(0,tall,0),Vector3(7.9,0.8,5.7),steel)
		caption(Vector3(0,tall,2.86),"QIROL    /    "+("PRESS  04" if mode==3 else "MAGNET  12"),0.43)
		rig=node()
		if mode==3:
			for x in [-3.4,3.4]:
				for z in [-2.4,2.4]:
					for j in 3:
						drum(Vector3(x,4.74+j*0.17,z),0.305,0.128,steel)
					for j in 6:
						drum(Vector3(x+0.26*cos(j*PI/3),5.14,z+0.26*sin(j*PI/3)),0.035,0.15,bright)
			box(Vector3(0,0.28,0),Vector3(6.55,0.56,4.48),yellow,rig)
			box(Vector3(0,0.031,0),Vector3(6.58,0.057,4.53),steel,rig)
			for n in 23:
				box(Vector3(-3.08+n*0.28,0.002,0),Vector3(0.057,0.01,4.2),bright,rig)
			for z in [-2.23,2.23]:
				box(Vector3(0,0.04,z),Vector3(6.57,0.095,0.10),steel,rig)
				box(Vector3(0,0.535,z),Vector3(6.57,0.073,0.10),steel,rig)
				for k in 14:
					drum(Vector3(-3.23+k*0.495,0.044,z*1.023),0.031,0.039,bright,rig,PI/2)
			for j in 13:
				box(Vector3(-3.0+j*0.5,0.28,2.25),Vector3(0.22,0.49,0.04),rubber,rig,-0.36)
			for x in [-1.6,1.6]:
				drum(Vector3(x,2.5,0),0.52,4.1,bright,rig)
				drum(Vector3(x,tall-1,0),0.7,1.52,orange)
		else:
			drum(Vector3(0,11.44,0),0.39,1.12,bright)
			for n in 6:drum(Vector3(0,10.13+n*0.154,0),2.04,0.082,steel)
			for n in 24:
				var a:=n*TAU/24.0
				drum(Vector3(1.92*cos(a),9.95,1.92*sin(a)),0.065,0.09,bright)
			drum(Vector3(0,10.5,0),2.0,1.0,red)
			drum(Vector3(0,10.03,0),2.14,0.12,steel)
	if mode==4:
		var levels:=maxi(1,roundi(s.height/4.0))
		var lift_h:=s.height/levels
		for sx in [-1,1]:
			for sz in [-1,1]:
				box(Vector3(-9+sx*2.42,s.height*0.5,sz*2.42),Vector3(0.28,s.height,0.28),steel)
		for i in levels:
			var y:float=(i+0.5)*lift_h
			for side in [-1,1]:
				box(Vector3(-9,y+lift_h*0.5,side*2.42),Vector3(5.24,0.21,0.28),orange if i%5==0 else bright)
				box(Vector3(-9+side*2.42,y+lift_h*0.5,0),Vector3(0.28,0.21,5.24),steel)
				var pitch:=atan(lift_h/4.84)*(1.0 if i%2==0 else -1.0)
				var span:=Vector2(4.84,lift_h).length()
				box(Vector3(-9,y,side*2.42),Vector3(span,0.19,0.14),steel,null,pitch)
				if not batches.has(steel):batches[steel]=[]
				var brace:=Basis(Vector3.RIGHT,pitch)*Basis.from_scale(Vector3(0.14,0.19,span))
				batches[steel].append(Transform3D(brace,Vector3(-9+side*2.42,y,0)))
			if i%5==0:
				box(Vector3(-9,y+lift_h*0.5,0),Vector3(5.5,0.13,5.5),steel)
		for x in [-11.4,-6.6]:box(Vector3(x,s.height+1.74,0),Vector3(0.3,3.5,0.33),steel)
		for z in [-0.63,0.63]:box(Vector3(0,s.height+2.25,z),Vector3(0.039,2.3,0.039),rubber)
		box(Vector3(-4,s.height+3.5,0),Vector3(14.0,0.65,1.7),orange)
		for i in 7:
			box(Vector3.ZERO+Vector3.UP*(0.011+i*0.002),Vector3(10.0-i*1.4,0.002,10.0-i*1.4),white if i%2 else red)
	if mode==6:
		for side in [-1,1]:
			var r:=node(Vector3(17.8,1.25,side*2.22))
			rotor.append(r)
			drum(Vector3.ZERO,1.87,2.8,steel,r)
			drum(Vector3(0,1.48,0),1.28,0.2,orange,r)
			for j in 18:
				var arm:=node(Vector3.ZERO,r)
				arm.rotation.y=j*TAU/18.0
				box(Vector3(1.91,0,0),Vector3(0.49,2.55,0.28),bright,arm)
				drum(Vector3(0.98,1.63,0),0.082,0.12,rubber,arm)
	if mode==7:
		rig=node()
		preload("res://lab/freight.gd").new().build(self)
		for i in range(1,s.count):
			var other:=Auto.new()
			add_child(other)
			other.build(s.rail_car(i),i)
			train.append(other)
	if mode==9:
		for i in 6:
			var x:=24.0+i*20
			for z in [-6.6,6.6]:box(Vector3(x,3.75,z),Vector3(0.42,7.5,0.42),steel)
			box(Vector3(x,7.45,0),Vector3(0.52,0.62,14.0),orange)
			var pend:=node(Vector3(x,7.2,0))
			hammers.append(pend)
			drum(Vector3(0,-3.0,0),0.14,6,bright,pend)
			drum(Vector3(0,-6.25,0),1.03,2.75,steel,pend,PI/2)
			for side in [-1,1]:
				drum(Vector3(0,-6.25,1.41*side),0.73,0.12,rubber,pend,PI/2)
				drum(Vector3(0,-6.25,1.49*side),0.32,0.11,bright,pend,PI/2)
				for n in 8:
					drum(Vector3(0.56*cos(n*PI/4),-6.25+0.56*sin(n*PI/4),1.5*side),0.054,0.11,bright,pend,PI/2)
			for z in [-1.1,1.1]: drum(Vector3(0,-6.25,z),1.08,0.24,yellow,pend,PI/2)
	if mode in [10,18]:_storm(mode==10)
	if mode==12:
		for i in 108:
			var theta:float=(i+0.5)*TAU/108.0
			var center:=Vector3(D.LOOP_START,D.RADIUS,0)+Vector3(sin(theta),-cos(theta),0)*(D.RADIUS+0.21)
			if i%4==0:
				for side in [-1,1]:
					var truss:=center+Vector3(0,0,4.37*side)
					box(truss,Vector3(3.18,0.33,0.32),steel,null,theta)
					box(truss,Vector3(0.19,0.78,0.66),bright,null,theta)
					if i in [12,96]:
						box(Vector3(truss.x,truss.y/2,truss.z),Vector3(0.48,truss.y,0.51),steel)
			box(center,Vector3(0.82,0.42,8.0),road,null,theta)
			for side in [-1,1]:
				box(center+Vector3(0,0,side*4.1),Vector3(0.84,0.38,0.26),orange if i%6 else white,null,theta)
	if mode in [13,14,17]:
		var run:=210.0 if mode==14 else 20.0
		var rise:=run*(D.SLOPE if mode==14 else D.RAMP)
		var mid:=Vector3((12 if mode==14 else 10)+run/2,rise/2-0.23,0)
		var pitch:=atan(rise/run)
		box(mid,Vector3(Vector2(run,rise).length(),0.42,13.0),ice if mode==14 else road,null,pitch)
		for z in [-6.35,6.35]:
			box(mid+Vector3(0,0.2,z),Vector3(Vector2(run,rise).length(),0.63,0.32),yellow,null,pitch)
		if mode==14:box(Vector3(960,rise-0.3,0),Vector3(1476,0.6,13),ice)
		for j in range(1,int(run/4)):
			box(Vector3(mid.x+(j*4-run/2),j*4*rise/run/2,0),Vector3(0.22,j*4*rise/run,11),steel)
	if mode==16:
		rig=node()
		var tyre:Node3D=preload("res://assets/props/old_tyre.glb").instantiate()
		rig.add_child(tyre)
		tyre.scale=Vector3(17.76,17.76,32.76)
		drum(Vector3.ZERO,3.04,4.48,steel,rig,PI/2)
		for side in [-1,1]:
			drum(Vector3(0,0,side*2.23),3.13,0.16,bright,rig,PI/2)
			drum(Vector3(0,0,side*2.33),2.89,0.07,steel,rig,PI/2)
			drum(Vector3(0,0,side*2.39),1.41,0.18,orange,rig,PI/2)
			drum(Vector3(0,0,side*2.5),0.72,0.31,steel,rig,PI/2)
			for j in 12:
				var along:=Vector3(cos(j*PI/6),sin(j*PI/6),0)
				drum(along*2.17+Vector3(0,0,side*2.38),0.37,0.045,rubber,rig,PI/2)
				drum(along*1.103+Vector3(0,0,side*2.51),0.111,0.119,bright,rig,PI/2)
	flush()
	actor=Auto.new()
	add_child(actor)
	actor.build(s.vehicle)
	Auto.FeCase.warm(actor.fe,s.fe_names())
	# Capture local walls, railings and lights once. Exclude the moving car
	# from its own reflection, keeping its camera visibility on layer 2.
	if mode in [1,2,3,6,9]:
		for mesh in actor.find_children("*","GeometryInstance3D",true,false):
			(mesh as GeometryInstance3D).layers=2
		# Broad open-sky bounce for the shaded side of the vehicle.
		var bounce:=DirectionalLight3D.new()
		bounce.light_cull_mask=2
		bounce.light_color=Color("dbebff")
		bounce.rotation_degrees=Vector3(-34,39,0)
		bounce.light_energy=0.64
		bounce.light_specular=0.36
		add_child(bounce)
		var probe:=ReflectionProbe.new()
		probe.update_mode=ReflectionProbe.UPDATE_ONCE
		probe.cull_mask=1
		probe.size=Vector3(24,8,15)
		probe.position=Vector3(D.WALL_X-10.0 if mode==1 else 0.0,1.25,0)
		probe.origin_offset=Vector3(6.7 if mode==1 else 0.0,0,0)
		probe.box_projection=true
		probe.max_distance=70
		probe.intensity=1.12
		add_child(probe)
	if mode==1:actor.wall_face=D.WALL_X-0.5
	if mode==1 and comparison_vehicle>=0:
		comparison=Auto.new()
		add_child(comparison)
		comparison.build(comparison_vehicle,0)
		comparison.wall_face=D.WALL_X-0.5
		for i in 11:
			box(Vector3(3.0*i,0.022,COMPARE_LANE.z*0.5),Vector3(1.46,0.008,0.055),white)
	blast=node(Vector3(-s.length_m*0.5,0.4,0),actor)
	if mode==13:
		for z in [-0.56,0.56]:
			var cone:=CylinderMesh.new()
			cone.top_radius=0.19
			cone.bottom_radius=0.0
			cone.height=2.6
			var flame:=piece(cone,Vector3(-1.3,0,z),mat("ff993e",0.0,0.5,3.0),blast)
			flame.rotation.z=-PI/2
	var shade:=StandardMaterial3D.new()
	shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var grad:=GradientTexture2D.new()
	grad.fill=GradientTexture2D.FILL_RADIAL
	grad.fill_from=Vector2(0.5,0.5)
	grad.fill_to=Vector2(1.0,0.5)
	grad.gradient=Gradient.new()
	grad.gradient.colors=PackedColorArray([Color(0.01,0.015,0.02,0.57),Color(0,0,0,0)])
	shade.albedo_texture=grad
	var plane:=PlaneMesh.new()
	plane.size=Vector2(s.length_m*1.6,3.9)
	shadow=piece(plane,Vector3.ZERO,shade)
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func show_sample(s:Dictionary, preview:=false) -> void:
	var mode:=sim.mode
	var t:float=s.t
	var p:Vector3=s.p
	var lift:=0.16 if mode==2 else (0.16 if mode==7 else 0.0)
	if mode==1 and sim.pole==4:
		bellows.scale.x=1.0-s.pad_x/0.6
		actor.wall_face=D.WALL_X-0.5+s.pad_x
	elif sim.padded:
		panels[0].position.x=D.WALL_X-0.445+s.pad_x
		bellows.scale.x=1.0-s.pad_x/0.99
		actor.wall_face=D.WALL_X-0.5+s.pad_x
	actor.pose(s,Vector3.UP*lift)
	if comparison!=null and s.has("comparison"):
		comparison.pose(s.comparison,COMPARE_LANE)
	if mode==7:actor.rotation.y=PI
	var model:=actor as Auto
	var grounded_hubs:=mode==1 and model.wheels.size()==4
	track.set_shader_parameter("hub_shadows",grounded_hubs)
	if grounded_hubs:
		var patches:=PackedVector3Array()
		for item in model.wheels:
			var hub:Node3D=item[0]
			patches.append(hub.global_position-Vector3.UP*float(item[1].y)*hub.scale.y)
		track.set_shader_parameter("hub_points",patches)
		track.set_shader_parameter("circuit_state",Auto.lamp_state(s))
	track.set_shader_parameter("car_yaw",s.a.y)
	track.set_shader_parameter("axle_spacing",sim.wheelbase)
	var shift:=Vector3(-0.5*s.d.x,0,0).rotated(Vector3.UP,s.a.y)
	track.set_shader_parameter("car_center",p+Vector3.UP*lift+shift)
	track.set_shader_parameter("nose_crush",s.d.x)
	track.set_shader_parameter("stop_lights",s.braking)
	track.set_shader_parameter("car_length",sim.length_m-s.d.x)
	shadow.position=Vector3(p.x,s.ground+0.037+lift,p.z)+shift
	shadow.scale.x=maxf(0.35,1.0-s.d.x/sim.length_m)
	shadow.visible=absf(p.y-s.ground)<0.2
	shadow.rotation.y=s.a.y
	blast.visible=mode==13 and p.x<30.0 and not preview
	blast.scale.x=1.1+0.25*sin(t*74.1)
	for i in panels.size(): panels[i].visible=i>=s.broken
	if mode==1:
		barrier.set_shader_parameter("dent",clampf(s.d.x,0.0,1.0))
		barrier.set_shader_parameter("locus",float(sim.events.back()[1].z) if s.hits>0 and not sim.events.is_empty() else 0.0)
	for hub in rollers:hub.rotation.z=-s.machine/0.18
	for i in slabs.size():
		var a:=maxf(0.0,t-1.1-i*0.21)
		slabs[i].position.y=-0.33-maxf(0.0,4.905*a*a)
		slabs[i].rotation.z=-a*0.52
	for i in stripes.size():
		stripes[i].position=Vector3(fposmod(i*0.44-s.machine,7.92)-3.96,0.175,0)
	for i in hammers.size(): hammers[i].rotation.x=-1.02*sin(2.45*t+i*1.92)
	for i in rotor.size(): rotor[i].rotation.y=(1 if i==0 else -1)*minf(4.0,t)*3.4
	if mode==3: rig.position.y=s.machine
	if mode==7:
		rig.position.x=s.mover
		speed_needle.rotation.x=lerpf(-2.3,2.3,clampf(s.mover_v*3.6/500.0,0,1))
		var reading:="%03d" % roundi(s.mover_v*3.6)
		if speed_readout.text!=reading:speed_readout.text=reading
		var packed_end:=p.x+sim.length_m*0.5
		for i in train.size():
			var slot:=i+1
			var size_x:=sim.rail_length(slot)
			var parked_x:=slot*D.TRAIN_SPACING
			var hit:bool=s.broken>slot
			var depth:float=s.rail_depth[slot] if hit else 0.0
			var x:float=packed_end+size_x*0.5-depth if hit else parked_x
			var pose:=s.duplicate()
			pose.d=Vector3(depth,0,0)
			pose.p=Vector3(x,0.16,0)
			pose.a=Vector3(0,PI,0)
			pose.w=maxf(0.0,x-parked_x)/D.RADII[sim.rail_car(slot)]
			train[i].pose(pose,Vector3.ZERO,true)
			packed_end=x+size_x*0.5
	if mode==16:
		rig.position=Vector3(s.mover-3.4,5.33,0)
		rig.rotation.z=-s.mover/5.33
	if mode in [10,18]:
		storm.set_shader_parameter("clock",t)
		foam.set_shader_parameter("phase",t)
	if mode==10:
		surge.set_shader_parameter("clock",t)
		rig.position.x=s.mover
		for i in dust.size():
			dust[i].position=Vector3(sin(i*3.2+t*2.0)*1.3,10.65+1.39*cos(i*1.84+t*2.7),i*0.73-28)
	if mode==18:
		rig.position.x=44
		rig.rotation.y=1.7*t
		for i in dust.size():
			var h:=fposmod(i*3.5+7*t,51.0)
			var r:=3+h*0.22+sin(3*i+t)*1.4
			dust[i].position=Vector3(r*cos(i*2.4+t),h,r*sin(i*2.4+t))
	var impact_age:=fx.update_at(s)
	part_fx.update_at(s)
	var look:=p+Vector3(0,sim.roof*0.48+lift,0)
	var view:=Vector3(-5.9,2.2,5.8)
	var wide:=1.0
	if camera_mode==0:
		if preview:
			view=Vector3(5.4,1.8,6.2)
			if mode in [0,1,5,6,9,12,13,14,15,17,18]:
				view=Vector3(-5.9,2.25,4.9)
				look.x+=1.1
		else:
			view=Vector3(-6.3,2.1,5.0).lerp(Vector3(-2.15,1.36,7.2),smoothstep(0.0,1.3,s.real_t))
			if mode in [0,1]:
				view=Vector3(-5.45,2.1,4.9).lerp(Vector3(-1.3,1.38,7.0),smoothstep(0.08,0.86,s.real_t))
			if mode in [10,16,18]: view=Vector3(7.4,1.8,4.7)
			if mode==16:
				look+=Vector3(-1.4,1.72,0)
				view=Vector3(8.4,0.67,11.4)
			if mode==10:
				view=Vector3(9,2.6,5.5)
				look.x-=1.2
			if mode==2: view=Vector3(5.2,1.33,6.3).rotated(Vector3.UP,-0.08*t)
			if mode==4:
				# Track the falling car and settle into a low three-quarter view.
				var approach:=1.0-smoothstep(0.0,26.0,p.y)
				var damage:float=s.floor_d+s.d.y
				look.y=p.y+(sim.roof-damage)*0.48-minf(1.2,p.y*0.10)
				view=Vector3(5.2,2.6,6.8).lerp(Vector3(2.8,0.98,6.28),approach)
				wide=lerpf(1.0,0.84,approach)
			if mode==7:
				var slide:=smoothstep(0.12,1.65,s.real_t)
				look=Vector3(s.mover-1.4+1.78*slide,1.93-0.23*slide,0)
				view=Vector3(8.6,0.28,6.1).lerp(Vector3(5.25,1.33,9.67),slide)
			if mode in [12,13,17] and p.y>0.1:
				wide=1.48
				view=Vector3(-1.0,2.3,8.2)
			if mode==8: view=Vector3(4.0,1.6,7.4)
			if mode==6: view=Vector3(-3.6,6.9,6.5)
			if mode==3:
				look.y=sim.roof*0.45
				var slide:=smoothstep(0.0,4.68,s.real_t)
				view=Vector3(2.34-3.25*slide,0.44-0.54*slide,7.62-0.78*slide)
				look.y=lerpf(0.99,0.53,slide)
			if mode==5:
				look.x-=3.0
				view=Vector3(8.4,5.6,10.3)
			if mode==12:
				# Look inward, parallel to the track width. An overhead
				# camera at the apex would see the underside of the road.
				look=p+Vector3.UP.rotated(Vector3.BACK,s.a.z)*sim.roof*0.55
				view=Vector3(0,0.0,10.2)
				wide=1.0
			if mode==18:
				look.x=lerpf(44.0,p.x,0.7)
				view=Vector3(4,4,23)
			if mode==11:
				look.y=maxf(look.y,4.6)
				view=Vector3(2.8,0.0,14.8)
	elif camera_mode==1: view=Vector3(-7.5,2.0,0.38)
	elif camera_mode==2: view=Vector3(0.5,1.16,8.3)
	elif camera_mode==3: view=Vector3(-2.5,12.7,0.05)
	else: view=Vector3(5.4,1.9,5.4).rotated(Vector3.UP,orbit)
	if mode==7 and preview and camera_mode==0:
		look=Vector3(s.mover-2.1,2.13,0)
		view=Vector3(8.1,0.65,7.3)
	if mode==7 and camera_mode==1:
		view=Vector3(9.2,0.72,-4.73)
		look=Vector3(s.mover,1.83,0)
	if mode in [0,1,2,3,4,6,9]:
		wide*=maxf(0.90,maxf(sim.length_m/4.85,sim.roof/2.25))
	if portrait: wide*=1.38
	if mode==1 and camera_mode==0 and not preview:
		var close:=smoothstep(0.62,1.12,s.real_t)
		wide*=lerpf(1.0,0.84 if portrait else 0.77,close)
		look.x-=s.d.x*0.43
		view=Vector3(-5.6,1.5,4.9).lerp(Vector3(-2.15,0.78,7.0),smoothstep(0.1,1.25,s.real_t))
	cam.fov=54.0 if portrait else 43.0
	if mode==1 and camera_mode==0 and not preview:
		var pull:=smoothstep(1.45,3.18,s.real_t)
		view+=Vector3(2.30,-0.32,0.67)*pull
		look.y+=0.054*pull
	if mode==10 and not preview and camera_mode==0:
		look.x-=2.2
		wide*=1.23
	if mode==18 and not preview and camera_mode==0:look.y+=2.5
	var shake:float=(0.017 if mode==3 else 0.049)*exp(-impact_age*7.1)
	cam.position=look+view*wide*zoom+Vector3(sin(82*t),cos(74*t),0)*shake
	if mode==7 and camera_mode==5:
		cam.fov=82.0 if portrait else 67.0
		cam.position=Vector3(s.mover-2.81,3.775,0.632)
		look=cam.position+Vector3(1.0,-0.211+sin(82*t)*shake*0.26,-0.12)
	if mode==1 and sim.pole>0 and camera_mode==0:
		look=Vector3(p.x+0.54,sim.roof*0.50,0)
		cam.position=look+Vector3(3.65,3.10,5.3 if sim.pole not in [2,4] else -5.3)*wide*zoom
	if comparison!=null and s.has("comparison"):
		var other:Vector3=s.comparison.p
		look=0.5*(p+other+COMPARE_LANE)+Vector3(0,0.68,0)
		var spread:=maxf(0.0,absf(p.x-other.x)-2.0)
		# Default camera looks diagonally down both lanes; the wide shot also
		# stays on both cars when their chosen speeds are different.
		var pair_views:=[Vector3(-8.4,6.3,5.1),Vector3(-10.2,4.4,0.15),Vector3(-3.4,5.0,10.2),Vector3(-1.6,14.4,0.02),Vector3(-8.4,5.7,4.3).rotated(Vector3.UP,orbit)]
		var pair_view:Vector3=pair_views[clampi(camera_mode,0,4)]
		cam.fov=57.0 if portrait else 47.0
		cam.position=look+pair_view*(zoom*(1.23 if portrait else 1.0)+spread*0.072)
	cam.look_at(look)
