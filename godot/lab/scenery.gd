extends RefCounted
## All geometry is static and seeded. Near vegetation uses mesh LODs, distant
## trees share the city's baked crossed-card meshes. No per-frame rebuild.
var rng:=RandomNumberGenerator.new()
var batches: Dictionary={}

func emit(parent:Node3D,mesh:Mesh,material:Material,xforms:Array,cast:=false) -> void:
	if xforms.is_empty():return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=xforms.size()
	for i in xforms.size():mm.set_instance_transform(i,xforms[i])
	var obj:=MultiMeshInstance3D.new()
	obj.multimesh=mm
	obj.material_override=material
	if not cast:obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)

func mountain(parent:Node3D,side:int,noise:FastNoiseLite,rock:Material) -> void:
	# Shared vertices: no hard normals or discontinuous ridges at tile seams.
	var pts:=PackedVector3Array()
	var cols:=PackedColorArray()
	var indices:=PackedInt32Array()
	const N=361
	for j in 63:
		for i in N:
			var x:=float(i*10-1010)
			var z:=float(side*(87+j*13))
			var ridge:=noise.get_noise_2d(x,z)
			var high:=smoothstep(0.0,18.0,j)
			var y:float=-8+high*(75.0+ridge*109.0+32.0*sin(0.006*x+side*4.0))
			y+=smoothstep(22.0,54.0,j)*(112.0+noise.get_noise_2d(x*1.4,z*1.4)*115.0)
			var dx:=noise.get_noise_2d(x+7,z)-ridge
			var dz:=noise.get_noise_2d(x,z+8)-ridge
			var exposure:=clampf(0.53+3.7*dx+1.9*dz,0.0,1.0)
			var c:=Color("374954").lerp(Color("aa9275"),exposure)
			c=c.lerp(Color("d1d4d4"),smoothstep(148.0,243.0,y+18.0*dx))
			c=c.lerp(Color("8f9ea6"),clampf(0.26+j*0.011,0,0.93))
			cols.append(c)
			pts.append(Vector3(x,y,z))
			if i>0 and j>0:
				var k:=j*N+i
				indices.append_array(PackedInt32Array([k-1-N,k-1,k,k-1-N,k,k-N]))
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_COLOR]=cols
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var geom:=MeshInstance3D.new()
	geom.mesh=mesh
	geom.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geom.material_override=rock
	parent.add_child(geom)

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
		card.set_shader_parameter("brightness",0.29)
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
	var rock:=StandardMaterial3D.new()
	rock.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	rock.disable_fog=true
	rock.cull_mode=BaseMaterial3D.CULL_DISABLED
	rock.vertex_color_use_as_albedo=true
	for side in [-1,1]:mountain(yard,side,noise,rock)
	trees(yard,h)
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
		for i in range(-9,103):
			var x:=i*6.0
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
	for mat in batches:emit(yard,cylinder,mat,batches[mat],true)
