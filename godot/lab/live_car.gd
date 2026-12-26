extends "res://lab/vehicle.gd"
## A car of the live range. The look is vehicle.gd's; the body is one mesh per material, tied to the solver's net
## (live.gdshaderinc), so whatever the solver does to the metal is what is drawn.
const Solver:=preload("res://lab/live_solver.gd")
const WheelFinish:=preload("res://lab/live_wheel.gdshader")
const WIDTH:=1024                 # texels per row of the node texture
const FE_GAP:=0.045
static var _baked:={}             # car -> {groups, shade, front, back}: shared by every copy of the car
var solver:RefCounted
var net:=PackedFloat32Array()
var number:=-1                    # of this car in its world
var node_image:Image
var node_texture:ImageTexture
var live_mats:Array[ShaderMaterial]=[]
var skins:Array[MeshInstance3D]=[]
var rims:=[]                      # per wheel: [hub, wheel of the solver, materials, offset from it, spinner, place in the car]
var last:=PackedFloat32Array()
var reach:=AABB()                 # of everything drawn, pieces that came off too
var whole:=AABB()                 # of what still holds together
var depth:=PackedFloat32Array([0,0,0,0])      # how far it was driven in, m: front, rear, side (left below zero), top
var shown_bent:=false
var model_id:=0
# Visual press constraint is derived from the solver's wheel center, axle,
# contact load, puncture and permanent rim dent. No invented detach events.
var press_contact:=PackedFloat32Array([0,0,0,0])
var press_visible_roll:=PackedFloat32Array([0,0,0,0])
var press_residual_tyre:=PackedFloat32Array([0,0,0,0])
var press_residual_rim:=PackedFloat32Array([0,0,0,0])
var press_jammed:=PackedFloat32Array([0,0,0,0])
var press_settled:=PackedFloat32Array([0,0,0,0])
var press_display_turn:=PackedFloat32Array()

# CPU mirror of the solver's node texture for effects. No extra simulation:
# the visible skin and the emission sources read the same deformation.
var _effect_bytes:=PackedByteArray()
var _effect_nodes:=PackedInt32Array()
var _effect_home:=PackedVector3Array()
var _effect_target:=Vector3.ZERO

func make(with:RefCounted,id:int,serial:=0)->bool:
	live=true
	model_id=id
	solver=with
	net=Solver.model(solver,id,D.CARS[id][1])
	if net.size()<28:return false
	build(id,serial)
	_dress(id)
	_rims()
	show_nodes(PackedFloat32Array())
	return true

## Width in metres of a model, before any car of it stands somewhere.
static func wide(with:RefCounted,id:int)->float:
	var n:=Solver.model(with,id,D.CARS[id][1])
	return n[7] if n.size()>7 else 1.8

# -------------------------------------------------------------------------------------------------- the visible model
func _dress(id:int)->void:
	var groups:={}
	var order:=[]
	var known:={}
	for mat in materials:known[mat]=true
	for obj in Car._meshes(pivot):
		var m:=obj as MeshInstance3D
		if m==null or not m.mesh:continue
		var xf:=Car._rel_xform(m,pivot)
		var plate:=m.material_override as ShaderMaterial
		for i in m.mesh.get_surface_count():
			var mat:=(plate if plate else m.get_surface_override_material(i)) as ShaderMaterial
			if mat==null or not known.has(mat):continue
			var src:=m.mesh.surface_get_material(i)
			var door:=0
			for d in doors:
				if d[0]==m or (d[0] as Node).is_ancestor_of(m):door=2 if d[2]==0 else 4
			var key:=str([mat.get_instance_id(),door])
			if not groups.has(key):
				groups[key]={mat=mat,parts=[],kind=door+(1 if mat.get_shader_parameter("glazing")==true and not plate else 0)}
				order.append(key)
			groups[key].parts.append([m,i,xf])
	if not _baked.has(id):_baked[id]=_bake(id,groups,order)
	var baked:Dictionary=_baked[id]
	_effect_home=baked.effect_home
	_effect_nodes=baked.effect_nodes
	_effect_target=baked.effect_target
	for i in order.size():
		var g:Dictionary=groups[order[i]]
		if i>=baked.groups.size() or baked.groups[i]==null:continue
		var skin:=MeshInstance3D.new()
		skin.mesh=baked.groups[i]
		skin.material_override=g.mat
		skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(skin)
		skins.append(skin)
		g.mat.set_shader_parameter("pane_low",baked.pane_low)
		if not g.mat in live_mats:live_mats.append(g.mat)
	for obj in Car._meshes(pivot):
		if known.has((obj as MeshInstance3D).material_override) and not obj in skins:obj.queue_free()
	body.queue_free()
	materials=live_mats.duplicate()
	var shade:=ShaderMaterial.new()
	shade.shader=preload("res://lab/live_shade.gdshader")
	shade.set_shader_parameter("fe_gap",FE_GAP)
	var caster:=MeshInstance3D.new()
	caster.mesh=baked.shade
	caster.material_override=shade
	caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	pivot.add_child(caster)
	skins.append(caster)
	live_mats.append(shade)

func _bake(id:int,groups:Dictionary,order:Array)->Dictionary:
	var model:=int(net[0])
	var out:={groups=[]}
	var rest:PackedFloat32Array=solver.run(Solver.REST,Solver.NO_FLOATS,PackedInt32Array([model]))
	var ns:=int(rest[0])
	var nt:=int(rest[1])
	var at:=Solver.vectors(rest.slice(2,2+3*ns))
	var tri:=rest.slice(2+3*ns,2+3*ns+4*nt).to_byte_array().to_int32_array()
	# The glass of lamps lies lower than the windows of the doors. It belongs to the sheet around it, not to a pane.
	var sills:=PackedFloat32Array()
	for key in order:
		var g:Dictionary=groups[key]
		if g.kind<3:continue
		for part in g.parts:
			for p in part[2]*((part[0] as MeshInstance3D).mesh.surface_get_arrays(part[1])[Mesh.ARRAY_VERTEX] as PackedVector3Array):sills.append(p.y)
	sills.sort()
	out.pane_low=(sills[int(sills.size()*0.03)] if sills.size()>50 else 0.52*roof)-0.10
	for key in order:
		var g:Dictionary=groups[key]
		var places:=PackedVector3Array()
		var normals:=PackedVector3Array()
		var uvs:=PackedVector2Array()
		var open:=PackedFloat32Array()   # how much sky each corner sees (tools/fleet/bake.c), 1 where the model says nothing
		var index:=PackedInt32Array()
		for part in g.parts:
			var arrays:Array=(part[0] as MeshInstance3D).mesh.surface_get_arrays(part[1])
			var xf:Transform3D=part[2]
			var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var base:=places.size()
			places.append_array(xf*p)
			var straight:=Transform3D(xf.basis.inverse().transposed(),Vector3.ZERO)
			normals.append_array(straight*(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var uv:=PackedVector2Array()
			if arrays[Mesh.ARRAY_TEX_UV]!=null:uv=arrays[Mesh.ARRAY_TEX_UV]
			uv.resize(p.size())
			uvs.append_array(uv)
			var sky:=PackedFloat32Array()
			sky.resize(p.size())
			sky.fill(1.0)
			if arrays[Mesh.ARRAY_COLOR]!=null:
				var tones:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
				for k in tones.size():sky[k]=tones[k].r
			open.append_array(sky)
			var idx:=PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX]!=null:idx=arrays[Mesh.ARRAY_INDEX]
			else:
				idx.resize(p.size())
				for k in p.size():idx[k]=k
			if base>0:
				for k in idx.size():idx[k]+=base
			index.append_array(idx)
		if index.size()<3:
			out.groups.append(null)
			continue
		var mesh:=ArrayMesh.new()
		var pieces:=[[g.kind,index]]
		if g.kind==1:
			var pane:=PackedInt32Array()
			var lens:=PackedInt32Array()
			var edge:float=3.0*out.pane_low
			for k in range(0,index.size(),3):
				var low:bool=places[index[k]].y+places[index[k+1]].y+places[index[k+2]].y<edge
				var to:=lens if low else pane
				to.append(index[k])
				to.append(index[k+1])
				to.append(index[k+2])
			pieces=[[1,pane],[0,lens]]
		var head:=PackedFloat32Array([1,0,0,0,1,0,0,0,1,0,0,0])
		head.append_array(places.to_byte_array().to_float32_array())
		for piece in pieces:
			if piece[1].size()<3:continue
			var ints:=PackedInt32Array([model,piece[0],0])
			ints.append_array(piece[1])
			var made:PackedFloat32Array=solver.run(Solver.MESH,head,ints)
			if made.size()<2 or made[0]<3:continue
			var fine:=[]
			fine.resize(Mesh.ARRAY_MAX)
			fine[Mesh.ARRAY_VERTEX]=Solver.vectors(solver.run(Solver.ATTR,places.to_byte_array().to_float32_array(),PackedInt32Array([3,0])))
			fine[Mesh.ARRAY_NORMAL]=Solver.vectors(solver.run(Solver.ATTR,normals.to_byte_array().to_float32_array(),PackedInt32Array([3,1])))
			fine[Mesh.ARRAY_TEX_UV]=Solver.pairs(solver.run(Solver.ATTR,uvs.to_byte_array().to_float32_array(),PackedInt32Array([2,0])))
			var bright:PackedFloat32Array=solver.run(Solver.ATTR,open,PackedInt32Array([1,0]))
			var tone:=PackedColorArray()
			tone.resize(bright.size())
			for k in bright.size():tone[k]=Color(bright[k],bright[k],bright[k])
			fine[Mesh.ARRAY_COLOR]=tone
			fine[Mesh.ARRAY_CUSTOM0]=solver.run(Solver.TIE,Solver.NO_FLOATS,Solver.NO_INTS)
			fine[Mesh.ARRAY_INDEX]=(solver.run(Solver.INDEX,Solver.NO_FLOATS,Solver.NO_INTS) as PackedFloat32Array).to_byte_array().to_int32_array()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fine,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.groups.append(mesh if mesh.get_surface_count()>0 else null)
	# where every node was, for the shaders
	var all:PackedFloat32Array=solver.run(Solver.REST,Solver.NO_FLOATS,PackedInt32Array([model,1]))
	var nn:=all.size()/3
	var from:=Vector3.INF
	var to:=-Vector3.INF
	for p in Solver.vectors(all):
		from=from.min(p)
		to=to.max(p)
	out.whole=AABB(from,to-from)
	out.effect_home=Solver.vectors(all)
	# Radiator/engine compartment near the front axle, not the discarded bumper.
	var target:=Vector3(net[8]+0.18,net[9]+0.30,0)
	var order_near:=range(out.effect_home.size())
	order_near.sort_custom(func(a:int,b:int)->bool:return out.effect_home[a].distance_squared_to(target)<out.effect_home[b].distance_squared_to(target))
	out.effect_nodes=PackedInt32Array(order_near.slice(0,mini(96,order_near.size())))
	out.effect_target=target
	var rows:=(nn+WIDTH-1)/WIDTH
	all.resize(rows*WIDTH*3)
	out.rest=ImageTexture.create_from_image(Image.create_from_data(WIDTH,rows,false,Image.FORMAT_RGBF,all.to_byte_array()))
	# the net itself for the sun's shadow, without the glass
	var tie:=PackedFloat32Array()
	tie.resize(4*ns)
	for i in ns:
		tie[4*i]=i
		tie[4*i+1]=i
		tie[4*i+2]=i
	var faces:=PackedInt32Array()
	for i in nt:
		if tri[4*i+3] in [8,9,10,11,15]:continue
		faces.append(tri[4*i])
		faces.append(tri[4*i+1])
		faces.append(tri[4*i+2])
	var flat:=[]
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX]=at
	flat[Mesh.ARRAY_CUSTOM0]=tie
	flat[Mesh.ARRAY_INDEX]=faces
	out.shade=ArrayMesh.new()
	out.shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,flat,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out

func _rims()->void:
	rims.clear()
	for w in wheels:
		var hub:Node3D=w[0]
		var k:=(0 if w[1].x>0.0 else 2)+(0 if w[1].z<0.0 else 1)
		var mats:=[]
		for obj in Car._meshes(hub):
			var m:=obj as MeshInstance3D
			var xf:=Car._rel_xform(m,w[3])
			for i in m.mesh.get_surface_count():
				var src:=m.get_active_material(i)
				if not src is StandardMaterial3D:continue
				var std:=src as StandardMaterial3D
				var mat:=ShaderMaterial.new()
				mat.shader=WheelFinish
				mat.set_shader_parameter("tint",std.albedo_color)
				if std.albedo_texture:mat.set_shader_parameter("albedo_map",std.albedo_texture)
				if std.roughness_texture:mat.set_shader_parameter("orm_map",std.roughness_texture)
				elif std.metallic_texture:mat.set_shader_parameter("orm_map",std.metallic_texture)
				if std.normal_enabled and std.normal_texture:
					mat.set_shader_parameter("relief",std.normal_texture)
					mat.set_shader_parameter("relief_depth",std.normal_scale)
				mat.set_shader_parameter("metal",std.metallic)
				mat.set_shader_parameter("rough",std.roughness)
				mat.set_shader_parameter("shine",std.metallic_specular)
				mat.set_shader_parameter("to_hub",xf)
				mat.set_shader_parameter("from_hub",xf.affine_inverse())
				mat.set_shader_parameter("radius",net[8+5*k+3])
				mat.set_shader_parameter("half_width",net[8+5*k+4])
				m.set_surface_override_material(i,mat)
				mats.append(mat)
		var home:=Vector3(net[8+5*k],net[8+5*k+1],net[8+5*k+2])
		rims.append([hub,k,mats,w[1]-home,w[3],w[1]])

# -------------------------------------------------------------------------------------------------- every frame
## The nodes' texture (half floats, see live.gdshaderinc). Empty: the car as it was made, drawn without the net.
func show_nodes(raw:PackedFloat32Array)->void:
	var nn:=int(net[1])
	var rows:=(2*nn+4+WIDTH-1)/WIDTH
	var bent:=raw.size()==rows*WIDTH*2
	if bent:
		var bytes:=raw.to_byte_array()
		_effect_bytes=bytes
		if node_image==null:
			node_image=Image.create_from_data(WIDTH,rows,false,Image.FORMAT_RGBAH,bytes)
			node_texture=ImageTexture.create_from_image(node_image)
			for mat in live_mats:
				mat.set_shader_parameter("live_nodes",node_texture)
				mat.set_shader_parameter("live_rest",_baked[model_id].rest)
		else:
			node_image.set_data(WIDTH,rows,false,Image.FORMAT_RGBAH,bytes)
			node_texture.update(node_image)
		var at:=16*nn
		var a:=Vector3(bytes.decode_half(at),bytes.decode_half(at+2),bytes.decode_half(at+4))
		var b:=Vector3(bytes.decode_half(at+8),bytes.decode_half(at+10),bytes.decode_half(at+12))
		reach=AABB(a,b-a).grow(0.35)
		var c:=Vector3(bytes.decode_half(at+16),bytes.decode_half(at+18),bytes.decode_half(at+20))
		whole=AABB(c,Vector3(bytes.decode_half(at+24),bytes.decode_half(at+26),bytes.decode_half(at+28))-c)
		for i in 4:depth[i]=bytes.decode_half(at+6+8*i)
	else:
		_effect_bytes.clear()
		reach=AABB(Vector3(-net[5]*0.5,0,-net[7]*0.5),Vector3(net[5],net[6],net[7])).grow(0.2)
		whole=_baked[model_id].whole
		depth.fill(0.0)
	if bent!=shown_bent:
		shown_bent=bent
		for mat in live_mats:mat.set_shader_parameter("live_on",bent)
	for skin in skins:skin.custom_aabb=reach


## Localized emitter: choose a surviving solver node in the main wreck, not
## detached panels or the original uncrushed nose. The local offset is bounded
## to the actual steel and recomputed from the solver on every draw.
func emission_anchor()->Vector3:
	if _effect_bytes.is_empty() or _effect_home.is_empty() or whole.size.x<0.05 or whole.size.y<0.05 or whole.size.z<0.05:
		return pivot.transform*_effect_target
	var valid:=whole.grow(0.04)
	var best:=Vector3.ZERO
	var found:=false
	for idx in _effect_nodes:
		var at:=16*idx
		if at+7>=_effect_bytes.size():continue
		var wear:=_effect_bytes.decode_half(at+6)
		if wear>4.0:continue
		var local:=_effect_home[idx]+Vector3(_effect_bytes.decode_half(at),_effect_bytes.decode_half(at+2),_effect_bytes.decode_half(at+4))
		if not valid.has_point(local):continue
		best=local
		found=true
		break
	# If the entire engine compartment separates, don't follow loose wreckage:
	# use the nearest surviving main-body region, confined to its bounds.
	if not found:
		best=Vector3(clampf(_effect_target.x,whole.position.x+0.05,maxf(whole.position.x+0.05,whole.end.x-0.05)),
			clampf(_effect_target.y,whole.position.y+0.05,maxf(whole.position.y+0.05,whole.end.y-0.05)),
			clampf(_effect_target.z,whole.position.z+0.05,maxf(whole.position.z+0.05,whole.end.z-0.05)))
	else:
		best=best.lerp(whole.get_center(),0.07)
	return pivot.transform*best


## Native engine position is exposed in state[112..114]. It is a better
## fire source than a hood guess as long as the engine still belongs to the
## main wreck. Do not follow an engine that has detached during an impact.
func fire_anchor()->Vector3:
	if last.size()>=120 and last[119]<0.5 and D.ENGINES[model_id]!="ev":
		var engine:=Vector3(last[112],last[113],last[114])
		var local:=pivot.transform.affine_inverse()*engine
		if minf(whole.size.x,minf(whole.size.y,whole.size.z))>0.05 and whole.grow(-0.015).has_point(local):
			local.y=clampf(local.y+0.15,whole.position.y,whole.end.y)
			return pivot.transform*local
	return emission_anchor()

static func spin(o:PackedFloat32Array,at:int)->Quaternion:
	var q:=Quaternion(o[at],o[at+1],o[at+2],o[at+3])
	return q.normalized() if q.length_squared()>1e-6 else Quaternion.IDENTITY

## Where the car and its wheels are: 120 numbers of the solver's state, from `at`.
func show_state(o:PackedFloat32Array,at:int)->void:
	pivot.transform=Transform3D(Basis(spin(o,at+4)),Vector3(o[at+1],o[at+2],o[at+3]))
	for r in rims:
		var b:int=at+40+18*int(r[1])
		var turn:=Basis(spin(o,b+3))
		var hub:Node3D=r[0]
		# how it stands to the car, and apart from that how far it has rolled: a wheel that leans does not wobble
		var to_car:=pivot.transform.basis.inverse()*turn
		var q:=to_car.get_rotation_quaternion()
		var rolled:=Quaternion(0,0,q.z,q.w) if q.z*q.z+q.w*q.w>1e-4 else Quaternion.IDENTITY
		rolled=rolled.normalized()
		var stands:=pivot.transform.basis*Basis(q*rolled.inverse())
		(r[4] as Node3D).basis=Basis(rolled)
		var centre:=Vector3(o[b],o[b+1],o[b+2])
		if r[3].length()>0.3 and o[b+7]<0.5:hub.transform=pivot.transform*Transform3D(Basis.IDENTITY,r[5])      # the second axle of a pair, its neighbour is off
		else:hub.transform=Transform3D(stands,centre+(stands if o[b+7]>0.5 else turn)*r[3])
		var crushed:float=o[b+9]
		var soft:bool=o[b+8]>0.5
		var up:=pivot.transform.basis.y if o[b+16]>0.5 and pivot.transform.basis.y.y>0.5 else Vector3.UP
		var low:=net[8+5*int(r[1])+3]-crushed-(0.055 if soft else 0.012)
		var foot:=centre-up*low
		var plane:=Vector4(up.x,up.y,up.z,-up.dot(foot)) if o[b+16]>0.5 else Vector4(0,1,0,1000)
		for mat in r[2]:
			mat.set_shader_parameter("dent",crushed)
			mat.set_shader_parameter("dent_too",crushed if o[b+8]>1.5 else 0.0)
			mat.set_shader_parameter("dent_side",Vector3(o[b+10],o[b+11],o[b+12]))
			mat.set_shader_parameter("road",plane)
	last=o.slice(at,at+120)

## Native axle roll angle in the car's carrier frame. Replay stores the
## restrained display phase while the wheel is pinched; tilt still follows
## the actual solver and an untrapped wheel retains its native rotation.
func native_roll(k:int)->float:
	var b:=40+18*k
	var q:Quaternion=(pivot.transform.basis.inverse()*Basis(spin(last,b+3))).get_rotation_quaternion()
	return 2.0*atan2(q.z,q.w)

func press_display_basis(k:int,visible:float)->Basis:
	var b:=40+18*k
	var turn:=Basis(spin(last,b+3))
	var q:Quaternion=(pivot.transform.basis.inverse()*turn).get_rotation_quaternion()
	var rolled:=Quaternion(0,0,q.z,q.w).normalized() if q.z*q.z+q.w*q.w>1e-4 else Quaternion.IDENTITY
	return pivot.transform.basis*Basis(q*rolled.inverse())*Basis(Quaternion(Vector3.BACK,visible))

func press_pinched(k:int,bottom:float,goal:float)->bool:
	var b:=40+18*k
	var c:=Vector3(last[b],last[b+1],last[b+2])
	var axle:=Basis(spin(last,b+3)).z
	var r:=net[8+5*k+3]
	var hw:=net[8+5*k+4]
	var vertical:=r*sqrt(maxf(0.0,1.0-axle.y*axle.y))+hw*absf(axle.y)
	var inside:=absf(c.x-goal)<3.28 and absf(c.z)<2.24
	# Both faces must constrain the tyre. A detached wheel that rolls away
	# from the press is not frozen or squeezed by a fictitious plate.
	return inside and c.y<vertical+0.055 and bottom-c.y<vertical+0.045

func show_press(bottom:float,goal:float,rolls:PackedFloat32Array,tyre_peak:=PackedFloat32Array(),rim_peak:=PackedFloat32Array(),jam_turn:=PackedFloat32Array(),jam:=PackedFloat32Array(),settled:=PackedFloat32Array())->void:
	if last.size()<120:return
	press_display_turn.resize(16)
	for r in rims:
		var k:int=r[1]
		var b:=40+18*k
		var radius_:float=net[8+5*k+3]
		var centre:=Vector3(last[b],last[b+1],last[b+2])
		var axle:=Basis(spin(last,b+3)).z
		var inside:=absf(centre.x-goal)<3.28 and absf(centre.z)<2.24
		var pinched:=press_pinched(k,bottom,goal)
		var flat:=last[b+8]>0.5
		var native:=native_roll(k)
		var visible:=rolls[k] if rolls.size()==4 else native
		var adjust:=native-visible
		var jammed:=jam.size()==4 and jam[k]>0.5 and jam_turn.size()==16
		var shown_basis:=press_display_basis(k,visible)
		if jammed:
			shown_basis=Basis(Quaternion(jam_turn[k*4],jam_turn[k*4+1],jam_turn[k*4+2],jam_turn[k*4+3]).normalized())
			# Detached jammed rim does not inherit a rotating body fit
			# frame. Its native axle tilt and centre still move.
			(r[0] as Node3D).basis=shown_basis
			(r[4] as Node3D).basis=Basis.IDENTITY
		else:
			(r[4] as Node3D).basis=Basis(Quaternion(Vector3.BACK,visible))
		var q:=shown_basis.get_rotation_quaternion()
		press_display_turn[k*4]=q.x
		press_display_turn[k*4+1]=q.y
		press_display_turn[k*4+2]=q.z
		press_display_turn[k*4+3]=q.w
		press_jammed[k]=1.0 if jammed else 0.0
		press_settled[k]=settled[k] if settled.size()==4 else 0.0
		if jammed:axle=shown_basis.z
		press_contact[k]=1.0 if pinched else 0.0
		press_visible_roll[k]=visible
		var load_:float=last[b+13]
		# The normal static contact already exists in the solver. Use the
		# excess measured load to spread rubber, capped at 1/5 of radius.
		var rest:=net[4]*9.80665/4.0
		var bulk:=clampf((load_-rest*1.25)/maxf(rest*10.0,1.0),0.0,1.0)
		var squash:=0.055 if flat else 0.0
		if pinched:squash=maxf(squash,0.025+radius_*0.14*bulk)
		# Residual shape exists only when actual native puncture or rim
		# damage accompanies the measured opposing-face compression.
		var tyre_res:=tyre_peak[k] if tyre_peak.size()==4 and (flat or last[b+9]>0.018) else 0.0
		var rim_res:=rim_peak[k] if rim_peak.size()==4 and (last[b+8]>1.5 or last[b+9]>0.018) else 0.0
		press_residual_tyre[k]=tyre_res
		press_residual_rim[k]=rim_res
		var radial:=sqrt(maxf(0.0,1.0-axle.y*axle.y))
		var remaining:=maxf(radius_*0.32,radius_-maxf(tyre_res,last[b+9]+(0.055 if flat else 0.0)))
		var visible_extent:=remaining*radial+net[12+5*k]*absf(axle.y)
		var settle:=clampf(centre.y-visible_extent,0.0,0.12) if jammed and last[b+16]>0.5 else 0.0
		var base_dent:=Vector3(last[b+10],last[b+11],last[b+12])
		var dent_dir:=base_dent if jammed else Basis(Quaternion(Vector3.BACK,adjust))*base_dent
		for mat in r[2]:
			mat.set_shader_parameter("dent_side",dent_dir)
			mat.set_shader_parameter("press_active",true)
			mat.set_shader_parameter("press_center",centre)
			mat.set_shader_parameter("press_axle",axle)
			mat.set_shader_parameter("press_ceiling",bottom if inside and centre.y<bottom+0.05 and centre.y<radius_*1.6 else 1000.0)
			mat.set_shader_parameter("press_floor",0.0)
			mat.set_shader_parameter("tyre_collapse",squash)
			mat.set_shader_parameter("tyre_both",last[b+8]>1.5 or pinched)
			mat.set_shader_parameter("press_load",bulk)
			mat.set_shader_parameter("press_residual_tyre",tyre_res)
			mat.set_shader_parameter("press_residual_rim",rim_res)
			mat.set_shader_parameter("press_settle",settle)


func stop_lights(on:bool)->void:
	if on==_stopping:return
	_stopping=on
	for mat in live_mats:mat.set_shader_parameter("braking",on)
var _stopping:=false

## Planes of the world nothing of the car is drawn beyond (normal towards the car, distance): the road, and what it is pressed against.
func keep(road:Vector4,block:Vector4)->void:
	for mat in live_mats:
		mat.set_shader_parameter("live_road",road)
		mat.set_shader_parameter("live_block",block)

## Metres per second, forward.
func pace()->float:
	return 0.0 if last.is_empty() else pivot.transform.basis.x.dot(Vector3(last[8],last[9],last[10]))
