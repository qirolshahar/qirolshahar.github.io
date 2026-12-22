extends RefCounted
## All geometry is static and seeded. Near vegetation uses mesh LODs, distant
## trees share the city's baked crossed-card meshes. No per-frame rebuild.
var rng:=RandomNumberGenerator.new()
var batches: Dictionary={}
static var ridge_meshes:Dictionary={}
var lane:=0.0               # half the width of a road that brings its own fence and shoulders (live_yard.gd)

const CELL:=64.0
## One group per stretch of road, so that what is far away is drawn from its coarser versions and what is out of
## sight not at all.
func emit(parent:Node3D,mesh:Mesh,material:Material,xforms:Array,cast:=false,reach:=0.0) -> void:
	var cells:={}
	for xform in xforms:
		var cell:=floori(xform.origin.x/CELL)
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(xform)
	for cell in cells:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=mesh
		mm.instance_count=cells[cell].size()
		for i in mm.instance_count:mm.set_instance_transform(i,cells[cell][i])
		var obj:=MultiMeshInstance3D.new()
		obj.multimesh=mm
		obj.material_override=material
		if not cast:obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if reach>0.0:
			obj.visibility_range_end=reach
			obj.visibility_range_end_margin=10.0
		parent.add_child(obj)

func mountain(parent:Node3D,side:int,noise:FastNoiseLite,rock:Material) -> void:
	if not ridge_meshes.has(side):
		ridge_meshes[side]=make_ridge(side,noise)
	var geom:=MeshInstance3D.new()
	geom.mesh=ridge_meshes[side]
	geom.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geom.material_override=rock
	parent.add_child(geom)

func make_ridge(side:int,noise:FastNoiseLite) -> ArrayMesh:
	# Ridged noise and metre-scale irregularities share the same normals.
	var pts:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var normals:=PackedVector3Array()
	const N=561
	const ROWS=102
	for j in ROWS:
		for i in N:
			var x:=float(i*6.5-1010)
			var z:=float(side*(110+j*8))
			var range_q:=smoothstep(0.0,32.0,j)
			var far_q:=smoothstep(27.0,90.0,j)
			var ridge:=1.0-absf(noise.get_noise_2d(x,z))
			var fault:=noise.get_noise_2d(x*3.65,z*2.8)
			var y:float=-13+range_q*(19.0+ridge*ridge*101.0+27.0*sin(0.006*x+side*4.0))
			y+=far_q*(58.0+ridge*ridge*146.0)
			y+=range_q*(fault*21.0+noise.get_noise_2d(x*11,z*9)*6.0)
			pts.append(Vector3(x,y,z))
			if i>0 and j>0:
				var k:=j*N+i
				if side==1:indices.append_array(PackedInt32Array([k-N-1,k-N,k,k-N-1,k,k-1]))
				else:indices.append_array(PackedInt32Array([k-N-1,k,k-N,k-N-1,k-1,k]))
	for j in ROWS:
		for i in N:
			var k:=j*N+i
			var dx:=pts[k+mini(1,N-i-1)]-pts[k-mini(i,1)]
			var dz:=pts[k+mini(1,ROWS-j-1)*N]-pts[k-mini(j,1)*N]
			normals.append((dz.cross(dx)*side).normalized())
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func trees(yard:Node3D,h:float) -> void:
	for species in ["linden","poplar"]:
		var placements: Array=[]
		var near: Array=[]
		for side in [-1,1]:
			for i in range(-15,184):
				var x:=i*9.0+rng.randf_range(-3.5,3.5)
				var z:float=side*rng.randf_range(62,100)
				var k:=rng.randf_range(0.7,1.8)
				var rot:=Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*k)
				placements.append(Transform3D(rot,Vector3(x,h-0.5,z)))
			for j in range(-1,32):
				var x:=j*48.0+rng.randf_range(-3,5)
				var z:float=side*rng.randf_range(17.0,24.0)
				var rot:=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(0.68,1.19))
				if j>=-1 and j<=3:near.append(Transform3D(rot,Vector3(x,h-0.59,z)))
				else:placements.append(Transform3D(rot,Vector3(x,h-0.59,z)))
		var base:="res://props_lite/tree_"+str(species)+"_"
		var distant:=load(base+"imp.res") as Mesh
		var card:=distant.surface_get_material(0).duplicate() as ShaderMaterial
		card.set_shader_parameter("brightness",0.56)
		emit(yard,distant,card,placements)
		for part in ["bark","leaf"]:
			var mat:=StandardMaterial3D.new()
			mat.albedo_texture=load("res://assets/trees/"+str(species)+"_"+str(part)+(".webp" if part=="leaf" else ".jpg"))
			if part=="leaf":
				mat.albedo_color=Color("7b874f")
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold=0.53
				mat.cull_mode=BaseMaterial3D.CULL_DISABLED
				mat.backlight_enabled=true
				mat.backlight=Color("292c13")
			emit(yard,load(base+str(part)+".res"),mat,near,true)

func tube(p:Vector3,r:float,h:float,m:Material,axis:=0.0) -> void:
	if not batches.has(m):batches[m]=[]
	var b:=Basis(Vector3.BACK,axis)*Basis.from_scale(Vector3(r,h,r))
	batches[m].append(Transform3D(b,p))

func build(yard:Node3D,h:float) -> void:
	rng.seed=9071
	var noise:=FastNoiseLite.new()
	noise.seed=4369
	noise.frequency=0.0034
	noise.fractal_octaves=6
	noise.fractal_gain=0.46
	var rock:=ShaderMaterial.new()
	rock.shader=preload("res://lab/ridge.gdshader")
	rock.set_shader_parameter("scree",load("res://assets/tex/ph_asphalt_c.jpg"))
	rock.set_shader_parameter("scrub",load("res://assets/tex/grass_c.jpg"))
	rock.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	for side in [-1,1]:mountain(yard,side,noise,rock)
	trees(yard,h)
	if lane<=0.0:service_bays(yard,h)
	var steel:Material=yard.industrial("35444a",0.58,0.41)
	var alloy:Material=yard.industrial("969fa0",0.55,0.38)
	var orange:Material=yard.industrial("b75420",0.33,0.51)
	var ivory:Material=yard.industrial("888d8b",0.29,0.53)
	var red:Material=yard.industrial("923c2b",0.16,0.58)
	var led:Material=yard.mat("ff4821",0.08,0.42,2.2)
	var warm:Material=yard.mat("ffca7c",0.0,0.44,1.4)
	for side in [-1,1]:
		# Utility pipe rack and discrete service bays break up the skyline.
		for i in range(-2,19):
			var x:=i*86.0+22
			var z:float=side*27.0
			for j in 2:
				tube(Vector3(x,h+4.35+j*0.56,z),0.21,86,alloy if j==0 else orange,PI/2)
			for j in 9:
				yard.box(Vector3(x-43+j*9.56,h+2.65,z),Vector3(0.22,5.3,0.35),steel)
				yard.box(Vector3(x-43+j*9.56,h+3.98,z),Vector3(0.62,0.17,1.15),alloy)
			if i%3==0:
				for j in 3:
					var p:=Vector3(x+7.0*j,h,side*35.0)
					var height:=rng.randf_range(13,20)
					tube(p+Vector3.UP*height/2,2.94,height,ivory)
					for level in [0.45,height*0.65,height*0.85,height-0.17]:
						tube(p+Vector3.UP*level,3.02,0.22,steel)
					for k in 6:
						tube(p+Vector3.UP*(height*(k+1)/7.0),2.963,0.052,alloy)
					for k in 12:
						var radial:=Vector3(2.59*cos(k*PI/6),0,2.59*sin(k*PI/6))
						tube(p+radial+Vector3.UP*(height+0.55),0.039,1.1,steel)
						var pos:=p+radial+Vector3.UP*(height+1.03)
						yard.beam(pos,Vector3(0.075,0.065,1.396),steel,-k*PI/6)
					tube(p+Vector3.UP*(height-2.8),2.99,1.15,orange)
					tube(p+Vector3.UP*(height+0.85),0.29,1.7,alloy)
					yard.box(p+Vector3(0,height/2,-side*3.0),Vector3(0.60,height,0.14),steel)
					for k in 12:
						yard.box(p+Vector3(0,0.47+k*0.37,-side*3.17),Vector3(0.55,0.055,0.18),alloy)
				var stack:=Vector3(x+20,h,side*48)
				tube(stack+Vector3.UP*13,1.28,26,alloy)
				for k in 6:tube(stack+Vector3.UP*(26.8+k*1.6),1.20,1.6,red if k%2 else ivory)
				tube(stack+Vector3.UP*35.8,0.23,0.36,led)
			if i<5:
				for row in 2:
					var c:=Vector3(x-14+row*4.1,h+1.36,side*(18+row*3.2))
					yard.box(c,Vector3(11.9,2.68,2.5),red if row else steel)
					for n in 38:
						yard.box(c+Vector3(n*0.307-5.73,0,-side*1.26),Vector3(0.087,2.58,0.08),red if row else steel)
		for i in (range(-9,103) if lane<=0.0 else []):
			var x:float=i*6.0
			var z:float=side*10.4
			yard.box(Vector3(x,h+1.35,z),Vector3(0.083,2.7,0.083),steel)
			for y in [0.39,1.77,2.62]:
				yard.box(Vector3(x+3,h+y,z),Vector3(6,0.042,0.042),alloy)
			if i%3==0: yard.box(Vector3(x,h+2.78,z),Vector3(0.12,0.12,0.12),warm)
		# A yellow overhead travelling crane on a separate service track.
		for i in range(-1,6):
			var start:=Vector3(37+i*98,h,side*22)
			for j in [-1,1]:
				yard.box(start+Vector3(j*13,6.4,0),Vector3(0.52,13,0.72),orange)
				yard.box(start+Vector3(j*11.4,11.1,0),Vector3(0.26,4.8,0.38),orange,null,-0.8*j)
			for y in [12.8,14.6]:yard.box(start+Vector3.UP*y,Vector3(33,0.29,0.88),orange)
			for j in 20:yard.box(start+Vector3(-15.2+j*1.6,13.7,0),Vector3(0.13,2.33,0.40),orange,null,0.72 if j%2 else -0.72)
			yard.box(start+Vector3(4,12.0,0),Vector3(2.8,1.4,2.1),steel)
			tube(start+Vector3(4,9.5,0),0.038,4,steel)
			yard.box(start+Vector3(4,7.4,0),Vector3(0.6,0.65,0.6),orange)
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=1.0
	cylinder.bottom_radius=1.0
	cylinder.height=1.0
	cylinder.radial_segments=18
	cylinder.rings=0     # straight sides: more rows would only cost triangles
	for mat in batches:emit(yard,cylinder,mat,batches[mat],true)

# Place imported textured props in the service lane, outside the swept lane.
# Each model keeps its own mesh surfaces and imported maps.
func service_bays(yard:Node3D,h:float) -> void:
	var bays:Dictionary={}
	for i in range(-1,9):
		var origin:=Vector3(4.8+24*i,h-0.02,-8.65-(i%3)*0.48)
		for j in 3:
			add_prop(bays,"concrete_road_barrier",origin+Vector3(j*1.57,0,0),0.0)
		add_prop(bays,"utility_box_01",origin+Vector3(3.8,0,-1.15),0.18)
		add_prop(bays,"fire_hydrant",origin+Vector3(-1.64,0,0),0.69)
		for j in 2:
			add_prop(bays,"barrel_03",origin+Vector3(5.8+0.73*j,0,0.1-j*0.32),2.24*j+i)
			add_prop(bays,"wooden_crate_01",origin+Vector3(-4.2,j*0.35,0),j*0.15)
		for j in 4:add_prop(bays,"old_tyre",origin+Vector3(-3.15,j*0.166+0.083,0.12),0.08*i+j*0.26,PI/2)
	for key in bays:
		var source:=load("res://assets/props/"+str(key)+".glb") as PackedScene
		if not source:continue
		var model:=source.instantiate() as Node3D
		for obj in Car._meshes(model):
			var local_xf:=Car._rel_xform(obj,model)
			var placements:Array=[]
			for transform in bays[key]:placements.append(transform*local_xf)
			emit(yard,obj.mesh,null,placements,true,108.0+CELL*0.5)
		model.free()

func add_prop(bays:Dictionary,key:String,p:Vector3,yaw:float,roll:=0.0) -> void:
	if not bays.has(key):bays[key]=[]
	bays[key].append(Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,roll),p))
