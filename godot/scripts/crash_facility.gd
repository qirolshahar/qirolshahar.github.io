extends Node3D
## The outdoor face of the crash laboratory. The existing gate still opens the
## separate simulated crash zone; this campus gives that transition a real place.
## All coordinates are metres from the production gate. Shell and details are
## batched by material rather than thousands of independent pieces.
var _batch:Dictionary={}
var _m:Dictionary={}
var _collider:StaticBody3D
const FONT=preload("res://fonts/Montserrat-ExtraBold.ttf")
const TEX="res://assets/tex/"
const PROPS="res://assets/props/"

func _ready()->void:
	name="CrashTestCampus"
	_collider=StaticBody3D.new()
	_collider.name="CampusShellAndSafetyPerimeter"
	add_child(_collider)
	_materials()
	_site()
	_build_hall()
	_admin()
	_entry()
	_outdoor_track()
	_perimeter()
	_finish()

func _mat(c:Color,rough:=0.65,metal:=0.0,glow:=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.roughness=rough
	m.metallic=metal
	if glow>0:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=glow
	return m

func _pbr(c:Color,stem:String,tile:float,has_rough:=false)->StandardMaterial3D:
	var m:=_mat(c,0.88)
	m.albedo_texture=load(TEX+stem+"_c.jpg")
	m.normal_enabled=true
	m.normal_texture=load(TEX+stem+"_n.jpg")
	m.normal_scale=0.75
	if has_rough:
		m.roughness_texture=load(TEX+stem+"_r.jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*tile
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _materials()->void:
	_m={
		"asphalt":_pbr(Color("a1a6a6"),"ph_asphalt",0.5),
		"concrete":_pbr(Color("bbbcb9"),"landscape_concrete",0.48,true),
		"white":_mat(Color("98a3a3"),0.46,0.30),
		"frame":_mat(Color("263c47"),0.4,0.48),
		"roof":_mat(Color("687c83"),0.52,0.40),
		"silver":_mat(Color("87979c"),0.50,0.60),
		"glass":_mat(Color("315269"),0.18,0.54),
		"glass_light":_mat(Color("42687b"),0.26,0.45),
		"yellow":_mat(Color("e0a537"),0.62,0.07),
		"paint":_mat(Color("e3e1d7"),0.76),
		"black":_mat(Color("292d30"),0.84),
		"light":_mat(Color("ebf5ef"),0.32,0.05,1.2),
		"red":_mat(Color("c94e38"),0.42,0.12),
		"mark_blue":_mat(Color("1d83ad"),0.68),
		"earth":_mat(Color("655944"),0.96)
	}

func _mesh_at(mesh:Mesh,at:Vector3,size:Vector3,m:String,basis:=Basis.IDENTITY)->void:
	if not _batch.has(m):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch[m]=st
	(_batch[m] as SurfaceTool).append_from(mesh,0,Transform3D(basis * Basis.from_scale(size),at))

func _box(at:Vector3,size:Vector3,mat:String,solid:=false,basis:=Basis.IDENTITY)->void:
	var b:=BoxMesh.new()
	_mesh_at(b,at,size,mat,basis)
	if solid:
		var shape:=BoxShape3D.new()
		shape.size=size
		var cs:=CollisionShape3D.new()
		cs.shape=shape
		cs.transform=Transform3D(basis,at)
		_collider.add_child(cs)

func _bar(a:Vector3,b:Vector3,r:float,mat:String)->void:
	var v:=b-a
	var basis:=Basis(Quaternion(Vector3.UP,v.normalized()))
	_box((a+b)*0.5,Vector3(r,v.length(),r),mat,false,basis)

func _paint(x:float,z:float,w:float,d:float,c:="paint",yaw:=0.0)->void:
	_box(Vector3(x,0.055,z),Vector3(w,0.008,d),c,false,Basis(Vector3.UP,yaw))

func _site()->void:
	# The plateau is set just below this continuous driveable apron by Relief.
	_box(Vector3(0,-0.105,-33.0),Vector3(84,0.20,65.8),"asphalt",true)
	# Walkable concrete strip and a raised front forecourt/parking island.
	_box(Vector3(-24,0.09,-15.2),Vector3(34,0.18,4.3),"concrete")
	_box(Vector3(-39,0.09,-6),Vector3(3.3,0.18,10.0),"concrete")
	_box(Vector3(40,0.09,-6),Vector3(3.3,0.18,10.0),"concrete")
	# Lane guidance cleanly continues through the original gate opening.
	for s in [-1,1]:
		_paint(float(s)*5.8,-11.5,0.15,20,"paint")
		for z in [-4.0,-8.0,-12.0,-16.0]:
			_paint(0,z,0.13,1.8,"yellow")
	# Parking spots adjacent to the visitor lobby; not on the active drive.
	for i in 7:
		var x:float=-36+float(i)*3.15
		_paint(x,-7.8,0.10,5.4)
	_paint(-26.55,-5.1,19.0,0.10)
	_paint(-26.55,-10.5,19.0,0.10)
	_paint(-35.0,-7.8,2.65,4.9,"mark_blue")
	_sign("P",Vector3(-35,0.095,-7.8),1.2,"paint",Vector3(-PI/2,0,0))
	for i in 8:
		_paint(-15.5+float(i)*0.49,-12.3,0.25,2.2,"paint")
	# Raised curbs at each secure perimeter, outside the roadway.
	_box(Vector3(-41.3,0.10,-33),Vector3(0.6,0.2,64),"concrete")
	_box(Vector3(41.3,0.10,-33),Vector3(0.6,0.2,64),"concrete")

func _build_hall()->void:
	# Full scale high-bay test hall: 48 metres wide, 41 metres deep, roof at 11 m.
	# A raised concrete plinth and an inset glazed clerestory break the shell into
	# a deliberate structure. The visible doors align with the access lanes.
	_box(Vector3(-8,0.24,-42.5),Vector3(48,0.48,41),"concrete",true)
	_box(Vector3(-8,4.3,-42.5),Vector3(48,7.6,41),"white",true)
	_box(Vector3(-8,9.0,-42.5),Vector3(48,1.9,41),"frame")
	_box(Vector3(-8,10.38,-42.5),Vector3(49.4,0.62,42.4),"roof")
	_box(Vector3(-8,10.73,-21.38),Vector3(49.4,0.30,0.25),"silver")
	# Side cladding seams, steel columns, roof seams.
	for i in 10:
		var z:float=-23.5-float(i)*4.25
		for s in [-1,1]:
			var x:float=-8+float(s)*24.04
			_box(Vector3(x,4.1,z),Vector3(0.13,7.35,0.14),"silver")
			_box(Vector3(x+float(s)*0.06,8.8,z),Vector3(0.15,1.8,3.65),"glass")
			for k in 3:
				_box(Vector3(x+float(s)*0.15,8.8,z-1.20+float(k)*1.2),Vector3(0.18,1.78,0.055),"silver")
	for i in 15:
		var x:float=-31+float(i)*3.28
		_box(Vector3(x,10.76,-42.5),Vector3(0.065,0.11,41.8),"silver")
	# Two raised glazed skylights and roof HVAC, not a perfectly featureless lid.
	for z in [-34.0,-48.0]:
		_box(Vector3(-8,10.88,z),Vector3(28,0.35,3.1),"frame")
		_box(Vector3(-8,11.10,z),Vector3(27.5,0.12,2.6),"glass_light")
		for i in 8:
			_box(Vector3(-20.8+float(i)*3.65,11.18,z),Vector3(0.095,0.12,2.64),"silver")
	for x in [-26.0,11.0]:
		_box(Vector3(x,11.14,-55.2),Vector3(4.1,0.8,2.4),"silver")
		for j in 7:
			_box(Vector3(x-1.67+float(j)*0.55,11.56,-55.2),Vector3(0.1,0.06,2.15),"frame")
	# High front glass ribbon divided by real mullions.
	_box(Vector3(-8,8.5,-21.92),Vector3(46.4,1.33,0.15),"glass")
	for i in 25:
		_box(Vector3(-30.9+float(i)*1.9,8.5,-21.81),Vector3(0.08,1.35,0.11),"silver")
	_box(Vector3(-8,7.65,-21.79),Vector3(48.4,0.23,0.36),"frame")
	# Sectional roller doors are recessed-looking actual slats with bump guards.
	for x in [-19.5,0.0]:
		_roller_door(x,-21.92,7.4,5.1)
	_box(Vector3(11.1,2.0,-21.86),Vector3(2.25,3.8,0.17),"frame")
	_box(Vector3(11.1,2.0,-21.73),Vector3(1.83,3.42,0.11),"silver")
	_box(Vector3(11.68,1.8,-21.61),Vector3(0.08,0.32,0.12),"black")
	# Large dimensional lettering, white and amber on a graphite fascia.
	_box(Vector3(-8,6.70,-21.76),Vector3(42.0,1.15,0.27),"frame")
	# Header sign above the entire hall remains legible from the approach,
	# even when the entrance arch occludes the lower fascia.
	_box(Vector3(-8,11.32,-21.55),Vector3(31.8,1.30,0.35),"frame")
	_sign("QIROL  |  CRASH TEST CENTER",Vector3(-8,11.32,-21.33),29.0,"white")
	_sign("AVTOMOBIL XAVFSIZLIGI LABORATORIYASI",Vector3(-8,6.71,-21.59),33.0,"white")
	for x in [-29.2,-26.2,-13.8,-10.6,-7.7,7.0,13.8]:
		_box(Vector3(x,3.15,-21.96),Vector3(0.095,5.5,0.13),"silver")
	for y in [0.55,1.2,3.0]:
		_box(Vector3(-10.4,y,-21.90),Vector3(10.0,0.045,0.07),"silver")
	_sign("01  SINOV ZALI",Vector3(-19.5,5.65,-21.56),6.6,"frame")
	_sign("02  TEXNIK KIRISH",Vector3(0,5.65,-21.56),7.0,"frame")
	for x in [-31.0,15.0]:
		_box(Vector3(x,3.80,-21.56),Vector3(0.28,7.10,0.65),"frame")
		_box(Vector3(x,4.05,-21.15),Vector3(0.11,5.8,0.08),"yellow")
	# East-facing side of hall has its own institutional elevation.
	_sign("CRASH LAB  /  QIROL",Vector3(16.18,5.5,-42.0),13.4,"frame",Vector3(0,PI/2,0))

func _roller_door(x:float,z:float,width:float,height:float)->void:
	_box(Vector3(x,height*0.5+0.12,z),Vector3(width+0.54,height+0.26,0.20),"frame")
	_box(Vector3(x,height*0.5+0.12,z+0.12),Vector3(width,height,0.12),"roof")
	for j in int(height/0.29):
		_box(Vector3(x,0.27+float(j)*0.29,z+0.22),Vector3(width-0.13,0.05,0.065),"silver")
	for s in [-1,1]:
		_box(Vector3(x+float(s)*(width*0.5+0.12),1.02,z+0.36),Vector3(0.24,2.04,0.3),"yellow")
		for y in [0.42,1.0,1.58]:
			_box(Vector3(x+float(s)*(width*0.5+0.12),y,z+0.54),Vector3(0.24,0.19,0.06),"black")
	_box(Vector3(x,height+0.52,z+0.40),Vector3(1.2,0.19,0.25),"light")

func _admin()->void:
	# Visitor/control office projects forward from the high bay, glass entrance
	# with a thin overhang and warm solid panels.
	_box(Vector3(-29,1.95,-17.5),Vector3(20,3.9,8.6),"frame",true)
	_box(Vector3(-29,4.15,-17.5),Vector3(20.8,0.5,9.8),"white")
	_box(Vector3(-29,0.34,-12.99),Vector3(19.9,0.65,0.13),"concrete")
	_box(Vector3(-29,2.05,-13.11),Vector3(19.4,2.72,0.12),"glass_light")
	for i in 11:
		_box(Vector3(-38.4+float(i)*1.88,2.05,-13.0),Vector3(0.085,2.76,0.13),"silver")
	_box(Vector3(-29,2.72,-12.99),Vector3(19.6,0.10,0.13),"silver")
	_box(Vector3(-29,3.56,-12.6),Vector3(20.8,0.28,1.45),"white")
	_box(Vector3(-29,3.63,-12.0),Vector3(14.0,0.95,0.20),"frame")
	_sign("TEXNIK NAZORAT  /  OFFICE",Vector3(-29,3.64,-11.85),12.5,"white")
	# Door panel and steel handle, office approach.
	_box(Vector3(-30.3,1.75,-12.97),Vector3(2.05,2.6,0.13),"glass")
	_box(Vector3(-30.3,1.75,-12.87),Vector3(0.075,2.6,0.10),"silver")
	for x in [-30.48,-30.12]:
		_box(Vector3(x,1.55,-12.79),Vector3(0.08,0.50,0.10),"silver")
	for x in [-37.0,-20.9]:
		_box(Vector3(x,1.82,-11.85),Vector3(0.20,3.62,0.20),"frame")
	_props("security_camera_01.glb",Vector3(-21,3.45,-12.6),0.34,PI)
	_props("utility_box_02.glb",Vector3(-39,0.2,-18.6),1.1,PI/2)
	_props("fire_hydrant.glb",Vector3(-20.4,0.20,-11.6),0.68,0)
	_props("painted_wooden_bench.glb",Vector3(-34.8,0.20,-12.1),1.8,0)
	_props("planter_box_01.glb",Vector3(-38.7,0.18,-11.8),1.8,0)
	_props("planter_box_01.glb",Vector3(-20.4,0.18,-12.7),1.8,0)

func _entry()->void:
	# The original opening remains entirely free: safety checkpoint is to its
	# right, with an open visual path down the apron toward the hall.
	_box(Vector3(10.4,0.25,-3.4),Vector3(5.0,0.5,6.2),"concrete")
	_box(Vector3(10.4,1.63,-4.0),Vector3(4.2,2.8,3.7),"white",true)
	_box(Vector3(10.4,3.17,-4.0),Vector3(4.8,0.34,4.3),"frame")
	_box(Vector3(10.4,2.02,-2.10),Vector3(3.45,1.05,0.12),"glass_light")
	for i in 3:
		_box(Vector3(9.0+float(i)*1.4,2.02,-2.01),Vector3(0.08,1.07,0.10),"frame")
	_box(Vector3(8.25,1.99,-4),Vector3(0.12,1.1,2.82),"glass_light")
	_sign("NAZORAT",Vector3(10.4,2.83,-2.01),3.15,"frame")
	_props("security_camera_01.glb",Vector3(8.1,3.02,-2.0),0.35,0)
	# Entry posts and lamps connect the gate visibly to the whole facility.
	for s in [-1,1]:
		var x:float=float(s)*8.0
		_box(Vector3(x,0.70,-0.3),Vector3(0.24,1.4,0.24),"yellow")
		for y in [0.26,0.80,1.22]:
			_box(Vector3(x,y,-0.3),Vector3(0.26,0.17,0.26),"black")
		_box(Vector3(float(s)*15.2,3.7,-0.55),Vector3(0.27,7.4,0.27),"frame")
		_box(Vector3(float(s)*15.2,7.37,-1.08),Vector3(0.45,0.20,1.3),"silver")
		_box(Vector3(float(s)*15.2,7.23,-1.08),Vector3(0.36,0.08,1.12),"light")
	# A separate directional roadside sign anchors the campus to the street.
	_box(Vector3(-13.6,1.7,-1.7),Vector3(0.27,3.4,0.27),"frame")
	_box(Vector3(-13.6,2.9,-1.7),Vector3(7.8,1.45,0.22),"frame")
	_sign("AVTOPOLIGON",Vector3(-13.6,3.12,-1.55),6.7,"white")
	_sign("KIRISH   >    01",Vector3(-13.6,2.58,-1.55),4.5,"yellow")

func _outdoor_track()->void:
	# Clearly marked exterior dynamical test lane, physically separate from
	# visitors. It is scenery for the real crash lab reachable through the gate.
	_box(Vector3(29,0.014,-35.2),Vector3(15.8,0.04,49),"concrete")
	for s in [-1,1]:
		_paint(29+float(s)*6.9,-35.2,0.16,47.0,"yellow")
		for i in 10:
			_paint(29+float(s)*5.95,-13.0-float(i)*4.0,0.35,0.08,"paint")
	for i in 8:
		_paint(29,-15.0-float(i)*5.1,0.13,2.7)
	# Approach chevrons and checker inspection bay.
	for i in 4:
		_paint(29,-18.5-float(i)*0.65,2.9,0.09,"yellow")
	for i in 8:
		for j in 2:
			if (i+j)%2==0:_paint(25.85+float(i)*0.9,-52.2-float(j)*0.9,0.9,0.9,"black")
			else:_paint(25.85+float(i)*0.9,-52.2-float(j)*0.9,0.9,0.9,"paint")
	# Full-scale fixed impact-wall scenery and shock-protection blocks.
	_box(Vector3(29,1.78,-55.7),Vector3(11.3,3.55,1.8),"concrete",true)
	_box(Vector3(29,1.58,-54.72),Vector3(10.9,2.8,0.18),"frame")
	for j in 6:
		_box(Vector3(24.1+float(j)*1.97,1.58,-54.61),Vector3(1.78,2.65,0.07),"silver")
	for x in [23.3,34.7]:
		_box(Vector3(x,1.03,-54.55),Vector3(0.7,2.06,0.45),"yellow")
		for y in [0.3,0.8,1.3,1.8]:
			_box(Vector3(x,y,-54.29),Vector3(0.70,0.20,0.06),"black")
	_sign("03  /  DINAMIK SINOV",Vector3(29,3.20,-54.69),9.0,"frame")
	for i in 3:
		_props("concrete_road_barrier.glb",Vector3(20.4,0.08,-24.0-float(i)*7.9),3.0,PI/2)
	# Floodlight gantries and a real technical camera asset facing the lane.
	for z in [-20.0,-48.0]:
		_box(Vector3(37.7,4.05,z),Vector3(0.27,8.1,0.27),"frame")
		_box(Vector3(36.6,8.12,z),Vector3(2.55,0.24,0.30),"silver")
		for i in 2:
			_box(Vector3(35.8+float(i)*1.52,7.91,z),Vector3(0.68,0.22,0.50),"light")
	_props("security_camera_01.glb",Vector3(37.5,4.7,-48),0.40,-PI/2)
	_props("old_tyre.glb",Vector3(37.5,0.08,-52.5),0.85,0)
	_props("old_tyre.glb",Vector3(37.5,0.08,-53.5),0.85,PI/2)
	_props("utility_box_01.glb",Vector3(38.5,0.08,-45.8),1.20,PI/2)

func _perimeter()->void:
	_fence(Vector3(-42,0,-0.95),Vector3(-8.0,0,-0.95))
	_fence(Vector3(8.0,0,-0.95),Vector3(42,0,-0.95))
	_fence(Vector3(-42,0,-0.95),Vector3(-42,0,-65.4))
	_fence(Vector3(42,0,-0.95),Vector3(42,0,-65.4))
	_fence(Vector3(-42,0,-65.4),Vector3(42,0,-65.4))
	# Fence between the office and the active exterior test polygon.
	_fence(Vector3(19.6,0,-16.0),Vector3(19.6,0,-52.8))
	_sign("SINOV HUDUDI  |  KIRISH TAQIQLANADI",Vector3(38.1,1.9,-0.76),6.6,"white")           # (behind the lift game's house until v164)
	_box(Vector3(38.1,1.9,-0.85),Vector3(7.0,0.62,0.10),"frame")

func _fence(a:Vector3,b:Vector3)->void:
	var delta:=b-a
	var n:=ceili(delta.length()/3.0)
	var d:=delta.normalized()
	var basis:=Basis(Vector3.UP,atan2(-d.z,d.x))
	for i in n+1:
		var p:=a+delta*float(i)/float(n)
		_box(p+Vector3.UP*1.31,Vector3(0.13,2.62,0.13),"frame")
		_box(p+Vector3.UP*2.66,Vector3(0.17,0.08,0.17),"silver")
	for y in [0.25,1.36,2.48]:
		_bar(a+Vector3.UP*y,b+Vector3.UP*y,0.065,"silver")
	# Closely-spaced vertical wire, with regular horizontal rails. One mesh,
	# not a transparent plane, shows the grounds through it.
	var cells:=ceili(delta.length()/0.24)
	for i in cells:
		var p:=a+delta*(float(i)+0.5)/float(cells)
		_box(p+Vector3.UP*1.34,Vector3(0.025,2.17,0.025),"silver")
	for y in [0.66,1.00,1.72,2.08]:
		_bar(a+Vector3.UP*y,b+Vector3.UP*y,0.022,"silver")
	# A single real collision shape prevents bypassing the perimeter.
	var cs:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(delta.length(),2.55,0.12)
	cs.shape=shape
	cs.transform=Transform3D(basis,(a+b)*0.5+Vector3.UP*1.27)
	_collider.add_child(cs)

func _sign(value:String,at:Vector3,max_width:float,mat:String,rot:=Vector3.ZERO)->void:
	var t:=TextMesh.new()
	t.text=value
	t.font=FONT
	t.font_size=64
	t.pixel_size=0.019
	t.depth=0.055
	t.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var mi:=MeshInstance3D.new()
	mi.name="FacilitySign"
	mi.mesh=t
	mi.material_override=_m[mat]
	var w:=t.get_aabb().size.x
	mi.scale=Vector3.ONE*minf(1.0,max_width/maxf(0.001,w))
	mi.position=at
	mi.rotation=rot
	add_child(mi)

func _props(file:String,at:Vector3,extent:float,yaw:float)->void:
	var scene:=load(PROPS+file) as PackedScene
	if not scene:return
	var item:=scene.instantiate() as Node3D
	var bb:=AABB()
	var init:=false
	for mi in Car._meshes(item):
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end=130
		mi.visibility_range_end_margin=15
		var ab: AABB=Car._rel_xform(mi,item)*mi.get_aabb()
		bb=bb.merge(ab) if init else ab
		init=true
	if not init:
		item.free()
		return
	var factor:=extent/maxf(bb.size.x,maxf(bb.size.y,bb.size.z))
	var center:=Vector3(bb.get_center().x,bb.position.y,bb.get_center().z)
	var holder:=Node3D.new()
	holder.position=at
	holder.rotation.y=yaw
	add_child(holder)
	holder.add_child(item)
	item.scale=Vector3.ONE*factor
	item.position=-center*factor

func _finish()->void:
	var mesh:=ArrayMesh.new()
	for key in _batch:
		(_batch[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count()-1,_m[key])
	_batch.clear()
	var mi:=MeshInstance3D.new()
	mi.name="BatchedCampusArchitecture"
	mi.mesh=mesh
	mi.visibility_range_end=900.0
	add_child(mi)
