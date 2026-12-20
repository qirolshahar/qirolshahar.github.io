extends RefCounted
# Lab-only meshes. Work on copies so the city car keeps its imported GLB.
static var tyre_mesh:ArrayMesh
static var seats:ArrayMesh
static var glass:Shader

static func glazing(source:Shader)->Shader:
	if not glass:
		glass=Shader.new()
		glass.code="#define CABIN_GLASS\n"+source.code
	return glass

static func omit(mesh:Mesh,material_name:String)->ArrayMesh:
	var result:=ArrayMesh.new()
	for i in mesh.get_surface_count():
		var mat:=mesh.surface_get_material(i)
		if mat and mat.resource_name==material_name:continue
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(i))
		result.surface_set_material(result.get_surface_count()-1,mat)
	return result

static func rubber(radius:float)->ArrayMesh:
	if tyre_mesh:return tyre_mesh
	# Section coordinates in metres, from bead to tread centre.
	var half:=[Vector2(-0.080,0.186),Vector2(-0.086,0.196),Vector2(-0.089,0.205),
		Vector2(-0.096,0.226),Vector2(-0.0975,0.249),Vector2(-0.095,0.270),
		Vector2(-0.090,0.284),Vector2(-0.083,0.292),Vector2(-0.074,radius-0.002),
		Vector2(-0.055,radius-0.001),Vector2(-0.053,radius-0.007),Vector2(-0.047,radius-0.007),
		Vector2(-0.045,radius-0.001),Vector2(-0.021,radius),Vector2(-0.019,radius-0.007),
		Vector2(-0.013,radius-0.007),Vector2(-0.011,radius)]
	var profile:=half.duplicate()
	for i in range(half.size()-1,-1,-1):profile.append(Vector2(-half[i].x,half[i].y))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG:=80
	for step in SEG:
		var angle:=TAU*step/SEG
		var radial:=Vector3(cos(angle),sin(angle),0)
		for j in profile.size():
			var point:Vector2=profile[j]
			var tangent:Vector2=profile[mini(j+1,profile.size()-1)]-profile[maxi(j-1,0)]
			st.set_normal((radial*tangent.x-Vector3.BACK*tangent.y).normalized())
			st.add_vertex(radial*point.y+Vector3.BACK*point.x)
	for step in SEG:
		for j in profile.size()-1:
			var a:=step*profile.size()+j
			var b:=(step+1)%SEG*profile.size()+j
			for k in [a,a+1,b,b,a+1,b+1]:st.add_index(k)
	tyre_mesh=st.commit()
	return tyre_mesh

static func brakes(spinner:Node3D,side:float)->void:
	var rotor:=CylinderMesh.new()
	rotor.top_radius=0.132
	rotor.bottom_radius=0.132
	rotor.height=0.016
	rotor.radial_segments=48
	var metal:=StandardMaterial3D.new()
	metal.albedo_color=Color("807c76")
	metal.metallic=0.8
	metal.roughness=0.39
	rotor.material=metal
	var disc:=MeshInstance3D.new()
	disc.mesh=rotor
	disc.rotation.x=PI/2
	disc.position.z=side*0.044
	spinner.add_child(disc)
	var pad:=BoxMesh.new()
	pad.size=Vector3(0.049,0.129,0.056)
	var iron:=StandardMaterial3D.new()
	iron.albedo_color=Color("383633")
	iron.metallic=0.65
	iron.roughness=0.51
	pad.material=iron
	var caliper:=MeshInstance3D.new()
	caliper.mesh=pad
	caliper.position=Vector3(-0.119,0,side*0.051)
	spinner.get_parent().add_child(caliper)

static func upholstery()->ArrayMesh:
	if seats:return seats
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cushion:=SphereMesh.new()
	cushion.radial_segments=18
	cushion.rings=10
	cushion.height=1
	cushion.radius=0.5
	for x in [-0.97,-0.11]:
		for side in [-1,1]:
			var z:float=side*0.365
			for piece in [[Vector3(x,0.743,z),Vector3(0.21,0.72,0.48)],
				[Vector3(x-0.07,1.172,z),Vector3(0.16,0.21,0.29)],
				[Vector3(x+0.23,0.464,z),Vector3(0.58,0.15,0.49)]]:
				var basis:=Basis(Vector3.BACK,0.16)*Basis.from_scale(piece[1])
				st.append_from(cushion,0,Transform3D(basis,piece[0]))
			for offset in [-0.068,0.068]:
				st.append_from(cushion,0,Transform3D(Basis.from_scale(Vector3(0.017,0.22,0.017)),Vector3(x-0.063,1.066,z+offset)))
	seats=st.commit()
	var cloth:=StandardMaterial3D.new()
	cloth.resource_name="Seat_Fabric"
	cloth.albedo_color=Color("373839")
	cloth.roughness=0.92
	seats.surface_set_material(0,cloth)
	return seats
