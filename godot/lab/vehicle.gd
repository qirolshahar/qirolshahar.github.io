extends Node3D
const D = preload("res://lab/dynamics.gd")
const Parts=preload("res://lab/gentra_parts.gd")
const Shell = preload("res://lab/body.gdshader")
const Cage = preload("res://lab/cage.gd")
const Soft = preload("res://lab/softbody.gd")
var soft_image: Image
var beams:Array[SpotLight3D]=[]
var lamp_surfaces:Array[ShaderMaterial]=[]
var _lamp_state:=Vector2(-1,-1)

func _fit_beams()->void:
	for side in [-1.0,1.0]:
		var light:=SpotLight3D.new()
		pivot.add_child(light)
		light.position=Vector3(length_m*0.5-0.027,minf(1.06,roof*0.443),0.322*Cage.WIDTH[car_id]*side)
		light.rotation_degrees=Vector3(-6,-90.0-3.0*side,0)
		light.light_color=Color("ecf4ff")
		light.light_energy=3.2
		light.spot_range=13.0
		light.spot_angle=24.0
		light.spot_angle_attenuation=1.8
		light.light_cull_mask=1
		light.shadow_enabled=false
		light.visible=false
		beams.append(light)

# Derive each circuit from the replay sample, including backwards seeks.
static func lamp_state(s:Dictionary)->Vector2:
	var parts:Dictionary=s.get("parts",{})
	var state:=Vector2.ONE
	for i in 2:
		var key:String=["lamp_L","lamp_R"][i]
		if parts.has(key) and s.t>=parts[key].time:state[i]=0.0
	return state

func _update_beams(s:Dictionary,duplicate_car:bool)->void:
	if beams.is_empty():return
	var active:bool=s.mode==1 and not duplicate_car
	var state:=lamp_state(s) if active else Vector2.ONE
	for i in 2:
		beams[i].visible=active and state[i]>0.0
	if state!=_lamp_state:
		_lamp_state=state
		for mat in lamp_surfaces:mat.set_shader_parameter("lamp_power",state)

var _net:=PackedFloat32Array()
var soft_texture: ImageTexture
var car_id := 0
var caged := false
var cage_image: Image
var cage_texture: ImageTexture
var cage_from := Vector3.ZERO
var cage_step := Vector3.ONE
var body: Node3D
var materials: Array[ShaderMaterial] = []
# Can be disabled by the repeatable in-engine visual comparison tool.
var gentra_front_detail_enabled := true
var wheels := []
var doors := []
var roof := 1.0
var length_m := 4.5
var pivot: Node3D
var wall_face := INF
var panorama: Texture2D = load("res://assets/tex/sky_env.jpg")
var grain: Texture2D = load("res://assets/tex/track_grain.png")

# Each bumper has its own measured mounting point. A subdivided plate
# uses exactly the same body-space deformation as the metal behind it.
const MOUNTS := [
	[2.26,0.399,2.12,0.826], [2.24,0.437,2.18,0.823],
	[2.24,0.40,2.24,0.585], [2.46,0.466,2.39,0.846],
	[2.56,0.595,2.50,0.956], [2.35,0.612,2.16,0.500],
	[2.17,0.402,2.14,0.722]]
func _plates(id:int,serial:int) -> void:
	var tex:=load("res://textures/plates/plate_%02d.png"%((id+serial)%14))
	for side in [1,-1]:
		var mount:Array=MOUNTS[id] if id<MOUNTS.size() else [length_m*0.5,minf(0.71,roof*0.295),length_m*0.5-0.035,minf(0.89,roof*0.46)]
		var i:=0 if side==1 else 2
		var panel:=MeshInstance3D.new()
		var sheet:=PlaneMesh.new()
		sheet.orientation=PlaneMesh.FACE_Z
		sheet.size=Vector2(0.516,0.113)
		sheet.subdivide_width=15
		sheet.subdivide_depth=3
		panel.mesh=sheet
		panel.position=Vector3(side*(mount[i]+0.012),mount[i+1],0)
		panel.rotation.y=side*PI/2
		panel.extra_cull_margin=3.0
		pivot.add_child(panel)
		var mat:=ShaderMaterial.new()
		mat.shader=Shell
		mat.set_shader_parameter("to_body",panel.transform)
		mat.set_shader_parameter("from_body",panel.transform.affine_inverse())
		mat.set_shader_parameter("roof",roof)
		mat.set_shader_parameter("nose",length_m*0.5)
		mat.set_shader_parameter("rough",0.42)
		mat.set_shader_parameter("original",tex)
		mat.set_shader_parameter("panorama",panorama)
		mat.set_shader_parameter("grain",grain)
		mat.set_shader_parameter("plate",true)
		panel.material_override=mat
		materials.append(mat)

func build(id: int,serial:=0) -> void:
	var spec: Array = D.CARS[id]
	length_m=spec[4]
	roof=spec[5]
	pivot=Node3D.new()
	car_id=id
	if serial==0:_fit_beams()
	add_child(pivot)
	# A car with a baked crush (tools/crash_fe, tools/fe_morph_350z.mjs) uses that copy here: dense front sheet metal
	# whose folded shape is a blend shape, instead of the coarse cage moving sparse vertices.
	var baked:="res://lab/cars/"+str(spec[1])+"_crush.glb"
	body=(load(baked if ResourceLoader.exists(baked) else "res://assets/vehicles/"+str(spec[1])+".glb") as PackedScene).instantiate()
	pivot.add_child(body)
	var box := AABB()
	var first := true
	for m in Car._meshes(body):
		var a: AABB=Car._rel_xform(m,pivot)*m.get_aabb()
		box=a if first else box.merge(a)
		first=false
	body.scale=Vector3(length_m/box.size.x,roof/box.size.y,length_m/box.size.x)
	body.position=-Vector3(box.get_center().x,box.position.y,box.get_center().z)*body.scale
	if id==0:
		var seat:=MeshInstance3D.new()
		seat.mesh=Parts.upholstery()
		body.add_child(seat)
		seat.transform=body.transform.affine_inverse()
	for part in body.get_children():
		if not part is Node3D: continue
		var part_name:=String(part.name)
		if id==0 and part_name=="Body" and part is MeshInstance3D:
			part.mesh=Parts.omit(part.mesh,"Tire")
		if part_name.begins_with("W_"):
			var original: Transform3D=Car._rel_xform(part,pivot)
			var hub:=Node3D.new()
			add_child(hub)
			hub.position=original.origin
			if id==0:
				hub.position.x=signf(hub.position.x)*D.CARS[0][3]*0.5
				hub.position.y=D.TYRE_RADIUS
			var spinner:=Node3D.new()
			var tyres:Array[ShaderMaterial]=[]
			hub.add_child(spinner)
			part.reparent(spinner,false)
			part.transform=Transform3D(original.basis,Vector3.ZERO)
			if id==0 and part is MeshInstance3D:
				part.mesh=Parts.omit(part.mesh,"Tire")
				part.scale=Vector3(0.742,0.742,0.77)
				var rubber:=MeshInstance3D.new()
				rubber.mesh=Parts.rubber(D.TYRE_RADIUS)
				var finish_rubber:=ShaderMaterial.new()
				finish_rubber.shader=preload("res://lab/tyre.gdshader")
				finish_rubber.set_shader_parameter("grain",grain)
				finish_rubber.set_shader_parameter("radius",D.TYRE_RADIUS)
				finish_rubber.set_shader_parameter("half_width",0.0975)
				rubber.material_override=finish_rubber
				tyres.append(finish_rubber)
				spinner.add_child(rubber)
				Parts.brakes(spinner,signf(hub.position.z))
			for mesh in Car._meshes(part):
				var wheel_mesh:=mesh as MeshInstance3D
				for surface in wheel_mesh.mesh.get_surface_count():
					var material:=wheel_mesh.mesh.surface_get_material(surface) as StandardMaterial3D
					if not material or material.resource_name not in ["Rim","Tire","Brake_Disc"]:continue
					var finish:=material.duplicate() as StandardMaterial3D
					if material.resource_name=="Tire":
						finish.metallic=0.0
						finish.metallic_specular=0.23
						finish.roughness=0.86
						finish.albedo_color=Color("262524")
					else:
						finish.albedo_color=Color("575b5f") if id==0 else finish.albedo_color
						finish.metallic=0.88
						finish.roughness=0.24 if material.resource_name=="Rim" else 0.41
					wheel_mesh.set_surface_override_material(surface,finish)
			wheels.append([hub,hub.position,hub.position.x>0,spinner,tyres])
			continue
		if part_name in ["D_L","D_R"]: doors.append([part,part.transform,0 if part_name=="D_L" else 1])
		for obj in Car._meshes(part):
			var m:=obj as MeshInstance3D
			var xf:=Car._rel_xform(m,pivot)
			m.extra_cull_margin=3.0
			for i in m.mesh.get_surface_count():
				var src:=m.mesh.surface_get_material(i) as StandardMaterial3D
				if not src: continue
				var key:=src.resource_name
				var paint:=key in ["Body","Body_Alt","Body_Black"]
				var glass: bool=("Glass" in key or key=="Tint_Black") and not "Mirror" in key
				var mat:=ShaderMaterial.new()
				mat.shader=Parts.glazing(Shell) if id==0 and key=="Tint_Black" else Shell
				mat.set_shader_parameter("panorama",panorama)
				mat.set_shader_parameter("grain",grain)
				mat.set_shader_parameter("brake_lamp",key=="Lamp_Red")
				mat.set_shader_parameter("to_body",xf)
				mat.set_shader_parameter("from_body",xf.affine_inverse())
				mat.set_shader_parameter("roof",roof)
				mat.set_shader_parameter("nose",length_m*0.5)
				mat.set_shader_parameter("tint",Color("182b36") if glass else (spec[7] if paint else src.albedo_color))
				if src.albedo_texture and not glass: mat.set_shader_parameter("original",src.albedo_texture)
				mat.set_shader_parameter("metal",0.34 if paint else (0.16 if glass else src.metallic))
				mat.set_shader_parameter("rough",0.20 if paint else (0.065 if glass else src.roughness))
				mat.set_shader_parameter("paint",paint)
				mat.set_shader_parameter("targets",paint and serial==0)
				mat.set_shader_parameter("glazing",glass)
				mat.set_shader_parameter("gentra_lens",id==0 and key=="Body_Glass")
				mat.set_shader_parameter("side_window",part_name in ["D_L","D_R"])
				mat.set_shader_parameter("lamp",key=="Lamp_White")
				if key in ["Body_Glass","Lamp_White"]:lamp_surfaces.append(mat)
				m.set_surface_override_material(i,mat)
				materials.append(mat)
	crush_meshes.clear()
	for m in Car._meshes(body):
		if (m as MeshInstance3D).mesh.get_blend_shape_count()>0:crush_meshes.append(m)
	_plates(id,serial)
	if id==0:_airbags()
	car_id=id
	caged=Cage.uses(id)
	if caged:
		var grid:Array=Cage.lattice(id,length_m,roof)
		cage_from=grid[0]
		cage_step=grid[1]
		var blank:=PackedFloat32Array()
		blank.resize(Cage.N*8)
		blank.fill(1.0)
		for i in Cage.N*4: blank[i]=0.0
		cage_image=Image.create_from_data(Cage.N,2,false,Image.FORMAT_RGBAF,blank.to_byte_array())
		cage_texture=ImageTexture.create_from_image(cage_image)
		var zero:=PackedFloat32Array()
		zero.resize(Soft.N*4)
		zero.fill(0.0)
		soft_image=Image.create_from_data(Soft.N,1,false,Image.FORMAT_RGBAF,zero.to_byte_array())
		soft_texture=ImageTexture.create_from_image(soft_image)
		var net:Array=Soft.box(length_m,Cage.WIDTH[id])
		for mat in materials:
			mat.set_shader_parameter("soft_field",soft_texture)
			mat.set_shader_parameter("soft_origin",net[0])
			mat.set_shader_parameter("soft_step",net[1])
			mat.set_shader_parameter("soft_on",false)
		for mat in materials:
			mat.set_shader_parameter("caged",true)
			mat.set_shader_parameter("cage_field",cage_texture)
			mat.set_shader_parameter("cage_origin",cage_from)
			mat.set_shader_parameter("cage_step",cage_step)

# Driver bag (about 60 L) out of the steering wheel and passenger bag
# (about 115 L) out of the dash top, in body space.
var airbags:=[]
func _airbags() -> void:
	var nylon:=StandardMaterial3D.new()
	nylon.albedo_color=Color("e9e6df")
	nylon.roughness=0.78
	nylon.metallic_specular=0.2
	for spec in [[Vector3(0.31,0.99,-0.37),Vector3(0.18,0.30,0.30)],[Vector3(0.47,1.01,0.37),Vector3(0.28,0.30,0.33)]]:
		var bag:=MeshInstance3D.new()
		var ball:=SphereMesh.new()
		ball.radius=1.0
		ball.height=2.0
		ball.radial_segments=18
		ball.rings=9
		bag.mesh=ball
		bag.material_override=nylon
		bag.position=spec[0]
		bag.visible=false
		pivot.add_child(bag)
		airbags.append([bag,spec[0],spec[1]])

func _inflate(age:float) -> float:
	# Fill in 30 ms, hold, then vent through the rear holes to a slack bag.
	if age<0.0:return 0.0
	var fill:=smoothstep(0.0,0.030,age)
	return fill*(1.0-0.42*smoothstep(0.08,0.35,age))

# Closed-form flight segments keep replay seeks deterministic. Each bounce
# loses normal velocity and ground friction damps the horizontal speed.
static func loose_wheel(start:Vector3,velocity:Vector3,age:float,floor_y:float,limit:float) -> Vector3:
	var p:=start
	var remaining:=age
	var v:=velocity
	for j in 5:
		var fall:=(v.y+sqrt(v.y*v.y+19.62*maxf(0,p.y-floor_y)))/9.81
		var dt:=minf(remaining,fall)
		p+=v*dt-Vector3.UP*4.905*dt*dt
		remaining-=dt
		if p.x>limit and v.x>0:
			p.x=limit-0.42*(p.x-limit)
			v.x*=-0.42
		if remaining<=0:break
		p.y=floor_y
		v=Vector3(0.76*v.x,(9.81*fall-v.y)*0.42,0.76*v.z)
	p.y=maxf(floor_y,p.y)
	return p

## meshes carrying the baked "crush_front" blend shape, and the crush in metres at its full weight
var crush_meshes:Array=[]

# A finite-element crush (tools/fe_morph_350z.mjs) has one blend shape per crush depth, named
# "fe_<mm>"; the two keys around the measured depth are blended. An older single-shape bake
# ("crush_front") is scaled by depth/CRUSH_REF.
func _crush_pose(m:MeshInstance3D,depth:float)->void:
	var keys:PackedFloat32Array=m.get_meta("crush_keys",PackedFloat32Array())
	if keys.is_empty():
		for i in m.mesh.get_blend_shape_count():
			var nm:=String(m.mesh.get_blend_shape_name(i))
			if nm.begins_with("fe_"):keys.append(nm.substr(3).to_float()/1000.0)
		m.set_meta("crush_keys",keys)
	if keys.is_empty():
		m.set_blend_shape_value(0,clampf(depth/CRUSH_REF,0.0,1.25))
		return
	var n:=keys.size()
	for i in n:m.set_blend_shape_value(i,0.0)
	if depth>=keys[n-1]:
		m.set_blend_shape_value(n-1,1.0)
		return
	var lo:=0.0
	for i in n:
		if depth<=keys[i]:
			var f:=(depth-lo)/maxf(1e-6,keys[i]-lo)
			m.set_blend_shape_value(i,f)
			if i>0:m.set_blend_shape_value(i-1,1.0-f)
			return
		lo=keys[i]
const CRUSH_REF:=0.75

func pose(s: Dictionary, offset := Vector3.ZERO, duplicate_car := false) -> void:
	_update_beams(s,duplicate_car)
	var d: Vector3 = s.d
	position=s.p+offset
	rotation=s.a
	var underside:float=s.get("floor_d",0.0)
	var inverted:bool=s.get("inverted",false)
	if inverted:
		rotation.x=PI
		position.y+=roof-d.y
	pivot.position.y=s.spring
	var lean:Vector2=s.get("lean",Vector2.ZERO)
	pivot.rotation=Vector3(lean.y,0,lean.x)
	var sides:Vector2=s.get("sides",Vector2(0,d.z))
	var press:bool=s.get("press",false) or inverted
	var depths:PackedFloat32Array=s.get("depths",PackedFloat32Array())
	var field:=PackedFloat32Array()
	# A drop on the wheels collapses the floor under an intact cabin. That
	# load case keeps its measured floor profile; the cage takes the rest.
	var use_cage:=caged and underside<=0.0 and crush_meshes.is_empty()
	for m in crush_meshes:
		_crush_pose(m as MeshInstance3D,0.0 if duplicate_car else maxf(d.x,0.0)/maxf(0.01,body.scale.x))
	var front_detail:bool=gentra_front_detail_enabled and car_id==0 and s.mode==1 and not duplicate_car and not press
	if caged:
		for mat in materials: mat.set_shader_parameter("caged",use_cage)
	if use_cage:
		field=s.get("cage",PackedFloat32Array())
		if duplicate_car: field=Cage.front_field(car_id,length_m,roof,d.x)
		if field.size()==Cage.N*8:
			cage_image.set_data(Cage.N,2,false,Image.FORMAT_RGBAF,field.to_byte_array())
			cage_texture.update(cage_image)
	if caged:
		var net:PackedFloat32Array=s.get("soft",PackedFloat32Array()) if use_cage and not duplicate_car else PackedFloat32Array()
		var on:=net.size()==Soft.N*4
		_net=net if on else PackedFloat32Array()
		if on:
			soft_image.set_data(Soft.N,1,false,Image.FORMAT_RGBAF,net.to_byte_array())
			soft_texture.update(soft_image)
		for mat in materials: mat.set_shader_parameter("soft_on",on)
	var shade_d:=Vector3.ZERO if use_cage else d
	if not crush_meshes.is_empty():shade_d.x=0.0   # the blend shape carries the frontal crush
	var shade_sides:=Vector2.ZERO if use_cage else sides
	var shade_floor:=0.0 if use_cage else underside
	var shade_depths:=depths
	for mat in materials:
		mat.set_shader_parameter("recovery",s.get("recovery",0.0) if not duplicate_car else 0.0)
		mat.set_shader_parameter("localized",not shade_depths.is_empty())
		mat.set_shader_parameter("gentra_front_detail",front_detail)
		mat.set_shader_parameter("gentra_bonnet_lift",s.get("bonnet_lift",Vector2.ZERO) if front_detail else Vector2.ZERO)
		if not shade_depths.is_empty():mat.set_shader_parameter("post_depth",shade_depths)
		mat.set_shader_parameter("floor_crush",shade_floor)
		mat.set_shader_parameter("crush",shade_d)
		mat.set_shader_parameter("side_depth",shade_sides)
		mat.set_shader_parameter("panes",s.get("panes",Vector3.ZERO) if not duplicate_car else Vector3.ZERO)
		mat.set_shader_parameter("braking",s.get("braking",false))
		mat.set_shader_parameter("platen",press)
		if s.mode==3:
			mat.set_shader_parameter("press_bounds",Vector2(-s.spring,s.machine-s.spring))
	if not airbags.is_empty():
		var parts:Dictionary=s.get("parts",{})
		var age:=-1.0
		# Keep the internal impact event for glass physics, not the bag mesh in F8.
		if s.mode != 1 and parts.has("airbag") and not duplicate_car:
			age=s.t-float(parts.airbag.time)
		var k:=_inflate(age)
		for bag in airbags:
			var m:MeshInstance3D=bag[0]
			m.visible=k>0.01
			if m.visible:
				var size:Vector3=bag[2]
				m.scale=Vector3(size.x*k,size.y*(0.6+0.4*k),size.z*(0.6+0.4*k))
				m.position=bag[1]+Vector3(-size.x*(k-1.0)*0.5,0.0,0.0)
	# Separation is timestamped in simulation time. Seeking and exporting
	# a replay must not change the trajectory of loose parts.
	var event:Dictionary=s.detach
	var loose:=not event.is_empty() and not duplicate_car
	var age:float=s.t-event.time if loose else 0.0
	var origin:=Transform3D()
	if loose: origin=Transform3D(Basis.from_euler(event.a),event.p+offset)
	var detached:=false
	# Baked crush: the rails fold ahead of the axle, so the suspension only shifts back a little.
	var wheel_back:=0.22 if not crush_meshes.is_empty() else 0.61
	for item in wheels:
		var hub:Node3D=item[0]
		var base:Vector3=item[1]
		hub.position=base
		# The ram first reaches the cabin, then the arches. Keep the wheels
		# round until the remaining gap is near their actual diameter.
		if underside>0.0:
			var squash:=clampf(underside/maxf(0.3,base.y*2.0),0,1)
			hub.scale=Vector3(1.0+0.08*squash,1.0-0.48*squash,1.0+0.23*squash)
			hub.position.z+=signf(base.z)*squash*0.17
		elif press:
			var gap:float=s.machine if s.mode==3 else roof-d.y
			var diameter:=maxf(0.40,2.0*base.y)
			var flatten:=minf(1.0,maxf(0.1,gap-0.032)/diameter)
			var spread:=1.0-flatten
			hub.scale=Vector3(1.0+0.09*spread,flatten,1.0+0.27*spread)
			hub.position.z+=signf(base.z)*0.095*spread
		else:
			hub.scale=Vector3(1,maxf(0.39,1.0-d.y/roof),1)
		var tyre_id:=(0 if item[2] else 2)+(1 if base.z>0 else 0)
		var loss:float=s.get("pressure_loss",Vector4.ZERO)[tyre_id] if not duplicate_car else 0.0
		var rolling:Node3D=item[3]
		var bind:float=s.get("hub_bind",Vector2.ZERO)[tyre_id] if tyre_id<2 and not duplicate_car else 0.0
		var rotation_angle:float=s.get("front_angle",Vector2(s.w,s.w))[tyre_id] if tyre_id<2 and not duplicate_car else s.w
		rolling.rotation.z=rotation_angle if car_id==0 else rotation_angle*D.RADII[car_id]/maxf(0.23,base.y)
		var released:bool=loose and item[2] and not detached and (not event.has("side") or event.side==tyre_id)
		var flat:=0.0 if inverted or released else 1.0-smoothstep(0.02,0.21,absf(s.p.y-s.ground))
		if s.mode in [2,7]:flat=0.0
		if not item[4].is_empty():
			hub.position.y-=flat*(0.028+loss*0.195)*base.y
			for tyre in item[4]:
				tyre.set_shader_parameter("loss",loss)
				tyre.set_shader_parameter("ground_load",flat)
				tyre.set_shader_parameter("spin",rolling.rotation.z)
		hub.position.y*=hub.scale.y
		var local_depth:float=d.x
		if not depths.is_empty():
			var u:=clampf(base.z/0.225+4.0,0,8)
			local_depth=lerpf(depths[int(u)],depths[mini(8,int(u)+1)],u-floorf(u))
		if item[2] and field.is_empty(): hub.position.x-=local_depth*wheel_back
		if field.is_empty(): hub.position.z+=sides.x*smoothstep(-0.8,0.8,-base.z)-sides.y*smoothstep(-0.8,0.8,base.z)
		hub.rotation=Vector3((d.z*0.7+local_depth*0.23) if item[2] else 0.0,-s.steer if item[2] else 0.0,0.0)
		var hinge_lean:=0.0
		var hinge_toe:=0.0
		if not field.is_empty():
			# The hub rides on the lattice at its knuckle: pushed back with
			# the rails, tilted by the arch it sits in.
			var knuckle:=Cage.field(field,Vector3(base.x,base.y,base.z),cage_from,cage_step)
			if item[2] and not _net.is_empty():
				# The arch around a front wheel is in the dense front net. The
				# wheel goes back with the arch and the rails it hangs on, so
				# it stays inside the wing instead of standing out of it.
				var net_box:Array=Soft.box(length_m,Cage.WIDTH[car_id])
				var hub_d:=Soft.at(_net,Vector3(base.x,base.y,base.z),net_box[0],net_box[1])
				var lip:=Soft.at(_net,Vector3(base.x,base.y+0.36,base.z),net_box[0],net_box[1])
				knuckle.x=minf(knuckle.x,0.5*(hub_d.x+lip.x))
				knuckle.z=0.5*(knuckle.z+hub_d.z)
				if front_detail:
					# The top of the arch and the inboard carrier can fold in
					# different directions. Use their relative movement, not
					# a damage percentage shared by both front wheels.
					var inner:=Soft.at(_net,base+Vector3(0,0,-signf(base.z)*0.21),net_box[0],net_box[1])
					var wheel_load:=smoothstep(0.035,0.45,maxf(-hub_d.x,-lip.x))
					hinge_lean=clampf((lip.z-hub_d.z)*2.0,-0.23,0.23)*wheel_load
					hinge_toe=clampf((hub_d.x-inner.x)*signf(base.z)*3.0,-0.27,0.27)*wheel_load
					hub.position.y+=clampf(hub_d.y,-0.055,0.075)*wheel_load
			hub.position+=Vector3(knuckle.x,0.0,knuckle.z*0.7)
			if item[2]:
				# The wheel cannot stand ahead of the crushed nose: the face
				# drives it back into the arch, then into the footwell.
				var face:=length_m*0.5+Cage.field(field,Vector3(length_m*0.5,base.y,base.z),cage_from,cage_step).x
				face=minf(face,length_m*0.5-local_depth)
				hub.position.x=minf(hub.position.x,face-maxf(0.3,base.y*0.95))
			hub.rotation.x+=clampf(knuckle.z*0.45+signf(base.z)*knuckle.w*0.06,-0.16,0.16)
			hub.rotation.y+=clampf(-knuckle.x*0.15*signf(base.z),-0.2,0.2)
		if bind>0.0 and not released:
			# Fold the trapped wheel outward and back, relative to its own arch.
			var outward:=signf(base.z)
			hub.position.z+=outward*bind*0.19
			hub.position.x=minf(hub.position.x,base.x-local_depth*(wheel_back if not crush_meshes.is_empty() else 0.63))
			hub.rotation.x=outward*bind*0.26
			hub.rotation.y=outward*bind*0.34
			hub.scale.x*=1.0-0.19*bind
		if front_detail and item[2] and not released:
			hub.rotation.x=clampf(hub.rotation.x+hinge_lean,-0.50,0.50)
			hub.rotation.y=clampf(hub.rotation.y+hinge_toe,-0.50,0.50)
		if underside>0:hub.rotation.x=signf(base.z)*smoothstep(0.06,0.67,underside)*0.37
		if released:
			detached=true
			var trajectory: RefCounted=s.get("wheel_release")
			if front_detail and trajectory!=null:
				var sample: Array=trajectory.at(age)
				hub.global_transform=Transform3D(sample[1],sample[0]+offset)
				rolling.rotation.z=sample[2]
				for tyre in item[4]:tyre.set_shader_parameter("spin",rolling.rotation.z)
			else:
				var depth:float=event.get("depth",event.d.x)
				var attach:=base-Vector3(depth*0.63,base.y*minf(0.61,event.d.y/roof),-signf(base.z)*0.19)
				# Freeze the mounting point in its release frame, independent of replay order.
				if event.has("field"):
					var k:=Cage.field(event.field,base,cage_from,cage_step)
					var origin_shift:=k.x
					if event.mesh.size()==Soft.N*4:
						var grid:=Soft.box(length_m,Cage.WIDTH[car_id])
						var nose_hub:=Soft.at(event.mesh,base,grid[0],grid[1])
						var lip_shift:=Soft.at(event.mesh,base+Vector3.UP*0.36,grid[0],grid[1])
						origin_shift=minf(origin_shift,0.5*(nose_hub.x+lip_shift.x))
						k.z=0.5*(k.z+nose_hub.z)
					attach.x=minf(attach.x,minf(base.x+origin_shift,length_m*0.5-depth-maxf(0.30,base.y*0.95)))
					attach.z+=0.7*k.z
				var velocity:=Vector3(clampf(event.v.x*0.24,-6,8)-1.4,1.85,signf(base.z)*2.35)
				var radius:=maxf(base.y,0.27)
				var tip:=lerpf(0.26,PI*0.5,smoothstep(0.12,0.84,age))
				var center:=loose_wheel(origin*attach,velocity,age,event.ground+radius,wall_face-radius)
				# Support of a finite cylinder: the sidewall rests on the road when flat.
				var support:=radius*cos(tip)+0.34*radius*sin(tip)
				center.y+=support-radius
				hub.global_position=center
				hub.rotation=Vector3(signf(base.z)*tip,signf(base.z)*0.34,0.0)
				if event.has("spin"):
					rolling.rotation.z=event.spin-velocity.x*(1.0-exp(-3.0*age))/(3.0*radius)
					for tyre in item[4]:tyre.set_shader_parameter("spin",rolling.rotation.z)
	for item in doors:
		var door:Node3D=item[0]
		door.transform=item[1]
		if caged and s.get("mode",-1)==1:
			var releases:Array=s.get("door_events",[])
			var side:int=item[2]
			if duplicate_car or releases.is_empty() or releases[side].is_empty():continue
			var release:Dictionary=releases[side]
			var elapsed:float=maxf(0.0,s.t-release.time)
			var direction:float=-1.0 if side==0 else 1.0
			var drag:float=1.0-exp(-3.0*elapsed)
			door.global_transform=Transform3D(Basis.from_euler(release.a),release.p+offset)*body.transform*door.transform
			door.global_position+=Vector3(minf(0.5,release.speed*0.08)*drag,0.0,direction*1.55*drag)
			door.global_position.y=maxf(release.ground+offset.y+0.14,door.global_position.y-4.905*elapsed*elapsed)
			door.rotate_y(direction*drag)
			door.rotate_x(direction*minf(1.48,elapsed*4.3))
		elif loose and item[2]==0:
			door.global_transform=origin*body.transform*door.transform
			door.global_position+=Vector3(-1.4*age,maxf(-0.08,3.7*age-4.905*age*age),-4.3*age)
			door.rotate_y(age*4.4)
			door.rotate_x(-minf(1.4,age*2.6))
