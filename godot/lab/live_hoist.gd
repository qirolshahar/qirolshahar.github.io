extends Node3D
## Four load-bearing visual chain slings for the existing native drop rig.
## The solver starts at the selected height; the controlled lifting stage
## moves the held model to that exact starting pose before enabling gravity.
## Links never enter the collision world and carry no invented crash forces.
const PITCH:=0.095
const MAX_LINKS:=120
var upper:=PackedVector3Array()
var lower:=PackedVector3Array()
var links:Array[MultiMeshInstance3D]=[]
var cables:Array[MeshInstance3D]=[]
var ferrules:Array[MeshInstance3D]=[]
var cable_spans:=PackedFloat32Array()
var link_spans:=PackedFloat32Array()
var hooks:Array[MeshInstance3D]=[]
var spans:=PackedFloat32Array()
var attached:=false
var material_:StandardMaterial3D

func build(height:float,roof:float,length_:float,width_:float)->void:
	material_=StandardMaterial3D.new()
	material_.albedo_color=Color("67747c")
	material_.metallic=0.88
	material_.roughness=0.32
	var ring:=TorusMesh.new()
	ring.inner_radius=0.026
	ring.outer_radius=0.052
	ring.rings=12
	ring.ring_segments=8
	ring.material=material_
	# A real long winch cable feeds the lower interlocked chain sling,
	# rather than spacing a fixed number of links metres apart.
	var wire:=CylinderMesh.new()
	wire.top_radius=0.034
	wire.bottom_radius=0.034
	wire.height=1.0
	wire.radial_segments=12
	wire.material=material_
	var sleeve:=CylinderMesh.new()
	sleeve.top_radius=0.062
	sleeve.bottom_radius=0.062
	sleeve.height=0.18
	sleeve.radial_segments=12
	sleeve.material=material_
	var y:=height+roof+2.05
	var dx:=length_*0.31
	var dz:=width_*0.5+0.18
	# Crosshead is attached to the existing overhead gantry beam by two
	# short uprights; four eyes are part of that rigid spreader frame.
	_beam(Vector3(0,y,0),Vector3(length_*0.77,0.18,0.26))
	for x in [-dx,dx]:
		_beam(Vector3(x,y,0),Vector3(0.22,0.18,2.0*dz+0.18))
		_beam(Vector3(x,y+0.22,0),Vector3(0.22,0.31,0.22))
	for x in [dx,-dx]:
		for z in [-dz,dz]:
			var eye:=Vector3(x,y-0.13,z)
			upper.append(eye)
			var eye_obj:=MeshInstance3D.new()
			eye_obj.mesh=ring
			eye_obj.position=eye
			eye_obj.rotation.x=PI/2.0
			eye_obj.scale=Vector3(1.38,1.0,1.38)
			add_child(eye_obj)
			var mm:=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=ring
			mm.instance_count=MAX_LINKS
			mm.visible_instance_count=0
			var batch:=MultiMeshInstance3D.new()
			batch.multimesh=mm
			batch.extra_cull_margin=10.0
			add_child(batch)
			links.append(batch)
			var cable:=MeshInstance3D.new()
			cable.mesh=wire
			cable.hide()
			add_child(cable)
			cables.append(cable)
			var ferrule:=MeshInstance3D.new()
			ferrule.mesh=sleeve
			ferrule.hide()
			add_child(ferrule)
			ferrules.append(ferrule)
			cable_spans.append(0.0)
			link_spans.append(0.0)
			var hook:=MeshInstance3D.new()
			hook.mesh=ring
			hook.scale=Vector3(1.62,1.0,1.80)
			add_child(hook)
			hooks.append(hook)
			spans.append(0.0)

func _beam(at:Vector3,size:Vector3)->void:
	var part:=MeshInstance3D.new()
	var mesh_:=BoxMesh.new()
	mesh_.size=size
	mesh_.material=material_
	part.mesh=mesh_
	part.position=at
	add_child(part)

## Wheel/axle sling points belong to the actual selected car and follow its
## native initial orientation (including the upside-down roof-drop).
func bind(car:Node3D)->void:
	lower.clear()
	var o:PackedFloat32Array=car.last
	for i in 4:
		var b:=40+18*i
		var p:=Vector3(o[b],o[b+1],o[b+2])
		var axle:=Basis(car.spin(o,b+3)).z
		# Transform the real wheel's outer face to world space. Inverted
		# wheel positions swap left and right; sort against crosshead.
		var outward:=signf(car.net[10+5*i])
		p+=axle*float(car.net[12+5*i])*outward
		lower.append(p)
	# Match each crosshead eye to the closest unique corner (not the
	# ordering of wheels in a GLB).
	var used:=[]
	var sorted:=PackedVector3Array()
	for top in upper:
		var best:=-1
		var distance:=INF
		for k in lower.size():
			if k in used:continue
			var d:=Vector2(top.x-lower[k].x,top.z-lower[k].z).length_squared()
			if d<distance:distance=d;best=k
		used.append(best)
		sorted.append(lower[best])
	lower=sorted

func pose(lift_offset:float,held:bool,age:float)->void:
	if lower.size()!=4:return
	attached=held
	for i in 4:
		var top:=upper[i]
		var end:=lower[i]+Vector3.UP*lift_offset
		if not held:
			# At release the chain ends stop following the car immediately.
			# The winch takes up the unloaded sling; it sways gently as it
			# retracts, leaving the falling car unobstructed.
			var k:=smoothstep(0.0,clampf(top.distance_to(lower[i])/14.0,1.1,8.0),age)
			end=lower[i].lerp(top+Vector3.DOWN*0.28,k)
			end.x+=sin(age*12.0+i*1.7)*0.13*sin(PI*k)
			end.z+=cos(age*10.0+i*2.0)*0.11*sin(PI*k)
		var d:=end-top
		var length_:float=d.length()
		spans[i]=length_
		var dir:=d.normalized() if length_>0.001 else Vector3.DOWN
		var up:=Vector3.FORWARD if absf(dir.dot(Vector3.UP))>0.96 else Vector3.UP
		var orient:=Basis.looking_at(dir,up)
		var linked:=minf(length_,PITCH*float(MAX_LINKS-1))
		var cable_length:=maxf(0.0,length_-linked)
		var join:=top+dir*cable_length
		cable_spans[i]=cable_length
		link_spans[i]=linked
		# Cylinder's local Y runs along the cable. Its two ends coincide
		# with the upper eye and first lower link, at any selected height.
		var cable_basis:=Basis(orient.x,dir,orient.x.cross(dir).normalized())
		cables[i].visible=cable_length>0.005
		cables[i].transform=Transform3D(cable_basis*Basis.from_scale(Vector3(1.0,maxf(0.001,cable_length),1.0)),top.lerp(join,0.5))
		ferrules[i].visible=cable_length>0.005
		ferrules[i].transform=Transform3D(cable_basis,join)
		var count:=clampi(ceili(linked/PITCH),2,MAX_LINKS)
		var mm:=links[i].multimesh
		mm.visible_instance_count=count
		for j in count:
			var u:float=(float(j)+0.5)/float(count)
			var p:=join.lerp(end,u)
			if not held:p.z+=sin(PI*u)*sin(age*10.0+i)*0.04
			var turn:=orient*Basis(Vector3.BACK,PI/2.0 if j%2 else 0.0)
			mm.set_instance_transform(j,Transform3D(turn*Basis.from_scale(Vector3(1.0,1.0,1.46)),p))
		hooks[i].transform=Transform3D(orient*Basis.from_scale(Vector3(1.62,1.0,1.80)),end)
