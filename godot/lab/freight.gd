extends RefCounted
# Local origin at coupler contact. X runs along the track, Y up.
var parts:={}
var root:Node3D
var cube:=BoxMesh.new()
var tube:=CylinderMesh.new()
var iron:Material
var rim:Material
var dark:Material
var paint:Material
var cream:Material
var glass:Material

func place(mesh:Mesh,p:Vector3,scale:Vector3,mat:Material,b:=Basis.IDENTITY):
	if not parts.has(mat):parts[mat]={}
	if not parts[mat].has(mesh):parts[mat][mesh]=[]
	parts[mat][mesh].append(Transform3D(b*Basis.from_scale(scale),p))

func block(x,y,z,w,h,d,m,tilt:=0.0):
	place(cube,Vector3(x,y,z),Vector3(w,h,d),m,Basis(Vector3.BACK,tilt))

func pipe(a:Vector3,b:Vector3,r:float,m:Material):
	place(tube,(a+b)*0.5,Vector3(r,a.distance_to(b),r),m,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

# Loft rounded rectangular sections through the nose, cab and engine room.
func shell(yard,sections:Array,m:Material):
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev:=PackedVector3Array()
	for q in sections:
		var ring:=PackedVector3Array()
		for k in 4:
			for j in 6:
				var a:float=(k+j/5.0)*PI/2
				var v:=Vector2(cos(a),sin(a))
				ring.append(Vector3(q[0],q[1]+(q[2]-q[4])*(1 if k==0 or k==3 else -1)+q[4]*v.x,(q[3]-q[4])*(1 if k<2 else -1)+q[4]*v.y))
		if not prev.is_empty():
			for i in ring.size():
				var n:=(i+1)%ring.size()
				for p in [prev[i],ring[i],prev[n],prev[n],ring[i],ring[n]]:st.add_vertex(p)
		prev=ring
	st.generate_normals()
	st.index()
	yard.piece(st.commit(),Vector3.ZERO,m,root)

func bogie(x:float):
	block(x,0.94,0,3.6,0.32,2.04,iron)
	for dx in [-1.14,1.14]:
		var a:float=x+dx
		pipe(Vector3(a,0.64,-1.18),Vector3(a,0.64,1.18),0.135,dark)
		for s in [-1,1]:
			for spec in [[0.63,0.68,0.51,iron],[0.68,0.84,0.48,rim],[0.84,0.88,0.42,dark],[0.88,0.91,0.31,iron],[1.13,1.23,0.15,rim]]:
				pipe(Vector3(a,0.64,s*spec[0]),Vector3(a,0.64,s*spec[1]),spec[2],spec[3])
			block(a,0.65,s*1.05,0.44,0.4,0.22,iron)
	for s in [-1,1]:
		block(x,0.86,s*1.08,3.3,0.17,0.22,iron)
		block(x,0.46,s*1.08,1.65,0.11,0.19,iron)
		for j in 4:
			for n in 6:
				var c:=Vector3(x-0.42+j*0.28,0.53+n*0.052,s*1.09)
				pipe(c,c+Vector3.UP*0.037,0.117,dark if n%2 else iron)

func build(yard):
	root=yard.rig
	tube.radial_segments=24
	tube.top_radius=1
	tube.bottom_radius=1
	tube.height=1
	iron=yard.industrial("484642",0.62,0.55)
	rim=yard.mat("a8a59a",0.8,0.28)
	dark=yard.mat("191e20",0.28,0.64)
	paint=yard.industrial("155456",0.37,0.31)
	cream=yard.industrial("d6c7a1",0.2,0.4)
	var pane:=ShaderMaterial.new()
	pane.shader=preload("res://lab/rail_glass.gdshader")
	pane.set_shader_parameter("panorama",load("res://textures/env/city_refl.jpg"))
	pane.set_shader_parameter("grain",load("res://assets/tex/track_grain.png"))
	glass=pane
	var vermilion:Material=yard.industrial("b74821",0.33,0.47)
	var lamp:Material=yard.mat("fff1c7",0.1,0.15,3.0)
	for z in [-0.76,0.76]:
		for row in [[0.056,0.04,0.17,iron],[0.101,0.065,0.033,iron],[0.145,0.03,0.077,rim]]:
			yard.box(Vector3(385,row[0],z),Vector3(950,row[1],row[2]),row[3])
	for i in range(-125,1310):
		var x:=i*0.64
		yard.box(Vector3(x,0.017,0),Vector3(0.25,0.043,2.62),iron)
		for z in [-0.9,-0.62,0.62,0.9]:
			yard.box(Vector3(x,0.064,z),Vector3(0.102,0.053,0.095),dark)
	for j in 3:
		var x:float=-8.6-j*17.2
		block(x,1.28,0,16.3,0.32,2.98,dark)
		block(x,1.47,0,16.37,0.09,3.02,iron)
		block(x,0.99,0,17.2,0.29,0.35,iron)
		for s in [-1,1]:
			bogie(x+s*5.36)
			block(x,1.38,s*1.5,16.3,0.074,0.036,cream)
		if j==0:continue
		var tank:Material=cream if j==1 else vermilion
		pipe(Vector3(x-6.95,2.87,0),Vector3(x+6.95,2.87,0),1.37,tank)
		for s in [-1,1]:
			var cap:=SphereMesh.new()
			place(cap,Vector3(x+s*6.95,2.87,0),Vector3(1.33,2.74,2.74),tank)
			for f in [2.1,5.75]:
				var c:=Vector3(x+s*f,2.87,0)
				pipe(c,c+Vector3.RIGHT*0.1,1.392,iron)
			for d in [-0.28,0.28]:
				block(x+d,3.11,s*1.45,0.047,3.5,0.05,iron)
			for n in 11:block(x,1.7+n*0.31,s*1.45,0.62,0.032,0.05,iron)
		block(x,4.28,0,2.32,0.09,2.84,iron)
		pipe(Vector3(x,4.3,0),Vector3(x,4.61,0),0.45,dark)
	# Cab profile narrows towards the windscreen and overhanging brow.
	shell(yard,[[-16.55,2.68,0.16,0.16,0.09],[-16.5,2.68,1.23,1.17,0.19],[-4.6,2.68,1.23,1.17,0.19],[-4.3,2.91,1.44,1.53,0.24],[-1.65,2.91,1.44,1.53,0.24],[-0.92,2.44,0.96,1.49,0.21],[-0.53,2.04,0.56,1.37,0.16],[-0.42,2.04,0.34,1.16,0.14],[-0.41,2.04,0.04,0.04,0.03]],paint)
	shell(yard,[[-4.59,4.34,0.04,0.04,0.03],[-4.5,4.34,0.145,1.57,0.13],[-1.33,4.34,0.145,1.57,0.13],[-1.27,4.34,0.04,0.04,0.03]],iron)
	block(-0.46,1.31,0,0.28,0.49,3.06,vermilion)
	block(-0.19,0.98,0,0.38,0.43,0.53,iron)
	block(-0.62,0.66,0,0.16,0.73,2.91,dark,-0.26)
	block(-0.405,2.12,0,0.067,0.12,2.26,cream)
	block(-0.41,2.14,0,0.104,0.32,1.04,rim)
	block(-0.352,2.14,0,0.024,0.283,0.998,dark)
	var plate:=Label3D.new()
	plate.text="UZ – 084"
	plate.font_size=64
	plate.outline_size=0
	plate.pixel_size=0.00285
	plate.rotation.y=PI/2
	root.add_child(plate)
	plate.position=Vector3(-0.333,2.14,0)
	pipe(Vector3(-1.58,4.37,0),Vector3(-1.08,4.37,0),0.215,iron)
	pipe(Vector3(-1.09,4.37,0),Vector3(-1.054,4.37,0),0.165,rim)
	pipe(Vector3(-1.055,4.37,0),Vector3(-1.032,4.37,0),0.127,lamp)
	for n in 4:block(-0.38,1.64+n*0.064,0,0.087,0.03,0.88,iron)
	for s in [-1,1]:
		pipe(Vector3(-2.43,4.56,s*0.72),Vector3(-1.87,4.56,s*0.72),0.074,iron)
		pipe(Vector3(-1.89,4.56,s*0.72),Vector3(-1.76,4.56,s*0.72),0.11,dark)
		block(-1.72,3.56,s*1.78,0.19,0.48,0.12,iron)
		pipe(Vector3(-1.86,3.83,s*1.48),Vector3(-1.75,3.71,s*1.8),0.022,rim)
		for i in 10:
			var a:=i*PI/10
			var b:=(i+1)*PI/10
			pipe(Vector3(-0.22+0.10*sin(a),1.23-0.63*sin(a),s*(0.62+0.17*cos(a))),Vector3(-0.22+0.10*sin(b),1.23-0.63*sin(b),s*(0.62+0.17*cos(b))),0.039,dark)
		block(-0.27,1.25,s*0.62,0.12,0.13,0.44,rim)
		for k in 3:block(-0.72,2.45+k*0.11,s*0.72,0.12,0.041,0.78,iron)
	for s in [-1,1]:
		block(-1.05,3.46,s*0.66,0.48,1.38,1.32,dark,0.53)
		block(-0.878,3.56,s*0.67,0.137,1.14,1.16,glass,0.53)
		pipe(Vector3(-0.449,2.99,s*0.25),Vector3(-0.866,3.68,s*0.79),0.021,iron)
		pipe(Vector3(-0.63,3.28,s*0.88),Vector3(-1.079,4.04,s*0.72),0.028,dark)
		block(-0.865,3.57,s*0.045,0.205,1.255,0.048,rim,0.53)
		block(-2.7,3.54,s*1.54,1.93,1.12,0.046,dark)
		block(-2.7,3.54,s*1.57,1.81,0.986,0.027,glass)
		block(-3,3.54,s*1.59,0.053,1.04,0.032,rim)
		block(-2.99,2.13,s*1.54,2.62,0.18,0.033,cream)
		yard.caption(Vector3(-2.77,2.62,s*1.55),"UZ   084",0.29,s,root)
		for z in [0.86,1.14]:
			pipe(Vector3(-0.62,1.78,s*z),Vector3(-0.32,1.78,s*z),0.139,dark)
			pipe(Vector3(-0.33,1.78,s*z),Vector3(-0.309,1.78,s*z),0.093,lamp)
		pipe(Vector3(-0.43,1.22,s*0.98),Vector3(-0.08,1.22,s*0.98),0.2,iron)
		for x in [-3.91,-1.58]:
			block(x,2.24,s*1.615,0.046,1.38,0.042,rim)
		for k in 4:block(-2.62,0.46+k*0.255,s*1.52,0.89,0.058,0.25,iron)
		for n in 10:
			var x:float=-5.17-n*1.118
			block(x,2.54,s*1.18,1.06,1.83,0.062,paint)
			block(x,3.17,s*1.224,0.96,0.78,0.043,dark)
			for k in 10:block(x,2.81+k*0.076,s*1.25,0.94,0.033,0.075,iron)
			block(x,2.13,s*1.23,1.06,0.18,0.025,cream)
			block(x,2.01,s*1.46,0.035,1.09,0.035,rim)
		block(-10.46,2.56,s*1.46,11.55,0.038,0.038,rim)
		for j in 4:block(-0.44,0.49+j*0.122,s*0.78,0.03,0.063,1.19,iron)
	for x in [-6,-10,-14]:
		pipe(Vector3(x,3.88,0),Vector3(x,4.06,0),0.97,iron)
		for n in 17:block(x-0.8+n*0.1,4.07,0,0.046,0.02,1.06,dark)
	for m in parts:
		for mesh in parts[m]:
			var transforms:Array=parts[m][mesh]
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=mesh
			mm.instance_count=transforms.size()
			for i in transforms.size():mm.set_instance_transform(i,transforms[i])
			var obj:=MultiMeshInstance3D.new()
			obj.multimesh=mm
			obj.material_override=m
			root.add_child(obj)
