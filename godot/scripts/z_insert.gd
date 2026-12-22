extends RefCounted

# One shared mesh, in metres in the 350Z's original body coordinates.
static var insert: ArrayMesh

static func attach(model: Node3D) -> void:
	if not insert:
		insert = ArrayMesh.new()
		var bowl := SurfaceTool.new()
		bowl.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1., 1.]:
			for lens in [Vector4(1.755,.721,.654,.05), Vector4(1.605,.796,.661,.031)]:
				for i in 40:
					# Each reflector facet has its own normal and a folded lip.
					var a := TAU*i/40.
					var b := TAU*(i+1)/40.
					var path := [Vector2(1.04,-.63),Vector2(1.17,-.36),Vector2(1.29,-.22),Vector2(1.30,-.33)]
					for j in 3:
						var pts := PackedVector3Array()
						for k in [j,j+1]:
							for t in [a,b]:
								var r:float = path[k].x*lens.w
								var x:float = lens.x + path[k].y*lens.w
								pts.append(Vector3(x,lens.y+r*sin(t),side*(lens.z+r*cos(t))))
						_quad(bowl,pts[0],pts[1],pts[3],pts[2])
		_finish(bowl,"ReflectorBezel",Color("d4d7d9"),.87,.19)
		# Perforated radiator guard behind the existing horizontal intake bars.
		var guard := SurfaceTool.new()
		guard.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in 8:
			for col in range(-16,17):
				var w := (col+.5*(row%2))*.026
				if absf(w)>.406: continue
				var height := .279+row*.02252
				var x := 2.044-.30*w*w
				for i in 6:
					var t := TAU*(i+.5)/6.
					var a := Vector3(0.,sin(t),cos(t))
					var b := Vector3(0.,sin(t+TAU/6.),cos(t+TAU/6.))
					var p := Vector3(x,height,w)
					_quad(guard,p+a*.0151,p+b*.0151,p+b*.0129,p+a*.0129)
					_quad(guard,p+a*.0129,p+b*.0129,p+b*.0129-Vector3(.006,0,0),p+a*.0129-Vector3(.006,0,0))
		_finish(guard,"IntakeGuard",Color("383d42"),.34,.43)
	var part := MeshInstance3D.new()
	part.mesh = insert
	part.name = "FrontInserts"
	model.add_child(part)

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.x<0:
		normal = -normal
	st.set_normal(normal)
	for p in [a,b,c,a,c,d]:
		st.add_vertex(p)

static func _finish(st:SurfaceTool,label:String,colour:Color,metal:float,rough:float)->void:
	var mat := StandardMaterial3D.new()
	mat.resource_name = label
	mat.albedo_color = colour
	mat.metallic = metal
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	st.index()
	st.commit(insert)
