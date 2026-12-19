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
	var lamp:=ShaderMaterial.new()
	lamp.shader=preload("res://lab/reflector.gdshader")
	var gravel:Material=yard.surface("ph_asphalt","b6a79b",1.24,0.93)
	yard.box(Vector3(385,-0.014,0),Vector3(950,0.058,3.18),gravel)
	# Irregular ballast shoulders. Keep the tops below the rails and wheels.
	var rng:=RandomNumberGenerator.new()
	rng.seed=7341
	var chip:=PrismMesh.new()
	chip.size=Vector3.ONE
	var stones:=MultiMesh.new()
	stones.transform_format=MultiMesh.TRANSFORM_3D
	stones.mesh=chip
	stones.instance_count=6200
	for k in stones.instance_count:
		var z:=rng.randf_range(1.19,1.73)*(-1 if k%2 else 1)
		var size:=rng.randf_range(0.036,0.104)
		var rot:=Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-0.7,0.7))
		stones.set_instance_transform(k,Transform3D(rot*Basis.from_scale(Vector3(size,0.054,size*0.84)),Vector3(rng.randf_range(-18,46),0.014,z)))
	var shoulder:=MultiMeshInstance3D.new()
	shoulder.multimesh=stones
	shoulder.material_override=gravel
	yard.add_child(shoulder)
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
	shell(yard,[[-16.55,2.68,0.16,0.16,0.09],[-16.5,2.68,1.23,1.17,0.19],[-4.6,2.68,1.23,1.17,0.19],[-4.3,2.22,0.76,1.53,0.16],[-1.59,2.22,0.76,1.53,0.16],[-0.82,2.21,0.74,1.47,0.13],[-0.53,2.04,0.56,1.37,0.16],[-0.42,2.04,0.34,1.16,0.14],[-0.41,2.04,0.04,0.04,0.03]],paint)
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
		# Grab irons follow the sloping hood, with welded mounting feet.
		for z in [0.24,1.18]:
			pipe(Vector3(-0.79,2.57,s*z),Vector3(-0.456,2.57,s*z),0.028,iron)
			pipe(Vector3(-0.471,2.57,s*z),Vector3(-0.441,2.57,s*z),0.038,rim)
		pipe(Vector3(-0.456,2.57,s*0.24),Vector3(-0.456,2.57,s*1.18),0.022,cream)
		pipe(Vector3(-0.909,2.35,s*1.54),Vector3(-0.53,2.35,s*1.35),0.022,rim)
		pipe(Vector3(-0.53,2.35,s*1.35),Vector3(-0.51,1.97,s*1.35),0.022,rim)
		pipe(Vector3(-0.51,1.97,s*1.35),Vector3(-0.73,1.97,s*1.35),0.022,rim)
		for k in 8:
			var bolt_z:float=s*(0.34+0.151*k)
			for h in [1.105,1.49]:
				pipe(Vector3(-0.33,h,bolt_z),Vector3(-0.292,h,bolt_z),0.024,iron)
		for h in [2.04,2.24]:
			pipe(Vector3(-0.35,h,s*0.461),Vector3(-0.326,h,s*0.461),0.014,rim)
		for k in 4:
			var a:float=s*(0.85+k*0.106)
			block(-0.293,1.475,a,0.022,0.055,0.094,cream)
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
		# Single thin windshield, with real openings into the cab.
		block(-1.13,3.55,s*0.695,0.015,1.37,1.315,glass,0.48)
		block(-1.13,3.55,s*1.412,0.19,1.53,0.192,paint,0.48)
		block(-1.13,3.55,s*0.027,0.13,1.48,0.056,dark,0.48)
		block(-0.82,2.98,s*0.71,0.17,0.085,1.43,iron,0.48)
		block(-1.425,4.135,s*0.71,0.16,0.129,1.43,iron,0.48)
		pipe(Vector3(-0.71,2.99,s*0.21),Vector3(-0.995,3.53,s*0.87),0.016,iron)
		pipe(Vector3(-0.79,3.12,s*0.93),Vector3(-1.19,3.89,s*0.81),0.021,dark)
		block(-4.12,3.59,s*1.477,0.63,1.37,0.105,paint)
		block(-2.74,3.56,s*1.491,2.1,1.15,0.013,glass)
		block(-3.16,3.56,s*1.49,0.047,1.24,0.115,rim)
		block(-1.61,3.55,s*1.45,0.21,1.34,0.119,paint)
		for y in [3.0,4.13]:block(-2.75,y,s*1.495,2.43,0.095,0.108,iron)
		# Solid quarter panel closes the wedge under the tilted pillar.
		var cheek:=SurfaceTool.new()
		cheek.begin(Mesh.PRIMITIVE_TRIANGLES)
		var corners:=[Vector3(-1.65,2.93,s*1.472),Vector3(-1.65,4.18,s*1.472),Vector3(-1.41,4.18,s*1.472),Vector3(-0.76,2.93,s*1.472)]
		for index in [0,1,2,0,2,3,0,2,1,0,3,2]:cheek.add_vertex(corners[index])
		cheek.generate_normals()
		yard.piece(cheek.commit(),Vector3.ZERO,paint,root)
		# Instrument panel and adjustable seats
		block(-3.22,3.43,s*0.71,0.143,0.91,0.56,dark,-0.12)
		block(-3.27,3.94,s*0.71,0.152,0.22,0.414,iron)
		block(-2.99,3.1,s*0.71,0.52,0.125,0.56,iron)
		block(-1.58,3.02,s*0.715,0.88,0.26,1.35,iron)
		block(-1.74,3.19,s*0.715,0.166,0.27,1.26,dark,-0.27)
		for n in 5:
			var pivot:=Vector3(-1.842,3.196,s*(0.253+n*0.225))
			pipe(pivot,pivot+Vector3.LEFT*0.027,0.099,rim)
			pipe(pivot+Vector3.LEFT*0.028,pivot+Vector3.LEFT*0.037,0.087,dark)
			for k in 13:
				var angle:float=2.25+k*0.403
				block(-1.884,3.196+0.071*cos(angle),pivot.z+0.071*sin(angle),0.009,0.009,0.006,cream)
			var dial:=pivot+Vector3.LEFT*0.049
			if s==1 and n==1:
				yard.speed_needle=yard.node(dial,root)
				yard.box(Vector3(0,0.031,0),Vector3(0.006,0.065,0.005),yard.mat("ff743b",0.2,0.27,0.34),yard.speed_needle)
				for j in 6:
					var angle:=lerpf(-2.3,2.3,j/5.0)
					var label:=Label3D.new()
					label.text=str(j*100)
					label.font_size=36
					label.pixel_size=0.00026
					label.outline_size=0
					label.rotation.y=-PI/2
					root.add_child(label)
					label.position=dial+Vector3(0.005,0.055*cos(angle),0.055*sin(angle))
			else:
				pipe(dial,dial+Vector3(0,0.061*cos(n*1.41),0.061*sin(n*1.41)),0.004,vermilion)
		for n in 12:
			block(-1.989,3.157,s*(0.23+0.087*n),0.042,0.025,0.046,vermilion if n%4==0 else dark)
		pipe(Vector3(-2,3.09,s*1.265),Vector3(-2.13,3.28,s*1.265),0.019,rim)
		pipe(Vector3(-2.13,3.28,s*1.265),Vector3(-2.19,3.361,s*1.265),0.034,dark)
		block(-2.99,2.13,s*1.54,2.62,0.18,0.033,cream)
		yard.caption(Vector3(-2.77,2.62,s*1.55),"UZ   084",0.29,s,root)
		for z in [0.86,1.14]:
			pipe(Vector3(-0.62,1.78,s*z),Vector3(-0.32,1.78,s*z),0.139,dark)
			pipe(Vector3(-0.338,1.78,s*z),Vector3(-0.303,1.78,s*z),0.119,rim)
			pipe(Vector3(-0.312,1.78,s*z),Vector3(-0.299,1.78,s*z),0.106,iron)
			pipe(Vector3(-0.31,1.78,s*z),Vector3(-0.296,1.78,s*z),0.094,lamp)
		pipe(Vector3(-0.43,1.22,s*0.98),Vector3(-0.08,1.22,s*0.98),0.2,iron)
		pipe(Vector3(-0.105,1.22,s*0.98),Vector3(-0.061,1.22,s*0.98),0.245,dark)
		pipe(Vector3(-0.067,1.22,s*0.98),Vector3(-0.059,1.22,s*0.98),0.182,iron)
		for x in [-3.91,-1.58]:
			for h in [1.56,2.91]:
				pipe(Vector3(x,h,s*1.50),Vector3(x,h,s*1.62),0.023,rim)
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
	block(-4.38,3.55,0,0.17,1.38,2.94,iron)
	block(-4.27,3.52,0,0.069,1.34,0.75,dark)
	block(-4.219,3.65,0,0.043,0.6,0.576,paint)
	block(-1.78,3.19,0,0.18,0.23,0.28,iron)
	yard.speed_readout=Label3D.new()
	var display:Label3D=yard.speed_readout
	display.font_size=84
	display.pixel_size=0.00132
	display.modulate=Color("8ef4b2")
	display.outline_size=0
	display.shaded=false
	display.text="000"
	display.rotation.y=-PI/2
	root.add_child(display)
	display.position=Vector3(-1.881,3.209,0)
	var units:=Label3D.new()
	units.text="km/h"
	units.font_size=48
	units.pixel_size=0.00055
	units.modulate=Color("9cc8bc")
	units.outline_size=0
	units.rotation.y=-PI/2
	root.add_child(units)
	units.position=Vector3(-1.881,3.14,0)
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
